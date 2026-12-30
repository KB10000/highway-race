--!strict
-- Abdur's map (2026-11-17, "Highway Race Map.pdf" = Nafis's approved blueprint
-- https://claude.ai/artifact/WNFXaRjmAb2vZGCsXLR2Du): every road, block and farm inside the beltway
-- as plain data in the network frame (x, a): world X = x, world Z = -a. Pure maths, no Roblox
-- types, so lune checks it: src/Abdur/Dev/tests/MapPlan.spec.luau (one connected network, no dead
-- ends, nothing overlapping). The server builds it: tools/roblox/BuildInterchanges (freeways),
-- Server/StreetBuilder (streets, lanes, junctions), Server/DistrictBuilder (blocks, farms, fields).
--
--   Beltway: straight A at x 0, straight B at x 12000, a 0..30000, curve radius 6000.
--   Rings round the centre (6000, 15000): inner 6100 x 1950 (round downtown), middle 11800 x 3850.
--   12 exits: a 3500 / 9000 / 15000 / 21000 / 26500 on both straights + both curve apexes. A radial
--   from every straight exit runs in to the inner ring (the a 3500 / 26500 pairs meet the apex
--   radials, which run on to the inner ring's tips); 4 cross links in the rural band.
--   Zones (ellipses from the centre out): downtown inside the inner ring, industrial 7600 x 2400,
--   hoods 10200 x 3300, towns 14000 x 4400 (a town boulevard runs round its edge), rural to the
--   beltway.
--   Streets: downtown continues the city grid (Nafis/City, CityLayout) out to the inner ring; a
--   400-stud grid fills everything between the inner ring and the town boulevard; farm lanes
--   in the rural band. Every street ends on another road (trimmed to its first / last junction,
--   then pruned until nothing dangles), so there are no dead ends by construction.

local MapPlan = {}

export type Pt = { number } -- { x, a }
export type Road = {
	name: string,
	-- beltway | bridge | ramp | apron | city (graph only: already in the place)
	-- freeway (BuildInterchanges) | street | lane (StreetBuilder)
	kind: string,
	width: number,
	line: { Pt },
	closed: boolean?,
	-- coordinate ranges of a straight road that already exist (the city's own streets): not built
	skip: { { number } }?,
}
export type Block = { zone: string, x0: number, a0: number, x1: number, a1: number }
export type Farm = { x: number, a: number, face: Pt, kind: string }
export type Junction = { x: number, a: number, roads: { number } }
export type Plan = {
	roads: { Road },
	junctions: { Junction },
	blocks: { Block },
	parks: { Block },
	fields: { Block },
	farms: { Farm },
	lots: { Farm }, -- single lots facing the middle ring (suburb frontage on the sides)
	exits: { { name: string, along: number, x: number, a: number, elevated: boolean, side: string } },
	interchanges: { Pt }, -- freeway crossroads (flyover stacks): no street within InterchangeZone
}

local CX, CA = 6000, 15000
local LA, R = 30000, 6000
MapPlan.Centre = { x = CX, a = CA }
MapPlan.Inner = { along = 6100, across = 1950 }
MapPlan.Middle = { along = 11800, across = 3850 }
MapPlan.Town = { along = 14000, across = 4400 }
MapPlan.ZoneEllipses = {
	Industrial = { along = 7600, across = 2400 },
	Hood = { along = 10200, across = 3300 },
	Suburb = { along = 14000, across = 4400 },
}
MapPlan.ExitAlongs = { 3500, 9000, 15000, 21000, 26500 }
-- Straight A is still raised (the old city's viaduct, Highway.GetElevation): exits there climb
-- from it and their bridges come down further in.
MapPlan.Viaduct = { 1848, 10296 }
MapPlan.ViaductHeight = 24
MapPlan.Widths = { freeway = 60, street = 80, lane = 30, city = 80, beltway = 180, bridge = 60, ramp = 34, apron = 60 }
MapPlan.StreetRoad = 56 -- asphalt of an 80-wide street; the rest is sidewalk
MapPlan.LaneRoad = 24
MapPlan.Grid = 400
-- Freeway crossroads (Springfield flyovers): no street, lane, block or field within the zone
-- radius, nor within the corridor width of either freeway out to the reach (the ramps run there).
MapPlan.InterchangeZone = 900
MapPlan.InterchangeReach = 1400
MapPlan.InterchangeCorridor = 190
-- The farmland spawn: Nafis's FuelStation_1 on straight A (Server/FuelStations), with a lane
-- from its back to the farm road.
MapPlan.FarmStation = { x = 42, a = 12500, laneA = 12535 } -- apron x 38..102, a +-48; shop in the middle
-- With exits on both straights now, the beltway's own furniture moves clear of their ramps:
-- the tunnel to a 16,900..18,100 on straight A, fuel station 2 from a 21,500 to 23,750.
MapPlan.Tunnel = { 16900, 18100 }
-- station 4 moved from 70000 (150 past the b 9000 exit: its entry ramp flew over the sign) to
-- halfway between the b 9000 and b 3500 exits (2026-11-18)
MapPlan.FuelAlongs = { 12500, 23750, 55000, 72600 }

-- Is beltway position `along` within `margin` of an exit? Callers sized `margin` for ramps that ran
-- 900 either side; the outside ramps now leave ~1190 out (smooth S-curves, 2026-11-18), so add 300.
function MapPlan.NearExit(along: number, margin: number): boolean
	local loop = 2 * 30000 + 2 * math.pi * 6000
	local curve = math.pi * 6000
	local alongs = {}
	for _, a in MapPlan.ExitAlongs do
		table.insert(alongs, a)
		table.insert(alongs, 30000 + curve + (30000 - a))
	end
	table.insert(alongs, 30000 + curve / 2)
	table.insert(alongs, 2 * 30000 + curve + curve / 2)
	for _, e in alongs do
		local d = (along - e) % loop
		if math.min(d, loop - d) < margin + 300 then
			return true
		end
	end
	return false
end

-- City grid (Shared/CityLayout, moved to the centre: OffsetX 6041, OffsetAlong 9000). World x of
-- avenue k on each side and a of cross street j; Server/StreetBuilder checks these against
-- CityLayout at start.
MapPlan.CityAvenuesE = { 6155, 6415, 6675, 6935, 7195 }
MapPlan.CityAvenuesW = { 5845, 5585, 5325, 5065, 4805 }
MapPlan.CityA0, MapPlan.CityStep, MapPlan.CityStreets = 12000, 200, 31
MapPlan.CityRect = { x0 = 4765, x1 = 7235, a0 = 11960, a1 = 18040 }

local function norm(x: number, a: number, along: number, across: number): number
	local u = (a - CA) / along
	local v = (x - CX) / across
	return math.sqrt(u * u + v * v)
end
MapPlan.Norm = norm

-- The street grid's land: inside the middle ring along the sides, out to the town boulevard
-- arcs at the rounded ends (beyond the a 3500 / 26500 radials); never inside the inner ring.
-- `inset` shrinks it (blocks keep off the edge roads).
local function urbanLand(x: number, a: number, inset: number): boolean
	local inner, middle, town = MapPlan.Inner, MapPlan.Middle, MapPlan.Town
	if norm(x, a, inner.along + inset, inner.across + inset) < 1 then
		return false
	end
	if norm(x, a, middle.along - inset, middle.across - inset) < 1 then
		return true
	end
	local ends = a < MapPlan.ExitAlongs[1] - inset or a > MapPlan.ExitAlongs[5] + inset
	return ends and norm(x, a, town.along - inset, town.across - inset) < 1
end
MapPlan.UrbanLand = urbanLand

-- Distance inside the beltway's centre line (negative outside).
function MapPlan.BeltDepth(x: number, a: number): number
	local ac = math.clamp(a, 0, LA)
	return R - math.sqrt((x - CX) ^ 2 + (a - ac) ^ 2)
end

-- Zone at (x, a): Downtown | Industrial | Hood | Ghetto | Suburb | Rural, nil outside the beltway.
function MapPlan.ZoneAt(x: number, a: number): string?
	if MapPlan.BeltDepth(x, a) < 0 then
		return nil
	end
	local z = MapPlan.ZoneEllipses
	if norm(x, a, MapPlan.Inner.along, MapPlan.Inner.across) < 1 then
		return "Downtown"
	elseif norm(x, a, z.Industrial.along, z.Industrial.across) < 1 then
		return "Industrial"
	elseif norm(x, a, z.Hood.along, z.Hood.across) < 1 then
		-- gangs hold two opposite quadrants
		return if (x < CX) == (a > CA) then "Ghetto" else "Hood"
	elseif norm(x, a, z.Suburb.along, z.Suburb.across) < 1 then
		return "Suburb"
	end
	return "Rural"
end

-------------------------------------------------------------------------------------------------
-- geometry

local function ellipseLine(along: number, across: number, steps: number): { Pt }
	local line = {}
	for k = 0, steps do
		local t = k / steps * math.pi * 2
		table.insert(line, { CX + across * math.sin(t), CA + along * math.cos(t) })
	end
	return line
end
MapPlan.EllipseLine = ellipseLine

-- Segment intersection: params (t on p1-p2, u on p3-p4) or nil.
local function segHit(p1: Pt, p2: Pt, p3: Pt, p4: Pt): (number?, number?)
	local d = (p2[1] - p1[1]) * (p4[2] - p3[2]) - (p2[2] - p1[2]) * (p4[1] - p3[1])
	if math.abs(d) < 1e-9 then
		return nil, nil
	end
	local t = ((p3[1] - p1[1]) * (p4[2] - p3[2]) - (p3[2] - p1[2]) * (p4[1] - p3[1])) / d
	local u = ((p3[1] - p1[1]) * (p2[2] - p1[2]) - (p3[2] - p1[2]) * (p2[1] - p1[1])) / d
	if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
		return t, u
	end
	return nil, nil
end

local function segDist(p: Pt, a: Pt, b: Pt): number
	local dx, da = b[1] - a[1], b[2] - a[2]
	local len2 = dx * dx + da * da
	local t = if len2 > 0 then math.clamp(((p[1] - a[1]) * dx + (p[2] - a[2]) * da) / len2, 0, 1) else 0
	local qx, qa = a[1] + dx * t - p[1], a[2] + da * t - p[2]
	return math.sqrt(qx * qx + qa * qa)
end
MapPlan.SegDist = segDist

-- Spatial hash of road segments.
local CELL = 250
type Seg = { road: number, i: number, p: Pt, q: Pt }
type Hash = { cells: { [number]: { Seg } } }
local function key(cx: number, ca: number): number
	return (cx + 1000) * 4096 + (ca + 1000)
end
local function newHash(): Hash
	return { cells = {} }
end
local function hashRoad(hash: Hash, roads: { Road }, index: number)
	local line = roads[index].line
	for i = 1, #line - 1 do
		local p, q = line[i], line[i + 1]
		local seg: Seg = { road = index, i = i, p = p, q = q }
		for cx = math.floor(math.min(p[1], q[1]) / CELL), math.floor(math.max(p[1], q[1]) / CELL) do
			for ca = math.floor(math.min(p[2], q[2]) / CELL), math.floor(math.max(p[2], q[2]) / CELL) do
				local k = key(cx, ca)
				local list = hash.cells[k]
				if not list then
					list = {}
					hash.cells[k] = list
				end
				table.insert(list, seg)
			end
		end
	end
end
local function unhashRoad(hash: Hash, index: number)
	for _, list in hash.cells do
		for i = #list, 1, -1 do
			if list[i].road == index then
				table.remove(list, i)
			end
		end
	end
end
-- Segments near (x, a) within `r` (each may come back more than once).
local function near(hash: Hash, x: number, a: number, r: number): { Seg }
	local out = {}
	for cx = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
		for ca = math.floor((a - r) / CELL), math.floor((a + r) / CELL) do
			local list = hash.cells[key(cx, ca)]
			if list then
				for _, s in list do
					table.insert(out, s)
				end
			end
		end
	end
	return out
end

-------------------------------------------------------------------------------------------------
-- roads

local function bezier(p0: Pt, c1: Pt, c2: Pt, p3: Pt, steps: number): { Pt }
	local line = {}
	for k = 0, steps do
		local t = k / steps
		local u = 1 - t
		local b0, b1, b2, b3 = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
		table.insert(line, {
			p0[1] * b0 + c1[1] * b1 + c2[1] * b2 + p3[1] * b3,
			p0[2] * b0 + c1[2] * b1 + c2[2] * b2 + p3[2] * b3,
		})
	end
	return line
end
local function extend(line: { Pt }, by: number)
	local function out(p: Pt, q: Pt): Pt
		local dx, da = p[1] - q[1], p[2] - q[2]
		local len = math.sqrt(dx * dx + da * da)
		return { p[1] + dx / len * by, p[2] + da / len * by }
	end
	line[1] = out(line[1], line[2])
	line[#line] = out(line[#line], line[#line - 1])
end

-- Beltway centre point and inward normal for an exit.
local function exitFrame(side: string, a: number): (Pt, Pt)
	if side == "A" then
		return { 0, a }, { 1, 0 }
	elseif side == "B" then
		return { 2 * R, a }, { -1, 0 }
	elseif side == "C1" then -- curve 1 apex (a 36000), inward = -a
		return { CX, LA + R }, { 0, -1 }
	end
	return { CX, -R }, { 0, 1 } -- curve 2 apex (a -6000)
end

local function fixedRoads(): ({ Road }, { any })
	local roads: { Road } = {}
	local W = MapPlan.Widths
	local function add(name: string, kind: string, line: { Pt }, closed: boolean?)
		table.insert(roads, { name = name, kind = kind, width = (W :: any)[kind], line = line, closed = closed })
	end
	-- Beltway (graph only), along its median (lateral -41).
	do
		local line = {}
		local m = 41
		for a = 0, LA, 1000 do
			table.insert(line, { -m, a })
		end
		for k = 1, 24 do
			local t = k / 24 * math.pi
			table.insert(line, { CX - (R + m) * math.cos(t), LA + (R + m) * math.sin(t) })
		end
		for a = LA - 1000, 0, -1000 do
			table.insert(line, { 2 * R + m, a })
		end
		for k = 1, 24 do
			local t = k / 24 * math.pi
			table.insert(line, { CX + (R + m) * math.cos(t), -(R + m) * math.sin(t) })
		end
		add("Beltway", "beltway", line, true)
	end

	-- Exits, sorted by beltway along (BuildInterchanges names them Exit1..Exit12 in this order).
	local curve = math.pi * R
	local exits = {}
	for _, a in MapPlan.ExitAlongs do
		local elevated = a + 900 > MapPlan.Viaduct[1] and a - 900 < MapPlan.Viaduct[2]
		table.insert(exits, { side = "A", a = a, along = a, elevated = elevated })
		table.insert(exits, { side = "B", a = a, along = LA + curve + (LA - a), elevated = false })
	end
	table.insert(exits, { side = "C1", a = LA + R, along = LA + curve / 2, elevated = false })
	table.insert(exits, { side = "C2", a = -R, along = 2 * LA + curve + curve / 2, elevated = false })
	table.sort(exits, function(p, q)
		return p.along < q.along
	end)

	local inner, middle = MapPlan.Inner, MapPlan.Middle
	for index, e in exits do
		local name = `Exit{index}`
		e.name = name
		local base, n = exitFrame(e.side, e.a)
		local t = { -n[2], n[1] }
		local function p(along: number, lat: number): Pt
			if e.side == "C1" or e.side == "C2" then
				-- on the curve: beltway frame round the curve's centre
				local c = if e.side == "C1" then LA else 0
				local s = if e.side == "C1" then 1 else -1
				local th = along / R
				local rad = R - lat
				return { CX + rad * math.sin(th), c + s * rad * math.cos(th) }
			end
			return { base[1] + t[1] * along + n[1] * lat, base[2] + t[2] * along + n[2] * lat }
		end
		local bridgeEnd = if e.elevated then 1100 else 820
		e.bridgeEnd = bridgeEnd
		local start = p(0, bridgeEnd)
		e.x, e.a = start[1], start[2]
		add(name .. "_Bridge", "bridge", { p(0, -278), start })
		add(name .. "_Ramp1", "ramp", { p(-900, 31), p(-15, 300) })
		add(name .. "_Ramp2", "ramp", { p(15, 300), p(900, 31) })
		add(name .. "_Ramp3", "ramp", { p(1183, -113), p(12, -278) }) -- BuildInterchanges: an S-curve out to -694
		add(name .. "_Ramp4", "ramp", { p(-12, -278), p(-1183, -113) })
		-- Radial: straight in from the bridge.
		local target: Pt
		if e.side == "C1" then
			target = { CX, CA + inner.along }
		elseif e.side == "C2" then
			target = { CX, CA - inner.along }
		else
			local off = e.a - CA
			local s = if e.side == "A" then -1 else 1
			if math.abs(off) < inner.along then
				target = { CX + s * inner.across * math.sqrt(1 - (off / inner.along) ^ 2), e.a }
			else
				target = { CX, e.a } -- the a 3500 / 26500 pairs meet the apex radial on the centre line
			end
		end
		local line = { start, target }
		local dx, da = target[1] - start[1], target[2] - start[2]
		local len = math.sqrt(dx * dx + da * da)
		line[2] = { target[1] + dx / len * 25, target[2] + da / len * 25 }
		add(name .. "_Radial", "freeway", line)
	end
	MapPlan._exits = exits

	add("InnerRing", "freeway", ellipseLine(inner.along, inner.across, 240), true)
	add("MiddleRing", "freeway", ellipseLine(middle.along, middle.across, 240), true)
	-- Cross links between neighbouring radials (blueprint: two beside each straight).
	local function link(name: string, x: number, bow: number, a0: number, a1: number)
		local m = (a0 + a1) / 2
		local line = bezier({ x, a0 }, { bow, m }, { bow, m }, { x, a1 }, 40)
		extend(line, 25)
		add(name, "freeway", line)
	end
	link("Link_A_3500_9000", 1600, 2700, 3500, 9000)
	link("Link_A_15000_21000", 1600, 2700, 15000, 21000)
	link("Link_B_9000_15000", 10400, 9300, 9000, 15000)
	link("Link_B_21000_26500", 10400, 9300, 21000, 26500)

	-- The farmland fuel station's apron (graph only: Server/FuelStations builds it off the beltway).
	local fs = MapPlan.FarmStation
	add("FarmStationApron", "apron", { { 20, fs.a - 200 }, { fs.x + 60, fs.a }, { 20, fs.a + 200 } })

	-- The city's own streets (graph only).
	local cr = MapPlan.CityRect
	for k, x in MapPlan.CityAvenuesE do
		add(`CityAvenueE{k - 1}`, "city", { { x, cr.a0 }, { x, cr.a1 } })
	end
	for k, x in MapPlan.CityAvenuesW do
		add(`CityAvenueW{k - 1}`, "city", { { x, cr.a0 }, { x, cr.a1 } })
	end
	for j = 0, MapPlan.CityStreets - 1 do
		local a = MapPlan.CityA0 + j * MapPlan.CityStep
		add(`CityStreetW{j}`, "city", { { cr.x0, a }, { MapPlan.CityAvenuesW[1] + 40, a } })
		add(`CityStreetE{j}`, "city", { { MapPlan.CityAvenuesE[1] - 40, a }, { cr.x1, a } })
	end
	-- Town boulevard round the urban zones, at each rounded end (beyond the a 3500 / 26500
	-- radials, which it meets). Along the sides the blueprint's cross links bow right across the
	-- town ellipse at shallow angles, so there the links, the middle ring and the radials are
	-- the edge roads instead (a full ring would graze the links).
	local town = MapPlan.Town
	for _, spec in { { "TownBoulevardNorth", 3500, -1 }, { "TownBoulevardSouth", LA - 3500, 1 } } do
		local name, limit, side = spec[1], spec[2], spec[3]
		local line = {}
		local steps = 160
		for k = 0, steps do
			-- from the west crossing of the radial round the tip to the east one
			local off = (limit - CA) / town.along
			local t0 = math.acos(math.clamp(off, -1, 1))
			local t = if side < 0 then t0 + (math.pi - t0) * 2 * k / steps else -t0 + 2 * t0 * k / steps
			table.insert(line, { CX - town.across * math.sin(t), CA + town.along * math.cos(t) })
		end
		extend(line, 25)
		add(name, "street", line)
	end
	return roads, exits
end

-- Candidate straight streets: { name, kind, p, q, allow(x, a) -> boolean, skip }.
type Candidate = {
	name: string,
	kind: string,
	p: Pt,
	q: Pt,
	allow: (number, number) -> boolean,
	skip: { { number } }?,
}

local function candidates(): { Candidate }
	local list: { Candidate } = {}
	local inner, town = MapPlan.Inner, MapPlan.Town
	local function inInner(x: number, a: number): boolean
		return norm(x, a, inner.along, inner.across) < 1
	end
	local function urban(x: number, a: number): boolean
		return urbanLand(x, a, 0)
	end
	local function rural(x: number, a: number): boolean
		return not urbanLand(x, a, 0) and norm(x, a, inner.along, inner.across) > 1 and MapPlan.BeltDepth(x, a) > 300
	end
	local cr = MapPlan.CityRect
	-- Downtown: avenues (the city's, the centre boulevard, one more each side) ring to ring.
	local avenues = { 6000, 7455, 4545 }
	for _, x in MapPlan.CityAvenuesE do
		table.insert(avenues, x)
	end
	for _, x in MapPlan.CityAvenuesW do
		table.insert(avenues, x)
	end
	for _, x in avenues do
		local isCity = x ~= 6000 and x ~= 7455 and x ~= 4545
		table.insert(list, {
			name = if x == 6000 then "Boulevard" else `DowntownAvenue{x}`,
			kind = "street",
			p = { x, CA - inner.along - 40 },
			q = { x, CA + inner.along + 40 },
			allow = inInner,
			skip = if isCity then { { cr.a0, cr.a1 } } else nil,
		})
	end
	-- Downtown cross streets: every city cross street crosses the centre strip; every other one
	-- runs on out to the inner ring; more in the two caps past the grid's ends.
	for j = 0, MapPlan.CityStreets - 1 do
		local a = MapPlan.CityA0 + j * MapPlan.CityStep
		if j % 2 == 0 then
			table.insert(list, {
				name = `DowntownStreet{a}`,
				kind = "street",
				p = { CX - inner.across - 40, a },
				q = { CX + inner.across + 40, a },
				allow = inInner,
				skip = {
					{ cr.x0, MapPlan.CityAvenuesW[1] + 40 },
					{ MapPlan.CityAvenuesE[1] - 40, cr.x1 },
				},
			})
		else
			table.insert(list, {
				name = `StripStreet{a}`,
				kind = "street",
				p = { MapPlan.CityAvenuesW[1] - 10, a },
				q = { MapPlan.CityAvenuesE[1] + 10, a },
				allow = inInner,
			})
		end
	end
	for a = 9300, 11700, 300 do
		for _, aa in { a, 2 * CA - a } do
			table.insert(list, {
				name = `CapStreet{aa}`,
				kind = "street",
				p = { CX - inner.across - 40, aa },
				q = { CX + inner.across + 40, aa },
				allow = inInner,
			})
		end
	end
	-- The 400-stud grid between the inner ring and the town boulevard (none on top of a radial).
	local G = MapPlan.Grid
	for x = CX + G / 2 - G * 12, CX + G * 12, G do
		if x > CX - town.across and x < CX + town.across then
			table.insert(list, {
				name = `GridX{x}`,
				kind = "street",
				p = { x, CA - town.along - 40 },
				q = { x, CA + town.along + 40 },
				allow = urban,
			})
		end
	end
	for a = CA + G / 2 - G * 40, CA + G * 40, G do
		local clear = a > CA - town.along and a < CA + town.along
		for _, r in MapPlan.ExitAlongs do
			if math.abs(a - r) < 150 then
				clear = false
			end
		end
		if clear then
			table.insert(list, {
				name = `GridA{a}`,
				kind = "street",
				p = { CX - town.across - 40, a },
				q = { CX + town.across + 40, a },
				allow = urban,
			})
		end
	end
	-- Rural: a farm road beside each straight (between the bridges' feet and the town boulevard),
	-- lanes across the wide bits, and a loop of lanes in each rounded end.
	for _, x in { 1250, 2 * R - 1250 } do
		table.insert(list, { name = `FarmRoad{x}`, kind = "lane", p = { x, 3300 }, q = { x, 26700 }, allow = rural })
	end
	for _, a in { 6250, 23750 } do
		for _, side in { -1, 1 } do
			local x0 = CX + side * (CX - 1150)
			local x1 = CX + side * 2000
			table.insert(
				list,
				{ name = `FarmLane{a}_{side}`, kind = "lane", p = { x0, a }, q = { x1, a }, allow = rural }
			)
		end
	end
	for _, ends in { { -2500, 5000 }, { LA + 2500, LA - 5000 } } do
		local far, toward = ends[1], ends[2]
		for _, x in { 3000, 2 * R - 3000 } do
			table.insert(list, {
				name = `EndLane{x}_{far}`,
				kind = "lane",
				p = { x, far - (if far < 0 then 60 else -60) },
				q = { x, toward },
				allow = rural,
			})
		end
		table.insert(
			list,
			{ name = `EndLane_{far}`, kind = "lane", p = { 2900, far }, q = { 2 * R - 2900, far }, allow = rural }
		)
	end
	local fs = MapPlan.FarmStation
	table.insert(list, {
		name = "FarmStationLane",
		kind = "lane",
		p = { fs.x + 20, fs.laneA },
		q = { 1400, fs.laneA },
		allow = function(x: number, _a: number): boolean
			return x > fs.x
		end,
	})
	return list
end

-- Junction kinds: which pairs of road kinds meet at grade (everything else passes over / apart).
local GRAPH_ONLY = { beltway = true, bridge = true, ramp = true, apron = true, city = true }
local function meets(k1: string, k2: string): boolean
	if (k1 == "bridge" and k2 == "beltway") or (k2 == "bridge" and k1 == "beltway") then
		return false -- the bridge flies over the beltway
	end
	return true
end
MapPlan.GraphOnly = GRAPH_ONLY

-- Builds the plan (cached).
local cached: Plan? = nil
function MapPlan.Get(): Plan
	if cached then
		return cached
	end
	local roads, exits = fixedRoads()
	local fixedCount = #roads
	local hash = newHash()
	for i = 1, #roads do
		hashRoad(hash, roads, i)
	end
	local cands = candidates()
	-- 0. Interchange zones (Abdur 2026-11-25, Springfield flyovers): round every crossroads of two
	--    freeways that both run on through it, no street or lane may exist, so the freeways have
	--    room to fly over each other (tools/roblox/Flyovers). Streets end at the zone's edge.
	local zones: { Pt } = {}
	local zoneSegs: { { { Pt } } } = {}
	local CORRIDOR_LEN, CORRIDOR_W = MapPlan.InterchangeReach, MapPlan.InterchangeCorridor
	do
		local fw: { Road } = {}
		for _, r in roads do
			if r.kind == "freeway" then
				table.insert(fw, r)
			end
		end
		local function interior(r: Road, x: number, a: number): boolean
			if r.closed then
				return true
			end
			for _, e in { r.line[1], r.line[#r.line] } do
				if (e[1] - x) ^ 2 + (e[2] - a) ^ 2 < 150 * 150 then
					return false
				end
			end
			return true
		end
		for i = 1, #fw do
			for k = i + 1, #fw do
				local l1, l2 = fw[i].line, fw[k].line
				for s = 1, #l1 - 1 do
					for u = 1, #l2 - 1 do
						local t = segHit(l1[s], l1[s + 1], l2[u], l2[u + 1])
						if t then
							local x = l1[s][1] + (l1[s + 1][1] - l1[s][1]) * t
							local a = l1[s][2] + (l1[s + 1][2] - l1[s][2]) * t
							local dup = false
							for _, z in zones do
								if (z[1] - x) ^ 2 + (z[2] - a) ^ 2 < 300 * 300 then
									dup = true
								end
							end
							if not dup and interior(fw[i], x, a) and interior(fw[k], x, a) then
								table.insert(zones, { x, a })
								-- the corridors: both freeways' segments near the crossing
								local segs = {}
								for _, line in { l1, l2 } do
									for n = 1, #line - 1 do
										if segDist({ x, a }, line[n], line[n + 1]) < CORRIDOR_LEN then
											table.insert(segs, { line[n], line[n + 1] })
										end
									end
								end
								table.insert(zoneSegs, segs)
							end
						end
					end
				end
			end
		end
	end
	-- Is plan point p inside a zone (pad = extra margin)?
	local function zonePoint(p: Pt, pad: number): boolean
		for zi, z in zones do
			local d2 = (p[1] - z[1]) ^ 2 + (p[2] - z[2]) ^ 2
			if d2 < (MapPlan.InterchangeZone + pad) ^ 2 then
				return true
			end
			if d2 < (CORRIDOR_LEN + pad) ^ 2 then
				for _, s in zoneSegs[zi] do
					if segDist(p, s[1], s[2]) < CORRIDOR_W + pad then
						return true
					end
				end
			end
		end
		return false
	end
	local function inZone(p: Pt, q: Pt): boolean
		local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
		local n = math.max(1, math.ceil(len / 25))
		for k = 0, n do
			local t = k / n
			if zonePoint({ p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t }, 0) then
				return true
			end
		end
		return false
	end
	-- 1. Cut every candidate at its crossings with every road and every other candidate, keep
	--    the stretches inside its zone, merge them into runs between junctions.
	local candRoads: { Road } = {}
	for _, c in cands do
		table.insert(
			candRoads,
			{ name = c.name, kind = c.kind, width = (MapPlan.Widths :: any)[c.kind], line = { c.p, c.q } }
		)
	end
	local all: { Road } = table.clone(roads)
	for _, r in candRoads do
		table.insert(all, r)
	end
	local runs: { Road } = {}
	for ci, c in cands do
		local hits = {}
		local function hitWith(line: { Pt }, other: Candidate?)
			for i = 1, #line - 1 do
				local t = segHit(c.p, c.q, line[i], line[i + 1])
				if t then
					-- another candidate only counts where it will exist itself
					local x, a = c.p[1] + (c.q[1] - c.p[1]) * t, c.p[2] + (c.q[2] - c.p[2]) * t
					if not other or other.allow(x, a) then
						table.insert(hits, t)
					end
				end
			end
		end
		for ri, r in all do
			if ri ~= fixedCount + ci and not (r.kind == "beltway" or r.kind == "bridge" or r.kind == "ramp") then
				hitWith(r.line, if ri > fixedCount then cands[ri - fixedCount] else nil)
			end
		end
		table.sort(hits)
		local dx, da = c.q[1] - c.p[1], c.q[2] - c.p[2]
		local function at(t: number): Pt
			return { c.p[1] + dx * t, c.p[2] + da * t }
		end
		local runStart: number? = nil
		local runEnd = 0
		local part = 0
		local function flush()
			if runStart then
				local a, b = at(runStart), at(runEnd)
				if math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) >= 100 then
					part += 1
					local stops = {}
					for _, t in hits do
						if t >= runStart - 1e-9 and t <= runEnd + 1e-9 then
							table.insert(stops, at(t))
						end
					end
					table.insert(
						runs,
						{
							name = if part == 1 then c.name else `{c.name}_{part}`,
							kind = c.kind,
							width = (MapPlan.Widths :: any)[c.kind],
							line = { a, b },
							skip = c.skip,
							stops = stops,
						} :: any
					)
				end
			end
			runStart = nil
		end
		for k = 1, #hits - 1 do
			local t0, t1 = hits[k], hits[k + 1]
			if t1 - t0 > 1e-6 then
				local m = at((t0 + t1) / 2)
				if c.allow(m[1], m[2]) and not inZone(at(t0), at(t1)) then
					if not runStart then
						runStart = t0
					end
					runEnd = t1
				else
					flush()
				end
			end
		end
		flush()
	end

	-- 2. Prune: drop runs that ride alongside another road (closer than both half-widths for
	--    longer than a crossing would be) or whose ends don't land on another road. Repeat until
	--    nothing changes.
	for _, r in runs do
		table.insert(roads, r)
		hashRoad(hash, roads, #roads)
	end
	local alive: { [number]: boolean } = {}
	for i = fixedCount + 1, #roads do
		alive[i] = true
	end
	local function endOk(i: number, p: Pt): boolean
		local mine = roads[i]
		for _, s in near(hash, p[1], p[2], 120) do
			if s.road ~= i and (s.road <= fixedCount or alive[s.road]) then
				local other = roads[s.road]
				if meets(mine.kind, other.kind) and segDist(p, s.p, s.q) <= other.width / 2 + 6 then
					return true
				end
			end
		end
		return false
	end
	local function crowded(i: number): boolean
		local r = roads[i]
		local p, q = r.line[1], r.line[2]
		local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
		local close: { [number]: number } = {}
		local step = 10
		for d = 0, len, step do
			local t = d / len
			local x, a = p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t
			local seen: { [number]: boolean } = {}
			for _, s in near(hash, x, a, 140) do
				if s.road ~= i and not seen[s.road] and (s.road <= fixedCount or alive[s.road]) then
					local other = roads[s.road]
					-- a street carrying on through the city's own (its skip range) isn't crowding it
					local continues = r.skip ~= nil and other.kind == "city"
					if not continues and segDist({ x, a }, s.p, s.q) < (r.width + other.width) / 2 + 10 then
						seen[s.road] = true
						close[s.road] = (close[s.road] or 0) + step
					end
				end
			end
		end
		for j, length in close do
			local limit = 2 * (r.width + roads[j].width) + 20
			if length > limit then
				return true
			end
		end
		return false
	end
	local changed = true
	local rounds = 0
	while changed and rounds < 20 do
		changed = false
		rounds += 1
		for i = fixedCount + 1, #roads do
			if alive[i] then
				local r = roads[i]
				-- an end that meets its road at a shallow angle (under ~31 degrees) would slide
				-- along it: cut the run back to its previous junction
				local stops = (r :: any).stops
				for e = 1, 2 do
					local p = r.line[if e == 1 then 1 else 2]
					local shallow = false
					for _, sg in near(hash, p[1], p[2], 120) do
						if sg.road ~= i and (sg.road <= fixedCount or alive[sg.road]) then
							local other = roads[sg.road]
							local sn = if segDist(p, sg.p, sg.q) <= other.width / 2 + 25
								then MapPlan.SinAt(r, other, p[1], p[2])
								else 1
							-- (sin near 0 = the same street carrying straight on, e.g. into the city's own)
							if
								other.kind ~= "city"
								and sn > 0.05
								and sn < (if other.kind == "freeway" then 0.52 else 0.42)
							then
								shallow = true
							end
							-- a last bit this short, slanted into another street, only leaves a sliver of an island
							if other.kind == "street" and sn > 0.05 and sn < 0.9 and stops and #stops >= 3 then
								local s1, s2 =
									stops[if e == 1 then 1 else #stops], stops[if e == 1 then 2 else #stops - 1]
								if (s1[1] - s2[1]) ^ 2 + (s1[2] - s2[2]) ^ 2 < 140 * 140 then
									shallow = true
								end
							end
							-- an end squeezed against a second freeway (a junction cluster: a radial
							-- joining the ring right beside it) also steps back
							if other.kind == "freeway" and not other.closed then
								for _, fe in { other.line[1], other.line[#other.line] } do
									local d = math.sqrt((fe[1] - p[1]) ^ 2 + (fe[2] - p[2]) ^ 2)
									if d > 8 and d < (r.width + other.width) / 2 + 30 then
										shallow = true
									end
								end
							end
						end
					end
					if shallow and stops and #stops >= 3 then
						if e == 1 then
							table.remove(stops, 1)
							r.line[1] = stops[1]
						else
							table.remove(stops, #stops)
							r.line[2] = stops[#stops]
						end
						unhashRoad(hash, i)
						hashRoad(hash, roads, i)
						changed = true
					end
				end
				local len = math.sqrt((r.line[2][1] - r.line[1][1]) ^ 2 + (r.line[2][2] - r.line[1][2]) ^ 2)
				if
					len < 100
					or not endOk(i, r.line[1])
					or not endOk(i, r.line[#r.line])
					or (rounds == 1 and crowded(i))
				then
					alive[i] = false
					unhashRoad(hash, i)
					changed = true
				end
			end
		end
	end
	local final: { Road } = {}
	for i = 1, fixedCount do
		table.insert(final, roads[i])
	end
	for i = fixedCount + 1, #roads do
		if alive[i] then
			table.insert(final, roads[i])
		end
	end
	roads = final
	hash = newHash()
	for i = 1, #roads do
		hashRoad(hash, roads, i)
	end

	-- 3. Junctions: every at-grade meeting (crossing or an end on another road), merged within 30.
	local junctions: { Junction } = {}
	local function addJunction(x: number, a: number, r1: number, r2: number)
		for _, j in junctions do
			if math.abs(j.x - x) < 30 and math.abs(j.a - a) < 30 then
				for _, r in { r1, r2 } do
					if not table.find(j.roads, r) then
						table.insert(j.roads, r)
					end
				end
				return
			end
		end
		table.insert(junctions, { x = x, a = a, roads = { r1, r2 } })
	end
	for i, r in roads do
		local line = r.line
		for k = 1, #line - 1 do
			local p, q = line[k], line[k + 1]
			local seen = {}
			local mx, ma = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
			local reach = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2) / 2 + 10
			for _, s in near(hash, mx, ma, reach) do
				if s.road > i and not seen[s] and meets(r.kind, roads[s.road].kind) then
					seen[s] = true
					local t = segHit(p, q, s.p, s.q)
					if t then
						addJunction(p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t, i, s.road)
					end
				end
			end
		end
		if not r.closed then
			for _, e in { line[1], line[#line] } do
				for _, s in near(hash, e[1], e[2], 120) do
					local other = roads[s.road]
					if s.road ~= i and meets(r.kind, other.kind) and segDist(e, s.p, s.q) <= other.width / 2 + 6 then
						addJunction(e[1], e[2], i, s.road)
					end
				end
			end
		end
	end

	-- 4. Land: blocks between streets (urban zones), parks where a block won't fit, fields and
	--    farms in the rural band.
	-- Does a rect touch an interchange zone (the flyover ramps need the land)?
	local function zoneRect(x0: number, a0: number, x1: number, a1: number): boolean
		for zi, z in zones do
			local nx, na = math.clamp(z[1], x0, x1), math.clamp(z[2], a0, a1)
			local d2 = (nx - z[1]) ^ 2 + (na - z[2]) ^ 2
			if d2 < (MapPlan.InterchangeZone + 100) ^ 2 then
				return true
			end
			if d2 < (CORRIDOR_LEN + 100) ^ 2 then
				for _, s in zoneSegs[zi] do
					local p, q = s[1], s[2]
					local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
					local n = math.max(1, math.ceil(len / 25))
					for k = 0, n do
						local px, pa = p[1] + (q[1] - p[1]) * k / n, p[2] + (q[2] - p[2]) * k / n
						if (px - z[1]) ^ 2 + (pa - z[2]) ^ 2 < CORRIDOR_LEN ^ 2 then
							local cx2, ca2 = math.clamp(px, x0, x1), math.clamp(pa, a0, a1)
							if (cx2 - px) ^ 2 + (ca2 - pa) ^ 2 < (CORRIDOR_W + 40) ^ 2 then
								return true
							end
						end
					end
				end
			end
		end
		return false
	end
	local function clear(x0: number, a0: number, x1: number, a1: number, pad: number): boolean
		if zoneRect(x0, a0, x1, a1) then
			return false
		end
		-- no road centre line within its half-width + pad of the rect
		local cx, ca = (x0 + x1) / 2, (a0 + a1) / 2
		local reach = math.sqrt((x1 - x0) ^ 2 + (a1 - a0) ^ 2) / 2 + 160
		for _, s in near(hash, cx, ca, reach) do
			local w = roads[s.road].width / 2 + pad
			-- segment vs inflated rect: clip the segment to the rect grown by w
			local ex0, ex1, ea0, ea1 = x0 - w, x1 + w, a0 - w, a1 + w
			local px, pa = s.p[1], s.p[2]
			local dx, da = s.q[1] - px, s.q[2] - pa
			local t0, t1 = 0, 1
			local ok = true
			for _, edge in { { -dx, px - ex0 }, { dx, ex1 - px }, { -da, pa - ea0 }, { da, ea1 - pa } } do
				local pp, qq = edge[1], edge[2]
				if math.abs(pp) < 1e-9 then
					if qq < 0 then
						ok = false
						break
					end
				else
					local r = qq / pp
					if pp < 0 then
						t0 = math.max(t0, r)
					else
						t1 = math.min(t1, r)
					end
					if t0 > t1 then
						ok = false
						break
					end
				end
			end
			if ok then
				return false
			end
		end
		return true
	end
	MapPlan._clear = clear

	local blocks: { Block } = {}
	local parks: { Block } = {}
	local inner = MapPlan.Inner
	local cr = MapPlan.CityRect
	local function corners(x0: number, a0: number, x1: number, a1: number, test: (number, number) -> boolean): boolean
		return test(x0, a0) and test(x1, a0) and test(x0, a1) and test(x1, a1)
	end
	local function cells(xs: { number }, as: { number }, test: (number, number) -> boolean, skipCity: boolean)
		table.sort(xs)
		table.sort(as)
		for i = 1, #xs - 1 do
			for j = 1, #as - 1 do
				local x0, x1, a0, a1 = xs[i], xs[i + 1], as[j], as[j + 1]
				local mx, ma = (x0 + x1) / 2, (a0 + a1) / 2
				if test(mx, ma) and not (skipCity and mx > cr.x0 and mx < cr.x1 and ma > cr.a0 and ma < cr.a1) then
					local b0, b1, c0, c1 = x0 + 44, x1 - 44, a0 + 44, a1 - 44
					if b1 - b0 >= 60 and c1 - c0 >= 60 then
						local zone = MapPlan.ZoneAt(mx, ma) or "Rural"
						if corners(b0, c0, b1, c1, test) and clear(b0, c0, b1, c1, 2) then
							table.insert(blocks, { zone = zone, x0 = b0, a0 = c0, x1 = b1, a1 = c1 })
						elseif not zoneRect(x0, a0, x1, a1) then
							table.insert(parks, { zone = zone, x0 = x0, a0 = a0, x1 = x1, a1 = a1 })
						end
					end
				end
			end
		end
	end
	-- downtown
	do
		local xs = { 4545, 6000, 7455, CX - inner.across, CX + inner.across }
		for _, x in MapPlan.CityAvenuesE do
			table.insert(xs, x)
		end
		for _, x in MapPlan.CityAvenuesW do
			table.insert(xs, x)
		end
		local as = { CA - inner.along, CA + inner.along }
		for a = 9300, 11700, 300 do
			table.insert(as, a)
			table.insert(as, 2 * CA - a)
		end
		for j = 0, MapPlan.CityStreets - 1, 2 do
			table.insert(as, MapPlan.CityA0 + j * MapPlan.CityStep)
		end
		cells(xs, as, function(x, a)
			return norm(x, a, inner.along - 44, inner.across - 44) < 1
		end, true)
	end
	-- the urban grid
	do
		local G = MapPlan.Grid
		local xs, as = { CX }, {}
		for x = CX + G / 2 - G * 12, CX + G * 12, G do
			table.insert(xs, x)
		end
		for a = CA + G / 2 - G * 40, CA + G * 40, G do
			local clearOfRadial = true
			for _, r in MapPlan.ExitAlongs do
				if math.abs(a - r) < 150 then
					clearOfRadial = false
				end
			end
			if clearOfRadial then
				table.insert(as, a)
			end
		end
		for _, r in MapPlan.ExitAlongs do
			table.insert(as, r)
		end
		cells(xs, as, function(x, a)
			return urbanLand(x, a, 44)
		end, false)
	end

	-- rural: farms along the lanes, then fields everywhere else that's free
	local farms: { Farm } = {}
	local lots: { Farm } = {}
	do
		local middle = MapPlan.Middle
		local steps = 900
		for k = 0, steps - 1 do
			local t = k / steps * math.pi * 2
			local x, a = CX + middle.across * math.sin(t), CA + middle.along * math.cos(t)
			if a > MapPlan.ExitAlongs[1] + 150 and a < MapPlan.ExitAlongs[5] - 150 then
				-- outward normal of the ellipse
				local nx, na = math.sin(t) / middle.across, math.cos(t) / middle.along
				local nl = math.sqrt(nx * nx + na * na)
				nx, na = nx / nl, na / nl
				local lx, la = x + nx * 82, a + na * 82
				local last = lots[#lots]
				local spaced = not last or (last.x - lx) ^ 2 + (last.a - la) ^ 2 > 85 * 85
				if spaced and clear(lx - 36, la - 36, lx + 36, la + 36, 3) and MapPlan.BeltDepth(lx, la) > 500 then
					table.insert(lots, { x = lx, a = la, face = { -nx, -na }, kind = "Frontage" })
				end
			end
		end
	end
	local fields: { Block } = {}
	local function rural(x: number, a: number, pad: number): boolean
		return not urbanLand(x, a, -pad)
			and norm(x, a, inner.along + pad, inner.across + pad) > 1
			and MapPlan.BeltDepth(x, a) > 420 + pad
	end
	local farmKinds = { "RuralFarmhouse", "RuralBarn", "RuralSilo" }
	local taken: { Block } = {}
	for _, l in lots do
		table.insert(taken, { zone = "Suburb", x0 = l.x - 50, a0 = l.a - 50, x1 = l.x + 50, a1 = l.a + 50 })
	end
	for _, r in roads do
		if r.kind == "lane" and #r.line == 2 then
			local p, q = r.line[1], r.line[2]
			local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
			local ux, ua = (q[1] - p[1]) / len, (q[2] - p[2]) / len
			local k = 0
			for d = 260, len - 260, 700 do
				for _, side in { -1, 1 } do
					local nx, na = -ua * side, ux * side
					local x, a = p[1] + ux * d + nx * 95, p[2] + ua * d + na * 95
					if rural(x, a, 70) and clear(x - 70, a - 70, x + 70, a + 70, 4) then
						k += 1
						table.insert(farms, { x = x, a = a, face = { -nx, -na }, kind = farmKinds[1 + k % 3] })
						table.insert(taken, { zone = "Rural", x0 = x - 90, a0 = a - 90, x1 = x + 90, a1 = a + 90 })
					end
				end
			end
		end
	end
	local F = 400
	for x = -6000 + F / 2, 18000, F do
		for a = -6000 + F / 2, LA + 6000, F do
			local x0, x1, a0, a1 = x - F / 2 + 12, x + F / 2 - 12, a - F / 2 + 12, a + F / 2 - 12
			if
				corners(x0, a0, x1, a1, function(px, pa)
					return rural(px, pa, 0)
				end) and clear(x0, a0, x1, a1, 8)
			then
				local free = true
				for _, t in taken do
					if t.x0 < x1 and t.x1 > x0 and t.a0 < a1 and t.a1 > a0 then
						free = false
						break
					end
				end
				if free then
					table.insert(fields, { zone = "Rural", x0 = x0, a0 = a0, x1 = x1, a1 = a1 })
				end
			end
		end
	end

	local exitList = {}
	for _, e in exits do
		table.insert(
			exitList,
			{ name = e.name, along = e.along, x = e.x, a = e.a, elevated = e.elevated, side = e.side }
		)
	end
	local plan: Plan = {
		roads = roads,
		junctions = junctions,
		blocks = blocks,
		parks = parks,
		fields = fields,
		farms = farms,
		lots = lots,
		exits = exitList,
		interchanges = zones,
	}
	MapPlan._hash = hash
	cached = plan
	return plan
end

-- Distance from (x, a) to the nearest road edge (negative = on a road). After Get().
-- Unit direction {dx, da} of `road` at its closest point to (x, a).
function MapPlan.DirAt(road: Road, x: number, a: number): Pt
	local best, dir = math.huge, { 1, 0 }
	local line = road.line
	for k = 1, #line - 1 do
		local p, q = line[k], line[k + 1]
		local d = segDist({ x, a }, p, q)
		if d < best then
			local dx, da = q[1] - p[1], q[2] - p[2]
			local len = math.sqrt(dx * dx + da * da)
			if len > 1e-6 then
				best, dir = d, { dx / len, da / len }
			end
		end
	end
	return dir
end

-- |sin| of the angle between two roads at (x, a) (1 = square, 0 = parallel).
function MapPlan.SinAt(r1: Road, r2: Road, x: number, a: number): number
	local d1, d2 = MapPlan.DirAt(r1, x, a), MapPlan.DirAt(r2, x, a)
	return math.abs(d1[1] * d2[2] - d1[2] * d2[1])
end

-- `ignore`: a road index left out (a street's own furniture against every other road).
function MapPlan.RoadClearance(x: number, a: number, reach: number?, ignore: number?): number
	MapPlan.Get()
	local hash = MapPlan._hash :: Hash
	local roads = (cached :: Plan).roads
	local best = reach or 300
	for _, s in near(hash, x, a, best) do
		if s.road ~= ignore then
			best = math.min(best, segDist({ x, a }, s.p, s.q) - roads[s.road].width / 2)
		end
	end
	return best
end

-- Distance from (x, a) to the nearest freeway's edge (negative: on it), up to `reach`.
function MapPlan.FreewayClearance(x: number, a: number, reach: number?): number
	MapPlan.Get()
	local hash = MapPlan._hash :: Hash
	local roads = (cached :: Plan).roads
	local best = reach or 300
	for _, s in near(hash, x, a, best) do
		if roads[s.road].kind == "freeway" then
			best = math.min(best, segDist({ x, a }, s.p, s.q) - roads[s.road].width / 2)
		end
	end
	return best
end

-- Connectivity report for the spec and the server log: components, dead ends, bad meetings.
function MapPlan.Check(plan: Plan): { components: number, deadEnds: { string }, bad: { string } }
	local roads = plan.roads
	local parent = {}
	for i = 1, #roads do
		parent[i] = i
	end
	local function find(i: number): number
		while parent[i] ~= i do
			parent[i] = parent[parent[i]]
			i = parent[i]
		end
		return i
	end
	for _, j in plan.junctions do
		for k = 2, #j.roads do
			parent[find(j.roads[k])] = find(j.roads[1])
		end
	end
	-- ramps join the beltway and their bridge by their ends (already junctions); nothing else
	local roots = {}
	local count = 0
	for i = 1, #roads do
		local r = find(i)
		if not roots[r] then
			roots[r] = true
			count += 1
		end
	end
	local deadEnds, bad = {}, {}
	local onRoad: { [string]: boolean } = {}
	for _, j in plan.junctions do
		for _, r in j.roads do
			onRoad[`{r}`] = true
		end
	end
	local hash = MapPlan._hash :: Hash
	for i, r in roads do
		if not r.closed and r.kind ~= "beltway" then
			for _, e in { r.line[1], r.line[#r.line] } do
				local ok = false
				for _, s in near(hash, e[1], e[2], 120) do
					local other = roads[s.road]
					if s.road ~= i and meets(r.kind, other.kind) and segDist(e, s.p, s.q) <= other.width / 2 + 6 then
						ok = true
						break
					end
				end
				if not ok then
					table.insert(deadEnds, `{r.name} at ({math.floor(e[1])}, {math.floor(e[2])})`)
				end
			end
		end
		if r.kind == "street" or r.kind == "lane" then
			for _, j in plan.junctions do
				if table.find(j.roads, i) then
					for _, o in j.roads do
						local k = roads[o].kind
						if k == "beltway" or k == "bridge" or k == "ramp" then
							table.insert(bad, `{r.name} meets {roads[o].name}`)
						end
					end
				end
			end
		end
	end
	return { components = count, deadEnds = deadEnds, bad = bad }
end

return MapPlan
