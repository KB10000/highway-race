--!strict
-- Daily prize wheel (Abdur 2026-12-18, rebuilt 2026-12-22). Pops up once the player
-- has loaded in: past the loading screen and the menu, spawned in the city, standing still
-- (never over the loading screen; Abdur 2026-12-22). It stays until they spin or close it. A "SPIN"
-- menu button brings it back while a spin is left. The server (Server/DailyWheel) picks the
-- prize and rolls the cash; this only draws today's wheel (Shared/WheelMath) and spins it to
-- the slice it is told.
-- The look is our own rendered artwork (Client/SpinArt): gold wheel, glass buttons, turning prizes
-- and a live neon road tunnel behind everything.
-- Every moving light and particle runs from one RenderStepped loop (`step`) that only exists
-- while the wheel is on screen; Low graphics gets fewer particles and a still tunnel.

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
local ArcadeLook = require(script.Parent:WaitForChild("ArcadeLook"))
local SpinArt = require(script.Parent:WaitForChild("SpinArt"))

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
local RIM = 470 -- the gold rim, outer diameter (design px)
local DISC = 394 -- the wedges inside it
local UNIT = RIM / 2 -- the renders are drawn round a rim of radius 1
local PANEL = Vector2.new(900, 500)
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

local dim = make("Frame", {
	Name = "Dim",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(6, 3, 18),
	Active = true, -- clicks don't fall through to the menu
}, gui)

local driveTunnel = SpinArt.Tunnel(dim)

local panel = make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 5),
	Size = UDim2.fromOffset(PANEL.X, PANEL.Y),
	BackgroundTransparency = 1,
	Active = true,
	ZIndex = 2,
}, gui)
local fit = make("UIScale", { Name = "Fit" }, panel)
local fitScale = 1

-- Scale the whole panel to fit (phones in landscape are ~390 px tall).
local function refit()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local view = camera.ViewportSize
	fitScale = math.min(1.3, view.X * 0.94 / (PANEL.X + 28), view.Y * 0.94 / (PANEL.Y + 34))
	fit.Scale = fitScale
end
refit()
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(refit)
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
end

-- Particles ---------------------------------------------------------------------------
-- One pool of small pictures over the whole screen. Glitter twinkles as it falls, sparks streak
-- along their path, coins turn over. `step` moves the live ones; dead ones go back to the pool.

local fxLayer = make("Frame", {
	Name = "Fx",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 9,
}, gui)

type Bit = {
	node: ImageLabel,
	kind: string,
	x: number,
	y: number,
	vx: number,
	vy: number,
	turn: number,
	w: number,
	age: number,
	life: number,
	gravity: number,
	phase: number,
}
local live: { Bit } = {}
local spare: { [string]: { ImageLabel } } = { paper = {}, spark = {}, coin = {} }
local MAX_BITS = 220

local PICTURE = { paper = "Glint", spark = "Streak", coin = "S_Coin" }
local function bitFrame(kind: string): ImageLabel
	local node = table.remove(spare[kind])
	if node then
		node.Visible = true
		return node
	end
	return SpinArt.Image(PICTURE[kind], {}, fxLayer)
end

local function throw(kind: string, at: Vector2, velocity: Vector2, color: Color3?, life: number, size: number)
	if #live >= MAX_BITS then
		return
	end
	local node = bitFrame(kind)
	if kind ~= "coin" then
		node.ImageColor3 = color or WHITE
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
			local s = bit.w * (0.35 + 0.65 * math.abs(math.cos(bit.age * 6 + bit.phase)))
			node.Size = UDim2.fromOffset(s, s)
			node.Rotation = bit.age * bit.turn * 0.3
			node.ImageTransparency = math.max(0, (done - 0.75) * 4)
		elseif bit.kind == "spark" then
			local s = bit.w * (1 - done)
			node.Size = UDim2.fromOffset(s, s * 3.4)
			node.Rotation = math.deg(math.atan2(bit.vy, bit.vx)) + 90
		else
			local s = bit.w * math.min(1, (1 - done) * 5)
			node.Size = UDim2.fromOffset(s, s)
			SpinArt.CoinFrame(node, bit.age * 1.6 + bit.phase)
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
			throw("paper", from, dir * power, tint, 1.8 + math.random() * 1.1, 26 + math.random() * 30)
		end
	end
end
-- Sparks flying off a point in every direction.
local function sparks(at: Vector2, color: Color3, n: number, power: number)
	for k = 1, amount(n) do
		local angle = math.random() * math.pi * 2
		local speed = power * (0.35 + math.random() * 0.65)
		local dir = Vector2.new(math.cos(angle), math.sin(angle))
		throw("spark", at, dir * speed, if k % 2 == 0 then WHITE else color, 0.35 + math.random() * 0.45, 17)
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
			34 + math.random() * 18
		)
	end
end

-- Stardust drifting up behind the wheel and the text.
local dust: { { node: ImageLabel, x: number, y: number, speed: number, phase: number } } = {}
local dustLayer = make("Frame", {
	Name = "Dust",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 1,
}, panel)
for i = 1, 26 do
	local size = 8 + i % 4 * 5
	local node = SpinArt.Image("Glow", {
		Size = UDim2.fromOffset(size, size),
		ImageColor3 = CONFETTI[i % #CONFETTI + 1],
		ImageTransparency = 1,
	}, dustLayer)
	table.insert(dust, {
		node = node,
		x = math.random(),
		y = math.random(),
		speed = 0.02 + math.random() * 0.05,
		phase = math.random() * 6,
	})
end

-- Icons -------------------------------------------------------------------------------
-- Every prize is a rendered 3D object that sways, with a soft glow behind it. `step` moves them.

local twinkles: { (number) -> () } = {}
local views: { (number) -> () } = {}
local function icon3d(host: GuiObject, slice: WheelMath.Slice, big: boolean)
	SpinArt.Image("Glow", {
		Size = UDim2.fromScale(1.5, 1.5),
		ImageColor3 = rgb(slice.color):Lerp(WHITE, 0.75),
		ImageTransparency = 0.3,
		ZIndex = 34,
	}, host)
	local turn = SpinArt.Prize(slice.icon, slice.box, host, big)
	turn(#views)
	table.insert(views, turn)
end

-- Wheel -------------------------------------------------------------------------------

local stage = make("Frame", { -- the wheel with its glow; zooms in as the spin slows down
	Name = "Stage",
	Position = UDim2.fromOffset(0, 20),
	Size = UDim2.fromOffset(RIM, RIM),
	BackgroundTransparency = 1,
	ZIndex = 3,
}, panel)
local stageZoom = make("UIScale", {}, stage)

-- Soft light behind the wheel, and its shadow on the air under it.
local halo = SpinArt.Image("Glow", {
	Size = UDim2.fromScale(1.75, 1.75),
	ImageColor3 = C.Pink,
	ZIndex = -2,
}, stage)
local function tintHalo(color: Color3)
	tween(halo, SOFT, { ImageColor3 = color })
end
SpinArt.Image("Glow", {
	Position = UDim2.new(0.5, 0, 0.5, 26),
	Size = UDim2.fromScale(1.5, 1.5),
	ImageColor3 = BLACK,
	ZIndex = -1,
}, stage)
local holder = disk(stage, RIM, 1, { Name = "Wheel", BackgroundTransparency = 1 })
disk(holder, RIM * 0.94, 1, { BackgroundColor3 = Color3.fromRGB(20, 6, 40) }) -- seen between the wedges
SpinArt.Image("Dome", { Size = UDim2.fromOffset(DISC * 1.03, DISC * 1.03), ZIndex = 6 }, holder) -- glass over the wedges
SpinArt.Image("Rim", { Size = UDim2.fromScale(1.08, 1.08), ZIndex = 6 }, holder)

-- Rim lights, each with its own little glow.
type Bulb = { core: ImageLabel, glow: ImageLabel }
local bulbs: { Bulb } = {}
for i = 1, 24 do
	local angle = math.rad((i - 1) * 15 + 7.5)
	local r = UNIT * 0.9
	local spot = UDim2.new(0.5, math.sin(angle) * r, 0.5, -math.cos(angle) * r)
	local glow = SpinArt.Image("Glow", { Position = spot, Size = UDim2.fromOffset(56, 56), ZIndex = 7 }, holder)
	local core = SpinArt.Image("Glow", { Position = spot, Size = UDim2.fromOffset(21, 21), ZIndex = 8 }, holder)
	table.insert(bulbs, { core = core, glow = glow })
end
local function light(i: number, color: Color3?)
	local bulb = bulbs[i]
	bulb.core.Visible = color ~= nil
	bulb.glow.Visible = color ~= nil
	bulb.glow.ImageColor3 = color or WHITE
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
-- The glass wedge is lit at the rim and falls into shade towards the hub.
local WEDGE_SHADE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(235, 228, 245)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(112, 92, 150)),
})

type Wedge = { face: ImageLabel, color: Color3, spoke: Frame, icon: UIScale }
local wedges: { Wedge } = {}
local function drawSlices()
	disc:ClearAllChildren()
	table.clear(wedges)
	table.clear(views)
	for index, slice in slices do
		local start = (index - 1) * STEP
		-- Angles run clockwise from 12 o'clock.
		local group = make("Frame", {
			Name = `Slice{index}`,
			Size = UDim2.fromScale(1, 1),
			Rotation = start + STEP / 2,
			BackgroundTransparency = 1,
			ZIndex = 1,
		}, disc)
		-- Glass multiplies its light by the colour, so the colour goes in a little brighter.
		local color = rgb(slice.color):Lerp(WHITE, 0.08)
		local face = SpinArt.Image("Wedge", {
			Position = UDim2.new(0.5, 0, 0.5, -0.53 * UNIT),
			Size = UDim2.fromOffset(0.66 * UNIT, 0.66 * UNIT),
			ImageColor3 = color,
		}, group)
		make("UIGradient", { Rotation = 90, Color = WEDGE_SHADE }, face)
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
		-- 104 px of label fits the wedge at this height; the icon keeps clear of label, edges and hub.
		local label = ArcadeLook.Word({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 17),
			Size = UDim2.fromOffset(104, 23),
			ZIndex = 21,
		}, 21, { depth = 3, edge = 2.5 }, spoke)
		label.Text = slice.label
		local icon = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 86),
			Size = UDim2.fromOffset(78, 78),
			BackgroundTransparency = 1,
			ZIndex = 21,
		}, spoke)
		icon3d(icon, slice, false)
		table.insert(wedges, { face = face, color = color, spoke = spoke, icon = make("UIScale", {}, icon) })
	end
	SpinArt.Image("Spokes", { Size = UDim2.fromOffset(RIM * 1.08, RIM * 1.08), ZIndex = 19 }, disc) -- gold bars and pegs
end
drawSlices()

-- Light smeared over the wheel, shown by how fast it turns.
local streaks =
	SpinArt.Image("Rays", { Size = UDim2.fromOffset(DISC, DISC), ImageTransparency = 1, ZIndex = 5 }, holder)

-- The hub is a button too: tap the middle of the wheel to spin it.
local hubGlow = SpinArt.Image("Glow", { ImageColor3 = C.Accent, ZIndex = 7 }, holder)
local hub = make("TextButton", {
	Name = "SpinHub",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(134, 134),
	BackgroundTransparency = 1,
	AutoButtonColor = false,
	FontFace = UiKit.ArcadeFont,
	Text = "",
	ZIndex = 8,
}, holder)
round(hub, 0.5)
SpinArt.Image("Hub", { Size = UDim2.fromScale(1.088, 1.088) }, hub)
UiKit.Juice(hub)
local hubWord = ArcadeLook.Word({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, -2),
	Size = UDim2.fromOffset(92, 38),
	ZIndex = 3,
}, 34, { depth = 5, edge = 3.5 }, hub)

-- Pointer at 12 o'clock: a jewel whose tip hangs over the wedges.
local pointer = SpinArt.Image("Pointer", {
	Position = UDim2.new(0.5, 0, 0, 7),
	Size = UDim2.fromOffset(96, 96),
	ZIndex = 10,
}, holder)
local pointerFlick = TweenService:Create(pointer, FLICK, { Rotation = 0 })

-- Title ----------------------------------------------------------------------------

local head = make("Frame", {
	Name = "Head",
	Position = UDim2.fromOffset(498, 0),
	Size = UDim2.fromOffset(402, 84),
	BackgroundTransparency = 1,
	ZIndex = 5,
}, panel)
local title = ArcadeLook.Word(
	{
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, -2),
		Size = UDim2.fromOffset(332, 72),
		Rotation = -1.5,
		ZIndex = 3,
	},
	70,
	{
		face = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 240, 150)),
			ColorSequenceKeypoint.new(1, C.Accent),
		}),
		depth = 9,
		edge = 4.5,
		side = Color3.fromRGB(196, 74, 20),
		align = Enum.TextXAlignment.Left,
	},
	head
)
title.Text = "DAILY SPIN"

local crossSlot = make("Frame", {
	Name = "CrossSlot",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, 0, 0.5, 0),
	Size = UDim2.fromOffset(52, 54),
	BackgroundTransparency = 1,
	ZIndex = 3,
}, head)
local crossButton = ArcadeLook.Block(crossSlot, "CrossButton", C.Bad, 11)
crossButton:SetAttribute("UiSound", "Back")
ArcadeLook.Word({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.45),
	Size = UDim2.fromOffset(40, 32),
	ZIndex = 4,
}, 30, { depth = 3, edge = 3 }, crossButton).Text =
	"X"

-- Right column -------------------------------------------------------------------------
-- 390 px tall: card 164, gap 20, clock 30, gap 20, SPIN 86, gap 18, LATER 52.

local column = make("Frame", {
	Name = "Info",
	Position = UDim2.fromOffset(498, 102),
	Size = UDim2.fromOffset(402, 390),
	BackgroundTransparency = 1,
	ZIndex = 3,
}, panel)
local function slot(name: string, y: number, h: number): Frame
	return make("Frame", {
		Name = name,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, h),
		BackgroundTransparency = 1,
	}, column)
end
local cardSlot, clockSlot, spinSlot, laterSlot =
	slot("CardSlot", 0, 164), slot("ClockSlot", 184, 30), slot("SpinSlot", 234, 86), slot("LaterSlot", 338, 52)

-- The prize card: the top prize before the spin, the win after it. Its name plate sits on
-- the card's top edge.
local card = make("Frame", {
	Name = "Card",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 9),
	Size = UDim2.new(1, 0, 1, -18),
	BackgroundTransparency = 1,
}, cardSlot)
local cardEdge = SpinArt.Image("Glow", { -- light behind the card, in the prize's colour
	Size = UDim2.fromScale(1.35, 1.9),
	ImageColor3 = C.Pink,
	ImageTransparency = 0.35,
	ZIndex = 0,
}, card)
SpinArt.Plate("Card", Vector2.new(768, 512), 200, { ZIndex = 1 }, card)
local cardPop = make("UIScale", {}, card)
local plate = make("Frame", {
	Name = "Plate",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.fromOffset(252, 36),
	BackgroundTransparency = 1,
	ZIndex = 4,
}, card)
SpinArt.Plate("BtnTop", Vector2.new(768, 254), 36, { ImageColor3 = C.Pink }, plate)
SpinArt.Plate("BtnGloss", Vector2.new(768, 254), 36, {}, plate)
local caption = ArcadeLook.Word({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, -1),
	Size = UDim2.new(1, -24, 0, 22),
	ZIndex = 2,
}, 20, { depth = 2, edge = 2.5 }, plate)
local result = ArcadeLook.Word(
	{
		Position = UDim2.fromOffset(20, 32),
		Size = UDim2.new(1, -40, 0, 60),
		ZIndex = 3,
	},
	56,
	{
		face = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.55, WHITE),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 170, 90)),
		}),
		depth = 7,
		edge = 4,
	},
	card
)
local note = UiKit.Text({
	Name = "Note",
	Position = UDim2.new(0, 16, 1, -38),
	Size = UDim2.new(1, -32, 0, 24),
	TextColor3 = Color3.fromRGB(236, 228, 255),
	TextScaled = false,
	TextSize = 19,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 3,
})
note.Parent = card

-- Time left.
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 10),
}, clockSlot)
local info = UiKit.Text({
	Name = "Spins",
	AutomaticSize = Enum.AutomaticSize.X,
	Size = UDim2.fromOffset(0, 26),
	LayoutOrder = 1,
	TextColor3 = Color3.fromRGB(236, 228, 255),
	TextScaled = false,
	TextSize = 20,
})
info.Parent = clockSlot

local spinButton, spinStripes = ArcadeLook.Block(spinSlot, "SpinButton", C.Accent, 14)
spinButton:SetAttribute("UiSound", "WindUp")
hub:SetAttribute("UiSound", "WindUp")
local spinWord = ArcadeLook.Word({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.43),
	Size = UDim2.new(1, -48, 0, 52),
	ZIndex = 3,
}, 50, { depth = 6, edge = 4, side = Color3.fromRGB(176, 84, 10) }, spinButton)

local closeButton = ArcadeLook.Block(laterSlot, "CloseButton", Color3.fromRGB(122, 84, 226), 12)
closeButton:SetAttribute("UiSound", "Back")
local closeWord = ArcadeLook.Word({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.43),
	Size = UDim2.new(1, -48, 0, 24),
	ZIndex = 3,
}, 23, { depth = 3, edge = 3 }, closeButton)

-- Light that catches the gold here and there.
for i, at in { { 0.15, 0.16 }, { 0.9, 0.24 }, { 0.8, 0.9 }, { 0.06, 0.62 } } do
	local twinkle = SpinArt.Twinkle(holder, at[1], at[2], 0.26, 3.6, i * 0.93)
	table.insert(twinkles, twinkle)
end
table.insert(twinkles, SpinArt.Twinkle(head, 0.1, 0.2, 0.9, 4.4, 0.4))
table.insert(twinkles, SpinArt.Twinkle(card, 0.96, 0.06, 0.6, 5.2, 2.1))

-- The glowing sign on top of the menu: brings the wheel back, only while a spin is left.
local menuButton = UiKit.SpinSign()

-- State ------------------------------------------------------------------------------

local spinning = false
local idle = true -- the wheel drifts slowly until it is spun
local hoverSpin = false -- pointing at a SPIN button
local peeking = 0 -- counts slice taps, so only the newest one puts the card back
local winning: Color3? = nil -- bulbs flash in this colour while a prize is shown
local rotation = 0

local function showTopPrize()
	caption.Text = "TOP PRIZE TODAY"
	result.Text = UiKit.FormatCash(WheelMath.topCash(slices))
	result.TextColor3 = C.Accent
	cardEdge.ImageColor3 = C.Pink
	note.Text = "Every cash prize is a surprise amount"
end
showTopPrize()

local function refresh()
	local left = math.max(0, resetAt - os.clock())
	if spinning then
		return
	end
	local ready = spins > 0
	info.Text = if ready then `Today's spin ends in {countdown(left)}` else `New wheel in {countdown(left)}`
	spinWord.Text = if ready then "SPIN" else "SEE YOU TOMORROW"
	spinButton.Active = ready
	spinButton.BackgroundColor3 = if ready then C.Accent else Color3.fromRGB(74, 52, 128)
	spinWord.TextColor3 = if ready then WHITE else C.Muted
	hub.Active = ready
	hubWord.Text = if ready then "SPIN" else "DONE"
	closeWord.Text = if ready then "LATER" else "CLOSE"
	menuButton:SetAttribute("Ready", ready)
end

-- The one animation loop: glow, lights, dust, twinkles, streaks and particles.
local clock = 0
local eager = 0 -- 0..1, how much the wheel already wants to go
local lastBulb = -1
local lastAngle = 0
local speed = 0 -- degrees per second, smoothed
local reveal: Frame -- the prize show's words and button (built below)
local function step(dt: number)
	dt = math.min(dt, 0.1)
	clock += dt
	if idle then
		-- It drifts, and speeds up while a finger or mouse is on the SPIN button.
		eager += ((if hoverSpin then 1 else 0) - eager) * math.min(1, dt * 5)
		rotation = (rotation + dt * (5 + 30 * eager)) % 360
		disc.Rotation = rotation
		lastAngle = rotation
	end
	speed += (math.abs(disc.Rotation - lastAngle) / dt - speed) * math.min(1, dt * 12)
	lastAngle = disc.Rotation
	local rush = math.clamp(speed / 900, 0, 1)
	local pulse = 0.5 + 0.5 * math.sin(clock * 2.6)

	-- The road runs with the wheel; the win screen sees it brighter.
	driveTunnel(dt, clock, 1 + rush * 7 + eager, reveal.Visible)
	halo.ImageTransparency = 0.5 - 0.12 * pulse - 0.2 * rush
	hubGlow.ImageTransparency = 0.45 - 0.35 * pulse
	hubGlow.Size = UDim2.fromOffset(205 + 22 * pulse, 205 + 22 * pulse)
	streaks.Rotation = (clock * 760) % 360
	streaks.ImageTransparency = 1 - rush * 0.5
	spinStripes.Offset = Vector2.new(((clock * (0.3 + 0.5 * eager)) % 2.4) - 1.2, 0)

	local low = Quality.Get().low
	for i, mote in dust do
		mote.y -= mote.speed * dt
		if mote.y < -0.02 then
			mote.y = 1.02
			mote.x = math.random()
		end
		local node = mote.node
		node.Visible = not low or i % 3 == 0
		node.Position = UDim2.fromScale(mote.x + math.sin(clock * 0.6 + mote.phase) * 0.012, mote.y)
		node.ImageTransparency = 0.45 + 0.4 * math.sin(clock * 2.2 + mote.phase)
	end
	for i, turn in views do
		turn(clock + i * 0.7)
	end
	for _, twinkle in twinkles do
		twinkle(clock)
	end

	local beat = math.floor(clock * (if winning then 9 elseif spinning then 22 else 7 + 9 * eager))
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

-- The panel's parts arrive one after the other, each with its own note.
local PARTS = { cardSlot, clockSlot, spinSlot, laterSlot }
local homes: { UDim2 } = {}
for i, part in PARTS do
	homes[i] = part.Position
end
local arriving = 0
local function arrive()
	arriving += 1
	local mine = arriving
	head.Position = UDim2.fromOffset(498, -90)
	tween(
		head,
		TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(498, 0) }
	)
	for i, part in PARTS do
		part.Visible = false
		part.Position = homes[i] + UDim2.fromOffset(70, 0)
		task.delay(0.14 + i * 0.08, function()
			if mine == arriving then
				part.Visible = true
				tween(part, POP, { Position = homes[i] })
				UiKit.PlaySound("Select", 0.8 + i * 0.12, 0.6)
			end
		end)
	end
end

-- A quick "no" from side to side.
local function shake(node: GuiObject)
	if node:GetAttribute("Shaking") then
		return
	end
	node:SetAttribute("Shaking", true)
	local home = node.Position
	for _, x in { -9, 8, -6, 4, 0 } do
		tween(node, TweenInfo.new(0.05), { Position = home + UDim2.fromOffset(x, 0) }).Completed:Wait()
	end
	node:SetAttribute("Shaking", nil)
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
	arrive()
end

local function close()
	if spinning then
		return
	end
	hoverSpin = false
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
			local ring = SpinArt.Image("Ring", {
				Size = UDim2.fromOffset(RIM * 0.6, RIM * 0.6),
				ImageColor3 = if k % 2 == 0 then WHITE else color,
				Rotation = k * 70,
				ZIndex = 12,
			}, stage)
			local out = TweenInfo.new(0.75, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			tween(ring, out, { Size = UDim2.fromOffset(RIM * 2.2, RIM * 2.2), ImageTransparency = 1 }).Completed:Wait()
			ring:Destroy()
		end)
	end
end
-- A white flash over the wheel and a bump of the whole panel.
local function flash(strength: number)
	local glow =
		SpinArt.Image("Burst", { ImageTransparency = 1 - strength, Rotation = math.random(360), ZIndex = 11 }, holder)
	tween(glow, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		ImageTransparency = 1,
		Size = UDim2.fromScale(2.1, 2.1),
	})
	task.delay(0.6, glow.Destroy, glow)
	fit.Scale = fitScale * (1 + 0.05 * strength)
	tween(fit, POP, { Scale = fitScale })
end
-- The winning slice stays lit and its icon jumps; the others go dark. nil = all lit again.
local function spotlight(index: number?)
	for i, wedge in wedges do
		local on = index == nil or i == index
		tween(wedge.face, SOFT, { ImageColor3 = if on then wedge.color else wedge.color:Lerp(C.Ink, 0.72) })
		tween(wedge.icon, POP, { Scale = if index == i then 1.35 elseif on then 1 else 0.85 })
	end
end

-- The prize show: once the wheel lands, a flash clears the screen and the prize floats alone over
-- the road, turning in turning light, with beams, a shockwave and glints round it;
-- its name comes in big letters (cash counts up with coins pouring out) over a COLLECT button.
local REVEAL_IN = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
reveal = make("Frame", {
	Name = "Reveal",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Visible = false,
	Active = true,
	ZIndex = 3,
}, gui)
local revealFit = make("UIScale", {}, reveal)
local focus = make("Frame", { -- the prize itself; sparks and coins start here
	Name = "Hero",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.37),
	Size = UDim2.fromScale(0.42, 0.42),
	SizeConstraint = Enum.SizeConstraint.RelativeYY,
	BackgroundTransparency = 1,
	ZIndex = 2,
}, reveal)
local heroPop = make("UIScale", {}, focus)
local cutFlash = make("Frame", {
	Name = "CutFlash",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 1,
	ZIndex = 60,
}, gui)
local function cutTo(on: boolean, slice: WheelMath.Slice?)
	cutFlash.BackgroundTransparency = 0
	reveal.Visible = on
	panel.Visible = not on
	focus:ClearAllChildren()
	if on and slice then
		revealFit.Scale = fitScale
		reveal.Size = UDim2.fromScale(1 / fitScale, 1 / fitScale)
		local color = rgb(slice.color)
		local soft = color:Lerp(WHITE, 0.35)
		local beams = {}
		for k, look in { { "Glow", 2.7, 0.1 }, { "Rays", 3.6, 0.15 }, { "Rays", 2.6, 0.35 }, { "Burst", 2.1, 0.4 } } do
			beams[k] = SpinArt.Image(look[1] :: string, {
				Size = UDim2.fromScale(look[2], look[2]),
				ImageColor3 = if k == 3 then WHITE else soft,
				ImageTransparency = look[3],
				ZIndex = k,
			}, focus)
		end
		for k = 1, 2 do
			local ring =
				SpinArt.Image("Ring", { Size = UDim2.fromScale(0.5, 0.5), ImageColor3 = soft, ZIndex = 5 }, focus)
			tween(ring, TweenInfo.new(0.7 + k * 0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Size = UDim2.fromScale(3 + k, 3 + k),
				ImageTransparency = 1,
			})
		end
		local turn = SpinArt.Prize(slice.icon, slice.box, focus, true)
		local glints = {}
		for k, at in { { 0.24, 0.24 }, { 0.78, 0.3 }, { 0.66, 0.76 }, { 0.3, 0.68 } } do
			glints[k] = SpinArt.Twinkle(focus, at[1], at[2], 0.34, 2.8, k * 0.7)
		end
		heroPop = make("UIScale", { Scale = 0.2 }, focus)
		tween(heroPop, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		task.spawn(function()
			local t = 0
			while reveal.Visible do
				t += task.wait()
				turn(t + 1.4)
				beams[2].Rotation = t * 14
				beams[3].Rotation = -t * 21
				beams[4].Rotation = t * 6
				beams[4].ImageTransparency = 0.45 + 0.2 * math.sin(t * 3)
				for _, glint in glints do
					glint(t)
				end
				focus.Position = UDim2.fromScale(0.5, 0.37 + 0.008 * math.sin(t * 1.8))
			end
		end)
	end
	tween(
		cutFlash,
		TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	)
end
local revealTitle = ArcadeLook.Word(
	{
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.04),
		Size = UDim2.new(0.8, 0, 0, 54),
		Rotation = -1.5,
		ZIndex = 4,
	},
	52,
	{
		face = ColorSequence.new(WHITE, Color3.fromRGB(255, 205, 90)),
		depth = 8,
		edge = 4,
		side = Color3.fromRGB(196, 74, 20),
	},
	reveal
)
revealTitle.TextColor3 = C.Accent
local titlePop = make("UIScale", { Scale = 0 }, revealTitle.Parent)
local prize = ArcadeLook.Word({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 1, -160),
	Size = UDim2.new(0.86, 0, 0, 76),
	ZIndex = 4,
}, 74, { depth = 9, edge = 5 }, reveal)
local prizePop = make("UIScale", { Scale = 0 }, prize.Parent)
local collectSlot = make("Frame", {
	Name = "CollectSlot",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 1, -62),
	Size = UDim2.fromOffset(300, 74),
	BackgroundTransparency = 1,
	ZIndex = 5,
}, reveal)
local collectPop = make("UIScale", {}, collectSlot)
local collect = ArcadeLook.Block(collectSlot, "Collect", Color3.fromRGB(88, 214, 60), 14)
local collectWord = ArcadeLook.Word({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.43),
	Size = UDim2.new(1, -40, 0, 38),
	ZIndex = 3,
}, 36, { depth = 5, edge = 4, side = Color3.fromRGB(22, 104, 30) }, collect)
collectWord.Text = "COLLECT"
collect:SetAttribute("UiSound", "Unlock")
local collected = Instance.new("BindableEvent")

local function showReveal(slice: WheelMath.Slice, cash: number?, text: string, big: boolean)
	local color = rgb(slice.color)
	revealTitle.Text = if slice.icon == "Jackpot" then "JACKPOT!" else "YOU WON!"
	prize.Text = if cash then "$0" else text
	prize.TextColor3 = color:Lerp(WHITE, 0.35)
	collectSlot.Visible = false
	prizePop.Scale = 0
	titlePop.Scale = 0
	UiKit.PlaySound("Reveal")
	cutTo(true, slice)
	tween(titlePop, REVEAL_IN, { Scale = 1 })
	sparks(centreOf(focus), color, 26, 900)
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
				coins(centreOf(focus), if big then 5 else 3)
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
	collectSlot.Visible = true
	collectPop.Scale = 0.4
	tween(collectPop, POP, { Scale = 1 })
	UiKit.PlaySound("Select", 1.2)
end

local collecting = false
collect.Activated:Connect(function()
	if not reveal.Visible or collecting then
		return
	end
	collecting = true
	sparks(centreOf(collect), C.Accent, 22, 560)
	coins(centreOf(collect), 8)
	local shrink = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	collectSlot.Visible = false
	tween(titlePop, shrink, { Scale = 0 })
	tween(heroPop, shrink, { Scale = 0 })
	tween(prizePop, shrink, { Scale = 0 }).Completed:Wait()
	UiKit.PlaySound("Whoosh")
	cutTo(false)
	collecting = false
	collected:Fire()
end)

local hurry = 1 -- a tap on the turning wheel rushes it
-- Turns the wheel's angle from where it is to `goal`. Steps by frames with a cap, so a stutter
-- while the city loads holds the wheel for a moment instead of skipping the ride.
local function turnTo(value: NumberValue, info: TweenInfo, goal: number)
	local from, t = value.Value, 0
	while t < info.Time do
		t += math.min(RunService.RenderStepped:Wait(), 0.04) * hurry
		value.Value = from
			+ (goal - from)
				* TweenService:GetValue(math.min(t / info.Time, 1), info.EasingStyle, info.EasingDirection)
	end
end

local function setButtons(on: boolean)
	spinButton.Active = on
	hub.Active = on
	closeButton.Active = on
	crossButton.Active = on
end

local function spin()
	if spinning or spins <= 0 then
		return
	end
	spinning = true
	setButtons(false)
	peeking += 1 -- a slice text that is still up does not come back later
	spinWord.Text = "GOOD LUCK!"
	hubWord.Text = "..."
	caption.Text = "GOOD LUCK"
	result.Text = "?"
	note.Text = "Round and round it goes"
	info.Text = ""
	local ok, reply = pcall(wheelRemote.InvokeServer, wheelRemote, "Spin")
	if not ok or typeof(reply) ~= "table" or not reply.ok then
		spinning = false
		closeButton.Active = true
		crossButton.Active = true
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
	hurry = 1
	local index: number = reply.index
	local slice = slices[index]
	local color = rgb(slice.color)
	task.spawn(SpinArt.Preload, slice.icon, slice.box)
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
			pointer.Rotation = -24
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
	turnTo(value, WIND_UP, rotation - 16)
	UiKit.PlaySound("Whoosh")
	shockwave(C.Accent, 1)
	-- The long spin, overshooting the prize slightly, then rocking back onto it.
	turnTo(value, SPIN_INFO, target + OVERSHOOT)
	hurry = 1
	turnTo(value, SETTLE, target)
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
	cardEdge.ImageColor3 = color
	note.Text = if cash then "How much is it?" else ""
	cardPop.Scale = 0.7
	tween(cardPop, POP, { Scale = 1 })
	spinWord.Text = "WINNER!"
	task.wait(1.25)
	-- The reveal card, then back to the wheel once the prize is collected.
	showReveal(slice, cash, string.upper(won), big)
	collected.Event:Wait()
	caption.Text = "YOU WON"
	result.Text = string.upper(won)
	note.Text = "Come back tomorrow for a new spin"
	winning = nil
	tintHalo(C.Pink)
	spotlight(nil)
	spinning = false
	idle = spins > 0
	closeButton.Active = true
	crossButton.Active = true
	refresh()
end

-- Every touch gets an answer ------------------------------------------------------------

do -- (a block: the script is near Luau's 200 locals)
	-- Pointing at SPIN: the wheel speeds up, its lights run faster and the button throws sparks.
	for _, button in { spinButton, hub } do
		button.MouseEnter:Connect(function()
			if button.Active and not spinning then
				hoverSpin = true
				sparks(centreOf(button), C.Accent, 8, 420)
			end
		end)
		button.MouseLeave:Connect(function()
			hoverSpin = false
		end)
		button.MouseButton1Down:Connect(function()
			if button.Active then
				shockwave(C.Accent, 1)
			else
				shake(button.Parent :: GuiObject) -- no spin left: it shakes its head
			end
		end)
	end

	-- The way out is locked while the wheel turns: it shakes too.
	for _, button in { closeButton, crossButton } do
		button.MouseButton1Down:Connect(function()
			if not button.Active then
				shake(button.Parent :: GuiObject)
			end
		end)
	end

	-- Tapping a slice: its icon hops and the card tells what is on it. Pointing lifts the icon.
	local touch = disk(holder, DISC, 7, { Name = "SliceTouch", BackgroundTransparency = 1, Active = true })
	local lifted: number? = nil
	local grabbed: Vector3? = nil -- where a finger or the mouse took hold of the wheel
	local function sliceAt(input: InputObject): number?
		local away = Vector2.new(input.Position.X, input.Position.Y) - (touch.AbsolutePosition + touch.AbsoluteSize / 2)
		if away.Magnitude > touch.AbsoluteSize.X / 2 then
			return nil
		end
		local angle = (math.deg(math.atan2(away.X, -away.Y)) - disc.Rotation) % 360
		return math.min(SLICES, angle // STEP + 1)
	end
	local function lift(index: number?)
		if index == lifted then
			return
		end
		local old = lifted and wedges[lifted]
		if old then
			tween(old.icon, POP, { Scale = 1 })
		end
		lifted = index
		if index then
			tween(wedges[index].icon, POP, { Scale = 1.14 })
			UiKit.PlaySound("Hover", 0.9 + index * 0.05)
		end
	end
	touch.InputChanged:Connect(function(input)
		-- A flick of the wheel by hand spins it, like the real thing.
		local moving = input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		if grabbed and moving and (input.Position - grabbed).Magnitude > touch.AbsoluteSize.X * 0.14 then
			grabbed = nil
			if spins > 0 and not spinning then
				lift(nil)
				spin()
				return
			end
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement and not spinning then
			lift(sliceAt(input))
		end
	end)
	touch.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement then
			grabbed = nil
		end
	end)
	touch.MouseLeave:Connect(function()
		if not spinning then
			lift(nil)
		end
	end)
	local function describe(slice: WheelMath.Slice): string
		if slice.kind == "Cash" then
			return `{UiKit.FormatCash(slice.min or 0)} to {UiKit.FormatCash(slice.max or 0)}`
		elseif slice.kind == "Key" then
			return if slice.box == "Premium" then "Opens a Midnight Box" else "Opens a Street Box"
		end
		return if slice.kind == "Paint" then "A surprise paint" else "A surprise nitro colour"
	end
	local restFor = 0
	local rest: { string | Color3 }? = nil -- the card's own words while a slice is shown on it
	touch.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		if spinning then
			if hurry == 1 and not idle then
				hurry = 2.6
				UiKit.PlaySound("Whoosh", 1.3)
				shockwave(C.Accent, 2)
			end
			return
		end
		grabbed = input.Position
		local index = sliceAt(input)
		if not index then
			return
		end
		local slice = slices[index]
		local color = rgb(slice.color)
		local icon = wedges[index].icon
		icon.Scale = 0.75
		tween(icon, POP, { Scale = if lifted == index then 1.14 else 1 })
		sparks(Vector2.new(input.Position.X, input.Position.Y) - fxLayer.AbsolutePosition, color, 12, 380)
		UiKit.PlaySound("Select", 0.85 + index * 0.05)
		if peeking ~= restFor then
			rest = nil -- a spin wrote on the card since
		end
		rest = rest or { caption.Text, result.Text, result.TextColor3, cardEdge.ImageColor3, note.Text }
		peeking += 1
		restFor = peeking
		local mine = peeking
		caption.Text = "ON THE WHEEL"
		result.Text = if slice.kind == "Key" then slice.label .. " KEY" else slice.label
		result.TextColor3 = color:Lerp(WHITE, 0.4)
		cardEdge.ImageColor3 = color
		note.Text = describe(slice)
		cardPop.Scale = 0.94
		tween(cardPop, POP, { Scale = 1 })
		task.delay(3, function()
			local own = rest
			if mine == peeking and own then
				caption.Text, result.Text, note.Text = own[1] :: string, own[2] :: string, own[5] :: string
				result.TextColor3, cardEdge.ImageColor3 = own[3] :: Color3, own[4] :: Color3
				rest = nil
			end
		end)
	end)

	-- Tapping beside the panel: the panel bumps, so a stray tap never closes it.
	dim.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			UiKit.PlaySound("Press", 0.8, 0.6)
			fit.Scale = fitScale * 0.985
			tween(fit, POP, { Scale = fitScale })
		end
	end)
end

spinButton.Activated:Connect(spin)
hub.Activated:Connect(spin)
closeButton.Activated:Connect(close)
crossButton.Activated:Connect(close)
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

-- Today's pop-up, once: after a calm second and a half in the city, and once the city has stopped
-- building (no frame over a tenth of a second for three seconds; it waits a minute at most).
task.spawn(function()
	local calm, smooth, patience = 0, 0, 60
	while calm < 1.5 or (smooth < 3 and patience > 0) do
		local waited, worst = 0, 0
		while waited < 0.25 do
			local dt = RunService.Heartbeat:Wait()
			waited += dt
			worst = math.max(worst, dt)
		end
		local free = loadedIn()
		calm = if free then calm + waited else 0
		smooth = if worst < 0.1 then smooth + waited else 0
		patience -= if free then waited else 0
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
