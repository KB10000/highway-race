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

local WRECK_LIFETIME = 14 -- seconds a wreck stays before it's removed
local WRECK_MIN_MPH = 30 -- relative impact speed that wrecks the other car
-- Abdur: models with attribute Armored (army trucks) ignore blasts (shoved only) and
-- only wreck when the player rams them this hard.
local ARMORED_WRECK_MPH = 110
-- Abdur: "Tough" police cruisers (above 3 stars) need a proper ram to wreck, and a blast only
-- wrecks them close to its centre (falloff from 1 at the centre); further out they're shoved.
local TOUGH_WRECK_MPH = 70
local TOUGH_BLAST_FALLOFF = 0.6
local PUSH = 0.55 -- share of the relative impact velocity passed into the wreck
local WRECK_PHYSICS = PhysicalProperties.new(0.8, 0.9, 0.15, 1, 1) -- skids, barely bounces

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
local CAR_BLAST_RADIUS = 24
local CAR_BLAST_POWER = 75000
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
		fire.Size = 6
		fire.Heat = 12
		fire.Parent = primary
	end
	task.delay(fuse, function()
		if model:IsDescendantOf(workspace) and not model:GetAttribute("Exploded") then
			local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
			if part then
				Contract.Explode(part.Position, CAR_BLAST_RADIUS, CAR_BLAST_POWER, sourceOf(model))
			end
		end
	end)
end

sourceOf = function(model: Model): Player?
	local userId = model:GetAttribute("BlastSource")
	return if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
end

local function blastEffects(position: Vector3, radius: number)
	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.BlastRadius = radius * 0.6
	explosion.BlastPressure = 0 -- the shove below is ours
	explosion.DestroyJointRadiusPercent = 0
	explosion.ExplosionType = Enum.ExplosionType.NoCraters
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

local function blowUp(model: Model, source: Player?)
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
		fire.Size = 10
		fire.Heat = 20
	end
	spawnDebris(primary.Position, Vector3.zero, bodyColor(model), 14)
	Contract.CarExploded:Fire(model, source)
end

Contract.Implement("Explode", function(position: Vector3, radius: number, power: number, source: Player?)
	blastEffects(position, radius)
	local own = carAt(position)
	if own then
		blowUp(own, source or sourceOf(own))
	end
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
				(model:GetAttribute("Armored") or (model:GetAttribute("Tough") and falloff < TOUGH_BLAST_FALLOFF))
				and not model:GetAttribute(Contract.Attributes.Wrecked)
			then
				if not primary.Anchored then
					primary.AssemblyLinearVelocity += shove * 0.3 -- rocked, not wrecked
				end
			elseif not model:GetAttribute(Contract.Attributes.Wrecked) then
				if source then
					model:SetAttribute("BlastSource", source.UserId)
				end
				local base = modelVelocity(model, primary)
				Contract.WreckCar(model, base + shove / PUSH)
				if falloff > 0.45 and not CollectionService:HasTag(model, "PoliceCar") then
					ignite(model, random:NextNumber(CHAIN_FUSE_MIN, CHAIN_FUSE_MAX), source)
				end
			elseif not model:GetAttribute("Exploded") then
				if not primary.Anchored then
					primary.AssemblyLinearVelocity += shove * 0.7
				end
				if falloff > 0.45 and not CollectionService:HasTag(model, "PoliceCar") then
					ignite(model, random:NextNumber(CHAIN_FUSE_MIN, CHAIN_FUSE_MAX), source)
				end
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
	primary.AssemblyLinearVelocity = base + relative * PUSH + Vector3.new(0, lift, 0)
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
	local relative = (velocity - modelVelocity(target, primary)).Magnitude
	local needed = if target:GetAttribute("Armored")
		then ARMORED_WRECK_MPH
		elseif target:GetAttribute("Tough") then TOUGH_WRECK_MPH
		else WRECK_MIN_MPH
	if Units.StudsPerSecondToMph(relative) >= needed or target.Name == "Sawhorse" then
		target:SetAttribute("BlastSource", player.UserId) -- credit if it later explodes
		Contract.WreckCar(target, velocity)
	end
end)
