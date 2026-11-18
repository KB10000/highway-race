--!strict
-- Jump ramps on the highway's right-hand shoulders (both carriageways), where traffic
-- never drives: swerve onto the shoulder to launch. Built at server start into
-- Workspace.Nafis.JumpRamps (nothing in the saved place changes). Tagged "Road" so
-- driving onto them never counts as a crash. Skips the viaduct climb/descent.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
-- Abdur's map: no jump ramps in an exit's merge zone (Abdur/MapPlan)
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))

local FIRST, SPACING = 1400, 2600 -- studs along the highway
local SIZE = Vector3.new(11, 8, 34) -- width, height at the lip, length (~13 degrees)
local RAMP_COLOR = Color3.fromRGB(235, 185, 30)

local root = workspace:WaitForChild("Nafis")
local folder = Instance.new("Folder")
folder.Name = "JumpRamps"
folder:SetAttribute("Owner", "Nafis")
folder.Parent = root

local function onSlope(along: number): boolean
	return along > Highway.ClimbStart - 150
		and along < Highway.DescendEnd + 150
		and Highway.GetElevation(along) < Highway.ViaductHeight - 0.01
end

local function makeRamp(along: number, south: boolean): WedgePart
	-- Just inside the shoulder middle and 11 wide: easy to hit even after a pole nudges the
	-- car, while the inner edge stays clear of outer-lane traffic (its sides reach ~26.4).
	local edge = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth / 2 - 0.5
	local lateral = if south then Highway.GetSouthboundOffset() - edge else edge
	local surface = Highway.Point(along, lateral)
	local center = surface + Highway.Up * (SIZE.Y / 2)
	-- A WedgePart is low at its -Z end: point -Z at oncoming cars.
	local facing = if south then Highway.DirectionAt(along) else -Highway.DirectionAt(along)
	local ramp = Instance.new("WedgePart")
	ramp.Name = "JumpRamp"
	ramp.Size = SIZE
	ramp.CFrame = CFrame.lookAt(center, center + facing)
	ramp.Anchored = true
	ramp.Material = Enum.Material.DiamondPlate
	ramp.Color = RAMP_COLOR
	ramp.TopSurface = Enum.SurfaceType.Smooth
	ramp:SetAttribute("Owner", "Nafis")
	CollectionService:AddTag(ramp, "Road")
	ramp.Parent = folder
	return ramp
end

-- Light poles on each shoulder (along positions). Smashing one just before a ramp
-- knocks the car off line, so ramps slide forward to a pole-free run-in.
local RUN_IN = 90 -- poles stand ~160 studs apart, so this fits between two
-- Nothing in the flight path (Nafis: "nothing covers the road for the ramps"): sign gantries
-- and overpasses within FLIGHT past the ramp push it further along, and the light pole(s)
-- just past each ramp (lamp arms hang over the shoulder) are removed.
local FLIGHT = 200
local POLE_CLEAR = 160
local poles: { north: { number }, south: { number } } = { north = {}, south = {} }
local poleModels: { north: { { along: number, model: Model } }, south: { { along: number, model: Model } } } =
	{ north = {}, south = {} }
local overhead: { number } = {}
for _, model in root:GetDescendants() do
	if model:IsA("Model") and model.Name == "LightPole" then
		local position = model:GetPivot().Position
		local lateral = Highway.GetLateralOffset(position)
		local along = Highway.GetDistanceAlong(position)
		if lateral > Highway.GetRoadWidth() / 2 then
			table.insert(poles.north, along)
			table.insert(poleModels.north, { along = along, model = model })
		elseif lateral < Highway.GetSouthboundOffset() - Highway.GetRoadWidth() / 2 then
			table.insert(poles.south, along)
			table.insert(poleModels.south, { along = along, model = model })
		end
	end
end
for _, model in workspace:GetDescendants() do
	if model:IsA("Model") and (model.Name == "SignGantry" or model.Name == "Overpass") then
		table.insert(overhead, Highway.GetDistanceAlong(model:GetPivot().Position))
	end
end

local function clearSpot(along: number, south: boolean): number
	local list = if south then poles.south else poles.north
	for _ = 1, 30 do
		local blocked = false
		for _, poleAlong in list do
			-- Northbound cars arrive from smaller along; southbound from larger.
			local before = if south then poleAlong - along else along - poleAlong
			if before >= -5 and before <= RUN_IN then
				blocked = true
				break
			end
		end
		for _, overAlong in overhead do
			local after = if south then along - overAlong else overAlong - along
			if after >= -15 and after <= FLIGHT then
				blocked = true
				break
			end
		end
		if not blocked then
			return along
		end
		along += if south then -25 else 25
	end
	return along
end

-- Any light pole with a part inside the flight corridor (car width + margin, 3-30 studs up,
-- 0-210 past the lip) goes too: some poles stand across the shoulder line but their lamp arms
-- reach over the ramp's path, which the along-only check below misses.
local corridorParams = OverlapParams.new()
corridorParams.FilterType = Enum.RaycastFilterType.Exclude
corridorParams.FilterDescendantsInstances = { folder }
local function clearCorridor(ramp: WedgePart)
	local dir = -ramp.CFrame.LookVector -- cars fly away from the low end
	local lip = ramp.Position + dir * (ramp.Size.Z / 2)
	local base = ramp.Position.Y - ramp.Size.Y / 2
	local mid = lip + dir * 105
	mid = Vector3.new(mid.X, base + 16.5, mid.Z)
	for _, part in workspace:GetPartBoundsInBox(CFrame.lookAt(mid, mid + dir), Vector3.new(9, 27, 210), corridorParams) do
		local pole = part:FindFirstAncestor("LightPole")
		if pole and pole:IsA("Model") and pole.Parent then
			pole:Destroy()
		end
	end
end

-- Remove the light pole(s) in the flight path just past a ramp on its side.
local function clearFlight(rampAlong: number, south: boolean)
	for _, entry in (if south then poleModels.south else poleModels.north) do
		local after = if south then rampAlong - entry.along else entry.along - rampAlong
		if after >= 0 and after <= POLE_CLEAR and entry.model.Parent then
			entry.model:Destroy()
		end
	end
end

local along = FIRST
while along < Highway.LoopLength - 400 do
	local north = clearSpot(along, false)
	if not onSlope(north) and not MapPlan.NearExit(north, 1100) then
		local ramp = makeRamp(north, false)
		clearFlight(north, false)
		clearCorridor(ramp)
	end
	local southAlong = clearSpot(along + SPACING / 2, true)
	if not onSlope(southAlong) and not MapPlan.NearExit(southAlong, 1100) then
		local ramp = makeRamp(southAlong, true)
		clearFlight(southAlong, true)
		clearCorridor(ramp)
	end
	along += SPACING
end
