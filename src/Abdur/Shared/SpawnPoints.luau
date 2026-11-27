--!strict
-- Spawn points a player can start a run at (Abdur 2026-11-27: "allow players to spawn anywhere
-- the game has spawn points at once they have explored that area. make it a option before the
-- player gets spawned in with their car").
--   City       the city lobby on East avenue 1 (always open)
--   Outskirts  fuel station 1 beside the highway (Nafis's outskirts lobby)
--   Fuel<n>    the other fuel stations' aprons (Nafis's Server/FuelStations)
--   Garage<t>  in front of each tuning garage's door (Abdur's Server/TuneGarages publishes them)
-- A point unlocks once the player drives within UnlockRadius of it (Nafis's
-- Server/SpawnExplore saves it in PlayerData.Explored). Client/MainMenu's PLAY opens the
-- picker on the full map (Nafis's Client/MapGui); Server/Menu checks the choice and
-- Server/PlayerCars spawns the car on one of the point's slots.
-- Shared by server and client, so every list is computed the same on both.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local MapPlan = require(script.Parent:WaitForChild("MapPlan"))
local Highway = Contract.Highway

export type Point = {
	id: string,
	name: string,
	kind: string, -- "City" | "Fuel" | "Garage"
	at: Vector3, -- centre (map marker, unlock distance)
	facing: Vector3, -- the car's heading on its slots
	slots: { Vector3 }, -- slot positions (the server drops each to the ground)
	default: boolean, -- open without exploring
}

local SpawnPoints = {}
SpawnPoints.Default = "City"
SpawnPoints.UnlockRadius = 320 -- studs from a point's centre
SpawnPoints.Attribute = "SpawnsUnlocked" -- player attribute: comma-separated unlocked ids

local cached: { Point }? = nil
local cachedGarages = -1

local function fuelPoint(index: number, along: number): Point
	local lateral = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth + 10
	local slots = {}
	for i = 0, 4 do -- along the apron, between the road and the pumps
		table.insert(slots, Highway.Point(along - 24 + 12 * i, lateral))
	end
	return {
		id = if index == 1 then "Outskirts" else `Fuel{index}`,
		name = if index == 1 then "Outskirts station" else `Fuel station {index}`,
		kind = "Fuel",
		at = Highway.Point(along, lateral),
		facing = Highway.DirectionAt(along),
		slots = slots,
		default = false,
	}
end

local function cityPoint(): Point
	local slots = {}
	for _, street in { 4, 5 } do
		for _, lane in { 6, 18 } do
			local x = CityLayout.AvenueX("E", 1) + lane
			for i = 0, 4 do
				table.insert(slots, CityLayout.Point(x, CityLayout.StreetAlong(street) + 40 + 30 * i))
			end
		end
	end
	return {
		id = "City",
		name = "City lobby",
		kind = "City",
		at = CityLayout.Point(CityLayout.AvenueX("E", 1) + 12, CityLayout.StreetAlong(4) + 100),
		facing = Highway.Direction,
		slots = slots,
		default = true,
	}
end

local function garagePoints(out: { Point })
	local folder = ReplicatedStorage:FindFirstChild("TuneGarages")
	if not folder then
		return
	end
	for _, g in folder:GetChildren() do
		local at, facing, tier = g:GetAttribute("Position"), g:GetAttribute("Facing"), g:GetAttribute("Tier")
		if typeof(at) ~= "Vector3" or typeof(tier) ~= "number" then
			continue
		end
		local outward = if typeof(facing) == "Vector3" and facing.Magnitude > 0.5
			then Vector3.new(facing.X, 0, facing.Z).Unit
			else Highway.Direction
		local side = outward:Cross(Vector3.yAxis)
		local front = at + outward * 22
		table.insert(out, {
			id = `Garage{tier}`,
			name = g.Name,
			kind = "Garage",
			at = front,
			-- Parked across the door's street, nose along it.
			facing = side,
			slots = { front, front + side * 14, front - side * 14, front + outward * 10 },
			default = false,
		})
	end
	table.sort(out, function(a, b)
		return a.id < b.id
	end)
end

-- Every spawn point, in picker order (city, fuel stations, garages). Garages appear once
-- Abdur's server has built and published them.
function SpawnPoints.List(): { Point }
	local folder = ReplicatedStorage:FindFirstChild("TuneGarages")
	local garages = if folder then #folder:GetChildren() else 0
	if cached and garages == cachedGarages then
		return cached
	end
	local list = { cityPoint() }
	for index, along in MapPlan.FuelAlongs do
		if Highway.GetElevation(along) == 0 then
			table.insert(list, fuelPoint(index, along))
		end
	end
	local extra = {}
	garagePoints(extra)
	for _, p in extra do
		table.insert(list, p)
	end
	cached, cachedGarages = list, garages
	return list
end

function SpawnPoints.Find(id: string): Point?
	for _, p in SpawnPoints.List() do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- Is `id` open for a player whose saved explored set is `explored` (id -> true)?
function SpawnPoints.IsUnlocked(explored: { [string]: any }?, id: string): boolean
	local p = SpawnPoints.Find(id)
	return p ~= nil and (p.default or (explored ~= nil and explored[id] == true))
end

-- Unlocked ids from the player attribute (client side), always including the defaults.
function SpawnPoints.UnlockedFrom(attribute: any): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, p in SpawnPoints.List() do
		if p.default then
			set[p.id] = true
		end
	end
	if type(attribute) == "string" then
		for id in string.gmatch(attribute, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

return SpawnPoints
