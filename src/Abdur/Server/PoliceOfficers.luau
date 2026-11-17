--!strict
-- Officers on foot (play-test 2026-11-15): once the police have you boxed in and you
-- keep slipping out, the next time they surround you an officer jumps out of a parked
-- cruiser and opens fire on your car. Shots are tracers + sparks (no gore); hits slow
-- the car a little and enough of them shoot the tyres out (Contract.BlowTyres). The
-- officer gets back in when you're far away or after a while, and the cruiser drives on.
-- Police.luau decides when (PoliceMath-free rules here are simple and tunable in
-- Config.Police: Officer*).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local Lethal = require(script.Parent.Lethal)
local NpcRigs = require(script.Parent.NpcRigs)
local PropBuilder = require(script.Parent.PropBuilder)

local PoliceConfig = Config.Police
local Units = Contract.Units

local OFFICER_FALLBACK = { size = Vector3.new(2, 5.4, 1.2), color = Color3.fromRGB(20, 30, 70) }
local TRACER_COLOR = Color3.fromRGB(255, 220, 120)

export type Officer = {
	model: Model,
	cruiser: Model,
	deployedAt: number,
	nextShot: number,
	hits: number,
	tyresShot: boolean,
}

local PoliceOfficers = {}

local random = Random.new()

-- An officer stepping out of the driver's side of `cruiser`, facing the player.
function PoliceOfficers.Deploy(cruiser: Model, target: Vector3, parent: Instance, now: number): Officer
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
	-- Never left standing alone when the cruiser goes (lost, U-turn reset, cleanup).
	cruiser.Destroying:Once(function()
		model:Destroy()
	end)
	return {
		model = model,
		cruiser = cruiser,
		deployedAt = now,
		nextShot = now + PoliceConfig.OfficerFirstShotDelay,
		hits = 0,
		tyresShot = false,
	}
end

function PoliceOfficers.Remove(officer: Officer)
	officer.model:Destroy()
end

-- A short tracer from `from` to `to` and a muzzle flash.
local function tracer(from: Vector3, to: Vector3, parent: Instance)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local beam = Instance.new("Part")
	beam.Name = "Tracer"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.Material = Enum.Material.Neon
	beam.Color = TRACER_COLOR
	beam.Size = Vector3.new(0.12, 0.12, length)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	local flash = Instance.new("PointLight")
	flash.Color = TRACER_COLOR
	flash.Range = 10
	flash.Brightness = 3
	flash.Parent = beam
	beam.Parent = parent
	task.delay(0.07, function()
		beam:Destroy()
	end)
end

local function sparks(position: Vector3, parent: Instance)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 230, 150), Color3.fromRGB(255, 140, 40))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.3, 0)
	emitter.Lifetime = NumberRange.new(0.1, 0.3)
	emitter.Speed = NumberRange.new(10, 22)
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Rate = 0
	emitter.Parent = part
	part.Parent = parent
	emitter:Emit(10)
	task.delay(0.6, function()
		part:Destroy()
	end)
end

-- One tick for an officer. Returns false when they should get back in the car.
function PoliceOfficers.Update(officer: Officer, player: Player, playerBody: BasePart, now: number): boolean
	if not officer.model.Parent or not officer.cruiser.Parent then
		return false
	end
	local origin = officer.model:GetPivot().Position
	local distance = (playerBody.Position - origin).Magnitude
	if distance > PoliceConfig.OfficerGiveUpDistance or now - officer.deployedAt > PoliceConfig.OfficerMaxTime then
		return false
	end
	-- Keep facing the car.
	local flatTarget = Vector3.new(playerBody.Position.X, origin.Y, playerBody.Position.Z)
	if (flatTarget - origin).Magnitude > 0.5 then
		officer.model:PivotTo(CFrame.lookAt(origin, flatTarget))
	end
	if now < officer.nextShot or distance > PoliceConfig.OfficerRange then
		return true
	end
	local interval = PoliceConfig.OfficerShotInterval
	officer.nextShot = now + random:NextNumber(interval[1], interval[2])
	-- Harder to hit a fast car further away.
	local mph = Units.StudsPerSecondToMph(playerBody.AssemblyLinearVelocity.Magnitude)
	local chance = math.clamp(
		PoliceConfig.OfficerHitChance - mph / 220 - distance / 400,
		PoliceConfig.OfficerMinHitChance,
		PoliceConfig.OfficerHitChance
	)
	local hit = random:NextNumber() < chance
	local _, height = officer.model:GetBoundingBox()
	local muzzle = origin + Vector3.new(0, height.Y * 0.3, 0)
	local aim = playerBody.Position
	local endPoint = if hit
		then aim + Vector3.new(random:NextNumber(-1.5, 1.5), random:NextNumber(-0.5, 0.8), random:NextNumber(-1.5, 1.5))
		else aim + (aim - muzzle).Unit * random:NextNumber(4, 12) + Vector3.new(
			random:NextNumber(-6, 6),
			random:NextNumber(-1, 3),
			random:NextNumber(-6, 6)
		)
	local parent = officer.model.Parent :: Instance
	tracer(muzzle, endPoint, parent)
	if hit then
		sparks(endPoint, parent)
		officer.hits += 1
		-- Running count on the player (tests; a HUD "shots" warning can read it later).
		player:SetAttribute("AbdurOfficerHits", (tonumber(player:GetAttribute("AbdurOfficerHits")) or 0) + 1)
		Contract.SlowCar(player, PoliceConfig.OfficerHitSpeedKeep)
		Lethal.Hurt(player, PoliceConfig.OfficerHitDamage) -- enough hits destroy the car
		if not officer.tyresShot and officer.hits >= PoliceConfig.OfficerHitsToBlowTyres then
			officer.tyresShot = true
			Contract.BlowTyres(player)
		end
	end
	return true
end

return PoliceOfficers
