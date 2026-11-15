--!strict
-- Nafis 2026-11-10 (override, logged in docs/conflicts.md): police pursuit off the highway.
-- When the player leaves the highway (exit ramps, city streets), cruisers stop using the
-- highway lane model and follow the Shared.Roads graph instead: route through streets,
-- intersections and ramps to the player's lane, then close in directly once near.
-- Returns world velocities; Police.driveCruisers turns them into PlaneVelocity.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Roads = require(ReplicatedStorage.Shared.Roads)

local Highway = Contract.Highway
local Road = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Road"))
local Units = Contract.Units

local CityPursuit = {}

local REPLAN = 0.8 -- seconds between route searches per cruiser
local LOOK_AHEAD = 28 -- studs along the route to steer at
local MAX_SEARCH = 1500 -- lanes a route search may visit
local DIRECT_RANGE = 140 -- closer than this (and roughly level): drive straight at the player
-- Base top speed in the city per agency (mph): County careful, State reckless.
local CITY_MPH = { County = 75, Sheriff = 95, State = 120 }
-- On a straight, a cruiser may also go this fraction of the player's real speed, so a
-- car doing 170 down a boulevard can't simply leave every cop behind (play-test).
local CITY_CHASE_FACTOR = { County = 0.95, Sheriff = 1.03, State = 1.1, Swat = 1.06, Army = 1.04 }
local FAR_BOOST = 1.1 -- extra when more than 160 studs away, to close back in

Roads.Init()

-- Lane id -> lanes reachable from it (end links and mid-lane forks).
local successors: { [string]: { string } } = {}
for _, lane in Roads.AllLanes() do
	local list = table.clone(lane.nextIds)
	for _, branch in lane.branches do
		table.insert(list, branch.id)
	end
	successors[lane.id] = list
end

type Plan = { route: { string }, plannedAt: number, target: string }
local plans: { [Model]: Plan } = {}

-- Whether the player has left the highway: on a street or ramp lane, or off the
-- carriageways entirely.
function CityPursuit.PlayerOffHighway(body: BasePart): boolean
	local lane = Roads.FindNearestLane(body.Position, 12)
	if lane then
		return lane.kind ~= "Highway"
	end
	local lateral = Road.Lateral(body.Position)
	local edge = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth + 2
	local southCentre = Highway.GetSouthboundOffset()
	local onNorth = math.abs(lateral) < edge
	local onSouth = math.abs(lateral - southCentre) < edge
	return not (onNorth or onSouth)
end

-- Breadth-first route over lanes from `fromId` to `toId` (list of lane ids, inclusive).
local function route(fromId: string, toId: string): { string }?
	if fromId == toId then
		return { fromId }
	end
	local previous: { [string]: string } = { [fromId] = fromId }
	local queue = { fromId }
	local head = 1
	while head <= #queue and head <= MAX_SEARCH do
		local id = queue[head]
		head += 1
		for _, nextId in successors[id] or {} do
			if not previous[nextId] then
				previous[nextId] = id
				if nextId == toId then
					local path = { toId }
					local node = toId
					while node ~= fromId do
						node = previous[node]
						table.insert(path, 1, node)
					end
					return path
				end
				table.insert(queue, nextId)
			end
		end
	end
	return nil
end

-- The point LOOK_AHEAD studs further along `path`, starting `d` into its first lane.
local function lookAhead(path: { string }, d: number): Vector3?
	local remaining = LOOK_AHEAD
	local distance = d
	for i, id in path do
		local lane = Roads.GetLane(id)
		if not lane then
			return nil
		end
		local start = if i == 1 then distance else (lane.joinDistance or 0)
		if start + remaining <= lane.length or i == #path then
			return (Roads.GetPointAt(lane, math.min(start + remaining, lane.length)))
		end
		remaining -= lane.length - start
	end
	return nil
end

-- World velocity for a cruiser chasing a player who is off the highway.
function CityPursuit.Velocity(model: Model, body: BasePart, playerBody: BasePart, agency: string, now: number): Vector3
	local position = body.Position
	local target = playerBody.Position
	local toPlayer = target - position
	local flat = Vector3.new(toPlayer.X, 0, toPlayer.Z)
	local playerSpeed = playerBody.AssemblyLinearVelocity.Magnitude
	local maxSpeed =
		math.max(Units.MphToStudsPerSecond(CITY_MPH[agency] or 90), playerSpeed * (CITY_CHASE_FACTOR[agency] or 1))
	if flat.Magnitude > 160 then
		maxSpeed *= FAR_BOOST
	end

	local aim: Vector3? = nil
	if flat.Magnitude < DIRECT_RANGE and math.abs(toPlayer.Y) < 6 then
		-- Close and on the same level: go for the car (tail just behind it).
		local behind = playerBody.AssemblyLinearVelocity
		aim = target - (if behind.Magnitude > 3 then behind.Unit * 12 else Vector3.zero)
	else
		local myLane, myD = Roads.FindNearestLane(position, 25)
		local theirLane = Roads.FindNearestLane(target, 25)
		if myLane and theirLane then
			local plan = plans[model]
			if not plan or now - plan.plannedAt > REPLAN or plan.target ~= theirLane.id then
				local path = route(myLane.id, theirLane.id)
				plan = { route = path or { myLane.id }, plannedAt = now, target = theirLane.id }
				plans[model] = plan
			end
			-- Start the route from the lane we're on now (skip lanes already passed).
			local path = plan.route
			local index = table.find(path, myLane.id)
			if not index then
				-- (A, Abdur's review) Off the planned route (overshot / changed lane):
				-- re-route from here right away instead of cutting through buildings.
				local fresh = route(myLane.id, theirLane.id)
				plan = { route = fresh or { myLane.id }, plannedAt = now, target = theirLane.id }
				plans[model] = plan
				path = plan.route
				index = 1
			end
			path = table.move(path, index, #path, 1, {})
			-- (B, Abdur's review) City traffic is server-moved and can't be pushed: if a
			-- city car is close ahead on this lane, swing into the neighbouring lane to pass.
			local blocked = false
			for _, car in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
				if car:IsA("Model") and car:GetAttribute("City") and car.PrimaryPart then
					local carLane, carD = Roads.FindNearestLane(car.PrimaryPart.Position, 4)
					if carLane == myLane and carD > myD and carD - myD < 28 then
						blocked = true
						break
					end
				end
			end
			local passLane = blocked and (Roads.GetNeighbourLane(myLane, -1) or Roads.GetNeighbourLane(myLane, 1))
			if passLane then
				aim = (Roads.GetPointAt(passLane, math.min(myD + LOOK_AHEAD, passLane.length)))
			else
				aim = lookAhead(path, myD)
			end
		end
		aim = aim or target -- no lane found: head straight for the player
	end

	local delta = (aim :: Vector3) - position
	local direction = Vector3.new(delta.X, 0, delta.Z)
	if direction.Magnitude < 0.5 then
		return Vector3.zero
	end
	direction = direction.Unit
	-- Brake for corners: slow down when the car must turn a lot.
	local heading = body.CFrame.LookVector
	local turn = 1 - math.clamp(Vector3.new(heading.X, 0, heading.Z).Unit:Dot(direction), -1, 1)
	-- Far away: full speed to catch up. Close: match the player plus a bit, to close in.
	local speed = if flat.Magnitude > 160 then maxSpeed else math.min(maxSpeed, playerSpeed + 30)
	if turn > 0.15 then
		speed *= math.clamp(1 - turn, 0.35, 1)
	end
	return direction * speed
end

-- A street spot 140..260 studs from the player to spawn a cruiser in the city, facing
-- along its lane (nil if none found this try).
local random = Random.new()
function CityPursuit.SpawnPoint(playerBody: BasePart): (Vector3?, Vector3?)
	for _ = 1, 12 do
		local angle = random:NextNumber(0, math.pi * 2)
		local radius = random:NextNumber(140, 260)
		local probe = playerBody.Position + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local lane, d = Roads.FindNearestLane(probe, 20)
		if lane and lane.kind == "Street" and lane.length > 30 then
			local position, direction = Roads.GetPointAt(lane, math.clamp(d, 10, lane.length - 10))
			return position, direction
		end
	end
	return nil, nil
end

function CityPursuit.Forget(model: Model)
	plans[model] = nil
end

return CityPursuit
