--!strict
-- City screens (Abdur 2026-12-24: "news, alien reportings, police chase reports, or ads of fake
-- products, make the city feel alive"). Replaces the plain two-line ads that Nafis's CitySigns
-- draws ("CityAd") on the billboard towers and the roadside billboards with drawn, moving shows:
--   * City 7 news with a blocky anchor, weather with the real game clock,
--   * UFO reports, and the real thing when a player has the 7-star UFO on them,
--   * helicopter police chases, about a real wanted player when there is one,
--   * a most wanted poster, and ads for made-up products.
-- Every player sees the same show: it follows the server clock and the building's position.
-- Cheap on purpose: only the nearest few screens that face the camera move, the rest hold a still
-- picture, and far ones are just a glowing panel. At most one screen is redrawn per step.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))
Quality.Start()

local SHOW_SECONDS = 14
local MOVING, MOVING_LOW = 7, 3 -- screens that animate at once
local MOVE_REACH, MOVE_REACH_LOW = 420, 260
local DRAW_REACH, DRAW_REACH_LOW = 700, 380 -- past this a screen is a plain glowing panel
local SHOWN, SHOWN_LOW = 34, 12 -- screens with a picture at once
local STEP, STEP_LOW = 1 / 24, 1 / 12
local H = 400 -- every show is drawn on a sheet 400 high

local rgb = Color3.fromRGB
local WHITE, INK, RED = rgb(228, 230, 236), rgb(14, 16, 24), rgb(206, 32, 40)
local HEAVY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
local BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local PLAIN = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)

local player = Players.LocalPlayer

-- ------------------------------------------------------------------ drawing

type Pen = { k: number, W: number, wide: boolean, seed: number }
type Step = (t: number) -> ()

local function rect(
	pen: Pen,
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	r: number?
): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = UDim2.fromOffset(x * pen.k, y * pen.k)
	f.Size = UDim2.fromOffset(w * pen.k, h * pen.k)
	if r then
		local c = Instance.new("UICorner")
		c.CornerRadius = if r >= 1 then UDim.new(0, r * pen.k) else UDim.new(r, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

-- centre and radii
local function dot(pen: Pen, parent: Instance, x: number, y: number, rx: number, ry: number, color: Color3): Frame
	return rect(pen, parent, x - rx, y - ry, rx * 2, ry * 2, color, 0.5)
end

local function put(pen: Pen, f: GuiObject, x: number, y: number)
	f.Position = UDim2.fromOffset(x * pen.k, y * pen.k)
end

local function write(
	pen: Pen,
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	words: string,
	color: Color3,
	left: boolean?,
	font: Font?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x * pen.k, y * pen.k)
	l.Size = UDim2.fromOffset(w * pen.k, h * pen.k)
	l.FontFace = font or HEAVY
	l.TextScaled = true
	l.TextWrapped = true
	l.TextColor3 = color
	l.Text = words
	l.TextXAlignment = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	l.Parent = parent
	return l
end

local function fade(f: Instance, top: Color3, bottom: Color3)
	(f :: any).BackgroundColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(top, bottom)
	g.Parent = f
end

-- The picture half of a show, and where its words go.
-- The picture fills the screen; under it one small plain line. No headlines in big letters
-- (Abdur 2026-12-24: "anything that looks out of place with big bold texts must be removed").
local FOOT = 54
local function stage(pen: Pen, root: Instance): (Frame, number, number)
	local w, h = pen.W, H - FOOT
	local art = rect(pen, root, 0, 0, w, h, INK)
	art.ClipsDescendants = true
	return art, w, h
end

local function caption(pen: Pen, root: Instance, mark: Color3, words: string)
	rect(pen, root, 0, H - FOOT, pen.W, FOOT, INK)
	rect(pen, root, 16, H - FOOT + 14, 5, FOOT - 28, mark, 2)
	write(pen, root, 32, H - FOOT + 13, pen.W - 48, FOOT - 26, words, rgb(200, 204, 214), true, PLAIN)
end

local function clock(): string
	local hour = math.floor(Lighting.ClockTime)
	local minute = math.floor((Lighting.ClockTime % 1) * 60)
	return string.format("%d:%02d %s", (hour - 1) % 12 + 1, minute, if hour < 12 then "AM" else "PM")
end

local function skyline(pen: Pen, art: Instance, w: number, h: number, color: Color3, lit: Color3)
	local rng = Random.new(pen.seed)
	local x = -6
	while x < w do
		local bw, bh = rng:NextInteger(34, 58), rng:NextInteger(50, 120)
		rect(pen, art, x, h - bh, bw - 3, bh, color)
		for _ = 1, 3 do
			rect(pen, art, x + rng:NextInteger(5, bw - 14), h - bh + rng:NextInteger(8, bh - 12), 6, 8, lit)
		end
		x += bw
	end
end

local SKIN = { rgb(226, 178, 60), rgb(196, 140, 96), rgb(120, 82, 58), rgb(222, 184, 150) }

-- A blocky head and shoulders, returned with its mouth so it can talk.
local function person(
	pen: Pen,
	art: Instance,
	cx: number,
	top: number,
	s: number,
	shirt: Color3,
	hair: Color3
): (Frame, Frame)
	local body = rect(pen, art, cx - 52 * s, top, 104 * s, 190 * s, INK)
	body.BackgroundTransparency = 1
	rect(pen, body, 0, 84 * s, 104 * s, 106 * s, shirt, 14 * s)
	rect(pen, body, 42 * s, 84 * s, 20 * s, 60 * s, WHITE, 3)
	rect(pen, body, 48 * s, 90 * s, 8 * s, 48 * s, RED, 2)
	rect(pen, body, 22 * s, 14 * s, 60 * s, 68 * s, SKIN[pen.seed % #SKIN + 1], 12 * s)
	rect(pen, body, 18 * s, 4 * s, 68 * s, 24 * s, hair, 10 * s)
	dot(pen, body, 40 * s, 44 * s, 4 * s, 6 * s, INK)
	dot(pen, body, 64 * s, 44 * s, 4 * s, 6 * s, INK)
	local mouth = rect(pen, body, 42 * s, 62 * s, 20 * s, 5 * s, INK, 3)
	return body, mouth
end

-- ------------------------------------------------------------------ shows

type Show = (pen: Pen, root: Instance, pick: number) -> (Step?, Color3)

local function choose<T>(list: { T }, pick: number): T
	return list[pick % #list + 1]
end

local NEWS = {
	"Local driver parallel parks on first try",
	"Light turns green. Everyone still honks",
	"City opens brand new pothole",
	"Pigeon passes driving test",
	"Bridge is still a bridge",
	"Man misses exit, now lives on highway",
	"Traffic cone elected employee of the month",
	"Hot dog cart outruns sports car",
}

local function news(pen: Pen, root: Instance, pick: number): (Step?, Color3)
	local story = choose(NEWS, pick)
	rect(pen, root, 0, 0, pen.W, H, rgb(16, 34, 84))
	local art, w, h = stage(pen, root)
	fade(art, rgb(22, 52, 128), rgb(70, 40, 110))
	skyline(pen, art, w, h - 24, rgb(20, 28, 66), rgb(196, 160, 84))
	local s = h / 250
	local top = h - 212 * s
	local body, mouth = person(
		pen,
		art,
		w * 0.5,
		top,
		s,
		rgb(66, 82, 134),
		choose({ rgb(48, 30, 22), rgb(150, 92, 40), rgb(24, 24, 28) }, pick)
	)
	rect(pen, art, 0, h - 26, w, 26, rgb(146, 24, 34)) -- the desk
	local badge = rect(pen, art, 12, 12, 78, 28, RED, 5)
	local lamp = dot(pen, badge, 15, 14, 5, 5, WHITE)
	write(pen, badge, 26, 5, 46, 18, "LIVE", WHITE)
	local time = write(pen, art, w - 112, 14, 100, 24, clock(), WHITE)
	caption(pen, root, RED, story)
	return function(t)
		local talk = math.abs(math.sin(t * 7.3)) * math.max(0, math.sin(t * 1.3) + 0.5)
		mouth.Size = UDim2.fromOffset(20 * s * pen.k, (4 + 9 * talk) * s * pen.k)
		put(pen, body, w * 0.5 - 52 * s + math.sin(t * 0.9) * 3, top + math.sin(t * 1.7) * 2)
		lamp.BackgroundTransparency = 0.45 + 0.45 * math.sin(t * 3)
		local now = clock()
		if time.Text ~= now then
			time.Text = now
		end
	end,
		rgb(90, 120, 220)
end

local ALIENS = {
	"Strange lights over the city",
	"UFO gets parking ticket",
	"Cow missing. Sky blamed",
	"Aliens ask for directions",
	"Do not wave at the saucer",
}

local function alien(pen: Pen, root: Instance, pick: number): (Step?, Color3)
	local story = choose(ALIENS, pick)
	local words = story
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("AbdurUfo") then
			words = `UFO is chasing {p.DisplayName}`
			break
		end
	end
	rect(pen, root, 0, 0, pen.W, H, rgb(10, 34, 30))
	local art, w, h = stage(pen, root)
	fade(art, rgb(8, 14, 40), rgb(20, 74, 62))
	local rng = Random.new(pen.seed)
	for _ = 1, 14 do
		dot(pen, art, rng:NextNumber(0, w), rng:NextNumber(0, h * 0.6), 1.6, 1.6, WHITE)
	end
	skyline(pen, art, w, h, rgb(8, 24, 28), rgb(110, 150, 70))
	local beam = rect(pen, art, 0, 0, 74, h, rgb(120, 255, 150))
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new(0.35, 0.92)
	g.Parent = beam
	-- what goes up: a cow or a car
	local prey = rect(pen, art, 0, 0, 60, 40, INK)
	prey.BackgroundTransparency = 1
	if pick % 2 == 0 then
		rect(pen, prey, 8, 10, 38, 20, WHITE, 7)
		rect(pen, prey, 16, 12, 10, 9, INK, 4)
		rect(pen, prey, 32, 18, 8, 8, INK, 4)
		rect(pen, prey, 42, 4, 15, 15, WHITE, 5)
		rect(pen, prey, 50, 12, 9, 7, rgb(226, 150, 150), 3)
		for _, x in { 11, 18, 33, 40 } do
			rect(pen, prey, x, 28, 4, 10, WHITE, 1)
		end
	else
		rect(pen, prey, 14, 6, 30, 16, rgb(150, 200, 220), 7)
		rect(pen, prey, 2, 16, 56, 14, rgb(214, 74, 40), 6)
		dot(pen, prey, 15, 31, 7, 7, INK)
		dot(pen, prey, 45, 31, 7, 7, INK)
	end
	local ship = rect(pen, art, 0, 0, 150, 64, INK)
	ship.BackgroundTransparency = 1
	dot(pen, ship, 75, 24, 34, 24, rgb(120, 214, 220))
	dot(pen, ship, 75, 22, 9, 12, rgb(90, 200, 80)) -- the pilot
	dot(pen, ship, 72, 20, 2, 4, INK)
	dot(pen, ship, 79, 20, 2, 4, INK)
	dot(pen, ship, 75, 40, 74, 16, rgb(134, 140, 158))
	dot(pen, ship, 75, 36, 60, 9, rgb(176, 182, 198))
	local lamps = {}
	for i = 1, 5 do
		lamps[i] = dot(pen, ship, 75 + (i - 3) * 26, 44 - math.abs(i - 3), 5, 4, rgb(255, 200, 70))
	end
	write(pen, art, 12, 10, 120, 20, "AMATEUR VIDEO", WHITE, true, BOLD)
	caption(pen, root, rgb(28, 140, 70), words)
	local function step(t: number)
		local x = w * 0.5 + math.sin(t * 0.55) * w * 0.2
		local y = h * 0.2 + math.sin(t * 1.4) * 6
		put(pen, ship, x - 75, y - 20)
		put(pen, beam, x - 37, y + 22)
		local up = (t * 0.16) % 1
		put(pen, prey, x - 30 + math.sin(t * 3) * 4, h - 46 - up * (h - 86 - y))
		local on = math.floor(t * 3) % 5 + 1
		for i, lamp in lamps do
			lamp.BackgroundColor3 = if i == on then rgb(255, 120, 90) else rgb(236, 190, 80)
		end
	end
	step(pen.seed % 7)
	return step, rgb(80, 230, 130)
end

local function topWanted(): (Player?, number)
	local best, most = nil :: Player?, 0
	for _, p in Players:GetPlayers() do
		local stars = p:GetAttribute("AbdurWanted")
		if type(stars) == "number" and stars > most then
			best, most = p, stars
		end
	end
	return best, most
end

local CHASES = {
	{ "Red coupe will not pull over", rgb(210, 40, 44) },
	{ "Chase enters hour three", rgb(120, 60, 200) },
	{ "Speeder told police he was late", rgb(40, 150, 210) },
	{ "Taxi flees police, meter running", rgb(230, 170, 30) },
} :: { { any } }

-- a car seen from the helicopter, nose to the right
local function topCar(pen: Pen, art: Instance, color: Color3, police: boolean): (Frame, Frame?, Frame?)
	local car = rect(pen, art, 0, 0, 72, 34, color, 9)
	rect(pen, car, 44, 4, 12, 26, rgb(30, 40, 56), 4)
	rect(pen, car, 12, 5, 8, 24, rgb(30, 40, 56), 3)
	rect(pen, car, 67, 3, 5, 8, rgb(255, 236, 170), 2)
	rect(pen, car, 67, 23, 5, 8, rgb(255, 236, 170), 2)
	if police then
		rect(pen, car, 22, 0, 20, 34, WHITE)
		return car, rect(pen, car, 28, 3, 8, 13, RED, 2), rect(pen, car, 28, 18, 8, 13, rgb(50, 90, 230), 2)
	end
	return car, nil, nil
end

local function chase(pen: Pen, root: Instance, pick: number): (Step?, Color3)
	local story = choose(CHASES, pick)
	local words = story[1]
	local who, stars = topWanted()
	if who then
		words = `{who.DisplayName} is on the run, {stars} {if stars == 1 then "star" else "stars"}`
	end
	rect(pen, root, 0, 0, pen.W, H, rgb(18, 22, 40))
	local art, w, h = stage(pen, root)
	art.BackgroundColor3 = rgb(34, 58, 44)
	local roadTop, road = h * 0.24, h * 0.56
	rect(pen, art, 0, roadTop - 6, w, road + 12, rgb(150, 150, 146))
	rect(pen, art, 0, roadTop, w, road, rgb(48, 50, 58))
	local dashes, trees = {}, {}
	local gap = 70
	for i = 0, math.ceil(w / gap) do
		for lane = 1, 2 do
			local d = rect(pen, art, 0, 0, 34, 4, rgb(214, 204, 150))
			table.insert(dashes, { f = d, x = i * gap, y = roadTop + road * lane / 3 - 2 })
		end
		local tree = dot(pen, art, 0, 0, 15, 15, rgb(28, 92, 50))
		table.insert(
			trees,
			{ f = tree, x = i * gap + 20, y = if i % 2 == 0 then roadTop - 38 else roadTop + road + 12 }
		)
	end
	local loop = (math.ceil(w / gap) + 1) * gap
	local suspect = topCar(pen, art, story[2], false)
	local copA, redA, blueA = topCar(pen, art, rgb(24, 26, 34), true)
	local copB, redB, blueB = topCar(pen, art, rgb(24, 26, 34), true)
	-- camera marks around the suspect
	local aim = rect(pen, art, 0, 0, 104, 62, INK)
	aim.BackgroundTransparency = 1
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		rect(pen, aim, c[1] * 86, c[2] * 59, 18, 3, WHITE)
		rect(pen, aim, c[1] * 101, c[2] * 44, 3, 18, WHITE)
	end
	write(pen, art, 12, 8, 130, 20, "SKY 7 CHOPPER", WHITE, true, BOLD)
	local speed = write(pen, art, w - 102, 8, 90, 20, "118 MPH", WHITE, false, BOLD)
	caption(pen, root, rgb(40, 74, 200), words)
	local calm = player:GetAttribute("ReduceFlashing") == true
	local function step(t: number)
		local shift = t * 210
		for _, d in dashes do
			put(pen, d.f, (d.x - shift) % loop - gap, d.y)
		end
		for _, d in trees do
			put(pen, d.f, (d.x - shift) % loop - gap, d.y)
		end
		local lane = roadTop + road * 0.5 - 17
		local sx = w * 0.6 + math.sin(t * 0.7) * w * 0.07
		local sy = lane + math.sin(t * 1.1) * road * 0.27
		put(pen, suspect, sx, sy)
		put(pen, aim, sx - 16, sy - 14)
		put(pen, copA, sx - 104 + math.sin(t * 0.9) * 8, lane + math.sin(t * 1.1 - 0.7) * road * 0.24)
		put(pen, copB, sx - 204 + math.sin(t * 0.6) * 12, lane - math.sin(t * 0.8 - 0.4) * road * 0.27)
		if not calm then
			-- a smooth red to blue swing, about one a second
			local s = 0.5 + 0.5 * math.sin(t * 6)
			for _, lamp in { redA, redB } do
				(lamp :: Frame).BackgroundTransparency = s * 0.8
			end
			for _, lamp in { blueA, blueB } do
				(lamp :: Frame).BackgroundTransparency = 0.8 - s * 0.8
			end
		end
		local mph = `{118 + math.floor(math.sin(t * 0.5) * 14)} MPH`
		if speed.Text ~= mph then
			speed.Text = mph
		end
	end
	step(pen.seed % 5)
	return step, rgb(100, 120, 255)
end

local CROOKS = {
	"Wanted: The Hot Dog Bandit. Stole 41 hot dogs. Still hungry.",
	"Wanted: Slow Sam. Did 20 in the fast lane. All day.",
	"Wanted: The Cone Collector. Has 600 cones. Will not say why.",
	"Wanted: Big Horn Betty. Honked for 9 hours in a row.",
}

local function wanted(pen: Pen, root: Instance, pick: number): (Step?, Color3)
	local crook = choose(CROOKS, pick)
	rect(pen, root, 0, 0, pen.W, H, rgb(186, 146, 84))
	local art, w, h = stage(pen, root)
	art.BackgroundColor3 = rgb(122, 128, 138)
	for i = 0, 6 do
		rect(pen, art, 0, i * h / 6, w, 2, rgb(88, 94, 104))
	end
	local s = h / 240
	local body, mouth = person(
		pen,
		art,
		w * 0.5,
		h - 196 * s,
		s,
		rgb(226, 120, 36),
		choose({ rgb(30, 30, 34), rgb(150, 60, 30), rgb(210, 200, 180) }, pick)
	)
	rect(pen, body, 26 * s, 36 * s, 52 * s, 16 * s, INK, 5 * s) -- a burglar mask
	local eyes =
		{ dot(pen, body, 40 * s, 44 * s, 5 * s, 5 * s, WHITE), dot(pen, body, 64 * s, 44 * s, 5 * s, 5 * s, WHITE) }
	local plate = rect(pen, art, w * 0.5 - 70, h - 46, 140, 38, INK, 5)
	write(pen, plate, 8, 7, 124, 24, `CITY PD {1000 + pen.seed % 8999}`, WHITE)
	mouth.Rotation = -8
	caption(pen, root, rgb(150, 30, 24), crook)
	return function(t)
		local look = math.clamp(math.sin(t * 0.9) * 3, -1, 1) * 3 * s
		put(pen, eyes[1], 35 * s + look, 39 * s)
		put(pen, eyes[2], 59 * s + look, 39 * s)
	end,
		rgb(255, 190, 110)
end

local function weather(pen: Pen, root: Instance, pick: number): (Step?, Color3)
	local hour = Lighting.ClockTime
	local night = hour < 6 or hour > 18.5
	local forecast = choose({
		"Clear, with a chance of sirens",
		"Roads are dry. Drivers are not ready",
		"No rain, plenty of traffic",
	}, pick)
	rect(pen, root, 0, 0, pen.W, H, if night then rgb(20, 26, 66) else rgb(30, 92, 160))
	local art, w, h = stage(pen, root)
	fade(
		art,
		if night then rgb(14, 18, 60) else rgb(56, 130, 210),
		if night then rgb(76, 56, 130) else rgb(150, 190, 220)
	)
	local glow = dot(pen, art, w * 0.3, h * 0.36, 56, 56, if night then rgb(170, 176, 220) else rgb(255, 200, 80))
	glow.BackgroundTransparency = 0.75
	dot(pen, art, w * 0.3, h * 0.36, 38, 38, if night then rgb(216, 218, 232) else rgb(255, 196, 60))
	if night then
		for _, c in { { -12, -10, 8 }, { 12, 4, 6 }, { -4, 16, 5 } } do
			dot(pen, art, w * 0.3 + c[1], h * 0.36 + c[2], c[3], c[3], rgb(184, 188, 210))
		end
	end
	skyline(pen, art, w, h, rgb(24, 28, 58), rgb(200, 164, 90))
	local clouds = {}
	for i = 1, 2 do
		local c = rect(pen, art, 0, 0, 120, 50, INK)
		c.BackgroundTransparency = 1
		local tone = if night then rgb(120, 126, 164) else rgb(226, 232, 240)
		rect(pen, c, 0, 22, 120, 26, tone, 0.5)
		dot(pen, c, 44, 24, 24, 22, tone)
		dot(pen, c, 76, 26, 18, 16, tone)
		clouds[i] = { f = c, x = i * w * 0.55, y = h * (0.16 + 0.24 * i) - 20 }
	end
	write(pen, art, w * 0.62, 16, w * 0.34, h * 0.13, `{if night then 58 + pick % 6 else 71 + pick % 9}°F`, WHITE)
	local time = write(pen, art, w * 0.62, 18 + h * 0.13, w * 0.34, h * 0.075, clock(), WHITE, false, BOLD)
	caption(pen, root, rgb(210, 120, 24), forecast)
	local function step(t: number)
		for i, c in clouds do
			put(pen, c.f, (c.x + t * (7 + i * 4)) % (w + 130) - 125, c.y)
		end
		local now = clock()
		if time.Text ~= now then
			time.Text = now
		end
	end
	step(0)
	return step, if night then rgb(120, 130, 230) else rgb(160, 200, 255)
end

-- ------------------------------------------------------------------ made-up products

type Ad = {
	name: string,
	line: string,
	top: Color3,
	bottom: Color3,
	panel: Color3,
	glow: Color3,
	draw: (Pen, Frame, number, number) -> Step?,
}

local function can(
	pen: Pen,
	art: Frame,
	cx: number,
	cy: number,
	s: number,
	body: Color3,
	band: Color3,
	words: string
): Frame
	local c = rect(pen, art, cx - 40 * s, cy - 74 * s, 80 * s, 148 * s, INK)
	c.BackgroundTransparency = 1
	rect(pen, c, 6 * s, 0, 68 * s, 148 * s, rgb(168, 174, 186), 12 * s)
	rect(pen, c, 0, 10 * s, 80 * s, 128 * s, body, 8 * s)
	rect(pen, c, 0, 50 * s, 80 * s, 44 * s, band)
	write(pen, c, 5 * s, 56 * s, 70 * s, 32 * s, words, WHITE)
	local shine = rect(pen, c, 9 * s, 14 * s, 9 * s, 120 * s, WHITE, 4)
	shine.BackgroundTransparency = 0.55
	return c
end

local ADS: { Ad } = {
	{
		name = "Stud Cola",
		line = "Now with four studs per sip.",
		top = rgb(238, 170, 70),
		bottom = rgb(196, 58, 40),
		panel = rgb(176, 20, 34),
		glow = rgb(255, 70, 80),
		draw = function(pen, art, w, h)
			local bubbles = {}
			for i = 1, 9 do
				local b = dot(pen, art, 0, 0, 4 + i % 4 * 2, 4 + i % 4 * 2, rgb(240, 150, 150))
				b.BackgroundTransparency = 0.4
				bubbles[i] = b
			end
			local s = h / 190
			local c = can(pen, art, w * 0.5, h * 0.5, s, rgb(206, 30, 44), rgb(120, 10, 26), "STUD")
			local function step(t: number)
				for i, b in bubbles do
					put(
						pen,
						b,
						w * ((i * 0.37) % 1) + math.sin(t + i) * 6,
						h - ((t * (24 + i * 3) + i * 41) % (h + 20))
					)
				end
				c.Rotation = math.sin(t * 1.1) * 7
			end
			step(0)
			return step
		end,
	},
	{
		name = "Double Jump Energy",
		line = "Warning: ceilings.",
		top = rgb(18, 70, 40),
		bottom = rgb(8, 24, 26),
		panel = rgb(12, 48, 36),
		glow = rgb(120, 255, 90),
		draw = function(pen, art, w, h)
			local s = h / 230
			local pad = dot(pen, art, w * 0.5, h - 18, 60, 9, rgb(120, 220, 80))
			local c = can(pen, art, w * 0.5, h * 0.56, s, rgb(30, 34, 40), rgb(96, 190, 50), "JUMP X2")
			local function step(t: number)
				local up = math.abs(math.sin(t * 2.2))
				put(pen, c, w * 0.5 - 40 * s, h * 0.56 - 74 * s - up * h * 0.13)
				pad.BackgroundTransparency = 0.2 + up * 0.5
			end
			step(0.7)
			return step
		end,
	},
	{
		name = "Mega Burger 3000",
		line = "Taller than most buildings here.",
		top = rgb(230, 150, 30),
		bottom = rgb(190, 84, 20),
		panel = rgb(214, 140, 28),
		glow = rgb(255, 190, 80),
		draw = function(pen, art, w, h)
			local s = h / 236
			local layers = {}
			local function layer(y: number, bw: number, bh: number, color: Color3, r: number): Frame
				local f = rect(pen, art, w * 0.5 - bw / 2 * s, y * s, bw * s, bh * s, color, r * s)
				table.insert(layers, { f = f, x = w * 0.5 - bw / 2 * s, y = y * s })
				return f
			end
			layer(190, 150, 30, rgb(196, 122, 50), 12)
			for i = 0, 1 do
				layer(168 - i * 44, 160, 24, rgb(92, 46, 26), 10)
				layer(158 - i * 44, 168, 12, rgb(246, 200, 60), 3)
				layer(148 - i * 44, 172, 12, if i == 0 then rgb(196, 44, 34) else rgb(92, 164, 52), 6)
			end
			local bun = layer(48, 156, 56, rgb(208, 134, 56), 28)
			for i = 0, 4 do
				rect(pen, bun, (26 + i * 24) * s, (10 + i % 2 * 12) * s, 9 * s, 5 * s, rgb(246, 226, 176), 3)
			end
			return function(t)
				local open = math.max(0, math.sin(t * 1.2)) * 6 * s
				for i, l in layers do
					put(pen, l.f, l.x, l.y - open * (i - 1) * 0.55)
				end
			end
		end,
	},
	{
		name = "Velo Tires",
		line = "Round since day one.",
		top = rgb(44, 46, 56),
		bottom = rgb(20, 20, 26),
		panel = rgb(30, 30, 38),
		glow = rgb(255, 150, 60),
		draw = function(pen, art, w, h)
			local r = h * 0.4
			rect(pen, art, 0, h * 0.5 + r, w, h * 0.1, rgb(70, 72, 82))
			local lines = {}
			for i = 0, 5 do
				lines[i] = rect(pen, art, 0, h * 0.5 + r + 9, 40, 5, rgb(255, 140, 40))
			end
			dot(pen, art, w * 0.5, h * 0.5, r, r, rgb(12, 12, 14))
			local rim = dot(pen, art, w * 0.5, h * 0.5, r * 0.66, r * 0.66, rgb(150, 156, 170))
			for i = 0, 2 do
				local spoke = rect(pen, rim, r * 0.66 - 8, 4, 16, r * 1.32 - 8, rgb(60, 64, 76), 4)
				spoke.Rotation = i * 60
			end
			dot(pen, rim, r * 0.66, r * 0.66, r * 0.15, r * 0.15, rgb(255, 140, 40))
			local function step(t: number)
				rim.Rotation = (t * 150) % 360
				for i, l in lines do
					put(pen, l, (i * 90 - t * 150) % (6 * 90) - 60, h * 0.5 + r + 9)
				end
			end
			step(0)
			return step
		end,
	},
	{
		name = "Respawn Insurance",
		line = "Crash again. We dare you.",
		top = rgb(20, 96, 120),
		bottom = rgb(10, 40, 70),
		panel = rgb(14, 66, 92),
		glow = rgb(90, 210, 255),
		draw = function(pen, art, w, h)
			local cy = h * 0.52
			local pad = dot(pen, art, w * 0.5, h * 0.86, 90, 14, rgb(80, 210, 240))
			local car = rect(pen, art, w * 0.5 - 75, cy - 30, 150, 80, INK)
			car.BackgroundTransparency = 1
			rect(pen, car, 36, 0, 74, 40, rgb(150, 210, 230), 16)
			rect(pen, car, 4, 26, 142, 34, rgb(240, 170, 40), 14)
			dot(pen, car, 36, 62, 17, 17, INK)
			dot(pen, car, 114, 62, 17, 17, INK)
			dot(pen, car, 36, 62, 8, 8, rgb(180, 186, 196))
			dot(pen, car, 114, 62, 8, 8, rgb(180, 186, 196))
			local count = write(pen, art, w * 0.5 - 40, 14, 80, h * 0.12, "5", WHITE)
			return function(t)
				local left = 5 - math.floor(t % 6)
				local words = if left <= 0 then "GO" else tostring(left)
				if count.Text ~= words then
					count.Text = words
				end
				local rise = math.clamp((t % 6) - 4.6, 0, 0.6) / 0.6
				put(pen, car, w * 0.5 - 75, cy - 30 - math.sin(rise * math.pi) * 24)
				pad.BackgroundTransparency = 0.3 + 0.3 * math.sin(t * 3)
			end
		end,
	},
	{
		name = "Duck GPS",
		line = '"Turn left. Quack."',
		top = rgb(60, 150, 200),
		bottom = rgb(30, 90, 150),
		panel = rgb(28, 96, 156),
		glow = rgb(120, 200, 255),
		draw = function(pen, art, w, h)
			rect(pen, art, 0, h * 0.78, w, h * 0.22, rgb(34, 36, 46))
			local s = h / 236
			local duck = rect(pen, art, w * 0.36 - 60 * s, h * 0.78 - 116 * s, 130 * s, 120 * s, INK)
			duck.BackgroundTransparency = 1
			dot(pen, duck, 56 * s, 84 * s, 54 * s, 34 * s, rgb(246, 200, 40))
			dot(pen, duck, 84 * s, 38 * s, 32 * s, 32 * s, rgb(250, 210, 56))
			dot(pen, duck, 44 * s, 82 * s, 26 * s, 15 * s, rgb(222, 170, 24))
			rect(pen, duck, 108 * s, 36 * s, 26 * s, 12 * s, rgb(236, 120, 30), 6 * s)
			dot(pen, duck, 92 * s, 30 * s, 5 * s, 7 * s, INK)
			local bubble = rect(pen, art, w * 0.62, h * 0.12, w * 0.34, h * 0.3, WHITE, 12)
			local words = write(pen, bubble, 8, 8, w * 0.34 - 16, h * 0.3 - 16, "QUACK", rgb(28, 60, 110))
			local SAY = { "QUACK", "TURN LEFT", "QUACK", "TOO FAST", "BREAD?" }
			return function(t)
				duck.Rotation = math.sin(t * 2.4) * 6
				local say = SAY[math.floor(t / 2) % #SAY + 1]
				if words.Text ~= say then
					words.Text = say
				end
			end
		end,
	},
	{
		name = "Blockphone 12",
		line = "More corners than ever.",
		top = rgb(56, 30, 110),
		bottom = rgb(20, 14, 50),
		panel = rgb(34, 22, 78),
		glow = rgb(170, 120, 255),
		draw = function(pen, art, w, h)
			local ph = h * 0.86
			local pw = ph * 0.56
			local phone = rect(pen, art, w * 0.5 - pw / 2, h * 0.07, pw, ph, rgb(12, 12, 16), 10)
			local screen = rect(pen, phone, 6, 8, pw - 12, ph - 16, WHITE, 6)
			fade(screen, rgb(236, 90, 150), rgb(70, 90, 230))
			local apps = {}
			local size = (pw - 12) / 4.2
			for i = 0, 8 do
				apps[i] = rect(
					pen,
					screen,
					8 + (i % 3) * size * 1.28,
					ph * 0.3 + math.floor(i / 3) * size * 1.28,
					size,
					size,
					choose(
						{ rgb(255, 200, 70), rgb(80, 210, 130), rgb(90, 180, 255), rgb(240, 240, 246) },
						i * 3 + pen.seed
					),
					5
				)
			end
			local time = write(pen, screen, 6, 10, pw - 24, ph * 0.16, clock(), WHITE)
			return function(t)
				local hot = math.floor(t * 2) % 9
				for i, a in apps do
					a.BackgroundTransparency = if i == hot then 0 else 0.35
				end
				local now = clock()
				if time.Text ~= now then
					time.Text = now
				end
			end
		end,
	},
	{
		name = "Lag-B-Gone",
		line = "Sprays lag away. Probably.",
		top = rgb(230, 224, 210),
		bottom = rgb(150, 190, 210),
		panel = rgb(206, 204, 196),
		glow = rgb(210, 230, 255),
		draw = function(pen, art, w, h)
			local s = h / 236
			local x = w * 0.3
			rect(pen, art, x - 12 * s, 52 * s, 24 * s, 40 * s, rgb(210, 214, 222))
			rect(pen, art, x - 26 * s, 26 * s, 72 * s, 30 * s, rgb(220, 60, 50), 8 * s)
			rect(pen, art, x + 44 * s, 33 * s, 12 * s, 14 * s, rgb(40, 44, 56), 2)
			rect(pen, art, x + 14 * s, 54 * s, 9 * s, 26 * s, rgb(220, 60, 50), 3)
			local bottle = rect(pen, art, x - 44 * s, 84 * s, 88 * s, 136 * s, rgb(40, 110, 200), 18 * s)
			rect(pen, bottle, 0, 36 * s, 88 * s, 56 * s, WHITE)
			write(pen, bottle, 6 * s, 42 * s, 76 * s, 44 * s, "NO LAG", rgb(220, 60, 50))
			local mist = {}
			for i = 1, 10 do
				mist[i] = dot(pen, art, 0, 0, 5 + i % 3 * 3, 5 + i % 3 * 3, rgb(90, 160, 230))
			end
			local function step(t: number)
				for i, m in mist do
					local p = (t * 0.8 + i / 10) % 1
					put(pen, m, x + 58 * s + p * w * 0.5, 38 * s + (i % 5 - 2) * p * 26)
					m.BackgroundTransparency = 0.15 + p * 0.85
				end
			end
			step(0)
			return step
		end,
	},
}

local function advert(pen: Pen, root: Instance, pick: number): (Step?, Color3)
	local ad = choose(ADS, pick)
	rect(pen, root, 0, 0, pen.W, H, ad.panel)
	local art, w, h = stage(pen, root)
	fade(art, ad.top, ad.bottom)
	local step = ad.draw(pen, art, w, h)
	caption(pen, root, ad.glow, `{ad.name}. {ad.line}`)
	return step, ad.glow
end

-- What is on, in order; each screen starts at its own place in the list.
local PROGRAM: { Show } =
	{ news, advert, chase, advert, alien, advert, weather, news, advert, wanted, advert, chase, alien, advert }

-- ------------------------------------------------------------------ screens

type Screen = {
	part: BasePart,
	face: Enum.NormalId,
	normal: Vector3,
	ratio: number,
	phase: number,
	gui: SurfaceGui?,
	root: Frame?,
	slot: number,
	step: Step?,
	glow: Color3,
	started: number,
	d: number,
	rank: number,
	moving: boolean,
}
local screens: { [BasePart]: Screen } = {}

local function hideOld(child: Instance)
	if child:IsA("SurfaceGui") and child.Name ~= "CityShow" then
		task.defer(child.Destroy, child) -- CitySigns forgets a screen whose gui is gone
	end
end

local function addScreen(part: BasePart, outward: Vector3?, phase: number)
	if screens[part] then
		return
	end
	local size = part.Size
	local face, best = Enum.NormalId.Front, -math.huge
	if outward then
		for _, normal in Enum.NormalId:GetEnumItems() do
			local axis = Vector3.FromNormalId(normal)
			local score = part.CFrame:VectorToWorldSpace(axis):Dot(outward) / math.max(math.abs(size:Dot(axis)), 0.01)
			if score > best then
				best, face = score, normal
			end
		end
	end
	local sideways = face == Enum.NormalId.Left or face == Enum.NormalId.Right
	screens[part] = {
		part = part,
		face = face,
		normal = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(face)),
		ratio = (if sideways then size.Z else size.X) / size.Y,
		phase = phase,
		slot = -1,
		glow = rgb(90, 120, 200),
		started = 0,
		d = math.huge,
		rank = 0,
		moving = false,
	}
	part.Color = rgb(36, 42, 74) -- until its first show
	for _, child in part:GetChildren() do
		hideOld(child)
	end
	part.ChildAdded:Connect(function(child)
		hideOld(child)
	end)
end

local function clear(screen: Screen)
	if screen.gui then
		screen.gui:Destroy()
	end
	screen.gui, screen.root, screen.step, screen.slot = nil, nil, nil, -1
end

local function slotNow(screen: Screen, now: number): number
	return math.floor(now / SHOW_SECONDS + (screen.phase * 37 % 97) / 97)
end

local function draw(screen: Screen, now: number)
	local slot = slotNow(screen, now)
	local gui = screen.gui
	local tall = math.min(520, 1000 / screen.ratio) -- pixels
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Name = "CityShow"
		gui.Face = screen.face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(tall * screen.ratio, tall)
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.ClipsDescendants = true
		gui.LightInfluence = 0
		gui.Brightness = 1.25 -- brighter smears to white in the night bloom
		gui.MaxDistance = DRAW_REACH + 100
		gui.Active = false
		gui.Parent = screen.part
		screen.gui = gui
	end
	local pen: Pen = {
		k = tall / H,
		W = H * screen.ratio,
		wide = screen.ratio > 2,
		seed = (screen.phase * 7 + slot * 13) % 9973,
	}
	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	-- 5 and 3 so that buildings next to each other are on different shows and different products
	local show = PROGRAM[(slot + screen.phase * 5) % #PROGRAM + 1]
	local step, glow = show(pen, root, slot + screen.phase * 3)
	local old = screen.root
	root.Parent = gui
	if old then
		if screen.moving then
			-- the new show pushes the old one up
			local push = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
			root.Position = UDim2.fromScale(0, 1)
			TweenService:Create(root, push, { Position = UDim2.new() }):Play()
			TweenService:Create(old, push, { Position = UDim2.fromScale(0, -1) }):Play()
			task.delay(0.75, old.Destroy, old)
		else
			old:Destroy()
		end
	end
	screen.root, screen.step, screen.slot, screen.glow, screen.started = root, step, slot, glow, now
	screen.part.Color = glow:Lerp(INK, 0.5) -- what is left when it is too far to draw
	screen.part.Material = Enum.Material.Neon
end

-- ------------------------------------------------------------------ finding them (they stream in and out)

local function phaseAt(p: Vector3): number
	return math.abs(math.round(p.X / 60.5) + math.round(p.Z / 70) * 3) -- one step per building lot
end

local PANELS = { ScreenFront = 0, ScreenLeft = 5, ScreenRight = 9 }
local function addPanel(part: Instance)
	local shift = PANELS[part.Name]
	local tower = shift and part:IsA("BasePart") and part:FindFirstAncestorOfClass("Model")
	if tower then
		local centre = tower:GetPivot().Position
		local p = part :: BasePart
		addScreen(p, (p.Position - centre) * Vector3.new(1, 0, 1), phaseAt(centre) + shift)
	end
end

local function addBillboard(model: Instance)
	local face = model:FindFirstChild("ScreenFace", true)
	while not face and model:IsDescendantOf(workspace) do
		task.wait(1) -- still streaming in
		face = model:FindFirstChild("ScreenFace", true)
	end
	if face and face:IsA("BasePart") then
		addScreen(face, nil, phaseAt(face.Position))
	end
end

CollectionService:GetInstanceAddedSignal("Billboard"):Connect(addBillboard)
for _, model in CollectionService:GetTagged("Billboard") do
	task.spawn(addBillboard, model)
end

local buildings = workspace:WaitForChild("Nafis"):WaitForChild("City"):WaitForChild("Buildings")
buildings.DescendantAdded:Connect(addPanel)
for _, d in buildings:GetDescendants() do
	addPanel(d)
end

-- ------------------------------------------------------------------ the loop

local moving: { Screen } = {}
local wants: { Screen } = {}
local function survey(now: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local low = Quality.Get().low
	local reach = if low then DRAW_REACH_LOW else DRAW_REACH
	local moveReach = if low then MOVE_REACH_LOW else MOVE_REACH
	local at, look = camera.CFrame.Position, camera.CFrame.LookVector
	table.clear(moving)
	table.clear(wants)
	for part, screen in screens do
		if not part:IsDescendantOf(workspace) then
			clear(screen)
			screens[part] = nil
			continue
		end
		local old = part:FindFirstChildWhichIsA("SurfaceGui")
		if old and old.Name ~= "CityShow" then
			old:Destroy()
		end
		local to = part.Position - at
		local d = to.Magnitude
		screen.d = d
		local facing = to:Dot(screen.normal) < 0
		screen.moving = false
		if d > reach * 1.1 or (screen.gui and not facing and d > 200) then
			if screen.gui then
				clear(screen)
			end
		elseif facing and d < reach then
			local seen = to:Dot(look) > d * 0.3 or d < 60
			if seen and d < moveReach then
				table.insert(moving, screen)
			end
			screen.rank = if seen then d else d + 300
			table.insert(wants, screen)
		end
	end
	table.sort(wants, function(a, b)
		return a.rank < b.rank
	end)
	local shown = if low then SHOWN_LOW else SHOWN
	local late: Screen?
	for i, screen in wants do
		if i > shown + 4 then
			if screen.gui then
				clear(screen)
			end
		elseif i <= shown and not late and screen.slot ~= slotNow(screen, now) then
			late = screen
		end
	end
	table.sort(moving, function(a, b)
		return a.d < b.d
	end)
	for i = #moving, (if low then MOVING_LOW else MOVING) + 1, -1 do
		moving[i] = nil
	end
	for _, screen in moving do
		screen.moving = true
		-- the light that CityGlow casts from a near screen takes the show's colour
		local spill = screen.part:FindFirstChild("CitySpill")
		if spill and spill:IsA("SurfaceLight") and spill.Color ~= screen.glow then
			spill.Color = screen.glow
		end
	end
	if late then
		draw(late, now)
	end
end

local nextSurvey = 0
while true do
	local now = workspace:GetServerTimeNow()
	if now >= nextSurvey then
		nextSurvey = now + 0.12
		survey(now)
	end
	for _, screen in moving do
		if screen.step then
			screen.step(now - screen.started)
		end
	end
	task.wait(if Quality.Get().low then STEP_LOW else STEP)
end
