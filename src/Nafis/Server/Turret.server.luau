--!strict
-- Bastion roof gun, server side (overnight plan B10-B13; Abdur 2026-12-31). Remote Nafis_Turret:
--   client -> server  ("Fire", aimPoint: Vector3, sight: boolean)   one shot towards a world point;
--     sight = the gunner looks through the sight (less spread)
--   server -> clients ("Tracer", from, to, hit: boolean, shooterUserId: number)   tracer / impact visuals
--     (the shooter draws their own tracer from their gun as they see it now: no lag gap)
--   server -> shooter ("Marker", kill: boolean)   your shot damaged (or destroyed) a target
-- Who may shoot: the player in the car's GunnerSeat, or the driver while the gunner seat is
-- empty (solo play). The server owns everything else: fire rate + heat (Shared/CombatMath) and what
-- the shot hits and does (Abdur's Server/Combat: traffic, police, SWAT, tanks, the UFO, players).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local SafeZones = require(ReplicatedStorage.Nafis.SafeZones)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local CombatMath = require(AbdurShared.CombatMath)
local TurretConfig = require(AbdurShared.Config).Combat.Turret
local Combat = require(ServerScriptService:WaitForChild("Abdur"):WaitForChild("Combat"))

local BULLET = { power = 1, cause = "TURRET" }

local remote = Instance.new("RemoteEvent")
remote.Name = "Nafis_Turret"
remote.Parent = ReplicatedStorage.Nafis:WaitForChild("Remotes")

-- The gun gets hot, not the player: swapping seats doesn't cool it.
local heats: { [Model]: CombatMath.Heat } = setmetatable({}, { __mode = "k" }) :: any

local random = Random.new()

-- The turret car this player may fire from right now, or nil.
local function turretCarFor(player: Player): (Model?, boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if not seat then
		return nil, false
	end
	local car = seat:FindFirstAncestorOfClass("Model")
	while car and not car:GetAttribute("HasTurret") do
		car = car:FindFirstAncestorOfClass("Model")
	end
	if not car or car:GetAttribute(Contract.Attributes.Wrecked) then
		return nil, false
	end
	if seat.Name == "GunnerSeat" then
		return car, true
	end
	-- The driver shoots only while nobody sits in the gunner seat.
	local gunnerSeat = car:FindFirstChild("GunnerSeat")
	if seat:IsA("VehicleSeat") and (not gunnerSeat or not (gunnerSeat :: Seat).Occupant) then
		return car, false
	end
	return nil, false
end

-- lihfolk-ignore: remote-unvalidated-args (action is compared to "Fire", aim is typeof-checked + NaN-checked)
remote.OnServerEvent:Connect(function(player: Player, action: any, aim: any, sight: any)
	if action ~= "Fire" or typeof(aim) ~= "Vector3" or aim ~= aim then
		return
	end
	-- Remote audit 2026-11-27: +-inf passes the NaN check and would make a NaN ray below.
	if math.abs(aim.X) > 1e6 or math.abs(aim.Y) > 1e6 or math.abs(aim.Z) > 1e6 then
		return
	end
	local car, gunner = turretCarFor(player)
	local body = car and car.PrimaryPart
	local mount = body and body:FindFirstChild("TurretMount")
	if not car or not body or not mount or not mount:IsA("Attachment") then
		return
	end
	local origin = mount.WorldPosition
	if SafeZones.IsSafe(origin) or (aim - origin).Magnitude < 1 then
		return
	end

	local now = os.clock()
	local heat = heats[car] or CombatMath.newHeat()
	heats[car] = heat
	if not CombatMath.shoot(heat, now, TurretConfig) then
		return
	end
	car:SetAttribute("TurretAim", aim) -- other clients turn the roof gun model towards it
	car:SetAttribute("TurretHeat", CombatMath.heatAt(heat, now, TurretConfig)) -- 1 = overheated

	-- Spread: tilt the ray a little in a random direction.
	local spread = if gunner and sight == true then TurretConfig.SightSpread else TurretConfig.Spread
	local direction = (CFrame.lookAt(origin, aim) * CFrame.Angles(
		random:NextNumber(-spread, spread),
		random:NextNumber(-spread, spread),
		0
	)).LookVector
	local to, outcome, hit = Combat.Shot(player, car, origin, direction, TurretConfig.Range, BULLET)
	remote:FireAllClients("Tracer", origin, to, hit, player.UserId)
	if outcome then
		remote:FireClient(player, "Marker", outcome == "kill")
	end
end)
