-- Registers the shared collision groups and puts every barrier (tag "Barrier")
-- in the Barrier group, so car skins hit barriers but car chassis boxes don't.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)

CollisionGroups.Setup()

local function onBarrier(instance: Instance)
	if instance:IsA("BasePart") then
		instance.CollisionGroup = CollisionGroups.Barrier
	end
end

CollectionService:GetInstanceAddedSignal("Barrier"):Connect(onBarrier)
for _, instance in CollectionService:GetTagged("Barrier") do
	onBarrier(instance)
end

-- Whoever sits in a player car is in the group CarDriver: like Default, except that cars' physics boxes
-- (CarChassis) don't touch it. A wreck thrown over or through somebody's car is a ghost to the car, but
-- its box used to hit the DRIVER in the seat, and stopped the whole car dead (165 to 50 mph in a frame;
-- found 2026-12-24 with nitro blasts).
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local DRIVER = "CarDriver"
if not PhysicsService:IsCollisionGroupRegistered(DRIVER) then
	PhysicsService:RegisterCollisionGroup(DRIVER)
end
PhysicsService:CollisionGroupSetCollidable(DRIVER, CollisionGroups.Chassis, false)
PhysicsService:CollisionGroupSetCollidable(DRIVER, CollisionGroups.Skin, false)

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 20)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local function driving(): boolean
		local seat = humanoid.SeatPart
		local car = seat and seat:FindFirstAncestorOfClass("Model")
		return car ~= nil and CollectionService:HasTag(car, "PlayerCar")
	end
	local function apply(part: Instance)
		if part:IsA("BasePart") then
			if driving() then
				if part.CollisionGroup == "Default" then
					part.CollisionGroup = DRIVER
				end
			elseif part.CollisionGroup == DRIVER then
				part.CollisionGroup = "Default"
			end
		end
	end
	local function all()
		for _, part in character:GetDescendants() do
			apply(part)
		end
	end
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(all)
	character.DescendantAdded:Connect(apply)
	all()
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end
