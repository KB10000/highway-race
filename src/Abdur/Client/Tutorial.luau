--!strict
-- Live NPC tutorial: a coach ("Rico") talks you through the game while you play, reacting
-- to what you actually do. Replaces reading text cards as the first-time flow.
--
-- Starts when Nafis's menu sets LocalPlayer "TutorialRequested" = true (a first-timer
-- pressed PLAY), or from Tutorial.Start() (the HOW TO panel's COACH ME button).
-- Finishing or skipping saves PlayerSettings.SeenTutorial = true.
--
-- Steps watch real events: speed, NEAR MISS / DRIFT / SMASH / BIG AIR popups, the nitro
-- flag, the combo size, and a short police chase the server starts for us (1 star). Each
-- step nudges if you're stuck and moves on by itself after a timeout, so nobody gets
-- stuck. SKIP is always on screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared:WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)

local Colors = UiKit.Colors
local Scoring = require(AbdurShared.Config).Scoring
local Keybinds = require(ReplicatedStorage.Shared.Keybinds)
local function bound(action: Keybinds.Action): string
	local value = Players.LocalPlayer:GetAttribute(`Keybind{action}`)
	local key = if Keybinds.IsValidKeyName(value) then value :: string else Keybinds.Defaults[action]
	return if key == "LeftShift" or key == "RightShift" then "Shift" else key
end
local CHARS_PER_SECOND = 45
local SUCCESS_PAUSE = 1.6 -- seconds the "nice!" line stays before the next step

type Watch = {
	popups: { [string]: boolean }?, -- ScorePopup kinds that complete the step
	check: (() -> boolean)?, -- polled every frame
	combo: number?, -- ScoreState comboCount at or above this
	chase: boolean?, -- wait for the chase result
}

type Step = {
	id: string,
	say: string,
	sayTouch: string?,
	nudge: string?,
	nudgeAfter: number?,
	success: string,
	timeout: number,
	watch: Watch,
	onStart: (() -> ())?,
}

local Tutorial = {}

local running = false
local startTutorial: () -> () = function() end

-- Speed of the player's car in mph (0 without a car).
local function mph(): number
	local car = Contract.GetPlayerCar(Players.LocalPlayer)
	local speed = car and car:GetAttribute(Contract.Attributes.Speed)
	return if typeof(speed) == "number" then Contract.Units.StudsPerSecondToMph(speed) else 0
end

local function carAttribute(name: string): any
	local car = Contract.GetPlayerCar(Players.LocalPlayer)
	return car and car:GetAttribute(name)
end

-- A rig for the coach's portrait: a friend's avatar from Nafis's pedestrian hand-over
-- if there is one, else your own character.
local function coachRig(): Model?
	local player = Players.LocalPlayer
	local folder = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("NafisPedestrians")
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and child:FindFirstChild("Head") then
				return child:Clone()
			end
		end
	end
	local character = player.Character
	if character then
		local archivable = character.Archivable
		character.Archivable = true
		local clone = character:Clone()
		character.Archivable = archivable
		return clone
	end
	return nil
end

local function buildSteps(fireServer: (string) -> ()): { Step }
	return {
		{
			id = "Drive",
			say = `I'm Rico. Hold W to reach {Scoring.MinMph} mph. That's when close passes count.`,
			sayTouch = `I'm Rico. Hold the gas pedal to reach {Scoring.MinMph} mph.`,
			success = "That's it! Feel that speed.",
			timeout = 25,
			watch = {
				check = function()
					return mph() >= Scoring.MinMph
				end,
			},
		},
		{
			id = "NearMiss",
			say = `At {Scoring.MinMph} mph or faster, pass close to another car without hitting it.`,
			nudge = "Get right up beside one... closer!",
			nudgeAfter = 15,
			success = "NEAR MISS! The closer and faster, the bigger the score.",
			timeout = 40,
			watch = { popups = { NearMiss = true } },
		},
		{
			id = "Drift",
			say = `Hold {bound("Drift")} and steer above {Scoring.DriftMinMph} mph to start a drift.`,
			sayTouch = "Hold the DRIFT button and steer to slide sideways!",
			nudge = "Hold drift a bit longer and steer harder.",
			nudgeAfter = 12,
			success = "Smooth! Drifts score points too.",
			timeout = 30,
			watch = {
				popups = { Drift = true },
				check = function()
					return carAttribute("Skidding") == true and mph() > Scoring.DriftMinMph
				end,
			},
		},
		{
			id = "Nitro",
			say = `Hold {bound("Nitro")} for nitro. Risky moves refill the blue bar.`,
			sayTouch = "Hold the NITRO button for a boost!",
			success = "WHOOSH! Near misses and drifts refill it.",
			timeout = 20,
			watch = {
				check = function()
					return carAttribute("NitroActive") == true
				end,
			},
		},
		{
			id = "Smash",
			say = "See the lamp posts on the shoulder? SMASH one, or hit a yellow ramp for BIG AIR!",
			nudge = "Ease onto the shoulder and plough through a post.",
			nudgeAfter = 15,
			success = "Ha! Everything you wreck scores.",
			timeout = 35,
			watch = { popups = { Smash = true, Air = true, Boom = true } },
		},
		{
			id = "Combo",
			say = `Chain moves within {Scoring.ComboWindow} seconds to build a combo. Watch the multiplier!`,
			nudge = "Keep the moves coming, no gaps!",
			nudgeAfter = 15,
			success = "COMBO! Don't crash, or you lose it.",
			timeout = 35,
			watch = { combo = 3 },
		},
		{
			id = "Cops",
			say = "Uh oh, COPS! Lose them: get out of sight and keep moving to bank your score as cash.",
			nudge = "Don't stop next to them! Speed, or duck behind buildings in the city.",
			nudgeAfter = 25,
			success = "",
			timeout = 75,
			watch = { chase = true },
			onStart = function()
				fireServer("Wanted")
			end,
		},
		{
			id = "Finish",
			say = "Spend cash in the GARAGE (G) and grab daily missions in CAREER (J). See you on the road!",
			sayTouch = "Spend cash in the GARAGE and grab daily missions in CAREER. See you on the road!",
			success = "",
			timeout = 7,
			watch = {},
		},
	}
end

function Tutorial.Start()
	startTutorial()
end

function Tutorial.IsRunning(): boolean
	return running
end

function Tutorial.Init()
	local player = Players.LocalPlayer
	local compact = UiKit.IsCompact()
	local remotes = AbdurShared:WaitForChild("Remotes")
	local tutorialRemote = remotes:WaitForChild(Names.Remotes.Tutorial) :: RemoteEvent
	local popupRemote = remotes:WaitForChild(Names.Remotes.ScorePopup) :: RemoteEvent
	local stateRemote = remotes:WaitForChild(Names.Remotes.ScoreState) :: RemoteEvent
	local resultRemote = remotes:WaitForChild(Names.Remotes.ChaseResult) :: RemoteEvent
	local wantedRemote = remotes:WaitForChild(Names.Remotes.WantedState) :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurTutorial"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.Enabled = false
	gui:SetAttribute("Owner", Names.Owner)

	-- Top-left call-out: portrait + speech + SKIP. Sized to stay clear of the score
	-- panel (top centre) and the radar (left, lower) on phones; checked by HudLayout.
	local panel = Instance.new("Frame")
	panel.Name = "Coach"
	panel.Position = UDim2.fromOffset(12, 8)
	-- Phones: a quarter of the width, no portrait (text only), above the radar and left of
	-- the megaphone subtitle. Desktop: 350 px with the portrait.
	panel.Size = if compact then UDim2.new(0.25, -16, 0, 56) else UDim2.fromOffset(350, 96)
	panel.BackgroundColor3 = Color3.fromRGB(12, 20, 34)
	panel.BackgroundTransparency = 0.12
	panel.Parent = gui
	UiKit.Corner(panel, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Accent
	stroke.Thickness = 2
	stroke.Transparency = 0.3
	stroke.Parent = panel

	local portraitSize = if compact then 0 else 84
	local portrait = Instance.new("ViewportFrame")
	portrait.Name = "Portrait"
	portrait.Position = UDim2.fromOffset(4, 4)
	portrait.Size = UDim2.fromOffset(portraitSize, portraitSize)
	portrait.BackgroundColor3 = Color3.fromRGB(40, 44, 60)
	portrait.Ambient = Color3.fromRGB(200, 200, 210)
	portrait.LightColor = Color3.fromRGB(255, 245, 230)
	portrait.Visible = not compact
	portrait.Parent = panel
	UiKit.Corner(portrait, 10)
	local world = Instance.new("WorldModel")
	world.Parent = portrait
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = portrait
	portrait.CurrentCamera = camera

	local nameLabel = UiKit.Text({
		Position = UDim2.fromOffset(portraitSize + 12, 4),
		Size = UDim2.new(1, -(portraitSize + 98), 0, if compact then 14 else 18),
		FontFace = UiKit.BoldFont,
		TextColor3 = Colors.Accent,
		Text = "RICO  ·  YOUR COACH",
		Parent = panel,
	})
	local speech = UiKit.Text({
		Position = UDim2.fromOffset(portraitSize + 12, if compact then 18 else 24),
		Size = UDim2.new(1, -(portraitSize + 98), 1, if compact then -22 else -30), -- clear of SKIP
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		Parent = panel,
	})
	local skip = UiKit.Button({
		Name = "Skip",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(if compact then 56 else 72, if compact then 24 else 30),
		BackgroundColor3 = Colors.Row,
		Text = "SKIP",
	})
	skip.Parent = panel
	local progress = Instance.new("Frame")
	progress.Name = "Progress"
	progress.AnchorPoint = Vector2.new(0, 1)
	progress.Position = UDim2.new(0, portraitSize + 12, 1, -4)
	progress.Size = UDim2.fromOffset(0, 3)
	progress.BackgroundColor3 = Colors.Accent
	progress.BorderSizePixel = 0
	progress.Parent = panel
	local function visibility()
		panel.Visible = not player:GetAttribute("DeathCameraActive")
			and not player:GetAttribute("InMenu")
			and not player:GetAttribute("InTuning")
			and not player:GetAttribute("AbdurPanelOpen")
	end
	for _, attr in { "DeathCameraActive", "InMenu", "InTuning", "AbdurPanelOpen" } do
		player:GetAttributeChangedSignal(attr):Connect(visibility)
	end
	visibility()

	gui.Parent = player:WaitForChild("PlayerGui")

	-- Portrait: the rig faces the camera; it bobs while Rico talks.
	local rig: Model? = nil
	local function setupRig()
		if rig then
			return
		end
		rig = coachRig()
		if not rig then
			return
		end
		for _, d in rig:GetDescendants() do
			if d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		rig:PivotTo(CFrame.new(0, 0, 0))
		rig.Parent = world
		local head = rig:FindFirstChild("Head")
		local focus = if head and head:IsA("BasePart") then head.Position else Vector3.new(0, 1.5, 0)
		-- Head and shoulders: the rig faces -Z at the origin, so look at it from -Z.
		camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, 0.1, -4.6), focus + Vector3.new(0, -0.45, 0))
	end

	-- Speech with a typewriter effect; returns when fully typed.
	local talkToken = 0
	local talking = false
	local function say(text: string)
		talkToken += 1
		local token = talkToken
		talking = true
		speech.Text = ""
		for count = 1, #text do
			if talkToken ~= token then
				return
			end
			speech.Text = string.sub(text, 1, count)
			task.wait(1 / CHARS_PER_SECOND)
		end
		talking = false
	end
	RunService.RenderStepped:Connect(function()
		if gui.Enabled and rig and rig.Parent then
			local t = os.clock()
			local bob = if talking then math.sin(t * 14) * 0.06 else math.sin(t * 2) * 0.02
			rig:PivotTo(CFrame.new(0, bob, 0) * CFrame.Angles(0, math.rad(math.sin(t * 0.7) * 8), 0))
		end
	end)

	-- Events the steps wait for.
	local popupSeen: { [string]: number } = {}
	popupRemote.OnClientEvent:Connect(function(popup: any)
		if typeof(popup) == "table" and typeof(popup.kind) == "string" then
			popupSeen[popup.kind] = os.clock()
		end
	end)
	local comboCount = 0
	stateRemote.OnClientEvent:Connect(function(state: any)
		if typeof(state) == "table" and typeof(state.comboCount) == "number" then
			comboCount = state.comboCount
		end
	end)
	local stars = 0
	wantedRemote.OnClientEvent:Connect(function(state: any)
		if typeof(state) == "table" and typeof(state.stars) == "number" then
			stars = state.stars
		end
	end)
	local chaseResult: string? = nil
	resultRemote.OnClientEvent:Connect(function(result: any)
		if typeof(result) == "table" then
			chaseResult = result.result
		end
	end)

	local skipped = false
	skip.Activated:Connect(function()
		skipped = true
	end)

	local function finish()
		running = false
		gui.Enabled = false
		task.spawn(pcall, PlayerSettings.Set, { SeenTutorial = true })
	end

	local function runStep(step: Step, index: number, total: number): boolean
		nameLabel.Text = if compact then `RICO {index}/{total}` else string.format("RICO    /    LESSON %02d OF %02d", index, total)
		local started = os.clock()
		local text = if compact and step.sayTouch then step.sayTouch else step.say
		TweenService:Create(progress, TweenInfo.new(0.3), {
			Size = UDim2.new(0.62 * (index - 1) / total, 0, 0, 3),
		}):Play()
		task.spawn(say, text)
		comboCount = 0
		chaseResult = nil
		if step.onStart then
			step.onStart()
		end
		local nudged = false
		local watch = step.watch
		while not skipped do
			local elapsed = os.clock() - started
			local done = false
			if watch.popups then
				for kind in watch.popups do
					if (popupSeen[kind] or 0) > started then
						done = true
					end
				end
			end
			if not done and watch.check and watch.check() then
				done = true
			end
			if not done and watch.combo and comboCount >= watch.combo then
				done = true
			end
			-- No chase started (already wanted earlier, or the server said no): don't wait forever.
			if watch.chase and not chaseResult and stars == 0 and elapsed > 10 then
				say("No cops around right now. Lose them next time they show up!")
				task.wait(SUCCESS_PAUSE + 1)
				return true
			end
			if watch.chase and chaseResult then
				local line = if chaseResult == "Escaped"
					then "Clean getaway! Your score just turned into CASH."
					else "Busted! Next time keep moving and break their line of sight."
				say(line)
				task.wait(SUCCESS_PAUSE + 1)
				return true
			end
			if done then
				if step.success ~= "" then
					say(step.success)
					task.wait(SUCCESS_PAUSE)
				end
				return true
			end
			if not nudged and step.nudge and step.nudgeAfter and elapsed >= step.nudgeAfter then
				nudged = true
				task.spawn(say, step.nudge)
			end
			if elapsed >= step.timeout then
				return true -- move on; nobody gets stuck on one step
			end
			task.wait(0.1)
		end
		return false
	end

	startTutorial = function()
		if running then
			return
		end
		running = true
		skipped = false
		gui.Enabled = true
		setupRig()
		task.spawn(function()
			-- Wait for a car (the menu spawns it when PLAY is pressed).
			for _ = 1, 100 do
				if Contract.GetPlayerCar(player) or skipped then
					break
				end
				task.wait(0.1)
			end
			local steps = buildSteps(function(action)
				tutorialRemote:FireServer(action)
			end)
			for index, step in steps do
				if skipped or not runStep(step, index, #steps) then
					break
				end
			end
			finish()
		end)
	end

	-- Nafis's menu: a first-timer pressed PLAY.
	local function onRequested()
		if player:GetAttribute("TutorialRequested") == true then
			player:SetAttribute("TutorialRequested", nil)
			startTutorial()
		end
	end
	player:GetAttributeChangedSignal("TutorialRequested"):Connect(onRequested)
	onRequested()
end

return Tutorial
