--!strict
-- Numbers of the world events (Server/WorldEvents), kept apart so they can be tested.
local EventMath = {}

EventMath.First = 150 -- seconds after the server starts
EventMath.Every = { 360, 480 } -- seconds between two events
EventMath.Drop = {
	Pay = 4000,
	Stars = 2,
	Fall = 14, -- seconds under the parachute
	Life = 180, -- seconds on the ground
	Range = 15, -- studs: touching it with the car
	Near = { 900, 2600 }, -- studs from a player
}
EventMath.Race = {
	Pay = { 6000, 4000, 3000 },
	Join = 20, -- seconds the start zone is open
	Zone = 48, -- studs round the start
	Near = { 500, 1500 },
	Legs = 3, -- the course goes to this many places round the map, the last one is the finish
	Leg = { 2200, 3600 }, -- studs between two of them, as the crow flies
	Gate = 48, -- studs: a checkpoint counts from here
	Gap = 1500, -- studs of road between checkpoints
	Gates = { 5, 8 }, -- at least and at most, the finish included
	Field = 3, -- computer drivers fill the start up to this many cars
	Mph = 112,
	TimeOut = 420,
}

local STRAIGHT = math.cos(math.rad(8))

-- Checkpoints along a road line ({ x, z } each): about every `gap` studs, `least` to `most` of them, the
-- finish last. Each is { x, z, way x, way z }. One that falls in a bend, or where `fits` says no
-- (a junction), moves along the road. Also returns the studs of road between two of them.
function EventMath.gates(
	line: { { number } },
	gap: number,
	least: number,
	most: number,
	fits: ((number, number) -> boolean)?
): ({ { number } }, number)
	local starts, total = { 0 }, 0
	for i = 2, #line do
		total += math.sqrt((line[i][1] - line[i - 1][1]) ^ 2 + (line[i][2] - line[i - 1][2]) ^ 2)
		starts[i] = total
	end
	local function at(s: number): (number, number)
		s = math.clamp(s, 0, total)
		for i = 2, #line do
			local leg = starts[i] - starts[i - 1]
			if leg > 0 and s <= starts[i] then
				local a, b, t = line[i - 1], line[i], (s - starts[i - 1]) / leg
				return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
			end
		end
		return line[#line][1], line[#line][2]
	end
	local function way(from: number, to: number): (number, number)
		local ax, az = at(from)
		local bx, bz = at(to)
		local long = math.max(math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2), 0.001)
		return (bx - ax) / long, (bz - az) / long
	end
	local count = math.clamp(math.floor(total / gap + 0.5), least, most)
	local step = total / count
	local out: { { number } } = {}
	for i = 1, count do
		local found: { number }? = nil
		for try = 0, 12 do
			local shift = 35 * math.ceil(try / 2) * (if try % 2 == 0 then 1 else -1)
			if i == count then
				shift = -35 * try
			end
			local s = i * step + shift
			local x, z = at(s)
			local ax, az = way(s - 50, s)
			local bx, bz = way(s, s + 50)
			if s >= total then
				bx, bz = ax, az
			end
			if not found then
				found = { x, z, ax, az }
			end
			if ax * bx + az * bz >= STRAIGHT and (not fits or fits(x, z)) then
				found = { x, z, ax, az }
				break
			end
		end
		table.insert(out, found :: { number })
	end
	return out, step
end

-- Who is ahead: more gates first, then the shorter way to the next one. Returns 1 for the leader.
function EventMath.place(me: { gate: number, left: number }, others: { { gate: number, left: number } }): number
	local place = 1
	for _, other in others do
		if other ~= me and (other.gate > me.gate or (other.gate == me.gate and other.left < me.left)) then
			place += 1
		end
	end
	return place
end

function EventMath.pay(place: number): number
	return EventMath.Race.Pay[place] or 0
end

return EventMath
