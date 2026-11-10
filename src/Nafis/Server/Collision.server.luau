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
