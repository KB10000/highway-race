--!strict
-- Nitro demolition (play-test 2026-11-15, "like Rocket League"): while a player is
-- burning nitro (N) at 200 mph or more, any traffic car or police car right in front of them
-- blows up and they blast straight through it at full speed instead of crashing.
--
-- How the pass-through works: a box ahead of the car (longer the faster you go, so the
-- server is ahead of network delay) finds the cars about to be hit. Each one is wrecked
-- (Nafis's crash physics flings it), moved to the CarChassis collision group (touches
-- only the road, never car skins) and made non-queryable, so the player's car and its
-- look-ahead checks go right through. Police cars wrecked here count as takedowns
-- (Police scores wrecked cruisers near the player); traffic scores DEMOLITION.
-- Nitro state: Nafis's Nafis_Nitro remote (read only) + the car's Nitro tank attribute.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local BlastMath = require(AbdurShared:WaitForChild("BlastMath"))
local Names = require(AbdurShared.Names)
local Scoring = require(script.Parent.Scoring)

local Units = Contract.Units

local MIN_SPEED = Units.MphToStudsPerSecond(200) -- slower than this you crash into them (Abdur 2026-12-29)
local TERRORIZER_MIN_SPEED = Units.MphToStudsPerSecond(15) -- the monster truck flattens from here
local LOOK_AHEAD_TIME = 0.2 -- seconds of travel the box reaches ahead: just before the bumper gets there
local MIN_REACH = 14
local MAX_REACH = 70
local GHOST_TIME = 1.2 -- seconds until the thrown wreck is solid again (by then it is clear of the player)
local SIDE_MARGIN = 1.5
local TICK = 1 / 30
local CHASSIS_GROUP = "CarChassis" -- Shared/CollisionGroups: touches only the road

local NitroDemolition = {}

local burning: { [Player]: boolean } = {}
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

local function targetOf(part: BasePart): Model?
	local node: Instance? = part
	while node and node ~= workspace do
		if
			node:IsA("Model")
			and (
				CollectionService:HasTag(node, Contract.Tags.TrafficCar)
				or CollectionService:HasTag(node, Names.Tags.PoliceCar)
			)
		then
			return node
		end
		node = node.Parent
	end
	return nil
end

local function boom(target: Model)
	local explosion = Instance.new("Explosion")
	explosion.Position = target:GetPivot().Position
	explosion:SetAttribute(BlastMath.Attribute, BlastMath.Of(target)) -- as big as what blew up
	explosion.BlastRadius = 0 -- visual only: the wreck physics does the throwing
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.ExplosionType = Enum.ExplosionType.NoCraters
	explosion.Parent = workspace
end

local function demolish(player: Player, body: BasePart, target: Model)
	NitroDemolition.Demolish(player, body, target)
end

function NitroDemolition.Demolish(player: Player, body: BasePart, target: Model)
	if target:GetAttribute(Contract.Attributes.Wrecked) or target:GetAttribute("Demolished") then
		return
	end
	target:SetAttribute("Demolished", true)
	local velocity = body.AssemblyLinearVelocity
	-- Thrown up and along the player's path, a little to the side it was on.
	local side = (target:GetPivot().Position - body.Position):Dot(body.CFrame.RightVector)
	local impact = velocity * 1.1
		+ body.CFrame.RightVector * (if side >= 0 then 1 else -1) * velocity.Magnitude * 0.35
		+ Vector3.new(0, velocity.Magnitude * 0.45 + 40, 0)
	target:SetAttribute("BlastSource", player.UserId)
	pcall(Contract.WreckCar, target, impact)
	-- Ghost it for the player's car: road-only collisions, invisible to look-ahead checks.
	local groups: { [BasePart]: { group: string, query: boolean, touch: boolean } } = {}
	for _, part in target:GetDescendants() do
		if part:IsA("BasePart") then
			groups[part] = { group = part.CollisionGroup, query = part.CanQuery, touch = part.CanTouch }
			part.CollisionGroup = CHASSIS_GROUP
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	task.delay(GHOST_TIME, function()
		for part, was in groups do
			if part.Parent then
				part.CollisionGroup = was.group
				part.CanQuery = was.query
				part.CanTouch = was.touch
			end
		end
	end)
	pcall(boom, target) -- a visual must never block the score
	if CollectionService:HasTag(target, Contract.Tags.TrafficCar) then
		Scoring.Demolished(player)
	end
end

local function check(player: Player)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body or car:GetAttribute(Contract.Attributes.Wrecked) then
		return
	end
	-- The Terrorizer (Calamity monster truck) flattens everything all the time; any
	-- other car only while burning nitro.
	local terrorizer = car:GetAttribute("Perk") == "Terrorizer"
	if not terrorizer then
		local tank = car:GetAttribute(Names.ReadAttributes.Nitro)
		if not burning[player] or typeof(tank) ~= "number" or tank <= 0.01 then
			return
		end
	end
	local velocity = body.AssemblyLinearVelocity
	local forwardSpeed = velocity:Dot(body.CFrame.LookVector)
	if forwardSpeed < (if terrorizer then TERRORIZER_MIN_SPEED else MIN_SPEED) then
		return
	end
	local include: { Instance } = {}
	for _, tag in { Contract.Tags.TrafficCar, Names.Tags.PoliceCar } do
		for _, model in CollectionService:GetTagged(tag) do
			table.insert(include, model)
		end
	end
	if #include == 0 then
		return
	end
	overlap.FilterDescendantsInstances = include
	local _, size = car:GetBoundingBox()
	local reach = math.clamp(forwardSpeed * LOOK_AHEAD_TIME, MIN_REACH, MAX_REACH)
	local width = math.min(size.X, size.Z) + SIDE_MARGIN * 2
	local length = math.max(size.X, size.Z)
	-- From the middle of the car to `reach` past its nose.
	local boxLength = length / 2 + reach
	local centre = body.CFrame * CFrame.new(0, 0, -boxLength / 2)
	local seen: { [Model]: boolean } = {}
	for _, part in workspace:GetPartBoundsInBox(centre, Vector3.new(width, size.Y + 4, boxLength), overlap) do
		local target = targetOf(part)
		if target and not seen[target] then
			seen[target] = true
			demolish(player, body, target)
		end
	end
end

function NitroDemolition.Start()
	local nafis = ReplicatedStorage:WaitForChild("Nafis")
	local nitroRemote = nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Nitro") :: RemoteEvent
	nitroRemote.OnServerEvent:Connect(function(player: Player, on: any)
		burning[player] = on == true
	end)
	Players.PlayerRemoving:Connect(function(player)
		burning[player] = nil
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < TICK then
			return
		end
		elapsed = 0
		for _, player in Players:GetPlayers() do
			-- Everyone sees each other's boost (Client/BoostFX): the car carries AbdurBoosting.
			local car = Contract.GetPlayerCar(player)
			if car then
				local tank = car:GetAttribute(Names.ReadAttributes.Nitro)
				local boosting = burning[player] == true
					and typeof(tank) == "number"
					and tank > 0.01
					and not car:GetAttribute(Contract.Attributes.Wrecked)
				if (car:GetAttribute("AbdurBoosting") == true) ~= boosting then
					car:SetAttribute("AbdurBoosting", boosting or nil)
				end
			end
			check(player)
		end
	end)
end

return NitroDemolition
