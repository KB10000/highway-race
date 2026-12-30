--!strict
-- Shows the 3D loading scenes (StageScenes, built by Stage) behind the loading screen: fetches the few models
-- the first one needs, runs the world's clock, cuts between shots, prepares the next chapter while one is on,
-- turns the camera with the player's hand, and gives the light, the camera and the screens back as it found them.
-- StageShow.Play has the same shape as Scenes.Play (the painted scenes), so the loading screen can use both.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Driver = require(script.Parent:WaitForChild("StageDriver")) :: any
local Stage = require(script.Parent:WaitForChild("Stage")) :: any
local Scenes = require(script.Parent:WaitForChild("StageScenes")) :: any

local M = {}

local FADE = 0.55 -- seconds into and out of the dark at a cut
local RAMP = 0.5 -- seconds from full speed down to slow motion, seen by the player
local STEP = "LoadingStage"
local RUN_UP = 0.45 -- world seconds at full speed behind the dark, so that spray and smoke are in the air
local FETCH = 14 -- seconds the models may take before the scene starts anyway

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Every value this screen borrows, with what it has to go back to. If somebody else changes one meanwhile
-- (the server's day, the menu's camera), that newer value is the one that comes back.
type Loan = { inst: any, name: string, want: any, mine: any, theirs: any }

local function borrow(list: { Loan }, inst: Instance?, values: { [string]: any })
	for name, want in if inst then values else {} do
		table.insert(list, { inst = inst, name = name, want = want, mine = nil, theirs = (inst :: any)[name] })
	end
end

local function keep(list: { Loan })
	for _, l in list do
		local now = l.inst[l.name]
		if l.mine == nil or now ~= l.mine then
			if l.mine ~= nil then
				l.theirs = now
			end
			l.inst[l.name] = l.want
			l.mine = l.inst[l.name]
		end
	end
end

local function giveBack(list: { Loan })
	for _, l in list do
		pcall(function()
			l.inst[l.name] = l.theirs
		end)
	end
	table.clear(list)
end

-- The player's hand: -1 .. 1 across and down. Mouse, finger or right stick; left alone, the view comes to
-- rest and drifts by itself.
local function hand(): (() -> Vector2, () -> ())
	local touch, stick, moved = Vector2.zero, Vector2.zero, -10
	local last = Vector2.zero
	local wires = {
		UserInputService.TouchMoved:Connect(function(input)
			local size = Workspace.CurrentCamera.ViewportSize
			touch = Vector2.new(math.clamp(input.Position.X / size.X * 2 - 1, -1, 1), math.clamp(input.Position.Y / size.Y * 2 - 1, -1, 1))
			moved = os.clock()
		end),
		UserInputService.InputChanged:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.Thumbstick2 then
				stick = Vector2.new(input.Position.X, -input.Position.Y)
			end
		end),
	}
	return function(): Vector2
		local now = os.clock()
		local drift = Vector2.new(math.sin(now * 0.23), math.sin(now * 0.31 + 1)) * 0.22
		if stick.Magnitude > 0.12 then
			return stick
		end
		if UserInputService.MouseEnabled then
			local size, mouse = Workspace.CurrentCamera.ViewportSize, UserInputService:GetMouseLocation()
			local at = Vector2.new(math.clamp(mouse.X / size.X * 2 - 1, -1, 1), math.clamp(mouse.Y / size.Y * 2 - 1, -1, 1))
			if (at - last).Magnitude > 0.002 then
				last, moved = at, now
			end
			return if now - moved < 5 then at else at * 0.35 + drift
		end
		return if now - moved < 1.5 then touch else drift
	end, function()
		for _, w in wires do
			w:Disconnect()
		end
	end
end

function M.Play(playerGui: Instance, order: number, light: boolean, ready: () -> ()): any
	local calm = GuiService.ReducedMotionEnabled
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "LoadingStage", true, false, order - 1
	gui.ScreenInsets, gui.ZIndexBehavior, gui.Enabled = Enum.ScreenInsets.None, Enum.ZIndexBehavior.Sibling, false
	gui.Parent = playerGui
	local function full(name: string, z: number): Frame
		local f = Instance.new("Frame")
		f.Name, f.Size, f.BorderSizePixel, f.ZIndex = name, UDim2.fromScale(1, 1), 0, z
		f.BackgroundColor3 = Color3.fromRGB(6, 3, 14)
		f.Parent = gui
		return f
	end
	local key = NumberSequenceKeypoint.new
	local function shade(turn: number, keys: { NumberSequenceKeypoint })
		local g = Instance.new("UIGradient")
		g.Rotation, g.Transparency, g.Parent = turn, NumberSequence.new(keys), full("Shade", 1)
	end
	shade(90, { key(0, 0.5), key(0.14, 0.46), key(0.36, 0.52), key(0.47, 1), key(0.8, 1), key(0.86, 0.4), key(1, 0.15) })
	shade(0, { key(0, 0.7), key(0.16, 1), key(0.84, 1), key(1, 0.7) })
	-- A soft dark patch behind the title. It only comes up while something bright drives through there.
	local back = Instance.new("ImageLabel")
	back.Name, back.BackgroundTransparency, back.Image, back.ImageTransparency = "TitleShade", 1, "rbxassetid://135146667687631", 1
	back.AnchorPoint, back.Position, back.Size, back.ZIndex, back.Parent = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.3), UDim2.fromScale(0.8, 0.62), 2, gui
	local shaded = 0
	local black = full("Black", 5)
	black.BackgroundColor3 = Color3.new()

	local over, running, stage = false, false, nil :: any
	local loans: { Loan } = {}
	local known: { [Instance]: boolean } = {}
	local hidden: { [ScreenGui]: boolean } = {}
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "LoadingGrade"
	local reach, letGo = hand()
	local rain: ParticleEmitter? = nil

	-- Other scripts put up their own effects and screens while the game loads: out of the picture until it ends.
	local function tidy()
		local camera = Workspace.CurrentCamera
		for _, place in { Lighting :: Instance, camera } do
			for _, e in place:GetChildren() do
				if e:IsA("PostEffect") and e ~= grade and not known[e] then
					known[e] = true
					if e:IsA("BloomEffect") and place == Lighting then
						borrow(loans, e, { Intensity = 0.3, Size = 22, Threshold = 1.9 })
					else
						borrow(loans, e, { Enabled = false })
					end
				end
			end
		end
		for _, g in playerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and g ~= gui and g.DisplayOrder < order and g.Name ~= "DriverChoice" then
				hidden[g] = true
				g.Enabled = false
			end
		end
		local drops = Workspace:FindFirstChild("RainEmitter")
		rain = drops and drops:FindFirstChildOfClass("ParticleEmitter")
	end

	local shot, t, sim, since, slowest, count, weak = 1, 0, 0, 0, 0, 0, false
	local lean, push = Vector2.zero, Vector2.zero
	local closing, dark = 0, 0
	local chapter = math.random(#Scenes) -- somebody who comes back sees another one first
	local dev = RunService:IsStudio() and Workspace:GetAttribute("DevScene")
	for i, scene in Scenes do
		if scene.Name == dev then
			chapter = i
		end
	end
	local nextUp: any, preparing = nil, false

	local function start(n: number)
		shot, t, since = n, 0, 0
		sim = stage.Scene.Shots[n].sim - RUN_UP - RAMP * 0.3
		stage:Clear()
	end

	-- The light of a chapter: the same borrowed values, another wish.
	local function wear(scene: any)
		for _, l in loans do
			local list = if l.inst == Lighting then scene.Look elseif l.inst:IsA("Atmosphere") then scene.Air else nil
			if list and list[l.name] ~= nil then
				l.want, l.mine = list[l.name], nil
			end
		end
		for name, value in scene.Grade do
			(grade :: any)[name] = value
		end
	end

	-- Builds chapter `n` and waits for its models and pictures. Nothing pops in.
	local function make(assets: any, rigs: Instance, n: number): any
		-- the player drives; without an avatar in time somebody in a helmet does
		local made = Stage.Build(assets, rigs, if light then 0.5 else 1, Scenes[n], Driver.Fetch(Players.LocalPlayer, 3))
		if not made then
			return nil
		end
		local list, done, began = made.Folder:GetDescendants(), false, os.clock()
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, list)
			done = true
		end)
		while not done and not over and os.clock() - began < FETCH do
			task.wait(0.1)
		end
		if weak then
			made:Lighter()
		end
		return made
	end
	local source: { any } = {}

	local function prepare()
		if preparing or nextUp or over then
			return
		end
		preparing = true
		task.spawn(function()
			local n = chapter % #Scenes + 1
			local ok, made = pcall(make, source[1], source[2], n)
			if ok and made and not over then
				nextUp = { made = made, n = n }
			elseif ok and made then
				made:Destroy()
			end
			preparing = false
		end)
	end

	-- After the last shot of a chapter: the next one if it is ready, else this one once more.
	local function onward()
		if shot < #stage.Scene.Shots then
			start(shot + 1)
			prepare()
			return
		end
		if nextUp then
			stage:Destroy()
			stage, chapter, nextUp = nextUp.made, nextUp.n, nil
			stage.Folder.Parent = Workspace
			wear(stage.Scene)
		else
			prepare()
		end
		start(1)
	end

	local function frame(real: number)
		keep(loans)
		local dt = math.min(real, 0.25)
		local s = stage.Scene.Shots[shot]
		-- One clock for the world: full speed in the dark, then it slams into slow motion.
		local first = s.sim - RAMP * 0.3
		local speed: number
		if sim < first then
			speed = 1
		else
			since += dt
			speed = Stage.SLOW + (1 - Stage.SLOW) * (1 - smooth(since / RAMP)) ^ 3
		end
		sim += dt * speed
		t += if speed < 1 then dt else 0
		stage:Pose(sim, speed)
		if rain then
			rain.TimeScale = speed
		end
		-- The camera leans after the hand like something heavy (a damped spring).
		local goal = if calm then Vector2.zero else reach()
		local w = 7.5
		local left = dt
		while left > 0 do -- small steps: the spring stays calm when a frame takes long
			local h = math.min(left, 1 / 60)
			push += ((goal - lean) * w * w - push * 2 * w) * h
			lean += push * h
			left -= h
		end
		local camera = Workspace.CurrentCamera
		local at, fov = stage:View(s, t, sim, lean, camera.ViewportSize)
		camera.CameraType, camera.CFrame, camera.FieldOfView = Enum.CameraType.Scriptable, at, fov
		shaded += (0.25 + 0.5 * stage:Behind(at, fov, camera.ViewportSize, sim) - shaded) * math.min(dt * 2.5, 1)
		back.ImageTransparency = 1 - shaded
		-- The dark between the shots.
		local veil = if speed >= 1 then 1 else 1 - smooth(since / FADE)
		veil = math.max(veil, smooth((t - (s.length - FADE)) / FADE))
		if closing > 0 then
			dark = math.min(1, dark + dt / closing)
			veil = math.max(veil, smooth(dark))
		elseif t >= s.length then
			onward()
		end
		black.BackgroundTransparency = 1 - veil
		-- A machine that cannot keep up gets less spray and no beam shadows.
		count += 1
		slowest += (real - slowest) * 0.03
		if count == 240 and slowest > 1 / 32 then
			weak = true
			stage:Lighter()
		end
		if count % 20 == 0 then
			tidy()
		end
	end

	local camera = Workspace.CurrentCamera
	local seenBy = { CameraType = camera.CameraType, FieldOfView = camera.FieldOfView, CFrame = camera.CFrame }
	local function stop()
		if not running then
			return
		end
		running = false
		RunService:UnbindFromRenderStep(STEP)
		giveBack(loans)
		grade:Destroy()
		letGo()
		if rain then
			rain.TimeScale = 1
		end
		local cam = Workspace.CurrentCamera
		cam.CameraType, cam.FieldOfView, cam.CFrame = seenBy.CameraType, seenBy.FieldOfView, seenBy.CFrame
		for g in hidden do
			if g.Parent then
				g.Enabled = true
			end
		end
		if stage then
			stage:Destroy()
		end
		if nextUp then
			nextUp.made:Destroy()
			nextUp = nil
		end
	end

	task.spawn(function()
		local ok, err = pcall(function()
			local assets = ReplicatedStorage:WaitForChild("Assets", 20)
			local mine = assets and assets:WaitForChild("Nafis", 10)
			local code = ReplicatedStorage:WaitForChild("Nafis", 20)
			local rigs = code and code:WaitForChild("Rigs", 10)
			if not mine or not rigs then
				return
			end
			for _, name in { "Vehicles", "Traffic", "HighwayHD", "Highway", "Skyline", "City", "Roadside", "ZedCoat" } do
				mine:WaitForChild(name, 10)
			end
			if not game:IsLoaded() then
				game.Loaded:Wait() -- a model that is still arriving would be copied with holes in it
			end
			if over then
				return
			end
			source = { mine, rigs }
			-- Everything in this one chapter first, before the rest of the game.
			stage = make(mine, rigs, chapter)
			if not stage then
				return
			end
			if over then
				stage:Destroy()
				stage = nil
				return
			end
			borrow(loans, Lighting, stage.Scene.Look)
			borrow(loans, Lighting:FindFirstChildOfClass("Atmosphere"), stage.Scene.Air)
			wear(stage.Scene)
			grade.Parent = Lighting
			stage.Folder.Parent = Workspace
			tidy()
			running = true
			start(1)
			gui.Enabled = true
			ready()
			RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 50, frame)
		end)
		if not ok then
			warn("[Loading] 3D scene: " .. tostring(err))
		end
	end)

	local lifted = false
	return {
		Dark = function(seconds: number)
			over = true
			if running then
				closing = math.max(seconds, 0.01)
				task.wait(seconds + 0.05)
				black.BackgroundTransparency = 0
				stop()
			end
		end,
		Lift = function(seconds: number)
			if lifted then
				return
			end
			lifted, over = true, true
			-- The menu is being set up right now: stay dark until frames come evenly again.
			local even, began = 0, os.clock()
			while gui.Enabled and even < 6 and os.clock() - began < 2.5 do
				even = if RunService.RenderStepped:Wait() < 0.06 then even + 1 else 0
			end
			stop()
			if gui.Enabled then
				for _, f in gui:GetChildren() do
					if f ~= black then
						f:Destroy()
					end
				end
				local out = TweenService:Create(black, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 })
				out:Play()
				out.Completed:Wait()
			end
			letGo()
			gui:Destroy()
		end,
	}
end

return M
