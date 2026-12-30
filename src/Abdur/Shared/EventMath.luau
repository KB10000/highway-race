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
	Length = { 4200, 7000 }, -- studs from the start to the finish, as the crow flies
	Gate = 48, -- studs: a checkpoint counts from here
	Gap = 800, -- studs of road between checkpoints
	Gates = 8, -- at most, the finish included
	Field = 3, -- computer drivers fill the start up to this many cars
	Mph = 112,
	TimeOut = 240,
}

-- Points every `gap` studs along a road line ({ x, z } each), the end always the last one.
function EventMath.gates(line: { { number } }, gap: number, most: number): { { number } }
	local total = 0
	for i = 2, #line do
		total += math.sqrt((line[i][1] - line[i - 1][1]) ^ 2 + (line[i][2] - line[i - 1][2]) ^ 2)
	end
	local count = math.clamp(math.floor(total / gap + 0.5), 1, most)
	local step = total / count
	local out: { { number } } = {}
	local walked, nextAt = 0, step
	for i = 2, #line do
		local a, b = line[i - 1], line[i]
		local leg = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		while leg > 0 and #out < count - 1 and walked + leg >= nextAt do
			local t = (nextAt - walked) / leg
			table.insert(out, { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t })
			nextAt += step
		end
		walked += leg
	end
	table.insert(out, { line[#line][1], line[#line][2] })
	return out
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
