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
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local Config = require(AbdurShared.Config)
local UiKit = require(script.Parent.UiKit)

-- Recorded voice clips (Nafis, Shared/PoliceVoices), keyed by the exact line text.
local voiceLines: { [string]: string } = {}
do
	local module = ReplicatedStorage:FindFirstChild("Shared")
		and ReplicatedStorage.Shared:FindFirstChild("PoliceVoices")
	if module and module:IsA("ModuleScript") then
		local ok, voices = pcall(require, module)
		if ok and typeof(voices) == "table" and typeof(voices.Lines) == "table" then
			voiceLines = voices.Lines
		end
	end
end

local function voiceClip(line: string): string?
	return voiceLines[line]
end

-- Plays a recorded line: from the car (3D, megaphone range) or 2D for the dispatch radio.
-- `onFail` runs if the clip hasn't loaded after 2.5 s (e.g. the asset isn't permitted for
-- this experience): the caller falls back to live TTS.
local function playClip(part: BasePart?, soundId: string, onFail: (() -> ())?)
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = if part then 1.6 else 0.9
	sound.RollOffMinDistance = 30
	sound.RollOffMaxDistance = 380
	sound.Parent = if part then part else SoundService
	sound:Play()
	task.delay(2.5, function()
		if sound.Parent and not sound.IsLoaded then
			sound:Destroy()
			if onFail then
				onFail()
			end
		end
	end)
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	task.delay(15, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local Megaphone = {}

local SUBTITLE_TIME = 3.2
local AGENCY_COLORS = {
	County = Color3.fromRGB(120, 180, 255),
	Sheriff = Color3.fromRGB(230, 190, 110),
	State = Color3.fromRGB(255, 120, 120),
	Swat = Color3.fromRGB(150, 160, 190),
	Army = Color3.fromRGB(170, 200, 110),
}

local subtitle: TextLabel? = nil
local subtitleToken = 0

-- Abdur 2026-11-10 (with Nafis's AI's OK, mail 16:30): the subtitle moved off the touch
-- buttons. Touch devices: top centre right under the score panel (follows its real
-- position); desktop: above the speedometer + gearbox strip. Checked by
-- src/Abdur/Dev/tests/HudLayout.spec.luau on phone, tablet and desktop sizes.
local function placeSubtitle(label: TextLabel)
	-- Everywhere: top centre right under the score / wanted panel (follows its real
	-- position). Desktop used to sit above the speedometer, but there it covered the
	-- radar's trap warning and the player's car (play-test 2026-11-10 16:52).
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("AbdurHud")
	local score = hud and hud:FindFirstChild("Score")
	local scoreBottom = if score and score:IsA("GuiObject") then score.AbsolutePosition.Y + score.AbsoluteSize.Y else 40
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, scoreBottom + 2)
	-- Narrower so it never reaches the side HUD buttons (Nafis play-test 2026-11-12).
	label.Size = if UiKit.IsCompact() then UDim2.new(0.44, 0, 0, 26) else UDim2.new(0.34, 0, 0, 30)
end

local function ensureSubtitle(): TextLabel
	if subtitle and subtitle.Parent then
		return subtitle
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurMegaphone"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 0 -- under the HUD, so its buttons always stay on top and clickable
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local label = Instance.new("TextLabel")
	placeSubtitle(label)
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
	local edge = Instance.new("UIStroke")
	edge.Name = "Edge"
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Thickness = 1
	edge.Parent = label
	subtitle = label
	return label
end

local PA_FONT = Enum.Font.GothamBold
local PA_BACKGROUND = Color3.fromRGB(10, 10, 12)
-- Dispatch radio look: monospace text on a dark green panel, a short static flicker,
-- then the line types out like a radio transmission.
local RADIO_FONT = Enum.Font.Code
local RADIO_BACKGROUND = Color3.fromRGB(8, 22, 12)
local RADIO_CHARS_PER_SECOND = 55

local function showSubtitle(who: string, color: Color3, line: string, radio: boolean?)
	local label = ensureSubtitle()
	placeSubtitle(label) -- the score panel can move (screen resize, rotation)
	subtitleToken += 1
	local token = subtitleToken
	local prefix = `<font color="#{color:ToHex()}">{who}:</font> `
	label.Font = if radio then RADIO_FONT else PA_FONT
	label.BackgroundColor3 = if radio then RADIO_BACKGROUND else PA_BACKGROUND
	-- Radio: a green edge like a handset display; PA: a faint light edge.
	local edge = label:FindFirstChild("Edge") :: UIStroke?
	if edge then
		edge.Color = if radio then Color3.fromRGB(90, 220, 120) else Color3.new(1, 1, 1)
		edge.Transparency = if radio then 0.45 else 0.85
	end
	label.Visible = true
	if radio then
		task.spawn(function()
			-- Squelch: two quick flickers of static before the voice.
			for _, text in { "<i>~ ~ ~ kssshk ~ ~ ~</i>", "", "<i>~ kshh ~</i>" } do
				if subtitleToken ~= token then
					return
				end
				label.Text = prefix .. text
				task.wait(0.07)
			end
			for count = 1, #line do
				if subtitleToken ~= token then
					return
				end
				label.Text = prefix .. string.sub(line, 1, count)
				task.wait(1 / RADIO_CHARS_PER_SECOND)
			end
		end)
	else
		label.Text = prefix .. line
	end
	local duration = SUBTITLE_TIME + if radio then #line / RADIO_CHARS_PER_SECOND else 0
	task.delay(duration, function()
		if subtitleToken == token then
			label.Visible = false
		end
	end)
end

-- Speaks `line` from `part` with Roblox text-to-speech through a megaphone distortion.
-- Optional: silently skipped where the audio API isn't available.
local speaking = false -- one voice line at a time (TTS is rate limited to ~1 request/s)
local warned = false
local function speak(part: BasePart, line: string)
	if speaking then
		return -- the subtitle still shows; skip the voice rather than queue it
	end
	speaking = true
	task.delay(4, function()
		speaking = false
	end)
	local ok, err = pcall(function()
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
	if not ok then
		speaking = false
		if not warned then
			warned = true
			warn(`[Megaphone] voice line failed (subtitle still shown): {err}`)
		end
	end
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
				local clip = voiceClip(line)
				if clip then
					-- Recorded officer voice from the car; TTS if the clip can't load.
					playClip(body, clip, function()
						speak(body, line)
					end)
				else
					speak(body, line) -- no clip for this line: live TTS
				end
			end
		else
			showSubtitle("[DISPATCH]", Color3.fromRGB(140, 255, 160), line, true)
			local clip = voiceClip(line)
			if clip then
				playClip(nil, clip) -- dispatch radio: 2D
			end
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
