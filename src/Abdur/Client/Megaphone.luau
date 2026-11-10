--!strict
-- Nafis 2026-11-10 (override, logged in docs/conflicts.md): police PA / dispatch lines.
-- Server -> client Abdur_Megaphone(speaker: Model?, line: string, kind: string):
--   * speaker = a police car: the line plays from the car (text-to-speech through a
--     megaphone-style distortion, when the engine supports it), shows as a bubble over
--     the car, and as a subtitle "POLICE (County Police): ...".
--   * speaker = nil: police dispatch radio, subtitle only ("DISPATCH: ...").
-- Also spins helicopter rotors (tag "PoliceHelicopter", parts named Rotor / TailRotor).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local Config = require(AbdurShared.Config)

local Megaphone = {}

local SUBTITLE_TIME = 3.2
local AGENCY_COLORS = {
	County = Color3.fromRGB(120, 180, 255),
	Sheriff = Color3.fromRGB(230, 190, 110),
	State = Color3.fromRGB(255, 120, 120),
}

local subtitle: TextLabel? = nil
local subtitleToken = 0

local function ensureSubtitle(): TextLabel
	if subtitle and subtitle.Parent then
		return subtitle
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurMegaphone"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -190)
	label.Size = UDim2.new(0.7, 0, 0, 34)
	label.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
	label.BackgroundTransparency = 0.35
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.RichText = true
	label.Visible = false
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = label
	subtitle = label
	return label
end

local function showSubtitle(who: string, color: Color3, line: string)
	local label = ensureSubtitle()
	subtitleToken += 1
	local token = subtitleToken
	label.Text = `<font color="#{color:ToHex()}">{who}:</font> {line}`
	label.Visible = true
	task.delay(SUBTITLE_TIME, function()
		if subtitleToken == token then
			label.Visible = false
		end
	end)
end

-- Speaks `line` from `part` with Roblox text-to-speech through a megaphone distortion.
-- Optional: silently skipped where the audio API isn't available.
local function speak(part: BasePart, line: string)
	pcall(function()
		local tts = Instance.new("AudioTextToSpeech")
		tts.Text = line;
		(tts :: any).VoiceId = "1"
		(tts :: any).Speed = 1.08
		tts.Parent = part
		local distortion = Instance.new("AudioDistortion");
		(distortion :: any).Level = 0.55
		distortion.Parent = part
		local emitter = Instance.new("AudioEmitter")
		emitter.Parent = part
		local w1 = Instance.new("Wire")
		w1.SourceInstance = tts
		w1.TargetInstance = distortion
		w1.Parent = tts
		local w2 = Instance.new("Wire")
		w2.SourceInstance = distortion
		w2.TargetInstance = emitter
		w2.Parent = tts;
		(tts :: any):LoadAsync();
		(tts :: any):Play()
		task.delay(8, function()
			tts:Destroy()
			distortion:Destroy()
			emitter:Destroy()
		end)
	end)
end

function Megaphone.Start()
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Megaphone) :: RemoteEvent
	remote.OnClientEvent:Connect(function(speaker: any, line: any, _kind: any)
		if typeof(line) ~= "string" then
			return
		end
		if typeof(speaker) == "Instance" and speaker:IsA("Model") and speaker.Parent then
			local agency = speaker:GetAttribute(Names.Attributes.Agency)
			local agencyName = "Police"
			local agencyDef = typeof(agency) == "string" and Config.Police.Agencies[agency]
			if agencyDef then
				agencyName = agencyDef.Name
			end
			showSubtitle(`POLICE ({agencyName})`, AGENCY_COLORS[agency] or Color3.fromRGB(150, 190, 255), line)
			local body = speaker.PrimaryPart
			if body then
				pcall(TextChatService.DisplayBubble, TextChatService, body, line)
				speak(body, line)
			end
		else
			showSubtitle("DISPATCH", Color3.fromRGB(140, 255, 160), line)
		end
	end)

	-- Helicopter rotors.
	RunService.RenderStepped:Connect(function(dt)
		for _, heli in CollectionService:GetTagged("PoliceHelicopter") do
			if not heli:IsA("Model") then
				continue
			end
			for _, name in { "Rotor", "TailRotor" } do
				local rotor = heli:FindFirstChild(name, true)
				if rotor and rotor:IsA("BasePart") then
					local axis = if name == "Rotor" then Vector3.yAxis else Vector3.xAxis
					rotor.CFrame = rotor.CFrame * CFrame.fromAxisAngle(axis, dt * (if name == "Rotor" then 28 else 45))
				end
			end
		end
	end)
	local _ = TweenService
end

return Megaphone
