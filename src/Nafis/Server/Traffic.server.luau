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

local TrafficConfig = CarConfig.Traffic
local NearMissConfig = CarConfig.NearMiss

local POPULATE_INTERVAL = 0.5
local DRIVE_INTERVAL = 0.1
local NEAR_MISS_INTERVAL = 1 / 20
local PASS_WINDOW = 60 -- studs: only track pass state for cars this close along the road
local LANE_CORRECTION_GAIN = 2
local LANE_CORRECTION_MAX = 10
local ONCOMING_SHARE = 0.4 -- share of new traffic on the southbound (oncoming) carriageway
-- Lane wander: up to DRIFT_MAX studs off centre, eased at DRIFT_RATE studs/s, new target
-- every DRIFT_INTERVAL_MIN..MAX seconds. Subtle from a distance, real gaps up close.
local DRIFT_MAX = 1.6
local DRIFT_RATE = 0.6
local DRIFT_INTERVAL_MIN, DRIFT_INTERVAL_MAX = 3, 9

type TrafficCar = {
	model: Model,
	body: BasePart,
	halfWidth: number, -- half the visible (skin) width, for near-miss gaps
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
}

local traffic: { [Model]: TrafficCar } = {}
local passState: { [Player]: { [Model]: number } } = {}
local lastCrash: { [Player]: number } = {}
local random = Random.new()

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

local function laneLateral(lane: number, south: boolean): number
	if south then
		return Highway.GetLateralOffset(Highway.GetSouthboundLaneCenter(lane, 0))
	end
	return (lane - 0.5) * Highway.LaneWidth - Highway.GetRoadWidth() / 2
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
			table.insert(result, {
				player = player,
				model = car,
				body = body,
				along = Highway.GetDistanceAlong(body.Position),
				lateral = Highway.GetLateralOffset(body.Position),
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
	if along < 50 or along > Highway.WrapAt - 100 then
		return false
	end
	for _, car in traffic do
		if car.lane == lane and car.south == south and math.abs(car.along - along) < TrafficConfig.MinGap then
			return false
		end
	end
	for _, playerCar in playerCars do
		if math.abs(playerCar.along - along) < TrafficConfig.PlayerClearance then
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
		if not kind.Lanes or table.find(kind.Lanes, lane) then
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

local function spawnTraffic(lane: number, south: boolean, along: number)
	local position = if south then Highway.GetSouthboundLaneCenter(lane, along) else Highway.GetLaneCenter(lane, along)
	local heading = if south then -Highway.Direction else Highway.Direction
	local colors = TrafficConfig.Colors
	local kind = pickType(lane)
	local model = CarBuilder.BuildTrafficCar(
		CFrame.lookAt(position, position + heading),
		kind.Size,
		colors[random:NextInteger(1, #colors)],
		kind.Skin
	)
	model:SetAttribute("TrafficType", kind.Skin)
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
		drive = body:FindFirstChild("Drive") :: LinearVelocity,
		lane = lane,
		south = south,
		speed = speed,
		along = along,
		lateral = laneLateral(lane, south),
		drift = 0,
		driftTarget = 0,
		nextDrift = os.clock() + random:NextNumber(1, DRIFT_INTERVAL_MAX),
	}
end

local function countNear(along: number): number
	local count = 0
	for _, car in traffic do
		local relative = car.along - along
		if relative > -TrafficConfig.DespawnBehind and relative < TrafficConfig.DespawnAhead then
			count += 1
		end
	end
	return count
end

local function populate()
	local playerCars = getPlayerCars()

	-- Remove traffic no player can see, or that fell off the highway.
	for model, car in traffic do
		local keep = false
		if
			model.Parent
			and car.along < Highway.WrapAt
			and car.along > -150
			and car.body.Position.Y > Highway.Origin.Y - 50
		then
			for _, playerCar in playerCars do
				local relative = car.along - playerCar.along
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
	for _, playerCar in playerCars do
		local attempts = 0
		while countNear(playerCar.along) < TrafficConfig.PerPlayer and attempts < 12 do
			attempts += 1
			local sparse = countNear(playerCar.along) < TrafficConfig.PerPlayer / 2
			local minAhead = if sparse then 150 else TrafficConfig.SpawnAhead * 0.7
			local along = playerCar.along + random:NextNumber(minAhead, TrafficConfig.SpawnAhead)
			local lane = random:NextInteger(1, Highway.LaneCount)
			local south = random:NextNumber() < ONCOMING_SHARE
			if canSpawnAt(lane, south, along, playerCars) then
				spawnTraffic(lane, south, along)
			end
		end
	end
end

local function drive()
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
		car.along = Highway.GetDistanceAlong(position)
		car.lateral = Highway.GetLateralOffset(position)
		-- The drive's sideways axis is the car's right, which is world -Right when southbound.
		-- Human drivers wander a little inside their lane now and then: a slow ease
		-- toward a new small offset, often back to the centre. Opens and closes gaps.
		local now = os.clock()
		if now >= car.nextDrift then
			car.nextDrift = now + random:NextNumber(DRIFT_INTERVAL_MIN, DRIFT_INTERVAL_MAX)
			car.driftTarget = if random:NextNumber() < 0.45 then 0 else random:NextNumber(-DRIFT_MAX, DRIFT_MAX)
		end
		car.drift += math.clamp(car.driftTarget - car.drift, -DRIFT_RATE * DRIVE_INTERVAL, DRIFT_RATE * DRIVE_INTERVAL)
		local sideSign = if car.south then -1 else 1
		local correction = math.clamp(
			sideSign * (laneLateral(car.lane, car.south) + car.drift - car.lateral) * LANE_CORRECTION_GAIN,
			-LANE_CORRECTION_MAX,
			LANE_CORRECTION_MAX
		)
		car.drive.PlaneVelocity = Vector2.new(car.speed, correction)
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
		local heading = if velocity:Dot(Highway.Direction) >= 0 then 1 else -1
		local crashedRecently = lastCrash[player] ~= nil and now - lastCrash[player] < NearMissConfig.CrashGrace

		for model, car in traffic do
			local position = car.body.Position
			local relative = (Highway.GetDistanceAlong(position) - playerCar.along) * heading -- > 0: ahead
			if math.abs(relative) > PASS_WINDOW then
				state[model] = nil
				continue
			end
			local previous = state[model]
			state[model] = relative
			if previous and previous > 0 and relative <= 0 and speed >= minNearMissSpeed and not crashedRecently then
				local lateralGap = math.abs(Highway.GetLateralOffset(position) - playerCar.lateral)
				local playerWidth = playerCar.model:GetAttribute("Width") or playerCar.body.Size.X
				local edgeGap = lateralGap - playerWidth / 2 - car.halfWidth
				if edgeGap >= 0 and edgeGap <= NearMissConfig.MaxEdgeGap then
					Contract.NearMiss:Fire(player, model, edgeGap)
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
