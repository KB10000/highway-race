--!strict
-- Officers on foot (play-test 2026-11-15): once the police have you boxed in and you
-- keep slipping out, the next time they surround you an officer jumps out of a parked
-- cruiser and opens fire on your car. Shots are tracers + sparks (no gore); hits slow
-- the car a little, and about half the officers get the tyres (Contract.BlowTyres;
-- Config.Police.Pistol*, OfficerTyreChance). The
-- officer gets back in when you're far away or after a while, and the cruiser drives on.
-- Police.luau decides when (PoliceMath-free rules here are simple and tunable in
-- Config.Police: Officer*). The officer is a living NPC (Server/PoliceNpcs): it turns,
-- dodges, and can be run over or shot down, and the cruiser then drives on without them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local Lethal = require(script.Parent.Lethal)
local NpcRigs = require(script.Parent.NpcRigs)
local PoliceNpcs = require(script.Parent.PoliceNpcs)
local PropBuilder = require(script.Parent.PropBuilder)

local PoliceConfig = Config.Police
local Units = Contract.Units

local OFFICER_FALLBACK = { size = Vector3.new(2, 5.4, 1.2), color = Color3.fromRGB(20, 30, 70) }

export type Officer = {
	model: Model,
	cruiser: Model,
	deployedAt: number,
	nextShot: number,
	shots: number,
	hits: number,
	tyreShot: number?, -- the shot that gets the tyres (nil: not this officer, or done)
}

local PoliceOfficers = {}

local random = Random.new()

-- An officer stepping out of the driver's side of `cruiser`, facing `player`.
function PoliceOfficers.Deploy(cruiser: Model, target: Vector3, parent: Instance, now: number, player: Player?): Officer
	local pivot = cruiser:GetPivot()
	local _, size = cruiser:GetBoundingBox()
	local spot = (pivot * CFrame.new(-(math.min(size.X, size.Z) / 2 + 2.2), 0, -1)).Position
	local ground = Vector3.new(spot.X, pivot.Position.Y - size.Y / 2, spot.Z)
	local facing = Vector3.new(target.X, ground.Y, target.Z)
	-- A normal Roblox character in the cruiser's agency uniform, gun raised (Server/NpcRigs);
	-- a plain block stands in for the first moments while the rigs are still building.
	local stand = CFrame.lookAt(ground, if (facing - ground).Magnitude > 0.1 then facing else ground + pivot.LookVector)
	local agency = cruiser:GetAttribute(Names.Attributes.Agency)
	local model = NpcRigs.Standing(if typeof(agency) == "string" then agency else "County", stand, true)
		or PropBuilder.Build("PoliceOfficerFallback", stand, "Flat", OFFICER_FALLBACK)
	model.Name = "PoliceOfficerOnFoot"
	model:SetAttribute("Owner", Names.Owner)
	model.Parent = parent
	-- Alive: animates, turns, dodges and can be knocked down (Server/PoliceNpcs).
	PoliceNpcs.Register(model, { kind = "Officer", target = player })
	-- Never left standing alone when the cruiser goes (lost, U-turn reset, cleanup); a
	-- body stays where it fell until it despawns.
	cruiser.Destroying:Once(function()
		PoliceNpcs.Discard(model)
	end)
	return {
		model = model,
		cruiser = cruiser,
		deployedAt = now,
		nextShot = now + PoliceConfig.OfficerFirstShotDelay,
		shots = 0,
		hits = 0,
		tyreShot = if random:NextNumber() < PoliceConfig.OfficerTyreChance
			then random:NextInteger(PoliceConfig.OfficerTyreShot[1], PoliceConfig.OfficerTyreShot[2])
			else nil,
	}
end

function PoliceOfficers.Remove(officer: Officer)
	PoliceNpcs.Discard(officer.model)
end

-- One tick for an officer. Returns false when they should get back in the car (or were
-- knocked down: the cruiser then drives on without them).
function PoliceOfficers.Update(officer: Officer, player: Player, playerBody: BasePart, now: number): boolean
	if not officer.model.Parent or not officer.cruiser.Parent or PoliceNpcs.IsDead(officer.model) then
		return false
	end
	local origin = officer.model:GetPivot().Position
	local distance = (playerBody.Position - origin).Magnitude
	local mph = Units.StudsPerSecondToMph(playerBody.AssemblyLinearVelocity.Magnitude)
	if
		distance > PoliceConfig.OfficerGiveUpDistance
		or now - officer.deployedAt > PoliceConfig.OfficerMaxTime
		or (mph > PoliceConfig.OfficerRejoinMph and distance > PoliceConfig.OfficerRejoinDistance)
	then
		return false
	end
	-- PoliceNpcs turns them to face the car; no shooting while diving or running.
	if PoliceNpcs.IsBusy(officer.model) or now < officer.nextShot or distance > PoliceConfig.OfficerRange then
		return true
	end
	local interval = PoliceConfig.OfficerShotInterval
	officer.nextShot = now + random:NextNumber(interval[1], interval[2])
	-- Harder to hit a fast car further away.
	local rifle = NpcRigs.HasRifle(officer.model)
	local best = if rifle then PoliceConfig.OfficerHitChance else PoliceConfig.PistolHitChance
	local worst = if rifle then PoliceConfig.OfficerMinHitChance else PoliceConfig.PistolMinHitChance
	local chance = math.clamp(best - mph / 220 - distance / 400, worst, best)
	officer.shots += 1
	local tyreShot = officer.tyreShot
	local tyres = tyreShot ~= nil and officer.shots >= tyreShot and mph < PoliceConfig.OfficerTyreMaxMph
	local hit = tyres or random:NextNumber() < chance
	local _, height = officer.model:GetBoundingBox()
	NpcRigs.Recoil(officer.model)
	local muzzle = NpcRigs.Muzzle(officer.model) or origin + Vector3.new(0, height.Y * 0.3, 0)
	local aim = playerBody.Position
	local wide = if rifle then 6 else PoliceConfig.PistolMissSpread
	local endPoint = if hit
		then aim + Vector3.new(random:NextNumber(-1.5, 1.5), random:NextNumber(-0.5, 0.8), random:NextNumber(-1.5, 1.5))
		else aim + (aim - muzzle).Unit * random:NextNumber(4, 12) + Vector3.new(
			random:NextNumber(-wide, wide),
			random:NextNumber(-1, wide / 2),
			random:NextNumber(-wide, wide)
		)
	local parent = officer.model.Parent :: Instance
	PoliceNpcs.Tracer(muzzle, endPoint, parent)
	if hit then
		PoliceNpcs.Sparks(endPoint, parent)
		officer.hits += 1
		-- Running count on the player (tests; a HUD "shots" warning can read it later).
		player:SetAttribute("AbdurOfficerHits", (tonumber(player:GetAttribute("AbdurOfficerHits")) or 0) + 1)
		Contract.SlowCar(player, PoliceConfig.OfficerHitSpeedKeep)
		Lethal.Hurt(player, if rifle then PoliceConfig.OfficerHitDamage else PoliceConfig.PistolHitDamage, "POLICE", muzzle) -- enough hits destroy the car
		if tyres then
			officer.tyreShot = nil
			Contract.BlowTyres(player)
		end
	end
	return true
end

return PoliceOfficers
