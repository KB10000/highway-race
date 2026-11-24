--!strict
-- Calamity car abilities (play-test 2026-11-15). A Calamity car carries the attribute
-- Perk = "Teleport" | "Flight" | "Terrorizer" | "Laser" | "Phase" (Nafis's CarConfig /
-- PlayerCars set it at spawn). The ABILITY key (Client/Abilities) asks for it here; the
-- server checks the car really has that perk and the cooldown, then:
--   Teleport    the client jumps its own car ahead (it owns the physics); here: the flash
--               at both ends for everyone.
--   Flight      the client lifts its car; here: a jet trail for everyone + cooldown.
--   Laser       a beam straight ahead; the first traffic / police car on it is blown away.
--   Phase       the car goes ghostly and passes through cars, cops, barriers and
--               roadblocks for a few seconds (its parts move to a collision group that
--               only touches the ground; touch events off so nothing counts as a crash).
--   Terrorizer  passive: Server/NitroDemolition flattens everything it drives into.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)
local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local NitroDemolition = require(script.Parent.NitroDemolition)
local PoliceNpcs = require(script.Parent.PoliceNpcs)

local AbilityConfig = Config.Abilities
local PHASE_GROUP = "AbdurPhase"
local COLORS = {
	Teleport = Color3.fromRGB(170, 80, 255),
	Flight = Color3.fromRGB(80, 200, 255),
	Laser = Color3.fromRGB(255, 30, 60),
	Phase = Color3.fromRGB(120, 255, 220),
}

local Abilities = {}

local lastUsed: { [Player]: { [string]: number } } = {}
local laserParams = RaycastParams.new()
laserParams.FilterType = Enum.RaycastFilterType.Include

local function folder(): Folder
	local abdur = workspace:FindFirstChild("Abdur") or Instance.new("Folder")
	abdur.Name = "Abdur"
	abdur.Parent = workspace
	local fx = abdur:FindFirstChild("AbilityFX")
	if not fx then
		fx = Instance.new("Folder")
		fx.Name = "AbilityFX"
		fx.Parent = abdur
	end
	return fx :: Folder
end

local function setupPhaseGroup()
	-- Register the shared car groups first (no-op if already done), so the phase group
	-- is made non-collidable with them whatever order the scripts start in.
	CollisionGroups.Setup()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(PHASE_GROUP)
	end)
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		if group.name ~= PHASE_GROUP then
			pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, PHASE_GROUP, group.name, false)
		end
	end
	pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, PHASE_GROUP, PHASE_GROUP, false)
end

-- A neon flash ball that swells and fades (teleport ends, laser hits).
local function flash(position: Vector3, color: Color3, size: number)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.Material = Enum.Material.Neon
	ball.Color = color
	ball.Size = Vector3.one * size * 0.3
	ball.Position = position
	ball.Parent = folder()
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = size * 2
	light.Brightness = 4
	light.Parent = ball
	game:GetService("TweenService")
		:Create(ball, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Size = Vector3.one * size, Transparency = 1 })
		:Play()
	task.delay(0.5, function()
		ball:Destroy()
	end)
end

local function beam(from: Vector3, to: Vector3, color: Color3, width: number, life: number)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = Vector3.new(width, width, length)
	part.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	part.Parent = folder()
	game:GetService("TweenService")
		:Create(part, TweenInfo.new(life), { Transparency = 1, Size = Vector3.new(width * 0.2, width * 0.2, length) })
		:Play()
	task.delay(life + 0.05, function()
		part:Destroy()
	end)
end

local function fireLaser(player: Player, car: Model, body: BasePart)
	local include: { Instance } = {}
	for _, tag in { Contract.Tags.TrafficCar, Names.Tags.PoliceCar } do
		for _, model in CollectionService:GetTagged(tag) do
			table.insert(include, model)
		end
	end
	local _, size = car:GetBoundingBox()
	local origin = body.Position + body.CFrame.LookVector * (math.max(size.X, size.Z) / 2 + 1) + Vector3.new(0, 1, 0)
	-- The Prism model has a roof barrel (part LaserMuzzle): fire from its tip.
	local muzzle = car:FindFirstChild("LaserMuzzle", true)
	if muzzle and muzzle:IsA("BasePart") then
		origin = muzzle.Position
			+ body.CFrame.LookVector * (math.max(muzzle.Size.X, muzzle.Size.Y, muzzle.Size.Z) / 2 + 0.3)
	end
	local direction = body.CFrame.LookVector * AbilityConfig.Laser.Range
	laserParams.FilterDescendantsInstances = include
	local hit = if #include > 0 then workspace:Raycast(origin, direction, laserParams) else nil
	local finish = if hit then hit.Position else origin + direction
	-- An officer on foot in the beam's path is blasted away first (Server/PoliceNpcs).
	local officerAt = PoliceNpcs.ShootRay(player, origin, finish, 90)
	if officerAt then
		finish = officerAt
		hit = nil
		flash(finish, COLORS.Laser, 8)
	end
	beam(origin, finish, COLORS.Laser, 0.9, 0.25)
	beam(origin, finish, Color3.new(1, 1, 1), 0.3, 0.2)
	if hit then
		local node: Instance? = hit.Instance
		while node and node ~= workspace do
			if
				node:IsA("Model")
				and (
					CollectionService:HasTag(node, Contract.Tags.TrafficCar)
					or CollectionService:HasTag(node, Names.Tags.PoliceCar)
				)
			then
				NitroDemolition.Demolish(player, body, node)
				break
			end
			node = node.Parent
		end
		flash(finish, COLORS.Laser, 12)
	end
end

local function phase(car: Model)
	local saved: { [BasePart]: { group: string, touch: boolean, transparency: number } } = {}
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") then
			saved[part] = { group = part.CollisionGroup, touch = part.CanTouch, transparency = part.Transparency }
			part.CanTouch = false
			-- The physics chassis keeps the road; every visible part stops touching things.
			if part.CollisionGroup ~= "CarChassis" then
				part.CollisionGroup = PHASE_GROUP
			end
			if part.Transparency < 1 then
				part.Transparency = math.max(part.Transparency, 0.55)
			end
		end
	end
	car:SetAttribute("AbdurPhasing", true)
	task.delay(AbilityConfig.Phase.Duration, function()
		for part, was in saved do
			if part.Parent then
				part.CollisionGroup = was.group
				part.CanTouch = was.touch
				part.Transparency = was.transparency
			end
		end
		if car.Parent then
			car:SetAttribute("AbdurPhasing", nil)
		end
	end)
end

local function onAbility(player: Player, ability: any, data: any)
	if typeof(ability) ~= "string" or not AbilityConfig[ability] then
		return
	end
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body or car:GetAttribute("Perk") ~= ability or car:GetAttribute(Contract.Attributes.Wrecked) then
		return
	end
	local config = AbilityConfig[ability]
	local used = lastUsed[player] or {}
	lastUsed[player] = used
	local now = os.clock()
	-- A little slack: the client counts the cooldown too.
	if now - (used[ability] or -math.huge) < config.Cooldown * 0.8 then
		return
	end
	used[ability] = now
	if ability == "Laser" then
		fireLaser(player, car, body)
	elseif ability == "Phase" then
		phase(car)
		flash(body.Position, COLORS.Phase, 16)
	elseif ability == "Teleport" then
		-- data = { from: Vector3, to: Vector3 } (the client already moved): just the flashes.
		if typeof(data) == "table" and typeof(data.from) == "Vector3" and typeof(data.to) == "Vector3" then
			if (data.to - data.from).Magnitude <= config.Distance + 40 then
				flash(data.from, COLORS.Teleport, 18)
				flash(data.to, COLORS.Teleport, 18)
				beam(data.from, data.to, COLORS.Teleport, 0.4, 0.3)
			end
		end
	elseif ability == "Flight" then
		car:SetAttribute("AbdurFlying", true)
		task.delay(config.Duration, function()
			if car.Parent then
				car:SetAttribute("AbdurFlying", nil)
			end
		end)
	end
end

function Abilities.Start()
	setupPhaseGroup()
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Ability) :: RemoteEvent
	remote.OnServerEvent:Connect(onAbility)
	Players.PlayerRemoving:Connect(function(player)
		lastUsed[player] = nil
	end)
end

return Abilities
