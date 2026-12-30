--!strict
-- Crash maths for player cars (Abdur 2026-12-22: "it doesn't need to go stiff and fix itself,
-- make it have physics like spinning out, and the car takes collision damage"). Pure numbers,
-- no services: Client/CarController uses the impulse and the slide, Server/CarDamage the damage
-- and the dents, Client/CarDents decodes the dents.

local CrashMath = {}

CrashMath.Bounce = 0.18 -- 0 = dead stop against the other thing, 1 = perfect bounce
CrashMath.Friction = 0.12 -- metal on metal: drags the car along the face it hits
CrashMath.MaxSpin = 7 -- rad/s

-- Two flat bodies hitting: what the hit does to OUR velocity and spin.
--   v / o   our and their velocity (x, z), n = unit normal pointing from them to us,
--   r       contact point from our centre, share = our mass / theirs (0 = a wall),
--   inertia = our yaw inertia / our mass (tyres on the road hold a car back: times 1.5).
-- Returns dvx, dvz, dSpin (rad/s about +Y) and the closing speed.
function CrashMath.Impulse(
	vx: number, vz: number, ox: number, oz: number, nx: number, nz: number,
	rx: number, rz: number, share: number, inertia: number
): (number, number, number, number)
	local relX, relZ = vx - ox, vz - oz
	local closing = -(relX * nx + relZ * nz)
	if closing <= 0 then
		return 0, 0, 0, 0
	end
	inertia *= 1.5
	local arm = rz * nx - rx * nz
	local push = (1 + CrashMath.Bounce) * closing / (1 + share + arm * arm / inertia)
	-- Friction along the face, never more than would stop the sliding.
	local tx, tz = relX + nx * closing, relZ + nz * closing
	local slide = math.sqrt(tx * tx + tz * tz)
	local dvx, dvz = nx * push, nz * push
	if slide > 1e-3 then
		local drag = math.min(push * CrashMath.Friction, slide / (1 + share))
		dvx -= tx / slide * drag
		dvz -= tz / slide * drag
	end
	local spin = (rz * dvx - rx * dvz) / inertia
	return dvx, dvz, math.clamp(spin, -CrashMath.MaxSpin, CrashMath.MaxSpin), closing
end

-- A car's flat box: its middle, its right and forward directions, half its width and length.
export type Box = { x: number, z: number, rx: number, rz: number, fx: number, fz: number, w: number, l: number }

local function reach(box: Box, ax: number, az: number): number
	return math.abs(box.rx * ax + box.rz * az) * box.w + math.abs(box.fx * ax + box.fz * az) * box.l
end

local function nearest(box: Box, x: number, z: number): (number, number)
	local dx, dz = x - box.x, z - box.z
	local across = math.clamp(dx * box.rx + dz * box.rz, -box.w, box.w)
	local along = math.clamp(dx * box.fx + dz * box.fz, -box.l, box.l)
	return box.x + box.rx * across + box.fx * along, box.z + box.rz * across + box.fz * along
end

-- Where two touching cars meet: the unit normal from `b` to `a` (the face with the least overlap) and
-- the contact point.
function CrashMath.Meet(a: Box, b: Box): (number, number, number, number)
	local dx, dz = a.x - b.x, a.z - b.z
	local least, nx, nz = math.huge, 0, 0
	for _, axis in { { a.rx, a.rz }, { a.fx, a.fz }, { b.rx, b.rz }, { b.fx, b.fz } } do
		local ax, az = axis[1], axis[2]
		local apart = dx * ax + dz * az
		local overlap = reach(a, ax, az) + reach(b, ax, az) - math.abs(apart)
		if overlap < least then
			local sign = if apart >= 0 then 1 else -1
			least, nx, nz = overlap, ax * sign, az * sign
		end
	end
	local px, pz = nearest(a, b.x, b.z)
	local qx, qz = nearest(b, a.x, a.z)
	return nx, nz, (px + qx) / 2, (pz + qz) / 2
end

export type Slide = { grip: number, brake: number, steer: number }
local SIDE_GRIP = 34 -- studs/s^2 a sliding tyre scrubs off sideways (about 1 g)
local ROLL_DRAG = 9 -- studs/s^2 rolling, off the throttle
local BACK_DRAG = 26 -- rolling backwards out of a spin
local BRAKE_DRAG = 42 -- brakes on while sliding

-- One frame of sliding after a hit: forward / sideways speed and spin after `dt`. Tyres roll
-- freely forwards but scrub sideways, so a spinning car carries on, curves and slows by itself.
function CrashMath.SlideStep(
	forward: number, side: number, spin: number, dt: number, opts: Slide
): (number, number, number)
	local function toZero(v: number, by: number): number
		return if v > 0 then math.max(v - by, 0) else math.min(v + by, 0)
	end
	local drag = (if forward < 0 then BACK_DRAG else ROLL_DRAG) + BRAKE_DRAG * math.clamp(opts.brake, 0, 1)
	local f = toZero(forward, drag * opts.grip * dt)
	local s = toZero(side, SIDE_GRIP * opts.grip * dt)
	-- The spin dies away; steering against it helps a little.
	local w = spin * math.exp(-0.75 * opts.grip * dt)
	w = toZero(w, 0.7 * opts.grip * dt)
	w -= opts.steer * 1.6 * dt * math.clamp(math.abs(forward) / 60, 0, 1)
	return f, s, w
end

-- Car damage (0..1) from how fast the hit closed. 25 mph is a dent, 110 mph a fifth of the car.
function CrashMath.Damage(mph: number): number
	return math.clamp(mph / 110 * 0.2, 0.03, 0.24)
end

-- Dents: where the car was hit, in the car body's own space.
export type Dent = { x: number, y: number, z: number, nx: number, nz: number, depth: number }
CrashMath.MaxDents = 12
CrashMath.MaxDepth = 1.5 -- studs
CrashMath.MaxSideDepth = 0.55 -- the wheels sit right behind the flanks

function CrashMath.DentDepth(mph: number): number
	return math.clamp(mph / 110 * 0.95, 0.14, 1.15)
end

function CrashMath.Encode(dents: { Dent }): string
	local out = {}
	for _, d in dents do
		table.insert(out, string.format("%.1f,%.1f,%.1f,%.2f,%.2f,%.2f", d.x, d.y, d.z, d.nx, d.nz, d.depth))
	end
	return table.concat(out, ";")
end

function CrashMath.Decode(text: any): { Dent }
	local out: { Dent } = {}
	if typeof(text) ~= "string" then
		return out
	end
	for entry in string.gmatch(text, "[^;]+") do
		local v = {}
		for number in string.gmatch(entry, "[^,]+") do
			table.insert(v, tonumber(number) or 0)
		end
		if #v == 6 and #out < CrashMath.MaxDents then
			table.insert(out, { x = v[1], y = v[2], z = v[3], nx = v[4], nz = v[5], depth = v[6] })
		end
	end
	return out
end

-- Adds a hit: the same spot again gets deeper, a new spot is a new dent (the shallowest goes
-- when there are too many).
function CrashMath.AddDent(dents: { Dent }, new: Dent)
	local most = if math.abs(new.nx) > 0.8 then CrashMath.MaxSideDepth else CrashMath.MaxDepth
	new.depth = math.min(new.depth, most)
	for _, d in dents do
		local dx, dz = d.x - new.x, d.z - new.z
		if dx * dx + dz * dz < 4 and d.nx * new.nx + d.nz * new.nz > 0.5 then
			d.depth = math.min(d.depth + new.depth * 0.6, most)
			return
		end
	end
	if #dents >= CrashMath.MaxDents then
		local least = 1
		for i, d in dents do
			if d.depth < dents[least].depth then
				least = i
			end
		end
		table.remove(dents, least)
	end
	table.insert(dents, new)
end

function CrashMath.DentRadius(depth: number): number
	return 1.5 + depth * 2.4
end

-- How far a point of the bodywork moves for one dent (same space as the dent). `noise` is
-- -1..1 and gives the crumple. Only the skin on the struck side moves.
function CrashMath.Push(d: Dent, x: number, y: number, z: number, noise: number): (number, number, number)
	local radius = CrashMath.DentRadius(d.depth)
	local rx, ry, rz = x - d.x, y - d.y, z - d.z
	local along = rx * d.nx + rz * d.nz -- into the car
	local qx, qz = rx - d.nx * along, rz - d.nz * along
	local q = (qx * qx + qz * qz + ry * ry * 0.6) / (radius * radius)
	local deep = math.max(along, 0) / (radius * 1.25)
	if q >= 1 or deep >= 1 or along < -radius then
		return 0, 0, 0
	end
	local w = (1 - q) * (1 - q) * (1 - deep)
	local push = d.depth * w * (1 + noise * 0.3)
	return d.nx * push, noise * d.depth * w * 0.2, d.nz * push
end

return CrashMath
