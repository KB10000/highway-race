--!strict
-- Daily prize wheel (Abdur 2026-12-18, rebuilt 2026-12-22). Pops up once the player
-- has loaded in: past the loading screen and the menu, spawned in the city, standing still
-- (never over the loading screen; Abdur 2026-12-22). It stays until they spin or close it. A "SPIN"
-- menu button brings it back while a spin is left. The server (Server/DailyWheel) picks the
-- prize and rolls the cash; this only draws today's wheel (Shared/WheelMath) and spins it to
-- the slice it is told.
-- The wheel: each of the 8 wedges is a half-disc (a hard-step UIGradient on a circle) inside
-- a CanvasGroup whose own hard-step UIGradient masks the other side, so the two half-planes
-- cut out a 45-degree wedge. No images: icons, coins, confetti and glows are all drawn.
-- Every moving light and particle runs from one RenderStepped loop (`step`) that only exists
-- while the wheel is on screen; Low graphics gets fewer particles and no sunburst.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local WheelMath = require(AbdurShared:WaitForChild("WheelMath"))
local Quality = require(AbdurShared:WaitForChild("Quality"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))

local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild("Abdur_DailyWheel", 60) :: RemoteFunction?
if not remote then
	return
end
local wheelRemote = remote :: RemoteFunction

local C = UiKit.Colors
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local SLICES = WheelMath.SLICES
local STEP = 360 / SLICES
local PEG = STEP / 2 -- a gold peg every half slice; the pointer flicks on each one
local DISC = 352 -- wheel diameter (design px)
local RIM = DISC + 46
local PANEL = Vector2.new(830, 458)
local SPIN_INFO = TweenInfo.new(6.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local WIND_UP = TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SETTLE = TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local FLICK = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SOFT = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local OVERSHOOT = 3.5 -- degrees past the landing spot before rocking back

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local node = Instance.new(class)
	if node:IsA("GuiObject") then
		node.BorderSizePixel = 0
	end
	for key, value in props do
		(node :: any)[key] = value
	end
	node.Parent = parent
	return node
end

local function round(parent: Instance, scale: number?, offset: number?)
	make("UICorner", { CornerRadius = UDim.new(scale or 0, offset or 0) }, parent)
end

local function tween(node: Instance, info: TweenInfo, goal: { [string]: any }): Tween
	local t = TweenService:Create(node, info, goal)
	t:Play()
	return t
end

-- A circle centred on its parent (design px).
local function disk(parent: Instance, size: number, z: number, props: { [string]: any }?): Frame
	local node = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		ZIndex = z,
	}, parent)
	for key, value in props or {} do
		(node :: any)[key] = value
	end
	round(node, 0.5)
	return node
end

local function countdown(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	return if h > 0 then `{h}h {m}m` else `{m}m {seconds % 60}s`
end

-- Today's state from the server; waits for the save to load (nil after ~60 s of trying).
local function fetch(): { [string]: any }?
	for _ = 1, 30 do
		local ok, state = pcall(wheelRemote.InvokeServer, wheelRemote, "Get")
		if ok and typeof(state) == "table" and state.slices then
			return state
		end
		task.wait(2)
	end
	return nil
end

local state = fetch()
if not state then
	return
end
local slices: { WheelMath.Slice } = state.slices
local spins: number = state.spins or 0
local resetAt = os.clock() + (state.secondsLeft or 0)

-- Screen ------------------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "AbdurWheel",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 110, -- over the HUD and its panels
	Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
gui:SetAttribute("Owner", "Abdur")

make("Frame", {
	Name = "Dim",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(6, 3, 18),
	BackgroundTransparency = 0.28,
	Active = true, -- clicks don't fall through to the menu
}, gui)

-- Light beams that turn slowly around `parent`'s centre.
local FADE_ENDS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 1),
})
local function sunburst(parent: Instance, size: number, count: number, width: number, clear: number, z: number): Frame
	local host = make("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = z,
	}, parent)
	for k = 0, count - 1 do
		local ray = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0, width, 1, 0),
			Rotation = k * 180 / count,
			BackgroundColor3 = WHITE,
			BackgroundTransparency = clear,
		}, host)
		make("UIGradient", { Transparency = FADE_ENDS, Rotation = 90 }, ray)
	end
	return host
end
local function tintRays(host: Frame, a: Color3, b: Color3)
	for i, ray in host:GetChildren() do
		(ray :: Frame).BackgroundColor3 = if i % 2 == 0 then a else b
	end
end
local backRays = sunburst(gui, 1500, 9, 90, 0.86, 1)
tintRays(backRays, C.Pink, C.Accent)

local panel = make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(PANEL.X, PANEL.Y),
	BackgroundColor3 = Color3.fromRGB(38, 20, 78),
	Active = true,
	ZIndex = 2,
}, gui)
round(panel, 0, 22)
make("UIGradient", {
	Rotation = 60,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(150, 130, 190)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(235, 120, 190)),
	}),
}, panel)
local fit = make("UIScale", { Name = "Fit" }, panel)
local fitScale = 1

-- Scale the whole panel to fit (phones in landscape are ~390 px tall).
local function refit()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local view = camera.ViewportSize
	fitScale = math.min(1.3, view.X * 0.94 / PANEL.X, view.Y * 0.92 / PANEL.Y)
	fit.Scale = fitScale
end
refit()
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(refit)
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
end

-- Particles ---------------------------------------------------------------------------
-- One pool of small frames over the whole screen. Paper tumbles, sparks shrink and fade,
-- coins fall face-on. `step` moves the live ones; dead ones go back to the pool.

local fxLayer = make("Frame", {
	Name = "Fx",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 9,
}, gui)

type Bit = {
	node: Frame,
	kind: string,
	x: number,
	y: number,
	vx: number,
	vy: number,
	turn: number,
	w: number,
	h: number,
	age: number,
	life: number,
	gravity: number,
	phase: number,
}
local live: { Bit } = {}
local spare: { [string]: { Frame } } = { paper = {}, spark = {}, coin = {} }
local MAX_BITS = 220

local function bitFrame(kind: string): Frame
	local node = table.remove(spare[kind])
	if node then
		node.Visible = true
		return node
	end
	local made = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = WHITE }, fxLayer)
	if kind == "paper" then
		round(made, 0, 2)
	else
		round(made, 0.5)
	end
	if kind == "coin" then
		made.BackgroundColor3 = Color3.fromRGB(255, 205, 50)
		make("UIStroke", { Color = Color3.fromRGB(150, 85, 10), Thickness = 2 }, made)
		local face = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.66, 0.66),
			BackgroundColor3 = Color3.fromRGB(255, 236, 140),
		}, made)
		round(face, 0.5)
		make("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = UiKit.ArcadeFont,
			Text = "$",
			TextColor3 = Color3.fromRGB(150, 85, 10),
			TextScaled = true,
		}, face)
	end
	return made
end

local function throw(kind: string, at: Vector2, velocity: Vector2, color: Color3?, life: number, size: number)
	if #live >= MAX_BITS then
		return
	end
	local node = bitFrame(kind)
	if kind ~= "coin" then
		node.BackgroundColor3 = color or WHITE
		node.BackgroundTransparency = 0
	end
	table.insert(live, {
		node = node,
		kind = kind,
		x = at.X,
		y = at.Y,
		vx = velocity.X,
		vy = velocity.Y,
		turn = (math.random() - 0.5) * 700,
		w = size,
		h = if kind == "paper" then size * 1.5 else size,
		age = 0,
		life = life,
		gravity = if kind == "spark" then 260 else 950,
		phase = math.random() * 6,
	})
end

local function moveBits(dt: number)
	for i = #live, 1, -1 do
		local bit = live[i]
		bit.age += dt
		local node = bit.node
		if bit.age >= bit.life then
			node.Visible = false
			table.insert(spare[bit.kind], node)
			live[i] = live[#live]
			live[#live] = nil
			continue
		end
		local drag = if bit.kind == "paper" then 1.6 else 0.7
		bit.vx -= bit.vx * drag * dt
		bit.vy += (bit.gravity - bit.vy * drag) * dt
		bit.x += bit.vx * dt
		bit.y += bit.vy * dt
		local done = bit.age / bit.life
		node.Position = UDim2.fromOffset(bit.x, bit.y)
		if bit.kind == "paper" then
			-- Tumbling: the sheet turns edge-on and back.
			node.Size = UDim2.fromOffset(bit.w, bit.h * math.max(0.15, math.abs(math.cos(bit.age * 9 + bit.phase))))
			node.Rotation = bit.age * bit.turn
			node.BackgroundTransparency = math.max(0, (done - 0.75) * 4)
		elseif bit.kind == "spark" then
			local s = bit.w * (1 - done)
			node.Size = UDim2.fromOffset(s, s)
		else
			local s = bit.w * math.min(1, (1 - done) * 5)
			node.Size = UDim2.fromOffset(s * math.max(0.25, math.abs(math.cos(bit.age * 7 + bit.phase))), s)
		end
	end
end

-- Centre of a GuiObject in fxLayer's own pixels.
local function centreOf(node: GuiObject): Vector2
	return node.AbsolutePosition - fxLayer.AbsolutePosition + node.AbsoluteSize / 2
end
local function amount(n: number): number
	return if Quality.Get().low then math.ceil(n * 0.35) else n
end

local CONFETTI = { C.Accent, C.Pink, WHITE, C.Cyan, C.Lime }
-- Confetti cannons: a blast from each bottom corner of the panel, up and across.
local function cannons(color: Color3, n: number)
	local corner = panel.AbsolutePosition - fxLayer.AbsolutePosition
	local size = panel.AbsoluteSize
	for side = 0, 1 do
		local from = corner + Vector2.new(size.X * side, size.Y)
		for k = 1, amount(n) do
			local angle = math.rad(50 + math.random() * 38)
			local power = (750 + math.random() * 750) * fitScale
			local dir = Vector2.new(math.cos(angle) * (1 - 2 * side), -math.sin(angle))
			local tint = if k % 3 == 0 then color else CONFETTI[math.random(#CONFETTI)]
			throw("paper", from, dir * power, tint, 1.8 + math.random() * 1.1, 8 + math.random() * 5)
		end
	end
end
-- Sparks flying off a point in every direction.
local function sparks(at: Vector2, color: Color3, n: number, power: number)
	for k = 1, amount(n) do
		local angle = math.random() * math.pi * 2
		local speed = power * (0.35 + math.random() * 0.65)
		local dir = Vector2.new(math.cos(angle), math.sin(angle))
		throw("spark", at, dir * speed, if k % 2 == 0 then WHITE else color, 0.35 + math.random() * 0.45, 9)
	end
end
-- Coins jump out of a point and rain down.
local function coins(at: Vector2, n: number)
	for _ = 1, amount(n) do
		local angle = math.rad(55 + math.random() * 70)
		local power = (420 + math.random() * 460) * fitScale
		throw(
			"coin",
			at,
			Vector2.new(math.cos(angle), -math.sin(angle)) * power,
			nil,
			1.3 + math.random() * 0.5,
			20 + math.random() * 10
		)
	end
end

-- Stardust drifting up behind the wheel and the text.
local dust: { { node: Frame, x: number, y: number, speed: number, phase: number } } = {}
local dustLayer = make("Frame", {
	Name = "Dust",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	ZIndex = 1,
}, panel)
for i = 1, 26 do
	local size = 2 + i % 4
	local node = make("Frame", {
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = CONFETTI[i % #CONFETTI + 1],
		BackgroundTransparency = 1,
	}, dustLayer)
	round(node, 0.5)
	table.insert(dust, {
		node = node,
		x = math.random(),
		y = math.random(),
		speed = 0.02 + math.random() * 0.05,
		phase = math.random() * 6,
	})
end

-- Icons -------------------------------------------------------------------------------
-- Prize icons are drawn from shapes, not emoji. Each one sits centred in its frame and has
-- depth: a soft drop shadow, a top-lit gradient (cylinders get a side-lit one), a dark
-- outline, a gloss band across the top and a twinkle that pulses on its brightest spot.

local GLYPH_EDGE = Color3.fromRGB(28, 18, 40)
local GOLD = { Color3.fromRGB(255, 236, 140), Color3.fromRGB(224, 150, 34) }
local CHROME = { Color3.fromRGB(250, 252, 255), Color3.fromRGB(140, 152, 178) }
local MINT = { Color3.fromRGB(186, 246, 178), Color3.fromRGB(58, 156, 84) }
local WHEEL_FACE = { Color3.fromRGB(255, 96, 120), Color3.fromRGB(150, 24, 70) }
local glyph: Frame -- the frame being drawn into (drawGlyph sets it)
local inkScale = 1 -- outline thickness: thinner on the small icons on the wheel
local twinkles: { { scale: UIScale, phase: number } } = {} -- pulsed by `step`

type Look = {
	colors: { Color3 }?,
	side: boolean?, -- side-lit, for cylinders
	corner: UDim?,
	rotation: number?,
	gloss: boolean?,
	shadow: boolean?,
	stroke: number?,
	z: number?,
	parent: GuiObject?,
}

local function solid(x: number, y: number, w: number, h: number, look: Look): Frame
	local parent = look.parent or glyph
	local z = look.z or 36
	if look.shadow ~= false then
		local drop = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x + 0.025, y + 0.035),
			Size = UDim2.fromScale(w, h),
			Rotation = look.rotation or 0,
			BackgroundColor3 = GLYPH_EDGE,
			BackgroundTransparency = 0.55,
			ZIndex = z - 1,
		}, parent)
		if look.corner then
			make("UICorner", { CornerRadius = look.corner }, drop)
		end
	end
	local node = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(w, h),
		Rotation = look.rotation or 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = z,
	}, parent)
	if look.corner then
		make("UICorner", { CornerRadius = look.corner }, node)
	end
	local colors = look.colors or GOLD
	make("UIGradient", {
		Rotation = if look.side then 0 else 90,
		Color = if look.side
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, colors[2]),
				ColorSequenceKeypoint.new(0.35, colors[1]),
				ColorSequenceKeypoint.new(1, colors[2]),
			})
			else ColorSequence.new(colors[1], colors[2]),
	}, node)
	if (look.stroke or 2.5) > 0 then
		make("UIStroke", { Color = GLYPH_EDGE, Thickness = (look.stroke or 2.5) * inkScale }, node)
	end
	if look.gloss then
		local gloss = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.08),
			Size = UDim2.fromScale(0.8, 0.3),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.45,
			ZIndex = z + 1,
		}, node)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, gloss)
		make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new(0, 1),
		}, gloss)
	end
	return node
end

local function twinkle(x: number, y: number, size: number)
	local star = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(size * 1.25, size * 1.25),
		BackgroundTransparency = 1,
		ZIndex = 40,
	}, glyph)
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	for k = 0, 1 do
		local ray = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = if k == 0 then UDim2.fromScale(0.16, 1) else UDim2.fromScale(1, 0.16),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 40,
		}, star)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ray)
		make("UIGradient", { Rotation = if k == 0 then 90 else 0, Transparency = fade }, ray)
	end
	local core = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.26, 0.26),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 41,
	}, star)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, core)
	local pulse = make("UIScale", { Scale = 0.55 }, star)
	table.insert(twinkles, { scale = pulse, phase = #twinkles * 1.7 })
end

local function glyphText(parent: GuiObject, text: string, color: Color3, z: number)
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = UiKit.ArcadeFont,
		Text = text,
		TextColor3 = color,
		TextScaled = true,
		ZIndex = z,
	}, parent)
end

local ROUND = UDim.new(0.5, 0)

-- One banknote with a printed inner frame.
local function bill(x: number, y: number, turn: number, z: number): Frame
	local note =
		solid(x, y, 0.84, 0.46, { colors = MINT, corner = UDim.new(0.1, 0), rotation = turn, gloss = true, z = z })
	local frame = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.74),
		BackgroundTransparency = 1,
		ZIndex = z + 1,
	}, note)
	make("UICorner", { CornerRadius = UDim.new(0.12, 0) }, frame)
	make("UIStroke", { Color = Color3.fromRGB(40, 120, 60), Thickness = 2 * inkScale }, frame)
	return note
end

-- A gold coin with a pressed inner ring and a $.
local function coin(x: number, y: number, size: number, z: number)
	local rim = solid(x, y, size, size, { corner = ROUND, z = z })
	local face = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.74, 0.74),
		BackgroundColor3 = Color3.fromRGB(255, 226, 110),
		ZIndex = 1,
	}, rim)
	make("UICorner", { CornerRadius = ROUND }, face)
	glyphText(face, "$", Color3.fromRGB(140, 76, 8), 2)
end

-- Draws the icon `kind` into `host`; `ink` thins the outlines on small icons.
local function drawGlyph(host: Frame, kind: string, tint: Color3, ink: number)
	glyph = host
	inkScale = ink
	for i = #twinkles, 1, -1 do
		if not twinkles[i].scale:IsDescendantOf(game) and twinkles[i].scale.Parent == nil then
			table.remove(twinkles, i)
		end
	end
	local tintColors = { tint:Lerp(Color3.new(1, 1, 1), 0.45), tint:Lerp(Color3.new(0, 0, 0), 0.35) }
	if kind == "Cash" then
		bill(0.5, 0.42, -10, 35)
		bill(0.5, 0.56, 4, 38)
		coin(0.5, 0.57, 0.36, 41)
		twinkle(0.64, 0.42, 0.26)
	elseif kind == "CashBig" then
		-- A fat stack: three fanned bills with coins spilling in front.
		bill(0.5, 0.26, -16, 32)
		bill(0.5, 0.38, 8, 35)
		bill(0.5, 0.52, -5, 38)
		coin(0.2, 0.76, 0.34, 41)
		coin(0.8, 0.76, 0.34, 41)
		coin(0.5, 0.78, 0.42, 43)
		twinkle(0.6, 0.62, 0.26)
		twinkle(0.2, 0.24, 0.2)
	elseif kind == "Jackpot" then
		-- One huge coin between two small ones, under a three-point crown.
		coin(0.14, 0.72, 0.32, 35)
		coin(0.86, 0.72, 0.32, 35)
		coin(0.5, 0.6, 0.7, 38)
		for k = -1, 1 do
			solid(0.5 + k * 0.17, 0.17 + math.abs(k) * 0.03, 0.17, 0.17, { rotation = 45, z = 41, shadow = false })
		end
		solid(0.5, 0.265, 0.54, 0.11, { corner = UDim.new(0.3, 0), z = 43, gloss = true })
		twinkle(0.7, 0.4, 0.3)
		twinkle(0.3, 0.12, 0.2)
	elseif kind == "Spin" then
		-- A little prize wheel: gold rim with bulbs, coloured face, spokes and a gold hub.
		solid(0.5, 0.5, 0.92, 0.92, { corner = ROUND, z = 35, stroke = 3 })
		local face = solid(0.5, 0.5, 0.72, 0.72, { colors = WHEEL_FACE, corner = ROUND, z = 37, shadow = false })
		for k = 0, 3 do
			local spoke = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.06, 0.94),
				Rotation = k * 45,
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = if k % 2 == 0 then 0.15 else 0.5,
				ZIndex = 38,
			}, face)
			make("UICorner", { CornerRadius = ROUND }, spoke)
		end
		for k = 0, 7 do
			local angle = math.rad(k * 45 + 22.5)
			local bulb = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + 0.41 * math.sin(angle), 0.5 - 0.41 * math.cos(angle)),
				Size = UDim2.fromScale(0.07, 0.07),
				BackgroundColor3 = if k % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(255, 120, 90),
				ZIndex = 37,
			}, glyph)
			make("UICorner", { CornerRadius = ROUND }, bulb)
		end
		solid(0.5, 0.5, 0.22, 0.22, { corner = ROUND, z = 39, gloss = true })
		twinkle(0.3, 0.26, 0.26)
	elseif kind == "Paint" then
		-- Spray can: chrome body with a rainbow label, a cap in the paint colour and a nozzle.
		local body = solid(0.5, 0.6, 0.46, 0.6, { colors = CHROME, side = true, corner = UDim.new(0.14, 0), z = 36 })
		local band = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.56),
			Size = UDim2.fromScale(1, 0.38),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 37,
		}, body)
		make("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 100)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 205, 60)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 210, 255)),
			}),
		}, band)
		solid(0.5, 0.27, 0.36, 0.08, { colors = CHROME, corner = UDim.new(0.4, 0), z = 36, shadow = false })
		solid(0.5, 0.17, 0.28, 0.14, {
			colors = { Color3.fromRGB(255, 120, 140), Color3.fromRGB(200, 30, 70) },
			corner = UDim.new(0.25, 0),
			gloss = true,
			z = 37,
		})
		solid(0.5, 0.07, 0.1, 0.07, { colors = CHROME, corner = UDim.new(0.3, 0), z = 36, stroke = 2 })
		twinkle(0.36, 0.44, 0.24)
	elseif kind == "Nitro" then
		-- Nitro bottle: side-lit tank in the prize colour, chrome neck and valve, N2O label.
		local tank = solid(0.5, 0.6, 0.44, 0.64, { colors = tintColors, side = true, corner = ROUND, z = 36 })
		local tag = solid(0.5, 0.5, 1, 0.3, { colors = CHROME, z = 37, shadow = false, stroke = 0, parent = tank })
		glyphText(tag, "N2O", GLYPH_EDGE, 38)
		solid(0.5, 0.22, 0.16, 0.1, { colors = CHROME, side = true, z = 35, shadow = false, stroke = 2 })
		solid(0.5, 0.13, 0.36, 0.08, { colors = CHROME, corner = UDim.new(0.4, 0), gloss = true, z = 37 })
		twinkle(0.38, 0.4, 0.24)
	elseif kind == "Key" then
		-- Gold key on a diagonal: round bow with a hole, shaft and two teeth, centred as a whole.
		local key = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.96, 0.96),
			Rotation = -45,
			BackgroundTransparency = 1,
			ZIndex = 35,
		}, glyph)
		solid(0.68, 0.5, 0.58, 0.13, { corner = UDim.new(0.3, 0), z = 36, parent = key })
		solid(0.82, 0.62, 0.08, 0.14, { z = 36, parent = key, shadow = false })
		solid(0.93, 0.63, 0.08, 0.16, { z = 36, parent = key, shadow = false })
		local bow = solid(0.24, 0.5, 0.44, 0.44, { corner = ROUND, gloss = true, z = 38, parent = key })
		local hole = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.36, 0.36),
			BackgroundColor3 = tint,
			ZIndex = 40,
		}, bow)
		make("UICorner", { CornerRadius = ROUND }, hole)
		make("UIStroke", { Color = GLYPH_EDGE, Thickness = 2.5 * inkScale }, hole)
		twinkle(0.28, 0.6, 0.24)
	else
		local star = solid(0.5, 0.5, 0.7, 0.7, { corner = ROUND, gloss = true })
		glyphText(star, "★", Color3.fromRGB(120, 70, 10), 38)
		twinkle(0.68, 0.3, 0.24)
	end
end

-- Wheel -------------------------------------------------------------------------------

local stage = make("Frame", { -- the wheel with its glow; zooms in as the spin slows down
	Name = "Stage",
	Position = UDim2.fromOffset(28, (PANEL.Y - RIM) / 2),
	Size = UDim2.fromOffset(RIM, RIM),
	BackgroundTransparency = 1,
	ZIndex = 3,
}, panel)
local stageZoom = make("UIScale", {}, stage)

-- Soft glow behind the wheel: stacked see-through circles that breathe.
local halo: { Frame } = {}
for k = 1, 5 do
	table.insert(halo, disk(stage, RIM + k * 13, -k, { BackgroundColor3 = C.Pink, BackgroundTransparency = 0.9 }))
end
local function tintHalo(color: Color3)
	for _, ring in halo do
		tween(ring, SOFT, { BackgroundColor3 = color })
	end
end

local holder = disk(stage, RIM, 1, { Name = "Wheel", BackgroundColor3 = Color3.fromRGB(24, 12, 48) })
-- Neon rim: a colour ring that keeps running round the wheel.
local rimStroke = make("UIStroke", { Color = WHITE, Thickness = 6 }, holder)
local rimGlow = make("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.Accent),
		ColorSequenceKeypoint.new(0.35, C.Pink),
		ColorSequenceKeypoint.new(0.65, C.Cyan),
		ColorSequenceKeypoint.new(1, C.Accent),
	}),
}, rimStroke)

-- Rim lights, each with its own little glow.
type Bulb = { core: Frame, glow: Frame }
local bulbs: { Bulb } = {}
for i = 1, 24 do
	local angle = math.rad((i - 1) * 15 + 7.5)
	local r = RIM / 2 - 12
	local spot = UDim2.new(0.5, math.sin(angle) * r, 0.5, -math.cos(angle) * r)
	local glow = disk(holder, 19, 2, { Position = spot, BackgroundTransparency = 0.7 })
	local core = disk(holder, 9, 3, { Position = spot })
	table.insert(bulbs, { core = core, glow = glow })
end
local BULB_OFF = Color3.fromRGB(82, 52, 120)
local function light(i: number, color: Color3?)
	local bulb = bulbs[i]
	bulb.core.BackgroundColor3 = color or BULB_OFF
	bulb.glow.BackgroundColor3 = color or BULB_OFF
	bulb.glow.BackgroundTransparency = if color then 0.62 else 1
end
-- Chasing lights: bands of lit bulbs run round the rim.
local function chase(turn: number)
	for i = 1, #bulbs do
		local k = (i - turn) % 6
		light(i, if k < 3 then (if (i - turn) % 12 < 6 then C.Accent else C.Pink) else nil)
	end
end
local function flashBulbs(on: boolean, color: Color3)
	for i = 1, #bulbs do
		light(i, if (i % 2 == 0) == on then color else WHITE)
	end
end

local disc = disk(holder, DISC, 4, { Name = "Disc", BackgroundTransparency = 1 })
local HALF_STEP = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.499, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 0),
})
-- Shades a wedge from its lit edge to its shadowed edge, so the wheel looks cut, not flat.
local WEDGE_SHADE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.5, WHITE),
	ColorSequenceKeypoint.new(0.86, Color3.fromRGB(150, 140, 175)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 140, 175)),
})

type Wedge = { group: CanvasGroup, spoke: Frame, icon: UIScale }
local wedges: { Wedge } = {}
local function drawSlices()
	disc:ClearAllChildren()
	table.clear(wedges)
	table.clear(twinkles)
	for index, slice in slices do
		local start = (index - 1) * STEP
		-- Angles run clockwise from 12 o'clock. A hard-step gradient with Rotation r keeps the
		-- half-disc from r to r + 180: the face keeps start..start+180, the group's mask keeps
		-- (start+STEP-180)..(start+STEP), and together they leave start..start+STEP.
		local group = make("CanvasGroup", {
			Name = `Slice{index}`,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 1,
		}, disc)
		make("UIGradient", { Rotation = start + STEP - 180, Transparency = HALF_STEP }, group)
		local face = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(slice.color) }, group)
		round(face, 0.5)
		make("UIGradient", { Rotation = start, Transparency = HALF_STEP, Color = WEDGE_SHADE }, face)
		-- Label and icon along the slice's middle, near the rim. GUI rotation turns about the
		-- frame's centre, so the spoke spans the whole diameter and they sit in its top end.
		local spoke = make("Frame", {
			Name = `Spoke{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(112, DISC),
			Rotation = start + STEP / 2,
			BackgroundTransparency = 1,
			ZIndex = 20,
		}, disc)
		local label = make("TextLabel", {
			Position = UDim2.fromOffset(0, 11),
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			FontFace = UiKit.ArcadeFont,
			Text = slice.label,
			TextColor3 = WHITE,
			TextSize = 19,
			ZIndex = 21,
		}, spoke)
		make("UIStroke", { Color = GLYPH_EDGE, Thickness = 2.2 }, label)
		local icon = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 72),
			Size = UDim2.fromOffset(70, 70),
			BackgroundTransparency = 1,
			ZIndex = 21,
		}, spoke)
		drawGlyph(icon, slice.icon, rgb(slice.color), 0.65)
		table.insert(wedges, { group = group, spoke = spoke, icon = make("UIScale", {}, icon) })
	end
	-- Slice edges (each full-diameter line is two of them) and the gold pegs.
	for index = 1, SLICES // 2 do
		make("Frame", {
			Name = `Line{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(3, DISC),
			Rotation = (index - 1) * STEP,
			BackgroundColor3 = Color3.fromRGB(255, 226, 150),
			ZIndex = 19,
		}, disc)
	end
	for k = 0, 360 / PEG - 1 do
		local angle = math.rad(k * PEG)
		local r = DISC / 2 - 1
		local peg = disk(disc, if k % 2 == 0 then 12 else 8, 22, {
			Position = UDim2.new(0.5, math.sin(angle) * r, 0.5, -math.cos(angle) * r),
			BackgroundColor3 = GOLD[1],
		})
		make("UIStroke", { Color = Color3.fromRGB(120, 66, 10), Thickness = 1.5 }, peg)
	end
end
drawSlices()

-- Speed streaks over the wheel, shown by how fast it turns.
local streaks = disk(holder, DISC, 5, { Name = "Streaks", BackgroundTransparency = 1 })
local streakLines: { Frame } = {}
for k = 0, 9 do
	local line = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(if k % 2 == 0 then 16 else 7, DISC - 6),
		Rotation = k * 18,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
	}, streaks)
	make("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.32, 1),
			NumberSequenceKeypoint.new(0.68, 1),
			NumberSequenceKeypoint.new(1, 0),
		}),
	}, line)
	table.insert(streakLines, line)
end
-- Glass: a still highlight over the top of the wheel, and a shaded inner edge.
local glass = disk(holder, DISC - 8, 6, { Name = "Glass", BackgroundColor3 = WHITE })
make("UIGradient", {
	Rotation = 90,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.42, 0.95),
		NumberSequenceKeypoint.new(0.5, 1),
		NumberSequenceKeypoint.new(1, 1),
	}),
}, glass)
local edge = disk(holder, DISC, 6, { Name = "Edge", BackgroundTransparency = 1 })
make("UIStroke", { Color = Color3.fromRGB(255, 214, 90), Thickness = 3 }, edge)

-- The hub is a button too: tap the middle of the wheel to spin it.
disk(holder, 122, 7, { BackgroundColor3 = BLACK, BackgroundTransparency = 0.62 })
local hubGlow = disk(holder, 108, 7, { BackgroundColor3 = C.Accent, BackgroundTransparency = 0.7 })
local hub = make("TextButton", {
	Name = "SpinHub",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(92, 92),
	BackgroundColor3 = C.Accent,
	AutoButtonColor = false,
	FontFace = UiKit.ArcadeFont,
	Text = "SPIN",
	TextColor3 = C.Ink,
	TextSize = 29,
	ZIndex = 8,
}, holder)
round(hub, 0.5)
make("UIStroke", {
	Name = "Outline",
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = WHITE,
	Thickness = 4,
}, hub)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(240, 150, 90)) }, hub)

-- Pointer at 12 o'clock: a jewel whose lower tip points into the wheel.
local pointer = make("Frame", {
	Name = "Pointer",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0, 11),
	Size = UDim2.fromOffset(36, 36),
	Rotation = 45,
	BackgroundColor3 = C.Pink,
	ZIndex = 10,
}, holder)
round(pointer, 0, 6)
make("UIStroke", { Color = WHITE, Thickness = 3.5 }, pointer)
make("UIGradient", {
	Rotation = 45,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.49, Color3.fromRGB(255, 190, 215)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(200, 120, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 60, 100)),
	}),
}, pointer)
local pointerFlick = TweenService:Create(pointer, FLICK, { Rotation = 45 })

-- Right column -------------------------------------------------------------------------

local column = make("Frame", {
	Name = "Info",
	Position = UDim2.fromOffset(28 + RIM + 44, 34),
	Size = UDim2.new(1, -(28 + RIM + 44 + 30), 1, -68),
	BackgroundTransparency = 1,
	ZIndex = 3,
}, panel)

local title = make("TextLabel", {
	Name = "Title",
	Size = UDim2.new(1, 0, 0, 58),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	Text = "DAILY SPIN",
	TextColor3 = WHITE,
	TextSize = 57,
}, column)
make("UIStroke", { Color = C.Ink, Thickness = 4 }, title)
-- Gold lettering with a band of light running through it.
local titleShine = make("UIGradient", {
	Rotation = 18,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 190, 20)),
		ColorSequenceKeypoint.new(0.42, Color3.fromRGB(255, 214, 40)),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.58, Color3.fromRGB(255, 160, 60)),
		ColorSequenceKeypoint.new(1, C.Pink),
	}),
}, title)

-- The prize card: the top prize before the spin, the win after it.
local card = make("Frame", {
	Name = "Card",
	Position = UDim2.fromOffset(0, 74),
	Size = UDim2.new(1, 0, 0, 150),
	BackgroundColor3 = Color3.fromRGB(20, 10, 42),
}, column)
round(card, 0, 16)
local cardEdge = make("UIStroke", { Color = C.Pink, Thickness = 3 }, card)
local cardPop = make("UIScale", {}, card)
local caption = make("TextLabel", {
	Name = "Caption",
	Position = UDim2.fromOffset(12, 14),
	Size = UDim2.new(1, -24, 0, 24),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	TextColor3 = C.Cyan,
	TextSize = 21,
}, card)
local result = make("TextLabel", {
	Name = "Result",
	Position = UDim2.fromOffset(14, 40),
	Size = UDim2.new(1, -28, 0, 62),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	TextColor3 = C.Accent,
	TextScaled = true,
	TextWrapped = true,
}, card)
make("UITextSizeConstraint", { MaxTextSize = 54 }, result)
make("UIStroke", { Color = C.Ink, Thickness = 3 }, result)
local note = UiKit.Text({
	Name = "Note",
	Position = UDim2.new(0, 12, 1, -40),
	Size = UDim2.new(1, -24, 0, 24),
	TextColor3 = Color3.fromRGB(214, 206, 240),
	TextScaled = false,
	TextSize = 17,
	TextXAlignment = Enum.TextXAlignment.Center,
})
note.Parent = card

local info = UiKit.Text({
	Name = "Spins",
	Position = UDim2.new(0, 0, 1, -158),
	Size = UDim2.new(1, 0, 0, 24),
	TextColor3 = Color3.fromRGB(214, 206, 240),
	TextScaled = false,
	TextSize = 18,
	TextXAlignment = Enum.TextXAlignment.Center,
})
info.Parent = column

local spinButton = UiKit.Button({
	Name = "SpinButton",
	Position = UDim2.new(0, 0, 1, -128),
	Size = UDim2.new(1, 0, 0, 74),
	BackgroundColor3 = C.Accent,
	TextColor3 = C.Ink,
	TextStrokeTransparency = 1,
	Text = "SPIN",
})
spinButton:SetAttribute("UiSound", "WindUp")
hub:SetAttribute("UiSound", "WindUp")
make("UITextSizeConstraint", { MaxTextSize = 38 }, spinButton)
spinButton.Parent = column

local closeButton = UiKit.Button({
	Name = "CloseButton",
	Position = UDim2.new(0, 0, 1, -44),
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundColor3 = Color3.fromRGB(74, 52, 128),
	Text = "LATER",
})
make("UITextSizeConstraint", { MaxTextSize = 20 }, closeButton)
closeButton.Parent = column

UiKit.Polish(panel, 22)

-- Menu button: brings the wheel back while a spin is left.
local menuButton = UiKit.MenuButton("WheelButton", "SPIN", "", 0)
menuButton.BackgroundColor3 = C.Accent
menuButton.TextColor3 = C.Ink

-- State ------------------------------------------------------------------------------

local spinning = false
local idle = true -- the wheel drifts slowly until it is spun
local winning: Color3? = nil -- bulbs flash in this colour while a prize is shown
local rotation = 0

local function showTopPrize()
	caption.Text = "TODAY'S TOP PRIZE"
	result.Text = UiKit.FormatCash(WheelMath.topCash(slices))
	result.TextColor3 = C.Accent
	cardEdge.Color = C.Pink
	note.Text = "Every cash prize is a surprise amount"
end
showTopPrize()

local function refresh()
	local left = math.max(0, resetAt - os.clock())
	if spinning then
		return
	end
	local ready = spins > 0
	info.Text = if ready then `{spins} spin{if spins == 1 then "" else "s"} left` else `New wheel in {countdown(left)}`
	spinButton.Text = if ready then "SPIN" else "SEE YOU TOMORROW"
	spinButton.Active = ready
	spinButton.BackgroundColor3 = if ready then C.Accent else Color3.fromRGB(74, 52, 128)
	spinButton.TextColor3 = if ready then C.Ink else C.Muted
	hub.Active = ready
	hub.Text = if ready then "SPIN" else "DONE"
	closeButton.Text = if ready then "LATER" else "CLOSE"
	menuButton.Visible = ready
end

-- The one animation loop: glow, lights, dust, twinkles, streaks and particles.
local clock = 0
local lastBulb = -1
local lastAngle = 0
local speed = 0 -- degrees per second, smoothed
local rays: Frame -- the reveal card's rays (built below)
local function step(dt: number)
	dt = math.min(dt, 0.1)
	clock += dt
	if idle then
		rotation = (rotation + dt * 5) % 360
		disc.Rotation = rotation
		lastAngle = rotation
	end
	speed += (math.abs(disc.Rotation - lastAngle) / dt - speed) * math.min(1, dt * 12)
	lastAngle = disc.Rotation
	local rush = math.clamp(speed / 900, 0, 1)
	local pulse = 0.5 + 0.5 * math.sin(clock * 2.6)

	rimGlow.Rotation = (clock * (70 + rush * 400)) % 360
	for k, ring in halo do
		ring.BackgroundTransparency = 0.95 - 0.05 * pulse - 0.05 * rush + k * 0.004
	end
	hubGlow.BackgroundTransparency = 0.82 - 0.3 * pulse
	hubGlow.Size = UDim2.fromOffset(104 + 14 * pulse, 104 + 14 * pulse)
	streaks.Rotation = (clock * 760) % 360
	for k, line in streakLines do
		line.BackgroundTransparency = 1 - rush * (if k % 2 == 0 then 0.34 else 0.2)
	end
	titleShine.Offset = Vector2.new(((clock * 0.45) % 2.4) - 1.2, 0)

	local low = Quality.Get().low
	backRays.Visible = not low
	backRays.Rotation = (clock * 7) % 360
	if rays.Visible then
		rays.Rotation = (clock * 24) % 360
	end
	for i, mote in dust do
		mote.y -= mote.speed * dt
		if mote.y < -0.02 then
			mote.y = 1.02
			mote.x = math.random()
		end
		local node = mote.node
		node.Visible = not low or i % 3 == 0
		node.Position = UDim2.fromScale(mote.x + math.sin(clock * 0.6 + mote.phase) * 0.012, mote.y)
		node.BackgroundTransparency = 0.55 + 0.4 * math.sin(clock * 2.2 + mote.phase)
	end
	for _, star in twinkles do
		star.scale.Scale = 0.55 + 0.55 * math.max(0, math.sin(clock * 3 + star.phase))
	end

	local beat = math.floor(clock * (if winning then 9 elseif spinning then 22 else 7))
	if beat ~= lastBulb then
		lastBulb = beat
		if winning then
			flashBulbs(beat % 2 == 0, winning)
		else
			chase(beat)
		end
	end
	moveBits(dt)
end

local loop: RBXScriptConnection? = nil
local function open()
	gui.Enabled = true
	if not loop then
		loop = RunService.RenderStepped:Connect(step)
	end
	-- Pop open: the panel springs to size while the wheel whirls in.
	UiKit.PlaySound("Open")
	fit.Scale = fitScale * 0.7
	tween(fit, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fitScale })
	stage.Rotation = -120
	tween(stage, TweenInfo.new(0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Rotation = 0 })
	refresh()
end

local function close()
	if spinning then
		return
	end
	UiKit.PlaySound("Close")
	local shrink =
		tween(fit, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = fitScale * 0.8 })
	shrink.Completed:Wait()
	gui.Enabled = false
	fit.Scale = fitScale
	if loop then
		loop:Disconnect()
		loop = nil
	end
end

-- A new day while the game is open: fetch the new wheel.
local function newDay()
	local fresh = fetch()
	if fresh and not spinning then
		slices = fresh.slices
		spins = fresh.spins or 0
		resetAt = os.clock() + (fresh.secondsLeft or 0)
		rotation = 0
		idle = true
		drawSlices()
		showTopPrize()
		refresh()
	else
		resetAt = os.clock() + 60 -- try again in a minute
	end
end

-- Rings of light racing out from the wheel.
local function shockwave(color: Color3, count: number)
	for k = 1, count do
		task.delay((k - 1) * 0.13, function()
			local ring = disk(stage, RIM * 0.5, 12, { BackgroundTransparency = 1 })
			local line = make("UIStroke", { Color = if k % 2 == 0 then WHITE else color, Thickness = 14 }, ring)
			local out = TweenInfo.new(0.75, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			tween(ring, out, { Size = UDim2.fromOffset(RIM * 1.7, RIM * 1.7) })
			tween(line, out, { Thickness = 0, Transparency = 1 }).Completed:Wait()
			ring:Destroy()
		end)
	end
end
-- A white flash over the wheel and a bump of the whole panel.
local function flash(strength: number)
	local glow = disk(holder, RIM, 11, { BackgroundTransparency = 1 - 0.8 * strength })
	tween(glow, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	task.delay(0.6, glow.Destroy, glow)
	fit.Scale = fitScale * (1 + 0.05 * strength)
	tween(fit, POP, { Scale = fitScale })
end
-- The winning slice stays lit and its icon jumps; the others go dark. nil = all lit again.
local function spotlight(index: number?)
	for i, wedge in wedges do
		local on = index == nil or i == index
		tween(wedge.group, SOFT, { GroupColor3 = if on then WHITE else Color3.fromRGB(70, 62, 96) })
		tween(wedge.icon, POP, { Scale = if index == i then 1.35 elseif on then 1 else 0.85 })
	end
end

-- Reward reveal: once the wheel lands, a card drops over the panel with turning rays, a
-- medallion in the prize colour with the prize's icon, the prize itself in big letters
-- (cash counts up with coins pouring out) and a COLLECT button.
local REVEAL_IN = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local reveal = make("Frame", {
	Name = "Reveal",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(12, 6, 30),
	BackgroundTransparency = 1,
	Visible = false,
	Active = true,
	ZIndex = 30,
	ClipsDescendants = true,
}, panel)
round(reveal, 0, 22)
local rayBox = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.38),
	BackgroundTransparency = 1,
	ZIndex = 1,
}, reveal)
rays = sunburst(rayBox, 1100, 10, 74, 0.72, 1)
rays.Visible = false
local medal = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.38),
	Size = UDim2.fromOffset(170, 170),
	BackgroundColor3 = C.Accent,
	ZIndex = 3,
}, reveal)
round(medal, 0.5)
local medalRing = make("UIStroke", { Color = WHITE, Thickness = 7 }, medal)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(140, 125, 170)) }, medal)
local medalPop = make("UIScale", { Scale = 0 }, medal)
local medalIcon = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.68, 0.68),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, medal)
local revealTitle = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.035),
	Size = UDim2.new(0.8, 0, 0, 46),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	Text = "YOU WON!",
	TextColor3 = C.Accent,
	TextScaled = true,
	ZIndex = 4,
}, reveal)
make("UIStroke", { Color = C.Ink, Thickness = 4 }, revealTitle)
local prize = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.7),
	Size = UDim2.new(0.86, 0, 0, 74),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	Text = "",
	TextColor3 = WHITE,
	TextScaled = true,
	ZIndex = 4,
}, reveal)
make("UIStroke", { Color = C.Ink, Thickness = 4 }, prize)
local prizePop = make("UIScale", { Scale = 0 }, prize)
local collect = UiKit.Button({
	Name = "Collect",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -20),
	Size = UDim2.fromOffset(280, 62),
	BackgroundColor3 = C.Accent,
	TextColor3 = C.Ink,
	TextStrokeTransparency = 1,
	Text = "COLLECT",
	ZIndex = 5,
})
collect:SetAttribute("UiSound", "Unlock")
make("UITextSizeConstraint", { MaxTextSize = 36 }, collect)
collect.Parent = reveal
local collected = Instance.new("BindableEvent")

local function showReveal(slice: WheelMath.Slice, cash: number?, text: string, big: boolean)
	local color = rgb(slice.color)
	medal.BackgroundColor3 = color
	medalRing.Color = color:Lerp(WHITE, 0.6)
	medalIcon:ClearAllChildren()
	drawGlyph(medalIcon, slice.icon, color, 1)
	revealTitle.Text = if slice.icon == "Jackpot" then "JACKPOT!" else "YOU WON!"
	prize.Text = if cash then "$0" else text
	prize.TextColor3 = color:Lerp(WHITE, 0.55)
	tintRays(rays, color, color:Lerp(WHITE, 0.6))
	reveal.BackgroundTransparency = 1
	reveal.Visible = true
	rays.Visible = true
	collect.Visible = false
	medalPop.Scale = 0
	prizePop.Scale = 0
	tween(reveal, TweenInfo.new(0.25), { BackgroundTransparency = 0.06 })
	task.wait(0.12)
	UiKit.PlaySound("Reveal")
	tween(medalPop, REVEAL_IN, { Scale = 1 })
	sparks(centreOf(medal), color, 26, 620)
	task.wait(0.3)
	tween(prizePop, REVEAL_IN, { Scale = 1 })
	if cash then
		-- The amount counts up, coins jumping out and the pitch climbing with it.
		local time = if big then 2 else 1.3
		local began = os.clock()
		local nextCoin = 0
		while true do
			local done = math.min(1, (os.clock() - began) / time)
			prize.Text = UiKit.FormatCash(math.floor(cash * (1 - (1 - done) ^ 3)))
			if done >= 1 then
				break
			end
			if done >= nextCoin then
				nextCoin += 0.07
				UiKit.PlaySound("Coin", 0.9 + done * 0.7)
				coins(centreOf(medal), if big then 5 else 3)
			end
			task.wait()
		end
	end
	prizePop.Scale = 1.3
	tween(prizePop, POP, { Scale = 1 })
	UiKit.PlaySound(if big then "Win" else "WinSmall")
	cannons(color, if big then 60 else 30)
	sparks(centreOf(prize), color, 18, 520)
	task.wait(0.4)
	collect.Visible = true
	-- The medallion keeps rocking gently until the prize is collected.
	task.spawn(function()
		local t = 0
		while reveal.Visible do
			t += task.wait()
			medal.Rotation = math.sin(t * 2.4) * 6
		end
		medal.Rotation = 0
	end)
end

local collecting = false
collect.Activated:Connect(function()
	if not reveal.Visible or collecting then
		return
	end
	collecting = true
	sparks(centreOf(collect), C.Accent, 22, 560)
	local shrink = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	tween(medalPop, shrink, { Scale = 0 })
	tween(prizePop, shrink, { Scale = 0 })
	collect.Visible = false
	tween(reveal, TweenInfo.new(0.28), { BackgroundTransparency = 1 }).Completed:Wait()
	reveal.Visible = false
	rays.Visible = false
	collecting = false
	collected:Fire()
end)

local function setButtons(on: boolean)
	spinButton.Active = on
	hub.Active = on
	closeButton.Active = on
end

local function spin()
	if spinning or spins <= 0 then
		return
	end
	spinning = true
	setButtons(false)
	spinButton.Text = "GOOD LUCK!"
	hub.Text = "..."
	caption.Text = "GOOD LUCK"
	result.Text = "?"
	note.Text = "Round and round it goes"
	info.Text = ""
	local ok, reply = pcall(wheelRemote.InvokeServer, wheelRemote, "Spin")
	if not ok or typeof(reply) ~= "table" or not reply.ok then
		spinning = false
		closeButton.Active = true
		UiKit.PlaySound("Denied")
		if ok and typeof(reply) == "table" and typeof(reply.spins) == "number" then
			spins = reply.spins
		end
		showTopPrize()
		note.Text = if ok and typeof(reply) == "table" and reply.message then reply.message else "Try again"
		refresh()
		return
	end
	idle = false
	local index: number = reply.index
	local slice = slices[index]
	local color = rgb(slice.color)
	-- Land the middle of the slice under the pointer, a little off-centre, after 7 turns.
	local centre = (index - 0.5) * STEP
	local jitter = (math.random() - 0.5) * STEP * 0.6
	local base = rotation + 360 * 7
	local target = base + ((-centre + jitter - base) % 360)
	local value = Instance.new("NumberValue")
	value.Value = rotation
	local start = rotation
	local lastPeg = math.floor(-rotation / PEG)
	local tense = false
	value.Changed:Connect(function(v)
		disc.Rotation = v
		-- Each peg flicks the pointer and ticks; the tick climbs in pitch as the wheel slows
		-- and throws sparks while it is fast.
		local peg = math.floor(-v / PEG)
		if peg ~= lastPeg then
			lastPeg = peg
			local done = math.clamp((v - start) / math.max(target - start, 1), 0, 1)
			UiKit.PlaySound("Tick", 0.85 + done * 0.6, 0.6 + done * 0.6)
			pointer.Rotation = 45 - 24
			pointerFlick:Play()
			sparks(centreOf(pointer), C.Accent, if done < 0.8 then 2 else 5, 260)
			-- The last turn: the wheel leans in and everything else dims.
			if done > 0.88 and not tense then
				tense = true
				tween(stageZoom, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Scale = 1.07 })
				tintHalo(C.Accent)
			end
		end
	end)
	-- Wind-up: the wheel pulls back before it lets go.
	tween(value, WIND_UP, { Value = rotation - 16 }).Completed:Wait()
	UiKit.PlaySound("Whoosh")
	shockwave(C.Accent, 1)
	-- The long spin, overshooting the prize slightly, then rocking back onto it.
	tween(value, SPIN_INFO, { Value = target + OVERSHOOT }).Completed:Wait()
	tween(value, SETTLE, { Value = target }).Completed:Wait()
	value:Destroy()
	rotation = target % 360
	disc.Rotation = rotation
	lastAngle = rotation

	-- Prize. Big ones (jackpot, Midnight Box key) get the full show.
	spins = reply.spins or 0
	resetAt = os.clock() + (reply.secondsLeft or 0)
	local cash: number? = reply.amount
	local won = if cash then UiKit.FormatCash(cash) else tostring(reply.text)
	local big = slice.weight <= 3
	winning = color
	tintHalo(color)
	spotlight(index)
	UiKit.PlaySound("Flash")
	flash(if big then 1 else 0.7)
	shockwave(color, if big then 4 else 2)
	sparks(centreOf(holder), color, if big then 60 else 34, 900)
	cannons(color, if big then 45 else 18)
	tween(stageZoom, POP, { Scale = 1 })
	caption.Text = "YOU LANDED ON"
	result.Text = slice.label
	result.TextColor3 = color:Lerp(WHITE, 0.4)
	cardEdge.Color = color
	note.Text = if cash then "How much is it?" else ""
	cardPop.Scale = 0.7
	tween(cardPop, POP, { Scale = 1 })
	spinButton.Text = "WINNER!"
	task.wait(1.25)
	-- The reveal card, then back to the wheel once the prize is collected.
	showReveal(slice, cash, string.upper(won), big)
	collected.Event:Wait()
	caption.Text = "YOU WON"
	result.Text = string.upper(won)
	note.Text = if spins > 0 then "Go again!" else "Come back tomorrow for a new spin"
	winning = nil
	tintHalo(C.Pink)
	spotlight(nil)
	spinning = false
	idle = spins > 0
	closeButton.Active = true
	refresh()
end

spinButton.Activated:Connect(spin)
hub.Activated:Connect(spin)
closeButton.Activated:Connect(close)
menuButton.Activated:Connect(open)

gui.Parent = player:WaitForChild("PlayerGui")
refresh()
-- In the city and free to look at a wheel: no loading screen, menu, spawn fade, other panel or
-- death camera, and not driving. Not in the opening either, nor before a brand new player's first
-- drive is over (Onboarding, Server/Prologue): until then only the SPIN button opens it.
local function loadedIn(): boolean
	for _, attr in { "InMenu", "InTuning", "AbdurPanelOpen", "DeathCameraActive", "Onboarding", "Prologue" } do
		if player:GetAttribute(attr) then
			return false
		end
	end
	local screens = player:WaitForChild("PlayerGui")
	if not player:GetAttribute("Loaded") or screens:FindFirstChild("LoadingScreen") then
		return false
	end
	if screens:FindFirstChild("AbdurLoginBonus") then
		return false -- the WELCOME BACK reward first, then the wheel
	end
	local fade = screens:FindFirstChild("LobbyFade") -- Nafis's black over each spawn
	local black = fade and fade:FindFirstChildWhichIsA("Frame")
	if black and black.BackgroundTransparency < 0.95 then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart") and root.AssemblyLinearVelocity.Magnitude < 8
end

-- Today's pop-up, once: after a calm second and a half in the city.
task.spawn(function()
	local calm = 0
	while calm < 1.5 do
		local waited = task.wait(0.25)
		calm = if loadedIn() then calm + waited else 0
		if gui.Enabled then
			return -- already opened from the menu button
		end
	end
	if spins > 0 then
		open()
	end
end)

-- Countdown and the 00:00 UTC rollover; only ticks while the wheel is on screen or a new
-- day is due.
task.spawn(function()
	while true do
		task.wait(1)
		if os.clock() >= resetAt and not spinning then
			newDay()
		elseif gui.Enabled then
			refresh()
		end
	end
end)
