--!strict
-- Bastion roof gun, server side (overnight plan B10-B13). Remote Nafis_Turret (RemoteEvent):
--   client -> server  ("Fire", aimPoint: Vector3)   one shot towards a world point
--   server -> clients ("Tracer", from, to, hit: boolean, shooterUserId: number)   tracer / impact visuals
--     (the shooter draws their own tracer from their gun as they see it now: no lag gap)
--   server -> shooter ("Marker", kill: boolean)   your shot damaged (or destroyed) a target
-- Who may shoot: the player in the car's GunnerSeat, or the driver while the gunner seat is
-- empty (solo play). The server owns everything else: fire rate + heat, the ray (from the
-- roof TurretMount, max RANGE, never through the shooter's own car), hit points per target
-- and the result: traffic / police / other players' cars are wrecked (or blown up when far
-- enough from the shooter). Nothing is hurt inside a safe zone (Shared/SafeZones), and a
-- shooter inside one can't fire.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local SafeZones = require(ReplicatedStorage.Nafis.SafeZones)

local SHOT_INTERVAL = 0.11 -- ~9 rounds a second (small allowance for network jitter below)
local HEAT_PER_SHOT = 0.035
local COOL_PER_SECOND = 0.35
local OVERHEAT_LOCK = 2 -- seconds locked after hitting full heat
local RANGE = 450
local SPREAD = 0.012 -- radians of random spread per shot
local BLAST_RADIUS = 20
local BLAST_MIN_DISTANCE = BLAST_RADIUS + 6 -- closer than this a kill only wrecks (the blast would hit the shooter)
local HIT_POINTS = { TrafficCar = 5, PoliceCar = 10, PlayerCar = 22 }

local remote = Instance.new("RemoteEvent")
remote.Name = "Nafis_Turret"
remote.Parent = ReplicatedStorage.Nafis:WaitForChild("Remotes")

type Gunner = { lastShot: number, heat: number, heatAt: number, lockedUntil: number }
local gunners: { [Player]: Gunner } = {}
local health: { [Model]: number } = {}

local random = Random.new()

-- The turret car this player may fire from right now, or nil.
local function turretCarFor(player: Player): Model?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if not seat then
		return nil
	end
	local car = seat:FindFirstAncestorOfClass("Model")
	while car and not car:GetAttribute("HasTurret") do
		car = car:FindFirstAncestorOfClass("Model")
	end
	if not car or car:GetAttribute(Contract.Attributes.Wrecked) then
		return nil
	end
	if seat.Name == "GunnerSeat" then
		return car
	end
	-- The driver shoots only while nobody sits in the gunner seat.
	local gunnerSeat = car:FindFirstChild("GunnerSeat")
	if seat:IsA("VehicleSeat") and (not gunnerSeat or not (gunnerSeat :: Seat).Occupant) then
		return car
	end
	return nil
end

local function targetOf(part: BasePart): (Model?, string?)
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		for tag in HIT_POINTS do
			if CollectionService:HasTag(model, tag) then
				return model, tag
			end
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil, nil
end

-- Returns "hit" or "kill" when the shot damaged the target (for the shooter's hit marker).
local function onHit(shooter: Player, ownCar: Model, target: Model, kind: string, at: Vector3, dir: Vector3): string?
	if target == ownCar or target:GetAttribute(Contract.Attributes.Wrecked) then
		return nil
	end
	if SafeZones.IsSafe(at) then
		return nil
	end
	local left = (health[target] or HIT_POINTS[kind]) - 1
	health[target] = left
	if left > 0 then
		return "hit"
	end
	health[target] = nil
	local ownBody = ownCar.PrimaryPart
	local far = ownBody and (ownBody.Position - at).Magnitude >= BLAST_MIN_DISTANCE
	if far then
		Contract.Explode(at, BLAST_RADIUS, 60000, shooter)
	end
	if not target:GetAttribute(Contract.Attributes.Wrecked) then
		Contract.WreckCar(target, dir * 60 + Vector3.new(0, 25, 0))
	end
	return "kill"
end

-- lihfolk-ignore: remote-unvalidated-args (action is compared to "Fire", aim is typeof-checked + NaN-checked)
remote.OnServerEvent:Connect(function(player: Player, action: any, aim: any)
	if action ~= "Fire" or typeof(aim) ~= "Vector3" or aim ~= aim then
		return
	end
	-- Remote audit 2026-11-27: +-inf passes the NaN check and would make a NaN ray below.
	if math.abs(aim.X) > 1e6 or math.abs(aim.Y) > 1e6 or math.abs(aim.Z) > 1e6 then
		return
	end
	local car = turretCarFor(player)
	local body = car and car.PrimaryPart
	local mount = body and body:FindFirstChild("TurretMount")
	if not car or not body or not mount or not mount:IsA("Attachment") then
		return
	end
	local origin = mount.WorldPosition
	if SafeZones.IsSafe(origin) then
		return
	end

	local now = os.clock()
	local state = gunners[player]
	if not state then
		state = { lastShot = 0, heat = 0, heatAt = now, lockedUntil = 0 }
		gunners[player] = state
	end
	if now < state.lockedUntil or now - state.lastShot < SHOT_INTERVAL * 0.8 then
		return
	end
	state.heat = math.max(0, state.heat - (now - state.heatAt) * COOL_PER_SECOND)
	state.heatAt = now
	state.heat += HEAT_PER_SHOT
	if state.heat >= 1 then
		state.heat = 1
		state.lockedUntil = now + OVERHEAT_LOCK
	end
	state.lastShot = now
	car:SetAttribute("TurretAim", aim) -- other clients turn the roof gun model towards it
	player:SetAttribute("TurretHeat", state.heat)

	local toAim = aim - origin
	if toAim.Magnitude < 1 then
		return
	end
	local dir = toAim.Unit
	-- Spread: tilt the ray a little in a random direction.
	local spread = CFrame.lookAt(Vector3.zero, dir)
		* CFrame.Angles(random:NextNumber(-SPREAD, SPREAD), random:NextNumber(-SPREAD, SPREAD), 0)
	dir = spread.LookVector

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { car }
	if player.Character then
		table.insert(exclude, player.Character)
	end
	params.FilterDescendantsInstances = exclude
	local result = workspace:Raycast(origin, dir * RANGE, params)
	local to = if result then result.Position else origin + dir * RANGE
	-- Police on foot (Abdur Server/PoliceNpcs) aren't raycastable: ask whether the shot
	-- went through one first. The server decides; it knocks them down.
	local npcShot = ServerStorage:FindFirstChild("AbdurShootNpcs")
	if npcShot and npcShot:IsA("BindableFunction") and not SafeZones.IsSafe(to) then
		local officerAt = npcShot:Invoke(player, origin, to)
		if typeof(officerAt) == "Vector3" then
			remote:FireAllClients("Tracer", origin, officerAt, true, player.UserId)
			remote:FireClient(player, "Marker", true)
			return
		end
	end
	remote:FireAllClients("Tracer", origin, to, result ~= nil, player.UserId)
	if result then
		local target, kind = targetOf(result.Instance)
		if target and kind then
			local outcome = onHit(player, car, target, kind, result.Position, dir)
			if outcome then
				remote:FireClient(player, "Marker", outcome == "kill")
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	gunners[player] = nil
end)

-- Forget hit points of cars that are gone.
task.spawn(function()
	while true do
		task.wait(10)
		for model in health do
			if not model.Parent then
				health[model] = nil
			end
		end
	end
end)
