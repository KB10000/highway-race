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
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Units = Contract.Units

local WRECK_LIFETIME = 14 -- seconds a wreck stays before it's removed
local WRECK_MIN_MPH = 30 -- relative impact speed that wrecks the other car
local PUSH = 0.55 -- share of the relative impact velocity passed into the wreck
local WRECK_PHYSICS = PhysicalProperties.new(0.8, 0.9, 0.15, 1, 1) -- skids, barely bounces

local random = Random.new()

local function isWreckable(model: Instance): boolean
	return CollectionService:HasTag(model, Contract.Tags.TrafficCar)
		or CollectionService:HasTag(model, "PoliceCar")
		or CollectionService:HasTag(model, Contract.Tags.PlayerCar)
		or model:GetAttribute("SpikeStrip") ~= nil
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
	Debris:AddItem(model, WRECK_LIFETIME)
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
	if Units.StudsPerSecondToMph(relative) >= WRECK_MIN_MPH or target.Name == "Sawhorse" then
		Contract.WreckCar(target, velocity)
	end
end)
