-- Lune tests for the police team tactics. Run from the repo root:
--   lune run src/Abdur/Dev/tests/PursuitTactics.spec.luau
-- Simulates whole chases with the real steering (PoliceMath.steer) and the real tactics.

local Config = require("../../Shared/Config")
local M = require("../../Shared/PoliceMath")
local T = require("../../Shared/PursuitTactics")

local P = Config.Police
local C = P.Tactics
local fails, passes = 0, 0
local function check(ok: boolean, name: string)
	if ok then
		passes += 1
	else
		fails += 1
		print("FAIL " .. name)
	end
end

local CAR = { halfWidth = 3.5, halfLength = 8 }
local COP = { halfWidth = 3.6, halfLength = 9.5 }

-- The pieces.
for stars = 1, P.MaxStars do
	check(C.BoxEvery[stars] ~= nil and C.Attackers[stars] ~= nil, `stars {stars} has its numbers`)
	check(T.pickAttack(C, stars, 0.99) ~= nil, `stars {stars} attack`)
end
check(T.pickAttack(C, 1, 0.1) == "Bump", "1 star only taps")
check(T.pickAttack(C, 3, 0.1) == "Pit", "3 stars spin you out")
for count = 1, 6 do
	local slots = T.slots(C, "Pin", count, CAR, COP, 1, 0)
	check(#slots == count and slots[1].role == "Front", `{count} cruisers: someone blocks the front`)
	for i, a in slots do
		local gap = T.gap(a.x, a.y, 0, CAR, COP)
		check(gap > 0, `slot {i} clear of the player`)
		for j = i + 1, #slots do
			local b = slots[j]
			local apart = math.abs(a.x - b.x) >= COP.halfWidth * 2 or math.abs(a.y - b.y) >= COP.halfLength * 2
			check(apart, `slots {i} and {j} don't overlap`)
		end
	end
end
check(T.closingLimit(C, 0, nil) == 0, "a touching car does not push")
check(T.closingLimit(C, 0, 24) == 24, "an attack lands with its speed")
local gx, nx = T.gap(12, 0, 0, CAR, COP)
check(gx > 4 and nx == 1, "gap to a car on the right")

-- A chase: `drive(t, speed, blockedAhead)` returns the player's speed and yaw rate.
type Cop = { x: number, z: number, s: any, half: any, mode: string }
local function chase(
	stars: number,
	count: number,
	seconds: number,
	drive: (number, number, boolean) -> (number, number),
	spread: boolean?
)
	local dt, tick, rng = 1 / 60, 0, 0
	local px, pz, pyaw, pv = 0, 0, 0, 150
	local cops: { Cop } = {}
	for i = 1, count do
		local z = if spread and i % 2 == 0 then 90 else -40 - i * 25
		cops[i] = { x = (i % 3 - 1) * 14, z = z, s = { yaw = 0, speed = 150, yawRate = 0 }, half = COP, mode = "Tail" }
	end
	local state = T.new(0)
	local wants: { { number } } = {}
	local out =
		{ overlap = 0, boxed = 0, minSpeed = math.huge, squeezed = false, pinned = false, shove = 0, frontHeld = 0 }
	local blocked = false
	for step = 0, seconds * 60 do
		local now = step * dt
		local fx, fz = math.sin(pyaw), math.cos(pyaw)
		local rx, rz = -fz, fx -- right = forward x up
		if step % 6 == 0 then
			tick += 1
			local spots = {}
			for i, c in cops do
				local dx, dz = c.x - px, c.z - pz
				spots[i] = { dx * rx + dz * rz, dx * fx + dz * fz }
			end
			local slots = if state.phase == "Chase" then {} else T.slots(C, state.phase, count, CAR, COP, 1, 0)
			local assigned = T.assign(spots, slots)
			local placed, front = 0, false
			for i, j in assigned do
				if
					math.abs(spots[i][1] - slots[j].x) < C.ReadyWithin
					and math.abs(spots[i][2] - slots[j].y) < C.ReadyWithin
				then
					placed += 1
				end
				if slots[j].role == "Front" and T.ready(C, slots[j], spots[i][1], spots[i][2]) then
					front = true
				end
			end
			if state.phase == "Pin" and placed == count then
				out.boxed += 1
			end
			T.step(C, state, now, stars, count, placed, front, pv < 58, pv)
			out.squeezed = out.squeezed or state.phase == "Squeeze"
			out.pinned = out.pinned or state.phase == "Pin"
			local hold = if state.phase == "Squeeze"
				then T.boxSpeed(C, state, now)
				elseif state.phase == "Pin" then pv * 0.5
				else math.huge
			blocked = false
			for i, c in cops do
				local slot = slots[assigned[i] or 0]
				local ax, ay = (i % 3 - 1) * 11, -36 - i * 6
				if slot then
					ax, ay = T.approach(spots[i][1], spots[i][2], slot.x, slot.y, CAR, COP)
				end
				local v = math.clamp(
					pv + math.clamp((ay - spots[i][2]) * 1.5, -60, 60),
					if pv < 58 then -45 else 0,
					math.max(180, pv * 1.2)
				)
				if
					slot
					and slot.role == "Front"
					and state.phase ~= "Form"
					and T.inFront(spots[i][1], spots[i][2], CAR, COP)
				then
					v = math.min(v, hold)
				end
				if math.abs(spots[i][1]) < 5 and spots[i][2] > 0 and spots[i][2] < 26 then
					blocked = true
				end
				local slide = math.clamp((ax - spots[i][1]) * 2, -28, 28)
				local limit = math.abs(v) * 0.7 + 7
				slide = math.clamp(slide, -limit, limit)
				local wx, wz = fx * v + rx * slide, fz * v + rz * slide
				for j, o in cops do
					local ox, oz = c.x - o.x, c.z - o.z
					local gap = math.sqrt(ox * ox + oz * oz)
					if j ~= i and gap > 0.01 and gap < 17 then
						wx += ox / gap * (17 - gap) * 1.6
						wz += oz / gap * (17 - gap) * 1.6
					end
				end
				if slot and T.parked(slot.x - spots[i][1], slot.y - spots[i][2], pv) then
					wx, wz = 0, 0
				end
				wants[i] = { wx, wz }
			end
		end
		local speed, turn = drive(now, pv, blocked)
		pv = speed
		pyaw += turn * dt
		px += math.sin(pyaw) * pv * dt
		pz += math.cos(pyaw) * pv * dt
		for i, c in cops do
			M.steer(P.Steer, c.s, wants[i][1], wants[i][2], dt)
			local hx, hz = math.sin(c.s.yaw), math.cos(c.s.yaw)
			local along = wants[i][1] * hx + wants[i][2] * hz
			local sx, sz = wants[i][1] - hx * along, wants[i][2] - hz * along
			local size = math.sqrt(sx * sx + sz * sz)
			if size > P.Steer.SlipMax then
				sx, sz = sx / size * P.Steer.SlipMax, sz / size * P.Steer.SlipMax
			end
			local vx, vz = hx * c.s.speed + sx, hz * c.s.speed + sz
			local dx, dz = c.x - px, c.z - pz
			local gap, ax, ay = T.gap(dx * rx + dz * rz, dx * fx + dz * fz, c.s.yaw - pyaw, CAR, COP)
			local ox, oz = rx * ax + fx * ay, rz * ax + fz * ay
			local rvx, rvz = vx, vz
			if ay <= 0 then
				rvx, rvz = vx - math.sin(pyaw) * pv, vz - math.cos(pyaw) * pv
			end
			local closing = -(rvx * ox + rvz * oz)
			local allowed = T.closingLimit(C, gap, nil)
			if closing > allowed then
				vx += ox * (closing - allowed)
				vz += oz * (closing - allowed)
			end
			if gap < -1.5 then
				out.overlap += 1
			end
			c.x += vx * dt
			c.z += vz * dt
		end
		out.minSpeed = math.min(out.minSpeed, pv)
	end
	local _ = rng
	return out
end

-- A driver who brakes when a car is right in front, and speeds up when it isn't.
local function sensible(top: number)
	return function(_t: number, speed: number, blockedAhead: boolean): (number, number)
		return if blockedAhead then math.max(speed - 90 / 60, 0) else math.min(speed + 40 / 60, top), 0
	end
end
for stars = 1, P.MaxStars do
	local count = P.CruisersPerStar[stars]
	local r = chase(stars, count, 45, sensible(150))
	check(r.squeezed or r.pinned, `{stars} stars ({count} cars): a rolling box formed`)
	check(r.minSpeed < 60, `{stars} stars: the box slowed the player to {math.floor(r.minSpeed)}`)
	check(r.overlap < 20, `{stars} stars: cops stay out of the player's car ({r.overlap} frames)`)
	print(
		string.format(
			"%d stars, %d cars: slowest %d studs/s, squeezed %s, pinned %s, full box %.1f s, overlap frames %d",
			stars,
			count,
			r.minSpeed,
			tostring(r.squeezed),
			tostring(r.pinned),
			r.boxed / 10,
			r.overlap
		)
	)
end
-- Parked: every car finds its place and none is inside another.
for _, count in { 2, 3, 4, 5 } do
	local r = chase(3, count, 20, function(_t, speed)
		return math.max(speed - 60 / 60, 0), 0
	end)
	check(r.boxed > 30, `{count} cars close the box round a stopped car ({r.boxed / 10} s)`)
	check(r.overlap < 20, `{count} cars: no overlap round a stopped car ({r.overlap})`)
	print(count, "round a stopped car: boxed", r.boxed / 10, "s, overlap", r.overlap)
end
-- Weaving and turning players never get driven through.
local w = chase(5, 4, 40, function(t, speed)
	return math.min(speed + 0.5, 170), math.sin(t * 1.4) * 0.7
end)
check(w.overlap < 60, `weaving player: {w.overlap} overlap frames`)
print("weaving: overlap", w.overlap)

if fails > 0 then
	error(`{fails} of {fails + passes} checks failed`)
end
print(`PursuitTactics: all {passes} checks passed`)
