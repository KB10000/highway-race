--!strict
-- The city's street plan (docs/city-plan.md). Pure data and maths, the same on server and
-- client: Roads.Init() calls AddRoads to put every street lane into the road graph, and
-- tools/roblox/BuildCity.luau builds the visible city from Get().
--
-- Coordinates: `along` = distance along Highway.Direction, `x` = lateral offset along
-- Highway.GetRight() (east = +x). The highway's northbound carriageway is east of the
-- median, the southbound one west of it.
--
-- Plan (both sides of the highway, mirrored):
--   Frontage avenue (avenue 0): one-way, 4 lanes, same direction as the carriageway
--   beside it. Highway exits drop onto it and on-ramps leave from it.
--   Avenues 1..4: two-way, 2 lanes each way, parallel to the highway.
--   Cross streets every BLOCK_ALONG: two-way, 2 lanes each way, from the frontage avenue
--   to the outermost avenue. Every intersection has traffic signals.

local Highway = require(script.Parent.Highway)

local CityLayout = {}

CityLayout.Start = 3000 -- along: first cross street
CityLayout.BlockAlong = 200 -- along: cross street spacing
CityLayout.Streets = 31 -- cross streets per side (3000 .. 9000)
CityLayout.End = CityLayout.Start + (CityLayout.Streets - 1) * CityLayout.BlockAlong
CityLayout.Avenues = 5 -- per side, avenue 0 is the frontage
CityLayout.AvenueSpacing = 260
CityLayout.StreetWidth = 80 -- kerb to kerb + sidewalks (Blender StreetSegment)
CityLayout.LaneWidth = 12
CityLayout.SpeedMph = 35
-- Ramps (the highway is elevated through the city): a corridor between the viaduct and
-- each frontage road carries the sloped ramps.
CityLayout.RampCorridor = 34 -- studs wide
CityLayout.ExitLead = 460 -- off-ramps leave the highway this far before their cross street
CityLayout.RampSwing = 140 -- studs to swing between the highway lane and the corridor
CityLayout.RampClimb = 380 -- studs of climb / descent in the corridor (24 up: ~6% grade)
-- Along ranges under the bridges. Aligned to the highway's 256 road tiles (centres at
-- -72 + 256n) so whole tiles become bridge deck: tiles 10-11 and 37-38.
CityLayout.Rivers = { { 2360, 2872 }, { 9272, 9784 } }
CityLayout.PlazaAlong = 6000 -- Times Square-style plaza, both sides of the highway

export type Side = "E" | "W"

-- Lateral centre of avenue k on a side (frontage roads sit outside the ramp corridor).
function CityLayout.AvenueX(side: Side, k: number): number
	local carriageway = Highway.GetRoadWidth() + 2 * Highway.ShoulderWidth
	if side == "E" then
		local edge = carriageway / 2 + 2 + CityLayout.RampCorridor -- outer barrier + corridor
		return edge + CityLayout.StreetWidth / 2 + k * CityLayout.AvenueSpacing
	end
	local edge = Highway.GetSouthboundOffset() - carriageway / 2 - 2 - CityLayout.RampCorridor
	return edge - CityLayout.StreetWidth / 2 - k * CityLayout.AvenueSpacing
end

-- Lateral centre of the ramp corridor on a side.
function CityLayout.CorridorX(side: Side): number
	local carriageway = Highway.GetRoadWidth() + 2 * Highway.ShoulderWidth
	if side == "E" then
		return carriageway / 2 + 2 + CityLayout.RampCorridor / 2
	end
	return Highway.GetSouthboundOffset() - carriageway / 2 - 2 - CityLayout.RampCorridor / 2
end

function CityLayout.StreetAlong(j: number): number
	return CityLayout.Start + j * CityLayout.BlockAlong
end

-- Task 5 (docs/plan-task5-city.md): the city moves to the middle of the beltway. Its own
-- coordinates (x, along) stay as they were; Point() shifts them by this offset into the world,
-- and ToLocal() undoes it. Zero = the city still sits on straight A. While Moved, the city has
-- no highway ramps (the radials into the inner ring connect it instead).
CityLayout.OffsetX = 6041 -- median centre -> x 6000 (moved 2026-11-15, task 5)
CityLayout.OffsetAlong = 9000 -- city middle along 6000 -> along 15000
function CityLayout.Moved(): boolean
	return CityLayout.OffsetX ~= 0 or CityLayout.OffsetAlong ~= 0
end
-- The rivers crossed the highway beside the old city; the moved city has none.
if CityLayout.Moved() then
	CityLayout.Rivers = {}
end

-- Road-surface point for (x, along) in city coordinates.
function CityLayout.Point(x: number, along: number): Vector3
	return Highway.Origin
		+ Highway.Direction * (along + CityLayout.OffsetAlong)
		+ Highway.GetRight() * (x + CityLayout.OffsetX)
end

-- City coordinates (x, along) of a world position: use this, not Highway.GetLateralOffset /
-- GetDistanceAlong, for anything in the city.
function CityLayout.ToLocal(position: Vector3): (number, number)
	local rel = position - Highway.Origin
	return rel:Dot(Highway.GetRight()) - CityLayout.OffsetX, rel:Dot(Highway.Direction) - CityLayout.OffsetAlong
end

-- The city's ground is the sidewalk level of the street pieces (road top = surface).
function CityLayout.IsRiver(along: number): boolean
	for _, range in CityLayout.Rivers do
		if along >= range[1] and along <= range[2] then
			return true
		end
	end
	return false
end

-- ------------------------------------------------------------------ road graph

type Heading = "N" | "S" | "E" | "W" -- N = Highway.Direction, E = Highway.GetRight()

local function headingOf(v: Vector3): Heading
	local along = v:Dot(Highway.Direction)
	local across = v:Dot(Highway.GetRight())
	if math.abs(along) >= math.abs(across) then
		return if along > 0 then "N" else "S"
	end
	return if across > 0 then "E" else "W"
end

local function leftOf(h: Heading): Heading
	return ({ N = "W", W = "S", S = "E", E = "N" } :: { [Heading]: Heading })[h]
end
local function rightOf(h: Heading): Heading
	return ({ N = "E", E = "S", S = "W", W = "N" } :: { [Heading]: Heading })[h]
end

-- Per intersection: lanes arriving and leaving, grouped by heading, ordered left -> right.
type Junction = {
	id: string,
	centre: Vector3,
	incoming: { [Heading]: { string } },
	outgoing: { [Heading]: { string } },
}

-- Ramp shape resolution: fine enough that the ramp pieces built along it read as one
-- smooth curve (the old 4 / 6 steps showed visible kinks).
local CURVE_STEPS = 12
local SLOPE_STEPS = 18

-- Smoothstep: the slope starts and ends flat, so a ramp rolls into its climb/descent
-- instead of folding at a hard angle.
local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

local function bezier(a: Vector3, c: Vector3, b: Vector3, steps: number): { Vector3 }
	local points = {}
	for i = 0, steps do
		local t = i / steps
		table.insert(points, a:Lerp(c, t):Lerp(c:Lerp(b, t), t))
	end
	return points
end

function CityLayout.AddRoads(Roads: any)
	local half = CityLayout.StreetWidth / 2
	local junctions: { [string]: Junction } = {}
	local function junction(side: Side, k: number, j: number): Junction
		local id = `{side}{k}_{j}`
		local existing = junctions[id]
		if existing then
			return existing
		end
		local new: Junction = {
			id = id,
			centre = CityLayout.Point(CityLayout.AvenueX(side, k), CityLayout.StreetAlong(j)),
			incoming = {},
			outgoing = {},
		}
		junctions[id] = new
		return new
	end

	-- Lanes of one road segment from junction A to junction B. `offsets` are lateral
	-- offsets (driver's right positive) of each lane, left -> right.
	local function addDirection(prefix: string, a: Junction, b: Junction, offsets: { number })
		local dir = (b.centre - a.centre).Unit
		local right = dir:Cross(Highway.Up)
		local heading = headingOf(dir)
		local ids = {}
		for i in offsets do
			ids[i] = `{prefix}_{i}`
		end
		for i, offset in offsets do
			local start = a.centre + dir * half + right * offset
			local finish = b.centre - dir * half + right * offset
			Roads.AddLane(ids[i], "Street", { start, finish }, {
				width = CityLayout.LaneWidth,
				speedMph = CityLayout.SpeedMph,
				left = ids[i - 1],
				right = ids[i + 1],
				signal = `{b.id}_{if heading == "N" or heading == "S" then "A" else "X"}`,
			})
		end
		a.outgoing[heading] = ids
		b.incoming[heading] = ids
	end

	local lw = CityLayout.LaneWidth
	local twoWay = { lw / 2, lw * 1.5 } -- driver's-right offsets for each direction
	local oneWay = { -lw * 1.5, -lw / 2, lw / 2, lw * 1.5 }

	for _, side in { "E", "W" } :: { Side } do
		-- Avenues (along the highway). The frontage runs with its carriageway: east = N.
		for k = 0, CityLayout.Avenues - 1 do
			for j = 0, CityLayout.Streets - 2 do
				local a, b = junction(side, k, j), junction(side, k, j + 1)
				if k == 0 then
					if side == "E" then
						addDirection(`AV_{side}0_{j}`, a, b, oneWay)
					else
						addDirection(`AV_{side}0_{j}`, b, a, oneWay)
					end
				else
					addDirection(`AV_{side}{k}_{j}_F`, a, b, twoWay)
					addDirection(`AV_{side}{k}_{j}_B`, b, a, twoWay)
				end
			end
		end
		-- Cross streets (away from / towards the highway).
		for j = 0, CityLayout.Streets - 1 do
			for k = 0, CityLayout.Avenues - 2 do
				local a, b = junction(side, k, j), junction(side, k + 1, j)
				addDirection(`ST_{side}{j}_{k}_O`, a, b, twoWay)
				addDirection(`ST_{side}{j}_{k}_I`, b, a, twoWay)
			end
		end
	end

	-- Turning lanes through each intersection: straight (same index), right turn from the
	-- rightmost lane, left turn from the leftmost lane.
	for _, jn in junctions do
		for heading, inIds in jn.incoming do
			local function connect(fromId: string, toId: string)
				local from = Roads.GetLane(fromId)
				local to = Roads.GetLane(toId)
				local a = from.points[#from.points]
				local b = to.points[1]
				local dIn = (a - from.points[#from.points - 1]).Unit
				local id = `X_{fromId}>{toId}`
				local points
				if math.abs(dIn:Dot((to.points[2] - b).Unit)) > 0.9 then
					points = { a, b }
				else
					local c = a + dIn * (b - a):Dot(dIn)
					points = bezier(a, c, b, 6)
				end
				Roads.AddLane(id, "Street", points, {
					width = CityLayout.LaneWidth,
					speedMph = CityLayout.SpeedMph * 0.5,
					nextIds = { toId },
				})
				table.insert(from.nextIds, id)
			end
			local straight = jn.outgoing[heading]
			if straight then
				for i, fromId in inIds do
					connect(fromId, straight[math.min(i, #straight)])
				end
			end
			local rightOut = jn.outgoing[rightOf(heading)]
			local leftOut = jn.outgoing[leftOf(heading)]
			if straight then
				-- Normal junction: turns only from the outside lanes.
				if rightOut then
					connect(inIds[#inIds], rightOut[#rightOut])
				end
				if leftOut then
					connect(inIds[1], leftOut[1])
				end
			else
				-- T-junction (e.g. a cross street ending at the one-way frontage): every lane
				-- must turn. Lanes go to the side that exists, nearest lanes first.
				for i, fromId in inIds do
					if rightOut and (not leftOut or i > #inIds / 2) then
						connect(fromId, rightOut[math.max(#rightOut - (#inIds - i), 1)])
					elseif leftOut then
						connect(fromId, leftOut[math.min(i, #leftOut)])
					end
				end
			end
		end
	end

	-- Highway exits and entrances (real sloped ramps). The highway is on a viaduct through
	-- the city (Highway.GetElevation), so:
	--   off-ramp: peels off the outer lane up on the viaduct, swings into the ramp corridor
	--   beside it, descends to street level and merges into the frontage road's lane 1
	--   partway along the block (past the intersection);
	--   on-ramp: leaves the frontage's lane 1 near the end of the next block, swings into
	--   the corridor, climbs, and merges into the outer highway lane up on the viaduct.
	for _, exit in CityLayout.Exits() do
		local side, j = exit.side, exit.j
		local north = side == "E"
		local dir = if north then 1 else -1 -- along increases in the direction of travel when 1
		local hwId = if north then `HW_N_{Highway.LaneCount}` else `HW_S_{Highway.LaneCount}`
		local hw = Roads.GetLane(hwId)
		local streetAlong = exit.streetAlong
		local landingSeg = if north then `AV_E0_{j}` else `AV_W0_{j - 1}`
		local leavingSeg = if north then `AV_E0_{j + 1}` else `AV_W0_{j - 2}`
		local landing = Roads.GetLane(`{landingSeg}_1`)
		local leaving = Roads.GetLane(`{leavingSeg}_1`)
		if not hw or not landing or not leaving then
			continue
		end
		local hwLateral = Highway.GetLateralOffset(hw.points[1])
		local corridor = CityLayout.CorridorX(side)
		local function at(x: number, along: number, y: number): Vector3
			return CityLayout.Point(x, along) + Highway.Up * y
		end
		local function hwAlongDistance(along: number): number
			return math.abs(along - Highway.GetDistanceAlong(hw.points[1]))
		end

		-- Off-ramp.
		local exitStart = streetAlong - dir * CityLayout.ExitLead
		local topAlong = exitStart + dir * CityLayout.RampSwing
		local bottomAlong = streetAlong + dir * 50
		local mergeFrontAlong = bottomAlong + dir * 70
		local H = Highway.GetElevation(exitStart)
		local off = {}
		for _, p in
			bezier(
				at(hwLateral, exitStart, H),
				at(hwLateral, topAlong, H),
				at(corridor, topAlong + dir * 40, H),
				CURVE_STEPS
			)
		do
			table.insert(off, p)
		end
		for step = 1, SLOPE_STEPS do -- descent in the corridor, eased at the top and bottom
			local t = step / SLOPE_STEPS
			table.insert(
				off,
				at(corridor, (topAlong + dir * 40) + (bottomAlong - topAlong - dir * 40) * t, H * (1 - ease(t)))
			)
		end
		local landingLateral = Highway.GetLateralOffset(landing.points[1])
		for i, p in
			bezier(
				at(corridor, bottomAlong, 0),
				at(corridor, bottomAlong + dir * 40, 0),
				at(landingLateral, mergeFrontAlong, 0),
				CURVE_STEPS
			)
		do
			if i > 1 then
				table.insert(off, p)
			end
		end
		local exitId = `RAMP_{side}{j}_OFF`
		Roads.AddLane(exitId, "Ramp", off, {
			width = 14,
			speedMph = 45,
			nextIds = { `{landingSeg}_1` },
			joinDistance = math.abs(mergeFrontAlong - Highway.GetDistanceAlong(landing.points[1])),
		})
		Roads.AddBranch(hwId, hwAlongDistance(exitStart), exitId)

		-- On-ramp.
		local leaveDistance = math.max(leaving.length - 100, 10)
		local leavePoint = Roads.GetPointAt(leaving, leaveDistance)
		local leaveAlong = Highway.GetDistanceAlong(leavePoint)
		local climbStart = leaveAlong + dir * 90
		local climbEnd = climbStart + dir * CityLayout.RampClimb
		local mergeAlong = climbEnd + dir * CityLayout.RampSwing
		local topH = Highway.GetElevation(mergeAlong)
		local on = {}
		for _, p in
			bezier(
				leavePoint,
				at(Highway.GetLateralOffset(leavePoint), leaveAlong + dir * 50, 0),
				at(corridor, climbStart, 0),
				CURVE_STEPS
			)
		do
			table.insert(on, p)
		end
		for step = 1, SLOPE_STEPS do -- climb, eased at the bottom and top
			local t = step / SLOPE_STEPS
			table.insert(on, at(corridor, climbStart + (climbEnd - climbStart) * t, topH * ease(t)))
		end
		for i, p in
			bezier(
				at(corridor, climbEnd, topH),
				at(corridor, climbEnd + dir * 60, topH),
				at(hwLateral, mergeAlong, topH),
				CURVE_STEPS
			)
		do
			if i > 1 then
				table.insert(on, p)
			end
		end
		local onId = `RAMP_{side}{j}_ON`
		Roads.AddLane(onId, "Ramp", on, {
			width = 14,
			speedMph = 45,
			nextIds = { hwId },
			joinDistance = hwAlongDistance(mergeAlong),
		})
		Roads.AddBranch(`{leavingSeg}_1`, leaveDistance, onId)
	end
end

-- ------------------------------------------------------------------ data for the builder

export type Exit = { side: Side, j: number, number: number, streetAlong: number }

-- Exits per side (cross street j each one serves). Spaced so one exit's on-ramp is back
-- on the highway before the next exit's off-ramp starts in the same corridor, and no
-- ramp starts or ends on a river bridge. Numbers count up northbound.
local EXIT_STREETS: { [Side]: { number } } = {
	E = { 3, 10, 17, 24 },
	W = { 29, 22, 15, 8 },
}
function CityLayout.Exits(): { Exit }
	local exits = {}
	if CityLayout.Moved() then
		return exits -- moved off the highway: no ramps
	end
	for _, side in { "E", "W" } :: { Side } do
		for i, j in EXIT_STREETS[side] do
			local number = if side == "E" then 10 + i else 10 + (#EXIT_STREETS.W - i + 1)
			table.insert(exits, { side = side, j = j, number = number, streetAlong = CityLayout.StreetAlong(j) })
		end
	end
	return exits
end

-- Street names: cross streets are numbered like Manhattan's, avenues named.
function CityLayout.StreetName(j: number): string
	return `{14 + j * 2} St`
end

local AVENUE_NAMES = { "Frontage Rd", "Lexington Ave", "Park Ave", "Madison Ave", "Broadway" }
local WEST_NAMES = { "Frontage Rd", "6th Ave", "7th Ave", "8th Ave", "West End Ave" }
function CityLayout.AvenueName(side: Side, k: number): string
	return (if side == "E" then AVENUE_NAMES else WEST_NAMES)[k + 1]
end

return CityLayout
