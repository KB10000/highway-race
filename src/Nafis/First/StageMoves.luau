--!strict
-- How the cars of the 3D loading scenes drive: pure functions of one clock (world seconds). Nothing here
-- touches the game, so tools/stage/check.luau can test wheels, gaps and contact without Studio.
-- Studs: 4 = 1 metre. s = studs driven, towards -Z. x = across the road.
local M = {}

local sin, cos, exp, rad, clamp = math.sin, math.cos, math.exp, math.rad, math.clamp

export type Move = {
	s: number, -- how far along the road
	v: number, -- studs a second right now
	x: number,
	yaw: number, -- radians, + = nose to the left
	steer: number, -- front wheels, on top of yaw
	roll: number,
	pitch: number, -- + = nose up
	rolled: { number }, -- studs the front and the rear tyres have rolled
	air: CFrame?, -- the body flies: its place, instead of the road's
	mid: number?, -- the flying body's middle, studs over its wheels
	droop: number?, -- how far the wheels hang out of the arches
}

-- A smooth change from 0 to 1 between a and b, with its first and second derivative.
local function ease(t: number, a: number, b: number): (number, number, number)
	local k = clamp((t - a) / (b - a), 0, 1)
	local w = b - a
	return k * k * k * (k * (k * 6 - 15) + 10), 30 * k * k * (k - 1) * (k - 1) / w, 60 * k * (2 * k * k - 3 * k + 1) / (w * w)
end
M.Ease = ease

export type Drive = {
	at: number, x: number, speed: number, pull: number?, -- start, lane, studs/s, studs/s2
	turns: { { number } }?, -- { from, till, studs to the side }
	weave: { number }?, -- { studs, per second, phase }
	soft: number?, -- how much the body leans and dives: 1 = a sports car
	brake: { number }?, -- { from when, studs/s2 }: slows down, the nose dips after a moment
	slip: number?, -- share the driven rear tyres turn faster than the road
	base: number?,
}

-- A car on its wheels. Lean, dive and steering all come from the path itself: nothing is animated apart.
function M.Drive(o: Drive): (number) -> Move
	local soft, base, pull = o.soft or 1, o.base or 11, o.pull or 0
	return function(t: number): Move
		local s, v = o.at + o.speed * t + pull * t * t / 2, o.speed + pull * t
		local dip = 0
		if o.brake and t > o.brake[1] then
			local on = t - o.brake[1]
			s -= o.brake[2] * on * on / 2
			v -= o.brake[2] * on
			dip = o.brake[2] * (1 - exp(-on * 9))
		end
		local x, dx, ddx = o.x, 0, 0
		for _, turn in o.turns or {} do
			local a, b, c = ease(t, turn[1], turn[2])
			x += a * turn[3]
			dx += b * turn[3]
			ddx += c * turn[3]
		end
		if o.weave then
			local size, w, p = o.weave[1], o.weave[2], o.weave[3]
			x += sin(t * w + p) * size
			dx += cos(t * w + p) * size * w
			ddx -= sin(t * w + p) * size * w * w
		end
		-- 1 g is 39 studs/s2. A sports car leans about 2.4 degrees and squats about 1.2 at 1 g.
		local g = 39
		return {
			s = s, v = v, x = x,
			yaw = -math.atan2(dx, v),
			steer = -clamp(ddx * base / (v * v) + rad(1.6) * ddx / g, -0.4, 0.4),
			roll = clamp(ddx / g, -1.3, 1.3) * rad(2.4) * soft,
			pitch = clamp((pull - dip) / g, -1.3, 1.3) * rad(1.2) * soft,
			rolled = { s, s * (1 + (o.slip or 0)) },
		}
	end
end

-- The joints of a bridge deck: how high a wheel stands `s` studs along, and what the body makes of it.
M.Joint = 64
function M.Kick(s: number): number
	local d = (s + M.Joint / 2) % M.Joint - M.Joint / 2
	return 0.075 * exp(-(d / 1.7) ^ 2)
end

function M.Answer(s: number, v: number, soft: number): number
	local t = (s % M.Joint) / math.max(v, 1)
	return exp(-t * 5) * sin(t * 13 * (0.6 + 0.4 * soft)) * 0.09
end

-- A cruiser thrown over by a blast at sim 0. `flight` is the VFX system's CruiserFlip path if it is there;
-- without it a simpler throw with the same timing stands in.
function M.Fly(speed: number, x: number, flight: ((number) -> CFrame)?, mid: number?): (number) -> Move
	local up, peak, g = 0.62, 7.5, 42
	local function own(t: number): CFrame
		local k = clamp((t + up) / up, 0, 1)
		local y = 1.35 + (peak - 1.35) * (1 - (1 - k) ^ 2)
		if t > 0 then
			y = math.max(1.45, peak + 14 * t - g * t * t / 2)
		end
		local turn = 1.05 * k ^ 1.4 + math.max(t, 0) * 3.4
		return CFrame.new(0, y, -speed * t) * CFrame.Angles(0, 0.25 * k, 0) * CFrame.Angles(0.34 * sin(k * math.pi * 0.8), 0, 0) * CFrame.Angles(0, 0, math.min(turn, math.pi))
	end
	local path = flight or own
	return function(t: number): Move
		local off = t + up -- how long the wheels have been off the road
		-- The tyres go on turning by themselves and slow down a little.
		local rolled = if off <= 0 then speed * t else -speed * up + speed * (1 - exp(-off * 0.5)) / 0.5
		return {
			s = speed * t, v = speed, x = x, yaw = 0, steer = 0.22 * clamp(off * 3, 0, 1), roll = 0, pitch = 0,
			rolled = { rolled, rolled * 1.02 },
			air = CFrame.new(x, 0, 0) * path(t),
			mid = mid or 1.9,
			droop = 0.42 * (1 - exp(-math.max(off, 0) * 14)),
		}
	end
end

-- Police light: how bright red and blue are. One sweep is short in the world, seconds long on the screen.
function M.Beacon(t: number, phase: number): (number, number)
	local a = (t / 0.13 + phase) % 1
	local function lobe(c: number): number
		local d = math.abs((a - c + 0.5) % 1 - 0.5)
		return math.max(0, 1 - (d / 0.27) ^ 2)
	end
	return lobe(0.25), lobe(0.75)
end

return M
