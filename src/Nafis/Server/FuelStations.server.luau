--!strict
-- Fuel stations beside the open highway (northbound, right-hand side). Built at server
-- start from the Blender model Assets/Nafis/City/FuelStation (skipped if it isn't
-- imported yet), each on a paved apron with the barrier opened so you can drive in.
-- Each pump is wrapped as a "FuelPump" model: Server/Smashables blows it up when a car
-- hits it (Contract.Explode), and the other pumps go up in a chain.
-- Nothing in the saved place changes: the apron and openings are made at runtime.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local SafeZones = require(ReplicatedStorage.Nafis.SafeZones)
local Highway = Contract.Highway

-- Two on straight A (the first is the outskirts lobby, PlayerCars) and two on straight B.
-- Abdur's map: station 2 moved off the a 21000 exit's ramps (Abdur/MapPlan.FuelAlongs)
local ALONG = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan")).FuelAlongs
local STATION_OFFSET = 26 -- studs from the shoulder's outer edge to the model's pivot
local APRON_HALF_LENGTH = 48 -- along the road
local APRON_DEPTH = 64 -- studs out from the shoulder edge
local OPENING_HALF = 44 -- barrier removed this far either side of the station

local template = (function(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local node = assets and assets:FindFirstChild("Nafis")
	node = node and node:FindFirstChild("City")
	node = node and node:FindFirstChild("FuelStation")
	return if node and node:IsA("Model") then node else nil
end)()
if not template then
	return
end

local root = workspace:WaitForChild("Nafis")
local folder = Instance.new("Folder")
folder.Name = "FuelStations"
folder:SetAttribute("Owner", "Nafis")
folder.Parent = root

local shoulderEdge = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth
local function surfaceAt(along: number, lateral: number): Vector3
	return Highway.Point(along, lateral)
end

-- Barriers, trees and poles in the way of the apron/opening (runtime only).
local function clearArea(along: number)
	for _, model in root:GetDescendants() do
		if not model:IsA("Model") then
			continue
		end
		local name = model.Name
		if name ~= "Barrier" and name ~= "PineTree" and name ~= "OakTree" and name ~= "LightPole" then
			continue
		end
		local position = model:GetPivot().Position
		local lateral = Highway.GetLateralOffset(position)
		local offset = math.abs(Highway.Delta(along, Highway.GetDistanceAlong(position)))
		local inOpening = name == "Barrier" and lateral > Highway.GetRoadWidth() / 2 and offset < OPENING_HALF
		local onApron = lateral > shoulderEdge - 2
			and lateral < shoulderEdge + APRON_DEPTH + 10
			and offset < APRON_HALF_LENGTH + 8
		if inOpening or onApron then
			model.Parent = nil
		end
	end
end

local function build(along: number, index: number)
	local right = Highway.RightAt(along)
	clearArea(along)
	local holder = Instance.new("Model")
	holder.Name = `FuelStation_{index}`
	holder:SetAttribute("Owner", "Nafis")

	-- Paved apron, flush with the road, tagged Road (driving on it isn't a crash).
	local apron = Instance.new("Part")
	apron.Name = "Apron"
	apron.Anchored = true
	apron.Material = Enum.Material.Asphalt
	apron.Color = Color3.fromRGB(58, 58, 62)
	apron.Size = Vector3.new(APRON_DEPTH, 2, APRON_HALF_LENGTH * 2)
	local centre = surfaceAt(along, shoulderEdge + APRON_DEPTH / 2) - Highway.Up * 1
	apron.CFrame = CFrame.fromMatrix(centre, right, Highway.Up)
	CollectionService:AddTag(apron, "Road")
	apron.Parent = holder
	-- GTA-style hideout (Abdur 2026-11-16): pull onto the apron during a chase and the police
	-- can't bust you there; Abdur's Police reads every SafeZones zone.
	SafeZones.Add(`FuelStation_{index}`, apron.CFrame, Vector3.new(APRON_DEPTH, 40, APRON_HALF_LENGTH * 2))

	local station = template:Clone()
	station.Name = "Station"
	-- The model's +X (shop side) points away from the road: its X axis is world -right,
	-- because the imported model's axes come in mirrored from Blender's.
	station:PivotTo(CFrame.fromMatrix(surfaceAt(along, shoulderEdge + STATION_OFFSET), -right, Highway.Up))
	for _, part in station:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	-- Each pump becomes its own smashable model.
	for _, part in station:GetChildren() do
		if part:IsA("BasePart") and string.match(part.Name, "^Pump%d$") then
			local pump = Instance.new("Model")
			pump.Name = "FuelPump"
			pump:SetAttribute("Station", index)
			pump.Parent = station
			part.Parent = pump
			pump.PrimaryPart = part
		end
	end
	station.Parent = holder
	holder.Parent = folder
end

for index, along in ALONG do
	if Highway.GetElevation(along) == 0 then
		build(along, index)
	end
end
