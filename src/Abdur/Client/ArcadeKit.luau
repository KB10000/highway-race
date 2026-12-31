--!strict
-- The arcade racer look (Abdur 2026-12-22: "arcade, alive, not childish"): near-black slabs
-- cut on a slant, one hot colour per thing, heavy italic lettering, digital numbers, a dash of
-- pixel type, and something always moving. Frames and gradients only, tweens only while shown.

local TweenService = game:GetService("TweenService")

local ArcadeKit = {}

ArcadeKit.Title = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
ArcadeKit.Narrow =
	Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
ArcadeKit.Digits = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
ArcadeKit.Body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
ArcadeKit.Pixel = Font.new("rbxasset://fonts/families/PressStart2P.json") -- tiny captions only

ArcadeKit.Night = Color3.fromRGB(9, 8, 20)
ArcadeKit.Slab = Color3.fromRGB(21, 19, 44)
ArcadeKit.Line = Color3.fromRGB(62, 56, 112)
ArcadeKit.White = Color3.fromRGB(255, 255, 255)
ArcadeKit.Dim = Color3.fromRGB(164, 160, 200)
ArcadeKit.Yellow = Color3.fromRGB(255, 214, 10)
ArcadeKit.Pink = Color3.fromRGB(255, 45, 130)
ArcadeKit.Cyan = Color3.fromRGB(40, 220, 255)
ArcadeKit.Lime = Color3.fromRGB(112, 245, 90)
ArcadeKit.Red = Color3.fromRGB(255, 58, 66)
ArcadeKit.Orange = Color3.fromRGB(255, 140, 26)
ArcadeKit.Violet = Color3.fromRGB(150, 92, 255)

type Props = { [string]: any }

local function apply(object: Instance, props: Props)
	for key, value in props do
		if key ~= "Parent" then
			(object :: any)[key] = value
		end
	end
	object.Parent = props.Parent
end

function ArcadeKit.Frame(props: Props): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	apply(f, props)
	return f
end

function ArcadeKit.Label(props: Props): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = ArcadeKit.Title
	t.TextColor3 = ArcadeKit.White
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	apply(t, props)
	return t
end

function ArcadeKit.Edge(target: Instance, thickness: number, color: Color3, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.Parent = target
	return s
end

-- Gives a frame slanted ends "/ /". The frame itself goes clear and holds a body and one or two
-- end caps that copy its colour. (One gradient can't do it: on a wide frame it only spans the
-- middle.) Needs a pixel height: the frame's own, or `height`. Returns the pieces.
function ArcadeKit.Slant(target: GuiObject, degrees: number, left: boolean, right: boolean, height: number?): { Frame }
	local h = height or target.Size.Y.Offset
	local cap = math.ceil(h * 0.5)
	if target.Size.X.Scale == 0 then
		cap = math.min(cap, math.floor(target.Size.X.Offset / (if left and right then 2 else 1)))
	end
	local r = math.rad(degrees)
	local lean = h * math.tan(r)
	-- Where the slanted edge crosses the cap's gradient, measured from its middle.
	local at = (cap - lean) / 2 * math.cos(r) ^ 2 / cap
	local soft = 0.5 * math.cos(r) / cap
	local clear = target.BackgroundTransparency
	target.BackgroundTransparency = 1
	local pieces: { Frame } = {}
	local function piece(name: string, position: UDim2, size: UDim2): Frame
		local f = ArcadeKit.Frame({
			Name = name,
			Position = position,
			Size = size,
			BackgroundColor3 = target.BackgroundColor3,
			BackgroundTransparency = clear,
			ZIndex = 0,
			Parent = target,
		})
		table.insert(pieces, f)
		return f
	end
	local function cutEnd(f: Frame, a: number, from: number, to: number)
		local g = Instance.new("UIGradient")
		g.Rotation = degrees
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, from),
			NumberSequenceKeypoint.new(math.clamp(a - soft, 0.001, 0.997), from),
			NumberSequenceKeypoint.new(math.clamp(a + soft, 0.003, 0.999), to),
			NumberSequenceKeypoint.new(1, to),
		})
		g.Parent = f
	end
	local l, e = if left then cap else 0, if right then cap else 0
	piece("Fill", UDim2.fromOffset(l, 0), UDim2.new(1, -l - e, 1, 0))
	if left then
		cutEnd(piece("CapL", UDim2.new(), UDim2.new(0, cap, 1, 0)), 0.5 - at, 1, 0)
	end
	if right then
		cutEnd(piece("CapR", UDim2.new(1, -cap, 0, 0), UDim2.new(0, cap, 1, 0)), 0.5 + at, 0, 1)
	end
	target:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		for _, f in pieces do
			f.BackgroundColor3 = target.BackgroundColor3
		end
	end)
	return pieces
end

-- Runs endless tweens only while `owner` is visible.
function ArcadeKit.WhileShown(owner: GuiObject, tweens: { Tween })
	local function sync()
		for _, tween in tweens do
			if owner.Visible then
				tween:Play()
			else
				tween:Pause()
			end
		end
	end
	owner:GetPropertyChangedSignal("Visible"):Connect(sync)
	sync()
end

-- Speed stripes sliding across a clipped frame. Returns the tween for WhileShown.
function ArcadeKit.Stripes(parent: GuiObject, strength: number, seconds: number, color: Color3?): Tween
	parent.ClipsDescendants = true
	local gap = 46
	local belt = ArcadeKit.Frame({
		Name = "Stripes",
		Position = UDim2.fromOffset(-gap * 2, 0),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Parent = parent,
	})
	for i = 0, 11 do
		ArcadeKit.Frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, i * gap, 0.5, 0),
			Size = UDim2.new(0, if i % 2 == 0 then 18 else 6, 2, 0),
			Rotation = 24,
			BackgroundColor3 = color or ArcadeKit.White,
			BackgroundTransparency = 1 - strength,
			ZIndex = 0,
			Parent = belt,
		})
	end
	return TweenService:Create(
		belt,
		TweenInfo.new(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
		{ Position = UDim2.fromOffset(0, 0) }
	)
end

-- A white hit of light over a frame, gone in a third of a second.
function ArcadeKit.Flash(target: GuiObject, slant: number?, height: number?)
	local f = ArcadeKit.Frame({
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = ArcadeKit.White,
		BackgroundTransparency = 0.1,
		ZIndex = 20,
		Parent = target,
	})
	local round = target:FindFirstChildOfClass("UICorner")
	if round then
		round:Clone().Parent = f
	end
	local pieces = if slant then ArcadeKit.Slant(f, slant, false, true, height) else { f }
	for _, piece in pieces do
		TweenService:Create(piece, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
	end
	task.delay(0.4, function()
		f:Destroy()
	end)
end

-- Comes in from the side and stops dead.
function ArcadeKit.SlideIn(target: GuiObject, from: number, seconds: number?)
	local home = target:GetAttribute("Home") or target.Position
	target:SetAttribute("Home", home)
	target.Position = home + UDim2.fromOffset(from, 0)
	TweenService:Create(
		target,
		TweenInfo.new(seconds or 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Position = home }
	):Play()
end

-- Hits its size from bigger, no wobble.
function ArcadeKit.Slam(target: GuiObject, from: number, seconds: number?)
	local scale = target:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Parent = target
	end
	local s = scale :: UIScale
	s.Scale = from
	TweenService
		:Create(s, TweenInfo.new(seconds or 0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

return ArcadeKit
