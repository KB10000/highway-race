--!strict
-- The opening film: twenty-five seconds of a chase already lost and still being won (Nafis,
-- 2026-12-23; it was forty. The times below are still the long film's; `film:Cut` leaves parts out).
-- Everything on the
-- road is a function of story time `w`, so every take is the same and every cut lands on the score:
--    0  dark, a city, wind          5.5  the flyby        10  the beast, piece by piece
--   17  two trucks and a gap        20   time stops       24  the drop
--   36  nitro, and one unbroken move into the player's own camera at 40.3, where time stands still.
-- Film.Run(ctx) returns when the picture is standing still behind the car, ready for the first key.
local Cinema = script.Parent.Parent:WaitForChild("Cinema")
local Timeline = require(Cinema:WaitForChild("Timeline")) :: any

local Skyline = require(script.Parent:WaitForChild("Skyline")) :: any

local Film = {}

local V = 195 -- studs/s, about 122 mph
local NITRO_T, LENGTH = 36.25, 40.4
local DRIVE_SUN, DRIVE_AMB = 15, 1.6 -- moon and shadows once the player drives
local SPEED = { { 0, 1 }, { 19.9, 1 }, { 20.25, 0.075 }, { 23.75, 0.075 }, { 24, 1 }, { 38.9, 1 }, { 40.35, 0 } }

function Film.Run(ctx: any): any
	local world, car, screen, score, lens = ctx.world, ctx.car, ctx.screen, ctx.score, ctx.lens
	local film = Timeline.new(SPEED)
	ctx.filmReady(film) -- so the skip button can reach it
	-- 25.4 s are left. The music is cut at the same four places (audio-lab/prologue/v2_25s), whole
	-- beats each time, so every hit still lands.
	film:Cut(2.9, 3.9) -- less city
	film:Cut(7, 10) -- the pursuit from above
	film:Cut(13, 17) -- exhaust, cockpit, mirror
	film:Cut(28.4, 35.4) -- sign bridge, tunnel, police dash
	local W = function(t: number): number
		return film:Story(t)
	end
	local nitroW = W(NITRO_T)

	---------------------------------------------------------------- where everything is
	local function zedS(w: number): number
		local n = math.max(w - nitroW, 0)
		return V * w + 11 * n * n
	end
	local function zedV(w: number): number
		return V + 22 * math.max(w - nitroW, 0)
	end
	local gapW = W(21.95)
	local LINE = {
		{ 0, 4 }, { 6.4, 4 }, { 7.6, -7 }, { 12.1, -7 }, { 13.3, 7 }, { 15.2, 7 }, { 16.6, 0 }, { gapW + 0.35, 0 }, { gapW + 1.1, -7 },
		{ gapW + 2, -7 }, { gapW + 2.8, 7 }, { gapW + 3.8, 7 }, { gapW + 4.6, -7 }, { gapW + 6.6, -7 }, { gapW + 7.6, 0 }, { gapW + 9.2, 0 },
		{ gapW + 10.2, 7 }, { gapW + 11.4, 7 }, { gapW + 12.4, -7 }, { 60, -7 },
	}
	local function zedX(w: number): number
		return Timeline.Track(LINE, w)
	end
	-- Traffic: { story time we pass it, x, kind, mph }.
	local PASS = {
		{ 8.5, 7, "Sedan", 58 }, { 9.7, 21, "SUV", 56 }, { 11.3, 7, "Hatchback", 60 }, { 12.95, -7.6, "SUV", 57 }, { 14.1, -7, "Sedan", 60 }, { 14.9, -21, "BoxTruck", 54 },
		{ gapW, -9.1, "BoxTruck", 60 }, { gapW, 9.1, "BoxTruck", 60 },
		{ gapW + 1.6, 7, "Sedan", 57 }, { gapW + 2.5, -21, "SUV", 55 }, { gapW + 3.3, -7, "Hatchback", 58 }, { gapW + 3.6, 21, "Sedan", 56 },
		{ gapW + 5.2, 7, "SUV", 58 }, { gapW + 6.1, -21, "Sedan", 55 }, { gapW + 8.3, 14.5, "Sedan", 58 }, { gapW + 9, -15, "SUV", 57 },
		{ gapW + 10.9, -7, "Sedan", 58 }, { gapW + 11.7, 21, "CityBus", 50 }, { gapW + 13.2, 21, "SUV", 56 }, { gapW + 14.1, -21, "Sedan", 55 },
		{ gapW + 17.6, 7, "Sedan", 56 }, { gapW + 18.6, -21, "SUV", 55 },
	}
	local skyline = Skyline.Build(world, 0, 6400)
	ctx.skyline = skyline
	if ctx.short then
		local backdrop = Skyline.Backdrop(world.folder, world:Dir(0))
		local link = game:GetService("RunService").PreRender:Connect(function()
			if ctx.where.s > world.marks.exit then
				backdrop:Destroy() -- (off the beltway the real city is close)
				return
			end
			local camera = workspace.CurrentCamera
			if camera then
				backdrop:Move(camera.CFrame.Position, world:At(ctx.where.s, 0, 0).Position.Y)
			end
		end)
		ctx.undo(function()
			link:Disconnect()
			backdrop:Destroy()
		end)
	end
	local traffic = {}
	for _, p in PASS do
		local v = p[4] * ctx.studs
		traffic[#traffic + 1] = { w = p[1], x = p[2], kind = p[3], v = v, at = zedS(p[1]) - v * p[1], car = nil :: any }
	end
	-- Police: how far behind the leader is, and a place in the pack for each.
	local GAP = { { 0, 64 }, { 2.9, 58 }, { 3.7, 165 }, { 6, 165 }, { 9.5, 92 }, { 14, 52 }, { 18, 36 }, { gapW, 31 }, { gapW + 0.7, 62 }, { gapW + 3, 44 }, { gapW + 7, 38 }, { gapW + 11, 30 }, { gapW + 13.8, 34 }, { gapW + 15.2, 78 } }
	local SLOT = { { 0, 9 }, { 11, -9 }, { 34, 3 }, { 47, -13 } }
	local wide = { { 0, 0.3 }, { 2.9, 0.42 }, { 3.7, 0 }, { 15.5, 0 }, { 17, 1 }, { gapW + 0.4, 1 }, { gapW + 1.6, 0 } } -- the trucks fill the middle: police go round
	local function copBase(i: number, w: number): (number, number)
		local s = zedS(w) - Timeline.Track(GAP, w) - SLOT[i][1] - 3 * math.sin(w * 1.3 + i)
		local x = zedX(w - 0.3 - i * 0.08) * 0.75 + SLOT[i][2] + 1.5 * math.sin(w * 0.9 + i * 2)
		return s, x + ((if i % 2 == 1 then 22.5 else -22.5) - x) * Timeline.Track(wide, w)
	end
	-- Each officer decides early which side to pass each car on, and sticks to it.
	local meets: { { { w: number, side: number } } } = {}
	for i = 1, 4 do
		meets[i] = {}
		for k, c in traffic do
			local w = c.w
			while w < 45 and copBase(i, w) < c.at + c.v * w do
				w += 0.02
			end
			local _, x = copBase(i, w)
			local side = if x >= c.x then 1 else -1
			if math.abs(c.x + side * 8.2) > 31 then
				side = -side
			end
			meets[i][k] = { w = w, side = side }
		end
	end
	local function copAt(i: number, w: number): (number, number)
		local s, x = copBase(i, w)
		for k, c in traffic do
			local meet = meets[i][k]
			local near = math.exp(-(((w - meet.w) / 0.62) ^ 2))
			if near > 0.004 then
				local need = c.x + meet.side * 8.4
				if (need - x) * meet.side > 0 then
					x += (need - x) * math.min(near * 1.35, 1)
				end
			end
		end
		return s, math.clamp(x, -31, 31)
	end
	local function turn(f: (number) -> number, w: number, v: number): number
		return -math.atan2(f(w + 0.05) - f(w - 0.05), v * 0.1)
	end

	---------------------------------------------------------------- the set
	local bridge = zedS(W(26.75))
	local cops = ctx.cops
	while #cops < 4 do
		local c = world:Add("Police", -400, 0, 0)
		if not c then
			break
		end
		table.insert(cops, c)
	end
	world.film = true

	---------------------------------------------------------------- the car: revs that shift on the beat
	local SHIFTS = { 10, 11.5, 13, 16, 24.5, 26, 29.25, 34.4, 37.6 }
	local function revs(t: number): (number, number)
		local last, gear = 4.5, 3
		for _, at in SHIFTS do
			if t >= at then
				last, gear = at, gear + 1
			end
		end
		gear = 3 + (gear - 3) % 4
		return math.min(0.66 + (t - last) * 0.125, 0.985), gear
	end
	local now = 0
	ctx.hook.drive = function(_dt: number)
		local w = W(now)
		local v = zedV(w)
		local rpm, gear = revs(now)
		ctx.hook.dial = v / ctx.studs -- time slows down, the car does not
		return {
			cf = world:At(zedS(w), zedX(w), ctx.height) * CFrame.Angles(0, turn(zedX, w, v), 0),
			velocity = world:Dir(zedS(w)) * v * math.max(film:Speed(now), 0.02),
			rpm = rpm, gear = gear, throttle = 1,
		}
	end
	ctx.hook.frozen = false

	local P = function(s: number, x: number, y: number): Vector3
		return world:At(s, x, y).Position
	end
	local Z = function(w: number, ahead: number, x: number, y: number): Vector3 -- a place beside the Zed
		return P(zedS(w) + ahead, zedX(w) + x, y)
	end
	local cabin = ctx.cabin -- a place inside the car, from the model's own layout

	---------------------------------------------------------------- shots
	local flyS = zedS(5.5)
	-- Before it arrives: mist lying on the road, their colours pulsing in it far down the lane, and
	-- grit on the asphalt that starts to jump.
	local omen = Instance.new("Model")
	omen.Name, omen.Parent = "FilmOmen", world.folder
	local function holder(at: Vector3): Part
		local h = Instance.new("Part")
		h.Size, h.Transparency, h.Anchored, h.CanCollide, h.CanTouch, h.CanQuery, h.CastShadow = Vector3.new(60, 1, 60), 1, true, false, false, false, false
		h.Position, h.Parent = at, omen
		return h
	end
	local function haze(h: Part, size: number, alpha: number, life: number, glow: number): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.LightEmission, e.LightInfluence = "rbxasset://textures/particles/smoke_main.dds", glow, 0
		e.Size, e.Lifetime, e.Speed = NumberSequence.new(size, size * 1.4), NumberRange.new(life), NumberRange.new(0)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, alpha), NumberSequenceKeypoint.new(0.6, alpha), NumberSequenceKeypoint.new(1, 1) })
		e.Rotation, e.RotSpeed, e.Rate, e.Enabled, e.Parent = NumberRange.new(0, 360), NumberRange.new(-6, 6), 0, false, h
		return e
	end
	local mist = {}
	for i = 1, if ctx.short then 3 else 6 do
		local h = holder(P(flyS - 40 - i * 62, (i % 3 - 1) * 26, 5))
		mist[i] = haze(h, 40, 0.8, 7, 0.25)
		mist[i].Color = ColorSequence.new(Color3.fromRGB(96, 112, 150))
	end
	local pulse = haze(holder(P(flyS - 420, 0, 10)), 120, 0.35, 0.5, 1)
	local chase = haze(holder(P(0, 0, 5)), 46, 0.45, 0.42, 1)
	local grit = {}
	for i = 1, 16 do
		local g = Instance.new("Part")
		g.Size = Vector3.one * (0.016 + (i % 5) * 0.007)
		g.Color, g.Material, g.Anchored, g.CanCollide, g.CanTouch, g.CanQuery, g.CastShadow = Color3.fromRGB(92, 92, 98), Enum.Material.Slate, true, false, false, false, false
		g.Parent = omen
		grit[i] = { part = g, s = flyS - 1.3 - (i * 0.77) % 4.6, x = -0.7 + ((i * 1.37) % 4.4 - 2.2), k = 13 + (i * 5.3) % 9 }
	end
	local lastPulse = -1
	local function dread(t: number)
		local close = math.clamp((t - 3.9) / 1.6, 0, 1)
		for i, g in grit do
			local high = math.abs(math.sin(t * g.k + i)) * 0.13 * close ^ 2.4
			g.part.CFrame = CFrame.new(P(g.s, g.x, 0.01 + high)) * CFrame.Angles(t * g.k * close, i, 0)
		end
		local beat = math.floor(t * (if ctx.steady then 1.2 else 3.4))
		if beat ~= lastPulse and t < 5.35 and pulse.Parent then -- (gone in the frame somebody skips)
			lastPulse = beat
			pulse.Color = ColorSequence.new(if beat % 2 == 0 then Color3.fromRGB(255, 26, 34) else Color3.fromRGB(30, 70, 255))
			pulse.Parent.Position = P(zedS(W(t)) - 175, 0, 8)
			pulse:Emit(2)
		end
	end
	film:Cue(6.9, function()
		omen:Destroy()
	end, true)
	-- The city. High, slow, a lit road running into it.
	-- (Round 1 with NafisGPT: three dark seconds without a subject. Now the chase is in it from the first
	-- light: one pair of headlamps, and red and blue running after it.)
	film:Shot(0, function(u, t, w)
		skyline:Stream(t)
		local k = u * u * (3 - 2 * u)
		local s = zedS(w)
		local beat = math.floor(t * (if ctx.steady then 1.2 else 3.4))
		if beat ~= lastPulse then -- their light runs over the road between them
			lastPulse = beat
			chase.Color = ColorSequence.new(if beat % 2 == 0 then Color3.fromRGB(255, 26, 34) else Color3.fromRGB(30, 70, 255))
			chase.Parent.Position = P(s - 40, 3, 3)
			chase:Emit(2)
		end
		return { eye = P(s - 172 + 38 * k, -20 + 17 * k, 32 - 18 * k), look = P(s - 26 + 26 * k, 4, 3), fov = 46 - 12 * k, shake = 0.25, light = 0 }
	end)
	-- Inches off the asphalt.
	film:Shot(3.9, function(_u, t, w)
		local s = zedS(w)
		local past = math.clamp((t - 5.5) / 0.32, 0, 1)
		local behind = P(math.max(s, flyS - 420), 2.2, 2.6)
		local after = P(s, zedX(w), 2.2)
		dread(t)
		return { eye = P(flyS, -0.7, 0.55), light = 1.5, look = behind:Lerp(after, past), fov = 44 - 6 * math.clamp((t - 3.9) / 1.6, 0, 1) + 16 * past, shake = 0.06, roll = 3 * past }
	end)
	-- Up and over the whole pursuit.
	film:Shot(7, function(u, _t, w)
		local eye = Timeline.Path({ { 0, Z(w, -110, 74, 70) }, { 0.5, Z(w, -78, 22, 52) }, { 1, Z(w, -52, -34, 30) } }, u)
		return { eye = eye, look = Z(w, 40 + 60 * u, 0, 2), fov = 58, shake = 0.35, roll = -5 * (1 - u) }
	end)
	-- The beast.
	film:Shot(10, function(u, _t, w)
		-- Low off its front corner, backing away in front of it, all of them in the picture behind. (Who is
		-- driving comes from inside, a moment later: from out here a hat or a mirror hides any face.)
		return { eye = Z(w, 19 - 3.5 * u, 8.6 - 2.2 * u, 1.35 + 0.5 * u), look = Z(w, -9, -1.5 + 1.5 * u, 2.7), fov = 40 - 5 * u, shake = 0.3, roll = -2.5 * (1 - u), blur = 0.15, focus = 17 }
	end)
	if ctx.rigged then
		film:Shot(11.45, function(u) -- the hand, the gear
			return { eye = cabin(1.25 - 0.1 * u, 3.7, 0.35), look = cabin(-0.3, 2.8, -0.1), fov = 56, shake = 0.06, amb = 2.4 }
		end, { inside = true, face = true })
		film:Shot(11.95, function(u) -- what the eyes went to: the mirror is full of them
			return { eye = cabin(-0.75, 4.42, 0.85 - 0.12 * u), look = cabin(-0.05, 4.56, -0.4), fov = 34 - 6 * u, shake = 0.04 }
		end, { inside = true })
	else -- a car without a working mirror: past its nose, straight back at them
		film:Shot(11.45, function(u, _t, w)
			-- (from above: the lanes either side of it are full)
			return { eye = Z(w, 15 - 2 * u, -3, 8.8 - u), look = Z(w, -46, 1, 1.5), fov = 46 - 8 * u, shake = 0.3 }
		end)
	end
	film:Shot(13, function(u, _t, w)
		return { eye = Z(w, -15 + u, 4.6, 1.3), look = Z(w, -7, 0.6, 1.6), fov = 46, shake = 0.35, blur = 0.35, focus = 9 }
	end)
	film:Shot(14, function(u)
		return { eye = cabin(1.2 - 0.3 * u, 4.15, 1.5), look = cabin(-1.55, 3.45, -0.7), fov = 52, shake = 0.05 }
	end, { inside = true })
	film:Shot(14.75, function(u, _t, w)
		return { eye = Z(w, 1.5, -5.4, 4.6 - 0.4 * u), look = Z(w, 40, 14, 1.5), fov = 66, shake = 0.35 }
	end)
	film:Shot(15.75, function(u)
		return { eye = cabin(-0.75, 4.42, 0.85 - 0.1 * u), look = cabin(-0.05, 4.56, -0.4), fov = 38 - 5 * u, shake = 0.03 }
	end, { inside = true })
	-- The gap.
	film:Shot(17, function(u, _t, w)
		return { eye = Z(w, -30, -1, 9.5 - 3 * u), look = Z(w, 230, 0, 5), fov = 30 - 6 * u, shake = 0.3 }
	end)
	-- Their light finds the driver's face; the mirror; the road again.
	film:Shot(17.85, function(u)
		-- (low, through the ring of the wheel: under a fringe or a brim this is where the face is)
		return { eye = ctx.lookIn(-0.96 - 0.04 * u, 3.5, -0.62), look = ctx.atFace(-1.42, 3.78, 0.72), fov = 62 - 5 * u, shake = 0.03, sun = 18, amb = 3.4, hour = 5, tint = 0.6 }
	end, { inside = true, face = true })
	-- Over the shoulder: the gap, and the hands closing on the wheel.
	film:Shot(19.1, function(u)
		return { eye = cabin(0.1 - 0.1 * u, 4.4, 2.2 - 0.3 * u), look = cabin(-0.75, 3.7, -4), fov = 60 - 8 * u, shake = 0.07, amb = 2.6 }
	end, { inside = true, face = true })
	-- Time stops. One long move: from the tail light, along the flank, past the mirror and the steel.
	local function still(_u: number, t: number, w: number): any
		local u = math.clamp((t - 20.1) / 3.9, 0, 1)
		local eye = Timeline.Path({
			{ 0, Z(w, -19, -2.5, 3.6) }, { 0.3, Z(w, -9, -3.6, 5.9) }, { 0.55, Z(w, -0.5, -3.7, 5.7) }, { 0.78, Z(w, 9, -3.2, 5.3) }, { 1, Z(w, 19, -0.6, 2.4) },
		}, u)
		local look = Timeline.Path({ { 0, Z(w, 4, 0, 3) }, { 0.45, Z(w, 5, -3.6, 3.9) }, { 0.75, Z(w, 1, -2, 3) }, { 1, Z(w, 0, 0, 2.6) } }, u)
		return { eye = eye, look = look, fov = 56 - 6 * math.sin(u * math.pi), shake = 0.05, roll = 4 * math.sin(u * math.pi * 2), blur = 0.2, focus = 9 }
	end
	film:Shot(20.1, still)
	-- Inside the second that will not pass: the eyes, steel either side of them.
	-- (The second beat is told by the body, not the eyes, NafisGPT's note: any fringe or brim can hide a
	-- face, nothing hides two hands closing on a wheel with the gap closing beyond it.)
	film:Shot(21.35, function(u)
		return { eye = cabin(0.14 - 0.06 * u, 4.02, 1.02 - 0.1 * u), look = cabin(-1.34, 3.48, -0.95), fov = 60 - 4 * u, shake = 0.012, amb = 2, light = 0 }
	end, { inside = true, face = true })
	film:Shot(22.75, still)
	-- The drop.
	film:Shot(24, function(u, _t, w)
		return { eye = Z(w, 25 + 10 * u, 3 - 5 * u, 1.7), look = Z(w, 0, 0, 2.6), fov = 48 + 10 * u, shake = 0.55 }
	end)
	film:Shot(25, function(u) -- through. One breath, and back to work
		-- (three-quarter from the empty seat: mouth, both shoulders and the wheel, the road rushing by behind)
		return { eye = ctx.over(0.15 - 0.04 * u, 3.82, -0.7), look = ctx.atFace(-1.4, 3.68, 0.3), fov = 46 - 2 * u, shake = 0.07, sun = 18, amb = 3.4, hour = 5, tint = 0.35 }
	end, { inside = true, face = true })
	film:Shot(25.9, function(_u, t, w) -- from the bridge, long lens, then under our feet
		local past = math.clamp((t - 26.45) / 0.5, 0, 1)
		return { eye = P(bridge - 27, 3, 30), look = P(math.min(zedS(w), bridge - 33), zedX(w), 2), fov = 24 + 34 * past, shake = 0.2 }
	end)
	local wallS = zedS(W(27.75))
	film:Shot(26.5, function(_u, t, w) -- bolted to the barrier (before the road under the bridge is empty)
		return { eye = P(wallS, 35.8, 2.7), look = P(zedS(w), zedX(w), 2.2), fov = 21 + 31 * math.clamp((t - 27.1) / 0.6, 0, 1) ^ 2, shake = 0.1 }
	end)
	film:Shot(28.4, function(u, _t, w) -- on the exhaust, looking at them
		return { eye = Z(w, -8.2, 3.9, 1.35), look = Z(w, -42, -1 - 2 * u, 2.6), fov = 70, shake = 0.4 }
	end)
	film:Shot(29.25, function(_u, t, w) -- under the sign bridge
		local past = math.clamp((t - 30.0) / 0.3, 0, 1)
		return { eye = P(5150 - 6, -3, 19.5), look = P(zedS(w), zedX(w), 2):Lerp(P(zedS(w), zedX(w), 1), past), fov = 46 + 14 * past, shake = 0.15 }
	end)
	film:Shot(30.5, function(u, _t, w) -- falling out of the sky into the tunnel
		local eye = Timeline.Path({ { 0, Z(w, -70, 26, 104) }, { 0.6, Z(w, -44, 9, 44) }, { 1, Z(w, -27, 2, 9) } }, u)
		return { eye = eye, look = Z(w, 30 + 30 * u, 0, 3), fov = 62 + 8 * u, shake = 0.4, roll = 7 * (1 - u) }
	end)
	film:Shot(31.4, function(u, _t, w) -- door to door through the tunnel
		return { eye = Z(w, 6 - 13 * u, 17 - 3 * u, 3), look = Z(w, 1 - 4 * u, 0, 2.5), fov = 50, shake = 0.3 }
	end)
	film:Shot(33.5, function(_u, _t, w) -- a police dashboard
		local s, x = copAt(1, w)
		return { eye = P(s + 6.5, x, 5.3), look = P(zedS(w), zedX(w), 2.4), fov = 46, shake = 0.55 }
	end, { dash = true })
	film:Shot(34.4, function(u) -- blue light all through the cabin
		return { eye = cabin(0.95 - 0.25 * u, 4.45, 2.5), look = cabin(-1.2, 3.7, -2.4), fov = 64, shake = 0.07 }
	end, { inside = true })
	if ctx.rigged then
		film:Shot(35.4, function(u)
			-- From the other side of the wheel: the button in the clear, the hand coming in from the right.
			-- Tight on the button: any arm, thin or square, is only an edge of the frame until it strikes.
			return { eye = cabin(-1.86 + 0.06 * u, 3.8 - 0.04 * u, 0.3 - 0.1 * u), look = cabin(-1.12, 3.26, -0.49), fov = 23 - 4 * u, shake = 0.02, amb = 5.5 }
		end, { inside = true, face = true })
	else -- no such button in this car (and its own dash may be in the way): low beside the back wheel as it lights
		film:Shot(35.4, function(u, _t, w)
			return { eye = Z(w, 3 - 2 * u, 9.5 - 0.8 * u, 1.5), look = Z(w, -6.5 - 1.5 * u, 1, 1.9), fov = 48 - 6 * u, shake = 0.3, roll = -2, blur = 0.2, focus = 12 }
		end)
	end
	-- One move, no cuts, all the way into the player's hands.
	film:Shot(36.5, function(u, _t, w)
		local eye = Timeline.Path({
			{ 0, Z(w, -12.5, 2.4, 1.7) }, { 0.22, Z(w, -27, 1.5, 2.6) }, { 0.5, Z(w, -21, -4.5, 4.4) }, { 0.78, Z(w, -21, -2, 6.6) }, { 1, Z(w, -21, 0, 7.5) },
		}, u)
		local look = Timeline.Path({ { 0, Z(w, 10, 0, 2.4) }, { 0.5, Z(w, 20, 1, 2.6) }, { 1, Z(w, 30, 0, 3) } }, u)
		return { eye = eye, look = look, fov = Timeline.Track({ { 0, 70 }, { 0.2, 92 }, { 1, 72 } }, u), shake = 0.45 * (1 - u) + 0.08, light = 0.3 + 0.8 * u }
	end)

	---------------------------------------------------------------- cues
	local calm = ctx.calm
	score:Loop("city", 0.4, 2)
	score:Loop("wind", 0.16, 2)
	film:Cue(0, function()
		score:Play("opening", 1, 0)
		screen:Bars(true, 2.6)
	end)
	film:Cue(0.06, function() -- in the dark: effects load their first time here, not at the flyby
		ctx.warm()
	end)
	film:Cue(0.5, function()
		ctx.air(0.4, 2.2)
		ctx.look(0, { Saturation = -0.22, Contrast = 0.2 })
		for _, e in mist do
			e:Emit(4)
		end
		screen:Black(false, 2.4)
	end)
	film:Cue(1.5, function()
		ctx.say("Dispatch, we've got a vehicle approaching at excessive speed.", "2")
	end)
	film:Cue(0.1, function()
		ctx.lamps = 1 -- headlights first, from the first picture on
	end)
	film:Cue(3.9, function()
		score:Loop("city", 0.12, 0.2)
		score:Loop("wind", 0.4, 0.2)
	end)
	film:Cue(4.2, function()
		for _, e in mist do
			e:Emit(5)
		end
	end)
	film:Cue(5.7, function() -- and it is torn open
		ctx.air(0.22, 0.8, 5)
		ctx.look(0.5, { Saturation = 0.04, Contrast = 0.1 })
	end, true)
	film:Cue(5.38, function()
		score:Hit("whoosh_fast", 1.3, 1.05)
	end)
	film:Cue(5.5, function()
		ctx.lamps = nil
		lens:Kick(2.1)
		ctx.flames(1)
		ctx.burst(P(flyS + 5, 2, 0.6), world:Dir(flyS))
	end)
	for _, at in { 6.32, 6.42, 6.6 } do
		film:Cue(at, function()
			score:Hit("whoosh_fast", 0.7, 0.85)
			lens:Kick(0.35)
		end)
	end
	film:Cue(10.2, function()
		ctx.say((if ctx.own then "Suspect is" else ctx.paintName:sub(1, 1):upper() .. ctx.paintName:sub(2) .. " Zed,") .. " northbound. All available units, respond.", "3")
	end)
	-- (Flames: at the flyby, out of the gap and with the nitro. Not on every gear.)
	for _, at in { 7, 10, 24, 27, 30.5, 36.5 } do
		film:Cue(at - 0.12, function()
			score:Hit("whoosh_soft", 0.6)
		end)
	end
	-- The driver's part.
	ctx.hush(true) -- not a word before the police are there
	film:Cue(10.05, function() -- (9.9 would fall in what was cut)
		ctx.hush(false)
		ctx.mood({ focus = 0.35, relief = 0.15, fear = 0 }) -- has done this before
		if ctx.driver then
			ctx.driver.nerve = 0.05
		end
	end)
	film:Cue(10.75, function() -- the eyes go up; the next but one shot is what they see
		ctx.act("mirror", nil, 0.8)
	end)
	film:Cue(18, function()
		ctx.act("mirror")
		ctx.mood({ focus = 0.8, relief = 0, fear = 0.1 })
		if ctx.driver then
			ctx.driver.nerve = 0.2
		end
	end)
	film:Cue(19.15, function() -- the gap: a new hold on the wheel, and everything else goes quiet
		ctx.act("grip", 1)
		ctx.hush(true) -- one breath, and not a sound from them until they are through
		if ctx.driver then
			ctx.driver.calm = 1
		end
		ctx.mood({ focus = 1, fear = 0.15 })
	end)
	film:Cue(21.35, function()
		ctx.expose(0.12) -- white steel either side, a lamp's length away: close the lens down
	end)
	film:Cue(22.75, function()
		ctx.expose(0.55)
	end, true)
	film:Cue(21.4, function()
		ctx.act("brace", nil, 1)
		ctx.act("grip", 1, 1.3)
	end)
	film:Cue(22.05, function()
		ctx.act("flinch", -1, 0.25)
		ctx.mood({ focus = 1, fear = 0.35 })
	end)
	film:Cue(24.9, function()
		ctx.mood({ focus = 0.3, fear = 0.1, relief = 0.5 })
		if ctx.driver then
			ctx.driver.calm = 0
		end
		ctx.hush(false)
		ctx.act("blow", nil, 1.7) -- the shoulders come up, and fall, once
	end)
	-- The last cut jumps past what is loaded round the car: without this the road is missing (bare
	-- grass) for the first third of a second there. Not sooner: unused, it is unloaded again after 5 s.
	film:Cue(25.2, function()
		local player = game:GetService("Players").LocalPlayer
		local from = zedS(W(35.4))
		for ahead = -120, 480, 120 do
			task.spawn(pcall, player.RequestStreamAroundAsync, player, world:At(from + ahead, 0, 0).Position, 5)
		end
	end)
	film:Cue(26, function()
		ctx.mood({ focus = 0.7, relief = 0.1 })
	end)
	film:Cue(35.45, function()
		ctx.act("press")
	end)
	film:Cue(36.16, function() -- it lands: the button flares under the hand, and then the engine answers
		local button = car:FindFirstChild("NitroButton", true)
		if button and button:IsA("BasePart") then
			local flare = Instance.new("Highlight")
			flare.Name, flare.FillColor, flare.OutlineColor = "FilmFlare", Color3.fromRGB(255, 70, 45), Color3.fromRGB(255, 190, 150)
			flare.FillTransparency, flare.OutlineTransparency, flare.DepthMode = 0.35, 0, Enum.HighlightDepthMode.Occluded
			flare.Adornee = button
			flare.Parent = button
			game:GetService("Debris"):AddItem(flare, 0.4)
		end
	end)
	film:Cue(18.9, function()
		ctx.say("He's not slowing down.", "2")
	end)
	film:Cue(20, function()
		ctx.duck(0.12)
		score:Loop("wind", 0.08, 0.2)
		ctx.look(0.35, { Saturation = -0.35, Contrast = 0.2 })
	end)
	film:Cue(23.9, function()
		ctx.duck(1)
		ctx.look(0.1, { Saturation = 0.04, Contrast = 0.1 })
	end)
	film:Cue(24, function()
		score:Hit("impact", 1.1)
		score:Loop("wind", 0.45, 0.1)
		lens:Kick(1.2)
		ctx.flash(0.35)
		ctx.flames(1)
	end)
	film:Cue(26.72, function()
		score:Hit("whoosh_big", 0.8, 1.2)
	end)
	film:Cue(27.68, function()
		score:Hit("whoosh_fast", 1.2)
		lens:Kick(0.8)
	end)
	film:Cue(28.3, function()
		ctx.say("Suspect is weaving through traffic.", "3")
	end)
	film:Cue(29.95, function()
		score:Hit("whoosh_fast", 1, 0.95)
	end)
	film:Cue(31.38, function() -- lamps on every wall: close the lens down
		ctx.expose(-0.3)
	end)
	film:Cue(31.7, function()
		ctx.echo(true)
	end)
	film:Cue(37.9, function()
		ctx.echo(false)
		ctx.expose(0.55, 0.8)
	end, true)
	film:Cue(33.6, function()
		ctx.say("We're losing visual!", "2")
	end)
	film:Cue(NITRO_T, function()
		car:SetAttribute("NitroActive", true)
		score:Hit("resume", 1.1, 0.8)
		ctx.hush(true) -- nothing to add: this belongs to the engine
		task.delay(0.35, score.Room, score, 2.6, 0.62)
	end)
	film:Cue(36.5, function()
		lens:Kick(0.9)
		score:Hit("impact", 0.7, 1.2)
	end)
	film:Cue(38.7, function()
		car:SetAttribute("NitroActive", false)
	end, true)
	film:Cue(38.6, function()
		ctx.hush(false)
		screen:Bars(false, 1.7)
		score:Loop("wind", 0.1, 1.5)
		ctx.duck(0.2)
		ctx.look(1.6, { Saturation = -0.5, Contrast = 0.04, Brightness = 0.03 })
	end)

	---------------------------------------------------------------- run it
	local studio = game:GetService("RunService"):IsStudio()
	local inside, dash, face = false, false, false
	local frame: any = nil -- set: a still. Otherwise the running shot, worked out last in the frame.
	local shotNow: any, uNow, tNow, wNow = nil, 0, 0, 0
	lens.source = function()
		if frame or not shotNow then
			return frame
		end
		local f = shotNow.fn(uNow, tNow, wNow)
		local try = studio and game:GetService("Players").LocalPlayer:GetAttribute("DevCam")
		if typeof(try) == "string" then -- tests: "eye x,y,z, look x,y,z, fov, sun, amb, hour" in the cabin's own measure
			local n = string.split(try, ",")
			local v = table.create(#n, 0)
			for i, text in n do
				v[i] = tonumber(text) or 0
			end
			f = { eye = cabin(v[1], v[2], v[3]), look = cabin(v[4], v[5], v[6]), fov = v[7], shake = 0, sun = v[8], amb = v[9], hour = v[10], light = 0 }
		end
		if calm then
			f.roll = 0
		end
		if shotNow.options.inside then
			f.light = f.light or 0.2 -- a lamp in a small cabin turns it white
		end
		if ctx.driver then
			ctx.driver.pace = math.clamp(film:Speed(tNow) * 1.1, 0.45, 1) -- time stops; fear does not, quite
		end
		ctx.tint(f.tint or 0)
		if tNow <= 3.85 then
			ctx.key(7, 1.5)
		elseif tNow < 5.4 then
			ctx.key(9, 1.5)
		elseif tNow < 36.5 then
			-- Close to the car, moonlight does the work; the lamps only help while time stands still.
			local still = film:Speed(tNow) < 0.5
			if shotNow.options.inside then
				ctx.key(f.sun or 14, (f.amb or 3.3) * (if ctx.rigged then 1 else 2), f.hour) -- (plain dark cabins need more)
				f.light = if still then f.light else 0
			else
				ctx.key(f.sun or 25, f.amb or 2, f.hour)
				if not still then
					f.light, f.rim = 0, 0
				end
			end
		else -- and settles to what the chase is driven in
			local k = math.clamp((tNow - 36.5) / 3, 0, 1)
			ctx.key(25 + (DRIVE_SUN - 25) * k, 2 + (DRIVE_AMB - 2) * k)
		end
		if not (shotNow.options.inside or shotNow.options.dash) and tNow > 7 then
			f.light = f.light or 0.5
			f.rim = f.rim or 1.2
		end
		return f
	end
	local played = film:Play(LENGTH, function(t, w, shot, u, _dt)
		now = t
		ctx.where.s, ctx.where.x = zedS(w), zedX(w)
		ctx.body.CFrame = world:At(zedS(w), zedX(w), ctx.height) * CFrame.Angles(0, turn(zedX, w, zedV(w)), 0)
		for _, c in traffic do
			local s = c.at + c.v * w
			local near = s > zedS(w) - 330 and s < zedS(w) + 1150
			if near and not c.car then
				c.car = world:Add(c.kind, s, c.x, 0)
			elseif not near and c.car then
				world:Remove(c.car)
				c.car = nil
			end
			if c.car then
				world:Set(c.car, s, c.x + (if c.w == gapW then 0 else 0.25 * math.sin(w * 0.8 + c.w)), c.v, 0)
			end
		end
		for i, c in cops do
			local s, x = copAt(i, w)
			world:Set(c, s, x, zedV(w), turn(function(k)
				local _, cx = copAt(i, k)
				return cx
			end, w, V))
		end
		if shot then
			if (shot.options.inside == true) ~= inside then
				inside = shot.options.inside == true
				ctx.inside(inside, film:Speed(t) > 0.5)
			end
			if (shot.options.face == true) ~= face then
				face = shot.options.face == true
				ctx.face(face, shot.options.glass)
			end
			if (shot.options.dash == true) ~= dash then
				dash = shot.options.dash == true
				screen:Dash(dash)
			end
			shotNow, uNow, tNow, wNow = shot, u, t, w
		end
	end)

	---------------------------------------------------------------- hand over exactly where it stands
	ctx.key(DRIVE_SUN, DRIVE_AMB)
	ctx.inside(false)
	ctx.face(false)
	ctx.tint(0)
	screen:Dash(false)
	now = LENGTH
	local w = W(LENGTH)
	for _, c in traffic do
		if c.car then
			world:Remove(c.car)
		end
	end
	world.film = false
	ctx.undo(Skyline.Follow(world, function(): number
		return ctx.where.s
	end, skyline, world.marks.exit))
	ctx.skyline = nil
	local s, x = zedS(w), zedX(w)
	ctx.hook.frozen = true
	ctx.hook.place = { cf = world:At(s, x, ctx.height), speed = zedV(w) * 0.8 }
	ctx.hook.drive, ctx.hook.dial = nil, nil
	ctx.body.CFrame = world:At(s, x, ctx.height) -- there in this same frame, also after a skip
	ctx.where.s, ctx.where.x = s, x
	if not played then
		screen.black.BackgroundTransparency = 1
		screen:Bars(false, 0.2)
		score:Stop("opening", 0.4)
		score:Loop("city", 0, 0.3)
		ctx.echo(false)
		ctx.duck(0.2)
		ctx.look(0.1, { Saturation = -0.5, Contrast = 0.04, Brightness = 0.03 })
		for i, c in cops do
			local cs, cx = copAt(i, w)
			world:Set(c, cs, cx, zedV(w))
		end
	end
	frame = { eye = P(s - 21, x, 7.5), look = P(s + 30, x, 3), fov = 72, shake = 0.08, light = 1.1 }
	return { skipped = not played, film = film }
end

return Film
