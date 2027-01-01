--!strict
-- What every weapon does to what it hits: the roof turret, HAVOC's guns, the Prism laser and the other
-- powers all come here, so the rules are the same everywhere (Abdur 2026-12-31).
--   * Power 1 = one turret bullet. Config.Combat.Hits says how many a target takes, more at higher stars.
--   * Player cars lose damage through Server/Lethal: full = it blows up with everybody in it.
--   * Safe zones protect everything; players below Config.Combat.MinLevel can't be hurt by, or hurt,
--     other players.
-- Server only. Callers check who may fire, how often and from where.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local SafeZones = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("SafeZones"))
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local CombatMath = require(AbdurShared.CombatMath)
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local ArmyTank = require(script.Parent.ArmyTank)
local Escalation = require(script.Parent.Escalation)
local Helicopter = require(script.Parent.Helicopter)
local Lethal = require(script.Parent.Lethal)
local Police = require(script.Parent.Police)
local PoliceNpcs = require(script.Parent.PoliceNpcs)
local Scoring = require(script.Parent.Scoring)

local CombatConfig = Config.Combat
local Hits = CombatConfig.Hits
local WRECKED = Contract.Attributes.Wrecked
local CAR_TAGS = { Contract.Tags.PlayerCar, Names.Tags.PoliceCar, Contract.Tags.TrafficCar }
local CABIN_RADIUS = 2.2 -- studs around a shot that still count as a car hit
local BLAST_RADIUS = 20
local BLAST_MIN_DISTANCE = BLAST_RADIUS + 6 -- closer than this a kill only wrecks: the blast would hit the shooter

export type Weapon = {
	power: number,
	cause: string, -- on the death card
	force: number?, -- how hard an officer is thrown
	finish: ((Model) -> ())?, -- wrecks a car its own way
}

local Combat = {}

-- Share of its life each target has lost. Shares, so a new star makes the rest harder too.
local wounds: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Walkers live on each client (Client/CityLife): the shooter's own game is told where the shot went,
-- knocks down whoever stood there and reports it; NearShot is the server's check on that report.
local WALKER_RADIUS = 3
type Sweep = { a: Vector3, b: Vector3, radius: number, at: number }
local sweeps: { [Player]: Sweep } = setmetatable({}, { __mode = "k" }) :: any

local function hitWalkers(shooter: Player, a: Vector3, b: Vector3, radius: number)
	sweeps[shooter] = { a = a, b = b, radius = radius, at = os.clock() }
	local remote = AbdurShared.Remotes:FindFirstChild(Names.Remotes.PedHit)
	if remote then
		remote:FireClient(shooter, a, b, radius)
	end
end

function Combat.NearShot(player: Player, position: Vector3): boolean
	local s = sweeps[player]
	return s ~= nil
		and os.clock() - s.at < 1.5
		and CombatMath.segmentDistance(position, s.a, s.b) <= s.radius + 6
		and not SafeZones.IsSafe(position)
end

local function starsOf(shooter: Player, car: Model): number
	local owner = Contract.GetCarOwner(car)
	return math.max(Police.GetStars(shooter), if owner then Police.GetStars(owner) else 0)
end

local function levelOf(player: Player): number
	return tonumber(player:GetAttribute("AbdurLevel")) or 1
end

local function mayHurt(shooter: Player, target: Player): boolean
	return shooter ~= target
		and not target:GetAttribute("InMenu")
		and CombatMath.mayFight(CombatConfig.MinLevel, levelOf(shooter), levelOf(target))
end

local function sitsIn(player: Player, car: Model): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return seat ~= nil and seat:IsDescendantOf(car)
end

local function kindOf(model: Model): string?
	if CollectionService:HasTag(model, Contract.Tags.PlayerCar) then
		return "PlayerCar"
	elseif CollectionService:HasTag(model, Names.Tags.PoliceCar) then
		local agency = model:GetAttribute(Names.Attributes.Agency)
		return if agency == "Swat" or agency == "Army" then "Swat" else "Police"
	elseif CollectionService:HasTag(model, Contract.Tags.TrafficCar) then
		return "Traffic"
	elseif model:FindFirstChild("TankHitbox") then
		return "Tank"
	elseif Players:GetPlayerFromCharacter(model) then
		return "Player"
	end
	return nil
end

local function targetOf(part: BasePart): (Model?, string?)
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local kind = kindOf(model)
		if kind == "Player" then
			-- Somebody sitting in a car: the car takes it.
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local seat = humanoid and humanoid.SeatPart
			if seat then
				return targetOf(seat)
			end
		end
		if kind then
			return model, kind
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil, nil
end

local function strikePlayerCar(shooter: Player, car: Model, amount: number, weapon: Weapon, from: Vector3): string?
	local owner = Contract.GetCarOwner(car)
	if not owner then
		-- Studio tests only: a car that stands in for a second player (as in CrashPhysics).
		if RunService:IsStudio() and car:GetAttribute("DevPvpDummy") then
			local damage = math.min((tonumber(car:GetAttribute("Damage")) or 0) + amount, 1)
			car:SetAttribute("Damage", damage)
			return if damage >= 0.999 then "kill" else "hit"
		end
		return nil
	end
	if not mayHurt(shooter, owner) then
		return nil
	end
	if sitsIn(owner, car) then
		Lethal.Hurt(owner, amount, weapon.cause, from)
	else
		local event = ServerStorage:FindFirstChild("NafisAddDamage")
		if event and event:IsA("BindableEvent") then
			event:Fire(owner, amount) -- parked: the car only, its owner is somewhere else
		end
	end
	return if (tonumber(car:GetAttribute("Damage")) or 0) >= 0.999 then "kill" else "hit"
end

-- "hit" or "kill" when it did something, for the shooter's hit marker.
local function strike(
	shooter: Player,
	ownCar: Model,
	target: Model,
	kind: string,
	power: number,
	weapon: Weapon,
	at: Vector3,
	from: Vector3
): string?
	if target == ownCar or target:GetAttribute(WRECKED) or SafeZones.IsSafe(at) then
		return nil
	end
	local stars = starsOf(shooter, ownCar)
	local share = power / CombatMath.hits(Hits[kind], stars)
	if kind == "PlayerCar" then
		return strikePlayerCar(shooter, target, share, weapon, from)
	elseif kind == "Player" then
		local player = Players:GetPlayerFromCharacter(target)
		local humanoid = target:FindFirstChildOfClass("Humanoid")
		if not player or not humanoid or humanoid.Health <= 0 or not mayHurt(shooter, player) then
			return nil
		end
		Lethal.Note(player, weapon.cause)
		humanoid:TakeDamage(humanoid.MaxHealth * share)
		return if humanoid.Health <= 0 then "kill" else "hit"
	end
	local lost = (wounds[target] or 0) + share
	if lost < 0.9999 then
		wounds[target] = lost
		return "hit"
	end
	wounds[target] = nil
	if kind == "Tank" or kind == "Ufo" or kind == "Helicopter" then
		local down = if kind == "Tank"
			then ArmyTank.Destroy(target)
			elseif kind == "Ufo" then Escalation.ShootDown(target)
			else Helicopter.Destroy(target, shooter)
		if down then
			Scoring.Takedown(shooter, if kind == "Tank" then "Army" else kind)
			Police.AddHeat(shooter, Config.Police.HeatPerCopTakedown)
		end
		return "kill"
	end
	target:SetAttribute("BlastSource", shooter.UserId)
	if weapon.finish then
		weapon.finish(target)
	else
		local body = ownCar.PrimaryPart
		if body and (body.Position - at).Magnitude >= BLAST_MIN_DISTANCE then
			Contract.Explode(at, BLAST_RADIUS, 60000, shooter)
		end
		if not target:GetAttribute(WRECKED) then
			local way = at - from
			local push = if way.Magnitude > 0.1 then way.Unit * 60 else Vector3.zero
			Contract.WreckCar(target, push + Vector3.new(0, 25, 0))
		end
	end
	if kind ~= "Traffic" and stars == 0 then
		Police.AddHeat(shooter, Config.Police.HeatPerCopTakedown) -- a chase adds its own
		Police.Witnessed(shooter)
	end
	return "kill"
end

-- One shot along `direction` (unit). Returns where it ended, "hit" / "kill" / nil, and whether it
-- hit anything at all.
function Combat.Shot(
	shooter: Player,
	ownCar: Model,
	from: Vector3,
	direction: Vector3,
	range: number,
	weapon: Weapon
): (Vector3, string?, boolean)
	if SafeZones.IsSafe(from) then
		return from, nil, false
	end
	local exclude: { Instance } = { ownCar }
	for _, player in Players:GetPlayers() do
		if player.Character and (player == shooter or sitsIn(player, ownCar)) then
			table.insert(exclude, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local result = workspace:Raycast(from, direction * range, params)
	local length = if result then result.Distance else range
	local target: Model?, kind: string? = nil, nil
	if result then
		target, kind = targetOf(result.Instance)
	end
	-- Only the low chassis box of a car can be found by rays: a thick one also counts its cabin.
	if not target then
		local cars: { Instance } = {}
		for _, tag in CAR_TAGS do
			for _, car in CollectionService:GetTagged(tag) do
				if car ~= ownCar then
					table.insert(cars, car)
				end
			end
		end
		local only = RaycastParams.new()
		only.FilterType = Enum.RaycastFilterType.Include
		only.FilterDescendantsInstances = cars
		local near = workspace:Spherecast(from, CABIN_RADIUS, direction * length, only)
		if near then
			length = near.Distance
			target, kind = targetOf(near.Instance)
		end
	end
	-- The parts of saucers and helicopters can't be found by rays.
	for flyer, list in { Ufo = Escalation.Ufos(), Helicopter = Helicopter.List() } do
		for _, body in list do
			local p = from - body.at
			local d = direction
			local distance = CombatMath.raySaucer(p.X, p.Y, p.Z, d.X, d.Y, d.Z, body.radius, body.height)
			if distance and distance < length then
				length, target, kind = distance, body.model, flyer
			end
		end
	end
	local to = from + direction * length
	hitWalkers(shooter, from, to, WALKER_RADIUS)
	-- Officers on foot neither: did it pass one on the way?
	local officers = CombatMath.hits(Hits.Officer, starsOf(shooter, ownCar))
	local officerAt, officerDown = PoliceNpcs.ShootRay(shooter, from, to, weapon.force or 70, weapon.power / officers)
	if officerAt then
		return officerAt, if officerDown then "kill" else "hit", true
	end
	if target and kind then
		return to, strike(shooter, ownCar, target, kind, weapon.power, weapon, to, from), true
	end
	return to, nil, result ~= nil
end

-- Everything within `radius` of the line `a`-`b` (a == b: a blast), weaker further out. `seen` keeps a
-- long sweep from hitting the same target twice.
function Combat.Area(
	shooter: Player,
	ownCar: Model,
	a: Vector3,
	b: Vector3,
	radius: number,
	weapon: Weapon,
	seen: { [Model]: boolean }?
)
	if SafeZones.IsSafe(a) then
		return
	end
	hitWalkers(shooter, a, b, radius)
	local line = b - a
	local done = seen or {}
	local found: { { model: Model, kind: string, at: Vector3, falloff: number } } = {}
	local function consider(model: Model?, kind: string?, at: Vector3?, reach: number?)
		if not model or not kind or not at or model == ownCar or done[model] then
			return
		end
		local t = if line.Magnitude > 0.01 then math.clamp((at - a):Dot(line) / line:Dot(line), 0, 1) else 0
		local distance = math.max((a + line * t - at).Magnitude - (reach or 0), 0)
		local falloff = CombatMath.falloff(distance, radius)
		if falloff > 0 then
			done[model] = true
			table.insert(found, { model = model, kind = kind, at = at, falloff = falloff })
		end
	end
	for _, tag in CAR_TAGS do
		for _, model in CollectionService:GetTagged(tag) do
			local body = model:IsA("Model") and model.PrimaryPart
			if body then
				consider(model, kindOf(model), body.Position)
			end
		end
	end
	for _, model in ArmyTank.Models() do
		consider(model, "Tank", model:GetPivot().Position, 6)
	end
	for _, ufo in Escalation.Ufos() do
		consider(ufo.model, "Ufo", ufo.at, ufo.radius)
	end
	for _, heli in Helicopter.List() do
		consider(heli.model, "Helicopter", heli.at, heli.radius)
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if player ~= shooter and humanoid and not humanoid.SeatPart then
			consider(character, "Player", (character :: Model):GetPivot().Position)
		end
	end
	for _, hit in found do
		strike(shooter, ownCar, hit.model, hit.kind, weapon.power * hit.falloff, weapon, hit.at, a)
	end
	local officers = CombatMath.hits(Hits.Officer, starsOf(shooter, ownCar))
	PoliceNpcs.HitNear(shooter, a, b, radius, weapon.power / officers)
end

return Combat
