-- Top-right driving reference. Toggle it with F1 or the Controls button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local UiKit = require(script.Parent.Parent:WaitForChild("Abdur"):WaitForChild("UiKit"))

local player = Players.LocalPlayer
local TOGGLE_KEY = Enum.KeyCode.F1
local compact = UiKit.IsCompact()
local openButton = if compact then nil else UiKit.GuideButton("ControlsButton", "CONTROLS", "F1", 1)

local gui = Instance.new("ScreenGui")
gui.Name = "DriveControls"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui:SetAttribute("Owner", "Nafis")
UiKit.HideWhenBusy(gui)

local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(1, 0)
card.Position = UDim2.new(1, -14, 0, 54)
card.Size = UDim2.fromOffset(296, 0)
card.AutomaticSize = Enum.AutomaticSize.Y
card.BackgroundColor3 = Color3.fromRGB(12, 20, 34)
card.BackgroundTransparency = 0.07
card.BorderSizePixel = 0
local rim = Instance.new("UIStroke")
rim.Color = Color3.fromRGB(206, 220, 245)
rim.Transparency = 0.67
rim.Parent = card
local factor = Instance.new("UIScale")
factor.Parent = card
local function fit()
	local view = gui.AbsoluteSize
	factor.Scale = math.clamp(math.min((view.X * 0.34 - 18) / 296, (view.Y - 70) / 302), 0.63, 1)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
card.Visible = false
card.Parent = gui
UiKit.Corner(card, 10)
local pad = Instance.new("UIPadding")
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
pad.Parent = card
local list = Instance.new("UIListLayout")
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 4)
list.Parent = card

local heading = Instance.new("TextLabel")
heading.Name = "Heading"
heading.LayoutOrder = 0
heading.BackgroundTransparency = 1
heading.Size = UDim2.new(1, 0, 0, 16)
heading.FontFace = UiKit.BoldFont
heading.Text = "DRIVING   /   KEY GUIDE"
heading.TextColor3 = UiKit.Colors.Accent
heading.TextSize = 14
heading.TextXAlignment = Enum.TextXAlignment.Left
heading.Parent = card

local rows: { Frame } = {}
local function row(order: number, key: string, action: string)
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, 0, 0, 22)
	frame.Parent = card
	local chip = Instance.new("TextLabel")
	chip.BackgroundColor3 = Color3.fromRGB(41, 55, 78)
	chip.Size = UDim2.fromOffset(78, 22)
	chip.FontFace = UiKit.BoldFont
	chip.Text = key
	chip.TextColor3 = UiKit.Colors.Text
	chip.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 13
	cap.Parent = chip
	chip.Parent = frame
	UiKit.Corner(chip, 6)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(86, 0)
	label.Size = UDim2.new(1, -86, 1, 0)
	label.FontFace = UiKit.Font
	label.Text = action
	label.TextColor3 = UiKit.Colors.Text
	label.TextSize = 14
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = frame
	table.insert(rows, frame)
end

local NICE = { LeftShift = "Shift", RightShift = "Shift", LeftControl = "Ctrl", Space = "Space", Return = "Enter" }
local function keyName(action: Keybinds.Action): string
	local value = player:GetAttribute(`Keybind{action}`)
	local name = if Keybinds.IsValidKeyName(value) then value :: string else Keybinds.Defaults[action]
	return NICE[name] or name
end

local function manual(): boolean
	return (player:GetAttribute("GearMode") or player:GetAttribute("PreferredTransmission")) == "Manual"
end

local usingPad = false
local function rebuild()
	for _, r in rows do
		r:Destroy()
	end
	table.clear(rows)
	if usingPad then
		row(1, "RT", "Accelerate")
		row(2, "LT", "Brake / reverse")
		row(3, "L-stick", "Steer")
		row(4, "B", "Handbrake")
		row(5, "R1", "Nitro")
		if manual() then
			row(6, "R1 / L1", "Gear up / down")
		end
		row(7, "Y", "Camera")
	else
		row(1, "W / ↑", "Accelerate")
		row(2, "S / ↓", "Brake / reverse")
		row(3, "A D / ← →", "Steer")
		row(4, keyName("Drift"), "Drift (hold)")
		row(5, keyName("Handbrake"), "Handbrake")
		row(6, keyName("Nitro"), "Nitro")
		if manual() then
			row(7, `{keyName("ShiftUp")} / {keyName("ShiftDown")}`, "Gear up / down")
		end
		row(8, "C", "Camera")
		row(9, keyName("Engine"), "Engine on / off")
		row(10, "M", "Open map")
	end
end

local expanded = false
local function driving(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return seat ~= nil and seat:IsA("VehicleSeat")
end

local function preferred()
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

local function refresh()
	local ready = gui.Enabled and driving() and not compact
	if not ready then
		expanded = false
	end
	card.Visible = ready and expanded
	if openButton then
		openButton.Visible = ready
		openButton.TextColor3 = if card.Visible then UiKit.Colors.Accent else UiKit.Colors.Text
	end
	player:SetAttribute("ControlsOpen", if card.Visible then true else nil)
end

local function toggle()
	expanded = not expanded
	refresh()
end
if openButton then openButton.Activated:Connect(toggle) end
gui:GetPropertyChangedSignal("Enabled"):Connect(refresh)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	usingPad = preferred()
	rebuild()
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == TOGGLE_KEY then toggle() end
end)
player.AttributeChanged:Connect(function(name)
	if name == "PreferredTransmission" or name == "GearMode" or name:sub(1, 7) == "Keybind" then
		rebuild()
	end
end)

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid:GetPropertyChangedSignal("SeatPart"):Connect(refresh)
	end
	refresh()
end
player.CharacterAdded:Connect(watch)
if player.Character then
	task.spawn(watch, player.Character)
end

usingPad = preferred()
rebuild()
gui.Parent = player:WaitForChild("PlayerGui")
fit()
refresh()
