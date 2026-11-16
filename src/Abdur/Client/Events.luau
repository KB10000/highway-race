--!strict
-- Big moments on screen (Server/Escalation, Police, PaintShop send them over Abdur_Event):
--   Swat          "SWAT DEPLOYED" slams in (4 stars)
--   CityAlert     everyone: "CITY-WIDE ALERT", sirens wail across the city (6 stars)
--   Army          "THE ARMY IS COMING" (7 stars)
--   Invasion      everyone: "ALIENS ARE INVADING", the sky turns purple, the police radio
--                 glitches; lasts until InvasionOver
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
		FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json"),
		Visible = false,
	})
	radio.Parent = gui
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
		title.TextTransparency = 0
		titleStroke.Transparency = 0
		subtitle.TextTransparency = 0
		banner.BackgroundTransparency = 0
		TweenService:Create(titleScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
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
		end)
	end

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
	local invasionOn = false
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

	remote.OnClientEvent:Connect(function(kind: any, data: any)
		if kind == "Swat" then
			show(
				"SWAT DEPLOYED",
				"They're bringing the vans. Don't get boxed in.",
				Color3.fromRGB(80, 160, 255),
				3,
				Color3.fromRGB(40, 90, 255)
			)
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
		elseif kind == "Army" then
			show(
				"THE ARMY IS COMING",
				"Survive long enough and something else will notice...",
				Color3.fromRGB(150, 200, 90),
				3.5
			)
		elseif kind == "Invasion" then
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
