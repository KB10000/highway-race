--!strict
-- Abdur's HUD: speedometer (bottom-centre), score + combo (top-centre) and score popups.
-- Built in code so it lives in Git; sizes use Scale with pixel limits so it fits phones.
-- Never touches the camera (FieldOfView/CameraType belong to Nafis's CarCamera) and binds
-- no keys (C / ButtonY are the camera toggle).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local Config = require(AbdurShared.Config)
local ScoreMath = require(AbdurShared.ScoreMath)
local PoliceMath = require(AbdurShared.PoliceMath)
local Settings = require(script.Parent.Settings)
local Speedo = require(script.Parent.Speedo)
local ShieldButton = require(script.Parent.ShieldButton)
local UiKit = require(script.Parent.UiKit)
local Moments = require(script.Parent.Moments)

local Units = Contract.Units

local COLORS = {
	Text = Color3.fromRGB(255, 255, 255),
	Stroke = Color3.fromRGB(0, 0, 0),
	Panel = Color3.fromRGB(12, 20, 34),
	Accent = Color3.fromRGB(255, 214, 10),
	Combo = Color3.fromRGB(255, 140, 26),
	Bad = Color3.fromRGB(255, 64, 64),
	Good = Color3.fromRGB(64, 220, 110),
	Muted = Color3.fromRGB(190, 196, 210), -- secondary lines (chase stats)
}

local NITRO_COLOR = Color3.fromRGB(60, 200, 255)
local STAR_OFF = Color3.fromRGB(70, 70, 82) -- unlit wanted star
local SIREN_BLUE = Color3.fromRGB(70, 130, 255)
-- BUSTED / ESCAPED card timing. Nafis's Client/LobbyFade reads RESULT_CARD_UNTIL and holds
-- the station title card until then (sequencing checked in Dev/tests/HudLayout.spec.luau).
local RESULT_CARD_UNTIL = "ResultCardUntil"
local RESULT_CARD_TIME = 3
local RESULT_CARD_OUT = 0.2
local STRIP_TIME = 2 -- the small ESCAPED strip during a mission
local STRIP_HEIGHT = 40
local STRIP_GAP = 6
local BAR_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- Police tiers shown under the agency name (by display name from WantedState.agency).
local AGENCY_TIERS: { [string]: { name: string, color: Color3 } } = {
	["County Police"] = { name = "EASY", color = Color3.fromRGB(90, 220, 120) },
	["Sheriff's Office"] = { name = "NORMAL", color = Color3.fromRGB(255, 200, 60) },
	["State Police"] = { name = "HARD", color = Color3.fromRGB(255, 90, 70) },
	SWAT = { name = "EXTREME", color = Color3.fromRGB(255, 60, 60) },
	Army = { name = "EXTREME", color = Color3.fromRGB(255, 60, 60) },
}

local POPUP_COLORS: { [Names.PopupKind]: Color3 } = {
	NearMiss = COLORS.Accent,
	Combo = COLORS.Combo,
	ComboLost = COLORS.Bad,
	Banked = COLORS.Good,
	RunLost = COLORS.Bad,
	Spiked = COLORS.Bad,
	Drift = COLORS.Combo,
	Takedown = COLORS.Bad,
	Boom = COLORS.Combo,
	Smash = COLORS.Text,
	Air = COLORS.Good,
	Survive = COLORS.Accent,
	LevelUp = COLORS.Accent,
	Mission = COLORS.Good,
	Achievement = COLORS.Accent,
}

local MAX_POPUPS = 3
local POPUP_LIFETIME = 1.2
local CAR_LOOKUP_INTERVAL = 0.5

local Hud = {}

-- Leave the glass readable over headlights without outlining every gauge in black.
local function clusterGlass(frame: Frame, radius: number)
	UiKit.Glass(frame, radius)
	frame.BackgroundTransparency = 0.14
	local edge = frame:FindFirstChild("Edge")
	if edge and edge:IsA("UIStroke") then
		edge.Color = Color3.fromRGB(190, 213, 255)
		edge.Thickness = 1
		edge.Transparency = 0.64
	end
end

local function formatNumber(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return if n < 0 then "-" .. formatted else formatted
end

local function formatMultiplier(m: number): string
	return if m == math.floor(m) then `x{m}` else string.format("x%.1f", m)
end

-- Modern, clean type (Nafis's "realistic world, not cartoony" brief): Roblox's Builder
-- Sans in bold, with a soft outline that keeps text readable over a bright sky.
local HUD_FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

local function label(props: { [string]: any }): TextLabel
	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.FontFace = HUD_FONT
	textLabel.TextColor3 = COLORS.Text
	textLabel.TextScaled = true
	textLabel.TextStrokeTransparency = 1
	for key, value in props do
		(textLabel :: any)[key] = value
	end
	-- A real outline (UIStroke) so text reads over bright sky and buildings (play-test
	-- screenshots 2026-11-11: the old 75%-transparent text stroke was too faint).
	local outline = Instance.new("UIStroke")
	outline.Name = "Outline"
	outline.Color = COLORS.Stroke
	outline.Thickness = 1.6
	outline.Transparency = 0.35
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Parent = textLabel
	return textLabel
end

-- Rounded corners plus a hairline light edge on glass-like panels.
local function corner(parent: Instance, radius: number)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
	if parent:IsA("Frame") and parent.BackgroundTransparency < 1 and radius >= 10 then
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = Color3.new(1, 1, 1)
		edge.Transparency = 0.85
		edge.Thickness = 1
		edge.Parent = parent
	end
end

local function sizeLimit(parent: Instance, min: Vector2, max: Vector2): UISizeConstraint
	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = min
	constraint.MaxSize = max
	constraint.Parent = parent
	return constraint
end

local function popupText(popup: Names.ScorePopup): string
	if popup.kind == "NearMiss" then
		return `NEAR MISS +{formatNumber(popup.points)}`
	elseif popup.kind == "Combo" then
		return `{popup.labels[1] or "COMBO"} +{formatNumber(popup.points)}`
	elseif popup.kind == "ComboLost" then
		return "CRASH! COMBO LOST"
	elseif popup.kind == "Banked" then
		return `BANKED +${formatNumber(popup.points)}`
	elseif popup.kind == "Spiked" then
		return "SPIKED!"
	elseif popup.kind == "Smash" then
		return `SMASH  +{formatNumber(popup.points)}`
	elseif popup.kind == "Air" then
		return `BIG AIR {popup.labels[1] or ""}  +{formatNumber(popup.points)}`
	elseif popup.kind == "Boom" then
		return `BOOM!  +{formatNumber(popup.points)}`
	elseif popup.kind == "LevelUp" then
		return `{popup.labels[1] or "LEVEL UP"}!  +${formatNumber(popup.points)}`
	elseif popup.kind == "Mission" then
		return `MISSION DONE  +${formatNumber(popup.points)}`
	elseif popup.kind == "Achievement" then
		return `ACHIEVEMENT  +${formatNumber(popup.points)}`
	elseif popup.kind == "Takedown" then
		return `TAKEDOWN +{formatNumber(popup.points)}`
	elseif popup.kind == "Drift" then
		return `DRIFT +{formatNumber(popup.points)}`
	elseif popup.kind == "Survive" then
		return `SURVIVED {popup.labels[1] or ""}  +{formatNumber(popup.points)}`
	else
		return `RUN LOST -{formatNumber(popup.points)}`
	end
end

function Hud.Start()
	local player = Players.LocalPlayer
	local remotes = AbdurShared:WaitForChild("Remotes")
	local scoreStateRemote = remotes:WaitForChild(Names.Remotes.ScoreState) :: RemoteEvent
	local scorePopupRemote = remotes:WaitForChild(Names.Remotes.ScorePopup) :: RemoteEvent
	local wantedRemote = remotes:WaitForChild(Names.Remotes.WantedState) :: RemoteEvent
	local chaseResultRemote = remotes:WaitForChild(Names.Remotes.ChaseResult) :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurHud"
	UiKit.HideWhenBusy(gui) -- hidden under the main menu, a big panel or the tuning screen
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Owner", Names.Owner)

	-- Speedometer (bottom-centre, Client/Speedo). Kept away from the bottom-right corner, where
	-- Nafis's CarCamera puts its touch button, and the bottom-left thumbstick on phones.
	local speedo = Speedo.new(gui)
	local speedPanel = speedo.frame
	local updateShield = ShieldButton.new(gui, speedPanel)

	-- SLIPSTREAM tag, above the speedometer, while Nafis's slingshot is charged (car attribute
	-- "Slipstream", set locally by his car controller). Pulses while on.
	local slipTag = label({
		Name = "Slipstream",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -44),
		Size = UDim2.new(1, 0, 0, 22),
		Text = "SLIPSTREAM",
		TextColor3 = NITRO_COLOR,
		Visible = false,
	})
	slipTag.FontFace = UiKit.BoldFont
	slipTag.Parent = speedPanel

	-- Cash pill, right of the speedometer (bottom half): the player's bank from Nafis's
	-- leaderstats.Cash (the player list is hidden on phones). Counts up/down smoothly and
	-- flashes green on a gain. Mirrored in Dev/tests/HudLayout.spec.luau.
	local cashPill = Instance.new("Frame")
	cashPill.Name = "Cash"
	cashPill.Size = UDim2.fromScale(0.44, 0.33)
	cashPill.BackgroundColor3 = COLORS.Panel
	cashPill.BackgroundTransparency = 0.3
	cashPill.Visible = false
	cashPill.Parent = speedPanel
	clusterGlass(cashPill, 8)
	UiKit.DropShadow(cashPill, 8, 2)
	local cashValue = label({
		Name = "Value",
		Position = UDim2.fromScale(0.08, 0.12),
		Size = UDim2.fromScale(0.84, 0.76),
		Text = "$0",
		TextColor3 = COLORS.Good,
	})
	cashValue.Parent = cashPill
	local cashPunch = Instance.new("UIScale")
	cashPunch.Parent = cashPill
	task.spawn(function()
		local stats = player:WaitForChild("leaderstats", 60)
		local cash = stats and stats:WaitForChild("Cash", 30)
		if not cash or not cash:IsA("ValueBase") then
			return
		end
		local function read(): number
			return tonumber((cash :: any).Value) or 0
		end
		local shown = read()
		UiKit.CountTo(cashValue, shown, function(v)
			return UiKit.FormatCash(v)
		end)
		cashPill.Visible = true
		cash.Changed:Connect(function()
			local value = read()
			if value > shown then
				cashPunch.Scale = 1.15
				TweenService:Create(cashPunch, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				cashValue.TextColor3 = COLORS.Text
				TweenService:Create(cashValue, TweenInfo.new(0.6), { TextColor3 = COLORS.Good }):Play()
			end
			shown = value
			UiKit.CountTo(cashValue, value, function(v)
				return UiKit.FormatCash(v)
			end, 0.8)
		end)
	end)

	-- Score + combo (top-centre)
	local scorePanel = Instance.new("Frame")
	scorePanel.Name = "Score"
	scorePanel.AnchorPoint = Vector2.new(0.5, 0)
	-- Nafis 2026-11-10: moved up into the top-bar row (centre is free there).
	scorePanel.Position = UDim2.new(0.5, 0, 0, -50)
	scorePanel.Size = UDim2.fromScale(0.3, 0.2)
	scorePanel.BackgroundTransparency = 1
	scorePanel.Parent = gui
	local scoreLimit = sizeLimit(scorePanel, Vector2.new(200, 90), Vector2.new(420, 190))

	-- Narrow screens (portrait phones, under 500 px): a slimmer score panel, and the
	-- speedometer lifted above the touch controls (thumbstick, DRIFT, gear buttons).
	-- Mirrored in Dev/tests/HudLayout.spec.luau.
	local function applyWidth()
		local camera = workspace.CurrentCamera
		local narrow = camera ~= nil and camera.ViewportSize.X < 500
		scoreLimit.MinSize = if narrow then Vector2.new(160, 90) else Vector2.new(200, 90)
		speedPanel.Position = if narrow then UDim2.new(0.5, 24, 1, -306) else UDim2.new(0.5, 0, 1, -16)
		-- The cash pill has no room beside the gauge on a narrow screen: under it.
		cashPill.AnchorPoint = if narrow then Vector2.new(0.5, 0) else Vector2.new(0, 1)
		cashPill.Position = if narrow then UDim2.new(0.5, 0, 1, 4) else UDim2.new(1, 8, 1, 0)
	end
	applyWidth()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyWidth)
	end

	-- Driver's view, every car: the gauge would cover the steering wheel, so it moves to the bottom
	-- right with the cash pill still on screen. Not on touch screens: their buttons are there.
	-- (Nafis's CockpitHud places it itself in cars with a CarRig; its CockpitScale marks that.)
	local function placeGauge()
		local camera = workspace.CurrentCamera
		if not camera or camera.ViewportSize.X < 500 or speedPanel:FindFirstChild("CockpitScale") then
			return
		end
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local spot = if player:GetAttribute("CarView") == "FirstPerson" and not touch
			then UDim2.new(1, -math.ceil(speedPanel.AbsoluteSize.X * 0.94) - 24, 1, -16)
			else UDim2.new(0.5, 0, 1, -16)
		if speedPanel.Position ~= spot then
			speedPanel.Position = spot
		end
	end

	-- From the top (Abdur 2026-12-20): wanted stars, then alerts (Client/Events puts them right
	-- under the stars and sets player attribute "HudAlert"), then score + combo in RunRows.
	local runRows = Instance.new("Frame")
	runRows.Name = "RunRows"
	runRows.Size = UDim2.fromScale(1, 1)
	runRows.BackgroundTransparency = 1
	runRows.Parent = scorePanel

	local scoreValue = label({
		Name = "Value",
		Size = UDim2.fromScale(1, 0.33),
		Text = "0",
	})
	scoreValue.TextTransparency = 0.05
	scoreValue.Parent = runRows
	local scoreFontSize = Instance.new("UITextSizeConstraint")
	scoreFontSize.MaxTextSize = 33
	scoreFontSize.Parent = scoreValue
	-- Score punch: a little bump each time the run score goes up.
	local scorePunch = Instance.new("UIScale")
	scorePunch.Parent = scoreValue
	local shownScore = 0

	local comboFrame = Instance.new("Frame")
	comboFrame.Name = "Combo"
	comboFrame.Position = UDim2.fromScale(0, 0.34)
	comboFrame.Size = UDim2.fromScale(1, 0.32)
	comboFrame.BackgroundTransparency = 1
	comboFrame.Visible = false
	comboFrame.Parent = runRows

	local comboText = label({
		Name = "Text",
		Size = UDim2.fromScale(1, 0.7),
		Text = "",
		TextColor3 = COLORS.Combo,
	})
	comboText.Parent = comboFrame

	local timerBack = Instance.new("Frame")
	timerBack.Name = "Timer"
	timerBack.AnchorPoint = Vector2.new(0.5, 0)
	timerBack.Position = UDim2.fromScale(0.5, 0.78)
	timerBack.Size = UDim2.fromScale(0.6, 0.16)
	timerBack.BackgroundColor3 = COLORS.Panel
	timerBack.BackgroundTransparency = 0.4
	timerBack.Parent = comboFrame
	corner(timerBack, 4)

	local timerFill = Instance.new("Frame")
	timerFill.Name = "Fill"
	timerFill.Size = UDim2.fromScale(1, 1)
	timerFill.BackgroundColor3 = COLORS.Combo
	timerFill.Parent = timerBack
	corner(timerFill, 4)

	-- Wanted stars + evade / bust bar (top row, above everything)
	local wantedFrame = Instance.new("Frame")
	wantedFrame.Name = "Wanted"
	wantedFrame.Position = UDim2.fromScale(0, 0)
	wantedFrame.Size = UDim2.fromScale(1, 0.32)
	wantedFrame.BackgroundTransparency = 1
	wantedFrame.Visible = false
	wantedFrame.Parent = scorePanel

	local starLabels: { TextLabel } = {}
	-- Five stars; 6-7 (SWAT, the army) join the row once 5 have been held for a while.
	local function starPlace(i: number, count: number): UDim2
		return UDim2.fromScale(0.5 + (i - (count + 1) / 2) * 0.085, 0.34)
	end
	for i = 1, Config.Police.MaxStars do
		local star = label({
			Name = `Star{i}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = starPlace(i, 5),
			Visible = i <= 5,
			Size = UDim2.fromScale(0.085, 0.68),
			Text = "★",
			TextColor3 = STAR_OFF,
			TextTransparency = 0.35,
		})
		star.Parent = wantedFrame
		local pop = Instance.new("UIScale")
		pop.Name = "Pop"
		pop.Parent = star
		starLabels[i] = star
	end
	local shownStars = 0
	local starsInRow = 5

	-- Who's chasing: the most senior agency on the player, right of the stars.
	local agencyLabel = label({
		Name = "Agency",
		-- Two lines (agency, then EASY/NORMAL/HARD + heat bonus). Wider than the space right of
		-- the stars (it hangs out past the panel into empty sky): at 0.2 wide "SHERIFF'S
		-- OFFICE" wrapped onto three tiny lines (screenshot 2026-11-11).
		Position = UDim2.fromScale(0.82, -0.12),
		Size = UDim2.fromScale(0.38, 1.0),
		Text = "",
		TextColor3 = COLORS.Text,
		TextTransparency = 0.15,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	agencyLabel.RichText = true -- the tier (EASY / NORMAL / HARD) is coloured
	local agencySize = Instance.new("UITextSizeConstraint")
	agencySize.MaxTextSize = 16
	agencySize.Parent = agencyLabel
	agencyLabel.Parent = wantedFrame

	-- SAFE ZONE pill under the score panel while the car is in a safe haven (spawn lobbies:
	-- police can't reach you there and a chase ends as an escape). Server/Police sets the
	-- player attribute from Nafis's SafeZones.
	local safePill = label({
		Name = "SafeZone",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.7),
		Size = UDim2.fromScale(0.42, 0.2),
		Text = "SAFE ZONE",
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color3.fromRGB(40, 170, 90),
		BackgroundTransparency = 0.15,
		Visible = player:GetAttribute(Names.Attributes.InSafeZone) == true,
	})
	corner(safePill, 8)
	safePill.Parent = runRows
	UiKit.DropShadow(safePill, 8, 2)
	player:GetAttributeChangedSignal(Names.Attributes.InSafeZone):Connect(function()
		safePill.Visible = player:GetAttribute(Names.Attributes.InSafeZone) == true
	end)

	-- Chase clock, left of the stars (survival milestones pay a bonus).
	local chaseClock = label({
		Name = "ChaseClock",
		Position = UDim2.fromScale(0, 0.05),
		Size = UDim2.fromScale(0.2, 0.55),
		Text = "",
		TextColor3 = COLORS.Text,
		TextTransparency = 0.15,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	chaseClock.Parent = wantedFrame

	-- Heat towards the next star (thin, just under the stars).
	local heatBack = Instance.new("Frame")
	heatBack.Name = "Heat"
	heatBack.AnchorPoint = Vector2.new(0.5, 0)
	heatBack.Position = UDim2.fromScale(0.5, 0.66)
	heatBack.Size = UDim2.fromScale(0.6, 0.07)
	heatBack.BackgroundColor3 = COLORS.Panel
	heatBack.BackgroundTransparency = 0.4
	heatBack.BorderSizePixel = 0
	heatBack.Parent = wantedFrame

	local heatFill = Instance.new("Frame")
	heatFill.Name = "Fill"
	heatFill.Size = UDim2.fromScale(0, 1)
	heatFill.BackgroundColor3 = COLORS.Combo
	heatFill.BorderSizePixel = 0
	heatFill.Parent = heatBack

	local chaseBarBack = Instance.new("Frame")
	chaseBarBack.Name = "ChaseBar"
	chaseBarBack.AnchorPoint = Vector2.new(0.5, 0)
	chaseBarBack.Position = UDim2.fromScale(0.5, 0.76)
	chaseBarBack.Size = UDim2.fromScale(0.6, 0.18)
	chaseBarBack.BackgroundColor3 = COLORS.Panel
	chaseBarBack.BackgroundTransparency = 0.4
	chaseBarBack.Visible = false
	chaseBarBack.Parent = wantedFrame
	corner(chaseBarBack, 4)

	local chaseBarFill = Instance.new("Frame")
	chaseBarFill.Name = "Fill"
	chaseBarFill.Size = UDim2.fromScale(0, 1)
	chaseBarFill.Parent = chaseBarBack
	corner(chaseBarFill, 4)

	-- Chase result card (centre): BUSTED / ESCAPED
	local resultCard = Instance.new("Frame")
	resultCard.Name = "ChaseResult"
	resultCard.AnchorPoint = Vector2.new(0.5, 0.5)
	resultCard.Position = UDim2.fromScale(0.5, 0.5)
	resultCard.Size = UDim2.fromScale(0.5, 0.33)
	resultCard.BackgroundColor3 = COLORS.Panel
	resultCard.BackgroundTransparency = 0.25
	resultCard.Visible = false
	resultCard.ZIndex = 10
	-- Own ScreenGui above Nafis's LobbyFade black (DisplayOrder 50): a bust respawns the car
	-- at once, so BUSTED plays on the black and LobbyFade holds its station title until
	-- the card is gone (player attribute RESULT_CARD_UNTIL, os.clock() time).
	local resultGui = Instance.new("ScreenGui")
	resultGui.Name = "AbdurChaseResult"
	resultGui.ResetOnSpawn = false
	resultGui.DisplayOrder = 51
	resultGui:SetAttribute("Owner", Names.Owner)
	UiKit.HideInMenu(resultGui)
	resultGui.Parent = player:WaitForChild("PlayerGui")
	resultCard.Parent = resultGui
	UiKit.Glass(resultCard, 16)
	sizeLimit(resultCard, Vector2.new(260, 150), Vector2.new(640, 330))
	UiKit.DropShadow(resultCard, 16, 5)
	local resultEdge = resultCard:FindFirstChild("Edge") :: UIStroke
	resultEdge.Thickness = 2
	local resultPop = Instance.new("UIScale")
	resultPop.Parent = resultCard
	-- Coloured band across the top of the card (red BUSTED / green ESCAPED).
	local resultBand = Instance.new("Frame")
	resultBand.Name = "Band"
	resultBand.Size = UDim2.new(1, 0, 0, 6)
	resultBand.BorderSizePixel = 0
	resultBand.ZIndex = 11
	resultBand.Parent = resultCard
	corner(resultBand, 3)

	local resultTitle = label({
		Name = "Title",
		Position = UDim2.fromScale(0.05, 0.05),
		Size = UDim2.fromScale(0.9, 0.38),
		Text = "",
		ZIndex = 11,
	})
	resultTitle.Parent = resultCard
	local resultTitleOutline = resultTitle:FindFirstChild("Outline") :: UIStroke
	resultTitleOutline.Thickness = 3
	resultTitleOutline.Transparency = 0
	local resultStamp = Instance.new("UIScale")
	resultStamp.Parent = resultTitle

	local resultDetail = label({
		Name = "Detail",
		Position = UDim2.fromScale(0.05, 0.44),
		Size = UDim2.fromScale(0.9, 0.18),
		Text = "",
		ZIndex = 11,
	})
	resultDetail.Parent = resultCard

	-- Chase stats line: TOP 182 MPH · 14 NEAR MISSES · 2 COPS WRECKED · SPIKED
	local resultStats = label({
		Name = "Stats",
		Position = UDim2.fromScale(0.05, 0.64),
		Size = UDim2.fromScale(0.9, 0.14),
		Text = "",
		TextColor3 = COLORS.Muted,
		ZIndex = 11,
	})
	resultStats.Parent = resultCard

	-- Where the points came from: NEAR MISS 4,200 · DRIFT 1,100 · SMASH 360 (biggest first)
	local resultBreakdown = label({
		Name = "Breakdown",
		Position = UDim2.fromScale(0.05, 0.8),
		Size = UDim2.fromScale(0.9, 0.13),
		Text = "",
		TextColor3 = COLORS.Accent,
		ZIndex = 11,
	})
	resultBreakdown.Parent = resultCard

	-- On a mission the job goes on: ESCAPED is a thin strip under the score for a moment, not a
	-- card over the road (Abdur 2026-12-24).
	local resultLimit = resultCard:FindFirstChildWhichIsA("UISizeConstraint") :: UISizeConstraint
	local fullMin, fullMax = resultLimit.MinSize, resultLimit.MaxSize
	local stripShown = false
	local function layoutResult(strip: boolean)
		stripShown = strip
		resultStats.Visible = not strip
		resultBreakdown.Visible = not strip
		if strip then
			resultLimit.MinSize, resultLimit.MaxSize = Vector2.zero, Vector2.new(math.huge, math.huge)
			resultCard.AnchorPoint = Vector2.new(0.5, 0)
			resultCard.Position =
				UDim2.new(0.5, 0, 0, scorePanel.AbsolutePosition.Y + scorePanel.AbsoluteSize.Y + STRIP_GAP)
			resultCard.Size = UDim2.fromOffset(340, STRIP_HEIGHT)
			resultTitle.Position, resultTitle.Size = UDim2.fromScale(0.04, 0.24), UDim2.fromScale(0.36, 0.6)
			resultDetail.Position, resultDetail.Size = UDim2.fromScale(0.43, 0.3), UDim2.fromScale(0.53, 0.48)
			resultBand.Size = UDim2.new(1, 0, 0, 3)
		else
			resultLimit.MinSize, resultLimit.MaxSize = fullMin, fullMax
			resultCard.AnchorPoint = Vector2.new(0.5, 0.5)
			resultCard.Position = UDim2.fromScale(0.5, 0.5)
			resultCard.Size = UDim2.fromScale(0.5, 0.33)
			resultTitle.Position, resultTitle.Size = UDim2.fromScale(0.05, 0.05), UDim2.fromScale(0.9, 0.38)
			resultDetail.Position, resultDetail.Size = UDim2.fromScale(0.05, 0.44), UDim2.fromScale(0.9, 0.18)
			resultBand.Size = UDim2.new(1, 0, 0, 6)
		end
	end

	-- Popups: a small stack high up, under the score panel and the megaphone subtitle row
	-- (Megaphone.placeSubtitle), newest on top. Nafis's play-test 2026-11-10 17:12: lower
	-- down they covered the road ahead. Checked by Dev/tests/HudLayout.spec.luau.
	local popupArea = Instance.new("Frame")
	popupArea.Name = "Popups"
	popupArea.AnchorPoint = Vector2.new(0.5, 0)
	popupArea.BackgroundTransparency = 1
	popupArea.Parent = gui
	local function placePopups()
		local compact = UiKit.IsCompact()
		local subtitleHeight = if compact then 26 else 30
		local itemHeight = if compact then 24 else 34
		-- Same measure as Megaphone.placeSubtitle, so the two stay stacked.
		local top = scorePanel.AbsolutePosition.Y + scorePanel.AbsoluteSize.Y
		if stripShown and resultCard.Visible then
			top += STRIP_GAP + STRIP_HEIGHT
		end
		popupArea.Position = UDim2.new(0.5, 0, 0, top + 2 + subtitleHeight + 4)
		popupArea.Size = UDim2.new(if compact then 0.24 else 0.42, 0, 0, MAX_POPUPS * (itemHeight + 4))
		popupArea:SetAttribute("ItemHeight", itemHeight)
		-- During a chase the centre belongs to the next hazard. Keep scoring on
		-- the left below the coach, above the map and clear of the wanted stars.
		local chase = (tonumber(player:GetAttribute("AbdurWanted")) or 0) > 0
		if not compact and chase then
			popupArea.AnchorPoint = Vector2.new(0, 0)
			popupArea.Position = UDim2.fromOffset(14, 116)
			popupArea.Size = UDim2.new(0.25, 0, 0, MAX_POPUPS * (itemHeight + 4))
		else
			popupArea.AnchorPoint = Vector2.new(0.5, 0)
		end
	end
	placePopups()
	player:GetAttributeChangedSignal("AbdurWanted"):Connect(placePopups)
	resultCard:GetPropertyChangedSignal("Visible"):Connect(placePopups)
	scorePanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(placePopups)
	scorePanel:GetPropertyChangedSignal("AbsolutePosition"):Connect(placePopups)

	local popupLayout = Instance.new("UIListLayout")
	popupLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	popupLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	popupLayout.SortOrder = Enum.SortOrder.LayoutOrder
	popupLayout.Padding = UDim.new(0, 4)
	popupLayout.Parent = popupArea

	local function arrangeTop()
		runRows.Position = UDim2.fromScale(0, if wantedFrame.Visible then 0.34 else 0)
		local alert = player:GetAttribute("HudAlert") == true
		runRows.Visible = not alert and player:GetAttribute("OnFoot") ~= true
		popupArea.Visible = not alert
	end
	arrangeTop()
	wantedFrame:GetPropertyChangedSignal("Visible"):Connect(arrangeTop)
	player:GetAttributeChangedSignal("HudAlert"):Connect(arrangeTop)
	player:GetAttributeChangedSignal("OnFoot"):Connect(arrangeTop)

	gui.Parent = player:WaitForChild("PlayerGui")

	-- State from the server
	local comboDeadline = 0
	local liveCombo = 0 -- near misses in the live combo (sound pitch)
	local comboWindow = 1
	local popupOrder = 0

	scoreStateRemote.OnClientEvent:Connect(function(state: Names.ScoreState)
		-- Counts up to the new score; drops (run lost) snap down fast.
		UiKit.CountTo(scoreValue, state.runScore, formatNumber, if state.runScore < shownScore then 0.15 else 0.4)
		if state.runScore > shownScore then
			scorePunch.Scale = 1.18
			TweenService:Create(scorePunch, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Scale = 1,
			}):Play()
		end
		shownScore = state.runScore
		comboWindow = math.max(state.comboWindow, 0.01)
		-- Live drift counter rides on the combo line: "x2.0  +640   DRIFT 420".
		local drift = if typeof(state.driftPoints) == "number" then state.driftPoints else 0
		local driftText = if drift > 0 then `DRIFT {formatNumber(drift)}` else ""
		liveCombo = state.comboCount
		if state.comboCount > 0 then
			comboFrame.Visible = true
			local combo = `{formatMultiplier(state.multiplier)}  +{formatNumber(state.comboPoints)}`
			comboText.Text = if drift > 0 then `{combo}   {driftText}` else combo
			comboDeadline = os.clock() + state.comboTimeLeft
		else
			comboFrame.Visible = drift > 0
			comboText.Text = driftText
			comboDeadline = 0
		end
	end)

	-- Impact flash: a quick full-screen flash on the big moments (warm white for BOOM /
	-- TAKEDOWN, red when a combo is lost to a crash). Off with the "Police lights on
	-- screen" setting (photosensitivity).
	local flashGui = Instance.new("ScreenGui")
	flashGui.Name = "AbdurFlash"
	flashGui.IgnoreGuiInset = true
	flashGui.ResetOnSpawn = false
	flashGui.DisplayOrder = 1 -- under the HUD
	flashGui:SetAttribute("Owner", Names.Owner)
	flashGui.Parent = player:WaitForChild("PlayerGui")
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BorderSizePixel = 0
	flash.BackgroundTransparency = 1
	flash.Parent = flashGui
	local FLASHES: { [string]: { color: Color3, strength: number } } = {
		Boom = { color = Color3.fromRGB(255, 236, 200), strength = 0.55 },
		Takedown = { color = Color3.fromRGB(255, 236, 200), strength = 0.6 },
		ComboLost = { color = Color3.fromRGB(255, 40, 40), strength = 0.7 },
	}
	local function impactFlash(kind: string)
		local spec = FLASHES[kind]
		if not spec or player:GetAttribute(Names.Attributes.ScreenLights) == false then
			return
		end
		flash.BackgroundColor3 = spec.color
		flash.BackgroundTransparency = spec.strength
		TweenService:Create(flash, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
	end

	-- Sound cues (Roblox's built-in engine sounds, so no licensing issue), on the Effects
	-- volume slider. Near misses ping higher as the combo grows.
	local CUES: { [string]: { id: string, volume: number, pitch: number } } = {
		NearMiss = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.3, pitch = 1 },
		Survive = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.4, pitch = 0.75 },
		Combo = { id = "rbxasset://sounds/victory.wav", volume = 0.3, pitch = 1.1 },
		Banked = { id = "rbxasset://sounds/victory.wav", volume = 0.35, pitch = 1 },
		LevelUp = { id = "rbxasset://sounds/victory.wav", volume = 0.4, pitch = 0.9 },
		Mission = { id = "rbxasset://sounds/victory.wav", volume = 0.35, pitch = 1.2 },
		Achievement = { id = "rbxasset://sounds/victory.wav", volume = 0.4, pitch = 1.3 },
		ComboLost = { id = "rbxasset://sounds/bass.wav", volume = 0.5, pitch = 0.7 },
	}
	local cueSounds: { [string]: Sound } = {}
	local function playCue(kind: string)
		local cue = CUES[kind]
		if not cue then
			return
		end
		local sound = cueSounds[kind]
		if not sound then
			sound = Instance.new("Sound")
			sound.Name = `Cue{kind}`
			sound.SoundId = cue.id
			sound.Volume = cue.volume
			sound.SoundGroup = Settings.GetSoundGroup("Effects")
			sound.Parent = flashGui
			cueSounds[kind] = sound
		end
		sound.PlaybackSpeed = if kind == "NearMiss" then math.min(cue.pitch + liveCombo * 0.06, 1.8) else cue.pitch
		sound.TimePosition = 0
		sound:Play()
	end

	scorePopupRemote.OnClientEvent:Connect(function(popup: Names.ScorePopup)
		impactFlash(popup.kind)
		playCue(popup.kind)
		if popup.kind == "LevelUp" then
			Moments.LevelUp()
		end
		popupOrder += 1
		local color = POPUP_COLORS[popup.kind] or COLORS.Text

		local item = Instance.new("Frame")
		item.Name = "Popup"
		item.BackgroundTransparency = 1
		local itemHeight = popupArea:GetAttribute("ItemHeight")
		item.Size = UDim2.new(1, 0, 0, if typeof(itemHeight) == "number" then itemHeight else 30)
		item.LayoutOrder = -popupOrder -- newest on top

		local main = label({ Size = UDim2.fromScale(1, 0.62), Text = popupText(popup), TextColor3 = color })
		main.Parent = item

		-- Stunts list their bonus labels (CLOSE CALL, WANTED x1.6, ...); BIG AIR already shows
		-- its first label (air time) in the main line.
		local extras = if popup.kind == "NearMiss"
				or popup.kind == "Drift"
				or popup.kind == "Smash"
				or popup.kind == "Boom"
			then table.concat(popup.labels, "  ·  ")
			elseif popup.kind == "Air" or popup.kind == "Survive" then table.concat(popup.labels, "  ·  ", 2)
			elseif
				popup.kind == "Mission"
				or popup.kind == "Achievement"
				or popup.kind == "Takedown"
			then popup.labels[1] or ""
			else ""
		local sub = label({ Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.38), Text = extras })
		sub.Parent = item

		-- Pop in: a quick overshoot, bigger for the big moments.
		local big = popup.kind == "Combo"
			or popup.kind == "Takedown"
			or popup.kind == "Boom"
			or popup.kind == "Survive"
			or popup.kind == "LevelUp"
			or popup.kind == "Achievement"
		local punch = Instance.new("UIScale")
		punch.Scale = if big then 1.5 else 1.25
		punch.Parent = item
		TweenService:Create(punch, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()

		item.Parent = popupArea

		-- Drop the oldest popups beyond the limit.
		local items = {}
		for _, child in popupArea:GetChildren() do
			if child:IsA("Frame") then
				table.insert(items, child)
			end
		end
		table.sort(items, function(a, b)
			return a.LayoutOrder > b.LayoutOrder -- oldest first
		end)
		for i = 1, #items - MAX_POPUPS do
			items[i]:Destroy()
		end

		task.delay(POPUP_LIFETIME, function()
			if not item.Parent then
				return
			end
			local fade = TweenInfo.new(0.3)
			for _, textLabel in { main, sub } do
				TweenService:Create(textLabel, fade, { TextTransparency = 1 }):Play()
				local outline = textLabel:FindFirstChild("Outline")
				if outline then
					TweenService:Create(outline, fade, { Transparency = 1 }):Play()
				end
			end
			task.wait(0.3)
			item:Destroy()
		end)
	end)

	wantedRemote.OnClientEvent:Connect(function(state: Names.WantedState)
		-- Only while wanted with police (or a helicopter, tank, UFO) on you (Abdur 2026-12-22).
		wantedFrame.Visible = state.threat
		local inRow = if state.lateStars then #starLabels else 5
		if inRow ~= starsInRow then
			-- The row makes room and the two late stars pop in.
			for i, star in starLabels do
				local new = i > 5 and inRow > 5
				star.Visible = i <= inRow
				if new or not wantedFrame.Visible then
					star.Position = starPlace(i, inRow)
				else
					TweenService:Create(star, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Position = starPlace(i, inRow) })
						:Play()
				end
				local pop = star:FindFirstChild("Pop") :: UIScale?
				if new and pop then
					pop.Scale = 0
					TweenService:Create(
						pop,
						TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.15 + (i - 6) * 0.12),
						{ Scale = 1 }
					):Play()
				end
			end
			starsInRow = inRow
		end
		for i, star in starLabels do
			-- Stars 6-7 (SWAT, army) light up red (and flash red/blue per frame below).
			local lit = i <= state.stars
			star.TextColor3 = if not lit then STAR_OFF elseif i > 5 then COLORS.Bad else COLORS.Accent
			star.TextTransparency = if lit then 0 else 0.35
			-- A newly lit star pops in, one after another.
			if lit and i > shownStars then
				local pop = star:FindFirstChild("Pop") :: UIScale?
				if pop then
					pop.Scale = 0.2
					TweenService:Create(
						pop,
						TweenInfo.new(
							0.4,
							Enum.EasingStyle.Back,
							Enum.EasingDirection.Out,
							0,
							false,
							(i - shownStars - 1) * 0.08
						),
						{ Scale = 1 }
					):Play()
				end
			end
		end
		shownStars = state.stars
		-- Agency + how tough they are (County easy, Sheriff normal, State hard, SWAT/Army extreme).
		local tier = if state.agency then AGENCY_TIERS[state.agency] else nil
		-- Heat bonus on stunts while wanted (Scoring), e.g. " x1.6" after the tier.
		local _, heatLabel = ScoreMath.applyHeat(Config.Scoring :: any, 100, state.stars)
		local heatTag = if heatLabel
			then `  <font color="#{COLORS.Accent:ToHex()}">{(string.gsub(heatLabel, "^WANTED ", ""))}</font>`
			else ""
		agencyLabel.Text = if state.stars > 0 and state.agency
			then string.upper(state.agency) .. (if tier
				then `\n<font color="#{tier.color:ToHex()}">{tier.name}</font>{heatTag}`
				else `\n{heatTag}`)
			else ""
		chaseClock.Text = if state.stars > 0 and typeof(state.seconds) == "number"
			then PoliceMath.formatClock(state.seconds)
			else ""
		TweenService:Create(heatFill, BAR_TWEEN, { Size = UDim2.fromScale(state.nextStarProgress, 1) }):Play()
		heatBack.Visible = state.nextStarProgress < 1
		-- Bust warning wins over evade progress.
		if state.bustProgress > 0 then
			chaseBarBack.Visible = true
			chaseBarFill.BackgroundColor3 = COLORS.Bad
			TweenService:Create(chaseBarFill, BAR_TWEEN, { Size = UDim2.fromScale(state.bustProgress, 1) }):Play()
		elseif state.escapeProgress > 0 then
			chaseBarBack.Visible = true
			chaseBarFill.BackgroundColor3 = COLORS.Good
			TweenService:Create(chaseBarFill, BAR_TWEEN, { Size = UDim2.fromScale(state.escapeProgress, 1) }):Play()
		else
			chaseBarBack.Visible = false
		end
	end)

	local resultToken = 0
	chaseResultRemote.OnClientEvent:Connect(function(result: Names.ChaseResult)
		if player:GetAttribute("DeathCameraActive") then return end
		resultToken += 1
		local token = resultToken
		local duration = if typeof(result.seconds) == "number" then `  ·  {math.floor(result.seconds)} s` else ""
		if result.result == "Busted" then
			resultTitle.Text = "BUSTED"
			resultTitle.TextColor3 = COLORS.Bad
			local taken = if typeof(result.taken) == "number" and result.taken > 0
				then `  ·  COPS TOOK -${formatNumber(result.taken)}`
				else ""
			resultDetail.Text = `RUN LOST -{formatNumber(result.lost)}{taken}{duration}`
		else
			resultTitle.Text = "ESCAPED"
			resultTitle.TextColor3 = COLORS.Good
			local xp = if typeof(result.xp) == "number" and result.xp > 0
				then `  ·  +{formatNumber(result.xp)} XP`
				else ""
			resultDetail.Text = `{result.stars}★ ESCAPE  +${formatNumber(result.cash)}{xp}{duration}`
		end
		local parts = {}
		-- Free crate from a high-star escape: shown first on the stats line.
		local crate = result.crate
		if result.result == "Escaped" and typeof(crate) == "table" then
			table.insert(
				parts,
				if crate.duplicate
					then `{string.upper(crate.crateName)}: {crate.paintName} (DUPE +${formatNumber(crate.refund)})`
					else `{string.upper(crate.crateName)}: {string.upper(crate.rank)} {crate.paintName} PAINT!`
			)
		end
		local stats = result.stats
		if typeof(stats) == "table" then
			if stats.topMph >= 1 then
				table.insert(parts, `TOP {math.floor(stats.topMph)} MPH`)
			end
			if stats.nearMisses > 0 then
				table.insert(parts, `{stats.nearMisses} NEAR MISS{if stats.nearMisses == 1 then "" else "ES"}`)
			end
			if stats.copsWrecked > 0 then
				table.insert(parts, `{stats.copsWrecked} COP{if stats.copsWrecked == 1 then "" else "S"} WRECKED`)
			end
			local worst = tonumber(stats.worstDamage) or 0
			if worst >= 0.05 then
				table.insert(parts, `CAR {math.floor(worst * 100 + 0.5)}% DAMAGED`)
			end
			if stats.spiked then
				table.insert(parts, "SPIKED")
			end
		end
		resultStats.Text = table.concat(parts, "  ·  ")

		-- Points by source, biggest first (top 4).
		local sources = {}
		if typeof(result.breakdown) == "table" then
			for kind, points in result.breakdown :: any do
				if typeof(points) == "number" and points > 0 then
					table.insert(sources, { kind = kind, points = points })
				end
			end
		end
		table.sort(sources, function(a, b)
			return a.points > b.points
		end)
		local labels = {
			NearMiss = "NEAR MISS",
			Drift = "DRIFT",
			Takedown = "TAKEDOWNS",
			Boom = "BOOM",
			Smash = "SMASH",
			Air = "AIR",
			Survive = "SURVIVAL",
		}
		local pieces = {}
		for i = 1, math.min(#sources, 4) do
			local source = sources[i]
			table.insert(pieces, `{labels[source.kind] or string.upper(source.kind)} {formatNumber(source.points)}`)
		end
		resultBreakdown.Text = table.concat(pieces, "  ·  ")

		local strip = result.result == "Escaped"
			and (player:GetAttribute("AbdurQuest") ~= nil or player:GetAttribute("AbdurJobEnds") ~= nil)
		if strip then
			resultDetail.Text = if typeof(crate) == "table"
				then `{string.upper(crate.rank)} PAINT  ·  +${formatNumber(result.cash)}`
				else `+${formatNumber(result.cash)}` .. (if typeof(result.xp) == "number" and result.xp > 0
					then `  ·  +{formatNumber(result.xp)} XP`
					else "")
		end
		layoutResult(strip)
		local showFor = if strip then STRIP_TIME else RESULT_CARD_TIME

		-- Finish card: the card pops in, the title stamps down (BUSTED lands crooked, like
		-- a rubber stamp; ESCAPED lands straight) and the screen flashes the result colour.
		local busted = result.result == "Busted"
		local tone = if busted then COLORS.Bad else COLORS.Good
		resultBand.BackgroundColor3 = tone
		resultEdge.Color = tone
		resultEdge.Transparency = 0.3
		resultCard.Visible = true
		player:SetAttribute(RESULT_CARD_UNTIL, os.clock() + showFor + RESULT_CARD_OUT)
		resultPop.Scale = 0.6
		TweenService:Create(resultPop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
		resultStamp.Scale = 2.2
		resultTitle.Rotation = if busted then -14 else 0
		resultTitle.TextTransparency = 1
		local stampInfo = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.12)
		TweenService:Create(resultStamp, stampInfo, { Scale = 1 }):Play()
		TweenService:Create(resultTitle, stampInfo, {
			Rotation = if busted then -4 else 0,
			TextTransparency = 0,
		}):Play()
		if not strip and player:GetAttribute(Names.Attributes.ScreenLights) ~= false then
			flash.BackgroundColor3 = tone
			flash.BackgroundTransparency = 0.55
			TweenService:Create(flash, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()
		end
		task.delay(showFor, function()
			if resultToken ~= token then
				return
			end
			local out = TweenService:Create(
				resultPop,
				TweenInfo.new(RESULT_CARD_OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Scale = 0.8 }
			)
			out:Play()
			out.Completed:Wait()
			if resultToken == token then
				resultCard.Visible = false
				player:SetAttribute(RESULT_CARD_UNTIL, nil)
			end
		end)
	end)

	-- The local Aftermath controller owns the entire death transition.
	player:GetAttributeChangedSignal("DeathCameraActive"):Connect(function()
		if player:GetAttribute("DeathCameraActive") then
			resultToken += 1
			resultCard.Visible = false
			player:SetAttribute(RESULT_CARD_UNTIL, nil)
		end
	end)

	-- Per-frame: speed and combo timer
	local car: Model? = nil
	local lastLookup = -math.huge

	local airMeter = Instance.new("TextLabel")
	airMeter.Name = "AirMeter"
	airMeter.Size = UDim2.new(1,0,0,30)
	-- The SLIPSTREAM tag uses the first 26 pixels above the speedometer.
	airMeter.Position = UDim2.fromOffset(0,-60)
	airMeter.BackgroundColor3 = Color3.fromRGB(13,23,37)
	airMeter.BackgroundTransparency = 0.08
	airMeter.Font = Enum.Font.GothamBold
	airMeter.TextColor3 = Color3.fromRGB(255,221,117)
	airMeter.TextSize = 15
	airMeter.Visible = false
	airMeter.Parent = speedPanel
	corner(airMeter,8)
	local lastAir = 0
	local shownMph = 0
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		-- Stars 6-7 flash red / blue like a light bar (static when screen flashes are off).
		if shownStars >= 6 and wantedFrame.Visible then
			-- 1 swap a second (was 4: too fast for photosensitive players).
			local blue = player:GetAttribute(Names.Attributes.ScreenLights) ~= false and math.floor(now) % 2 == 0
			for i = 6, shownStars do
				starLabels[i].TextColor3 = if blue then SIREN_BLUE else COLORS.Bad
			end
		end
		if now - lastLookup >= CAR_LOOKUP_INTERVAL or (car and not car.Parent) then
			lastLookup = now
			car = Contract.GetPlayerCar(player)
		end

		if car and player:GetAttribute("OnFoot") ~= true then
			-- Straight from your own car: the Speed attribute comes back from the server and trails
			-- the revs by a few mph.
			local body = car.PrimaryPart
			local velocity = if body then body.AssemblyLinearVelocity else Vector3.zero
			local mph = Units.StudsPerSecondToMph(Vector3.new(velocity.X, 0, velocity.Z).Magnitude)
			-- Eased readout: no flicker between two numbers, still quick to follow.
			shownMph += (mph - shownMph) * math.min(dt * 12, 1)
			if math.abs(mph - shownMph) < 0.5 then
				shownMph = mph
			end
			speedo.update(car, shownMph, now, dt)
			updateShield(car)
			placeGauge()
			speedPanel.Visible = true
			local seconds = tonumber(car:GetAttribute("AirTime")) or 0
			if seconds ~= lastAir then
				lastAir = seconds
				airMeter.Visible = seconds >= 0.2
				if airMeter.Visible then
					local base = math.floor(Config.Scoring.AirPointsPerSecond * math.min(6,seconds)^1.5 / 10 + 0.5) * 10
					airMeter.Text = if seconds < .6 then string.format("AIRTIME    %.1f s",seconds) else string.format("AIR    %.1f s    /    %d BASE PTS",seconds,base)
				end
			end

			-- (Nafis's flag holds 1.5 s after the wake; don't show it on a car that just crashed.)
			local slipping = car:GetAttribute("Slipstream") == true and mph >= 60
			slipTag.Visible = slipping
			if slipping then
				slipTag.TextTransparency = 0.15 + 0.25 * (0.5 + 0.5 * math.sin(now * 12))
			end

		else
			speedPanel.Visible = false
		end

		if comboFrame.Visible then
			local fraction = math.clamp((comboDeadline - now) / comboWindow, 0, 1)
			timerFill.Size = UDim2.fromScale(fraction, 1)
		end
	end)
end

return Hud
