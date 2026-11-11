--!strict
-- Jump ramps on the highway's right-hand shoulders (both carriageways), where traffic
-- never drives: swerve onto the shoulder to launch. Built at server start into
-- Workspace.Nafis.JumpRamps (nothing in the saved place changes). Tagged "Road" so
-- driving onto them never counts as a crash. Skips the viaduct climb/descent.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway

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

local function makeRamp(along: number, south: boolean)
	-- Just inside the shoulder middle and 11 wide: easy to hit even after a pole nudges the
	-- car, while the inner edge stays clear of outer-lane traffic (its sides reach ~26.4).
	local edge = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth / 2 - 0.5
	local lateral = if south then Highway.GetSouthboundOffset() - edge else edge
	local surface = Highway.Origin
		+ Highway.Direction * along
		+ Highway.GetRight() * lateral
		+ Highway.Up * Highway.GetElevation(along)
	local center = surface + Highway.Up * (SIZE.Y / 2)
	-- A WedgePart is low at its -Z end: point -Z at oncoming cars.
	local facing = if south then Highway.Direction else -Highway.Direction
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
end

local along = FIRST
while along < Highway.WrapAt - 400 do
	if not onSlope(along) then
		makeRamp(along, false)
	end
	if not onSlope(along + SPACING / 2) then
		makeRamp(along + SPACING / 2, true)
	end
	along += SPACING
end
