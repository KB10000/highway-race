-- Server-owned highway traffic around each player, plus near-miss detection.
-- Each lane has a fixed speed (left fastest), so traffic never rear-ends itself.
-- Fires Contract.NearMiss(player, trafficCar, edgeGap) when a player passes a
-- traffic car with its side within NearMiss.MaxEdgeGap studs.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local Units = Contract.Units
local CarBuilder = require(ReplicatedStorage.Nafis.CarBuilder)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local TrafficPaint = require(ReplicatedStorage.Nafis.TrafficPaint)
local CarBoxes = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("CarBoxes")) -- every car, police included

local TrafficConfig = CarConfig.Traffic
local NearMissConfig = CarConfig.NearMiss

local POPULATE_INTERVAL = 0.5
local DRIVE_INTERVAL = 0.1
local NEAR_MISS_INTERVAL = 1 / 20
local PASS_WINDOW = 60 -- studs: only track pass state for cars this close along the road
local MAX_SPAWNS_PER_TICK = 6 -- spread clones over populate ticks (no hitch frames)
-- Deadbands for the per-car mover writes (each write replicates).
local PLANE_DEADBAND = 0.05 -- studs/s
local YAW_DEADBAND = 0.002 -- radians
local LANE_CORRECTION_GAIN = 2
local LANE_CORRECTION_MAX = 10
local ONCOMING_SHARE = 0.4 -- share of new traffic on the southbound (oncoming) carriageway
-- Lane wander: a little off its line, eased at DRIFT_RATE studs/s, new target
-- every DRIFT_INTERVAL_MIN..MAX seconds. Subtle from a distance, real gaps up close.
-- (how far: TrafficConfig.Wander)
local DRIFT_RATE = 0.6
local DRIFT_INTERVAL_MIN, DRIFT_INTERVAL_MAX = 3, 9
-- Lane changes: every LANE_THINK_MIN..MAX s a driver may move one lane over. The
-- indicator blinks for SIGNAL_TIME first (Client/CarLights), then the car eases
-- across and settles to the new lane's speed (brake lights when slowing).
local LANE_THINK_MIN, LANE_THINK_MAX = 5, 14
local LANE_CHANGE_CHANCE = 0.5
local SIGNAL_TIME = 1.6
local ACCEL = 5 -- studs/s² when speeding up to a faster lane
local DECEL = 9 -- studs/s² when slowing to a slower lane
local CHANGE_GAP_EXTRA = 70 -- extra clear road needed on the side that closes in
local PLAYER_CLEAR = 45 -- never start moving over beside a player this close (studs along)
-- Car following: every car keeps a speed it can still stop from behind whatever is ahead
-- in its lane (traffic, players, merged city cars). Without it cars ran into anything slow
-- at full drive force and piled up (play test 2026-11-24).
local FOLLOW_GAP = 14 -- studs bumper to bumper when queued
local FOLLOW_BRAKE = 28 -- studs/s^2 planned (and allowed) braking when following
local FOLLOW_LOOK = 260 -- studs ahead that count
local SAME_LANE = Highway.LaneWidth * 0.7 -- lateral distance that counts as "in my lane"
-- A car that cannot do what it is told (stuck on a wall, knocked out of its lane, tipped,
-- off the road) for this long is removed: it only blocks and glitches.
local STUCK_SECONDS = 3

type TrafficCar = {
	model: Model,
	body: BasePart,
	rotation: CFrame, -- spawn heading; the car yaws a little off it while moving over
	align: AlignOrientation?,
	lastPlane: Vector2?, -- last drive.PlaneVelocity written
	lastYaw: number?, -- last align yaw (off `rotation`) written; nil = write next time
	lanes: { number }?, -- lanes this type may use (nil = any)
	nextThink: number, -- os.clock() when this driver next considers a lane change
	pendingLane: number?, -- signalling toward this lane
	changeAt: number, -- os.clock() when the signalled car starts moving over
	changing: boolean, -- moving over / settling into the new lane
	merging: boolean?, -- ... to get out from behind an obstacle
	lean: number?, -- how far it is turned across the road (0 straight), for others to keep clear
	yieldUntil: number, -- os.clock() until which this driver is easing off for police
	emergency: boolean, -- ambulance / fire truck: fast, siren, never yields or wanders
	halfWidth: number, -- half the visible (skin) width, for near-miss gaps
	length: number, -- visible (skin) length, for following gaps
	followCap: number?, -- speed limit from the car ahead this tick
	badSince: number?, -- os.clock() since it was stuck / out of place
	drive: LinearVelocity,
	lane: number,
	south: boolean, -- on the southbound carriageway (drives against Highway.Direction)
	drift: number, -- current sideways offset from the lane centre (studs, + = world right)
	driftTarget: number, -- where the drift is easing toward
	nextDrift: number, -- os.clock() when this driver picks a new drift
	speed: number,
	along: number,
	lateral: number,
}

type PlayerCar = {
	player: Player,
	model: Model,
	body: BasePart,
	along: number,
	lateral: number,
	lane: number?,
	heading: number, -- +1 driving along Highway.Direction, -1 against it (last known when slow)
	boosted: boolean, -- on or heading to the highway at speed: gets extra traffic ahead
}

local traffic: { [Model]: TrafficCar } = {}
local passState: { [Player]: { [Model]: number } } = {}
local lastCrash: { [Player]: number } = {}
local lastHeading: { [Player]: number } = {}
local random = Random.new()

local minBoostSpeed = Units.MphToStudsPerSecond(TrafficConfig.ApproachMinMph)
local minNearMissSpeed = Units.MphToStudsPerSecond(NearMissConfig.MinPlayerMph)

local function getFolder(): Folder
	local root = workspace:FindFirstChild("Nafis")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Nafis"
		root:SetAttribute("Owner", "Nafis")
		root.Parent = workspace
	end
	local folder = root:FindFirstChild("Traffic")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Traffic"
		folder:SetAttribute("Owner", "Nafis")
		folder.Parent = root
	end
	return folder
end

local function laneSpeed(lane: number): number
	local t = (lane - 1) / math.max(Highway.LaneCount - 1, 1)
	local mph = TrafficConfig.FastLaneMph + (TrafficConfig.SlowLaneMph - TrafficConfig.FastLaneMph) * t
	return Units.MphToStudsPerSecond(mph)
end

-- Where a car of this lane keeps: the lane's middle, and a little to its own side of the road (TrafficConfig.Spread).
local function laneLateral(lane: number, south: boolean): number
	local aside = (lane - (Highway.LaneCount + 1) / 2) * TrafficConfig.Spread
	if south then
		return Highway.GetSouthboundOffset() + Highway.GetRoadWidth() / 2 - (lane - 0.5) * Highway.LaneWidth - aside
	end
	return (lane - 0.5) * Highway.LaneWidth - Highway.GetRoadWidth() / 2 + aside
end

-- Accident scenes (Server/Accidents): lanes blocked by wrecks. Traffic brakes for them,
-- gets out of a blocked lane early and never spawns inside a scene. Refreshed every tick.
-- Anything standing in a lane counts too: police roadblocks, wrecks, parked cruisers (Abdur
-- 2026-12-24: traffic could not see them, drove in and piled up).
type Block = { along: number, south: boolean, lanes: { number }, half: number }
local BLOCK_HALF = 30 -- studs of road a scene covers either side of its centre
local BLOCK_LOOK = 420 -- start getting out of a blocked lane this far before it
local STANDING = 6 -- studs/s: slower than this is an obstacle, not traffic
local BLOCK_GAP = 10 -- extra studs kept before one, so there is room to steer round it
local HARD_BRAKE = 75 -- studs/s^2 when something stands closer than planned braking can handle
local CREEP = 9 -- studs/s while steering out from behind an obstacle
local blocks: { Block } = {}
local function addStanding(list: { Block })
	local halfRoad = Highway.GetRoadWidth() / 2 + 4
	for _, box in CarBoxes.List() do
		if box.kind == "Player" or box.velocity.Magnitude > STANDING or traffic[box.model] then
			continue
		end
		local along, lateral = Highway.Locate(box.position)
		local south = math.abs(lateral - Highway.GetSouthboundOffset()) < math.abs(lateral)
		local centre = if south then Highway.GetSouthboundOffset() else 0
		if math.abs(lateral - centre) > halfRoad or math.abs(box.position.Y - Highway.Origin.Y) > 12 then
			continue
		end
		local dir = Highway.DirectionAt(along)
		local turned = math.abs(box.look:Dot(dir))
		local across = math.sqrt(math.max(1 - turned * turned, 0))
		local halfAlong = box.halfLength * turned + box.halfWidth * across
		local halfAcross = box.halfLength * across + box.halfWidth * turned
		local lanes = {}
		for lane = 1, Highway.LaneCount do
			if math.abs(laneLateral(lane, south) - lateral) < halfAcross + 3 then
				table.insert(lanes, lane)
			end
		end
		if #lanes > 0 then
			table.insert(list, { along = along, south = south, lanes = lanes, half = halfAlong + BLOCK_GAP })
		end
	end
end

local function refreshBlocks()
	local list = {}
	for _, scene in CollectionService:GetTagged("AccidentScene") do
		local along = scene:GetAttribute("Along")
		if scene:GetAttribute("Kind") == "Beltway" and typeof(along) == "number" then
			local lanes = {}
			for n in string.gmatch(tostring(scene:GetAttribute("Lanes") or ""), "%d+") do
				table.insert(lanes, tonumber(n) :: number)
			end
			table.insert(
				list,
				{ along = along, south = scene:GetAttribute("South") == true, lanes = lanes, half = BLOCK_HALF }
			)
		end
	end
	addStanding(list)
	blocks = list
end

-- Distance ahead (studs) to an accident blocking `lane` (nil = clear for `range`). Counts a
-- scene the car is already alongside as 0.
local function blockedAhead(along: number, south: boolean, lane: number, range: number): number?
	local sign = if south then -1 else 1
	local best: number? = nil
	for _, b in blocks do
		if b.south == south and table.find(b.lanes, lane) then
			local ahead = Highway.Delta(along, b.along) * sign
			if ahead > -b.half and ahead < range then
				local d = math.max(ahead - b.half, 0)
				best = if best then math.min(best, d) else d
			end
		end
	end
	return best
end

local function getPlayerCars(): { PlayerCar }
	local result = {}
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if not car:IsA("Model") or not car:IsDescendantOf(workspace) then
			continue
		end
		local body = car.PrimaryPart
		local player = Contract.GetCarOwner(car)
		if body and player then
			local along, lateral = Highway.Locate(body.Position)
			-- Direction of travel along the road; a slow or sideways car keeps its last one.
			local velocity = body.AssemblyLinearVelocity
			local speed = velocity.Magnitude
			local alongSpeed = velocity:Dot(Highway.DirectionAt(along))
			local heading = lastHeading[player] or 1
			if speed >= minBoostSpeed and math.abs(alongSpeed) > speed * 0.3 then
				heading = if alongSpeed >= 0 then 1 else -1
				lastHeading[player] = heading
			end
			-- Within ApproachRange of either carriageway's centre line, moving fast enough.
			local offRoad = math.min(math.abs(lateral), math.abs(lateral - Highway.GetSouthboundOffset()))
			table.insert(result, {
				heading = heading,
				boosted = speed >= minBoostSpeed and offRoad <= TrafficConfig.ApproachRange,
				player = player,
				model = car,
				body = body,
				along = along,
				lateral = lateral,
				lane = Highway.GetLane(body.Position),
			})
		end
	end
	return result
end

local function removeTraffic(model: Model)
	traffic[model] = nil
	for _, state in passState do
		state[model] = nil
	end
	model:Destroy()
end

local function canSpawnAt(lane: number, south: boolean, along: number, playerCars: { PlayerCar }): boolean
	for _, b in blocks do
		if b.south == south and math.abs(Highway.Delta(along, b.along)) < BLOCK_HALF + 160 then
			return false
		end
	end
	for _, car in traffic do
		if
			car.lane == lane
			and car.south == south
			and math.abs(Highway.Delta(along, car.along)) < TrafficConfig.MinGap
		then
			return false
		end
	end
	for _, playerCar in playerCars do
		if math.abs(Highway.Delta(along, playerCar.along)) < TrafficConfig.PlayerClearance then
			return false
		end
	end
	return true
end

-- Weighted random traffic type that's allowed in `lane`.
local function pickType(lane: number)
	local total = 0
	local allowed = {}
	for _, kind in TrafficConfig.Types do
		local imported = not kind.NeedsSkin or CarBuilder.FindSkin({ "Traffic", kind.Skin }) ~= nil
		if imported and (not kind.Lanes or table.find(kind.Lanes, lane)) then
			table.insert(allowed, kind)
			total += kind.Weight
		end
	end
	local roll = random:NextNumber(0, total)
	for _, kind in allowed do
		roll -= kind.Weight
		if roll <= 0 then
			return kind
		end
	end
	return allowed[#allowed]
end

-- Mostly light, so there is room to race; now and then a wave of heavy traffic comes through
-- (Abdur 2027-01-01). Late night is thin. Server/CityTraffic reads the same number.
local function trafficDensity(): number
	local t = game:GetService("Lighting").ClockTime
	if workspace.DistributedGameTime % TrafficConfig.WaveEvery > TrafficConfig.WaveEvery - TrafficConfig.WaveSeconds then
		return TrafficConfig.WaveDensity
	elseif t >= 23 or t < 5 then
		return 0.6
	end
	return 1
end

-- The real road surface under `position` (a deck or ramp may sit a little off the
-- Highway's nominal height), so a new car never starts inside the road and sinks.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
local function onRoadSurface(position: Vector3): Vector3
	local ignore: { Instance } = CollectionService:GetTagged(Contract.Tags.PlayerCar)
	table.insert(ignore, getFolder())
	local city = getFolder().Parent and (getFolder().Parent :: Instance):FindFirstChild("CityTraffic")
	if city then
		table.insert(ignore, city)
	end
	groundParams.FilterDescendantsInstances = ignore

	local hit = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -12, 0), groundParams)
	if hit and math.abs(hit.Position.Y - position.Y) < 4 then
		return Vector3.new(position.X, hit.Position.Y, position.Z)
	end
	return position
end

local function spawnTraffic(lane: number, south: boolean, along: number)
	local position = onRoadSurface(Highway.Point(along, laneLateral(lane, south)))

	local heading = if south then -Highway.DirectionAt(along) else Highway.DirectionAt(along)
	local colors = TrafficConfig.Colors
	local kind = pickType(lane)
	-- Now and then an ambulance or fire truck in the fast lane (once its model exists).
	local emergency = false
	if lane == 1 and random:NextNumber() < TrafficConfig.EmergencyChance then
		local options = TrafficConfig.Emergency
		local pick = options[random:NextInteger(1, #options)]
		if CarBuilder.FindSkin({ "Traffic", pick.Skin }) then
			kind, emergency = pick, true
		end
	end
	-- A few yellow cabs on the highway too (more in the city, Server/CityTraffic).
	local cab = not emergency and kind.Skin == "Sedan" and random:NextNumber() < 0.15
	local paint = if emergency
		then (if kind.Skin == "FireTruck" then Color3.fromRGB(190, 18, 18) else Color3.fromRGB(240, 240, 236))
		elseif cab then Color3.fromRGB(245, 190, 20)
		elseif kind.Paint then kind.Paint
		else colors[random:NextInteger(1, #colors)]
	local model = CarBuilder.BuildTrafficCar(CFrame.lookAt(position, position + heading), kind.Size, paint, kind.Skin)
	if kind.NeedsSkin then
		TrafficPaint.PaintKit(model, paint)
	end
	if cab then
		CarBuilder.AddTaxiSign(model)
	end
	if emergency then
		-- Imported FBX parts arrive grey: finish the emergency-only pieces by name.
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				if part.Name == "Cargo" then
					part.Color = paint
				elseif part.Name == "Stripe" then
					part.Color = if kind.Skin == "FireTruck"
						then Color3.fromRGB(240, 210, 60)
						else Color3.fromRGB(210, 20, 20)
				elseif part.Name == "Ladder" then
					part.Color = Color3.fromRGB(190, 192, 196)
					part.Material = Enum.Material.Metal
				end
			end
		end
		model:SetAttribute("Emergency", true)
		model:SetAttribute("Siren", true)
	end
	model:SetAttribute("TrafficType", kind.Skin)
	if kind.Hazard then
		model:SetAttribute("Hazard", kind.Hazard)
	end
	model:SetAttribute("Owner", "Nafis")
	model:SetAttribute(Contract.Attributes.Speed, laneSpeed(lane))
	CollectionService:AddTag(model, Contract.Tags.TrafficCar)
	model.Parent = getFolder()

	local body = model.PrimaryPart :: BasePart
	pcall(body.SetNetworkOwner, body, nil)
	local speed = laneSpeed(lane)
	body.AssemblyLinearVelocity = heading * speed

	traffic[model] = {
		model = model,
		body = body,
		halfWidth = (model:GetAttribute("Width") or kind.Size.X) / 2,
		length = math.max(model:GetExtentsSize().Z, kind.Size.Z),
		drive = body:FindFirstChild("Drive") :: LinearVelocity,
		lane = lane,
		south = south,
		speed = speed,
		along = along,
		lateral = laneLateral(lane, south),
		drift = 0,
		driftTarget = 0,
		nextDrift = os.clock() + random:NextNumber(1, DRIFT_INTERVAL_MAX),
		rotation = CFrame.lookAt(Vector3.zero, heading),
		align = body:FindFirstChild("Align") :: AlignOrientation?,
		lanes = kind.Lanes,
		nextThink = os.clock() + random:NextNumber(LANE_THINK_MIN, LANE_THINK_MAX),
		pendingLane = nil,
		changeAt = 0,
		changing = false,
		yieldUntil = 0,
		emergency = emergency,
	}
end

-- Is `lane` clear enough for `car` to move into right now? The side the new lane's
-- traffic closes in from (behind when speeding up, ahead when slowing) needs more room.
-- `merging`: getting out from behind an obstacle. Smaller gaps will do, and a lane that is blocked
-- further on is fine on the way to the free one (following stops the car in time).
local function laneIsClear(car: TrafficCar, lane: number, playerCars: { PlayerCar }, merging: boolean?): boolean
	if not merging and blockedAhead(car.along, car.south, lane, BLOCK_LOOK) then
		return false -- never move over into a lane an accident blocks
	end
	local faster = laneSpeed(lane) > car.speed
	local sign = if car.south then -1 else 1 -- +: ahead of this car
	for _, other in traffic do
		if other == car or other.south ~= car.south then
			continue
		end
		if other.lane ~= lane and other.pendingLane ~= lane then
			continue
		end
		local ahead = Highway.Delta(car.along, other.along) * sign
		local needAhead = TrafficConfig.MinGap + (if faster then 0 else CHANGE_GAP_EXTRA)
		local needBehind = TrafficConfig.MinGap + (if faster then CHANGE_GAP_EXTRA else 0)
		if merging then
			local bumper = (car.length + other.length) / 2 + 6
			needAhead = bumper + math.max(car.speed - other.speed, 0)
			needBehind = bumper + math.max(other.speed - car.speed, 0) * 1.3
		end
		if ahead >= 0 and ahead < needAhead or ahead < 0 and -ahead < needBehind then
			return false
		end
	end
	local targetLateral = laneLateral(lane, car.south)
	for _, playerCar in playerCars do
		if
			math.abs(Highway.Delta(car.along, playerCar.along)) < PLAYER_CLEAR
			and math.abs(playerCar.lateral - targetLateral) < Highway.LaneWidth
		then
			return false
		end
	end
	return true
end

local function setAttr(model: Model, name: string, value: any)
	if model:GetAttribute(name) ~= value then
		model:SetAttribute(name, value)
	end
end

-- Police with sirens on (chasing cruisers: a Mode set, not a parked roadblock), as
-- highway positions, for traffic to make way.
type Siren = { along: number, lateral: number, south: boolean }
local function chasingPolice(): { Siren }
	local list = {}
	for _, police in CollectionService:GetTagged("PoliceCar") do
		if not police:IsA("Model") or police:GetAttribute("Roadblock") or not police:GetAttribute("Mode") then
			continue
		end
		local body = police.PrimaryPart
		if body then
			local along, lateral = Highway.Locate(body.Position)
			table.insert(list, {
				along = along,
				lateral = lateral,
				south = math.abs(lateral - Highway.GetSouthboundOffset()) < math.abs(lateral),
			})
		end
	end
	-- Our own ambulances / fire trucks run sirens too.
	for _, car in traffic do
		if car.emergency then
			table.insert(list, { along = car.along, lateral = car.lateral, south = car.south })
		end
	end
	return list
end

-- A siren coming up behind in this lane (or the next one over): signal, move right
-- (toward the slow lanes) if there's room, else left, and ease off for a few seconds.
local YIELD_RANGE, YIELD_SECONDS, YIELD_SPEED = 170, 4, 0.75
local function yieldToPolice(car: TrafficCar, now: number, sirens: { Siren }, playerCars: { PlayerCar })
	if car.pendingLane or car.changing then
		return
	end
	local sign = if car.south then -1 else 1
	for _, siren in sirens do
		local behind = Highway.Delta(siren.along, car.along) * sign
		if siren.south == car.south and behind > 0 and behind < YIELD_RANGE then
			if math.abs(siren.lateral - car.lateral) < Highway.LaneWidth * 1.4 then
				car.yieldUntil = now + YIELD_SECONDS
				for _, step in { 1, -1 } do
					local target = car.lane + step
					local allowed = target >= 1
						and target <= Highway.LaneCount
						and (not car.lanes or table.find(car.lanes, target) ~= nil)
					if allowed and laneIsClear(car, target, playerCars) then
						car.pendingLane = target
						car.changeAt = now + SIGNAL_TIME * 0.4 -- a quick look, then over
						setAttr(car.model, "Signal", step)
						break
					end
				end
				return
			end
		end
	end
end

-- Lane-change thinking, signalling and speed easing for one car (DRIVE_INTERVAL step).
local function updateLaneChange(car: TrafficCar, now: number, playerCars: { PlayerCar }, sirens: { Siren })
	if #sirens > 0 and not car.emergency then
		yieldToPolice(car, now, sirens, playerCars)
	end
	-- An accident ahead in this lane: get out now (either side that's free), no dice roll.
	if not car.pendingLane and not car.changing and blockedAhead(car.along, car.south, car.lane, BLOCK_LOOK) then
		-- One lane at a time towards the nearest lane that is free all the way.
		local free: number? = nil
		for lane = 1, Highway.LaneCount do
			if
				not blockedAhead(car.along, car.south, lane, BLOCK_LOOK)
				and (not free or math.abs(lane - car.lane) < math.abs(free - car.lane))
			then
				free = lane
			end
		end
		if free then
			local step = math.sign(free - car.lane)
			if laneIsClear(car, car.lane + step, playerCars, true) then
				car.pendingLane = car.lane + step
				car.changeAt = now + SIGNAL_TIME * 0.4
				car.merging = true
				setAttr(car.model, "Signal", step)
			end
		end
	end
	if not car.emergency and not car.pendingLane and not car.changing and now >= car.nextThink then
		car.nextThink = now + random:NextNumber(LANE_THINK_MIN, LANE_THINK_MAX)
		-- Stuck behind something slow: look for a way round every time.
		local held = car.followCap ~= nil and car.followCap < laneSpeed(car.lane) * 0.8
		if held or random:NextNumber() < LANE_CHANGE_CHANCE then
			local target = car.lane + (if random:NextNumber() < 0.5 then -1 else 1)
			if target < 1 or target > Highway.LaneCount then
				target = car.lane - (target - car.lane)
			end
			local allowed = not car.lanes or table.find(car.lanes, target) ~= nil
			if allowed and laneIsClear(car, target, playerCars) then
				car.pendingLane = target
				car.changeAt = now + SIGNAL_TIME
				-- Driver-relative: lane 1 is the driver's left on both carriageways.
				setAttr(car.model, "Signal", if target < car.lane then -1 else 1)
			end
		end
	end

	if car.pendingLane and now >= car.changeAt then
		local target = car.pendingLane
		car.pendingLane = nil
		if laneIsClear(car, target, playerCars, car.merging) then
			car.lane = target
			car.drift, car.driftTarget = 0, 0
			car.changing = true
		else
			car.merging = nil
			setAttr(car.model, "Signal", nil) -- gap closed while signalling: stay put
		end
	end

	-- Ease to the lane's speed (slower while making way for police).
	local want = laneSpeed(car.lane) * (if now < car.yieldUntil then YIELD_SPEED else 1)
	local following = car.followCap ~= nil and car.followCap < want
	if following then
		want = car.followCap :: number
	end
	if car.emergency then
		-- Fast, but never into the back of someone who could not get out of the way.
		want = laneSpeed(car.lane) * TrafficConfig.EmergencySpeed
		if car.followCap then
			want = math.min(want, car.followCap) -- accidents and anything stopped ahead
		end
		local sign = if car.south then -1 else 1
		for _, other in traffic do
			if other ~= car and other.south == car.south and other.lane == car.lane then
				local ahead = Highway.Delta(car.along, other.along) * sign
				if ahead > 0 and ahead < 70 then
					want = math.min(want, other.speed)
				end
			end
		end
	end
	setAttr(car.model, "Yielding", if now < car.yieldUntil then true else nil) -- making way for police
	if car.speed < want then
		car.speed = math.min(car.speed + ACCEL * DRIVE_INTERVAL, want)
	elseif car.speed > want then
		local brake = if not following then DECEL elseif car.speed > want * 1.15 + 3 then HARD_BRAKE else FOLLOW_BRAKE
		car.speed = math.max(car.speed - brake * DRIVE_INTERVAL, want)
	end
	setAttr(car.model, "Braking", if car.speed > want + 0.5 then true else nil)
	-- Quantised (0.5 studs/s): only real speed changes replicate.
	setAttr(car.model, Contract.Attributes.Speed, math.floor(car.speed * 2 + 0.5) / 2)

	if car.changing then
		if math.abs(laneLateral(car.lane, car.south) - car.lateral) < 1.2 then
			car.changing = false
			car.merging = nil
			setAttr(car.model, "Signal", nil)
		end
	end
end

local function countNear(along: number, heading: number): number
	local count = 0
	for _, car in traffic do
		local relative = Highway.Delta(along, car.along) * heading
		if relative > -TrafficConfig.DespawnBehind and relative < TrafficConfig.DespawnAhead then
			count += 1
		end
	end
	return count
end

local function populate()
	refreshBlocks()
	local playerCars = getPlayerCars()

	-- Remove traffic no player can see, or that fell off the highway.
	for model, car in traffic do
		local keep = false
		if model.Parent and car.body.Position.Y > Highway.Origin.Y - 50 then
			for _, playerCar in playerCars do
				local relative = Highway.Delta(playerCar.along, car.along) * playerCar.heading
				if relative > -TrafficConfig.DespawnBehind and relative < TrafficConfig.DespawnAhead then
					keep = true
					break
				end
			end
		end
		if not keep then
			removeTraffic(model)
		end
	end

	-- Top up each player's window. While it is sparse (just spawned, just
	-- looped) fill the whole window; otherwise add cars far ahead, out of view.
	-- A player on or heading to the highway at speed gets ApproachExtra more cars in the
	-- stretch ahead (their direction of travel), capped lower in total (ApproachGlobalMax).
	local density = trafficDensity()
	if workspace:GetAttribute("TrafficDensity") ~= density then
		workspace:SetAttribute("TrafficDensity", density)
	end
	local spawned = 0
	for _, playerCar in playerCars do
		local boosted = playerCar.boosted
		local heading = playerCar.heading
		local wanted =
			math.floor((TrafficConfig.PerPlayer + (if boosted then TrafficConfig.ApproachExtra else 0)) * density + 0.5)
		local cap = if boosted then TrafficConfig.ApproachGlobalMax else TrafficConfig.GlobalMax
		local attempts = 0
		while
			countNear(playerCar.along, heading) < wanted
			and attempts < 12
			and spawned < MAX_SPAWNS_PER_TICK
			and #CollectionService:GetTagged(Contract.Tags.TrafficCar) < cap
		do
			attempts += 1
			local sparse = countNear(playerCar.along, heading) < wanted / 2
			local minAhead = if sparse then TrafficConfig.SparseAhead else TrafficConfig.SpawnAhead * 0.7
			local along =
				Highway.Wrap(playerCar.along + heading * random:NextNumber(minAhead, TrafficConfig.SpawnAhead))
			local lane = random:NextInteger(1, Highway.LaneCount)
			local south = random:NextNumber()
				< (if boosted then TrafficConfig.ApproachOncomingShare else ONCOMING_SHARE)
			if canSpawnAt(lane, south, along, playerCars) then
				spawnTraffic(lane, south, along)
				spawned += 1
			end
		end
	end
end

-- Everything a traffic car could run into, as highway positions: other traffic, players and
-- city cars that merged onto the highway (anchored, so a hit stops a physics car dead).
type Obstacle = {
	along: number,
	lateral: number,
	velocity: Vector3,
	speed: number?,
	south: boolean?,
	length: number,
	car: TrafficCar?,
	standing: boolean?, -- a block: a merging car may creep out from behind it
}
local function obstacles(playerCars: { PlayerCar }): { Obstacle }
	local list: { Obstacle } = {}
	for _, car in traffic do
		table.insert(list, {
			along = car.along,
			lateral = car.lateral,
			velocity = Vector3.zero,
			speed = car.speed,
			south = car.south,
			length = car.length,
			car = car,
		})
	end
	for _, playerCar in playerCars do
		table.insert(list, {
			along = playerCar.along,
			lateral = playerCar.lateral,
			velocity = playerCar.body.AssemblyLinearVelocity,
			length = playerCar.body.Size.Z,
		})
	end
	for _, b in blocks do
		for _, lane in b.lanes do
			table.insert(list, {
				along = b.along,
				lateral = laneLateral(lane, b.south),
				velocity = Vector3.zero,
				speed = 0,
				south = b.south,
				length = b.half * 2,
				standing = true,
			})
		end
	end
	local halfRoad = Highway.GetRoadWidth() + math.abs(Highway.GetSouthboundOffset())
	for _, model in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
		local root = model:IsA("Model") and model:GetAttribute("City") and model.PrimaryPart
		if root and root.Anchored then
			local along, lateral = Highway.Locate(root.Position)
			if math.abs(lateral) < halfRoad then
				local speed = model:GetAttribute(Contract.Attributes.Speed)
				table.insert(list, {
					along = along,
					lateral = lateral,
					velocity = root.CFrame.LookVector * (if typeof(speed) == "number" then speed else 0),
					length = root.Size.Z,
				})
			end
		end
	end
	return list
end

-- Half the road width a car takes up: a long truck turning out of its lane needs far more.
local function halfAcross(car: TrafficCar): number
	return car.halfWidth + car.length / 2 * (car.lean or 0)
end

-- Highest speed this car can drive and still stop behind the nearest thing ahead in its lane.
local function followCap(car: TrafficCar, heading: Vector3, list: { Obstacle }): number?
	local sign = if car.south then -1 else 1
	local best: number? = nil
	for _, o in list do
		local reach = SAME_LANE
		if o.car and (car.changing or o.car.changing) then
			reach = math.max(reach, halfAcross(car) + halfAcross(o.car) + 0.6)
		end
		if o.car == car or math.abs(o.lateral - car.lateral) > reach then
			continue
		end
		if o.south ~= nil and o.south ~= car.south then
			continue
		end
		local ahead = Highway.Delta(car.along, o.along) * sign
		if ahead <= 0 or ahead > FOLLOW_LOOK then
			continue
		end
		local leaderSpeed = math.max(if o.speed then o.speed else o.velocity:Dot(heading), 0)
		local gap = ahead - (car.length + o.length) / 2 - FOLLOW_GAP
		local cap = math.sqrt(leaderSpeed * leaderSpeed + 2 * FOLLOW_BRAKE * math.max(gap, 0))
		if gap <= 0 then
			cap = math.min(cap, leaderSpeed * 0.8)
		end
		if o.standing and car.merging and car.changing and gap > -FOLLOW_GAP - BLOCK_GAP * 0.6 then
			cap = math.max(cap, CREEP) -- steering out: keep rolling, or it could never leave
		end
		best = if best then math.min(best, cap) else cap
	end
	return best
end

local function drive()
	refreshBlocks()
	local playerCars = getPlayerCars()
	local now = os.clock()
	local sirens = chasingPolice()
	local list = obstacles(playerCars)
	for model, car in traffic do
		if not model.Parent then
			continue
		end
		-- Wrecked (Contract.WreckCar): crash physics owns it now and cleans it up.
		if model:GetAttribute(Contract.Attributes.Wrecked) then
			traffic[model] = nil
			for _, state in passState do
				state[model] = nil
			end
			continue
		end
		local position = car.body.Position
		car.along, car.lateral = Highway.Locate(position)
		-- Follow the beltway round its curves: drive axes and facing track the road direction.
		local roadDir = Highway.DirectionAt(car.along)
		local heading = if car.south then -roadDir else roadDir
		if car.drive.PrimaryTangentAxis:Dot(heading) < 0.99999 then
			car.drive.PrimaryTangentAxis = heading
			car.drive.SecondaryTangentAxis = heading:Cross(Highway.Up)
			car.rotation = CFrame.lookAt(Vector3.zero, heading)
			car.lastYaw = nil
		end
		-- The drive's sideways axis is the car's right, which is world -Right when southbound.
		-- Human drivers wander a little inside their lane now and then: a slow ease
		-- toward a new small offset, often back to the centre. Opens and closes gaps.
		-- Stuck or out of place for a few seconds: remove it before it blocks or glitches.
		local actual = car.body.AssemblyLinearVelocity:Dot(heading)
		local bad = (car.speed > 15 and actual < car.speed * 0.35)
			or math.abs(laneLateral(car.lane, car.south) - car.lateral) > Highway.LaneWidth * 1.3
			or car.body.CFrame.UpVector.Y < 0.6
			or math.abs(position.Y - Highway.Origin.Y) > 12
		if bad then
			car.badSince = car.badSince or now
			if now - (car.badSince :: number) > STUCK_SECONDS then
				removeTraffic(model)
				continue
			end
		else
			car.badSince = nil
		end
		car.followCap = followCap(car, heading, list)
		updateLaneChange(car, now, playerCars, sirens)

		if now >= car.nextDrift and not car.changing then
			car.nextDrift = now + random:NextNumber(DRIFT_INTERVAL_MIN, DRIFT_INTERVAL_MAX)
			car.driftTarget = if random:NextNumber() < 0.45 then 0 else random:NextNumber(-TrafficConfig.Wander, TrafficConfig.Wander)
		end
		car.drift += math.clamp(car.driftTarget - car.drift, -DRIFT_RATE * DRIVE_INTERVAL, DRIFT_RATE * DRIVE_INTERVAL)
		local sideSign = if car.south then -1 else 1
		-- (a queued car steers out, it does not slide sideways; a long truck turns less)
		local sideways =
			math.min(LANE_CORRECTION_MAX, math.max(car.speed * (if car.length > 18 then 0.45 else 0.7), 0.5))
		local correction = math.clamp(
			sideSign * (laneLateral(car.lane, car.south) + car.drift - car.lateral) * LANE_CORRECTION_GAIN,
			-sideways,
			sideways
		)
		local plane = Vector2.new(car.speed, correction)
		if not car.lastPlane or (plane - car.lastPlane).Magnitude > PLANE_DEADBAND then
			car.lastPlane = plane
			car.drive.PlaneVelocity = plane
		end
		-- Nose into the sideways motion (mostly visible during lane changes).
		if car.align then
			local yaw = -math.atan2(correction, math.max(car.speed, 1))
			car.lean = math.abs(math.sin(yaw))
			if not car.lastYaw or math.abs(yaw - car.lastYaw) > YAW_DEADBAND then
				car.lastYaw = yaw
				car.align.CFrame = car.rotation * CFrame.Angles(0, yaw, 0)
			end
		end
	end
end

local function detectNearMisses()
	local now = os.clock()
	for _, playerCar in getPlayerCars() do
		local player = playerCar.player
		local state = passState[player]
		if not state then
			state = {}
			passState[player] = state
		end
		local velocity = playerCar.body.AssemblyLinearVelocity
		local speed = velocity.Magnitude
		-- +1 when the player drives along Direction, -1 when driving south: "ahead" flips.
		local heading = if velocity:Dot(Highway.DirectionAt(playerCar.along)) >= 0 then 1 else -1
		local crashedRecently = lastCrash[player] ~= nil and now - lastCrash[player] < NearMissConfig.CrashGrace

		local playerPosition = playerCar.body.Position
		for model, car in traffic do
			local position = car.body.Position
			-- Cheap straight-line check first: farther than the window plus any lateral
			-- offset means farther along the road too.
			if (position - playerPosition).Magnitude > PASS_WINDOW + 80 then
				state[model] = nil
				continue
			end
			local carAlong, carLateral = Highway.Locate(position)
			local relative = Highway.Delta(playerCar.along, carAlong) * heading -- > 0: ahead
			if math.abs(relative) > PASS_WINDOW then
				state[model] = nil
				continue
			end
			local previous = state[model]
			state[model] = relative
			if previous and previous > 0 and relative <= 0 and speed >= minNearMissSpeed and not crashedRecently then
				local lateralGap = math.abs(carLateral - playerCar.lateral)

				local playerWidth = playerCar.model:GetAttribute("Width") or playerCar.body.Size.X
				local edgeGap = lateralGap - playerWidth / 2 - car.halfWidth
				if edgeGap >= -NearMissConfig.Slack and edgeGap <= NearMissConfig.MaxEdgeGap then
					Contract.NearMiss:Fire(player, model, math.max(edgeGap, 0))
				end
			end
		end
	end
end

Contract.Crash:Connect(function(player)
	lastCrash[player] = os.clock()
end)

game:GetService("Players").PlayerRemoving:Connect(function(player)
	passState[player] = nil
	lastCrash[player] = nil
	lastHeading[player] = nil
end)

-- After a loop, the player is far from their old traffic: clear pass state so
-- no false near misses fire, and let populate() refill around the new position.
Contract.CarTeleported:Connect(function(player)
	passState[player] = nil
end)

local populateTimer, driveTimer, nearMissTimer = 0, 0, 0
RunService.Heartbeat:Connect(function(dt)
	populateTimer += dt
	driveTimer += dt
	nearMissTimer += dt
	if driveTimer >= DRIVE_INTERVAL then
		driveTimer = 0
		drive()
	end
	if nearMissTimer >= NEAR_MISS_INTERVAL then
		nearMissTimer = 0
		detectNearMisses()
	end
	if populateTimer >= POPULATE_INTERVAL then
		populateTimer = 0
		populate()
	end
end)
