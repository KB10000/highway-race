--!strict
-- Road graph: every drivable lane in the world (highway both ways, ramps, city streets)
-- as a one-way polyline with links to the lanes it can continue into. Traffic, police and
-- scoring use this instead of reading map geometry. The same deterministic layout is
-- built on server and client (Roads.Init), so ids match everywhere.
--
-- Lane ids are strings: "HW_N_2" (highway northbound lane 2), "HW_S_1", "RAMP_N_3_OFF",
-- "ST_<street>_<dir>_<n>"... treat them as opaque.
--
-- API (stable contract, v1):
--   Roads.Init()                                    build the graph once (idempotent)
--   Roads.GetLane(id) -> Lane?
--   Roads.FindNearestLane(position, maxDistance?) -> (Lane?, distanceAlong, lateral)
--       lateral: signed sideways offset from the lane centre (positive = right of travel)
--   Roads.GetPointAt(lane, distanceAlong) -> (position, direction)   clamped to the lane
--   Roads.GetNextLanes(lane) -> { Lane }           lanes reachable at the lane's end
--   Roads.GetNeighbourLane(lane, side) -> Lane?    side -1 = left, 1 = right (same road)
--   Roads.IsGreen(lane) -> boolean                 false while its signal is red/yellow
--   Roads.AllLanes() -> { Lane }
--   lane.branches  { {distance, id} }  mid-lane forks (highway exits, on-ramps from frontage)
--   lane.joinDistance                 on-ramps: where they merge into their next lane

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Highway = require(script.Parent.Highway)

export type Kind = "Highway" | "Ramp" | "Street"

export type Lane = {
	id: string,
	kind: Kind,
	points: { Vector3 }, -- centre line, in travel order, road surface height
	cumulative: { number }, -- distance along at each point
	length: number,
	width: number,
	speedMph: number,
	nextIds: { string },
	left: string?, -- neighbour lane ids on the same road, same direction
	right: string?,
	signal: string?, -- signal group at the lane's end (streets), see IsGreen
	-- Mid-lane forks (highway exits, frontage on-ramps): at `distance` along this lane a
	-- driver may leave onto lane `id`.
	branches: { { distance: number, id: string } },
	-- For a lane that merges into the middle of its next lane (an on-ramp): where it joins.
	joinDistance: number?,
}

local Roads = {}

local lanes: { [string]: Lane } = {}
local laneList: { Lane } = {}
local CELL = 64
local grid: { [number]: { { lane: Lane, index: number } } } = {}
local built = false

-- Numeric cell key (Vector2 keys hash by identity, not value).
local function key(cx: number, cz: number): number
	return cx * 1000003 + cz
end

local function cellOf(position: Vector3): Vector2
	return Vector2.new(math.floor(position.X / CELL), math.floor(position.Z / CELL))
end

-- Adds a lane. Points must be in travel order; segments longer than a cell are fine.
function Roads.AddLane(
	id: string,
	kind: Kind,
	points: { Vector3 },
	options: {
		width: number?,
		speedMph: number?,
		nextIds: { string }?,
		left: string?,
		right: string?,
		signal: string?,
		joinDistance: number?,
	}?
): Lane
	assert(#points >= 2, "Roads.AddLane needs at least 2 points")
	local opts = options or {}
	local cumulative = { 0 }
	for i = 2, #points do
		cumulative[i] = cumulative[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	local lane: Lane = {
		id = id,
		kind = kind,
		points = points,
		cumulative = cumulative,
		length = cumulative[#points],
		width = opts.width or Highway.LaneWidth,
		speedMph = opts.speedMph or 60,
		nextIds = opts.nextIds or {},
		left = opts.left,
		right = opts.right,
		signal = opts.signal,
		branches = {},
		joinDistance = opts.joinDistance,
	}
	lanes[id] = lane
	table.insert(laneList, lane)
	-- Index every segment in each grid cell its bounding box touches.
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local minCell = cellOf(Vector3.new(math.min(a.X, b.X), 0, math.min(a.Z, b.Z)))
		local maxCell = cellOf(Vector3.new(math.max(a.X, b.X), 0, math.max(a.Z, b.Z)))
		for cx = minCell.X - 1, maxCell.X + 1 do
			for cz = minCell.Y - 1, maxCell.Y + 1 do
				local k = key(cx, cz)
				local bucket = grid[k]
				if not bucket then
					bucket = {}
					grid[k] = bucket
				end
				table.insert(bucket, { lane = lane, index = i })
			end
		end
	end
	return lane
end

-- Adds a mid-lane fork: at `distance` along lane `fromId`, drivers may leave onto `toId`.
function Roads.AddBranch(fromId: string, distance: number, toId: string)
	local lane = lanes[fromId]
	assert(lane, `Roads.AddBranch: no lane {fromId}`)
	table.insert(lane.branches, { distance = distance, id = toId })
	table.sort(lane.branches, function(a, b)
		return a.distance < b.distance
	end)
end

function Roads.GetLane(id: string): Lane?
	return lanes[id]
end

function Roads.AllLanes(): { Lane }
	return laneList
end

function Roads.GetNextLanes(lane: Lane): { Lane }
	local result = {}
	for _, id in lane.nextIds do
		local nextLane = lanes[id]
		if nextLane then
			table.insert(result, nextLane)
		end
	end
	return result
end

function Roads.GetNeighbourLane(lane: Lane, side: number): Lane?
	local id = if side < 0 then lane.left else lane.right
	return if id then lanes[id] else nil
end

function Roads.GetPointAt(lane: Lane, distanceAlong: number): (Vector3, Vector3)
	local d = math.clamp(distanceAlong, 0, lane.length)
	local points, cumulative = lane.points, lane.cumulative
	-- Binary search for the segment.
	local lo, hi = 1, #points - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if cumulative[mid] <= d then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local a, b = points[lo], points[lo + 1]
	local segLength = cumulative[lo + 1] - cumulative[lo]
	local t = if segLength > 0 then (d - cumulative[lo]) / segLength else 0
	return a:Lerp(b, t), (b - a).Unit
end

function Roads.FindNearestLane(position: Vector3, maxDistance: number?): (Lane?, number, number)
	local limit = maxDistance or 40
	local best: Lane? = nil
	local bestDist, bestAlong, bestLateral = math.huge, 0, 0
	local cell = cellOf(position)
	local bucket = grid[key(cell.X, cell.Y)]
	if not bucket then
		return nil, 0, 0
	end
	local flat = Vector3.new(position.X, 0, position.Z)
	for _, entry in bucket do
		local lane = entry.lane
		local a = lane.points[entry.index]
		local b = lane.points[entry.index + 1]
		local a0, b0 = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
		local seg = b0 - a0
		local segLength = seg.Magnitude
		if segLength <= 0 then
			continue
		end
		local dir = seg / segLength
		local t = math.clamp((flat - a0):Dot(dir), 0, segLength)
		local closest = a0 + dir * t
		local offset = flat - closest
		local dist = offset.Magnitude
		if dist < bestDist and dist <= limit and math.abs(position.Y - a.Y) < 30 then
			best = lane
			bestDist = dist
			bestAlong = lane.cumulative[entry.index] + t
			bestLateral = offset:Dot(dir:Cross(Vector3.yAxis))
		end
	end
	return best, bestAlong, bestLateral
end

-- Signals: the server cycles groups by setting attributes on ReplicatedStorage.RoadSignals
-- (attribute name = group, value "Green" | "Yellow" | "Red"). Lanes without a signal are
-- always green.
function Roads.IsGreen(lane: Lane): boolean
	if not lane.signal then
		return true
	end
	local folder = ReplicatedStorage:FindFirstChild("RoadSignals")
	local state = folder and folder:GetAttribute(lane.signal)
	return state == nil or state == "Green"
end

-- Builds the highway lanes (both carriageways). City streets and ramps are added by
-- Shared.CityLayout when it exists.
function Roads.Init()
	if built then
		return
	end
	built = true
	-- The whole beltway loop: points at every grade change on straight A (the viaduct's
	-- climbs), every 300 studs round the curves (chord error under 2 studs), and closed
	-- with nextIds back onto itself.
	local alongs = {
		0,
		Highway.ClimbStart,
		Highway.ClimbEnd,
		Highway.DescendStart,
		Highway.DescendEnd,
	}
	local function curve(from: number, to: number)
		local steps = math.ceil((to - from) / 300)
		for i = 0, steps do
			table.insert(alongs, from + (to - from) * i / steps)
		end
	end
	curve(Highway.Curve1Start, Highway.StraightBStart)
	curve(Highway.Curve2Start, Highway.LoopLength)
	for _, side in { "N", "S" } do
		for lane = 1, Highway.LaneCount do
			local points = {}
			for _, along in alongs do
				table.insert(
					points,
					if side == "N"
						then Highway.GetLaneCenter(lane, along)
						else Highway.GetSouthboundLaneCenter(lane, along)
				)
			end
			if side == "S" then
				-- Southbound lanes run against Direction: reverse the order.
				local reversed = {}
				for i = #points, 1, -1 do
					table.insert(reversed, points[i])
				end
				points = reversed
			end
			local prefix = `HW_{side}_`
			Roads.AddLane(prefix .. lane, "Highway", points, {
				speedMph = 65,
				nextIds = { prefix .. lane },
				left = if lane > 1 then prefix .. (lane - 1) else nil,
				right = if lane < Highway.LaneCount then prefix .. (lane + 1) else nil,
			})
		end
	end
	local layout = script.Parent:FindFirstChild("CityLayout")
	if layout and layout:IsA("ModuleScript") then
		(require(layout) :: any).AddRoads(Roads)
	end
end

return Roads
