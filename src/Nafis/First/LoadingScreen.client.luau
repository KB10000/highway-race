--!strict
-- Loading screen (ReplicatedFirst, runs before anything else): replaces Roblox's default one.
-- A night-city scene (skyline layers drifting by, lit windows, a road with lane dashes and
-- speed lines) with a sports coupe cruising through it, the UNTITLED / HIGHWAY logo, a real
-- progress bar and rotating tips. Progress has three phases:
--   1. the game itself (game.Loaded),
--   2. the game's models and sounds (ContentProvider.PreloadAsync in chunks, time-capped),
--   3. the world: the server's map build (workspace.Abdur "MapReady") and streaming in the
--      spots the menu opens on (RequestStreamAroundAsync).
-- Once the essentials are in, a SKIP button lets the player go straight to the menu. At the
-- end it fades out and sets the LocalPlayer attribute "Loaded" so Client/MainMenu takes over.
-- Layout: a 16:9 canvas (1920 x 1080 design px) centred on screen, background layers full
-- screen; minimum text sizes keep it readable on phones.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- Before anything else a new player says who is driving (DriverChoice; the server knows who is new:
-- AskDriver, Server/SettingsStore). Black until that is known, a few seconds at most; everything
-- below goes on loading behind it, and the menu waits for the answer.
local DriverChoice = require(script.Parent:WaitForChild("DriverChoice")) :: any
local answered = false
task.spawn(function()
	local cover = Instance.new("ScreenGui")
	cover.Name, cover.IgnoreGuiInset, cover.DisplayOrder, cover.ResetOnSpawn = "FirstBlack", true, 999, false
	cover.ScreenInsets = Enum.ScreenInsets.None -- to the very edges, past a phone's notch
	local black = Instance.new("Frame")
	black.Size, black.BackgroundColor3, black.BorderSizePixel, black.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(8, 8, 14), 0, cover
	cover.Parent = player:WaitForChild("PlayerGui")
	local began = os.clock()
	while player:GetAttribute("AskDriver") == nil and os.clock() - began < 4 do
		task.wait()
	end
	if player:GetAttribute("AskDriver") == nil then -- a slow save: the loading screen, and the question when it is known
		cover:Destroy()
		while player:GetAttribute("AskDriver") == nil and os.clock() - began < 40 do
			task.wait(0.1)
		end
	end
	if player:GetAttribute("AskDriver") then
		task.delay(0.2, cover.Destroy, cover)
		DriverChoice.Ask()
	else
		local out = TweenService:Create(black, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
		out.Completed:Connect(function()
			cover:Destroy()
		end)
		out:Play()
	end
	answered = true
end)

-- The film-like scenes behind the words (Scenes.luau, 2026-12-29). false = the drawn road and coupe that were
-- here before; they also stand in when the pictures do not arrive.
local CINEMATIC = true
local STAGE = true -- the 3D scene (Stage, StageShow); false = the painted scenes (Scenes) of 2026-12-29
local STAGE_PATIENCE = 9 -- seconds until the painted scenes stand in for it

local SKY_TOP = Color3.fromRGB(34, 18, 52)
local SKY_BOTTOM = Color3.fromRGB(8, 8, 16)
local ACCENT_A = Color3.fromRGB(255, 90, 46) -- the menu's PLAY gradient
local ACCENT_B = Color3.fromRGB(255, 176, 61)
local WHITE = Color3.new(1, 1, 1)
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local CANVAS = Vector2.new(1920, 1080)
local COMPACT = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local TIPS = {
	"Skim past traffic without touching it. Every NEAR MISS builds your combo.",
	"Hold Shift through a bend to drift. Longer slides pay more.",
	"Tap Space for the handbrake and swing the back end round.",
	"Hold N for nitro. Near misses and drifts fill the tank back up.",
	"Yellow ramps on the shoulder mean air time. Smash the lamp posts on the way.",
	"Break the cops' line of sight to lose them. Tunnels work best.",
	"Stop next to a cruiser and you're BUSTED. Keep moving.",
	"Black smoke means your car is nearly finished. Big wrecks will blow it up.",
	"Find a Quest Board on the sidewalk and take a Cash Run.",
	"Take the beltway to circle the city, then any exit to drop downtown.",
	"Cops can't touch you at a fuel station. Catch your breath there.",
}
if COMPACT then
	TIPS[2] = "Hold DRIFT through a bend to slide. Longer slides pay more."
	TIPS[3] = "Tap the handbrake to swing the back end round."
	TIPS[4] = "Hold NITRO to boost. Near misses and drifts fill the tank back up."
end

local function px(x: number, y: number): UDim2
	return UDim2.fromScale(x / CANVAS.X, y / CANVAS.Y)
end

local function font(weight: Enum.FontWeight, italic: boolean?): Font
	return Font.new(MONTSERRAT, weight, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
end

local function frame(parent: Instance, color: Color3, position: UDim2, size: UDim2, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BackgroundTransparency = alpha or 0
	f.BorderSizePixel = 0
	f.Position = position
	f.Size = size
	f.Parent = parent
	return f
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function label(parent: Instance, text: string, position: UDim2, size: UDim2, weight: Enum.FontWeight): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = position
	l.Size = size
	l.FontFace = font(weight)
	l.Text = text
	l.TextColor3 = WHITE
	l.TextScaled = true
	l.Parent = parent
	return l
end

local function minText(l: GuiObject, min: number)
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize = min
	c.Parent = l
end

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None -- the picture fills a phone past its notch; the words are in the middle
gui.DisplayOrder = 100
gui.ResetOnSpawn = false

local back = frame(gui, WHITE, UDim2.new(), UDim2.fromScale(1, 1))
local sky = Instance.new("UIGradient")
sky.Color = ColorSequence.new(SKY_TOP, SKY_BOTTOM)
sky.Rotation = 90
sky.Parent = back

-- Background -------------------------------------------------------------------------

local random = Random.new(7)
-- A big soft glow on the horizon (the city's light in the haze).
local glow = frame(back, ACCENT_A, UDim2.fromScale(-0.1, 0.42), UDim2.fromScale(1.2, 0.4), 0)
local glowFade = Instance.new("UIGradient")
glowFade.Rotation = 90
glowFade.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.6, 0.78),
	NumberSequenceKeypoint.new(1, 1),
})
glowFade.Parent = glow

-- Skyline layers: two copies side by side scroll left and wrap, far layer slower.
type Layer = { holder: Frame, speed: number }
local layers: { Layer } = {}
local windows: { Frame } = {}
local function skyline(color: Color3, top: number, minH: number, maxH: number, speed: number, lit: number)
	local holder = frame(back, color, UDim2.fromScale(0, top), UDim2.fromScale(2, 1 - top), 1)
	for copy = 0, 1 do
		local rng = Random.new(math.floor(top * 1000)) -- same seed: both copies match at the seam
		local x = 0
		while x < 1 do
			local w = rng:NextNumber(0.025, 0.06)
			local h = rng:NextNumber(minH, maxH)
			local building =
				frame(holder, color, UDim2.fromScale((x + copy) / 2, 0.62 - h), UDim2.fromScale(w / 2, h + 0.4))
			if rng:NextNumber() < 0.25 then -- an antenna now and then
				frame(building, color, UDim2.fromScale(0.45, -0.08), UDim2.fromScale(0.08, 0.08))
			end
			-- Lit windows: a few warm dots per building.
			for _ = 1, math.floor(h * lit) do
				local win = frame(
					building,
					Color3.fromRGB(255, 214, 140),
					UDim2.fromScale(rng:NextNumber(0.1, 0.8), rng:NextNumber(0.04, 0.5)),
					UDim2.fromScale(0.1, 0.012),
					rng:NextNumber(0.1, 0.6)
				)
				table.insert(windows, win)
			end
			x += w + rng:NextNumber(0.002, 0.012)
		end
	end
	table.insert(layers, { holder = holder, speed = speed })
end
skyline(Color3.fromRGB(30, 22, 48), 0.36, 0.08, 0.24, 0.006, 40)
skyline(Color3.fromRGB(16, 14, 28), 0.42, 0.06, 0.2, 0.014, 60)

-- The road: asphalt band, an edge line and lane dashes that rush by.
local road = frame(back, Color3.fromRGB(12, 12, 20), UDim2.fromScale(0, 0.78), UDim2.fromScale(1, 0.22))
frame(road, ACCENT_A, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.012), 0.3)
local dashes = frame(road, WHITE, UDim2.fromScale(0, 0.24), UDim2.fromScale(2, 0.026), 1) -- above the text
for i = 0, 15 do
	frame(dashes, WHITE, UDim2.fromScale(i / 16, 0), UDim2.fromScale(1 / 40, 1), 0.35)
end

-- Speed lines: thin streaks racing past at random heights.
type Streak = { f: Frame, speed: number }
local streaks: { Streak } = {}
for _ = 1, 22 do
	local f = frame(
		back,
		if random:NextNumber() < 0.3 then ACCENT_B else WHITE,
		UDim2.fromScale(random:NextNumber(0, 1.2), random:NextNumber(0.5, 0.76)),
		UDim2.fromScale(random:NextNumber(0.05, 0.2), 0.003),
		0
	)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new(1, 0.55)
	fade.Parent = f
	table.insert(streaks, { f = f, speed = random:NextNumber(1.2, 2.6) })
end

-- Canvas: logo, car, progress ------------------------------------------------------------

local canvas = Instance.new("Frame")
canvas.BackgroundTransparency = 1
canvas.AnchorPoint = Vector2.new(0.5, 0.5)
canvas.Position = UDim2.fromScale(0.5, 0.5)
canvas.Size = UDim2.fromScale(1, 1)
canvas.Parent = back
local ratio = Instance.new("UIAspectRatioConstraint")
ratio.AspectRatio = CANVAS.X / CANVAS.Y
ratio.Parent = canvas

-- Logo (matches Client/MainMenu: Montserrat Heavy italic, HIGHWAY in the accent gradient). Each
-- line is stacked: dark copies behind for depth, the face, then a glint that sweeps across.
type LogoLine = { holder: Frame, glint: UIGradient, face: UIGradient }
local function logoLine(text: string, y: number, side: Color3, top: ColorSequence, turn: number, edge: Color3): LogoLine
	local holder = frame(canvas, WHITE, px(460, y), px(1000, 150), 1)
	local function layer(dx: number, dy: number, color: Color3, z: number): TextLabel
		local l = label(holder, text, UDim2.fromScale(dx / 1000, dy / 150), UDim2.fromScale(1, 1), Enum.FontWeight.Heavy)
		l.FontFace = font(Enum.FontWeight.Heavy, true)
		l.TextColor3 = color
		l.ZIndex = z
		return l
	end
	layer(12, 16, Color3.new(0, 0, 0), 1).TextTransparency = 0.6 -- soft drop shadow
	for depth = 5, 1, -1 do
		layer(depth * 1.5, depth * 2, side:Lerp(Color3.new(0, 0, 0), depth * 0.09), 2)
	end
	local face = layer(0, 0, WHITE, 3)
	local paint = Instance.new("UIGradient")
	paint.Color = top
	paint.Rotation = turn
	paint.Parent = face
	local stroke = Instance.new("UIStroke")
	stroke.Color = edge
	stroke.Thickness = 1.5
	stroke.Transparency = 0.35
	stroke.Parent = face
	local shine = layer(0, 0, WHITE, 4)
	local glint = Instance.new("UIGradient")
	glint.Rotation = 20
	glint.Offset = Vector2.new(-1, 0)
	glint.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.44, 1),
		NumberSequenceKeypoint.new(0.5, 0.1),
		NumberSequenceKeypoint.new(0.56, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	glint.Parent = shine
	return { holder = holder, glint = glint, face = paint }
end
local logoTop = logoLine(
	"UNTITLED",
	140,
	Color3.fromRGB(96, 70, 132),
	ColorSequence.new(WHITE, Color3.fromRGB(206, 196, 232)),
	90,
	Color3.fromRGB(70, 50, 100)
)
local logoBottom = logoLine(
	"HIGHWAY",
	275,
	Color3.fromRGB(150, 34, 26),
	ColorSequence.new(ACCENT_A, ACCENT_B),
	0,
	Color3.fromRGB(255, 214, 150)
)
-- The two lines drive in from either side.
for _, entry in { { logoTop, -90 }, { logoBottom, 90 } } do
	local holder = (entry[1] :: LogoLine).holder
	local rest = holder.Position
	holder.Position = rest + UDim2.fromScale((entry[2] :: number) / CANVAS.X, 0)
	TweenService:Create(holder, TweenInfo.new(0.7, Enum.EasingStyle.Quint), { Position = rest }):Play()
end
-- Tagline between two fading rules.
local tagline =
	label(canvas, "STREET RACES  ·  POLICE CHASES  ·  NO LIMITS", px(610, 442), px(700, 30), Enum.FontWeight.Bold)
tagline.TextColor3 = Color3.fromRGB(232, 222, 244)
tagline.TextTransparency = 0.1
minText(tagline, 10)
for _, side in { -1, 1 } do
	local rule = frame(canvas, ACCENT_B, px(if side < 0 then 440 else 1330, 455), px(150, 3))
	local fade = Instance.new("UIGradient")
	fade.Transparency = if side < 0 then NumberSequence.new(1, 0.1) else NumberSequence.new(0.1, 1)
	fade.Parent = rule
end

-- The car, side on and driving right (the world scrolls left). Drawn from its outline, no images:
-- thin upright strips fill the shape and Path2D lines draw the seams. Units: 460 x 130.
local CAR_W, CAR_H = 460, 130
local CAR_X, CAR_Y = 730, 748
local car = frame(canvas, WHITE, px(CAR_X, CAR_Y), px(CAR_W, CAR_H), 1)
local function at(x: number, y: number): UDim2
	return UDim2.fromScale(x / CAR_W, y / CAR_H)
end
type Point = { number }
-- Smooth height of a line of points at x (cubic between neighbours).
local function curve(points: { Point }, x: number): number
	if x <= points[1][1] then
		return points[1][2]
	end
	for n = 1, #points - 1 do
		local a, b = points[n], points[n + 1]
		if x <= b[1] then
			local before, after = points[n - 1] or a, points[n + 2] or b
			local w = b[1] - a[1]
			local t = (x - a[1]) / w
			local ma = (b[2] - before[2]) / math.max(b[1] - before[1], 1) * w
			local mb = (after[2] - a[2]) / math.max(after[1] - a[1], 1) * w
			local t2, t3 = t * t, t * t * t
			return (2 * t3 - 3 * t2 + 1) * a[2] + (t3 - 2 * t2 + t) * ma + (3 * t2 - 2 * t3) * b[2] + (t3 - t2) * mb
		end
	end
	return points[#points][2]
end
local TOP: { Point } = {
	{ 3, 66 }, { 7, 50 }, { 16, 43 }, { 62, 40 }, { 104, 26 }, { 150, 9 }, { 198, 2 }, { 238, 5 },
	{ 280, 21 }, { 318, 39 }, { 372, 45 }, { 420, 54 }, { 446, 66 }, { 457, 80 },
}
local BOTTOM: { Point } = { { 3, 88 }, { 14, 102 }, { 40, 107 }, { 420, 107 }, { 446, 104 }, { 457, 94 } }
local BELT: { Point } = { { 100, 38 }, { 200, 40 }, { 322, 43 } }
local PAINT_LIGHT, PAINT_DARK = Color3.fromRGB(122, 74, 128), Color3.fromRGB(22, 15, 32)
local function strip(x: number, w: number, y0: number, y1: number, color: Color3, z: number, alpha: number?): Frame
	local f = frame(car, color, at(x, y0), at(w, math.max(y1 - y0, 0)), alpha)
	f.ZIndex = z
	return f
end
local function line(points: { Point }, color: Color3, thickness: number, z: number, alpha: number?): Path2D
	local path = Instance.new("Path2D")
	local list = {}
	for _, p in points do
		table.insert(list, Path2DControlPoint.new(at(p[1], p[2])))
	end
	path.Color3 = color:Lerp(PAINT_DARK, alpha or 0) -- Path2D.Transparency is locked to Roblox's own scripts
	path.Thickness = thickness
	path.ZIndex = z
	path.Parent = car
	path:SetControlPoints(list)
	return path
end
local function disc(x: number, y: number, r: number, color: Color3, z: number, alpha: number?): Frame
	local f = frame(car, color, at(x - r, y - r), at(r * 2, r * 2), alpha)
	f.ZIndex = z
	corner(f, UDim.new(0.5, 0))
	return f
end

-- Glow and shadow on the road under it.
for _, pool in { { ACCENT_A, -40, 540, 113, 124, 0.45 }, { Color3.new(0, 0, 0), 6, 448, 117, 128, 0.1 } } :: { { any } } do
	local f = frame(car, pool[1], at(pool[2], pool[4]), at(pool[3], pool[5] - pool[4]))
	local soft = Instance.new("UIGradient")
	soft.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, pool[6]),
		NumberSequenceKeypoint.new(0.78, pool[6]),
		NumberSequenceKeypoint.new(1, 1),
	})
	soft.Parent = f
end

-- Body: strips under the roofline, lit from above. `gloss` is the light that runs over it.
type Gloss = { f: Frame, x: number }
local gloss: { Gloss } = {}
local STEP = 5
for x = 3, 452, STEP do
	local top, low = curve(TOP, x + STEP / 2), curve(BOTTOM, x + STEP / 2)
	local shell = strip(x, STEP + 1.5, top, low, WHITE, 2)
	local shading = Instance.new("UIGradient")
	shading.Rotation = 90
	shading.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, PAINT_LIGHT),
		ColorSequenceKeypoint.new(0.4, PAINT_DARK:Lerp(PAINT_LIGHT, 0.45)),
		ColorSequenceKeypoint.new(0.62, PAINT_DARK),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(44, 22, 34)), -- the road's glow on the sills
	})
	shading.Parent = shell
	table.insert(gloss, { f = strip(x, STEP + 1.5, top + 1, top + 9, Color3.fromRGB(255, 214, 180), 5, 1), x = x })
end
-- Windows: door glass and rear quarter, a B pillar, the driver.
for x = 112, 306, 4 do
	if x < 196 or x > 203 then
		local top, low = curve(TOP, x + 2) + 6, curve(BELT, x + 2)
		if low - top > 1.5 then
			local glass = strip(x, 5, top, low, WHITE, 3)
			local tint = Instance.new("UIGradient")
			tint.Rotation = 90
			local flare = math.max(0, 1 - math.abs(x - 262) / 16) + math.max(0, 0.7 - math.abs(x - 158) / 14)
			tint.Color = ColorSequence.new(
				Color3.fromRGB(116, 150, 196):Lerp(WHITE, flare * 0.45),
				Color3.fromRGB(38, 44, 78)
			)
			tint.Parent = glass
		end
	end
end
-- Window frame: covers the stepped edge of the glass.
local frameTop = {}
for x = 108, 312, 6 do
	table.insert(frameTop, { x, math.min(curve(TOP, x) + 6, curve(BELT, x)) })
end
line(frameTop, Color3.fromRGB(12, 9, 18), 4, 4)
line({ { 108, 38 }, { 200, 40 }, { 314, 43 } }, Color3.fromRGB(12, 9, 18), 3, 4)
disc(226, 24, 8, Color3.fromRGB(14, 12, 22), 4) -- the driver
strip(216, 18, 31, 40, Color3.fromRGB(14, 12, 22), 4)

-- Outline in the accent colour, brighter along the roof, then the seams.
local roof, sill = {}, {}
for x = 3, 457, 9 do
	table.insert(roof, { x, curve(TOP, x) })
end
table.insert(roof, { 457, 80 })
table.insert(sill, { 3, 66 })
for x = 3, 457, 14 do
	table.insert(sill, { x, curve(BOTTOM, x) })
end
table.insert(sill, { 457, 94 })
table.insert(sill, { 457, 80 })
line(sill, ACCENT_A, 2, 6, 0.35)
line(roof, ACCENT_B, 2.5, 6, 0.05)
local seam = Color3.fromRGB(6, 4, 12)
line({ { 200, 41 }, { 197, 62 }, { 198, 84 }, { 206, 98 } }, seam, 2, 5) -- door
line({ { 206, 98 }, { 306, 98 } }, seam, 2, 5)
line({ { 306, 98 }, { 314, 78 }, { 312, 44 } }, seam, 2, 5)
line({ { 22, 60 }, { 120, 57 }, { 230, 58 }, { 340, 60 }, { 428, 66 } }, Color3.fromRGB(150, 104, 150), 1.5, 5, 0.25) -- shoulder
line({ { 150, 92 }, { 200, 88 }, { 312, 90 } }, Color3.fromRGB(120, 60, 70), 1.5, 5, 0.35) -- lower crease
line({ { 322, 43 }, { 372, 49 }, { 414, 58 } }, seam, 1.5, 5, 0.2) -- bonnet
line({ { 210, 65 }, { 226, 65 } }, Color3.fromRGB(196, 178, 210), 2.5, 5, 0.1) -- handle
line({ { 330, 72 }, { 330, 84 } }, ACCENT_A, 2, 5, 0.2) -- side vent
line({ { 335, 72 }, { 335, 84 } }, ACCENT_A, 2, 5, 0.4)
local mirror = strip(292, 15, 34, 42, Color3.fromRGB(40, 28, 50), 7)
corner(mirror, UDim.new(0.45, 0))
-- Tail light and exhaust. A glow is a few faint discs, so it has no hard edge.
local function halo(x: number, y: number, r: number, color: Color3)
	for ring = 1, 5 do
		disc(x, y, r * ring / 5, color, 6, 0.93)
	end
end
halo(8, 60, 20, Color3.fromRGB(255, 40, 60))
line({ { 6, 58 }, { 32, 56 } }, Color3.fromRGB(255, 48, 66), 4.5, 7)
line({ { 8, 58 }, { 26, 56.5 } }, Color3.fromRGB(255, 190, 190), 1.5, 8, 0.2)
corner(strip(-3, 14, 98, 103, Color3.fromRGB(150, 146, 164), 3), UDim.new(0.4, 0))
local flame = strip(-26, 24, 97, 104, WHITE, 2, 0)
corner(flame, UDim.new(0.5, 0))
local flameFade = Instance.new("UIGradient")
flameFade.Color = ColorSequence.new(ACCENT_A, Color3.fromRGB(255, 236, 190))
flameFade.Transparency = NumberSequence.new(1, 0.1)
flameFade.Parent = flame
-- Headlight and its beam: a cone that widens and fades.
line({ { 420, 63 }, { 438, 67 }, { 450, 74 } }, Color3.fromRGB(255, 246, 220), 4.5, 7)
halo(446, 71, 18, Color3.fromRGB(255, 240, 200))
for n = 0, 35 do
	local t = n / 35
	local spread = 5 + t * 24
	strip(455 + n * 8, 8, 73 + t * 14 - spread, 73 + t * 14 + spread, Color3.fromRGB(255, 240, 200), 1, 0.72 + 0.28 * t)
end

-- Wheels: arch, tyre, brake disc and caliper, a five-spoke rim that turns.
local rims: { Frame } = {}
for _, x in { 92, 366 } do
	disc(x, 98, 32, Color3.fromRGB(7, 5, 12), 6)
	disc(x, 98, 27, Color3.fromRGB(20, 19, 26), 7)
	disc(x, 98, 20, Color3.fromRGB(62, 60, 74), 8)
	disc(x, 98, 13, Color3.fromRGB(98, 96, 110), 8)
	corner(strip(x + 7, 8, 88, 104, ACCENT_A, 9), UDim.new(0.4, 0))
	local rim = frame(car, WHITE, at(x - 20, 78), at(40, 40), 1)
	rim.ZIndex = 10
	corner(rim, UDim.new(0.5, 0))
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(214, 212, 226)
	edge.Thickness = 2
	edge.Parent = rim
	for spoke = 0, 4 do
		-- Each arm turns about the hub: a full-width holder with half of it drawn.
		local arm = frame(rim, WHITE, UDim2.fromScale(0, 0.44), UDim2.fromScale(1, 0.12), 1)
		arm.Rotation = spoke * 72
		arm.ZIndex = 10
		frame(arm, Color3.fromRGB(206, 204, 220), UDim2.fromScale(0.5, 0), UDim2.fromScale(0.5, 1)).ZIndex = 10
	end
	disc(x, 98, 4, Color3.fromRGB(255, 176, 61), 11)
	table.insert(rims, rim)
end

-- Progress bar with a glowing head, the phase and the percentage.
local track = frame(canvas, WHITE, px(560, 958), px(800, 12), 0.85)
corner(track, UDim.new(1, 0))
local fill = frame(track, WHITE, UDim2.new(), UDim2.fromScale(0, 1))
corner(fill, UDim.new(1, 0))
local fillGradient = Instance.new("UIGradient")
fillGradient.Color = ColorSequence.new(ACCENT_A, ACCENT_B)
fillGradient.Parent = fill
local status = label(canvas, "Turning the key", px(560, 916), px(560, 32), Enum.FontWeight.SemiBold)
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextTransparency = 0.2
minText(status, 11)
local percent = label(canvas, "0%", px(1160, 912), px(200, 38), Enum.FontWeight.ExtraBold)
percent.TextXAlignment = Enum.TextXAlignment.Right
minText(percent, 12)

-- Tip line: a TIP chip and the text.
local chip = label(canvas, "TIP", px(560, 988), px(70, 32), Enum.FontWeight.ExtraBold)
chip.BackgroundColor3 = ACCENT_A
chip.BackgroundTransparency = 0
chip.TextColor3 = Color3.fromRGB(26, 16, 32)
corner(chip, UDim.new(0, 6))
minText(chip, 10)
local tip = label(canvas, TIPS[math.random(1, #TIPS)], px(645, 988), px(860, 32), Enum.FontWeight.Medium)
tip.TextXAlignment = Enum.TextXAlignment.Left
tip.TextTransparency = 0.15
minText(tip, 11)

-- SKIP (shows once the essentials are in).
local skip = Instance.new("TextButton")
skip.Position = px(1560, 950)
skip.Size = px(300, 70)
skip.BackgroundColor3 = WHITE
skip.BackgroundTransparency = 0.88
skip.FontFace = font(Enum.FontWeight.ExtraBold)
skip.Text = "SKIP TO MENU  ›"
skip.TextColor3 = WHITE
skip.TextScaled = true
skip.Visible = false
skip.Parent = canvas
corner(skip, UDim.new(0, 14))
local skipStroke = Instance.new("UIStroke")
skipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
skipStroke.Color = WHITE
skipStroke.Transparency = 0.6
skipStroke.Parent = skip
local skipPad = Instance.new("UIPadding")
skipPad.PaddingTop = UDim.new(0.22, 0)
skipPad.PaddingBottom = UDim.new(0.22, 0)
skipPad.PaddingLeft = UDim.new(0.08, 0)
skipPad.PaddingRight = UDim.new(0.08, 0)
skipPad.Parent = skip
minText(skip, 12)

gui.Parent = player:WaitForChild("PlayerGui")

-- Behind the words: the scenes, as soon as the first one is in. Until then it is simply dark.
local scenes: any = nil
local drawn = true
local function showDrawn(on: boolean)
	drawn = on
	glow.Visible, road.Visible, car.Visible = on, on, on
	for _, layer in layers do
		layer.holder.Visible = on
	end
	for _, streak in streaks do
		streak.f.Visible = on
	end
end
if CINEMATIC then
	local ok, Scenes = pcall(function()
		return require(script.Parent:WaitForChild("Scenes", 5)) :: any
	end)
	local ok3D, Show = pcall(function()
		return if STAGE then require(script.Parent:WaitForChild("StageShow", 5)) :: any else nil
	end)
	if ok and Scenes then
		showDrawn(false)
		local on = false
		local function arrived()
			on = true
			showDrawn(false)
			back.BackgroundTransparency = 1
		end
		if ok3D and Show then
			-- The real 3D scene. The painted ones only stand in if its models are not here after a while.
			local painted: any = nil
			local live = false
			local stage = Show.Play(player:WaitForChild("PlayerGui"), gui.DisplayOrder, COMPACT, function()
				live = true
				if painted then
					task.spawn(function()
						painted.Dark(0.3)
						painted.Lift(0.1)
					end)
				end
				arrived()
			end)
			scenes = {
				Dark = function(seconds: number)
					if live then
						stage.Dark(seconds)
					elseif painted then
						painted.Dark(seconds)
					end
				end,
				Lift = function(seconds: number)
					if painted and not live then
						task.spawn(painted.Lift, seconds)
					end
					stage.Lift(seconds)
				end,
			}
			task.delay(STAGE_PATIENCE, function()
				if not live and gui.Parent and not player:GetAttribute("Loaded") then
					painted = Scenes.Play(player:WaitForChild("PlayerGui"), gui.DisplayOrder, COMPACT, arrived)
				end
			end)
		else
			scenes = Scenes.Play(player:WaitForChild("PlayerGui"), gui.DisplayOrder, COMPACT, arrived)
		end
		task.delay(7, function() -- a slow connection: better the drawn road than nothing
			if not on and gui.Parent then
				showDrawn(true)
			end
		end)
	end
end

-- Sound: only the music of this screen. Engines, traffic, wind and city run through one mixer
-- (SoundService.HighwayAudio, Abdur's Settings); an equaliser at -80 dB keeps it silent without touching
-- anybody's volume. The music follows the same volume settings (Master, Menus).
local MUSIC = "rbxassetid://78717916828177" -- audio-lab/loading_music: 22 s that build up, then eight bars round and round
local MUSIC_LOOP = NumberRange.new(22.1081, 48.0529)
local MUSIC_LEVEL = 0.34
local music: Sound? = nil
do
	local m = Instance.new("Sound")
	m.Name, m.SoundId, m.Looped, m.Volume, m.Parent = "LoadingMusic", MUSIC, true, 0, SoundService
	m.PlaybackRegionsEnabled = true
	m.PlaybackRegion = NumberRange.new(0, MUSIC_LOOP.Max)
	m.LoopRegion = MUSIC_LOOP
	m:Play()
	music = m
end
local hush: EqualizerSoundEffect? = nil
local loading = true
task.spawn(function()
	local mixer = SoundService:WaitForChild("HighwayAudio", 90)
	if mixer and loading then
		local e = Instance.new("EqualizerSoundEffect")
		e.Name = "LoadingHush"
		e.LowGain, e.MidGain, e.HighGain = -80, -80, -80
		e.Parent = mixer
		hush = e
	end
end)
local function setting(name: string?): number
	local mixer = SoundService:FindFirstChild("HighwayAudio")
	local group = if mixer and name then mixer:FindFirstChild(name) else mixer
	return if group and group:IsA("SoundGroup") then group.Volume else 1
end
local function endSound(seconds: number)
	loading = false
	local m = music
	if m then
		music = nil
		TweenService:Create(m, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = 0 }):Play()
		task.delay(seconds + 0.1, m.Destroy, m)
	end
end
local function endHush(seconds: number)
	local e = hush
	if e then
		hush = nil
		TweenService:Create(e, TweenInfo.new(seconds, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { LowGain = 0, MidGain = 0, HighGain = 0 }):Play()
		task.delay(seconds + 0.1, e.Destroy, e)
	end
end

-- Animation ----------------------------------------------------------------------------

local scroll = 0
local animation = RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 25) -- after a stop everything goes on where it was, nothing jumps
	scroll += dt
	if music then -- softer while the first question is on
		local want = MUSIC_LEVEL * setting() * setting("Menus") * (if answered then 1 else 0.5)
		music.Volume += (want - music.Volume) * math.min(dt * 1.2, 1)
	end
	logoBottom.face.Offset = Vector2.new(math.sin(scroll * 0.8) * 0.15, 0)
	-- One glint every four seconds, HIGHWAY just after UNTITLED.
	local sweep = scroll % 4
	logoTop.glint.Offset = Vector2.new(-0.8 + math.clamp((sweep - 1) / 0.9, 0, 1) * 1.6, 0)
	logoBottom.glint.Offset = Vector2.new(-0.8 + math.clamp((sweep - 1.35) / 0.9, 0, 1) * 1.6, 0)
	if not drawn then
		return
	end
	for _, layer in layers do
		local x = -((scroll * layer.speed) % 1)
		layer.holder.Position = UDim2.fromScale(x, layer.holder.Position.Y.Scale)
	end
	dashes.Position = UDim2.fromScale(-((scroll * 0.9) % 0.125), 0.24)
	for _, streak in streaks do
		local p = streak.f.Position
		local x = p.X.Scale - streak.speed * dt
		if x < -0.25 then
			x = 1 + random:NextNumber(0, 0.3)
		end
		streak.f.Position = UDim2.fromScale(x, p.Y.Scale)
	end
	-- Car: gentle bob and sway, spinning wheels, breathing glow.
	car.Position = px(CAR_X + math.sin(scroll * 0.7) * 30, CAR_Y + math.sin(scroll * 9) * 1.2)
	for _, rim in rims do
		rim.Rotation = (scroll * 620) % 360
	end
	-- Street lamps pass overhead: a light runs back along the roof every couple of seconds.
	local lamp = 560 - ((scroll % 1.9) / 1.1) * 660
	for _, g in gloss do
		g.f.BackgroundTransparency = 1 - 0.75 * math.max(0, 1 - math.abs(g.x - lamp) / 60)
	end
	flame.Size = at(16 + 24 * math.abs(math.noise(scroll * 11, 3)), 7)
	flame.Position = at(-2 - flame.Size.X.Scale * CAR_W, 97)
	glowFade.Offset = Vector2.new(0, math.sin(scroll * 0.5) * 0.04)
end)

-- Windows twinkle now and then.
task.spawn(function()
	while gui.Parent do
		task.wait(0.15)
		local win = windows[random:NextInteger(1, math.max(#windows, 1))]
		if win then
			win.BackgroundTransparency = if win.BackgroundTransparency < 0.5 then 0.85 else random:NextNumber(0.05, 0.4)
		end
	end
end)

-- Tips crossfade every few seconds.
task.spawn(function()
	local index = table.find(TIPS, tip.Text) or 1
	while gui.Parent do
		task.wait(6.5)
		if not gui.Parent then
			break
		end
		TweenService:Create(tip, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		task.wait(0.3)
		index = index % #TIPS + 1
		tip.Text = TIPS[index]
		TweenService:Create(tip, TweenInfo.new(0.3), { TextTransparency = 0.15 }):Play()
	end
end)

-- Progress -----------------------------------------------------------------------------

local shown = 0
local function setProgress(fraction: number, phase: string?)
	fraction = math.clamp(fraction, shown, 1) -- never goes backwards
	shown = fraction
	TweenService:Create(fill, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(fraction, 1) }):Play()
	percent.Text = `{math.floor(fraction * 100)}%`
	if phase then
		status.Text = phase
	end
end

local skipped = false
skip.MouseButton1Click:Connect(function()
	skipped = true
end)
local function allowSkip()
	if not skip.Visible then
		skip.Visible = true
		skip.TextTransparency = 1
		TweenService:Create(skip, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
	end
end

-- 1. The game.
setProgress(0.02, "Turning the key")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
setProgress(0.12, "Rolling the cars out of the garage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- 2. Models and sounds.
local list: { Instance } = {}
local assets = ReplicatedStorage:WaitForChild("Assets", 15)
if assets then
	for _, d in assets:GetDescendants() do
		if d:IsA("MeshPart") or d:IsA("Sound") or d:IsA("Decal") or d:IsA("Texture") then
			table.insert(list, d)
		end
	end
end
local function addId(id: any)
	if type(id) == "string" and id ~= "" then
		local sound = Instance.new("Sound")
		sound.SoundId = id
		table.insert(list, sound)
	end
end
local function addAll(value: any)
	if type(value) == "table" then
		for _, v in value do
			addAll(v)
		end
	else
		addId(value)
	end
end
-- The recorded engine sets, flame shots and driving sounds (CarConfig) live only as ids,
-- so preload them through throwaway Sound objects: no "Timeout" on the first rev.
local nafisShared = ReplicatedStorage:WaitForChild("Nafis", 15)
local configModule = nafisShared and nafisShared:WaitForChild("CarConfig", 15)
if configModule and configModule:IsA("ModuleScript") then
	local ok, CarConfig = pcall(require, configModule)
	if ok then
		addAll(CarConfig.EngineSamples)
		addAll(CarConfig.FlameShot)
		addAll(CarConfig.DrivingSounds or {})
	end
end
-- Recorded police lines (Shared/PoliceVoices): the first megaphone call lands on time.
local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
local voices = sharedFolder and sharedFolder:FindFirstChild("PoliceVoices")
if voices and voices:IsA("ModuleScript") then
	local ok, PoliceVoices = pcall(require, voices)
	if ok then
		addAll(PoliceVoices.Lines)
	end
end

-- Several small groups at once: one slow file no longer holds up everything behind it (one group after the
-- other took so long that the bar stood at 17 % and then jumped when the time was up).
local CHUNK, WORKERS = 12, 8
local CHUNK_TIMEOUT = 6
local TOTAL_TIMEOUT = 25
local preloadStart = os.clock()
local done, nextUp, busy = 0, 1, 0
task.delay(6, allowSkip) -- a slow connection can always get through
local function worker()
	busy += 1
	while nextUp <= #list and not skipped and os.clock() - preloadStart < TOTAL_TIMEOUT do
		local first = nextUp
		nextUp += CHUNK
		local chunk = table.move(list, first, math.min(first + CHUNK - 1, #list), 1, {})
		-- An asset the account can't load (e.g. private audio in a collaborator's Studio) makes
		-- PreloadAsync hang until it times out, so each group gets at most CHUNK_TIMEOUT seconds
		-- and the whole preload at most TOTAL_TIMEOUT: loading never sticks on one bad asset.
		local finished = false
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, chunk)
			finished = true
		end)
		local started = os.clock()
		while not finished and not skipped and os.clock() - started < CHUNK_TIMEOUT do
			task.wait(0.05)
		end
		done += #chunk
	end
	busy -= 1
end
for _ = 1, WORKERS do
	task.spawn(worker)
end
while busy > 0 and not skipped and os.clock() - preloadStart < TOTAL_TIMEOUT + 1 do
	setProgress(0.12 + 0.58 * done / math.max(#list, 1))
	task.wait(0.1)
end
if game:GetService("RunService"):IsStudio() then
	player:SetAttribute("DevPreload", `{done}/{#list} in {math.floor((os.clock() - preloadStart) * 10) / 10}s`)
end
setProgress(0.7, "Switching on the city lights")
allowSkip()

-- 3. The world: the server's map build, then stream in where the menu opens.
local abdur = workspace:WaitForChild("Abdur", 10)
local buildStart = os.clock()
while not skipped and abdur and not abdur:GetAttribute("MapReady") and os.clock() - buildStart < 30 do
	-- creep toward 0.88 while the server builds (it logs ~10 s on a fresh server)
	setProgress(0.7 + 0.18 * (1 - math.exp(-(os.clock() - buildStart) / 6)))
	task.wait(0.2)
end
if not skipped and workspace.StreamingEnabled then
	setProgress(0.9, "Clearing the road ahead")
	local spots: { Vector3 } = {}
	local abdurShared = ReplicatedStorage:FindFirstChild("Abdur")
	local planModule = abdurShared and abdurShared:FindFirstChild("MapPlan")
	if planModule and planModule:IsA("ModuleScript") then
		local ok, MapPlan = pcall(require, planModule)
		if ok and MapPlan.Centre then
			-- Client/MenuBackdrop's first shot: the downtown skyline (MapPlan frame: z = -a).
			table.insert(spots, Vector3.new(MapPlan.Centre.x, 0, -MapPlan.Centre.a))
		end
	end
	for n, spot in spots do
		if skipped then
			break
		end
		local finished = false
		task.spawn(function()
			-- Server/Menu points this player's ReplicationFocus here (the menu's first shot), so the
			-- whole streaming radius comes in, not just the 64-stud minimum.
			local remotes = ReplicatedStorage:FindFirstChild("Nafis")
				and ReplicatedStorage.Nafis:FindFirstChild("Remotes")
			local menu = remotes and remotes:WaitForChild("Nafis_Menu", 5)
			if menu and menu:IsA("RemoteEvent") then
				menu:FireServer("Focus", spot)
			end
			pcall(player.RequestStreamAroundAsync, player, spot, 8)
			task.wait(1.5) -- the rest of the radius arrives over the next moments
			finished = true
		end)
		local started = os.clock()
		while not finished and not skipped and os.clock() - started < 8 do
			task.wait(0.1)
		end
		setProgress(0.9 + 0.08 * n / #spots)
	end
end
setProgress(1, "Green light. Go!")
skip.Visible = false
task.wait(0.35)

while not answered do
	task.wait()
end
endSound(0.5)
if scenes then
	scenes.Dark(0.4)
end
-- Hand over to the menu: everything fades out together.
player:SetAttribute("Loaded", true)
endHush(1.2)
local fade = TweenInfo.new(0.7, Enum.EasingStyle.Sine)
TweenService:Create(back, fade, { BackgroundTransparency = 1 }):Play()
if scenes then
	task.spawn(scenes.Lift, 0.7)
end
for _, d in back:GetDescendants() do
	if d:IsA("TextLabel") or d:IsA("TextButton") then
		TweenService:Create(d, fade, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	elseif d:IsA("Path2D") then
		TweenService:Create(d, fade, { Thickness = 0 }):Play()
	elseif d:IsA("UIStroke") then
		TweenService:Create(d, fade, { Transparency = 1 }):Play()
	elseif d:IsA("Frame") then
		TweenService:Create(d, fade, { BackgroundTransparency = 1 }):Play()
	end
end
task.wait(0.8)
animation:Disconnect()
gui:Destroy()
