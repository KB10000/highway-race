--!strict
-- Raised lettering, patterns and push-down buttons for arcade screens (2026-12-31).
-- First used by Client/DailyWheel. Everything is drawn from frames, text and gradients.

local TweenService = game:GetService("TweenService")
local UiKit = require(script.Parent:WaitForChild("UiKit"))

local ArcadeLook = {}

local INK = UiKit.Colors.Ink
local WHITE = Color3.new(1, 1, 1)
local DOWN = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local UP = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

export type WordLook = {
	face: ColorSequence?, -- gradient over the front of the letters
	depth: number?, -- how far the letters stick out (design px)
	edge: number?, -- outline thickness
	side: Color3?, -- colour of the letters' side; default: a dark shade of the front
	align: Enum.TextXAlignment?,
}

-- Block letters: a front, a darker side under it and an ink outline round both. Returns the
-- front label; set its Text, TextColor3 and TextSize as usual and the block follows.
-- `box` places the word (Position, Size, AnchorPoint, Rotation, ZIndex).
function ArcadeLook.Word(box: { [string]: any }, size: number, look: WordLook, parent: Instance): TextLabel
	local depth = look.depth or 6
	local edge = look.edge or 3
	local holder = Instance.new("Frame")
	holder.Name = "Word"
	holder.BackgroundTransparency = 1
	for key, value in box do
		(holder :: any)[key] = value
	end
	local function layer(drop: number, z: number, stroke: number): (TextLabel, UIStroke)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Position = UDim2.fromOffset(0, drop)
		label.FontFace = UiKit.ArcadeFont
		label.TextScaled = true
		label.TextXAlignment = look.align or Enum.TextXAlignment.Center
		label.ZIndex = z
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = size
		limit.Parent = label
		local line = Instance.new("UIStroke")
		line.Thickness = stroke
		line.LineJoinMode = Enum.LineJoinMode.Round
		line.Color = INK
		line.Parent = label
		label.Parent = holder
		return label, line
	end
	local copies: { TextLabel } = {}
	local sides: { { label: TextLabel, line: UIStroke } } = {}
	for _, drop in { depth / 2, depth } do
		local label = layer(drop, 1, edge + 1.5)
		label.TextColor3 = INK
		table.insert(copies, label)
	end
	for drop = depth, 1, -2 do
		local label, line = layer(drop, 2, math.max(1, edge - 1.5))
		table.insert(copies, label)
		table.insert(sides, { label = label, line = line })
	end
	local front = layer(0, 3, math.max(1, edge - 1))
	front.Name = "Front"
	front.TextColor3 = WHITE
	if look.face then
		local shade = Instance.new("UIGradient")
		shade.Rotation = 90
		shade.Color = look.face
		shade.Parent = front
	end
	local function paint()
		-- A greyed-out word gets a grey side, whatever its own side colour is.
		local off = front.TextColor3 == UiKit.Colors.Muted
		local side = if look.side and not off then look.side else front.TextColor3:Lerp(INK, 0.55)
		for _, part in sides do
			part.label.TextColor3 = side
			part.line.Color = side
		end
	end
	local function write()
		for _, copy in copies do
			copy.Text = front.Text
		end
	end
	front:GetPropertyChangedSignal("TextColor3"):Connect(paint)
	front:GetPropertyChangedSignal("Text"):Connect(write)
	front.Text = ""
	paint()
	write()
	holder.Parent = parent
	return front
end

-- Slanted bands of light over a surface, in one frame. Returns the gradient: move its Offset
-- to let the bands run.
function ArcadeLook.Stripes(surface: GuiObject, radius: number, clear: number, z: number): UIGradient
	local bands = Instance.new("Frame")
	bands.Name = "Stripes"
	bands.Size = UDim2.fromScale(1, 1)
	bands.BackgroundColor3 = WHITE
	bands.BorderSizePixel = 0
	bands.ZIndex = z
	UiKit.Corner(bands, radius)
	local keys = { NumberSequenceKeypoint.new(0, 1) }
	for k = 0, 3 do
		local from = 0.08 + k * 0.24
		local wide = if k % 2 == 0 then 0.09 else 0.035
		table.insert(keys, NumberSequenceKeypoint.new(from, 1))
		table.insert(keys, NumberSequenceKeypoint.new(from + 0.002, clear))
		table.insert(keys, NumberSequenceKeypoint.new(from + wide, clear))
		table.insert(keys, NumberSequenceKeypoint.new(from + wide + 0.002, 1))
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 24
	gradient.Transparency = NumberSequence.new(keys)
	gradient.Parent = bands
	bands.Parent = surface
	return gradient
end

-- Printed diamonds that shrink away from the bottom-right corner of `surface`.
function ArcadeLook.Halftone(
	surface: GuiObject,
	columns: number,
	rows: number,
	gap: number,
	color: Color3,
	clear: number
)
	for x = 0, columns - 1 do
		for y = 0, rows - 1 do
			local far = x / columns + y / rows
			if far < 1 then
				local dot = Instance.new("Frame")
				dot.Name = "Dot"
				dot.AnchorPoint = Vector2.new(0.5, 0.5)
				dot.Position = UDim2.new(1, -(x + 0.9) * gap - (y % 2) * gap / 2, 1, -(y + 0.9) * gap)
				dot.Size = UDim2.fromOffset(gap * 0.55 * (1 - far), gap * 0.55 * (1 - far))
				dot.Rotation = 45
				dot.BorderSizePixel = 0
				dot.BackgroundColor3 = color
				dot.BackgroundTransparency = clear
				dot.ZIndex = 1
				dot.Parent = surface
			end
		end
	end
end

-- A UiKit button standing on a dark block: it sinks into the block while it is held. `slot`
-- is the space it may use, block included. Returns the button and its running stripes.
function ArcadeLook.Block(slot: Frame, name: string, color: Color3, radius: number): (TextButton, UIGradient)
	local DEPTH = 7
	local block = Instance.new("Frame")
	block.Name = "Block"
	block.Position = UDim2.fromOffset(0, DEPTH)
	block.Size = UDim2.new(1, 0, 1, -DEPTH)
	block.BorderSizePixel = 0
	UiKit.Corner(block, radius)
	local ink = Instance.new("UIStroke")
	ink.Color = INK
	ink.Thickness = 3
	ink.Parent = block
	block.Parent = slot
	local rest = UDim2.new(0.5, 0, 0.5, -DEPTH / 2)
	local button = UiKit.Button({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5), -- grows evenly on hover, so it stays in line
		Position = rest,
		Size = UDim2.new(1, 0, 1, -DEPTH),
		BackgroundColor3 = color,
		Text = "",
		ZIndex = 2,
	})
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0, radius)
	end
	local pad = button:FindFirstChildOfClass("UIPadding")
	if pad then
		pad:Destroy()
	end
	local stripes = ArcadeLook.Stripes(button, radius, 0.82, 1)
	local function paint()
		block.BackgroundColor3 = button.BackgroundColor3:Lerp(INK, 0.6)
	end
	button:GetPropertyChangedSignal("BackgroundColor3"):Connect(paint)
	paint()
	local function up()
		TweenService:Create(button, UP, { Position = rest }):Play()
	end
	button.MouseButton1Down:Connect(function()
		if button.Active then
			TweenService:Create(button, DOWN, { Position = rest + UDim2.fromOffset(0, DEPTH - 1) }):Play()
		end
	end)
	button.MouseButton1Up:Connect(up)
	button.MouseLeave:Connect(up)
	button.Parent = slot
	return button, stripes
end

return ArcadeLook
