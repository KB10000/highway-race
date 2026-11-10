--!strict
-- Small UI helpers shared by Abdur's client panels (labels, buttons, money formatting).

local UiKit = {}

UiKit.Colors = {
	Panel = Color3.fromRGB(16, 16, 20),
	Row = Color3.fromRGB(30, 30, 36),
	RowHighlight = Color3.fromRGB(44, 40, 18),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(170, 170, 180),
	Accent = Color3.fromRGB(255, 214, 10),
	Good = Color3.fromRGB(40, 170, 90),
	Bad = Color3.fromRGB(255, 70, 70),
}

-- 1234567 -> "1,234,567"
function UiKit.FormatNumber(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return if n < 0 then "-" .. formatted else formatted
end

function UiKit.FormatCash(n: number): string
	return "$" .. UiKit.FormatNumber(n)
end

function UiKit.Corner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function UiKit.Text(props: { [string]: any }): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = UiKit.Colors.Text
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	for key, value in props do
		(label :: any)[key] = value
	end
	return label
end

function UiKit.Button(props: { [string]: any }): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = true
	button.Font = Enum.Font.GothamBlack
	button.TextColor3 = UiKit.Colors.Text
	button.TextScaled = true
	for key, value in props do
		(button :: any)[key] = value
	end
	UiKit.Corner(button, 8)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = button
	return button
end

return UiKit
