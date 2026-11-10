--!strict
-- Abdur's HUD: speedometer (bottom-centre), score + combo (top-centre) and score popups.
-- Built in code so it lives in Git; sizes use Scale with pixel limits so it fits phones.
-- Never touches the camera (FieldOfView/CameraType belong to Nafis's CarCamera) and binds
-- no keys (C / ButtonY are the camera toggle).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)

local Units = Contract.Units

local COLORS = {
	Text = Color3.fromRGB(255, 255, 255),
	Stroke = Color3.fromRGB(0, 0, 0),
	Panel = Color3.fromRGB(12, 12, 16),
	Accent = Color3.fromRGB(255, 214, 10),
	Combo = Color3.fromRGB(255, 140, 26),
	Bad = Color3.fromRGB(255, 64, 64),
	Good = Color3.fromRGB(64, 220, 110),
}

local POPUP_COLORS: { [Names.PopupKind]: Color3 } = {
	NearMiss = COLORS.Accent,
	Combo = COLORS.Combo,
	ComboLost = COLORS.Bad,
	Banked = COLORS.Good,
	RunLost = COLORS.Bad,
}

local MAX_POPUPS = 4
local POPUP_LIFETIME = 1.2
local CAR_LOOKUP_INTERVAL = 0.5

local Hud = {}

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

local function label(props: { [string]: any }): TextLabel
	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Enum.Font.GothamBlack
	textLabel.TextColor3 = COLORS.Text
	textLabel.TextScaled = true
	textLabel.TextStrokeColor3 = COLORS.Stroke
	textLabel.TextStrokeTransparency = 0.4
	for key, value in props do
		(textLabel :: any)[key] = value
	end
	return textLabel
end

local function corner(parent: Instance, radius: number)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
end

local function sizeLimit(parent: Instance, min: Vector2, max: Vector2)
	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = min
	constraint.MaxSize = max
	constraint.Parent = parent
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
	else
		return `RUN LOST -{formatNumber(popup.points)}`
	end
end

function Hud.Start()
	local player = Players.LocalPlayer
	local remotes = AbdurShared:WaitForChild("Remotes")
	local scoreStateRemote = remotes:WaitForChild(Names.Remotes.ScoreState) :: RemoteEvent
	local scorePopupRemote = remotes:WaitForChild(Names.Remotes.ScorePopup) :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Owner", Names.Owner)

	-- Speedometer (bottom-centre). Kept away from the bottom-right corner, where Nafis's
	-- CarCamera puts its touch button, and the bottom-left thumbstick on phones.
	local speedPanel = Instance.new("Frame")
	speedPanel.Name = "Speedometer"
	speedPanel.AnchorPoint = Vector2.new(0.5, 1)
	speedPanel.Position = UDim2.new(0.5, 0, 1, -16)
	speedPanel.Size = UDim2.fromScale(0.18, 0.12)
	speedPanel.BackgroundColor3 = COLORS.Panel
	speedPanel.BackgroundTransparency = 0.35
	speedPanel.Visible = false
	speedPanel.Parent = gui
	corner(speedPanel, 12)
	sizeLimit(speedPanel, Vector2.new(130, 64), Vector2.new(260, 128))

	local speedValue = label({
		Name = "Value",
		Size = UDim2.fromScale(0.68, 0.9),
		Position = UDim2.fromScale(0.04, 0.05),
		Text = "0",
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	speedValue.Parent = speedPanel

	local speedUnit = label({
		Name = "Unit",
		Size = UDim2.fromScale(0.24, 0.4),
		Position = UDim2.fromScale(0.74, 0.5),
		Text = "MPH",
		TextColor3 = COLORS.Accent,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	speedUnit.Parent = speedPanel

	-- Score + combo (top-centre)
	local scorePanel = Instance.new("Frame")
	scorePanel.Name = "Score"
	scorePanel.AnchorPoint = Vector2.new(0.5, 0)
	scorePanel.Position = UDim2.new(0.5, 0, 0, 8)
	scorePanel.Size = UDim2.fromScale(0.3, 0.13)
	scorePanel.BackgroundTransparency = 1
	scorePanel.Parent = gui
	sizeLimit(scorePanel, Vector2.new(200, 60), Vector2.new(420, 130))

	local scoreValue = label({
		Name = "Value",
		Size = UDim2.fromScale(1, 0.5),
		Text = "0",
	})
	scoreValue.Parent = scorePanel

	local comboFrame = Instance.new("Frame")
	comboFrame.Name = "Combo"
	comboFrame.Position = UDim2.fromScale(0, 0.52)
	comboFrame.Size = UDim2.fromScale(1, 0.48)
	comboFrame.BackgroundTransparency = 1
	comboFrame.Visible = false
	comboFrame.Parent = scorePanel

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

	-- Popups (above centre), newest at the bottom
	local popupArea = Instance.new("Frame")
	popupArea.Name = "Popups"
	popupArea.AnchorPoint = Vector2.new(0.5, 1)
	popupArea.Position = UDim2.fromScale(0.5, 0.45)
	popupArea.Size = UDim2.fromScale(0.5, 0.25)
	popupArea.BackgroundTransparency = 1
	popupArea.Parent = gui

	local popupLayout = Instance.new("UIListLayout")
	popupLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	popupLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	popupLayout.SortOrder = Enum.SortOrder.LayoutOrder
	popupLayout.Padding = UDim.new(0, 4)
	popupLayout.Parent = popupArea

	gui.Parent = player:WaitForChild("PlayerGui")

	-- State from the server
	local comboDeadline = 0
	local comboWindow = 1
	local popupOrder = 0

	scoreStateRemote.OnClientEvent:Connect(function(state: Names.ScoreState)
		scoreValue.Text = formatNumber(state.runScore)
		comboWindow = math.max(state.comboWindow, 0.01)
		if state.comboCount > 0 then
			comboFrame.Visible = true
			comboText.Text = `{formatMultiplier(state.multiplier)}  +{formatNumber(state.comboPoints)}`
			comboDeadline = os.clock() + state.comboTimeLeft
		else
			comboFrame.Visible = false
			comboDeadline = 0
		end
	end)

	scorePopupRemote.OnClientEvent:Connect(function(popup: Names.ScorePopup)
		popupOrder += 1
		local color = POPUP_COLORS[popup.kind] or COLORS.Text

		local item = Instance.new("Frame")
		item.Name = "Popup"
		item.BackgroundTransparency = 1
		item.Size = UDim2.fromScale(1, 0.24)
		item.LayoutOrder = popupOrder

		local main = label({ Size = UDim2.fromScale(1, 0.62), Text = popupText(popup), TextColor3 = color })
		main.Parent = item

		local extras = if popup.kind == "NearMiss" then table.concat(popup.labels, "  ·  ") else ""
		local sub = label({ Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.38), Text = extras })
		sub.Parent = item

		item.Parent = popupArea

		-- Drop the oldest popups beyond the limit.
		local items = {}
		for _, child in popupArea:GetChildren() do
			if child:IsA("Frame") then
				table.insert(items, child)
			end
		end
		table.sort(items, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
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
				TweenService:Create(textLabel, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
			task.wait(0.3)
			item:Destroy()
		end)
	end)

	-- Per-frame: speed and combo timer
	local car: Model? = nil
	local lastLookup = -math.huge

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if now - lastLookup >= CAR_LOOKUP_INTERVAL or (car and not car.Parent) then
			lastLookup = now
			car = Contract.GetPlayerCar(player)
		end

		if car then
			local speed = car:GetAttribute(Contract.Attributes.Speed)
			local mph = Units.StudsPerSecondToMph(if typeof(speed) == "number" then speed else 0)
			speedValue.Text = tostring(math.floor(mph + 0.5))
			speedPanel.Visible = true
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
