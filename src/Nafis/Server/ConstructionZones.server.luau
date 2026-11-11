--!strict
-- Roadwork on the highway's right-hand shoulders (both carriageways): an advance
-- "ROAD WORK" sign, an arrow board, then a line of cones with barrels mixed in along
-- the shoulder edge. Traffic never uses the shoulder, so lanes stay open; the cones,
-- barrels, signs and boards are smashable (CarConfig.Smashable, Server/Smashables).
-- Built at server start from the Blender models in Assets/Nafis/Roadwork (skipped
-- until they're imported). Avoids jump ramps, fuel stations, the city and slopes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway

local CANDIDATE_FIRST, CANDIDATE_SPACING = 2200, 3300
local ZONE_LENGTH = 300 -- studs of cones
local CONE_SPACING = 18
local BARREL_EVERY = 4 -- every Nth marker is a barrel
local SIGN_LEAD, BOARD_LEAD = 260, 30 -- studs before the zone
local KEEP_CLEAR = {
	{ first = 1400, spacing = 2600, radius = 450 }, -- jump ramps (Server/JumpRamps)
}
local FUEL_ALONG = { 12500, 21500, 30500 } -- Server/FuelStations
-- Blender models face -Y; in Roblox that is the model's +Z... set at import check.
local FACE_FLIP = false

local function template(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local node = assets and assets:FindFirstChild("Nafis")
	node = node and node:FindFirstChild("Roadwork")
	node = node and node:FindFirstChild(name)
	return if node and node:IsA("Model") then node else nil
end

local cone, barrel, sign, board =
	template("TrafficCone"), template("TrafficBarrel"), template("RoadWorkSign"), template("ArrowBoard")
if not (cone and barrel and sign and board) then
	return -- not imported yet
end

local root = workspace:WaitForChild("Nafis")
local folder = Instance.new("Folder")
folder.Name = "Roadwork"
folder:SetAttribute("Owner", "Nafis")
folder.Parent = root

local function blocked(along: number): boolean
	for _, rule in KEEP_CLEAR do
		local k = math.floor((along - rule.first) / rule.spacing + 0.5)
		if math.abs(along - (rule.first + k * rule.spacing)) < rule.radius then
			return true
		end
	end
	for _, a in FUEL_ALONG do
		if math.abs(along - a) < 500 then
			return true
		end
	end
	if along > CityLayout.Start - 600 and along < CityLayout.End + 600 then
		return true
	end
	-- The tunnel (Server/Tunnel, 15000-16200).
	if along > 15000 - SIGN_LEAD - 400 and along < 16200 + 400 then
		return true
	end
	-- Flat ground only (no viaduct climb/descent).
	for _, a in { along - SIGN_LEAD - 50, along, along + ZONE_LENGTH + 50 } do
		if Highway.GetElevation(a) ~= Highway.GetElevation(along) then
			return true
		end
	end
	return false
end

-- Places a copy of `model` on the shoulder. `travel` is the direction traffic drives on
-- that carriageway; signs face against it, toward oncoming drivers.
local function place(model: Model, along: number, lateral: number, travel: Vector3, name: string)
	local position = Highway.Origin
		+ Highway.Direction * along
		+ Highway.GetRight() * lateral
		+ Highway.Up * Highway.GetElevation(along)
	local facing = if FACE_FLIP then travel else -travel
	local copy = model:Clone()
	copy.Name = name
	copy:PivotTo(CFrame.lookAt(position, position + facing))
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	copy:SetAttribute("Owner", "Nafis")
	copy.Parent = folder
end

local function buildZone(along: number, south: boolean)
	local laneEdge = Highway.GetRoadWidth() / 2 + 1.6 -- just outside the edge line
	local signLateral = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth - 3
	local function lateral(offset: number): number
		return if south then Highway.GetSouthboundOffset() - offset else offset
	end
	-- Southbound traffic drives the other way, so its zone runs toward -along.
	local dir = if south then -1 else 1
	local travel = Highway.Direction * dir
	place(sign, along - dir * SIGN_LEAD, lateral(signLateral), travel, "RoadWorkSign")
	place(board, along - dir * BOARD_LEAD, lateral(signLateral - 1), travel, "ArrowBoard")
	local count = math.floor(ZONE_LENGTH / CONE_SPACING)
	for i = 0, count do
		local isBarrel = i % BARREL_EVERY == BARREL_EVERY - 1
		local a = along + dir * i * CONE_SPACING
		-- Taper: the first few markers start further out and step in to the edge line.
		local taper = math.max(0, 4 - i) * 1.6
		if isBarrel then
			place(barrel, a, lateral(laneEdge + 1 + taper), travel, "TrafficBarrel")
		else
			place(cone, a, lateral(laneEdge + taper), travel, "TrafficCone")
		end
	end
end

local zones = 0
local along = CANDIDATE_FIRST
while along < Highway.WrapDistance - ZONE_LENGTH - 400 do
	if not blocked(along) then
		-- Alternate carriageways so both directions get roadwork.
		buildZone(along, zones % 2 == 1)
		zones += 1
	end
	along += CANDIDATE_SPACING
end
folder:SetAttribute("Zones", zones)
