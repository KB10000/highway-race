--!strict
-- Police / wanted system (server).
--
-- Heat comes from scoring near misses, crashes and speeding. Heat buys stars (1..5) and
-- stars never drop during a chase. Each star level sets how many cruisers chase, how
-- fast they are, whether they ram (3+), roadblocks (4+) and an interceptor (5).
--   Escaped: no cruiser within SightDistance for EscapeTime -> Scoring.Bank + star bonus.
--   Busted:  under BustMph with a cruiser within BustDistance for BustTime
--            -> Scoring.LoseRun + Contract.ResetCar.
-- Cruisers are built with Nafis's CarBuilder (server-owned, plane-velocity driven) and
-- tagged "PoliceCar", so Nafis's crash detection slows a player who is rammed.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local NafisShared = ReplicatedStorage:WaitForChild("Nafis")
local CarBuilder = require(NafisShared:WaitForChild("CarBuilder"))
local CarConfig = require(NafisShared:WaitForChild("CarConfig"))
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local PoliceMath = require(AbdurShared.PoliceMath)
local Scoring = require(script.Parent.Scoring)

local Highway = Contract.Highway
local Units = Contract.Units
local PoliceConfig = Config.Police

local remotes = AbdurShared:WaitForChild("Remotes")
local wantedRemote = remotes:WaitForChild(Names.Remotes.WantedState) :: RemoteEvent
local resultRemote = remotes:WaitForChild(Names.Remotes.ChaseResult) :: RemoteEvent

local TICK = 0.1
local NO_CAR_GIVE_UP = 3 -- seconds without a car before a chase is dropped
local TAIL_LANE_OFFSETS = { 0, -Highway.LaneWidth, Highway.LaneWidth }
local CRUISER_COLOR = Color3.fromRGB(22, 22, 26)
local INTERCEPTOR_COLOR = Color3.fromRGB(8, 8, 10)
local ROADBLOCK_COLOR = Color3.fromRGB(235, 235, 235)
local CAR_SIZE = Vector3.new(PoliceConfig.CarWidth, PoliceConfig.CarHeight, PoliceConfig.CarLength)

type Cruiser = {
	model: Model,
	body: BasePart,
	drive: LinearVelocity,
	slot: number, -- 1..n for regular cruisers, 0 for the interceptor
	interceptor: boolean,
}

type Roadblock = {
	models: { Model },
	along: number,
	spawnedAt: number,
}

type Chase = {
	heat: number,
	stars: number,
	cruisers: { Cruiser },
	roadblocks: { Roadblock },
	unseen: number, -- seconds with no cruiser in sight
	bust: number, -- seconds towards a bust
	respawnAt: number, -- os.clock() when missing cruisers may spawn
	lastRoadblock: number,
	noCarTime: number,
}

local Police = {}

local chases: { [Player]: Chase } = {}
local random = Random.new()
local started = false

local function getFolder(): Folder
	local root = workspace:FindFirstChild("Abdur")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Abdur"
		root:SetAttribute("Owner", Names.Owner)
		root.Parent = workspace
	end
	local folder = root:FindFirstChild("Police")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Police"
		folder:SetAttribute("Owner", Names.Owner)
		folder.Parent = root
	end
	return folder :: Folder
end

local function getChase(player: Player): Chase
	local chase = chases[player]
	if not chase then
		chase = {
			heat = 0,
			stars = 0,
			cruisers = {},
			roadblocks = {},
			unseen = 0,
			bust = 0,
			respawnAt = 0,
			lastRoadblock = 0,
			noCarTime = 0,
		}
		chases[player] = chase
	end
	return chase
end

local function getPlayerBody(player: Player): (Model?, BasePart?)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if car and body and car:IsDescendantOf(workspace) then
		return car, body
	end
	return nil, nil
end

local function playerMaxSpeed(car: Model): number
	local vehicle = CarConfig.GetVehicle(car:GetAttribute("VehicleId"))
	return Units.MphToStudsPerSecond(vehicle.MaxSpeedMph)
end

local function playerMph(car: Model): number
	local speed = car:GetAttribute(Contract.Attributes.Speed)
	return Units.StudsPerSecondToMph(if typeof(speed) == "number" then speed else 0)
end

local function sendWanted(player: Player, chase: Chase)
	local payload: Names.WantedState = {
		stars = chase.stars,
		nextStarProgress = PoliceMath.progressToNextStar(PoliceConfig, chase.heat),
		escapeProgress = math.clamp(chase.unseen / PoliceConfig.EscapeTime, 0, 1),
		bustProgress = math.clamp(chase.bust / PoliceConfig.BustTime, 0, 1),
	}
	wantedRemote:FireClient(player, payload)
end

-- Visual only: welded, massless, no collision. Colours are flashed by the client.
local function addVisual(model: Model, body: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = body.CFrame * offset
	part.Color = color
	part.Material = Enum.Material.Neon
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = part
	weld.Parent = part
	part.Parent = model
end

local function buildPoliceCar(cframe: CFrame, color: Color3): (Model, BasePart)
	local size = CAR_SIZE
	local model = CarBuilder.BuildTrafficCar(cframe, size, color)
	model.Name = "PoliceCar"
	model:SetAttribute("Owner", Names.Owner)
	local body = model.PrimaryPart :: BasePart

	local roofY = size.Y / 2 + 1.9 + 0.25
	addVisual(
		model,
		body,
		"LightLeft",
		Vector3.new(size.X * 0.35, 0.5, 1),
		CFrame.new(-size.X * 0.2, roofY, size.Z * 0.08),
		Color3.fromRGB(255, 30, 30)
	)
	addVisual(
		model,
		body,
		"LightRight",
		Vector3.new(size.X * 0.35, 0.5, 1),
		CFrame.new(size.X * 0.2, roofY, size.Z * 0.08),
		Color3.fromRGB(30, 80, 255)
	)
	for _, side in { -1, 1 } do
		local stripe = Vector3.new(0.1, size.Y * 0.5, size.Z * 0.4)
		addVisual(model, body, "Stripe", stripe, CFrame.new(side * size.X / 2, 0, 0), Color3.fromRGB(240, 240, 240))
	end

	CollectionService:AddTag(model, Names.Tags.PoliceCar)
	return model, body
end

local function clampLateral(lateral: number): number
	local limit = Highway.GetRoadWidth() / 2 - CAR_SIZE.X / 2 - 1
	return math.clamp(lateral, -limit, limit)
end

local function spawnCruiser(chase: Chase, playerBody: BasePart, slot: number, interceptor: boolean)
	local playerAlong = Highway.GetDistanceAlong(playerBody.Position)
	local along = playerAlong - PoliceConfig.SpawnBehind
	if along < 30 then
		along = playerAlong + PoliceConfig.SpawnBehind -- near the start: come from ahead
	end
	local lane = random:NextInteger(1, Highway.LaneCount)
	local position = Highway.GetLaneCenter(lane, along)

	local model, body = buildPoliceCar(
		CFrame.lookAt(position, position + Highway.Direction),
		if interceptor then INTERCEPTOR_COLOR else CRUISER_COLOR
	)
	model:SetAttribute(Names.Attributes.Interceptor, interceptor)
	model.Parent = getFolder()
	pcall(body.SetNetworkOwner, body, nil)
	body.AssemblyLinearVelocity = Highway.Direction
		* math.max(playerBody.AssemblyLinearVelocity:Dot(Highway.Direction), 0)

	table.insert(chase.cruisers, {
		model = model,
		body = body,
		drive = body:FindFirstChild("Drive") :: LinearVelocity,
		slot = slot,
		interceptor = interceptor,
	})
end

local function spawnRoadblock(chase: Chase, along: number, now: number)
	local gapLane = random:NextInteger(1, Highway.LaneCount)
	local models = {}
	for lane = 1, Highway.LaneCount do
		if lane == gapLane then
			continue
		end
		local position = Highway.GetLaneCenter(lane, along)
		local model, body = buildPoliceCar(CFrame.lookAt(position, position + Highway.GetRight()), ROADBLOCK_COLOR)
		body.Anchored = true
		model:SetAttribute(Names.Attributes.Roadblock, true)
		model.Parent = getFolder()
		table.insert(models, model)
	end
	table.insert(chase.roadblocks, { models = models, along = along, spawnedAt = now })
end

local function destroyRoadblock(roadblock: Roadblock)
	for _, model in roadblock.models do
		model:Destroy()
	end
end

-- Removes every police model and resets the player to "not wanted".
local function clearChase(player: Player, chase: Chase)
	for _, cruiser in chase.cruisers do
		cruiser.model:Destroy()
	end
	for _, roadblock in chase.roadblocks do
		destroyRoadblock(roadblock)
	end
	table.clear(chase.cruisers)
	table.clear(chase.roadblocks)
	chase.heat = 0
	chase.stars = 0
	chase.unseen = 0
	chase.bust = 0
	chase.noCarTime = 0
	if player.Parent then
		sendWanted(player, chase)
	end
end

local function busted(player: Player, chase: Chase)
	local stars = chase.stars
	local lost = Scoring.LoseRun(player)
	clearChase(player, chase)
	local payload: Names.ChaseResult = { result = "Busted", stars = stars, cash = 0, lost = lost }
	resultRemote:FireClient(player, payload)
	Contract.ResetCar(player)
end

local function escaped(player: Player, chase: Chase)
	local stars = chase.stars
	local cash = Scoring.Bank(player, stars * PoliceConfig.EscapeBonusPerStar)
	clearChase(player, chase)
	local payload: Names.ChaseResult = { result = "Escaped", stars = stars, cash = cash, lost = 0 }
	resultRemote:FireClient(player, payload)
end

-- Spawns any cruisers the current star level wants that are missing.
local function topUpCruisers(chase: Chase, playerBody: BasePart, now: number)
	if now < chase.respawnAt then
		return
	end
	local wanted = PoliceMath.cruiserCount(PoliceConfig, chase.stars)
	local usedSlots: { [number]: boolean } = {}
	local hasInterceptor = false
	for _, cruiser in chase.cruisers do
		if cruiser.interceptor then
			hasInterceptor = true
		else
			usedSlots[cruiser.slot] = true
		end
	end
	for slot = 1, wanted do
		if not usedSlots[slot] then
			spawnCruiser(chase, playerBody, slot, false)
		end
	end
	if PoliceMath.hasInterceptor(PoliceConfig, chase.stars) and not hasInterceptor then
		spawnCruiser(chase, playerBody, 0, true)
	end
end

-- Drives every cruiser towards its target; returns the distance to the nearest one.
local function driveCruisers(chase: Chase, car: Model, playerBody: BasePart, now: number): number
	local playerPosition = playerBody.Position
	local playerAlong = Highway.GetDistanceAlong(playerPosition)
	local playerLateral = Highway.GetLateralOffset(playerPosition)
	local playerSpeed = playerBody.AssemblyLinearVelocity:Dot(Highway.Direction)
	local maxPlayer = playerMaxSpeed(car)
	local ramming = chase.stars >= PoliceConfig.RamFromStars
	-- When the player (nearly) stops, every cruiser boxes them in close enough to bust.
	local boxIn = playerSpeed < Units.MphToStudsPerSecond(PoliceConfig.BustMph * 2)
	local nearest = math.huge

	for i = #chase.cruisers, 1, -1 do
		local cruiser = chase.cruisers[i]
		local body = cruiser.body
		local distance = if cruiser.model.Parent then (body.Position - playerPosition).Magnitude else math.huge
		local fellOff = body.Position.Y < Highway.Origin.Y - 50
		if distance > PoliceConfig.LoseDistance or fellOff then
			cruiser.model:Destroy()
			table.remove(chase.cruisers, i)
			chase.respawnAt = math.max(chase.respawnAt, now + PoliceConfig.RespawnDelay)
			continue
		end
		nearest = math.min(nearest, distance)

		local targetAlong: number, targetLateral: number
		if boxIn then
			local rank = math.max(cruiser.slot, 1)
			targetAlong = playerAlong - PoliceConfig.BoxInDistance
			targetLateral = playerLateral + TAIL_LANE_OFFSETS[(rank - 1) % #TAIL_LANE_OFFSETS + 1]
		elseif cruiser.interceptor or (ramming and cruiser.slot % 2 == 1) then
			targetAlong = playerAlong + PoliceConfig.RamLead
			targetLateral = playerLateral
		else
			local rank = cruiser.slot
			targetAlong = playerAlong - (PoliceConfig.FollowDistance + (rank - 1) * PoliceConfig.FollowSpacing)
			targetLateral = playerLateral + TAIL_LANE_OFFSETS[(rank - 1) % #TAIL_LANE_OFFSETS + 1]
		end
		targetLateral = clampLateral(targetLateral)

		local position = body.Position
		local maxSpeed = PoliceMath.cruiserMaxSpeed(PoliceConfig, chase.stars, maxPlayer, cruiser.interceptor)
		local forward = PoliceMath.forwardSpeed(
			PoliceConfig,
			playerSpeed,
			Highway.GetDistanceAlong(position),
			targetAlong,
			maxSpeed
		)
		local sideways = PoliceMath.lateralSpeed(PoliceConfig, Highway.GetLateralOffset(position), targetLateral)
		cruiser.drive.PlaneVelocity = Vector2.new(forward, sideways)
	end

	return nearest
end

local function updateRoadblocks(chase: Chase, playerBody: BasePart, now: number)
	local playerAlong = Highway.GetDistanceAlong(playerBody.Position)
	for i = #chase.roadblocks, 1, -1 do
		local roadblock = chase.roadblocks[i]
		if playerAlong > roadblock.along + 150 or now - roadblock.spawnedAt > PoliceConfig.RoadblockLifetime then
			destroyRoadblock(roadblock)
			table.remove(chase.roadblocks, i)
		end
	end

	if chase.stars < PoliceConfig.RoadblockFromStars then
		return
	end
	if now - chase.lastRoadblock < PoliceConfig.RoadblockInterval then
		return
	end
	local along = playerAlong + PoliceConfig.RoadblockAhead
	if along < Highway.WrapAt - 100 then
		chase.lastRoadblock = now
		spawnRoadblock(chase, along, now)
	end
end

local function updatePlayer(player: Player, chase: Chase, now: number)
	local car, body = getPlayerBody(player)
	if not car or not body then
		if chase.stars > 0 then
			chase.noCarTime += TICK
			if chase.noCarTime >= NO_CAR_GIVE_UP then
				clearChase(player, chase)
			end
		end
		return
	end
	chase.noCarTime = 0

	local mph = playerMph(car)
	if mph > PoliceConfig.SpeedingMph then
		Police.AddHeat(player, PoliceConfig.HeatPerSecondSpeeding * TICK)
	end
	if chase.stars == 0 then
		return
	end

	topUpCruisers(chase, body, now)
	local nearest = driveCruisers(chase, car, body, now)
	updateRoadblocks(chase, body, now)

	if mph < PoliceConfig.BustMph and nearest <= PoliceConfig.BustDistance then
		chase.bust += TICK
	else
		chase.bust = math.max(chase.bust - TICK * PoliceConfig.BustRecoverRate, 0)
	end
	if chase.bust >= PoliceConfig.BustTime then
		busted(player, chase)
		return
	end

	if nearest > PoliceConfig.SightDistance then
		chase.unseen += TICK
	else
		chase.unseen = 0
	end
	if chase.unseen >= PoliceConfig.EscapeTime then
		escaped(player, chase)
		return
	end

	sendWanted(player, chase)
end

-- Adds heat; raising the star level spawns the extra police straight away.
function Police.AddHeat(player: Player, amount: number)
	if amount ~= amount or amount <= 0 then
		return
	end
	local chase = getChase(player)
	chase.heat += amount
	local stars = PoliceMath.starsForHeat(PoliceConfig, chase.heat)
	if stars > chase.stars then
		local now = os.clock()
		if chase.stars == 0 then
			chase.unseen = 0
			chase.bust = 0
			chase.lastRoadblock = now
		end
		chase.stars = stars
		chase.respawnAt = now
		sendWanted(player, chase)
	end
end

function Police.GetStars(player: Player): number
	local chase = chases[player]
	return if chase then chase.stars else 0
end

-- Ends a chase with no result (no bank, no bust). For dev tools and edge cases.
function Police.EndChase(player: Player)
	local chase = chases[player]
	if chase then
		clearChase(player, chase)
	end
end

function Police.Start()
	if started then
		return
	end
	started = true

	Scoring.NearMissScored:Connect(function(player, points)
		Police.AddHeat(player, points * PoliceConfig.HeatPerNearMissPoint)
	end)
	Scoring.Crashed:Connect(function(player, kind)
		Police.AddHeat(player, PoliceConfig.HeatPerCrash[kind] or 0)
	end)

	-- The highway loop moves the player back; move their police with them.
	Contract.CarTeleported:Connect(function(player, offset)
		local chase = chases[player]
		if not chase then
			return
		end
		for _, cruiser in chase.cruisers do
			cruiser.model:PivotTo(cruiser.model:GetPivot() + offset)
		end
		for _, roadblock in chase.roadblocks do
			for _, model in roadblock.models do
				model:PivotTo(model:GetPivot() + offset)
			end
			roadblock.along += offset:Dot(Highway.Direction)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		local chase = chases[player]
		if chase then
			clearChase(player, chase)
			chases[player] = nil
		end
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < TICK then
			return
		end
		elapsed = 0
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			updatePlayer(player, getChase(player), now)
		end
	end)
end

return Police
