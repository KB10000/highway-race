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

local CANDIDATE_FIRST, CANDIDATE_SPACING = 2200, 1650
local ZONE_LENGTH = 300 -- studs of cones
local CONE_SPACING = 18
local BARREL_EVERY = 4 -- every Nth marker is a barrel
local SIGN_LEAD, BOARD_LEAD = 260, 30 -- studs before the zone
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local FUEL_ALONG = MapPlan.FuelAlongs -- Server/FuelStations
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

-- Where the jump ramps actually stand (Server/JumpRamps builds them at start).
local rampAlongs: { { along: number, south: boolean } } = {}
local rampFolder = root:WaitForChild("JumpRamps", 10)
if rampFolder then
	task.wait(1) -- let it finish building
	for _, ramp in rampFolder:GetChildren() do
		local position = if ramp:IsA("Model")
			then ramp:GetPivot().Position
			elseif ramp:IsA("BasePart") then ramp.Position
			else nil
		if position then
			table.insert(rampAlongs, {
				along = Highway.GetDistanceAlong(position),
				south = Highway.GetLateralOffset(position) < Highway.GetSouthboundOffset() / 2,
			})
		end
	end
end

local function blocked(along: number, south: boolean): boolean
	-- The zone (sign lead before it, cones after it in the direction of travel) must stay
	-- clear of jump ramps on its own carriageway. Ramps slide to dodge light poles, so
	-- use where they really are.
	local first = if south then along - ZONE_LENGTH - 80 else along - SIGN_LEAD - 80
	local last = if south then along + SIGN_LEAD + 80 else along + ZONE_LENGTH + 80
	for _, ramp in rampAlongs do
		if ramp.south == south and ramp.along > first and ramp.along < last then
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
	-- The tunnel (Server/Tunnel, MapPlan.Tunnel) and the exits' ramps (Abdur's map).
	if along > MapPlan.Tunnel[1] - SIGN_LEAD - 400 and along < MapPlan.Tunnel[2] + 400 then
		return true
	end
	if MapPlan.NearExit(along, 1300 + ZONE_LENGTH) then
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
	local position = Highway.Point(along, lateral)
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
	local travel = Highway.DirectionAt(along) * dir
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
local lastBuilt = -math.huge
while along < Highway.LoopLength - ZONE_LENGTH - 400 do
	-- Alternate carriageways so both directions get roadwork; keep zones ~3k apart.
	local south = zones % 2 == 1
	if along - lastBuilt > 3000 and not blocked(along, south) then
		buildZone(along, south)
		zones += 1
		lastBuilt = along
	end
	along += CANDIDATE_SPACING
end
folder:SetAttribute("Zones", zones)
