-- Live driver display for rigged cars: a SurfaceGui of text and shapes, sharp at any distance.
--   display:Update({ Mph, Rpm (0..1), Redline, Gear, Nitro, Boost, Left, Right, Warn })
local M = {}
M.__index = M

local INK = Color3.fromRGB(235, 242, 250)
local DIM = Color3.fromRGB(70, 84, 104)
local RED = Color3.fromRGB(255, 74, 60)
local BLUE = Color3.fromRGB(70, 160, 255)
local GREEN = Color3.fromRGB(80, 230, 110)
local TICKS = 41 -- marks round the rev counter
local START, SWEEP = -220, 260 -- degrees

local function make(class: string, props: { [string]: any }, parent: Instance): any
	local i = Instance.new(class)
	for k, v in props do
		(i :: any)[k] = v
	end
	i.Parent = parent
	return i
end

local function text(parent: Instance, t: string, x: number, y: number, w: number, h: number, colour: Color3?): TextLabel
	return make("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(w, h),
		TextScaled = true,
		Font = Enum.Font.GothamMedium,
		TextColor3 = colour or INK,
		Text = t,
	}, parent)
end

function M.new(part: BasePart, face: Enum.NormalId)
	local gui = make("SurfaceGui", {
		ResetOnSpawn = false,
		Name = "RigCluster",
		Face = face,
		LightInfluence = 0,
		Brightness = 1.6,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 600,
	}, part)
	local bg = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 14, 24), BorderSizePixel = 0 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0.12, 0) }, bg)
	local self = setmetatable({ Gui = gui, Ticks = {}, Last = {} }, M) :: any
	local dial = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.9, 0.9), SizeConstraint = Enum.SizeConstraint.RelativeYY }, bg)
	for i = 1, TICKS do
		local a = math.rad(START + SWEEP * (i - 1) / (TICKS - 1))
		local big = (i - 1) % 5 == 0
		self.Ticks[i] = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5 + 0.45 * math.cos(a), 0.5 + 0.45 * math.sin(a)),
			Size = UDim2.fromScale(if big then 0.075 else 0.045, 0.014),
			Rotation = math.deg(a),
			BorderSizePixel = 0,
			BackgroundColor3 = DIM,
		}, dial)
		if big then
			text(dial, tostring((i - 1) // 5), 0.5 + 0.35 * math.cos(a), 0.5 + 0.35 * math.sin(a), 0.09, 0.09)
		end
	end
	self.Gear = text(dial, "N", 0.5, 0.47, 0.3, 0.3)
	text(dial, "x1000 r/min", 0.5, 0.86, 0.34, 0.05, DIM)
	self.Speed = text(bg, "0", 0.13, 0.36, 0.2, 0.34)
	text(bg, "mph", 0.13, 0.58, 0.1, 0.09, DIM)
	self.Left = text(bg, "<", 0.27, 0.13, 0.05, 0.14, GREEN)
	self.Right = text(bg, ">", 0.73, 0.13, 0.05, 0.14, GREEN)
	self.Warn = text(bg, "", 0.5, 0.93, 0.5, 0.09, RED)
	self.Bars = {}
	for i, name in { "NITRO", "BOOST" } do
		local y = 0.3 + i * 0.17
		text(bg, name, 0.8, y - 0.06, 0.12, 0.07, DIM).TextXAlignment = Enum.TextXAlignment.Left
		local back = make("Frame", { Position = UDim2.fromScale(0.74, y), Size = UDim2.fromScale(0.2, 0.035), BackgroundColor3 = DIM, BorderSizePixel = 0 }, bg)
		self.Bars[name] = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = if name == "NITRO" then BLUE else INK, BorderSizePixel = 0 }, back)
	end
	gui.Adornee = part
	return self
end

-- Only writes what changed: cheap enough for every frame.
function M:Update(v: { [string]: any })
	local last = self.Last
	local mph = math.floor(v.Mph + 0.5)
	if last.Mph ~= mph then
		last.Mph = mph
		self.Speed.Text = tostring(mph)
	end
	if last.Gear ~= v.Gear then
		last.Gear = v.Gear
		self.Gear.Text = tostring(v.Gear)
	end
	local lit = math.floor(math.clamp(v.Rpm, 0, 1) * (v.Redline / 8000) * (TICKS - 1) + 0.5) + 1
	if last.Lit ~= lit then
		last.Lit = lit
		local red = v.Redline / 8000 * (TICKS - 1)
		for i, t in self.Ticks do
			t.BackgroundColor3 = if i > lit then DIM elseif i - 1 >= red - 2 then RED else INK
		end
	end
	if last.Warn ~= v.Warn then
		last.Warn = v.Warn
		self.Warn.Text = v.Warn or ""
	end
	self.Left.Visible = v.Left == true
	self.Right.Visible = v.Right == true
	self.Bars.BOOST.Size = UDim2.fromScale(math.clamp(v.Boost or 0, 0, 1), 1)
	self.Bars.NITRO.Size = UDim2.fromScale(math.clamp(v.Nitro or 0, 0, 1), 1) -- the car's Nitro attribute
end

return M
