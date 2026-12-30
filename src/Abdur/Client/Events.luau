--!strict
-- Big moments on screen (Server/Escalation, Police, PaintShop send them over Abdur_Event):
--   Swat          "SWAT DEPLOYED" slams in (4 stars)
--   CityAlert     everyone: "CITY-WIDE ALERT", sirens wail across the city (6 stars)
--   Army          "THE ARMY IS COMING" (7 stars)
--   Invasion      everyone: "ALIENS ARE INVADING", the sky turns purple, the police radio
--                 glitches; lasts until InvasionOver
--   Tank          a tank rolled out ahead of you (Server/Police): banner + camera kick
--   Tractor       you're caught in the UFO's tractor beam (the lift is applied here: your
--                 client owns your car's physics)
--   Hidden / Disguised / SurvivalReward   small banners from the escape + reward systems
-- Banners respect the "Screen flashes" setting only for the flashing, never the text.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))
local Settings = require(script.Parent.Settings)
local UiKit = require(script.Parent.UiKit)
local WantedFX = require(script.Parent.WantedFX)

local TANK_BANNER_GAP = 20 -- seconds: later tanks in the same chase only kick the camera

local RADIO_GLITCH = {
	"[RADIO] Unit 4 to dispatch... kssshh... what IS that thing?",
	"[RADIO] ...unknown craft over the city... all units... krrzzt...",
	"[RADIO] Dispatch, our instruments are going cr-- kssshh--",
	"[RADIO] It's taking the car! It's lifting the-- zzzrrt...",
}

local Events = {}

function Events.Start()
	local player = Players.LocalPlayer
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Event) :: RemoteEvent

	require(script.Parent:WaitForChild("StrikeFX")).Start(remote)

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurEvents"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 60
	gui:SetAttribute("Owner", Names.Owner)
	local function syncDeathCamera()
		gui.Enabled = player:GetAttribute("DeathCameraActive") ~= true
	end
	player:GetAttributeChangedSignal("DeathCameraActive"):Connect(syncDeathCamera)
	syncDeathCamera()

	local banner = Instance.new("Frame")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.32)
	banner.Size = UDim2.new(1, 0, 0, 110)
	banner.BackgroundColor3 = Color3.new(0, 0, 0)
	banner.BackgroundTransparency = 1
	banner.BorderSizePixel = 0
	banner.Parent = gui
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.25),
		NumberSequenceKeypoint.new(0.8, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = banner
	local title = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.new(0.9, 0, 0, 62),
		Text = "",
		FontFace = UiKit.BoldFont,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTransparency = 1,
	})
	local titleStroke = Instance.new("UIStroke")
	titleStroke.Thickness = 3
	titleStroke.Transparency = 1
	titleStroke.Parent = title
	title.Parent = gui
	local titleScale = Instance.new("UIScale")
	titleScale.Parent = title
	local subtitle = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 74),
		Size = UDim2.new(0.8, 0, 0, 26),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTransparency = 1,
	})
	subtitle.Parent = gui
	local radio = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.new(0.7, 0, 0, 24),
		Text = "",
		TextColor3 = Color3.fromRGB(160, 255, 170),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold),
		Visible = false,
	})
	-- Police-radio subtitle look (matches Client/Megaphone): dark green pill, green edge.
	radio.BackgroundColor3 = Color3.fromRGB(8, 22, 12)
	radio.BackgroundTransparency = 0.2
	radio.AutomaticSize = Enum.AutomaticSize.None
	UiKit.Corner(radio, 8)
	local radioEdge = Instance.new("UIStroke")
	radioEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	radioEdge.Color = Color3.fromRGB(90, 220, 120)
	radioEdge.Transparency = 0.5
	radioEdge.Parent = radio
	local radioPad = Instance.new("UIPadding")
	radioPad.PaddingLeft = UDim.new(0, 10)
	radioPad.PaddingRight = UDim.new(0, 10)
	radioPad.PaddingTop = UDim.new(0, 3)
	radioPad.PaddingBottom = UDim.new(0, 3)
	radioPad.Parent = radio
	radio.Parent = gui

	-- Coloured rules along the top and bottom of the banner (fade at the ends like it).
	local rules: { Frame } = {}
	for i = 1, 2 do
		local rule = Instance.new("Frame")
		rule.Name = if i == 1 then "TopRule" else "BottomRule"
		rule.AnchorPoint = Vector2.new(0, if i == 1 then 0 else 1)
		rule.Position = UDim2.fromScale(0, if i == 1 then 0 else 1)
		rule.Size = UDim2.new(1, 0, 0, 3)
		rule.BorderSizePixel = 0
		rule.BackgroundTransparency = 1
		rule.Parent = banner
		local ruleFade = fade:Clone()
		ruleFade.Parent = rule
		rules[i] = rule
	end
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 0
	flash.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	-- Banners sit inside the top area; anchor them relative to the screen top.
	-- Right under the wanted stars (Client/Hud's top row), slim, so the stars always stay
	-- readable; Hud hides the score, combo and popups while player attribute "HudAlert" is on.
	local compact = UiKit.IsCompact()
	local bandHeight = if compact then 60 else 78
	banner.AnchorPoint = Vector2.new(0.5, 0)
	title.Size = UDim2.new(0.9, 0, 0, if compact then 32 else 44)
	subtitle.Size = UDim2.new(0.8, 0, 0, if compact then 17 else 21)
	local function placeBand(): number
		local inset = GuiService:GetGuiInset().Y
		local hud = gui.Parent and gui.Parent:FindFirstChild("AbdurHud")
		local score = hud and hud:FindFirstChild("Score")
		local wanted = score and score:FindFirstChild("Wanted")
		local top = 10
		if wanted and wanted:IsA("GuiObject") then -- kept clear even before the stars show
			top = wanted.AbsolutePosition.Y + wanted.AbsoluteSize.Y + inset + 4
		end
		if score and score:IsA("GuiObject") then
			radio.Position = UDim2.new(0.5, 0, 0, score.AbsolutePosition.Y + score.AbsoluteSize.Y + inset + 4)
		end
		banner.Position = UDim2.new(0.5, 0, 0, top)
		title.Position = UDim2.new(0.5, 0, 0, top + 5)
		return top + 5 + title.Size.Y.Offset + 3
	end
	placeBand()

	-- Server alerts (SWAT, city-wide, army, invasion) come first: a smaller message that
	-- arrives while one is up waits for it to finish.
	local serverUntil = 0
	local token = 0
	local fading: { Tween } = {} -- a new message stops the last one's fade-out
	local function show(
		text: string,
		sub: string,
		color: Color3,
		seconds: number,
		flashColor: Color3?,
		server: boolean?
	)
		local clock = os.clock()
		if server then
			serverUntil = clock + seconds
		elseif clock < serverUntil then
			task.delay(serverUntil - clock + 0.6, function()
				show(text, sub, color, seconds, flashColor)
			end)
			return
		end
		token += 1
		local mine = token
		for _, tween in fading do
			tween:Cancel()
		end
		table.clear(fading)
		local subtitleY = placeBand()
		player:SetAttribute("HudAlert", true)
		title.Text = text
		title.TextColor3 = color
		titleStroke.Color = Color3.new(0, 0, 0)
		subtitle.Text = sub
		banner.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.75)
		titleScale.Scale = 1.15 -- a small punch; a bigger one covered the stars
		title.TextTransparency = 0
		titleStroke.Transparency = 0
		subtitle.TextTransparency = 1
		banner.BackgroundTransparency = 0
		-- The band opens from a line, the title slams in and settles, the subtitle slides up.
		banner.Size = UDim2.fromScale(1, 0)
		TweenService
			:Create(banner, TweenInfo.new(0.22, Enum.EasingStyle.Quart), { Size = UDim2.new(1, 0, 0, bandHeight) })
			:Play()
		for _, rule in rules do
			rule.BackgroundColor3 = color
			rule.BackgroundTransparency = 0
		end
		TweenService:Create(titleScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		subtitle.Position = UDim2.new(0.5, 0, 0, subtitleY + 10)
		TweenService
			:Create(subtitle, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.15), {
				Position = UDim2.new(0.5, 0, 0, subtitleY),
				TextTransparency = 0,
			})
			:Play()
		if flashColor and player:GetAttribute(Names.Attributes.ScreenLights) ~= false then
			flash.BackgroundColor3 = flashColor
			flash.BackgroundTransparency = 0.75
			TweenService:Create(flash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
		end
		task.delay(seconds, function()
			if mine ~= token then
				return
			end
			local function fadeOut(object: Instance, goal: { [string]: any })
				local tween = TweenService:Create(object, TweenInfo.new(0.5), goal)
				table.insert(fading, tween)
				tween:Play()
			end
			fadeOut(title, { TextTransparency = 1 })
			fadeOut(titleStroke, { Transparency = 1 })
			fadeOut(subtitle, { TextTransparency = 1 })
			fadeOut(banner, { BackgroundTransparency = 1 })
			for _, rule in rules do
				fadeOut(rule, { BackgroundTransparency = 1 })
			end
			task.wait(0.5)
			if mine == token then
				player:SetAttribute("HudAlert", nil)
			end
		end)
	end

	-- The invasion's glitching radio line, under the score rows (star-ups have no banner and no
	-- radio line since 2026-12-20: the stars themselves pop in at the top).
	local invasionOn = false
	local function sound(id: string, volume: number, seconds: number, pitch: number?)
		if id == "" then
			return
		end
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = volume
		s.PlaybackSpeed = pitch or 1
		s.Looped = true
		s.SoundGroup = Settings.GetSoundGroup("Effects")
		s.Parent = SoundService
		s:Play()
		task.delay(seconds, function()
			s:Destroy()
		end)
	end

	-- Invasion sky: a purple tint + dark violet haze, client side only.
	local tint: ColorCorrectionEffect? = nil
	local function setInvasion(on: boolean)
		invasionOn = on
		if on and not tint then
			local effect = Instance.new("ColorCorrectionEffect")
			effect.Name = "AbdurInvasionSky"
			effect.TintColor = Color3.new(1, 1, 1)
			effect.Parent = Lighting
			tint = effect
			TweenService:Create(effect, TweenInfo.new(3), {
				TintColor = Color3.fromRGB(205, 150, 255),
				Saturation = 0.2,
				Contrast = 0.15,
			}):Play()
		elseif not on and tint then
			local effect = tint
			tint = nil
			TweenService
				:Create(effect, TweenInfo.new(3), { TintColor = Color3.new(1, 1, 1), Saturation = 0, Contrast = 0 })
				:Play()
			task.delay(3.1, function()
				effect:Destroy()
			end)
		end
		radio.Visible = on
		if on then
			task.spawn(function()
				local i = 0
				while invasionOn do
					i = i % #RADIO_GLITCH + 1
					local line = RADIO_GLITCH[i]
					-- Type it out with glitches.
					for n = 1, #line do
						if not invasionOn then
							break
						end
						radio.Text = string.sub(line, 1, n)
							.. (if math.random() < 0.3 then string.char(math.random(33, 90)) else "")
						task.wait(0.03)
					end
					radio.Text = line
					task.wait(4)
				end
			end)
		end
	end

	local lastTankBanner = -math.huge
	remote.OnClientEvent:Connect(function(kind: any, data: any)
		if kind == "Swat" then
			show(
				"SWAT DEPLOYED",
				"They're bringing the vans. Don't get boxed in.",
				Color3.fromRGB(80, 160, 255),
				3,
				Color3.fromRGB(40, 90, 255),
				true
			)
			WantedFX.Kick(0.6)
		elseif kind == "CityAlert" then
			local who = if typeof(data) == "string" then data else "A driver"
			show(
				"CITY-WIDE ALERT",
				`{who} is at 6 stars. Every unit is out.`,
				Color3.fromRGB(255, 60, 60),
				4,
				Color3.fromRGB(255, 30, 30),
				true
			)
			sound(Config.Audio.SirenSoundId, 0.5, 6)
			if who == player.DisplayName then
				WantedFX.Kick(0.7) -- it's you they're all after
			end
		elseif kind == "Army" then
			show(
				"THE ARMY IS COMING",
				"Survive long enough and something else will notice...",
				Color3.fromRGB(150, 200, 90),
				3.5,
				Color3.fromRGB(120, 170, 60),
				true
			)
			WantedFX.Kick(0.85)
		elseif kind == "Tank" then
			-- Server/Police: a tank just rolled out ahead of you.
			local now = os.clock()
			if now - lastTankBanner >= TANK_BANNER_GAP then
				lastTankBanner = now
				show(
					"TANK AHEAD",
					"Armor on the road. Swerve!",
					Color3.fromRGB(200, 210, 120),
					2.2,
					Color3.fromRGB(255, 160, 60)
				)
				WantedFX.Kick(0.5)
			else
				WantedFX.Kick(0.25)
			end
		elseif kind == "Invasion" then
			WantedFX.Kick(1)
			local who = if typeof(data) == "string" then data else "Someone"
			show(
				"ALIENS ARE INVADING",
				if who == player.DisplayName then "Dodge the red rings. A second tractor hit takes your car." else `They came for {who}. Look up.`,
				Color3.fromRGB(190, 110, 255),
				5,
				Color3.fromRGB(140, 40, 255),
				true
			)
			sound(Config.Audio.UfoSoundId, 0.6, 5)
			setInvasion(true)
		elseif kind == "InvasionOver" then
			setInvasion(false)
		elseif kind == "AlienAim" and typeof(data) == "table" then
			-- This alert must never queue behind a cosmetic announcement.
			local left = data.impact - workspace:GetServerTimeNow()
			if left <= 0 then return end
			local tracking = data.lock > workspace:GetServerTimeNow()
			local label = if data.tractor then "TRACTOR LOCK" else "LASER STRIKE"
			local advice = if data.tractor and data.last then "Last chance! Change lanes or brake." else "Change lanes or brake to clear the ring."
			local red = Color3.fromRGB(255, 70, 94)
			show(if tracking then "TRACKING YOU" else label,
				if tracking then "Wait for red, then dodge." else advice,
				if tracking then Color3.fromRGB(207, 142, 255) else red, left, nil, true)
			local mine = token
			task.spawn(function()
				while token == mine and invasionOn do
					local now = workspace:GetServerTimeNow()
					if now >= data.impact then break end
					if now >= data.lock then
						if tracking then
							tracking = false
							title.TextColor3 = red
							banner.BackgroundColor3 = Color3.fromRGB(59, 8, 26)
							subtitle.Text = advice
						end
						title.Text = string.format("%s   %.1fs", label, data.impact - now)
					end
					task.wait(.05)
				end
			end)
		elseif kind == "TractorResult" then
			if data then
				show("BEAM HIT", "Dodge the next lock or get abducted.", Color3.fromRGB(255, 88, 112), 1.7, nil, true)
			else
				show("LOCK BROKEN", "Two laser shots incoming.", Color3.fromRGB(99, 245, 224), 1.55, nil, true)
			end
		elseif kind == "AlienLost" then
			show("SIGNAL LOST", "Keep moving.", Color3.fromRGB(99, 245, 224), .95, nil, true)
		elseif kind == "UfoClear" then
			show("UFO EVADED", "Signal clear. The chase continues.", Color3.fromRGB(99, 245, 224), 2, nil, true)
		elseif kind == "Abducted" then
			show("ABDUCTED", "The second beam caught you.", Color3.fromRGB(255, 64, 98), 1.2, nil, true)
		elseif kind == "WorldEvent" and typeof(data) == "table" then
			-- Server/WorldEvents: a supply drop or a street race for the whole server
			show(data.title, data.sub, Color3.fromRGB(255, 190, 60), 4, nil, true)
		elseif kind == "DoorWanted" then
			-- Server/Interiors: building doors stay shut while you're wanted
			show("DOOR LOCKED", "Lose the cops first.", Color3.fromRGB(255, 90, 80), 2, Color3.fromRGB(255, 60, 60))
		elseif kind == "Hidden" then
			show("HIDING", "Out of sight under cover. Stay still.", Color3.fromRGB(200, 200, 210), 1.8)
		elseif kind == "SafeZone" then
			show(
				"SAFE ZONE",
				"The cops can't follow you in here. Lie low until the heat dies down.",
				Color3.fromRGB(60, 220, 120),
				2.8,
				Color3.fromRGB(40, 200, 100)
			)
		elseif kind == "Disguised" then
			show(
				"DISGUISED",
				"New paint, new car. The cops lost track.",
				Color3.fromRGB(255, 214, 10),
				2.5,
				Color3.fromRGB(255, 220, 80)
			)
		elseif kind == "SurvivalReward" and typeof(data) == "table" then
			show(
				`SURVIVED {data.time or ""}`,
				`+{UiKit.FormatCash(data.cash or 0)}  ·  +{data.xp or 0} XP`,
				Color3.fromRGB(255, 214, 10),
				2.2
			)
		elseif kind == "Unlock" and typeof(data) == "string" then
			show("UNLOCKED", data, Color3.fromRGB(255, 190, 40), 3, Color3.fromRGB(255, 200, 60))
		end
	end)

	-- Tractor beam lift on your own car (the server marks the car AbdurTractor).
	local lift: VectorForce? = nil
	RunService.Heartbeat:Connect(function()
		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		if not car or not body then
			return
		end
		local held = car:GetAttribute("AbdurTractor") == true
		if held and not lift then
			local attachment = Instance.new("Attachment")
			attachment.Name = "AbdurTractorLift"
			attachment.Parent = body
			local force = Instance.new("VectorForce")
			force.Attachment0 = attachment
			force.RelativeTo = Enum.ActuatorRelativeTo.World
			force.ApplyAtCenterOfMass = true
			force.Parent = body
			lift = force
		end
		if lift then
			if lift.Parent ~= body then
				lift = nil
				return
			end
			lift.Force = if held
				then Vector3.new(0, body.AssemblyMass * workspace.Gravity * Config.Aliens.Lift, 0)
				else Vector3.zero
		end
	end)
end

return Events
