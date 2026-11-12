--!strict
-- Safe havens (Nafis: "all spawn points are safe havens and you can't die there").
-- Shared so the server (damage, turret hits) and the client (HUD hint, turret aim) agree.
--   SafeZones.IsSafe(position) -> boolean
--   SafeZones.Add(name, cframe, size)  -- other systems register zones (lobbies, tuning shop)
-- The highway spawn stretch is built in: the start of both carriageways, where
-- Server/PlayerCars spawns cars (along 60 + 40 per row of spawns).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway

local SafeZones = {}

local SPAWN_ALONG_MAX = 420 -- studs from the highway start that count as the spawn area
local SPAWN_LATERAL = 140 -- either side of the centre line (covers both carriageways)

type Zone = { cframe: CFrame, half: Vector3 }
local zones: { [string]: Zone } = {}

-- Register (or move) a box zone; a later Add with the same name replaces it.
function SafeZones.Add(name: string, cframe: CFrame, size: Vector3)
	zones[name] = { cframe = cframe, half = size / 2 }
end

function SafeZones.Remove(name: string)
	zones[name] = nil
end

function SafeZones.IsSafe(position: Vector3): boolean
	local along = Highway.GetDistanceAlong(position)
	if along >= -60 and along <= SPAWN_ALONG_MAX and math.abs(Highway.GetLateralOffset(position)) <= SPAWN_LATERAL then
		return true
	end
	for _, zone in zones do
		local rel = zone.cframe:PointToObjectSpace(position)
		if math.abs(rel.X) <= zone.half.X and math.abs(rel.Y) <= zone.half.Y and math.abs(rel.Z) <= zone.half.Z then
			return true
		end
	end
	return false
end

return SafeZones
