--!strict
-- Raised lettering, patterns and push-down buttons for arcade screens (2026-12-31).
-- First used by Client/DailyWheel. Buttons are rendered glass (Client/SpinArt).

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local SpinArt = require(script.Parent:WaitForChild("SpinArt"))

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

-- A soft band of light over a surface, with a thin one behind it, in one frame. Returns the
-- gradient: move its Offset to let the light run.
function ArcadeLook.Stripes(surface: GuiObject, radius: number, clear: number, z: number): UIGradient
	local bands = Instance.new("Frame")
	bands.Name = "Stripes"
	bands.Size = UDim2.fromScale(1, 1)
	bands.BackgroundColor3 = WHITE
	bands.BorderSizePixel = 0
	bands.ZIndex = z
	UiKit.Corner(bands, radius)
	local keys = {}
	for _, key in
		{ { 0, 1 }, { 0.36, 1 }, { 0.47, clear }, { 0.58, 1 }, { 0.62, 1 }, { 0.65, clear }, { 0.68, 1 }, { 1, 1 } }
	do
		table.insert(keys, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 24
	gradient.Transparency = NumberSequence.new(keys)
	gradient.Parent = bands
	bands.Parent = surface
	return gradient
end

-- A UiKit button standing on a dark block: it sinks into the block while it is held. `slot`
-- is the space it may use, block included (its Size must be in offsets high). Returns the button and its running stripes.
function ArcadeLook.Block(slot: Frame, name: string, color: Color3, radius: number): (TextButton, UIGradient)
	local DEPTH = 7
	local high = slot.Size.Y.Offset - DEPTH
	local source = Vector2.new(768, 254)
	local block = SpinArt.Plate("BtnBase", source, high, {
		AnchorPoint = Vector2.zero,
		Position = UDim2.fromOffset(0, DEPTH),
		Size = UDim2.new(1, 0, 1, -DEPTH),
	}, slot)
	local rest = UDim2.new(0.5, 0, 0.5, -DEPTH / 2)
	local button = UiKit.Button({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5), -- grows evenly on hover, so it stays in line
		Position = rest,
		Size = UDim2.new(1, 0, 1, -DEPTH),
		BackgroundColor3 = color,
		BackgroundTransparency = 1, -- this block brings its own glass
		Text = "",
		ZIndex = 2,
	})
	button:SetAttribute("GlassFace", true)
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0, radius)
	end
	local pad = button:FindFirstChildOfClass("UIPadding")
	if pad then
		pad:Destroy()
	end
	local face = SpinArt.Plate("BtnTop", source, high, { ZIndex = 0 }, button)
	SpinArt.Plate("BtnGloss", source, high, { ZIndex = 1 }, button)
	local stripes = ArcadeLook.Stripes(button, radius, 0.55, 1)
	local function paint()
		face.ImageColor3 = button.BackgroundColor3
		block.ImageColor3 = button.BackgroundColor3:Lerp(INK, 0.5)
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

local function round(box: Instance, radius: number)
	local corner = box:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0, radius)
	else
		UiKit.Corner(box, radius)
	end
end

-- Parts of a full-screen menu ----------------------------------------------------------------

-- The neon road behind a menu, in the menu's own colours. It rushes in as the menu opens, then
-- cruises, and costs nothing while the menu is shut. `dim` is the shade over it (0 clear, 1 black).
function ArcadeLook.Scene(panel: GuiObject, tints: { Color3 }, dim: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Scene"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.new(1, 8, 1, 8)
	holder.BackgroundColor3 = Color3.fromRGB(10, 5, 24)
	holder.BorderSizePixel = 0
	holder.ClipsDescendants = true
	holder.Active = true
	holder.ZIndex = 0
	local drive: ((number, number, number, boolean) -> ())? = nil
	holder.Parent = panel
	local loop: RBXScriptConnection? = nil
	local clock, opened = math.random() * 20, 0
	local function sync()
		if panel.Visible and not loop then
			-- Built on the first opening, so menus nobody opens cost no pictures.
			local go = drive or SpinArt.Tunnel(holder, tints, dim)
			drive = go
			opened = clock
			loop = RunService.RenderStepped:Connect(function(dt)
				dt = math.min(dt, 0.1)
				clock += dt
				go(dt, clock, 0.7 + 9 * math.exp((opened - clock) * 3.2), false)
			end)
		elseif not panel.Visible and loop then
			loop:Disconnect()
			loop = nil
		end
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(sync)
	holder.Destroying:Connect(function()
		if loop then
			loop:Disconnect()
		end
	end)
	sync()
	return holder
end

-- Glass over a frame that carries a state colour (a tab, a choice): it follows BackgroundColor3.
function ArcadeLook.Face(box: GuiObject, height: number?): { ImageLabel }
	round(box, math.round((height or 40) * 0.24)) -- for flashes and edges over it
	return UiKit.GlassFace(box, height)
end

-- Raised lettering for a menu's own labels (a no-op for quiet small print).
function ArcadeLook.Raise(label: TextLabel, wanted: boolean?): TextLabel
	if wanted ~= false then
		UiKit.RaiseText(label, label.TextSize * 1.5)
	end
	return label
end

-- A round metal knob for a slider, over a plain frame.
function ArcadeLook.Knob(box: GuiObject): ImageLabel
	box.BackgroundTransparency = 1
	return SpinArt.Image("MKnob", { ZIndex = 2 }, box)
end

-- A see-through pane over the scene (headers and side columns).
function ArcadeLook.Pane(box: GuiObject): GuiObject
	box.BackgroundColor3 = Color3.fromRGB(14, 9, 34)
	box.BackgroundTransparency = 0.38
	return box
end

-- A tile of dark glass with a chrome edge. The glass follows the frame's BackgroundColor3; tint the
-- returned edge for a state (nil colour = quiet).
function ArcadeLook.Tile(box: GuiObject, corner: number?, rim: Color3?): ImageLabel
	local bend = corner or 13
	round(box, bend - 1)
	local clear = box.BackgroundTransparency
	box.BackgroundTransparency = 1
	local glass = SpinArt.Tile("MTile", bend, { ZIndex = -3, ImageTransparency = math.max(clear, 0.08) }, box)
	local edge = SpinArt.Tile("MRim", bend, { ZIndex = -2 }, box)
	local shade = Instance.new("UIGradient") -- light from above, whatever the tile's height
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 145, 165))
	shade.Parent = glass
	UiKit.FrontText(box)
	local pad = box:FindFirstChildOfClass("UIPadding")
	if pad then -- its room is the text's, not the glass's
		local left, right = pad.PaddingLeft.Offset, pad.PaddingRight.Offset
		local top, bottom = pad.PaddingTop.Offset, pad.PaddingBottom.Offset
		for _, piece in { glass, edge } do
			piece.Position = UDim2.new(0.5, (right - left) / 2, 0.5, (bottom - top) / 2)
			piece.Size = UDim2.new(1, left + right, 1, top + bottom)
		end
	end
	edge.ImageColor3 = rim or Color3.fromRGB(112, 98, 176)
	local function paint()
		-- The render shades the colour down, so it starts a little brighter.
		glass.ImageColor3 = box.BackgroundColor3:Lerp(Color3.fromRGB(150, 130, 255), 0.14)
	end
	box:GetPropertyChangedSignal("BackgroundColor3"):Connect(paint)
	paint()
	return edge
end

-- A bar: a chrome groove (`Tube`) with light in it (`Fill`). Both take over a plain frame.
local PILL = Rect.new(63, 63, 449, 65)
local function pill(name: string, box: GuiObject, height: number, z: number): ImageLabel
	box.BackgroundTransparency = 1
	for _, child in box:GetChildren() do
		if child:IsA("UICorner") or child:IsA("UIGradient") then
			child:Destroy()
		end
	end
	local node = SpinArt.Image(name, { ZIndex = z, ScaleType = Enum.ScaleType.Slice, SliceCenter = PILL }, box)
	node.SliceScale = height / 128
	return node
end
function ArcadeLook.Tube(box: GuiObject, height: number): ImageLabel
	local groove = pill("MTube", box, height, -2)
	groove.ImageColor3 = Color3.fromRGB(128, 116, 176)
	return groove
end
function ArcadeLook.Fill(box: GuiObject, height: number): ImageLabel
	local light = pill("MFill", box, height, -1)
	local function paint()
		light.ImageColor3 = box.BackgroundColor3
	end
	box:GetPropertyChangedSignal("BackgroundColor3"):Connect(paint)
	paint()
	return light
end

-- A small window: dark glass with a chrome edge in `color` and that colour's light behind it.
function ArcadeLook.Card(panel: GuiObject, corner: number, color: Color3): ImageLabel
	panel:SetAttribute("AbdurPolished", true) -- brings its own edge
	panel.BackgroundColor3 = Color3.fromRGB(30, 20, 66)
	panel.BackgroundTransparency = 0
	local edge = ArcadeLook.Tile(panel, corner, color)
	SpinArt.Image("Glow", {
		Name = "Backlight",
		Size = UDim2.fromScale(1.55, 1.7),
		ImageColor3 = color,
		ImageTransparency = 0.5,
		ZIndex = -6,
	}, panel)
	ArcadeLook.Stripes(panel, corner, 0.94, -1)
	return edge
end

-- The same window for a frame whose children are laid out in a list (pictures inside would join the
-- list): it stands behind the frame as a sibling and follows it.
function ArcadeLook.Behind(box: GuiObject, corner: number, color: Color3): ImageLabel
	local host = box.Parent :: GuiObject
	local skin = Instance.new("Frame")
	skin.Name = box.Name .. "Skin"
	skin.BorderSizePixel = 0
	skin.ZIndex = box.ZIndex - 1
	local edge = ArcadeLook.Card(skin, corner, color)
	box.BackgroundTransparency = 1
	local function follow()
		local at, size = box.AbsolutePosition - host.AbsolutePosition, box.AbsoluteSize
		skin.Position, skin.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(size.X, size.Y)
		skin.Visible = box.Visible
	end
	for _, name in { "AbsolutePosition", "AbsoluteSize", "Visible" } do
		box:GetPropertyChangedSignal(name :: any):Connect(follow)
	end
	follow()
	skin.Parent = host
	return edge
end

-- The name of a menu in block letters at the left of its header.
function ArcadeLook.Heading(root: Instance, x: number, height: number, text: string, color: Color3): TextLabel
	local size = math.round(height * 0.62)
	local word = ArcadeLook.Word(
		{
			Name = "Heading",
			Position = UDim2.fromOffset(x, math.round(height * 0.16)),
			Size = UDim2.fromOffset(#text * size * 0.86, math.round(height * 0.62)),
			Rotation = -1.5,
			ZIndex = 4,
		},
		size,
		{
			depth = math.max(3, math.round(height / 14)),
			edge = math.max(3, height / 20),
			side = color:Lerp(INK, 0.45),
			align = Enum.TextXAlignment.Left,
			face = ColorSequence.new(WHITE, color:Lerp(WHITE, 0.25)),
		},
		root
	)
	word.Text = text
	return word
end

-- One of our rendered metal icons. Returns the picture and a painter (metal colour).
function ArcadeLook.Icon(kind: string, parent: Instance, size: number): (ImageLabel, (Color3) -> ())
	local icon = SpinArt.Icon(kind, { Size = UDim2.fromOffset(size, size), ZIndex = 3 }, parent)
	return icon, function(color)
		icon.ImageColor3 = color
	end
end

return ArcadeLook
