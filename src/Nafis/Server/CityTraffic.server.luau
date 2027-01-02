-- City traffic: server-moved (anchored) cars that follow the Shared.Roads street graph
-- around players inside the city, keep their distance, stop at red lights and pick a
-- random way at each junction. Fires Contract.NearMiss like highway traffic.
-- Highway traffic stays in Traffic.server.luau.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
-- The whole map's lanes, not only downtown's (Abdur 2026-12-22): Abdur/Shared/StreetNet has the
-- same calls as Shared/Roads and falls back to it for the city grid.
local Roads = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("StreetNet"))
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local CarBuilder = require(ReplicatedStorage.Nafis.CarBuilder)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local TrafficInterp = require(ReplicatedStorage.Nafis.TrafficInterp)
local TrafficPaint = require(ReplicatedStorage.Nafis.TrafficPaint)
-- Every car on the map as boxes, police and players too (Abdur 2026-12-24: nothing drives through
-- anything any more).
local CarBoxes = require(ReplicatedStorage.Abdur.CarBoxes)

local FadeOut = require(game:GetService("ServerScriptService").Abdur.FadeOut)

local Highway = Contract.Highway
local Units = Contract.Units
local TrafficConfig = CarConfig.Traffic
local NearMissConfig = CarConfig.NearMiss

local PER_PLAYER = 16 -- downtown; StreetNet.CarShare thins it out towards the farmland
local SPAWN_MIN, SPAWN_MAX = 200, 560 -- studs from the player
local LEAD = 1.6 -- seconds: a fast driver's cars appear around where they are heading
local LEAD_MAX = 320
local DESPAWN = 700
local STEP = TrafficInterp.STEP -- fixed: clients (TrafficSmoothing) expect even pose spacing
local MAX_SPAWNS_PER_TICK = 4 -- spread clones over populate ticks (no hitch frames)
local GAP = 12 -- studs bumper to bumper when queued
local STOP_LINE = 3 -- stop this far before the lane end on red
local ACCEL, BRAKE = 18, 40 -- studs/s^2
local PATH_STEP = 3 -- studs between looks along the way ahead
local PATH_AIR = 3 -- studs kept to anything standing in the way
local CROSS_SECONDS = 0.7 -- how far ahead a crossing car's way counts as taken
local KNOT_SECONDS = 8 -- cars waiting on each other in a ring this long: one of them leaves
local CAB_COLOR = Color3.fromRGB(245, 190, 20) -- yellow cab share
local CAB_SHARE = 0.35 -- of sedans and hatchbacks
local ON_RAMP_CHANCE = 0.35 -- frontage cars that take an on-ramp when they pass one
local HIGHWAY_RUN = 400 -- after merging, a city car drives this far up the highway, then leaves

-- Built once Abdur's streets stand (Server/StreetBuilder); no city cars until then.
local lanesReady = false
task.spawn(function()
	local abdur = workspace:WaitForChild("Abdur", 120)
	if abdur then
		abdur:WaitForChild("Streets", 180)
	end
	Roads.Init()
	lanesReady = true
end)

type Car = {
	model: Model,
	root: BasePart, -- anchored PrimaryPart: the skin is welded to it and follows
	rootOffset: CFrame, -- root relative to the road pose
	hitbox: BasePart?, -- anchored too (CarController reads hit.Anchored), moved alongside
	hitOffset: CFrame?,
	position: Vector3, -- road pose from the last step (leftTurnBlocked reads these)
	direction: Vector3,
	lane: Roads.Lane,
	d: number, -- distance along lane
	speed: number,
	length: number,
	halfWidth: number,
	nextLane: Roads.Lane?, -- where it goes at the end of this lane (picked early for yielding)
	highwayStart: number?, -- distance along the highway lane where it merged
	turnSign: number?, -- -1 left / 1 right for nextLane (turn signal), nil = straight
	stuckSince: number?, -- os.clock() when a player car started blocking it
	lastHonk: number?,
	blockedByPlayer: boolean?,
	rank: number, -- older cars have right of way over younger ones
	waitsFor: Model?, -- the car standing in its way
	waitsSince: number?,
}

local cars: { Car } = {}
local byLane: { [string]: { Car } } = {}
local passState: { [Player]: { [Model]: number } } = {}
-- Player cars on city lanes this step (lane id -> distances along it), so traffic queues
-- behind a stopped player instead of driving through them.
local playersOnLane: { [string]: { number } } = {}
local random = Random.new()
local spawnedSoFar = 0
local carOf: { [Model]: Car } = {}

local function folder(): Folder
	local root = workspace:FindFirstChild("Nafis") :: Folder
	local f = root:FindFirstChild("CityTraffic")
	if not f then
		f = Instance.new("Folder")
		f.Name = "CityTraffic"
		f:SetAttribute("Owner", "Nafis")
		f.Parent = root
	end
	return f :: Folder
end

local function inCity(position: Vector3): boolean
	local _, along = CityLayout.ToLocal(position)
	return (along > CityLayout.Start - 300 and along < CityLayout.End + 300) or Roads.CarShare(position) > 0
end

local function pickType()
	-- Kit vehicles (NeedsSkin) only once their model is imported; trucks at half weight.
	local total = 0
	local allowed, weights = {}, {}
	for _, kind in TrafficConfig.Types do
		if not kind.NeedsSkin or CarBuilder.FindSkin({ "Traffic", kind.Skin }) then
			local weight = if kind.Lanes then kind.Weight * 0.5 else kind.Weight
			table.insert(allowed, kind)
			table.insert(weights, weight)
			total += weight
		end
	end
	local roll = random:NextNumber(0, total)
	for i, kind in allowed do
		roll -= weights[i]
		if roll <= 0 then
			return kind
		end
	end
	return allowed[1]
end

local function pose(car: Car): CFrame
	local position, direction = Roads.GetPointAt(car.lane, car.d)
	car.position, car.direction = position, direction
	return CFrame.lookAt(position, position + direction)
end

local function spawnCar(lane: Roads.Lane, d: number)
	local kind = pickType()
	local colors = TrafficConfig.Colors
	local cab = (kind.Skin == "Sedan" or kind.Skin == "Hatchback") and random:NextNumber() < CAB_SHARE
	local color = if cab then CAB_COLOR elseif kind.Paint then kind.Paint else colors[random:NextInteger(1, #colors)]
	local position, direction = Roads.GetPointAt(lane, d)
	local model = CarBuilder.BuildTrafficCar(CFrame.lookAt(position, position + direction), kind.Size, color, kind.Skin)
	if kind.NeedsSkin then
		TrafficPaint.PaintKit(model, color)
	end
	if cab then
		CarBuilder.AddTaxiSign(model)
	end
	-- Kinematic: no physics movers. Only the root and the Hitbox are anchored and moved
	-- (2 parts replicate per step instead of every part); the rest stays welded to the
	-- root. The Hitbox loses its weld (anchored to anchored); CrashPhysics re-welds
	-- jointless parts when the car is wrecked.
	for _, child in model:GetDescendants() do
		if child:IsA("LinearVelocity") or child:IsA("AlignOrientation") then
			child:Destroy()
		end
	end
	-- Offsets from the ROAD point (where BuildTrafficCar put the wheels), not from the
	-- model pivot: the pivot is the chassis centre, which put every car's centre on the
	-- road line, half sunk (play test 2026-11-21).
	local pivot = CFrame.lookAt(position, position + direction)
	local root = model.PrimaryPart :: BasePart

	root.Anchored = true
	local hitbox = model:FindFirstChild("Hitbox") :: BasePart?
	local hitOffset
	if hitbox then
		for _, joint in hitbox:GetChildren() do
			if joint:IsA("WeldConstraint") then
				joint:Destroy()
			end
		end
		hitbox.Anchored = true
		hitOffset = pivot:ToObjectSpace(hitbox.CFrame)
	end
	model:SetAttribute("TrafficType", kind.Skin)
	model:SetAttribute("Owner", "Nafis")
	model:SetAttribute("City", true)
	if kind.Hazard then
		model:SetAttribute("Hazard", kind.Hazard)
	end
	CollectionService:AddTag(model, Contract.Tags.TrafficCar)
	model.Parent = folder()
	spawnedSoFar += 1
	local car: Car = {
		rank = spawnedSoFar,
		model = model,
		root = root,
		rootOffset = pivot:ToObjectSpace(root.CFrame),
		hitbox = hitbox,
		hitOffset = hitOffset,
		position = position,
		direction = direction,
		lane = lane,
		d = d,
		speed = Units.MphToStudsPerSecond(lane.speedMph) * 0.6,
		-- Real (skin) length: the imported bodies are longer than kind.Size, so queues
		-- spaced by Size alone stood bumper to bumper.
		length = math.max(model:GetExtentsSize().Z, kind.Size.Z),

		halfWidth = (model:GetAttribute("Width") or kind.Size.X) / 2,
	}
	table.insert(cars, car)
	carOf[model] = car
	byLane[lane.id] = byLane[lane.id] or {}
	table.insert(byLane[lane.id], car)
end

local function setLane(car: Car, lane: Roads.Lane, d: number)
	local list = byLane[car.lane.id]
	if list then
		local i = table.find(list, car)
		if i then
			table.remove(list, i)
		end
	end
	car.lane = lane
	car.d = d
	byLane[lane.id] = byLane[lane.id] or {}
	table.insert(byLane[lane.id], car)
end

local function removeCar(index: number, keepModel: boolean?)
	local car = cars[index]
	local list = byLane[car.lane.id]
	if list then
		local i = table.find(list, car)
		if i then
			table.remove(list, i)
		end
	end
	for _, state in passState do
		state[car.model] = nil
	end
	carOf[car.model] = nil
	if not keepModel then
		car.model:Destroy()
	end
	table.remove(cars, index)
end

local chooseNext: (lane: Roads.Lane) -> Roads.Lane?

-- A left turn waits while oncoming traffic is close to the junction.
local function leftTurnBlocked(car: Car, nextLane: Roads.Lane): boolean
	local laneEnd, myDir = Roads.GetPointAt(car.lane, car.lane.length)
	local _, outDir = Roads.GetPointAt(nextLane, nextLane.length)
	if myDir:Cross(outDir).Y <= 0.5 then
		return false -- straight or right turn
	end
	for _, other in cars do
		if other ~= car and other.speed > 1 then
			if other.direction:Dot(myDir) < -0.8 and (other.position - laneEnd).Magnitude < 70 then
				return true
			end
		end
	end
	return false
end

-- An on-ramp car waits at the end of the ramp while highway traffic (physics cars from
-- Traffic.server, or players) is passing the merge point.
local MERGE_CLEAR = 45 -- studs either side of the merge point along the highway
local function mergeBlocked(car: Car): boolean
	local lane = car.lane
	if lane.kind ~= "Ramp" or not lane.joinDistance then
		return false
	end
	local target = Roads.GetLane(lane.nextIds[1])
	if not target then
		return false
	end
	local mergePoint = Roads.GetPointAt(target, lane.joinDistance)
	local mergeAlong = Highway.GetDistanceAlong(mergePoint)
	local mergeLateral = Highway.GetLateralOffset(mergePoint)
	local function near(position: Vector3): boolean
		return math.abs(Highway.GetDistanceAlong(position) - mergeAlong) < MERGE_CLEAR
			and math.abs(Highway.GetLateralOffset(position) - mergeLateral) < 10
	end
	for _, model in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
		if model:IsA("Model") and not model:GetAttribute("City") and model.PrimaryPart then
			if near(model.PrimaryPart.Position) then
				return true
			end
		end
	end
	for _, model in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if model:IsA("Model") and model.PrimaryPart and near(model.PrimaryPart.Position) then
			return true
		end
	end
	return false
end

-- Distance to the nearest obstacle ahead on this lane (and the start of the next one).
local function gapAhead(car: Car): number
	local best = math.huge
	for _, other in byLane[car.lane.id] or {} do
		if other ~= car and other.d > car.d then
			best = math.min(best, other.d - car.d - (other.length + car.length) / 2)
		end
	end
	-- A player's car in this lane ahead: queue behind it (half a car length each side).
	local playerGap = math.huge
	for _, d in playersOnLane[car.lane.id] or {} do
		if d > car.d then
			playerGap = math.min(playerGap, d - car.d - car.length / 2 - 8)
		end
	end
	best = math.min(best, playerGap)
	car.blockedByPlayer = playerGap < 14
	local remaining = car.lane.length - car.d
	if car.nextLane == nil then
		car.nextLane = chooseNext(car.lane)
		car.turnSign = nil
		if car.nextLane then
			local _, myDir = Roads.GetPointAt(car.lane, car.lane.length)
			local _, outDir = Roads.GetPointAt(car.nextLane :: Roads.Lane, (car.nextLane :: Roads.Lane).length)
			local cross = myDir:Cross(outDir).Y
			car.turnSign = if cross > 0.5 then -1 elseif cross < -0.5 then 1 else nil
		end
	end
	-- Merging: hold well before the ramp's end (its last stretch already runs in the lane).
	if remaining < 140 and remaining > 80 and mergeBlocked(car) then
		best = math.min(best, remaining - 90 - car.length / 2)
	end
	local blocked = remaining < 40 and car.nextLane ~= nil and leftTurnBlocked(car, car.nextLane :: Roads.Lane)
	if not Roads.IsGreen(car.lane) or blocked then
		best = math.min(best, remaining - STOP_LINE - car.length / 2)
	elseif best == math.huge then
		for _, nextLane in Roads.GetNextLanes(car.lane) do
			for _, other in byLane[nextLane.id] or {} do
				best = math.min(best, remaining + other.d - (other.length + car.length) / 2)
			end
		end
	end
	return best
end

-- How far the car can roll before its own box would touch another car: traffic crossing or
-- turning, police, a roadblock, a wreck, a player beside the lane. gapAhead only knows the cars on
-- its own lane.
local function clearWay(car: Car): (number, Model?)
	local halfLength, halfWidth = car.length / 2, car.halfWidth + 0.4
	local reach = math.max(12, car.speed * car.speed / (2 * BRAKE)) + PATH_AIR + 6
	local near: { CarBoxes.Box } = {}
	for _, box in CarBoxes.List() do
		local offset = box.position - car.position
		if box.model == car.model or math.abs(offset.Y) > 7 then
			continue
		end
		if offset.Magnitude > reach + halfLength + box.halfLength + box.speed then
			continue
		end
		if CarBoxes.Overlaps(car.position, car.direction, halfWidth, halfLength, box) then
			if offset:Dot(car.direction) > 0 then
				return 0, box.model
			end
			continue -- it is behind: drive on out of it
		end
		-- A car crossing our way takes the next stretch of its own way too. Between two city cars
		-- the older one goes first, so they never both wait.
		local other = carOf[box.model]
		if box.speed > 3 and math.abs(box.look:Dot(car.direction)) < 0.8 and not (other and other.rank > car.rank) then
			local ahead = box.speed * CROSS_SECONDS
			local longer = table.clone(box)
			longer.position += box.look * (ahead / 2)
			longer.halfLength += ahead / 2
			box = longer
		end
		table.insert(near, box)
	end
	if #near == 0 then
		return math.huge, nil
	end
	local remaining = car.lane.length - car.d
	for run = PATH_STEP, reach, PATH_STEP do
		local at, direction
		if run <= remaining then
			at, direction = Roads.GetPointAt(car.lane, car.d + run)
		else
			local nextLane = car.nextLane
			if not nextLane then
				break
			end
			local d = run - remaining + (car.lane.joinDistance or 0)
			at, direction = Roads.GetPointAt(nextLane, math.min(d, nextLane.length))
		end
		for _, box in near do
			if CarBoxes.Overlaps(at, direction, halfWidth, halfLength, box) then
				return run - PATH_STEP, box.model
			end
		end
	end
	return math.huge, nil
end

-- Cars all waiting for each other in a ring would stand there for ever.
local function inKnot(car: Car, now: number): boolean
	local other: Car? = car
	for _ = 1, 8 do
		if not other or not other.waitsFor or now - (other.waitsSince or now) < KNOT_SECONDS then
			return false
		end
		other = carOf[other.waitsFor]
		if other == car then
			return true
		end
	end
	return false
end

function chooseNext(lane: Roads.Lane): Roads.Lane?
	local options = Roads.GetNextLanes(lane)
	if #options == 0 then
		return nil
	end
	-- Prefer going straight (the connector whose end heading matches ours).
	local _, myDir = Roads.GetPointAt(lane, lane.length)
	local straight, others = nil, {}
	for _, option in options do
		local _, dir = Roads.GetPointAt(option, option.length)
		if dir:Dot(myDir) > 0.95 then
			straight = option
		else
			table.insert(others, option)
		end
	end
	if straight and (random:NextNumber() < 0.65 or #others == 0) then
		return straight
	end
	return if #others > 0 then others[random:NextInteger(1, #others)] else straight
end

local function playerCars(): { { player: Player, model: Model, body: BasePart } }
	local result = {}
	for _, model in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		local body = model.PrimaryPart
		local player = Contract.GetCarOwner(model)
		if body and player and model:IsDescendantOf(workspace) then
			table.insert(result, { player = player, model = model, body = body })
		end
	end
	return result
end

-- Everyone cars drive around for: a player's car, or the player themself on foot.
type Viewer = { position: Vector3, velocity: Vector3 }
local function viewers(): { Viewer }
	local result: { Viewer } = {}
	local driving: { [Player]: boolean } = {}
	for _, pc in playerCars() do
		local character = pc.player.Character
		local root = character and character.PrimaryPart
		if not root or (root.Position - pc.body.Position).Magnitude < 60 then
			driving[pc.player] = true
			table.insert(result, { position = pc.body.Position, velocity = pc.body.AssemblyLinearVelocity })
		end
	end
	for _, player in game:GetService("Players"):GetPlayers() do
		local root = not driving[player] and player.Character and player.Character.PrimaryPart
		if root then
			table.insert(result, { position = root.Position, velocity = Vector3.zero })
		end
	end
	return result
end

local function populate()
	local players = viewers()
	local spawned = 0
	-- Despawn far cars.
	for i = #cars, 1, -1 do
		local position = cars[i].root.Position
		local near = false
		for _, pc in players do
			if (pc.position - position).Magnitude < DESPAWN then
				near = true
				break
			end
		end
		if not near then
			removeCar(i)
		end
	end
	-- Spawn around players in the city, on street lanes out of sight range.
	for _, pc in players do
		local share = Roads.CarShare(pc.position)
		if share <= 0 and not inCity(pc.position) then
			continue
		end
		local wanted = math.floor(
			PER_PLAYER * math.max(share, 0.4) * (workspace:GetAttribute("TrafficDensity") or 1) + 0.5
		)
		local lead = pc.velocity * Vector3.new(1, 0, 1) * LEAD
		if lead.Magnitude > LEAD_MAX then
			lead = lead.Unit * LEAD_MAX
		end
		local count = 0
		for _, car in cars do
			if (car.root.Position - pc.position).Magnitude < DESPAWN then
				count += 1
			end
		end
		local attempts = 0
		while
			count < wanted
			and attempts < 24
			and spawned < MAX_SPAWNS_PER_TICK
			and #CollectionService:GetTagged(Contract.Tags.TrafficCar) < TrafficConfig.GlobalMax
		do
			attempts += 1
			local angle = random:NextNumber(0, math.pi * 2)
			local radius = random:NextNumber(SPAWN_MIN, SPAWN_MAX)
			local probe = pc.position + lead + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			local lane, d = Roads.FindNearestLane(Vector3.new(probe.X, 1, probe.Z), 20)
			if lane and lane.kind == "Street" and lane.length > 40 then
				-- never in anyone's face
				local clear = true
				local spot = Roads.GetPointAt(lane, d)
				for _, other in players do
					-- (further off in front of a fast driver: nothing may appear in their windscreen)
					local to = spot - other.position
					local inFront = other.velocity.Magnitude > 50 and to:Dot(other.velocity) > 0
					if to.Magnitude < (if inFront then SPAWN_MIN * 2 else SPAWN_MIN * 0.9) then
						clear = false
						break
					end
				end
				for _, other in byLane[lane.id] or {} do
					if math.abs(other.d - d) < 30 then
						clear = false
						break
					end
				end
				for _, box in CarBoxes.List() do
					if (box.position - spot).Magnitude < 26 then
						clear = false -- police, a wreck or a turning car is standing there
						break
					end
				end
				if clear then
					spawnCar(lane, math.clamp(d, 10, lane.length - 10))
					count += 1
					spawned += 1
				end
			end
		end
	end
end

local function step(dt: number)
	local parts, cframes = {}, {}
	table.clear(playersOnLane)
	for _, pc in playerCars() do
		if inCity(pc.body.Position) then
			local lane, d = Roads.FindNearestLane(pc.body.Position, 8)
			if lane then
				playersOnLane[lane.id] = playersOnLane[lane.id] or {}
				table.insert(playersOnLane[lane.id], d)
			end
		end
	end
	-- and people on foot in the road: cars stop for them too
	for _, player in game:GetService("Players"):GetPlayers() do
		local root = player.Character and player.Character.PrimaryPart
		if root and not root:FindFirstChildWhichIsA("Weld") then
			local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
			if humanoid and not humanoid.SeatPart and inCity(root.Position) then
				local lane, d = Roads.FindNearestLane(root.Position, 7)
				if lane then
					playersOnLane[lane.id] = playersOnLane[lane.id] or {}
					table.insert(playersOnLane[lane.id], d)
				end
			end
		end
	end
	for i = #cars, 1, -1 do
		local car = cars[i]
		-- Wrecked (Contract.WreckCar): crash physics owns the model now.
		if car.model:GetAttribute(Contract.Attributes.Wrecked) or not car.model.Parent then
			removeCar(i, true)
			continue
		end
		local target = Units.MphToStudsPerSecond(car.lane.speedMph)
		local gap = gapAhead(car) - GAP
		local way, blocker = clearWay(car)
		gap = math.min(gap, way - PATH_AIR)
		if blocker and car.speed < 0.5 then
			if car.waitsFor ~= blocker then
				car.waitsFor, car.waitsSince = blocker, os.clock()
			elseif inKnot(car, os.clock()) then
				removeCar(i, true)
				FadeOut.Model(car.model, 0.6)
				continue
			end
		else
			car.waitsFor, car.waitsSince = nil, nil
		end
		-- Speed we can still stop from within `gap`: v^2 = 2 a d.
		local safe = math.sqrt(math.max(gap, 0) * 2 * BRAKE)
		target = math.min(target, safe)
		-- Brake lights (Client/CarLights) while slowing or held at a stop.
		local braking = target < car.speed - 0.05 or car.speed < 0.3
		if (car.model:GetAttribute("Braking") == true) ~= braking then
			car.model:SetAttribute("Braking", braking or nil)
		end
		if car.speed < target then
			car.speed = math.min(target, car.speed + ACCEL * dt)
		else
			car.speed = math.max(target, car.speed - BRAKE * dt)
		end
		local before = car.d
		car.d += car.speed * dt
		-- Mid-lane forks (frontage on-ramps): some cars head for the highway.
		for _, branch in car.lane.branches do
			if before < branch.distance and car.d >= branch.distance and random:NextNumber() < ON_RAMP_CHANCE then
				local ramp = Roads.GetLane(branch.id)
				if ramp then
					car.nextLane = nil
					setLane(car, ramp, car.d - branch.distance)
				end
				break
			end
		end
		while car.d > car.lane.length do
			local overflow = car.d - car.lane.length
			local nextLane = car.nextLane or chooseNext(car.lane)
			car.nextLane = nil
			if not nextLane then
				removeCar(i, true)
				FadeOut.Model(car.model, 0.6)
				car = nil :: any
				break
			end
			setLane(car, nextLane, overflow + (car.lane.joinDistance or 0))
		end
		-- Merged onto the highway: drive a little way, then hand the road back to the
		-- physics highway traffic (Traffic.server) by leaving.
		if car and car.lane.kind == "Highway" then
			car.highwayStart = car.highwayStart or car.d
			if car.d - (car.highwayStart :: number) > HIGHWAY_RUN then
				removeCar(i, true)
				FadeOut.Model(car.model, 0.6)
				car = nil :: any
			end
		end
		if car then
			-- Turn signal (Client/CarLights) for the last stretch before a turn.
			local signal = if car.nextLane and car.lane.length - car.d < 70 then car.turnSign else nil
			if car.model:GetAttribute("Signal") ~= signal then
				car.model:SetAttribute("Signal", signal)
			end
			-- Stuck behind a stopped player for a while: lean on the horn (Client/CarSounds).
			local now = os.clock()
			if car.blockedByPlayer and car.speed < 0.5 then
				car.stuckSince = car.stuckSince or now
				if now - (car.stuckSince :: number) > 3 and now - (car.lastHonk or 0) > 5 then
					car.lastHonk = now
					car.model:SetAttribute("Honk", now)
				end
			else
				car.stuckSince = nil
			end
			local cf = pose(car)
			table.insert(parts, car.root)
			table.insert(cframes, cf * car.rootOffset)
			if car.hitbox and car.hitOffset then
				table.insert(parts, car.hitbox)
				table.insert(cframes, cf * car.hitOffset)
			end
			-- Quantised (0.5 studs/s): only real speed changes replicate.
			local speed = math.floor(car.speed * 2 + 0.5) / 2
			if car.model:GetAttribute(Contract.Attributes.Speed) ~= speed then
				car.model:SetAttribute(Contract.Attributes.Speed, speed)
			end
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Near misses: a player passing a city car with a small side gap.
local minNearMissSpeed = Units.MphToStudsPerSecond(NearMissConfig.MinPlayerMph)
local function nearMisses()
	for _, pc in playerCars() do
		if not inCity(pc.body.Position) then
			continue
		end
		local state = passState[pc.player]
		if not state then
			state = {}
			passState[pc.player] = state
		end
		local velocity = pc.body.AssemblyLinearVelocity
		local speed = velocity.Magnitude
		if speed < 1 then
			continue
		end
		local forward = velocity.Unit
		local playerWidth = pc.model:GetAttribute("Width") or pc.body.Size.X
		for _, car in cars do
			local offset = car.root.Position - pc.body.Position
			if offset.Magnitude > 60 then
				state[car.model] = nil
				continue
			end
			local relative = offset:Dot(forward)
			local previous = state[car.model]
			state[car.model] = relative
			if previous and previous > 0 and relative <= 0 and speed >= minNearMissSpeed then
				local lateral = (offset - forward * relative).Magnitude
				local edgeGap = lateral - playerWidth / 2 - car.halfWidth
				if edgeGap >= -NearMissConfig.Slack and edgeGap <= NearMissConfig.MaxEdgeGap then
					Contract.NearMiss:Fire(pc.player, car.model, math.max(edgeGap, 0))
				end
			end
		end
	end
end

game:GetService("Players").PlayerRemoving:Connect(function(player)
	passState[player] = nil
end)

local acc, populateAcc, missAcc = 0, 0, 0
RunService.Heartbeat:Connect(function(dt)
	if not lanesReady then
		return
	end
	acc += dt
	populateAcc += dt
	missAcc += dt
	-- Fixed timestep: poses evenly spaced for client interpolation; at most 3 catch-up
	-- steps per frame, then drop the backlog.
	local steps = 0
	while acc >= STEP and steps < 3 do
		step(STEP)
		acc -= STEP
		steps += 1
	end
	if acc >= STEP then
		acc = 0
	end

	if missAcc >= 1 / 20 then
		missAcc = 0
		nearMisses()
	end
	if populateAcc >= 0.5 then
		populateAcc = 0
		populate()
	end
end)
