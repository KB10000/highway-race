-- Visible crash damage on player cars (server-side, so everyone sees it). Each crash
-- adds to the car's "Damage" attribute (0..1); a wreck adds a lot more. As it builds:
--   * the paint gets scuffed and darker (Body / Roof / Trim),
--   * the glass goes milky and cracked,
--   * the mirrors snap off and tumble onto the road (from 0.35),
--   * the lights break and go dark (from 0.6; Client/NightLights skips "LightsBroken" cars),
--   * the engine smokes from under the hood: light grey from 0.45, thick black from 0.8.
-- A new car (respawn, garage) is a fresh model, so it starts undamaged.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)

local CRASH_DAMAGE = 0.12
local WRECK_DAMAGE = 0.4
local MIRRORS_AT = 0.35
local SMOKE_AT = 0.45
local HEAVY_SMOKE_AT = 0.8
local LIGHTS_AT = 0.6
local SCUFF = Color3.fromRGB(45, 42, 40) -- paint is blended towards this

local PAINTED = { Body = true, Roof = true, Trim = true }

type CarState = { paint: { [BasePart]: Color3 }, glass: { [BasePart]: Color3 }, smoke: ParticleEmitter? }
local states: { [Model]: CarState } = {}

local function playerCar(player: Player): Model?
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if car:IsA("Model") and car:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId then
			return car
		end
	end
	return nil
end

-- Skin mesh parts are direct children of the car named after their Blender object.
local function skinParts(car: Model, name: string): { BasePart }
	local list = {}
	for _, child in car:GetChildren() do
		if child.Name == name and child:IsA("MeshPart") then
			table.insert(list, child)
		end
	end
	return list
end

local function stateFor(car: Model): CarState
	local state = states[car]
	if state then
		return state
	end
	state = { paint = {}, glass = {}, smoke = nil }
	for name in PAINTED do
		for _, part in skinParts(car, name) do
			state.paint[part] = part.Color
		end
	end
	for _, part in skinParts(car, "Glass") do
		state.glass[part] = part.Color
	end
	states[car] = state
	car.Destroying:Connect(function()
		states[car] = nil
	end)
	return state
end

local function engineSmoke(car: Model, state: CarState): ParticleEmitter?
	if state.smoke then
		return state.smoke
	end
	local body = car.PrimaryPart
	if not body then
		return nil
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "EngineSmoke"
	-- Over the hood: the front is -Z (LookVector), a little above the body's top.
	attachment.Position = Vector3.new(0, body.Size.Y / 2 + 0.3, -body.Size.Z * 0.32)
	attachment.Parent = body
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "EngineSmoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 5) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(1.2, 2.2)
	smoke.Speed = NumberRange.new(2, 5)
	smoke.SpreadAngle = Vector2.new(20, 20)
	smoke.Acceleration = Vector3.new(0, 4, 0)
	smoke.Drag = 1
	smoke.LightInfluence = 1
	smoke.Rate = 0
	smoke.Parent = attachment
	state.smoke = smoke
	return smoke
end

local function apply(car: Model, damage: number)
	local state = stateFor(car)
	-- Scuffed paint: up to 45% of the way to dark grey.
	for part, original in state.paint do
		if part.Parent then
			part.Color = original:Lerp(SCUFF, 0.45 * damage)
		end
	end
	-- Cracked glass: milky and less see-through.
	for part, original in state.glass do
		if part.Parent then
			part.Color = original:Lerp(Color3.fromRGB(210, 215, 220), math.clamp(damage * 1.2, 0, 0.8))
			part.Transparency = 0.2 + 0.4 * math.clamp(damage * 1.5, 0, 1)
			part.Reflectance = 0.15 * (1 - damage)
		end
	end
	-- Mirrors snap off and fall.
	if damage >= MIRRORS_AT then
		for _, mirror in skinParts(car, "Mirrors") do
			for _, joint in mirror:GetJoints() do
				joint:Destroy()
			end
			mirror.Parent = workspace
			mirror.Massless = false
			mirror.CanCollide = true
			mirror.CollisionGroup = "Default"
			mirror.AssemblyLinearVelocity += Vector3.new(math.random(-8, 8), 10, math.random(-8, 8))
			Debris:AddItem(mirror, 8)
		end
	end
	-- Broken lights.
	if damage >= LIGHTS_AT and not car:GetAttribute("LightsBroken") then
		car:SetAttribute("LightsBroken", true)
		for _, name in { "Headlights", "Taillights" } do
			for _, part in skinParts(car, name) do
				part.Material = Enum.Material.SmoothPlastic
				part.Color = part.Color:Lerp(Color3.new(0, 0, 0), 0.75)
			end
		end
	end
	-- Engine smoke.
	if damage >= SMOKE_AT then
		local smoke = engineSmoke(car, state)
		if smoke then
			local heavy = damage >= HEAVY_SMOKE_AT
			smoke.Rate = if heavy then 28 else 10
			smoke.Color = ColorSequence.new(if heavy then Color3.fromRGB(40, 40, 42) else Color3.fromRGB(170, 170, 170))
		end
	end
end

local SPAWN_GRACE = 3 -- seconds after a (re)spawn with no damage (cruisers lingering after a bust)

local function addDamage(car: Model, amount: number)
	local spawnedAt = car:GetAttribute("SpawnedAt")
	if typeof(spawnedAt) == "number" and os.clock() - spawnedAt < SPAWN_GRACE then
		return
	end
	-- Armour (the car's own + Garage upgrades) cuts every hit.
	amount *= CarConfig.DamageTaken(car:GetAttribute("VehicleId"), CarConfig.ReadUpgrades(car).Armor)
	local damage = math.clamp((tonumber(car:GetAttribute("Damage")) or 0) + amount, 0, 1)
	car:SetAttribute("Damage", damage)
	apply(car, damage)
end

-- Another player's car: Server/CrashPhysics damages both cars itself, scaled by the closing
-- speed it measured (Abdur 2026-11-26), so the client's own report adds nothing here.
local function isOtherPlayersCar(hit: Instance?, own: Model): boolean
	local node = if typeof(hit) == "Instance" then hit.Parent else nil
	while node and node ~= workspace do
		if node ~= own and CollectionService:HasTag(node, Contract.Tags.PlayerCar) then
			return true
		end
		node = node.Parent
	end
	return false
end

Contract.Crash:Connect(function(player: Player, hit: Instance?)
	local car = playerCar(player)
	if car and not isOtherPlayersCar(hit, car) then
		addDamage(car, CRASH_DAMAGE)
	end
end)

-- Abdur's weapons (Server/Lethal: officers' guns, tank shells, UFO lasers) add damage
-- through here so the armour and visuals apply: Fire(player, amount).
local weaponDamage = Instance.new("BindableEvent")
weaponDamage.Name = "NafisAddDamage"
weaponDamage.Event:Connect(function(player: Player, amount: number)
	local car = playerCar(player)
	if car and typeof(amount) == "number" and amount > 0 then
		addDamage(car, amount)
	end
end)
weaponDamage.Parent = game:GetService("ServerStorage")

-- Side-swipe scrapes (Server/PlayerCars): a quarter of a crash's damage.
task.spawn(function()
	local scrape = game:GetService("ServerStorage"):WaitForChild("NafisScrapeDamage", 30)
	if scrape and scrape:IsA("BindableEvent") then
		scrape.Event:Connect(function(player: Player)
			local car = playerCar(player)
			if car then
				addDamage(car, CRASH_DAMAGE * 0.25)
			end
		end)
	end
end)

-- A wreck hurts a lot more (the Wrecked attribute is set even inside the crash cooldown).
local watched: { [Model]: boolean } = {}
local function watch(car: Instance)
	if not car:IsA("Model") or watched[car] then
		return
	end
	watched[car] = true
	car:GetAttributeChangedSignal(Contract.Attributes.Wrecked):Connect(function()
		if car:GetAttribute(Contract.Attributes.Wrecked) then
			addDamage(car, WRECK_DAMAGE)
		end
	end)
	car.Destroying:Connect(function()
		watched[car] = nil
	end)
end
for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
	watch(car)
end
CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(watch)

Players.PlayerRemoving:Connect(function(player)
	local car = playerCar(player)
	if car then
		states[car] = nil
	end
end)
