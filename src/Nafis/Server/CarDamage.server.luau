-- Visible crash damage on player cars (server-side, so everyone sees it). Each crash
-- adds to the car's "Damage" attribute (0..1); a wreck adds a lot more. As it builds:
--   * the paint gets scuffed and darker (Body / Roof / Trim),
--   * the glass goes milky and cracked,
--   * the mirrors snap off and tumble onto the road (from 0.35),
--   * the lights break and go dark (from 0.6; Client/NightLights skips "LightsBroken" cars),
--   * the engine smokes from under the hood: light grey from 0.45, thick black from 0.8.
-- Hits also leave dents (car attribute "Dents", Shared/CrashMath; Client/CarDents bends the panels).
-- Damage stays with the car (Abdur 2026-12-22): a fresh model of the same car (called back,
-- busted, swapped in the garage, next session) comes back just as damaged. Only dying in it or
-- paying for a repair at a tune shop (Server/CarRepair -> ServerStorage.NafisRepairCar) fixes it.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Rigs = require(ReplicatedStorage.Nafis.Rigs)

local CrashMath = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("CrashMath"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

local CRASH_DAMAGE = 0.12 -- when the speed of the hit isn't known (else CrashMath.Damage)
local WRECK_DAMAGE = 0.3 -- on top of the hit itself
local DENT_MIN_MPH = 12
local MIRRORS_AT = 0.35
local SMOKE_AT = 0.45
local HEAVY_SMOKE_AT = 0.8
local LIGHTS_AT = 0.6
local SCUFF = Color3.fromRGB(45, 42, 40) -- paint is blended towards this

local PAINTED = { Body = true, Roof = true, Trim = true }

type Glass = { color: Color3, transparency: number, reflectance: number }
type CarState = {
	paint: { [BasePart]: Color3 }, -- the undamaged colour
	shown: { [BasePart]: Color3 }, -- the scuffed colour we last put on
	glass: { [BasePart]: Glass },
	mirrors: { { copy: BasePart, offset: CFrame } }, -- snapped off
	lights: { [BasePart]: { color: Color3, material: Enum.Material } }, -- broken
	smoke: ParticleEmitter?,
}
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
	state = { paint = {}, shown = {}, glass = {}, mirrors = {}, lights = {}, smoke = nil }
	for name in PAINTED do
		for _, part in skinParts(car, name) do
			state.paint[part] = part.Color
		end
	end
	for _, part in skinParts(car, "Glass") do
		state.glass[part] = { color = part.Color, transparency = part.Transparency, reflectance = part.Reflectance }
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

-- `quiet`: a car that comes back already damaged (its mirrors are simply gone).
local function apply(car: Model, damage: number, quiet: boolean?)
	local state = stateFor(car)
	-- Scuffed paint: up to 45% of the way to dark grey.
	for part, original in state.paint do
		if part.Parent then
			-- Repainted since the last hit: that is the car's colour now.
			local last = state.shown[part]
			if last and part.Color ~= last then
				original = part.Color
				state.paint[part] = original
			end
			part.Color = original:Lerp(SCUFF, 0.45 * damage)
			state.shown[part] = part.Color
		end
	end
	-- Cracked glass: milky and less see-through.
	for part, original in state.glass do
		if part.Parent then
			part.Color = original.color:Lerp(Color3.fromRGB(210, 215, 220), math.clamp(damage * 1.2, 0, 0.8))
			part.Transparency = original.transparency + 0.4 * math.clamp(damage * 1.5, 0, 1) * (1 - original.transparency)
			part.Reflectance = original.reflectance * (1 - damage)
		end
	end
	-- Mirrors snap off and fall.
	if damage >= MIRRORS_AT then
		-- A rigged car has a housing, a glass and a lamp on each side: the housing is what flies.
		local loose, gone = skinParts(car, "Mirrors"), {}
		local rig = Rigs.Get(car)
		for _, set in rig and rig.MirrorParts or {} do
			for i, name in set do
				for _, part in skinParts(car, name) do
					table.insert(loose, part)
					gone[part] = i > 1
				end
			end
		end
		for _, mirror in loose do
			local body = car.PrimaryPart
			if body then
				local copy = mirror:Clone()
				for _, child in copy:GetDescendants() do
					if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
						child:Destroy()
					end
				end
				table.insert(state.mirrors, { copy = copy, offset = body.CFrame:ToObjectSpace(mirror.CFrame) })
			end
			if quiet or gone[mirror] then
				mirror:Destroy()
				continue
			end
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
				state.lights[part] = { color = part.Color, material = part.Material }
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

-- What each player's cars have been through: saved with the player (PlayerData "CarWear"), by car.
type Wear = { damage: number, dents: string? }
local forgotten: { [Model]: boolean } = {} -- the driver died in it: nothing more is remembered
local saving: { [Player]: boolean } = {}

local function wearOf(player: Player): { [string]: Wear }?
	local data: any = PlayerData.Get(player)
	if not data then
		return nil
	end
	if type(data.CarWear) ~= "table" then
		data.CarWear = {}
	end
	return data.CarWear
end

local function markSave(player: Player)
	if saving[player] then
		return
	end
	saving[player] = true
	task.delay(15, function()
		saving[player] = nil
		if player.Parent then
			PlayerData.Update(player, function() end)
		end
	end)
end

local function remember(car: Model)
	local owner = Contract.GetCarOwner(car)
	local id = car:GetAttribute("VehicleId")
	local wear = owner and wearOf(owner)
	if not owner or not wear or typeof(id) ~= "string" or car:GetAttribute("Loaner") or forgotten[car] or car:GetAttribute("WearReady") ~= true then
		return
	end
	local damage = tonumber(car:GetAttribute("Damage")) or 0
	local dents = car:GetAttribute("Dents")
	wear[id] = if damage > 0.005 or dents
		then { damage = math.floor(damage * 1000 + 0.5) / 1000, dents = dents }
		else nil
	markSave(owner)
end

local function dent(car: Model, point: any, into: any, mph: number)
	local body = car.PrimaryPart
	if not body or typeof(point) ~= "Vector3" or typeof(into) ~= "Vector3" or mph < DENT_MIN_MPH then
		return
	end
	-- From the client: keep it on the car, and drop anything that isn't a number.
	if point ~= point or into ~= into or (into * Vector3.new(1, 0, 1)).Magnitude < 0.1 or into.Magnitude > 10 then
		return
	end
	local n = (into * Vector3.new(1, 0, 1)).Unit
	local dents = CrashMath.Decode(car:GetAttribute("Dents"))
	CrashMath.AddDent(dents, {
		x = math.clamp(point.X, -6, 6),
		y = math.clamp(point.Y, -4, 6),
		z = math.clamp(point.Z, -14, 14),
		nx = n.X,
		nz = n.Z,
		depth = CrashMath.DentDepth(mph) * CarConfig.DamageTaken(car:GetAttribute("VehicleId"), CarConfig.ReadUpgrades(car).Armor),
	})
	car:SetAttribute("Dents", CrashMath.Encode(dents))
end

-- Good as new: paint, glass, mirrors, lights, smoke, dents (paid for in Server/CarRepair).
local function repairCar(car: Model): boolean
	local body = car.PrimaryPart
	if not body then
		return false
	end
	local state = stateFor(car)
	for part, original in state.paint do
		if part.Parent and (state.shown[part] == nil or part.Color == state.shown[part]) then
			part.Color = original
		end
	end
	table.clear(state.shown)
	for part, original in state.glass do
		if part.Parent then
			part.Color, part.Transparency, part.Reflectance = original.color, original.transparency, original.reflectance
		end
	end
	for _, mirror in state.mirrors do
		mirror.copy.CFrame = body.CFrame * mirror.offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = mirror.copy
		weld.Parent = mirror.copy
		mirror.copy.Parent = car
	end
	table.clear(state.mirrors)
	for part, original in state.lights do
		if part.Parent then
			part.Color, part.Material = original.color, original.material
		end
	end
	table.clear(state.lights)
	car:SetAttribute("LightsBroken", nil)
	if state.smoke then
		state.smoke.Rate = 0
	end
	car:SetAttribute("Dents", nil)
	car:SetAttribute("Damage", 0)
	return true
end

local repairFunction = Instance.new("BindableFunction")
repairFunction.Name = "NafisRepairCar"
repairFunction.OnInvoke = repairCar
repairFunction.Parent = game:GetService("ServerStorage")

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

-- `impact` (Server/PlayerCars) = { mph, point, into }: how hard, and where on the car.
Contract.Crash:Connect(function(player: Player, hit: Instance?, impact: any)
	local car = playerCar(player)
	if car and not isOtherPlayersCar(hit, car) then
		local mph = if impact then impact.mph else nil
		addDamage(car, if mph then CrashMath.Damage(mph) else CRASH_DAMAGE)
		if mph then
			dent(car, impact.point, impact.into, mph)
		end
	end
end)

-- Abdur's weapons (Server/Lethal: officers' guns, tank shells, UFO lasers) add damage
-- through here so the armour and visuals apply: Fire(player, amount).
local weaponDamage = Instance.new("BindableEvent")
weaponDamage.Name = "NafisAddDamage"
weaponDamage.Event:Connect(function(player: Player, amount: number, point: any, into: any, mph: any)
	local car = playerCar(player)
	if car and typeof(amount) == "number" and amount > 0 then
		addDamage(car, amount)
		if typeof(mph) == "number" then
			dent(car, point, into, mph) -- another player's car (Server/CrashPhysics)
		end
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
	car:GetAttributeChangedSignal("Damage"):Connect(function()
		remember(car)
	end)
	car:GetAttributeChangedSignal("Dents"):Connect(function()
		remember(car)
	end)
	-- Back in a car that was damaged before: it still is.
	task.defer(function()
		local owner = Contract.GetCarOwner(car)
		local wear = owner and wearOf(owner)
		local id = car:GetAttribute("VehicleId")
		local old = wear and not car:GetAttribute("Loaner") and typeof(id) == "string" and wear[id]
		if type(old) == "table" and car.Parent then
			local damage = math.clamp(tonumber(old.damage) or 0, 0, 1)
			car:SetAttribute("Dents", if type(old.dents) == "string" then old.dents else nil)
			car:SetAttribute("Damage", damage)
			apply(car, damage, true)
		end
		car:SetAttribute("WearReady", true)
	end)
	car.Destroying:Connect(function()
		watched[car] = nil
		forgotten[car] = nil
	end)
end

-- Dying in the car is the one free way to a clean one.
local DIED_WITH_CAR = 3 -- seconds since they last sat in it
local lastSeated: { [Player]: { car: Model, at: number } } = {}
task.spawn(function()
	while true do
		task.wait(0.25)
		for _, player in Players:GetPlayers() do
			local car = playerCar(player)
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local seat = humanoid and humanoid.Health > 0 and humanoid.SeatPart
			if car and seat and seat:IsDescendantOf(car) then
				lastSeated[player] = { car = car, at = os.clock() }
			end
		end
	end
end)
local function watchDeaths(player: Player)
	local function onCharacter(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				local seated = lastSeated[player]
				if not seated or os.clock() - seated.at > DIED_WITH_CAR then
					return -- died on foot: the car stays as it was
				end
				local id = seated.car:GetAttribute("VehicleId")
				local wear = wearOf(player)
				if wear and typeof(id) == "string" then
					if seated.car.Parent then
						forgotten[seated.car] = true
					end
					wear[id] = nil
					markSave(player)
				end
			end)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end
Players.PlayerAdded:Connect(watchDeaths)
for _, player in Players:GetPlayers() do
	task.spawn(watchDeaths, player)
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
	lastSeated[player] = nil
	saving[player] = nil
end)
