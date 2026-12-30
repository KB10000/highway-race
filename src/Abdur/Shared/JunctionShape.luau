--!strict
-- The shape of every junction, worked out once from Shared/MapPlan and shared by the streets
-- (Server/StreetBuilder), the lights (Server/StreetSignals) and the lanes (Shared/StreetNet), so
-- paint, poles, cars and people always agree (Abdur 2026-12-29: "find any defects and fix them").
-- An "arm" is one end of a stretch of road between two junctions. All distances run outward
-- along the road from the junction. Pure: no Roblox calls (Dev/tests/JunctionShape.spec).

local MapPlan = require("./MapPlan")

export type Side = {
	p: number, -- the kerb line leaves the last road crossing it here (0 = nothing on this side)
	f: number, -- the sidewalk starts here
	kind: string?, -- "street" | "freeway": the road on this side; nil = closed side
	pin: number?, -- freeway: where the kerb's inner and outer edge clear it
	pout: number?,
	angle: number?, -- street: degrees between the two arms
	v: { number }?, -- its direction there, away from this arm
	road: number?,
}
export type Arm = {
	j: number,
	road: number,
	sign: number, -- 1 = the road's own direction
	d: number, -- the junction's place along the road
	len: number, -- to the next junction
	kind: string,
	ended: boolean, -- the road stops at this junction
	sides: { [number]: Side }, -- 1 = right looking outward, -1 = left
	z: number?, -- middle of the crosswalk
	stop: number?, -- stop line
	line: number, -- lane lines start here
	bare: boolean?, -- too short for any paint
	bend: boolean?,
	city: boolean?,
}

local JunctionShape = {}

local WALK = 12 -- sidewalk width
local HALF: { [string]: number } = { street = 28, freeway = 30, lane = 12, city = 28, apron = 30 }
local BARRIER = 33.5 -- a freeway's half width with its barrier
local REACH = 230

local function cumOf(line: { { number } }): { number }
	local cum = { 0 }
	for k = 2, #line do
		cum[k] = cum[k - 1] + math.sqrt((line[k][1] - line[k - 1][1]) ^ 2 + (line[k][2] - line[k - 1][2]) ^ 2)
	end
	return cum
end

-- Point and direction at distance d along a road (closed roads wrap; past an end it runs straight on).
local cums: { [any]: { number } } = {}
function JunctionShape.At(road: any, d: number): (number, number, number, number)
	local line = road.line
	local cum = cums[road]
	if not cum then
		cum = cumOf(line)
		cums[road] = cum
	end
	if road.closed then
		d %= cum[#cum]
	end
	local lo, hi = 1, #line - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if cum[mid] <= d then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local p, q = line[lo], line[lo + 1]
	local len = math.max(cum[lo + 1] - cum[lo], 1e-9)
	local ux, ua = (q[1] - p[1]) / len, (q[2] - p[2]) / len
	return p[1] + ux * (d - cum[lo]), p[2] + ua * (d - cum[lo]), ux, ua
end
local at = JunctionShape.At

local function along(road: any, x: number, a: number): (number, number)
	at(road, 0)
	local line, cum = road.line, cums[road]
	local best, bestD = math.huge, 0
	for k = 1, #line - 1 do
		local p, q = line[k], line[k + 1]
		local dx, da = q[1] - p[1], q[2] - p[2]
		local len = cum[k + 1] - cum[k]
		local t = math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / math.max(len * len, 1e-9), 0, 1)
		local e = (p[1] + dx * t - x) ^ 2 + (p[2] + da * t - a) ^ 2
		if e < best then
			best, bestD = e, cum[k] + len * t
		end
	end
	return bestD, cum[#cum]
end

local function inSkip(road: any, x: number, a: number): boolean
	local line = road.line
	local v = if math.abs(line[2][1] - line[1][1]) > math.abs(line[2][2] - line[1][2]) then x else a
	for _, s in road.skip or {} do
		if v >= s[1] - 1 and v <= s[2] + 1 then
			return true
		end
	end
	return false
end

-- The middle of downtown's own crossing near a point.
function JunctionShape.CityCentre(x: number, a: number): (number?, number?)
	local j = math.round((a - MapPlan.CityA0) / MapPlan.CityStep)
	if j < 0 or j >= MapPlan.CityStreets then
		return nil, nil
	end
	local ja = MapPlan.CityA0 + j * MapPlan.CityStep
	for _, xs in { MapPlan.CityAvenuesE, MapPlan.CityAvenuesW } do
		for _, cx in xs do
			if (cx - x) ^ 2 + (ja - a) ^ 2 < 75 * 75 then
				return cx, ja
			end
		end
	end
	return nil, nil
end

-- the straight bits of a road near a point: { px, pa, ux, ua, length, half, road, kind }
local function pieces(plan: any, r: number, x: number, a: number, list: { any })
	local road = plan.roads[r]
	local half = HALF[road.kind]
	if not half then
		return
	end
	local line = road.line
	for k = 1, #line - 1 do
		local p, q = line[k], line[k + 1]
		local dx, da = q[1] - p[1], q[2] - p[2]
		local len = math.sqrt(dx * dx + da * da)
		if len > 1e-6 then
			local t = math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / (len * len), 0, 1)
			if (p[1] + dx * t - x) ^ 2 + (p[2] + da * t - a) ^ 2 < (REACH + 60) ^ 2 then
				local s: any = { px = p[1], pa = p[2], ux = dx / len, ua = da / len, len = len, half = half, road = r }
				s.kind = road.kind
				-- a corner in the line gets a small overlap; a real end is cut square
				s.lo = if k > 1 or road.closed then -2 else 0
				s.hi = if k < #line - 1 or road.closed then len + 2 else len
				table.insert(list, s)
			end
		end
	end
end

local function hit(list: { any }, own: number, x: number, a: number, extra: number): any
	for _, s in list do
		if s.road ~= own then
			local rx, ra = x - s.px, a - s.pa
			local t = rx * s.ux + ra * s.ua
			if t > s.lo + 0.01 and t < s.hi - 0.01 then
				local h = if s.kind == "freeway" and extra > 0 then BARRIER else s.half
				if math.abs(rx * s.ua - ra * s.ux) < h - 0.01 then
					return s
				end
			end
		end
	end
	return nil
end

-- Follows a line `lat` off an arm's centre outward until it has left every other road.
local function clearFrom(
	road: any,
	own: number,
	d0: number,
	sign: number,
	lat: number,
	limit: number,
	list: { any },
	extra: number
): (number, any)
	local function test(d: number): any
		local x, a, ux, ua = at(road, d0 + sign * d)
		ux, ua = ux * sign, ua * sign
		return hit(list, own, x + ua * lat, a - ux * lat, extra)
	end
	local last, who = 0, nil :: any
	local d = 0
	while d <= limit do
		local s = test(d)
		if s then
			last, who = d, s
		elseif d - last > (if who then 12 else 36) then
			break
		end
		d += 3
	end
	if not who then
		return 0, nil
	end
	local lo, hi = last, last + 3
	for _ = 1, 8 do
		local mid = (lo + hi) / 2
		local s = test(mid)
		if s then
			lo, who = mid, s
		else
			hi = mid
		end
	end
	return hi, who
end

local cachedPlan: any = nil
local cached: { [string]: Arm } = {}
local byJunction: { { Arm } } = {}

local function build(plan: any)
	local roads, junctions = plan.roads, plan.junctions
	local stops: { [number]: { { d: number, j: number } } } = {}
	for i, j in junctions do
		byJunction[i] = {}
		for _, r in j.roads do
			local kind = roads[r].kind
			if kind == "street" or kind == "freeway" then
				stops[r] = stops[r] or {}
				table.insert(stops[r], { d = (along(roads[r], j.x, j.a)), j = i })
			end
		end
	end
	for r, list in stops do
		local road = roads[r]
		local _, total = along(road, 0, 0)
		table.sort(list, function(p, q)
			return p.d < q.d
		end)
		local n = #list
		for k = 1, n do
			local s = list[k]
			for _, sign in { 1, -1 } do
				local o = list[k + sign]
				local len = if o
					then math.abs(o.d - s.d)
					elseif road.closed and n > 1 then total - list[n].d + list[1].d
					else 0
				if not o and road.kind == "freeway" and not road.closed then
					len = if sign == 1 then total - s.d else s.d -- (it runs on to the beltway's bridge)
				end
				if len < (if road.kind == "freeway" then 40 else 2) then
					continue
				end
				local mx, ma = at(road, s.d + sign * len / 2)
				if road.kind == "street" and inSkip(road, mx, ma) then
					continue
				end
				local arm: Arm = {
					j = s.j,
					road = r,
					sign = sign,
					d = s.d,
					len = len,
					kind = road.kind,
					ended = not road.closed and math.min(s.d, total - s.d) <= 40,
					sides = {},
					line = 0,
				}
				cached[`{s.j}_{r}_{sign}`] = arm
				table.insert(byJunction[s.j], arm)
			end
		end
	end

	-- junctions beside each other share their roads
	local cell: { [number]: { number } } = {}
	local function key(x: number, a: number): number
		return math.floor(x / 150) * 100003 + math.floor(a / 150)
	end
	for i, j in junctions do
		local k = key(j.x, j.a)
		cell[k] = cell[k] or {}
		table.insert(cell[k], i)
	end

	for i, j in junctions do
		local arms = byJunction[i]
		local street, freeways, city = false, 0, false
		for _, r in j.roads do
			local kind = roads[r].kind
			street = street or kind == "street"
			city = city or kind == "city"
			freeways += if kind == "freeway" then 1 else 0
		end
		if city then
			local cx, ca = JunctionShape.CityCentre(j.x, j.a)
			for _, arm in arms do
				arm.city = true
				if cx and ca then
					local x, a, ux, ua = at(roads[arm.road], arm.d)
					local off = ((x - cx) * ux + (a - ca) * ua) * arm.sign
					arm.stop = math.max(41 - off, 0) -- downtown's stripes lie 32 from its middle
					arm.line = arm.stop :: number
				end
			end
			continue
		elseif not street and freeways < 2 then
			continue
		end
		local ways = #arms -- ways out, counting a junction so close that it is really the same one
		local used: { [number]: boolean } = {}
		for ix = -1, 1 do
			for ia = -1, 1 do
				for _, n in cell[key(j.x + ix * 150, j.a + ia * 150)] or {} do
					local o = junctions[n]
					if n == i or (o.x - j.x) ^ 2 + (o.a - j.a) ^ 2 < 130 * 130 then
						for _, r in o.roads do
							used[r] = true
						end
						if n ~= i and (o.x - j.x) ^ 2 + (o.a - j.a) ^ 2 < 60 * 60 then
							ways += 1
						end
					end
				end
			end
		end
		local list: { any } = {}
		for r in used do
			pieces(plan, r, j.x, j.a, list)
		end
		-- a bend: two streets that end here, square to each other
		local bend = #arms == 2
			and arms[1].road ~= arms[2].road
			and freeways == 0
			and MapPlan.SinAt(roads[arms[1].road], roads[arms[2].road], j.x, j.a) > 0.999
		for _, arm in arms do
			local road = roads[arm.road]
			local half = HALF[arm.kind]
			local limit = math.min(arm.len, REACH - 20)
			for _, side in { 1, -1 } do
				if bend then
					arm.sides[side] = { p = 28, f = WALK + 28, kind = "bend" }
					continue
				end
				local p, who = clearFrom(road, arm.road, arm.d, arm.sign, side * half, limit, list, 0)
				local s: Side = { p = p, f = p }
				if who then
					s.kind, s.road = who.kind, who.road
					local _, _, ux, ua = at(road, arm.d + arm.sign * p)
					ux, ua = ux * arm.sign, ua * arm.sign
					local nx, na = ua * side, -ux * side
					local vx, va = who.ux, who.ua
					if vx * nx + va * na < 0 then
						vx, va = -vx, -va
					end
					s.v = { vx, va }
					local angle = math.acos(math.clamp(ux * vx + ua * va, -1, 1))
					s.angle = math.deg(angle)
					if who.kind == "freeway" and arm.kind == "street" then
						s.pin = (clearFrom(road, arm.road, arm.d, arm.sign, side * half, limit, list, 1))
						s.pout = (clearFrom(road, arm.road, arm.d, arm.sign, side * (half + WALK), limit, list, 1))
						s.f = math.max(s.pin :: number, s.pout :: number)
					else
						s.f = p + WALK / math.tan(math.max(angle, 0.2) / 2)
					end
				end
				arm.sides[side] = s
			end
			if bend then
				arm.bend, arm.line = true, WALK + 28
				continue
			end
			local l, r = arm.sides[-1], arm.sides[1]
			local edge = math.max(l.p, r.p)
			if arm.kind == "freeway" then
				-- a stop line where streets cross, or where this freeway ends on another
				local meets = false
				for _, s in { l, r } do
					meets = meets or s.kind == "street" or (s.kind == "freeway" and arm.ended)
				end
				arm.line = edge + 2
				if meets and edge + 20 < arm.len then
					arm.stop = edge + 6
					arm.line = arm.stop :: number
				end
				continue
			end
			local z, sharp = 34, false
			for _, s in { l, r } do
				if s.kind == "freeway" then
					z = math.max(z, s.f + 5)
					sharp = sharp or math.sin(math.rad(s.angle :: number)) < 0.42
				elseif s.kind then
					z = math.max(z, s.p + 6, s.f - 6)
				end
			end
			if ways >= 3 then
				if not sharp and z < edge + 45 then
					arm.z = z
					arm.stop = z + 7
				else
					arm.stop = edge + 6
				end
				arm.line = arm.stop :: number
			else
				arm.line = edge
			end
		end
	end

	-- Squeezed between two junctions: give up the freeway end's stripes, then both, then all paint.
	local GAP = 10
	for r, list in stops do
		if roads[r].kind ~= "street" then
			continue
		end
		for k, s in list do
			local arm = cached[`{s.j}_{r}_1`]
			local nextStop = list[k + 1] or list[1]
			local other = cached[`{nextStop.j}_{r}_-1`]
			if not arm or not other or arm.city and other.city then
				continue
			end
			local function room(): boolean
				return arm.line + other.line + GAP <= arm.len
			end
			local function plain(it: Arm)
				if it.z then
					it.z = nil
					it.stop = math.max(it.sides[1].p, it.sides[-1].p) + 6
					it.line = it.stop :: number
				end
			end
			local function byFreeway(it: Arm): boolean
				return it.sides[1] ~= nil and (it.sides[1].kind == "freeway" or it.sides[-1].kind == "freeway")
			end
			local tight = arm.line + other.line + 40 > arm.len -- two crosswalks in a row look crowded
			for _, it in { arm, other } do
				if tight and byFreeway(it) then
					plain(it)
				end
			end
			for _, it in { arm, other } do
				if not room() then
					plain(it)
				end
			end
			if not room() then
				for _, it in { arm, other } do
					it.bare, it.z, it.stop = true, nil, nil
				end
			end
		end
	end
end

function JunctionShape.Load(plan: any)
	if cachedPlan ~= plan then
		cachedPlan, cached, byJunction = plan, {}, {}
		build(plan)
	end
end

-- The arm of junction `j` along road `r` (sign 1 = in the road's own direction).
function JunctionShape.Arm(plan: any, j: number, r: number, sign: number): Arm?
	JunctionShape.Load(plan)
	return cached[`{j}_{r}_{sign}`]
end

function JunctionShape.Arms(plan: any, j: number): { Arm }
	JunctionShape.Load(plan)
	return byJunction[j]
end

return JunctionShape
