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
CityLayout.ExitEvery = 4 -- an exit + entrance pair every 4 cross streets (800 along)
-- Along ranges under the bridges. Aligned to the highway's 256 road tiles (centres at
-- -72 + 256n) so whole tiles become bridge deck: tiles 10-11 and 37-38.
CityLayout.Rivers = { { 2360, 2872 }, { 9272, 9784 } }
CityLayout.PlazaAlong = 6000 -- Times Square-style plaza, both sides of the highway

export type Side = "E" | "W"

-- Lateral centre of avenue k on a side.
function CityLayout.AvenueX(side: Side, k: number): number
	local carriageway = Highway.GetRoadWidth() + 2 * Highway.ShoulderWidth
	if side == "E" then
		local edge = carriageway / 2 + 2 -- outer barrier
		return edge + CityLayout.StreetWidth / 2 + k * CityLayout.AvenueSpacing
	end
	local edge = Highway.GetSouthboundOffset() - carriageway / 2 - 2
	return edge - CityLayout.StreetWidth / 2 - k * CityLayout.AvenueSpacing
end

function CityLayout.StreetAlong(j: number): number
	return CityLayout.Start + j * CityLayout.BlockAlong
end

-- Road-surface point for (x, along).
function CityLayout.Point(x: number, along: number): Vector3
	return Highway.Origin + Highway.Direction * along + Highway.GetRight() * x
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

	-- Highway exits and entrances to/from the frontage avenues.
	for j = 1, CityLayout.Streets - 3, CityLayout.ExitEvery do
		for _, side in { "E", "W" } :: { Side } do
			local north = side == "E"
			local hwId = if north then `HW_N_{Highway.LaneCount}` else `HW_S_{Highway.LaneCount}`
			local hw = Roads.GetLane(hwId)
			-- Exit: leaves the highway's outer lane 300 before cross street j, lands on the
			-- frontage segment that starts at cross street j (lane 1, nearest the highway).
			local streetAlong = CityLayout.StreetAlong(j)
			local exitStart = if north then streetAlong - 320 else streetAlong + 320
			local frontageSeg = if north then `AV_E0_{j}` else `AV_W0_{j - 1}`
			local landing = Roads.GetLane(`{frontageSeg}_1`)
			if hw and landing then
				local from = CityLayout.Point(Highway.GetLateralOffset(hw.points[1]), exitStart)
				local to = landing.points[1]
				local mid = CityLayout.Point(Highway.GetLateralOffset(hw.points[1]), (exitStart + streetAlong) / 2)
				local exitId = `RAMP_{side}{j}_OFF`
				Roads.AddLane(exitId, "Ramp", bezier(from, mid, to, 8), {
					width = 14,
					speedMph = 45,
					nextIds = { `{frontageSeg}_1` },
				})
				Roads.AddBranch(hwId, math.abs(exitStart - Highway.GetDistanceAlong(hw.points[1])), exitId)
				-- Entrance: leaves the frontage's lane 1 near the end of the same block and
				-- merges into the highway's outer lane 250 further on.
				local leave = landing.points[#landing.points]
				local leaveAlong = Highway.GetDistanceAlong(leave)
				local mergeAlong = if north then leaveAlong + 250 else leaveAlong - 250
				-- Never merge on a bridge (its railings): use a short ramp near a river.
				if CityLayout.IsRiver(mergeAlong) or CityLayout.IsRiver(mergeAlong + (if north then 60 else -60)) then
					mergeAlong = if north then leaveAlong + 110 else leaveAlong - 110
				end
				local merge = CityLayout.Point(Highway.GetLateralOffset(hw.points[1]), mergeAlong)
				local ctrl = CityLayout.Point(Highway.GetLateralOffset(leave), (leaveAlong + mergeAlong) / 2)
				local onId = `RAMP_{side}{j}_ON`
				local joinDistance = math.abs(mergeAlong - Highway.GetDistanceAlong(hw.points[1]))
				Roads.AddLane(onId, "Ramp", bezier(leave, ctrl, merge, 8), {
					width = 14,
					speedMph = 45,
					nextIds = { hwId },
					joinDistance = joinDistance,
				})
				Roads.AddBranch(`{frontageSeg}_1`, landing.length - 40, onId)
			end
		end
	end
end

-- ------------------------------------------------------------------ data for the builder

export type Exit = { side: Side, j: number, number: number, streetAlong: number }

-- Exit numbers count up northbound; southbound exits use the same number as the
-- northbound one at the same cross street (like real highways).
function CityLayout.Exits(): { Exit }
	local exits = {}
	local n = 0
	for j = 1, CityLayout.Streets - 3, CityLayout.ExitEvery do
		n += 1
		for _, side in { "E", "W" } :: { Side } do
			table.insert(exits, { side = side, j = j, number = 10 + n, streetAlong = CityLayout.StreetAlong(j) })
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
