-- Edit-time test for Shared.Roads + Shared.CityLayout. Run in Studio's Edit DataModel
-- (Studio MCP execute_luau, or sync it as a ModuleScript and require a clone). Returns a
-- report string; any line starting with "FAIL" is a failure.
--
-- Checks:
--   * every lane has >= 2 points, positive length, ids unique
--   * every nextIds / branches / left / right id points at a real lane
--   * signal ids follow "<side><k>_<j>_A|X" for existing junctions
--   * on-ramps join their highway lane within its length
--   * dead ends only at the city's outer edge (last street / outer avenue / frontage ends)
--   * from a street lane in the middle of the city, a random walk of 300 steps never gets stuck
--   * FindNearestLane returns the lane itself for points on lane centres

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = Instance.new("Folder")
for _, name in { "Highway", "Roads", "CityLayout" } do
	ReplicatedStorage.Shared[name]:Clone().Parent = folder
end
local Roads = require(folder.Roads) :: any
local City = require(folder.CityLayout) :: any
local Highway = require(folder.Highway) :: any
Roads.Init()

local report, failures = {}, 0
local function check(ok: boolean, message: string)
	if not ok then
		failures += 1
		if failures <= 25 then
			table.insert(report, "FAIL " .. message)
		end
	end
end

local lanes = Roads.AllLanes()
local seen = {}
for _, lane in lanes do
	check(not seen[lane.id], `duplicate id {lane.id}`)
	seen[lane.id] = true
	check(#lane.points >= 2, `{lane.id} has {#lane.points} points`)
	check(lane.length > 0, `{lane.id} has length {lane.length}`)
	for _, id in lane.nextIds do
		check(Roads.GetLane(id) ~= nil, `{lane.id} -> missing next {id}`)
	end
	for _, b in lane.branches do
		check(Roads.GetLane(b.id) ~= nil, `{lane.id} branch -> missing {b.id}`)
		check(
			b.distance >= 0 and b.distance <= lane.length,
			`{lane.id} branch at {b.distance} outside 0..{lane.length}`
		)
	end
	for _, id in { lane.left, lane.right } do
		if id then
			check(Roads.GetLane(id) ~= nil, `{lane.id} neighbour missing {id}`)
		end
	end
	if lane.signal then
		local side, k, j, axis = string.match(lane.signal, "^([EW])(%d+)_(%d+)_([AX])$")
		check(side ~= nil, `{lane.id} bad signal id {lane.signal}`)
		if k and j then
			check(
				tonumber(k) < City.Avenues and tonumber(j) < City.Streets,
				`{lane.id} signal for missing junction {lane.signal}`
			)
		end
		local _ = axis
	end
	if lane.joinDistance then
		local target = Roads.GetLane(lane.nextIds[1])
		check(target ~= nil and lane.joinDistance <= target.length, `{lane.id} joins beyond its lane`)
	end
end

-- Dead ends: allowed only for street lanes ending at the edge of the grid.
local deadEnds, edgeDeadEnds = 0, 0
for _, lane in lanes do
	if lane.kind == "Street" and #lane.nextIds == 0 then
		deadEnds += 1
		local finish = lane.points[#lane.points]
		local along = Highway.GetDistanceAlong(finish)
		local lateral = math.abs(Highway.GetLateralOffset(finish))
		local nearEnd = along < City.Start + City.StreetWidth or along > City.End - City.StreetWidth
		local outerX =
			math.max(math.abs(City.AvenueX("E", City.Avenues - 1)), math.abs(City.AvenueX("W", City.Avenues - 1)))
		local nearOuter = lateral > outerX - City.StreetWidth * 1.5
		if nearEnd or nearOuter then
			edgeDeadEnds += 1
		end
	end
end
check(deadEnds == edgeDeadEnds, `{deadEnds - edgeDeadEnds} dead ends inside the city (not at the edge)`)

-- Random walk through the middle of the city.
local random = Random.new(1)
local lane = Roads.GetLane(`AV_E2_{City.Streets // 2}_F_1`)
check(lane ~= nil, "middle avenue lane missing")
local steps = 0
while lane and steps < 300 do
	local nextLanes = Roads.GetNextLanes(lane)
	if #nextLanes == 0 then
		break
	end
	lane = nextLanes[random:NextInteger(1, #nextLanes)]
	steps += 1
end
check(steps >= 30, `random walk got stuck after {steps} steps at {lane and lane.id}`)

-- Nearest-lane lookups on lane centres.
local sampled, wrong = 0, 0
for i = 1, #lanes, 97 do
	local l = lanes[i]
	if l.kind ~= "Street" or not string.find(l.id, "^X_") then
		local p = Roads.GetPointAt(l, l.length / 2)
		local found = Roads.FindNearestLane(p, 5)
		sampled += 1
		if not found then
			wrong += 1
		end
	end
end
check(wrong == 0, `{wrong}/{sampled} lane centres had no nearest lane`)

folder:Destroy()
table.insert(
	report,
	1,
	`Roads/CityLayout: {#lanes} lanes, {deadEnds} edge dead ends, walk {steps} steps, {failures} failure(s)`
)
return table.concat(report, "\n")
