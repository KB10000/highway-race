--!strict
-- Nafis 2026-11-10 (override, logged in docs/conflicts.md): police pursuit off the highway.
-- When the player leaves the highway (exit ramps, city streets), cruisers stop using the
-- highway lane model and follow the road graph instead: route through streets, junctions
-- and ramps to the player, then close in directly once near.
-- Returns world velocities; Police.driveCruisers turns them into PlaneVelocity.
--
-- 2026-11-26 (Abdur's play-test: "the police don't even come"): routing and spawning now use
-- Server/PursuitGraph, built from the rebuilt map's MapPlan. Shared/Roads only knows the old
-- downtown grid, so anywhere else SpawnPoint found no lane and Police dropped every cruiser.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local PursuitGraph = require(script.Parent.PursuitGraph)

local Highway = Contract.Highway
local CollectionService = game:GetService("CollectionService")
local Units = Contract.Units

local CityPursuit = {}

local REPLAN = 0.8 -- seconds between route searches per cruiser
local LOOK_AHEAD = 28 -- studs along the route to steer at (more when fast)
local ROUTE_REACH = 400 -- studs from a road that still routes (fields, car parks, off-road)
local DIRECT_RANGE = 140 -- closer than this (and roughly level): drive straight at the player
-- Base top speed in the city per agency (mph): County careful, State reckless.
local CITY_MPH = { County = 75, Sheriff = 95, State = 120 }
-- On a straight, a cruiser may also go this fraction of the player's real speed, so a
-- car doing 170 down a boulevard can't simply leave every cop behind (play-test).
local CITY_CHASE_FACTOR = { County = 0.95, Sheriff = 1.03, State = 1.1, Swat = 1.06, Army = 1.04 }
local FAR_BOOST = 1.32 -- extra when more than 160 studs away, to close back in ...
local NEAR_BOOST = 1.12 -- ... and from 60 studs on

PursuitGraph.Init()

local random = Random.new()

type Plan = { points: { Vector3 }, index: number, plannedAt: number }
local plans: { [Model]: Plan } = {}

-- Which carriageway of the beltway a position is on: 1 northbound, -1 southbound, 0 neither (a
-- ramp, a street, or the ground under the viaduct).
function CityPursuit.Carriageway(position: Vector3): number
	local along, lateral = Highway.Locate(position)
	if math.abs(position.Y - Highway.Point(along, lateral).Y) > 9 then
		return 0
	end
	local edge = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth + 2
	if math.abs(lateral) < edge then
		return 1
	end
	return if math.abs(lateral - Highway.GetSouthboundOffset()) < edge then -1 else 0
end

-- Whether the player has left the highway.
function CityPursuit.PlayerOffHighway(body: BasePart): boolean
	return CityPursuit.Carriageway(body.Position) == 0
end

-- The point `ahead` studs further along `plan` from the cruiser at `position` (flat), moving
-- the plan's index past waypoints already reached.
local function lookAhead(plan: Plan, position: Vector3, ahead: number): Vector3
	local points = plan.points
	local flat = Vector3.new(position.X, 0, position.Z)
	-- Closest segment from the current index on (a few segments ahead are enough per tick).
	local bestIndex, bestDistance, bestT = plan.index, math.huge, 0
	for i = plan.index, math.min(plan.index + 6, #points - 1) do
		local a, b = points[i], points[i + 1]
		local ab = b - a
		local t = if ab:Dot(ab) > 0.01 then math.clamp((flat - a):Dot(ab) / ab:Dot(ab), 0, 1) else 1
		local distance = (a + ab * t - flat).Magnitude
		if distance < bestDistance then
			bestIndex, bestDistance, bestT = i, distance, t
		end
	end
	plan.index = bestIndex
	local at = points[bestIndex]:Lerp(points[bestIndex + 1] or points[bestIndex], bestT)
	local left = ahead
	for i = bestIndex + 1, #points do
		local leg = (points[i] - at).Magnitude
		if leg >= left and leg > 0.01 then
			return at + (points[i] - at).Unit * left
		end
		left -= leg
		at = points[i]
	end
	return at
end

-- The fastest a car may go now and still make every bend of its route: it brakes in time instead of
-- turning on the spot (Abdur 2026-12-29: "instead of sudden sharp turning").
local GRIP = 85 -- studs/s^2 of cornering
local BRAKING = 110 -- studs/s^2
local STEP = 18 -- studs between the looks at the road ahead
local TIGHTEST = 24 -- studs: the sharpest bend a car takes
local function bendSpeed(plan: Plan, position: Vector3, speed: number): number
	local reach = math.min(speed * speed / (2 * BRAKING) + 40, 520)
	local before = lookAhead(plan, position, 1)
	local heading: Vector3? = nil
	local allowed = math.huge
	for away = STEP, reach, STEP do
		local at = lookAhead(plan, position, away)
		local leg = at - before
		if leg.Magnitude < 1 then
			break
		end
		local way = leg.Unit
		if heading then
			local turn = math.acos(math.clamp(heading:Dot(way), -1, 1))
			if turn > 0.03 then
				local bend = math.sqrt(GRIP * math.max(STEP / turn, TIGHTEST))
				allowed = math.min(allowed, math.sqrt(bend * bend + 2 * BRAKING * math.max(away - STEP * 1.5, 0)))
			end
		end
		heading, before = way, at
	end
	return allowed
end

-- Solid things (Abdur 2026-12-23: "phasing through everything"). Police and player cars never
-- count here: the tactics keep those apart.
local FLAT = Vector3.new(1, 0, 1)
local wallParams = RaycastParams.new() -- walls, buildings, barriers
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.CollisionGroup = "CarSolid"
local roadParams = RaycastParams.new() -- the same plus traffic and road blocks, to steer round
roadParams.FilterType = Enum.RaycastFilterType.Exclude
roadParams.RespectCanCollide = true
roadParams.CollisionGroup = "CarSolid"

-- Call every half second or so: which cars the casts skip.
function CityPursuit.RefreshSolids()
	local chasing: { Instance } = {}
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		table.insert(chasing, car)
	end
	for _, car in CollectionService:GetTagged("PoliceCar") do
		if not car:GetAttribute("Roadblock") then
			table.insert(chasing, car)
		end
	end
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Character then
			table.insert(chasing, player.Character)
		end
	end
	roadParams.FilterDescendantsInstances = chasing
	local moving = table.clone(chasing)
	for _, car in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
		table.insert(moving, car)
	end
	for _, car in CollectionService:GetTagged("PoliceCar") do
		if car:GetAttribute("Roadblock") then
			table.insert(moving, car)
		end
	end
	wallParams.FilterDescendantsInstances = moving
end

local function isSolid(hit: RaycastResult): boolean
	if math.abs(hit.Normal.Y) > 0.55 or CollectionService:HasTag(hit.Instance, "Road") then
		return false -- a slope to drive up
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	return not (model and model:FindFirstChildOfClass("Humanoid"))
end

-- Is what a cast hit something a vehicle cannot drive over or through?
function CityPursuit.IsSolid(hit: RaycastResult): boolean
	return isSolid(hit)
end

-- Where to steer to reach `target` by road: a point `ahead` studs further along the way there.
-- Nil when there is no road near one of them. (Army tanks: Server/ArmyTank.)
function CityPursuit.RouteAim(model: Model, position: Vector3, target: Vector3, ahead: number, now: number): Vector3?
	local plan = plans[model]
	if not plan or now - plan.plannedAt > REPLAN then
		local points = PursuitGraph.Route(position, target, ROUTE_REACH)
		if not points then
			plans[model] = nil
			return nil
		end
		plan = { points = points, index = 1, plannedAt = now }
		plans[model] = plan
	end
	return lookAhead(plan, position, ahead)
end

-- Every frame: a kerb in the way is no wall (Abdur 2026-12-30: "they cant cross over" onto the grass).
-- The chassis is a flat box that the drive only pushes sideways, so it gets the little hop it needs.
local CLIMB = 2 -- studs: higher than that is a wall
local climbParams = RaycastParams.new()
climbParams.CollisionGroup = "CarChassis" -- the ground only
climbParams.RespectCanCollide = true
function CityPursuit.Climb(body: BasePart, velocity: Vector3)
	local flat = velocity * FLAT
	if flat.Magnitude < 1 then
		return
	end
	local way = flat.Unit
	local reach = math.abs(way:Dot(body.CFrame.LookVector)) * body.Size.Z / 2 + math.abs(way:Dot(body.CFrame.RightVector)) * body.Size.X / 2
	local ahead = body.Position + way * (reach + 0.8 + flat.Magnitude * 0.04)
	local hit = workspace:Raycast(ahead + Vector3.new(0, 2, 0), Vector3.new(0, -5, 0), climbParams)
	local step = if hit then hit.Position.Y - (body.Position.Y - body.Size.Y / 2) else 0
	if step > 0.1 and step < CLIMB then
		local now = body.AssemblyLinearVelocity
		local lift = math.sqrt(2 * workspace.Gravity * (step + 0.15))
		if now.Y < lift * 0.6 then
			body.AssemblyLinearVelocity = Vector3.new(now.X, lift, now.Z)
		end
	end
end

-- Is there room for a parked car here, clear of buildings and street furniture?
local roomParams = OverlapParams.new()
roomParams.RespectCanCollide = true
function CityPursuit.HasRoom(frame: CFrame, size: Vector3): boolean
	for _, part in workspace:GetPartBoundsInBox(frame * CFrame.new(0, size.Y / 2 + 0.6, 0), size, roomParams) do
		if not CollectionService:HasTag(part, "Road") and not part:IsA("Terrain") then
			return false
		end
	end
	return true
end

-- Room for a cruiser at this road spot? (Bug hunt 2026-12-30: two stood inside an office block.)
local CRUISER = Vector3.new(8, 3, 20)
local function clearSpot(ground: Vector3, facing: Vector3): boolean
	return CityPursuit.HasRoom(CFrame.lookAt(ground, ground + facing * FLAT), CRUISER)
end

-- The fastest `model` may go now on the way RouteAim gave it (braking in time for the bends).
function CityPursuit.BendSpeed(model: Model, position: Vector3, speed: number): number
	local plan = plans[model]
	return if plan then bendSpeed(plan, position, speed) else math.huge
end

-- Nothing big between two cars.
function CityPursuit.ClearLine(from: Vector3, to: Vector3): boolean
	local eye = from + Vector3.new(0, 2, 0)
	local hit = workspace:Raycast(eye, to + Vector3.new(0, 2, 0) - eye, wallParams)
	return not hit or not isSolid(hit)
end

-- Studs of open road from the player's side at `direction` (up to `reach`).
function CityPursuit.OpenRoom(from: Vector3, direction: Vector3, reach: number): number
	local hit = workspace:Raycast(from + Vector3.new(0, 1.5, 0), direction * reach, wallParams)
	return if hit and isSolid(hit) then hit.Distance else reach
end

-- How far a car doing `speed` along `way` gets before it reaches what the cast hit: a car driving the
-- same way is a long way off, one coming towards us is close.
local function runTo(hit: RaycastResult, way: Vector3, speed: number): number
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	local root = model and model.PrimaryPart
	if not model or not root or not CollectionService:HasTag(model, Contract.Tags.TrafficCar) then
		return hit.Distance
	end
	local pace = root.AssemblyLinearVelocity
	if root.Anchored then -- a city car moved by the server: its Speed attribute
		pace = root.CFrame.LookVector * (tonumber(model:GetAttribute(Contract.Attributes.Speed)) or 0)
	end
	local closing = speed - pace:Dot(way)
	return if closing <= 1 then math.huge else hit.Distance * speed / closing
end

local WHISKERS = { 0, 12, -12, 25, -25, 42, -42 } -- degrees, best first
-- Steers `want` round whatever is in the way (`reach` studs matter at most): the smallest turn
-- with a clear run, or the longest one, slowed down for what is at the end of it.
function CityPursuit.Avoid(body: BasePart, want: Vector3, reach: number): Vector3
	local speed = want.Magnitude
	if speed < 8 then
		return want
	end
	local direction = want.Unit
	local look = math.min(math.clamp(speed * 0.55, 22, 110), reach)
	local origin = body.Position + Vector3.new(0, 1.4, 0)
	local size = Vector3.new(body.Size.X * 0.95, 1.6, 2)
	local best, bestRun = direction, -1
	for _, degrees in WHISKERS do
		local way = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(direction)
		local hit = workspace:Blockcast(CFrame.lookAt(origin, origin + way), size, way * look, roadParams)
		local run = if hit and isSolid(hit) then runTo(hit, way, speed) else math.huge
		if run >= look then
			return way * speed
		end
		if run > bestRun + 3 then
			best, bestRun = way, run
		end
	end
	return best * speed * math.clamp((bestRun - 10) / look, 0.12, 1)
end

-- Every frame: takes out the part of `velocity` that would carry the car into a wall before the
-- physics can stop it (at 200 mph a car covers several studs a frame).
function CityPursuit.StopAtWalls(body: BasePart, velocity: Vector3, dt: number): Vector3
	local flat = velocity * FLAT
	local speed = flat.Magnitude
	if speed < 15 then
		return velocity
	end
	local look = body.CFrame.LookVector * FLAT
	if look.Magnitude < 0.1 then
		return velocity
	end
	local origin = body.Position + Vector3.new(0, 1.2, 0)
	local size = Vector3.new(body.Size.X * 0.9, 1.6, body.Size.Z * 0.95)
	local reach = speed * dt * 2 + 1.5
	local hit = workspace:Blockcast(CFrame.lookAt(origin, origin + look), size, flat.Unit * reach, wallParams)
	if not hit or not isSolid(hit) then
		return velocity
	end
	local normal = hit.Normal * FLAT
	if normal.Magnitude < 0.01 then
		return velocity
	end
	normal = normal.Unit
	local gap = math.max(hit.Distance * -flat.Unit:Dot(normal) - 0.4, 0)
	local allowed = gap / (dt * 2)
	local into = -flat:Dot(normal)
	if into <= allowed then
		return velocity
	end
	local actual = body.AssemblyLinearVelocity
	local actualInto = -actual:Dot(normal)
	if actualInto > allowed then
		body.AssemblyLinearVelocity = actual + normal * (actualInto - allowed)
	end
	return velocity + normal * (into - allowed)
end

-- A cruiser's top speed off the highway (studs/s).
function CityPursuit.TopSpeed(agency: string, playerSpeed: number): number
	return math.max(
		Units.MphToStudsPerSecond(CITY_MPH[agency] or 90),
		playerSpeed * math.max(CITY_CHASE_FACTOR[agency] or 1, 1.05)
	)
end

-- World velocity for a cruiser chasing a player who is off the highway. `goal`: a point on the
-- road ahead of the player to cut them off at, instead of the player themself.
function CityPursuit.Velocity(
	model: Model,
	body: BasePart,
	playerBody: BasePart,
	agency: string,
	now: number,
	goal: Vector3?
): Vector3
	local position = body.Position
	local target = goal or playerBody.Position
	local toPlayer = target - position
	local flat = Vector3.new(toPlayer.X, 0, toPlayer.Z)
	local playerSpeed = playerBody.AssemblyLinearVelocity.Magnitude
	local maxSpeed =
		math.max(Units.MphToStudsPerSecond(CITY_MPH[agency] or 90), playerSpeed * (CITY_CHASE_FACTOR[agency] or 1))
	maxSpeed *= if flat.Magnitude > 160 then FAR_BOOST elseif flat.Magnitude > 60 then NEAR_BOOST else 1

	local aim: Vector3? = nil
	local bends = math.huge
	if goal and flat.Magnitude < 18 then
		return Vector3.zero -- there first: wait across their road
	elseif
		not goal
		and flat.Magnitude < DIRECT_RANGE
		and math.abs(toPlayer.Y) < 6
		and CityPursuit.ClearLine(position, target)
	then
		-- Close and on the same level: go for the car (tail just behind it).
		local behind = playerBody.AssemblyLinearVelocity
		aim = target - (if behind.Magnitude > 3 then behind.Unit * 12 else Vector3.zero)
	else
		local plan = plans[model]
		if not plan or now - plan.plannedAt > REPLAN then
			local points = PursuitGraph.Route(position, target, ROUTE_REACH)
			plan = if points then { points = points, index = 1, plannedAt = now } else nil
			plans[model] = plan
		end
		if plan then
			local speedNow = body.AssemblyLinearVelocity.Magnitude
			aim = lookAhead(plan, position, math.max(LOOK_AHEAD, speedNow * 0.3))
			bends = bendSpeed(plan, position, math.max(speedNow, 40))
		end
		aim = aim or target -- no road found: head straight for the player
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
	local speed = if goal or flat.Magnitude > 160 then maxSpeed else math.min(maxSpeed, playerSpeed + 45)
	if turn > 0.15 then
		speed *= math.clamp(1 - turn, 0.35, 1)
	end
	speed = math.min(speed, bends)
	return CityPursuit.Avoid(body, direction * speed, delta.Magnitude)
end

-- Ground (road surface) height below a flat point, near the player's height: the first hit
-- from above that isn't a car, character or police unit. Nil over a hole.
-- Raycast params skipping every car, player character and police unit.
local function sightParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = {}
	for _, tag in { Contract.Tags.TrafficCar, Contract.Tags.PlayerCar } do
		for _, car in game:GetService("CollectionService"):GetTagged(tag) do
			table.insert(skip, car)
		end
	end
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	local abdur = workspace:FindFirstChild("Abdur")
	local police = abdur and abdur:FindFirstChild("Police")
	if police then
		table.insert(skip, police)
	end
	params.FilterDescendantsInstances = skip
	return params
end

local function groundAt(point: Vector3, nearY: number): Vector3?
	local hit = workspace:Raycast(Vector3.new(point.X, nearY + 60, point.Z), Vector3.new(0, -160, 0), sightParams())
	if not hit or hit.Normal.Y < 0.85 then
		return nil
	end
	return hit.Position
end

-- A road spot 140..260 studs from the player to spawn a cruiser off the highway, facing
-- towards the player along its road (nil if none found this try). Further out (to 420) when
-- the player is far from any road; never off the ground.
-- `outOfSight`: only where the player can't see it (something big in between, or behind them).
-- Police ask for that first, so units drive up instead of appearing (Abdur 2026-12-24).
function CityPursuit.SpawnPoint(playerBody: BasePart, outOfSight: boolean?): (Vector3?, Vector3?)
	local position = playerBody.Position
	if outOfSight then
		local point, facing = CityPursuit.HiddenSpawn(playerBody, 170, 420)
		if point then
			return point, facing
		end
		local velocity = playerBody.AssemblyLinearVelocity * FLAT
		local heading = if velocity.Magnitude > 15 then velocity else playerBody.CFrame.LookVector * FLAT
		point, facing = PursuitGraph.SpawnPoint(position, 190, 400)
		local ground = point and groundAt(point, position.Y)
		if ground and facing and heading.Magnitude > 0.1 and math.abs(ground.Y - position.Y) < 40 then
			local offset = (ground - position) * FLAT
			if offset.Magnitude > 1 and offset.Unit:Dot(heading.Unit) < -0.35 and clearSpot(ground, facing) then
				return ground, facing
			end
		end
		return nil, nil
	end
	for _, band in { { 260, 420 }, { 220, 480 } } do
		for _ = 1, 3 do
			local point, facing = PursuitGraph.SpawnPoint(position, band[1], band[2])
			if point and facing then
				local ground = groundAt(point, position.Y)
				if ground and math.abs(ground.Y - position.Y) < 40 and clearSpot(ground, facing) then
					return ground, facing
				end
			end
		end
	end
	-- Off-road (fields, the countryside outside the beltway): open, level ground with nothing
	-- solid where the car would stand, facing the player.
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = true
	for _ = 1, 10 do
		local angle = random:NextNumber(0, math.pi * 2)
		local radius = random:NextNumber(160, 300)
		local probe = position + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local ground = groundAt(probe, position.Y)
		if ground and math.abs(ground.Y - position.Y) < 25 then
			local box = CFrame.new(ground + Vector3.new(0, 4, 0))
			-- And a clear line to the player: never behind the map's edge wall, a building or a
			-- sound wall it could not drive round (play-test: cruisers stuck past the EdgeWall).
			local from = ground + Vector3.new(0, 4, 0)
			local sight = workspace:Raycast(from, position + Vector3.new(0, 3, 0) - from, sightParams())
			local blocked = sight ~= nil and sight.Instance.Size.Magnitude > 20
			if not blocked and #workspace:GetPartBoundsInBox(box, Vector3.new(16, 6, 16), overlap) == 0 then
				local toPlayer = (position - ground) * Vector3.new(1, 0, 1)
				return ground, toPlayer.Unit
			end
		end
	end
	return nil, nil
end

-- A road spot `min`..`max` studs from the player that they can't see (something big in between),
-- for the police answering a mission pickup. Nil if this try found none (Police tries again).
function CityPursuit.HiddenSpawn(playerBody: BasePart, min: number, max: number): (Vector3?, Vector3?)
	local position = playerBody.Position
	local params = sightParams()
	for _ = 1, 3 do
		local point, facing = PursuitGraph.SpawnPoint(position, min, max)
		local ground = point and groundAt(point, position.Y)
		if ground and facing and math.abs(ground.Y - position.Y) < 40 then
			local away = ((ground - position) * Vector3.new(1, 0, 1)).Magnitude
			local eye = position + Vector3.new(0, 3, 0)
			local hit = workspace:Raycast(eye, ground + Vector3.new(0, 4, 0) - eye, params)
			local size = if hit then hit.Instance.Size else Vector3.zero
			if away >= min and away <= max and math.max(size.X, size.Y, size.Z) >= 14 and clearSpot(ground, facing) then
				return ground, facing
			end
		end
	end
	return nil, nil
end

-- The road `distance` studs ahead of the player, following their street the way they are
-- heading (straightest way on at junctions): ground point, flat direction of travel there and
-- the asphalt width. Nil when the player is off the roads, the road ends, or it's a ramp.
-- Used for city roadblocks, spike strips and tanks (Police).
function CityPursuit.RoadAhead(playerBody: BasePart, distance: number): (Vector3?, Vector3?, number?)
	local velocity = playerBody.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local heading = if velocity.Magnitude > 15 then velocity else playerBody.CFrame.LookVector
	local hit = PursuitGraph.Ahead(playerBody.Position, heading, distance)
	if not hit or hit.kind == "ramp" then
		return nil, nil, nil
	end
	local ground = groundAt(hit.point, playerBody.Position.Y)
	if not ground or math.abs(ground.Y - playerBody.Position.Y) > 40 then
		return nil, nil, nil
	end
	-- Streets are 80 wide with sidewalks (56 of road); the rest are road edge to edge.
	local asphalt = if hit.kind == "street" or hit.kind == "city" then hit.width * 0.7 else hit.width
	return ground, hit.direction, asphalt
end

function CityPursuit.Forget(model: Model)
	plans[model] = nil
end

return CityPursuit
