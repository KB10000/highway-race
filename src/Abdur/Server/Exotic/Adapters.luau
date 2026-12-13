--!strict
-- EXOTIC adapters onto systems that already exist (audit: art/export/Abdur/Exotic/integration_manifest.json).
-- Nothing here edits another system's settings without a snapshot it restores; every release is
-- idempotent.
--   Chassis: Nafis's CarBuilder car (Chassis PrimaryPart, LinearVelocity "Drive", AngularVelocity
--            "Turn", client network ownership). take() = server owns it, Drive/Turn off; release() =
--            everything back as it was.
--   Damage:  Nafis's CarDamage owns the Damage attribute (0..1 = wreck); we only Fire
--            ServerStorage.NafisAddDamage(player, fraction). HP from ExoticConfig, other cars 100.
--   Zone:    Nafis's SafeZones.IsSafe + authored parts tagged ExoticArena / ExoticFlightZone /
--            ExoticPhaseCorridor. No tagged zone = ability denied (fail closed).

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)
local ExoticConfig = require(ReplicatedStorage:WaitForChild("Abdur").ExoticConfig)

local Adapters = {}

-- ---------------------------------------------------------------- collision groups (registered once)
Adapters.PhaseGroup = "ExoticPhase"
Adapters.PhaseableGroup = "ExoticPhaseable"
local groupsReady = false
function Adapters.SetupGroups()
	if groupsReady then
		return
	end
	groupsReady = true
	CollisionGroups.Setup()
	for _, g in { Adapters.PhaseGroup, Adapters.PhaseableGroup } do
		if not PhysicsService:IsCollisionGroupRegistered(g) then
			PhysicsService:RegisterCollisionGroup(g)
		end
	end
	-- A phased NULL still stands on the road and hits barriers / buildings (Default, Barrier); it
	-- passes only explicitly phaseable obstacles and other cars' skins.
	for _, g in PhysicsService:GetRegisteredCollisionGroups() do
		local name = g.name
		local solid = name == "Default" or name == CollisionGroups.Barrier
		pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, Adapters.PhaseGroup, name, solid)
	end
	-- phaseable obstacles behave like Default for everyone else
	for _, g in PhysicsService:GetRegisteredCollisionGroups() do
		if g.name ~= Adapters.PhaseGroup then
			local likeDefault = PhysicsService:CollisionGroupsAreCollidable("Default", g.name)
			pcall(
				PhysicsService.CollisionGroupSetCollidable,
				PhysicsService,
				Adapters.PhaseableGroup,
				g.name,
				likeDefault
			)
		end
	end
	for _, part in CollectionService:GetTagged("ExoticPhaseable") do
		if part:IsA("BasePart") then
			part.CollisionGroup = Adapters.PhaseableGroup
		end
	end
end

-- ---------------------------------------------------------------- chassis
export type ChassisSnap = {
	driveEnabled: boolean?,
	turnEnabled: boolean?,
	ownerAuto: boolean,
	groups: { [BasePart]: string }?,
	anchored: boolean?,
}

local function movers(car: Model): (Instance?, Instance?, BasePart?)
	local body = car.PrimaryPart
	return body and body:FindFirstChild("Drive"), body and body:FindFirstChild("Turn"), body
end

-- Server takes the car: ownership to the server, Drive/Turn off. Returns the snapshot.
function Adapters.TakeChassis(car: Model): ChassisSnap?
	local drive, turn, body = movers(car)
	if not body then
		return nil
	end
	local snap: ChassisSnap = {
		driveEnabled = if drive then (drive :: any).Enabled else nil,
		turnEnabled = if turn then (turn :: any).Enabled else nil,
		ownerAuto = body:GetNetworkOwnershipAuto(),
	}
	if drive then
		(drive :: any).Enabled = false
	end
	if turn then
		(turn :: any).Enabled = false
	end
	pcall(body.SetNetworkOwner, body, nil)
	car:SetAttribute("ExoticServerDrive", true) -- hooks H3/H4 for Nafis's controller / PlayerCars
	return snap
end

-- Restore the snapshot. driver = the seated owner (gets ownership back) or nil (automatic).
function Adapters.ReleaseChassis(car: Model, snap: ChassisSnap?, driver: Player?)
	if not snap then
		return
	end
	local drive, turn, body = movers(car)
	if drive and snap.driveEnabled ~= nil then
		(drive :: any).Enabled = snap.driveEnabled
	end
	if turn and snap.turnEnabled ~= nil then
		(turn :: any).Enabled = snap.turnEnabled
	end
	if snap.groups then
		for part, group in snap.groups do
			if part.Parent then
				part.CollisionGroup = group
			end
		end
		snap.groups = nil
	end
	if body and snap.anchored ~= nil then
		body.Anchored = snap.anchored
		snap.anchored = nil
	end
	if body and body.Parent and not body.Anchored then
		if driver then
			pcall(body.SetNetworkOwner, body, driver)
		elseif snap.ownerAuto then
			pcall(body.SetNetworkOwnershipAuto, body)
		end
	end
	car:SetAttribute("ExoticServerDrive", nil)
end

-- Move the car's own colliding parts into a group (snapshot kept on snap for release).
function Adapters.SetCarGroup(car: Model, snap: ChassisSnap, group: string)
	snap.groups = snap.groups or {}
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and (part.CanCollide or part.CanQuery) then
			if (snap.groups :: any)[part] == nil then
				(snap.groups :: any)[part] = part.CollisionGroup
			end
			part.CollisionGroup = group
		end
	end
end

-- Hull box of the car (the CarBuilder Hitbox, else the chassis) in world space.
function Adapters.Hull(car: Model): (CFrame, Vector3)
	local hit = car:FindFirstChild("Hitbox")
	if hit and hit:IsA("BasePart") then
		return hit.CFrame, hit.Size
	end
	local cf, size = car:GetBoundingBox()
	return cf, size
end

-- ---------------------------------------------------------------- damage
function Adapters.HpOf(car: Model): number
	local id = car:GetAttribute("VehicleId")
	local cfg = typeof(id) == "string" and (ExoticConfig.Cars :: any)[id]
	return if cfg then cfg.hp else 100
end

-- Apply bounded HP damage to a player car through CarDamage. Returns true if sent.
function Adapters.Damage(target: Model, hp: number): boolean
	if
		not CollectionService:HasTag(target, Contract.Tags.PlayerCar)
		or target:GetAttribute(Contract.Attributes.Wrecked)
	then
		return false
	end
	local owner = Contract.GetCarOwner(target)
	local ev = ServerStorage:FindFirstChild("NafisAddDamage")
	if not owner or not ev or not ev:IsA("BindableEvent") then
		return false
	end
	local fraction = math.clamp(hp / Adapters.HpOf(target), 0, 1)
	if fraction <= 0 or fraction ~= fraction then
		return false
	end
	ev:Fire(owner, fraction)
	return true
end

-- ---------------------------------------------------------------- zones
local function safeZones(): any
	local nafis = ReplicatedStorage:FindFirstChild("Nafis")
	local mod = nafis and nafis:FindFirstChild("SafeZones")
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok then m else nil
end

function Adapters.IsSafe(pos: Vector3): boolean
	local sz = safeZones()
	if not sz then
		return true -- unknown = treat as protected (fail closed for combat)
	end
	local ok, safe = pcall(sz.IsSafe, pos)
	return not ok or safe == true
end

-- The tagged zone part containing pos (box test), or nil.
function Adapters.ZoneAt(pos: Vector3, tag: string): BasePart?
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") then
			local rel = part.CFrame:PointToObjectSpace(pos)
			local h = part.Size / 2
			if math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z then
				return part
			end
		end
	end
	return nil
end

-- A zone id for rewind (same-zone rule): the tagged zone's full name or "open"/"safe".
function Adapters.ZoneId(pos: Vector3): string
	for _, tag in { "ExoticArena", "ExoticFlightZone", "ExoticPhaseCorridor" } do
		local z = Adapters.ZoneAt(pos, tag)
		if z then
			return z:GetFullName()
		end
	end
	return if Adapters.IsSafe(pos) then "safe" else "open"
end

-- Player of a humanoid's character, if any.
function Adapters.PlayerOf(humanoid: Humanoid?): Player?
	return humanoid and Players:GetPlayerFromCharacter(humanoid.Parent) or nil
end

return Adapters
