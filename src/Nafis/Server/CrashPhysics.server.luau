-- Realistic crash physics for everything on the road.
--
-- Implements Contract.WreckCar(model, impact): any car or roadside prop (highway
-- traffic, city traffic, police cars, roadblocks, sawhorses) stops being driven and
-- becomes a free physics body: constraints removed, unanchored, welded together,
-- flung by the impact with a tumble that grows with speed (spins at moderate speed,
-- lifts and rolls when the hit is very fast), skidding to a stop with smoke and
-- sparks. Sets the Wrecked attribute (AI code drops wrecked cars) and cleans the
-- wreck up after WRECK_LIFETIME seconds.
--
-- Also implements Contract.BlowTyres (spike strips) by tagging the player's car;
-- Client/CarController plays out the blow-out.
--
-- When a player crashes into something (Contract.Crash), the thing they hit is
-- wrecked if the hit was hard enough.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Units = Contract.Units
local BlastMath = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("BlastMath")) -- blast = car size

local WRECK_LIFETIME = 14 -- seconds a wreck stays before it's removed
local WRECK_MIN_MPH = 30 -- relative impact speed that wrecks the other car
-- Abdur: models with attribute Armored (army trucks) ignore blasts (shoved only) and
-- only wreck when the player rams them this hard.
local ARMORED_WRECK_MPH = 110
-- Abdur: "Tough" police cruisers (above 3 stars) need a proper ram to wreck, and a blast only
-- wrecks them close to its centre (falloff from 1 at the centre); further out they're shoved.
local TOUGH_WRECK_MPH = 70
local TOUGH_BLAST_FALLOFF = 0.6
local PUSH = 0.62 -- share of the relative impact velocity passed into the wreck
local HEAVY_LENGTH, HEAVY_PUSH = 20, 0.3 -- trucks and buses (longer than this, studs) are shoved less
local WRECK_PHYSICS = PhysicalProperties.new(0.8, 0.4, 0.15, 1, 1) -- skids on a good way, barely bounces

local random = Random.new()

local function isWreckable(model: Instance): boolean
	return CollectionService:HasTag(model, Contract.Tags.TrafficCar)
		or CollectionService:HasTag(model, "PoliceCar")
		or CollectionService:HasTag(model, Contract.Tags.PlayerCar)
		or model.Name == "Sawhorse"
		or model.Name == "Roadblock"
end

-- The outermost wreckable model a part belongs to.
local function wreckableModel(part: Instance): Model?
	local found: Model? = nil
	local node = part.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and isWreckable(node) then
			found = node
		end
		node = node.Parent
	end
	return found
end

-- A model's current velocity: physics velocity, or for server-moved (anchored)
-- city cars, their Speed attribute along their heading.
local function modelVelocity(model: Model, primary: BasePart): Vector3
	if primary.Anchored then
		local speed = model:GetAttribute(Contract.Attributes.Speed)
		return model:GetPivot().LookVector * (if typeof(speed) == "number" then speed else 0)
	end
	return primary.AssemblyLinearVelocity
end

local function addEffects(primary: BasePart, mph: number)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "WreckSmoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(70, 70, 70), Color3.fromRGB(150, 150, 150))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(2, 4)
	smoke.Rate = 18
	smoke.Speed = NumberRange.new(2, 5)
	smoke.SpreadAngle = Vector2.new(25, 25)
	smoke.Acceleration = Vector3.new(0, 4, 0)
	smoke.Parent = primary
	task.delay(6, function()
		smoke.Enabled = false
	end)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "WreckSparks"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 200, 90), Color3.fromRGB(255, 120, 30))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.35, 0)
	sparks.Lifetime = NumberRange.new(0.3, 0.7)
	sparks.Speed = NumberRange.new(20, 45)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.Acceleration = Vector3.new(0, -60, 0)
	sparks.Rate = 0
	sparks.Parent = primary
	sparks:Emit(math.clamp(math.floor(mph * 0.8), 20, 140))
end

-- Explosions (Contract v5) ---------------------------------------------------------

local IGNITE_MPH = 70 -- traffic wrecked harder than this always catches fire
local FUSE_MIN, FUSE_MAX = 2.2, 4 -- seconds from catching fire to exploding
local CHAIN_FUSE_MIN, CHAIN_FUSE_MAX = 0.5, 1.4 -- cars set alight by a blast go faster
local CHAR_COLOR = Color3.fromRGB(38, 34, 32)
local DEBRIS_LIFETIME = 8
local MAX_DEBRIS = 120

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local blastRemote = Instance.new("RemoteEvent")
blastRemote.Name = "Nafis_Blast" -- (shove: Vector3) to the owner of a player car caught in a blast
blastRemote.Parent = remotes

local debrisCount = 0
local spawnDebris: (Vector3, Vector3, Color3, number) -> ()
local ignite: (Model, number, Player?) -> ()
local sourceOf: (Model) -> Player?

local function bodyColor(model: Model): Color3
	local body = model:FindFirstChild("Body")
	return if body and body:IsA("BasePart") then body.Color else Color3.fromRGB(120, 120, 125)
end

-- Bits of metal, trim and glass thrown from a crash or a blast. Visual only: they
-- can't touch anything (so they never count as crashes), cleaned up after a while.
spawnDebris = function(position: Vector3, baseVelocity: Vector3, color: Color3, count: number)
	count = math.min(count, MAX_DEBRIS - debrisCount)
	for _ = 1, count do
		local glass = random:NextNumber() < 0.35
		local chunk = Instance.new("Part")
		chunk.Name = "Debris"
		chunk.Size = if glass
			then Vector3.new(random:NextNumber(0.2, 0.6), 0.05, random:NextNumber(0.2, 0.6))
			else Vector3.new(random:NextNumber(0.4, 1.6), random:NextNumber(0.1, 0.4), random:NextNumber(0.4, 1.4))
		chunk.Color = if glass then Color3.fromRGB(170, 200, 210) else color:Lerp(CHAR_COLOR, random:NextNumber(0, 0.5))
		chunk.Material = if glass then Enum.Material.Glass else Enum.Material.Metal
		chunk.Transparency = if glass then 0.3 else 0
		chunk.CanTouch = false
		chunk.CanQuery = false
		chunk.CustomPhysicalProperties = PhysicalProperties.new(0.3, 0.6, 0.2, 1, 1)
		chunk.CFrame = CFrame.new(position + Vector3.new(random:NextNumber(-2, 2), 1.5, random:NextNumber(-2, 2)))
			* CFrame.Angles(random:NextNumber(0, 6.3), random:NextNumber(0, 6.3), random:NextNumber(0, 6.3))
		chunk.AssemblyLinearVelocity = baseVelocity * 0.5
			+ Vector3.new(random:NextNumber(-30, 30), random:NextNumber(15, 45), random:NextNumber(-30, 30))
		chunk.AssemblyAngularVelocity =
			Vector3.new(random:NextNumber(-15, 15), random:NextNumber(-15, 15), random:NextNumber(-15, 15))
		chunk.Parent = workspace
		debrisCount += 1
		chunk.Destroying:Once(function()
			debrisCount -= 1
		end)
		Debris:AddItem(chunk, DEBRIS_LIFETIME + random:NextNumber(0, 2))
	end
end

-- Sets a wreck on fire; it explodes after `fuse` seconds (unless something blows it
-- up first). `source` = the player credited with the explosion.
ignite = function(model: Model, fuse: number, source: Player?)
	if model:GetAttribute("Burning") or model:GetAttribute("Exploded") then
		return
	end
	model:SetAttribute("Burning", true)
	if source then
		model:SetAttribute("BlastSource", source.UserId)
	end
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if primary then
		local fire = Instance.new("Fire")
		fire.Name = "WreckFire"
		local extents = model:GetExtentsSize()
		fire.Size = math.clamp(math.max(extents.X, extents.Z) * 0.4, 4, 14)
		fire.Heat = 12
		fire.Parent = primary
	end
	task.delay(fuse, function()
		if model:IsDescendantOf(workspace) and not model:GetAttribute("Exploded") then
			local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
			if part then
				local radius, power = BlastMath.Force(BlastMath.Of(model))
				Contract.Explode(part.Position, radius, power, sourceOf(model))
			end
		end
	end)
end

sourceOf = function(model: Model): Player?
	local userId = model:GetAttribute("BlastSource")
	return if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
end

-- `size` = how big it is drawn (a vehicle's own blast); nil = by its radius.
local function blastEffects(position: Vector3, radius: number, size: number?)
	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.BlastRadius = radius * 0.6
	explosion.BlastPressure = 0 -- the shove below is ours
	explosion.DestroyJointRadiusPercent = 0
	explosion.ExplosionType = Enum.ExplosionType.NoCraters
	explosion:SetAttribute(BlastMath.Attribute, size)
	explosion.Parent = workspace

	-- A fireball that swells and fades, with a bright flash.
	local ball = Instance.new("Part")
	ball.Name = "Fireball"
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(255, 150, 40)
	ball.Size = Vector3.one * 4
	ball.Position = position
	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 170, 80)
	flash.Range = radius * 2.5
	flash.Brightness = 8
	flash.Parent = ball
	ball.Parent = workspace
	local grow = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ball, grow, { Size = Vector3.one * radius * 1.1, Transparency = 1 }):Play()
	TweenService:Create(flash, grow, { Brightness = 0 }):Play()
	Debris:AddItem(ball, 0.6)
end

-- The car whose own blast this is (a wreck within a few studs that hasn't blown yet).
local function carAt(position: Vector3): Model?
	for _, tag in { Contract.Tags.TrafficCar, "PoliceCar" } do
		for _, model in CollectionService:GetTagged(tag) do
			local primary = model:IsA("Model") and model.PrimaryPart
			if primary and not model:GetAttribute("Exploded") and (primary.Position - position).Magnitude < 7 then
				return model
			end
		end
	end
	return nil
end

local function blowUp(model: Model, source: Player?, size: number)
	model:SetAttribute("Exploded", true)
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not primary then
		return
	end
	if not model:GetAttribute(Contract.Attributes.Wrecked) then
		Contract.WreckCar(model, primary.AssemblyLinearVelocity)
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			part.Color = part.Color:Lerp(CHAR_COLOR, 0.8)
			if part.Name == "Glass" then
				part.Transparency = 1 -- blown out
			end
		end
	end
	-- Thrown up and over, Smashy-Road style.
	if not primary.Anchored then
		primary.AssemblyLinearVelocity += Vector3.new(
			random:NextNumber(-8, 8),
			random:NextNumber(38, 55),
			random:NextNumber(-8, 8)
		)
		primary.AssemblyAngularVelocity += Vector3.new(
			random:NextNumber(-4, 4),
			random:NextNumber(-2, 2),
			random:NextNumber(-4, 4)
		)
	end
	local fire = primary:FindFirstChild("WreckFire") :: Fire?
	if fire then
		fire.Size = math.clamp(size * 0.7, 6, 20)
		fire.Heat = 20
	end
	spawnDebris(primary.Position, Vector3.zero, bodyColor(model), math.clamp(math.round(size * 1.1), 8, 36))
	Contract.CarExploded:Fire(model, source)
end

local CLOSE = 0.45 -- falloff from here on is close: wrecked, and it may go up too
local CHAIN_REACH, CHAIN_MEMORY = 90, 5 -- studs, seconds: blasts that count as going up together
local recentBlasts: { { at: number, position: Vector3 } } = {}

-- Does a car close to this blast blow up as well? Rare alone, likelier in a row of blasts.
local function chainChance(position: Vector3): number
	local now, near = os.clock(), 0
	for i = #recentBlasts, 1, -1 do
		local blast = recentBlasts[i]
		if now - blast.at > CHAIN_MEMORY then
			table.remove(recentBlasts, i)
		elseif (blast.position - position).Magnitude < CHAIN_REACH then
			near += 1
		end
	end
	table.insert(recentBlasts, { at = now, position = position })
	return BlastMath.ChainChance(near)
end

Contract.Implement("Explode", function(position: Vector3, radius: number, power: number, source: Player?)
	local own = carAt(position)
	local size = if own then BlastMath.Of(own, radius) else nil
	blastEffects(position, radius, size)
	if own and size then
		blowUp(own, source or sourceOf(own), size)
	end
	local chance = chainChance(position)
	local maxShove = power / 1000
	local seen: { [Model]: boolean } = {}
	for _, tag in { Contract.Tags.TrafficCar, "PoliceCar", Contract.Tags.PlayerCar } do
		for _, model in CollectionService:GetTagged(tag) do
			if seen[model] or model == own or not model:IsA("Model") then
				continue
			end
			seen[model] = true
			local primary = model.PrimaryPart
			if not primary or not model:IsDescendantOf(workspace) then
				continue
			end
			local offset = primary.Position - position
			local distance = offset.Magnitude
			if distance > radius then
				continue
			end
			local falloff = 1 - distance / radius
			local flat = if distance > 0.1 then offset.Unit else Vector3.new(0, 1, 0)
			local direction = Vector3.new(flat.X, math.max(flat.Y, 0) + 0.6, flat.Z).Unit
			local shove = direction * maxShove * falloff
			if CollectionService:HasTag(model, Contract.Tags.PlayerCar) then
				local owner = Contract.GetCarOwner(model)
				if owner then
					blastRemote:FireClient(owner, shove)
					if falloff > 0.35 then
						-- Counts as a crash (damage, combo break); the hit is the blast's car if any.
						Contract.Crash:Fire(owner, if own and own.PrimaryPart then own.PrimaryPart else primary)
					end
				end
			elseif
				CollectionService:HasTag(model, "PoliceCar")
				and not model:GetAttribute(Contract.Attributes.Wrecked)
				and (
					model:GetAttribute("Armored")
					or falloff < (if model:GetAttribute("Tough") then TOUGH_BLAST_FALLOFF else CLOSE)
				)
			then
				-- Blown aside, not wrecked. Abdur's Police lets go of the wheel until then.
				if not primary.Anchored then
					model:SetAttribute("BlownUntil", os.clock() + 0.3 + falloff * 0.6)
					primary.AssemblyLinearVelocity += shove * (if model:GetAttribute("Armored") then 0.3 else 1)
				end
			elseif not model:GetAttribute(Contract.Attributes.Wrecked) then
				if source then
					model:SetAttribute("BlastSource", source.UserId)
				end
				local base = modelVelocity(model, primary)
				local chained = falloff > CLOSE and random:NextNumber() < chance
				model:SetAttribute("BlastChain", chained) -- Abdur's Police: blow up, or only burn out
				Contract.WreckCar(model, base + shove / PUSH)
				if chained and not CollectionService:HasTag(model, "PoliceCar") then
					ignite(model, random:NextNumber(CHAIN_FUSE_MIN, CHAIN_FUSE_MAX), source)
				end
			elseif not model:GetAttribute("Exploded") then
				if not primary.Anchored then
					primary.AssemblyLinearVelocity += shove * 0.7
				end
				if
					falloff > CLOSE
					and not CollectionService:HasTag(model, "PoliceCar")
					and random:NextNumber() < chance
				then
					ignite(model, random:NextNumber(CHAIN_FUSE_MIN, CHAIN_FUSE_MAX), source)
				end
			end
		end
	end
	-- People on foot. Other players' blasts don't hurt them here: weapons have their own rules (Combat).
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and humanoid and not humanoid.SeatPart and (source == nil or source == player) then
			local distance = (character:GetPivot().Position - position).Magnitude
			if distance < radius then
				humanoid:TakeDamage(humanoid.MaxHealth * 1.2 * (1 - distance / radius))
			end
		end
	end
end)

-- Makes every part of `model` move as one free body around `primary`.
local function freeBody(model: Model, primary: BasePart)
	for _, d in model:GetDescendants() do
		if
			d:IsA("LinearVelocity")
			or d:IsA("AlignOrientation")
			or d:IsA("AngularVelocity")
			or d:IsA("AlignPosition")
			or d:IsA("VectorForce")
			or d:IsA("BodyVelocity")
			or d:IsA("BodyGyro")
		then
			d:Destroy()
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			-- Parts that aren't joined to anything (props made of loose meshes) get
			-- welded to the primary so the whole thing tumbles together.
			if part ~= primary and #part:GetJoints() == 0 then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = primary
				weld.Part1 = part
				weld.Parent = part
			end
			part.Anchored = false
		end
	end
	primary.CustomPhysicalProperties = WRECK_PHYSICS
	pcall(primary.SetNetworkOwner, primary, nil)
end

Contract.Implement("WreckCar", function(model: Model, impact: Vector3)
	if model:GetAttribute(Contract.Attributes.Wrecked) or not model:IsDescendantOf(workspace) then
		return
	end
	if CollectionService:HasTag(model, Contract.Tags.PlayerCar) then
		return -- player cars wreck on their own client (CarController)
	end
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not primary then
		return
	end
	local base = modelVelocity(model, primary)
	model:SetAttribute(Contract.Attributes.Wrecked, true)
	freeBody(model, primary)

	local relative = impact - base
	local mph = Units.StudsPerSecondToMph(relative.Magnitude)
	-- Thrown along with the hit, lifted and rolled when it was very fast.
	local lift = if mph > 90 then math.min((mph - 90) * 0.18, 26) else 0
	local push = if model:GetExtentsSize().Z > HEAVY_LENGTH then HEAVY_PUSH else PUSH
	primary.AssemblyLinearVelocity = base + relative * push + Vector3.new(0, lift, 0)
	local spin = math.min(relative.Magnitude * 0.045, 7)
	local roll = if mph > 110 then math.min((mph - 110) * 0.07, 9) else random:NextNumber(-0.4, 0.4)
	local localSpin = Vector3.new(
		random:NextNumber(-0.6, 0.6) * (if mph > 110 then 2 else 0.5),
		random:NextNumber(-1, 1) * spin,
		(if random:NextNumber() < 0.5 then -1 else 1) * roll
	)
	primary.AssemblyAngularVelocity = primary.CFrame:VectorToWorldSpace(localSpin)
	addEffects(primary, mph)
	if mph > 45 then
		spawnDebris(primary.Position, primary.AssemblyLinearVelocity, bodyColor(model), math.floor(mph / 12))
	end
	Debris:AddItem(model, WRECK_LIFETIME)
	-- Hard-hit traffic catches fire and blows up a few seconds later (police wrecks are
	-- exploded by Abdur's police code).
	if
		not CollectionService:HasTag(model, "PoliceCar")
		and (mph > IGNITE_MPH or (mph > 40 and random:NextNumber() < 0.25))
	then
		ignite(model, random:NextNumber(FUSE_MIN, FUSE_MAX))
	end
end)

Contract.Implement("BlowTyres", function(player: Player)
	local car = Contract.GetPlayerCar(player)
	if car and not car:GetAttribute(Contract.Attributes.TyresBlown) then
		car:SetAttribute(Contract.Attributes.TyresBlown, workspace:GetServerTimeNow())
	end
end)

-- Player vs player crashes (Abdur 2026-11-26) ---------------------------------------
-- Two players' cars hitting each other damage BOTH, scaled by how fast they closed. The
-- server finds the contacts itself from where the cars are (no client report is trusted,
-- so nobody can claim a hit on someone else), once per pair per PVP_COOLDOWN.
--   Damage: Server/CarDamage through ServerStorage.NafisAddDamage (armour, scuffs, cracked
--   glass, mirrors snapping off, broken lights, smoke).
--   Effects: sparks and debris at the contact for everyone; each driver gets
--   Nafis_PvpCrash(shove, spin, mph) for the knock, spin-out and camera shake
--   (Client/CarController, Client/CameraShake).
-- Never inside a safe zone.

local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local SafeZones = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("SafeZones"))

local PVP_MIN_MPH = 10 -- closing speed below this is a nudge
local PVP_COOLDOWN = 1.2 -- seconds before the same two cars can hurt each other again
local PVP_DAMAGE_PER_MPH = 1 / 230 -- 115 mph closing = half a car's health (before armour)
local PVP_MAX_DAMAGE = 0.65
local PVP_SHOVE = 0.45 -- share of the closing speed each car is knocked back with
local PVP_MARGIN = 1.2 -- studs of slack on the box test (cars bounce apart within a frame)
-- studs/s; anything faster is a teleport, not driving. From the fastest car in the roster with
-- room for tuning and nitro (+22 %): a flat 420 threw out real crashes by tuned hypercars
-- (the Chyron does ~417 stock). Teleports (respawn, loop) are thousands of studs/s.
local MAX_PLAUSIBLE_SPEED = (function(): number
	local CarConfigForCap = require(game:GetService("ReplicatedStorage").Nafis.CarConfig)
	local topMph = 0
	for _, vehicle in CarConfigForCap.Vehicles do
		topMph = math.max(topMph, tonumber((vehicle :: any).MaxSpeedMph) or 0)
	end
	return math.max(420, Contract.Units.MphToStudsPerSecond(topMph) * 1.8)
end)()
local HISTORY = 0.4 -- seconds of positions kept per car

local pvpRemote = Instance.new("RemoteEvent")
pvpRemote.Name = "Nafis_PvpCrash" -- (shove: Vector3, spin: number, mph: number) to a driver
pvpRemote.Parent = remotes

type Sample = { t: number, position: Vector3 }
local history: { [Model]: { Sample } } = {}
local pairCooldown: { [string]: number } = {}

-- Velocity from where the server saw the car ~0.05..0.2 s ago (before the bounce), capped.
local function velocityBefore(samples: { Sample }, now: number): Vector3
	local late, early = nil, nil
	for i = #samples, 1, -1 do
		local sample = samples[i]
		if not late and now - sample.t >= 0.04 then
			late = sample
		end
		if now - sample.t >= 0.18 then
			early = sample
			break
		end
	end
	early = early or samples[1]
	if not late or not early or late.t - early.t < 0.02 then
		return Vector3.zero
	end
	local velocity = (late.position - early.position) / (late.t - early.t)
	if velocity.Magnitude > MAX_PLAUSIBLE_SPEED then
		return Vector3.zero -- teleported (respawn, loop, exploit): no crash from it
	end
	return velocity
end

-- What a car is hit on: its collision box (longer than the chassis on some cars).
local function boxOf(car: Model, body: BasePart): BasePart
	local hitbox = car:FindFirstChild("Hitbox")
	return if hitbox and hitbox:IsA("BasePart") then hitbox else body
end

-- Flat oriented-box overlap of two cars' collision boxes (plus a little slack), and level enough.
local function touching(a: BasePart, b: BasePart): boolean
	local offset = b.Position - a.Position
	if math.abs(offset.Y) > (a.Size.Y + b.Size.Y) / 2 + 2 then
		return false
	end
	local axes = { a.CFrame.RightVector, a.CFrame.LookVector, b.CFrame.RightVector, b.CFrame.LookVector }
	for _, axis in axes do
		axis = Vector3.new(axis.X, 0, axis.Z)
		if axis.Magnitude < 0.1 then
			continue
		end
		axis = axis.Unit
		local function radius(part: BasePart): number
			return math.abs(part.CFrame.RightVector:Dot(axis)) * part.Size.X / 2
				+ math.abs(part.CFrame.LookVector:Dot(axis)) * part.Size.Z / 2
		end
		if math.abs(offset:Dot(axis)) > radius(a) + radius(b) + PVP_MARGIN then
			return false
		end
	end
	return true
end

-- Yaw kick from a push at `contact` along `push` on `body` (radians/s, signed): a hit near a
-- corner spins the car, a square hit through the middle barely turns it.
local function spinFrom(body: BasePart, contact: Vector3, push: Vector3, mph: number): number
	local arm = (contact - body.Position) * Vector3.new(1, 0, 1)
	if arm.Magnitude < 0.5 or push.Magnitude < 0.01 then
		return 0
	end
	local twist = arm.Unit:Cross(push.Unit).Y -- -1..1
	return math.clamp(twist * mph / 22, -4.5, 4.5)
end

local function sparksAt(position: Vector3, mph: number)
	local holder = Instance.new("Part")
	holder.Name = "PvpSparks"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.Position = position
	holder.Parent = workspace
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 120, 30))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.4, 0)
	sparks.Lifetime = NumberRange.new(0.25, 0.7)
	sparks.Speed = NumberRange.new(25, 55)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -70, 0)
	sparks.Rate = 0
	sparks.Parent = holder
	sparks:Emit(math.clamp(math.floor(mph * 1.2), 25, 160))
	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 190, 110)
	flash.Brightness = 6
	flash.Range = 18
	flash.Parent = holder
	Debris:AddItem(flash, 0.12)
	Debris:AddItem(holder, 1.5)
end

local function ownerOf(car: Model): Player?
	local userId = car:GetAttribute(Contract.Attributes.OwnerUserId)
	return if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
end

-- Studio play-tests only: a car with attribute DevPvpDummy stands in for a second player (its
-- damage goes straight onto its Damage attribute), since a 2-player test can't be scripted.
local function isDummy(car: Model): boolean
	return RunService:IsStudio() and car:GetAttribute("DevPvpDummy") == true
end

local function hurt(player: Player?, car: Model, damage: number, contact: Vector3, push: Vector3, mph: number)
	local addDamage = ServerStorage:FindFirstChild("NafisAddDamage")
	if player and addDamage and addDamage:IsA("BindableEvent") then
		-- Where on this car it was hit, for the dent (Server/CarDamage).
		local body = car.PrimaryPart
		local size = car:GetExtentsSize()
		local point, into = nil, nil
		if body then
			into = body.CFrame:VectorToObjectSpace(push)
			local at = body.CFrame:PointToObjectSpace(contact)
			if math.abs(into.X) * size.Z > math.abs(into.Z) * size.X then
				at = Vector3.new(-math.sign(into.X) * size.X / 2, 1, at.Z)
			else
				at = Vector3.new(at.X, 1, -math.sign(into.Z) * size.Z / 2)
			end
			point = at
		end
		addDamage:Fire(player, damage, point, into, mph)
	elseif not player then
		car:SetAttribute("Damage", math.clamp((tonumber(car:GetAttribute("Damage")) or 0) + damage, 0, 1))
	end
end

local function pvpCrash(carA: Model, bodyA: BasePart, carB: Model, bodyB: BasePart, now: number)
	local playerA, playerB = ownerOf(carA), ownerOf(carB)
	if (not playerA and not isDummy(carA)) or (not playerB and not isDummy(carB)) or playerA == playerB then
		return
	end
	local idA = if playerA then tostring(playerA.UserId) else carA:GetFullName()
	local idB = if playerB then tostring(playerB.UserId) else carB:GetFullName()
	local key = if idA < idB then `{idA}:{idB}` else `{idB}:{idA}`
	if now < (pairCooldown[key] or 0) then
		return
	end
	local velocityA = velocityBefore(history[carA] or {}, now)
	local velocityB = velocityBefore(history[carB] or {}, now)
	local between = (bodyB.Position - bodyA.Position) * Vector3.new(1, 0, 1)
	if between.Magnitude < 0.1 then
		return
	end
	local normal = between.Unit -- A -> B
	local closing = (velocityA - velocityB):Dot(normal) -- > 0: driving into each other
	local mph = Units.StudsPerSecondToMph(closing)
	if mph < PVP_MIN_MPH then
		return
	end
	local contact = (bodyA.Position + bodyB.Position) / 2
	if SafeZones.IsSafe(bodyA.Position) or SafeZones.IsSafe(bodyB.Position) or SafeZones.IsSafe(contact) then
		return
	end
	pairCooldown[key] = now + PVP_COOLDOWN

	local damage = math.min(mph * PVP_DAMAGE_PER_MPH, PVP_MAX_DAMAGE)
	hurt(playerA, carA, damage, contact, -normal, mph)
	hurt(playerB, carB, damage, contact, normal, mph)

	sparksAt(contact + Vector3.new(0, 1.5, 0), mph)
	if mph > 30 then
		local average = (velocityA + velocityB) / 2
		spawnDebris(contact, average, bodyColor(carA), math.floor(mph / 18))
		spawnDebris(contact, average, bodyColor(carB), math.floor(mph / 18))
	end
	-- Two players meeting hard go up in a big one (looks only: the damage is above).
	local size = BlastMath.Players(mph)
	if size then
		local explosion = Instance.new("Explosion")
		explosion.Position = contact
		explosion.BlastRadius = 0
		explosion.BlastPressure = 0
		explosion.DestroyJointRadiusPercent = 0
		explosion.ExplosionType = Enum.ExplosionType.NoCraters
		explosion:SetAttribute(BlastMath.Attribute, size)
		explosion.Parent = workspace
	end

	-- Each car is knocked away from the other and twisted by where it was struck.
	local shoveA = -normal * closing * PVP_SHOVE
	local shoveB = normal * closing * PVP_SHOVE
	if playerA then
		pvpRemote:FireClient(playerA, shoveA, spinFrom(bodyA, contact, -normal, mph), mph)
	elseif not bodyA.Anchored then
		bodyA.AssemblyLinearVelocity += shoveA
	end
	if playerB then
		pvpRemote:FireClient(playerB, shoveB, spinFrom(bodyB, contact, normal, mph), mph)
	elseif not bodyB.Anchored then
		bodyB.AssemblyLinearVelocity += shoveB
	end
	if RunService:IsStudio() then
		print(string.format("[PvpCrash] %s x %s at %.0f mph closing: %.2f damage each", idA, idB, mph, damage))
	end
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local cars: { Model } = {}
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		local body = car:IsA("Model") and car.PrimaryPart
		if body and car:IsDescendantOf(workspace) then
			local samples = history[car]
			if not samples then
				samples = {}
				history[car] = samples
			end
			table.insert(samples, { t = now, position = body.Position })
			while samples[1] and now - samples[1].t > HISTORY do
				table.remove(samples, 1)
			end
			table.insert(cars, car)
		end
	end
	for car in history do
		if not car:IsDescendantOf(workspace) then
			history[car] = nil
		end
	end
	for i = 1, #cars - 1 do
		local carA = cars[i]
		local bodyA = carA.PrimaryPart :: BasePart
		for j = i + 1, #cars do
			local carB = cars[j]
			local bodyB = carB.PrimaryPart :: BasePart
			if (bodyA.Position - bodyB.Position).Magnitude < 40 and touching(boxOf(carA, bodyA), boxOf(carB, bodyB)) then
				pvpCrash(carA, bodyA, carB, bodyB, now)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	for key in pairCooldown do
		if string.find(key, tostring(player.UserId), 1, true) then
			pairCooldown[key] = nil
		end
	end
end)

-- A hard hit wrecks whatever the player ran into.
Contract.Crash:Connect(function(player: Player, hit: BasePart)
	local target = wreckableModel(hit)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not target or not body or target == car then
		return
	end
	local primary = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
	if not primary then
		return
	end
	local velocity = body.AssemblyLinearVelocity
	-- The player's car has already bounced by the time this arrives: go by how fast it came in.
	local before = velocityBefore(history[car] or {}, os.clock())
	local other = modelVelocity(target, primary)
	if (before - other).Magnitude > (velocity - other).Magnitude then
		velocity = before
	end
	local relative = (velocity - other).Magnitude
	local needed = if target:GetAttribute("Armored")
		then ARMORED_WRECK_MPH
		elseif target:GetAttribute("Tough") then TOUGH_WRECK_MPH
		else WRECK_MIN_MPH
	if Units.StudsPerSecondToMph(relative) >= needed or target.Name == "Sawhorse" then
		target:SetAttribute("BlastSource", player.UserId) -- credit if it later explodes
		Contract.WreckCar(target, velocity)
	end
end)
