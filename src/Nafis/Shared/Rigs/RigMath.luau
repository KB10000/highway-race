-- Pure wheel maths for car rigs (no Roblox instances, so it can be tested outside Studio).
-- The game keeps the wheels on the road and moves the body over them. Nothing here limits the
-- steering or the suspension: it only works out how each wheel tucks in and leans, like a real
-- double wishbone, so the tyre goes up inside the fender instead of through it.
local M = {}

export type Row = { Steer: number, Row: { number } }

local function sample(row: { number }, step: number, travel: number): number
	local x = math.clamp(travel / step, 0, #row - 1)
	local i = math.min(math.floor(x), #row - 2)
	local f = x - i
	return row[i + 1] * (1 - f) + row[i + 2] * f
end

-- travel: studs the body has sunk over this wheel (+ = compressed). steerDeg: + = left.
-- isLeft: which side of the car; the table is for the left side, the right side mirrors it.
function M.inset(rows: { Row }, step: number, travel: number, steerDeg: number, isLeft: boolean): number
	if travel <= 0 then
		return 0
	end
	local s = if isLeft then steerDeg else -steerDeg
	local lo, hi = rows[1], rows[#rows]
	for _, r in rows do
		if r.Steer <= s and r.Steer >= lo.Steer then
			lo = r
		end
		if r.Steer >= s and r.Steer <= hi.Steer then
			hi = r
		end
	end
	local a, b = sample(lo.Row, step, travel), sample(hi.Row, step, travel)
	if hi.Steer == lo.Steer then
		return a
	end
	return a + (b - a) * math.clamp((s - lo.Steer) / (hi.Steer - lo.Steer), 0, 1)
end

-- The arch tilts with the body, so a leaning body needs a little tuck even at small travel.
-- Use math.max(M.inset(...), M.rollInset(...)).
function M.rollInset(travel: number, rollDeg: number, perDeg: number, fade: number): number
	return perDeg * math.abs(rollDeg) * math.clamp(1 + travel / fade, 0, 1)
end

function M.lean(inset: number, perStud: number, max: number): number
	return math.min(inset * perStud, max)
end

-- Studs the body sinks over a wheel, from the game's own body motion (Client/CarBodyMotion):
-- heave studs (+ up), pitch degrees (+ nose up), roll degrees (+ = left side DOWN, as CFrame.Angles turns it).
function M.travel(x: number, z: number, heave: number, pitchDeg: number, rollDeg: number): number
	local rise = heave - z * math.sin(math.rad(pitchDeg)) + x * math.sin(math.rad(rollDeg))
	return -rise
end

-- Smooth 'largest travel of the four wheels': no jump when the load moves from one wheel to another.
function M.worst(travels: { number }): number
	local sum = 0
	for _, t in travels do
		sum += math.abs(t) ^ 8
	end
	return sum ^ 0.125
end

-- Bump stop: returns how much of the visible body motion to keep (1 = all). Multiply heave, pitch
-- and roll by it. worst = M.worst(travels). max comes from each car's own data, so every car can
-- have its own ride (soft saloon, stiff coupe, tall SUV). Ever stiffer, never past max.
function M.keep(worst: number, max: number): number
	return 1 / math.sqrt(1 + (worst / max) ^ 2)
end

-- Damper: the stop comes in at once but lets go slowly, so quick left-rights do not bounce.
function M.release(current: number, wanted: number, dt: number, rate: number): number
	if wanted < current then
		return wanted
	end
	return current + (wanted - current) * math.min(rate * dt, 1)
end

-- Wheel spin in radians for a distance driven (studs) and a tyre radius (studs).
function M.spin(angle: number, speed: number, radius: number, dt: number): number
	return (angle + speed / radius * dt) % (2 * math.pi)
end

return M
