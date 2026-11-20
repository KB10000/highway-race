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

-- Star-up banners for the levels the server has no event for (4 = SWAT, 6 = city-wide
-- alert, 7 = army come from Server/Escalation). Each also plays a dispatch radio line.
local STAR_UP: { [number]: { sub: string, radio: string? } } = {
	[1] = { sub = "A cruiser has your plate." },
	[2] = { sub = "Backup is on the way.", radio = "[DISPATCH] Unit 12, assist. Suspect is not stopping." },
	[3] = {
		sub = "Roadblocks and spike strips ahead.",
		radio = "[DISPATCH] Set up roadblocks ahead of the suspect.",
	},
	[5] = {
		sub = "Every patrol in the area is closing in.",
		radio = "[DISPATCH] Air unit is up. All patrols, converge.",
	},
}
local STAR_GOLD = Color3.fromRGB(255, 214, 10)
local STAR_RED = Color3.fromRGB(255, 70, 70)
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

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurEvents"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 60
	gui:SetAttribute("Owner", Names.Owner)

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
	title.RichText = true -- star-up banners colour lit / unlit stars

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
	banner.Position = UDim2.new(0.5, 0, 0, 150)
	title.Position = UDim2.new(0.5, 0, 0, 105)
	subtitle.Position = UDim2.new(0.5, 0, 0, 168)
	radio.Position = UDim2.new(0.5, 0, 0, 205)

	local token = 0
	local function show(text: string, sub: string, color: Color3, seconds: number, flashColor: Color3?)
		token += 1
		local mine = token
		title.Text = text
		title.TextColor3 = color
		titleStroke.Color = Color3.new(0, 0, 0)
		subtitle.Text = sub
		banner.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.75)
		titleScale.Scale = 2.4
		title.Rotation = -4
		title.TextTransparency = 0
		titleStroke.Transparency = 0
		subtitle.TextTransparency = 1
		banner.BackgroundTransparency = 0
		-- The band opens from a line, the title slams in and settles, the subtitle slides up.
		banner.Size = UDim2.fromScale(1, 0)
		TweenService:Create(banner, TweenInfo.new(0.22, Enum.EasingStyle.Quart), { Size = UDim2.new(1, 0, 0, 110) })
			:Play()
		for _, rule in rules do
			rule.BackgroundColor3 = color
			rule.BackgroundTransparency = 0
		end
		TweenService:Create(titleScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		TweenService:Create(title, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
		subtitle.Position = UDim2.new(0.5, 0, 0, 188)
		TweenService
			:Create(subtitle, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.15), {
				Position = UDim2.new(0.5, 0, 0, 168),
				TextTransparency = 0,
			})
			:Play()
		if flashColor and player:GetAttribute(Names.Attributes.ScreenLights) ~= false then
			flash.BackgroundColor3 = flashColor
			flash.BackgroundTransparency = 0.45
			TweenService:Create(flash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
		end
		task.delay(seconds, function()
			if mine ~= token then
				return
			end
			local info = TweenInfo.new(0.5)
			TweenService:Create(title, info, { TextTransparency = 1 }):Play()
			TweenService:Create(titleStroke, info, { Transparency = 1 }):Play()
			TweenService:Create(subtitle, info, { TextTransparency = 1 }):Play()
			TweenService:Create(banner, info, { BackgroundTransparency = 1 }):Play()
			for _, rule in rules do
				TweenService:Create(rule, info, { BackgroundTransparency = 1 }):Play()
			end
		end)
	end

	-- Dispatch radio subtitle under the banner: a burst of static, then the line types out.
	local invasionOn = false
	local radioToken = 0
	local function radioLine(line: string, seconds: number)
		if invasionOn then
			return -- the glitching invasion radio owns the line
		end
		radioToken += 1
		local mine = radioToken
		radio.Visible = true
		task.spawn(function()
			for _, static in { "~ ~ kssshk ~ ~", "", "~ kshh ~" } do
				if mine ~= radioToken then
					return
				end
				radio.Text = static
				task.wait(0.07)
			end
			for n = 1, #line, 2 do
				if mine ~= radioToken then
					return
				end
				radio.Text = string.sub(line, 1, n)
				task.wait(0.025)
			end
			radio.Text = line
			task.wait(seconds)
			if mine == radioToken and not invasionOn then
				radio.Visible = false
			end
		end)
	end

	-- Star-up banner: the stars light one by one (gold, red from 6).
	local function starText(lit: number, max: number): string
		local parts = {}
		for i = 1, max do
			local color = if i > lit then "#3a3a44" elseif i > 5 then `#{STAR_RED:ToHex()}` else `#{STAR_GOLD:ToHex()}`
			table.insert(parts, `<font color="{color}">★</font>`)
		end
		return table.concat(parts, " ")
	end
	local lastStars = 0
	local wantedRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.WantedState) :: RemoteEvent
	wantedRemote.OnClientEvent:Connect(function(state: Names.WantedState)
		local stars = if typeof(state) == "table" and typeof(state.stars) == "number" then state.stars else 0
		local previous = lastStars
		lastStars = stars
		local spec = STAR_UP[stars]
		if stars <= previous or not spec then
			return
		end
		local max = Config.Police.MaxStars
		show(
			starText(previous, max),
			`WANTED LEVEL {stars}  ·  {spec.sub}`,
			STAR_GOLD,
			1.9,
			if stars >= 3 then Color3.fromRGB(255, 60, 60) else nil
		)
		local mine = token
		task.spawn(function()
			for lit = previous + 1, stars do
				task.wait(0.09)
				if mine ~= token then
					return
				end
				title.Text = starText(lit, max)
				titleScale.Scale = 1.15
				TweenService:Create(titleScale, TweenInfo.new(0.12), { Scale = 1 }):Play()
			end
		end)
		if spec.radio then
			radioLine(spec.radio, 2)
		end
	end)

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
		radioToken += 1 -- stop any dispatch line still typing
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
				Color3.fromRGB(40, 90, 255)
			)
			WantedFX.Kick(0.6)
			radioLine("[DISPATCH] SWAT is rolling. Box the suspect in.", 2.5)
		elseif kind == "CityAlert" then
			local who = if typeof(data) == "string" then data else "A driver"
			show(
				"CITY-WIDE ALERT",
				`{who} is at 6 stars. Every unit is out.`,
				Color3.fromRGB(255, 60, 60),
				4,
				Color3.fromRGB(255, 30, 30)
			)
			sound(Config.Audio.SirenSoundId, 0.5, 6)
			if who == player.DisplayName then
				WantedFX.Kick(0.7) -- it's you they're all after
			end
			radioLine("[DISPATCH] All units, all channels: city-wide pursuit.", 2.5)
		elseif kind == "Army" then
			show(
				"THE ARMY IS COMING",
				"Survive long enough and something else will notice...",
				Color3.fromRGB(150, 200, 90),
				3.5,
				Color3.fromRGB(120, 170, 60)
			)
			WantedFX.Kick(0.85)
			radioLine("[ARMY] Command has the pursuit. Clear the highway.", 2.5)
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
				radioLine("[ARMY] Armor in position. Weapons free.", 2)
				WantedFX.Kick(0.5)
			else
				WantedFX.Kick(0.25)
			end
		elseif kind == "Invasion" then
			WantedFX.Kick(1)
			local who = if typeof(data) == "string" then data else "Someone"
			show(
				"ALIENS ARE INVADING",
				`They came for {who}. Look up.`,
				Color3.fromRGB(190, 110, 255),
				5,
				Color3.fromRGB(140, 40, 255)
			)
			sound(Config.Audio.UfoSoundId, 0.6, 5)
			setInvasion(true)
		elseif kind == "InvasionOver" then
			setInvasion(false)
		elseif kind == "Tractor" then
			show(
				"TRACTOR BEAM!",
				"Floor it to break free!",
				Color3.fromRGB(120, 255, 160),
				1.5,
				Color3.fromRGB(90, 255, 140)
			)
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
