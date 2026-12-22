--!strict
-- The "road signs" look (Abdur 2026-12-22: "unique and something new"): everything is a
-- thing from the street. Road signs, caution tape, paper flyers, price stickers and rubber
-- stamps, drawn from frames only: thick ink outlines, one loud colour each, a hard shadow.

local TweenService = game:GetService("TweenService")

local SignKit = {}

SignKit.Fat = Font.new("rbxasset://fonts/families/LuckiestGuy.json")
SignKit.Round = Font.new("rbxasset://fonts/families/FredokaOne.json")
SignKit.Ink = Color3.fromRGB(22, 16, 38)
SignKit.Cream = Color3.fromRGB(255, 243, 214)
SignKit.Yellow = Color3.fromRGB(255, 205, 25)
SignKit.Red = Color3.fromRGB(240, 52, 58)
SignKit.Green = Color3.fromRGB(12, 150, 84)
SignKit.Blue = Color3.fromRGB(26, 112, 232)
SignKit.Orange = Color3.fromRGB(255, 126, 20)
SignKit.Pink = Color3.fromRGB(236, 46, 140)
SignKit.Violet = Color3.fromRGB(112, 72, 240)
SignKit.Teal = Color3.fromRGB(10, 172, 190)
SignKit.Asphalt = Color3.fromRGB(52, 50, 66)

type Props = { [string]: any }

local function apply(object: Instance, props: Props)
	for key, value in props do
		if key ~= "Parent" then
			(object :: any)[key] = value
		end
	end
	object.Parent = props.Parent
end

function SignKit.Frame(props: Props): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	apply(f, props)
	return f
end

function SignKit.Corner(target: Instance, scale: number, offset: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, offset or 0)
	c.Parent = target
end

function SignKit.Outline(target: Instance, thickness: number, color: Color3?, contextual: boolean?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or SignKit.Ink
	s.Thickness = thickness
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = if contextual then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border
	s.Parent = target
	return s
end

-- Fat cartoon lettering. `outline` > 0 draws the ink round the letters.
function SignKit.Label(props: Props, outline: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = SignKit.Fat
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	apply(t, props)
	if outline and outline > 0 then
		SignKit.Outline(t, outline, nil, true)
	end
	return t
end

-- A road sign: ink edge outside, a thin light line just inside, like the real ones.
function SignKit.Sign(props: Props, radius: number): (Frame, Frame)
	local sign = SignKit.Frame(props)
	SignKit.Corner(sign, 0, radius)
	SignKit.Outline(sign, 3)
	local line = SignKit.Frame({
		Name = "Line",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		BackgroundTransparency = 1,
		Parent = sign,
	})
	SignKit.Corner(line, 0, math.max(2, radius - 3))
	SignKit.Outline(line, 2, Color3.new(1, 1, 1))
	return sign, line
end

-- Bold diagonal bands over a flat colour (one frame, one gradient).
function SignKit.Bands(parent: GuiObject, strength: number, radius: number?): Frame
	local f = SignKit.Frame({
		Name = "Bands",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 0,
		Parent = parent,
	})
	if radius then
		SignKit.Corner(f, 0, radius)
	end
	local keys = {}
	local n = 7
	for i = 0, n - 1 do
		local on = if i % 2 == 0 then 1 - strength else 1
		table.insert(keys, NumberSequenceKeypoint.new(if i == 0 then 0 else i / n + 0.001, on))
		table.insert(keys, NumberSequenceKeypoint.new((i + 1) / n, on))
	end
	local g = Instance.new("UIGradient")
	g.Rotation = 35
	g.Transparency = NumberSequence.new(keys)
	g.Parent = f
	return f
end

-- Yellow and black caution tape. A CanvasGroup, so it can be tilted and still clip.
function SignKit.Tape(props: Props, length: number, height: number, color: Color3?): CanvasGroup
	local tape = Instance.new("CanvasGroup")
	tape.Name = "Tape"
	tape.BorderSizePixel = 0
	tape.ClipsDescendants = true
	tape.BackgroundColor3 = color or SignKit.Yellow
	tape.Size = UDim2.fromOffset(length, height)
	apply(tape, props)
	local step = height * 1.5
	for i = 0, math.ceil(length / step) do
		SignKit.Frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, i * step, 0.5, 0),
			Size = UDim2.new(0, height * 0.62, 2.4, 0),
			Rotation = 32,
			BackgroundColor3 = SignKit.Ink,
			Parent = tape,
		})
	end
	return tape
end

-- A price sticker: a twelve-point star with the ink showing round it.
function SignKit.Burst(props: Props, color: Color3): Frame
	local holder = SignKit.Frame(props)
	holder.BackgroundTransparency = 1
	for layer = 1, 2 do
		for i = 0, 2 do
			SignKit.Frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = if layer == 1 then UDim2.new(0.76, 7, 0.76, 7) else UDim2.fromScale(0.76, 0.76),
				Rotation = i * 30,
				BackgroundColor3 = if layer == 1 then SignKit.Ink else color,
				ZIndex = layer,
				Parent = holder,
			})
		end
	end
	return holder
end

-- Lands like a slap: big and see-through, then hits its size with a small overshoot.
function SignKit.Slam(target: GuiObject, from: number?, seconds: number?)
	local scale = target:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = target
	end
	local s = scale :: UIScale
	s.Scale = from or 1.8
	TweenService
		:Create(s, TweenInfo.new(seconds or 0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

return SignKit
