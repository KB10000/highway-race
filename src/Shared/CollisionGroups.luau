--!strict
-- Collision groups so crashes happen at a car's visible (Blender) surface, not
-- at its physics box. Part of the shared contract: police cars must use these.
--
--   CarChassis  invisible physics box under a skinned car. Touches only the
--               road and ground (Default), never other cars or barriers.
--   CarSkin     the Blender mesh parts. Touch other cars and barriers, never
--               the road. Crashes are detected on these parts.
--   CarSolid    a car with no Blender model yet: one box that does both jobs.
--   Barrier     road-side barriers (parts tagged "Barrier").

local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")

local CollisionGroups = {
	Chassis = "CarChassis",
	Skin = "CarSkin",
	Solid = "CarSolid",
	Barrier = "Barrier",
}

local DEFAULT = "Default"

-- Which groups touch which. Pairs not listed here don't collide.
local COLLIDES: { { string } } = {
	{ CollisionGroups.Chassis, DEFAULT },
	{ CollisionGroups.Skin, CollisionGroups.Skin },
	{ CollisionGroups.Skin, CollisionGroups.Solid },
	{ CollisionGroups.Skin, CollisionGroups.Barrier },
	{ CollisionGroups.Solid, DEFAULT },
	{ CollisionGroups.Solid, CollisionGroups.Solid },
	{ CollisionGroups.Solid, CollisionGroups.Barrier },
	{ CollisionGroups.Barrier, DEFAULT },
}

local ready = false

-- Registers the groups and their rules. Server only; safe to call many times.
function CollisionGroups.Setup()
	if ready or not RunService:IsServer() then
		return
	end
	ready = true
	local groups = { CollisionGroups.Chassis, CollisionGroups.Skin, CollisionGroups.Solid, CollisionGroups.Barrier }
	for _, name in groups do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	local all = { DEFAULT, table.unpack(groups) }
	for _, a in groups do
		for _, b in all do
			PhysicsService:CollisionGroupSetCollidable(a, b, false)
		end
	end
	for _, pair in COLLIDES do
		PhysicsService:CollisionGroupSetCollidable(pair[1], pair[2], true)
	end
end

return CollisionGroups
