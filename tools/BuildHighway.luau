-- Edit-time map builder. Run in Studio's Edit DataModel (Studio MCP execute_luau
-- or the command bar). Rebuilds Workspace.Nafis.Map from Shared.Highway, so the
-- road always matches the lane helpers. Not synced by Rojo.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Require a clone: in Edit mode `require` caches the first result, so a module
-- updated by Rojo since then would return stale numbers.
local Highway = require(ReplicatedStorage.Shared.Highway:Clone())

local SEGMENT_LENGTH = 2048
local DASH_LENGTH = 12
local DASH_SPACING = 40
local GRASS_WIDTH = 400
local BARRIER_SIZE = Vector3.new(2, 4, 0)

local root = workspace:FindFirstChild("Nafis")
if root and root:GetAttribute("Owner") ~= "Nafis" then
	error("Workspace.Nafis exists but is not owned by Nafis; not touching it")
end
if not root then
	root = Instance.new("Folder")
	root.Name = "Nafis"
	root:SetAttribute("Owner", "Nafis")
	root.Parent = workspace
end

local old = root:FindFirstChild("Map")
if old then
	old:Destroy()
end

local map = Instance.new("Folder")
map.Name = "Map"
map:SetAttribute("Owner", "Nafis")
map.Parent = root

local right = Highway.GetRight()
local roadWidth = Highway.GetRoadWidth()
local fullWidth = roadWidth + 2 * Highway.ShoulderWidth
local surface = Highway.Origin.Y
local startAlong = -200
local endAlong = Highway.Length + 400

local function placeAt(lateral: number, along: number, y: number): CFrame
	local flat = Highway.Origin + Highway.Direction * along + right * lateral
	local position = Vector3.new(flat.X, y, flat.Z)
	return CFrame.lookAt(position, position + Highway.Direction)
end

local function makePart(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function decal(part: Part)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

local segmentIndex = 0
local segmentStart = startAlong
while segmentStart < endAlong do
	segmentIndex += 1
	local length = math.min(SEGMENT_LENGTH, endAlong - segmentStart)
	local mid = segmentStart + length / 2
	local segment = Instance.new("Folder")
	segment.Name = `Segment_{segmentIndex}`

	local road = makePart(
		segment,
		"Road",
		Vector3.new(fullWidth, 1, length),
		placeAt(0, mid, surface - 0.5),
		Color3.fromRGB(48, 48, 52),
		Enum.Material.Asphalt
	)
	CollectionService:AddTag(road, "Road")

	for _, side in { -1, 1 } do
		local edge = makePart(
			segment,
			"EdgeLine",
			Vector3.new(0.6, 0.05, length),
			placeAt(side * roadWidth / 2, mid, surface + 0.025),
			Color3.fromRGB(240, 240, 240),
			Enum.Material.SmoothPlastic
		)
		decal(edge)

		local barrier = makePart(
			segment,
			"Barrier",
			Vector3.new(BARRIER_SIZE.X, BARRIER_SIZE.Y, length),
			placeAt(side * (fullWidth / 2 + BARRIER_SIZE.X / 2), mid, surface + BARRIER_SIZE.Y / 2),
			Color3.fromRGB(170, 170, 165),
			Enum.Material.Concrete
		)
		CollectionService:AddTag(barrier, "Barrier")

		makePart(
			segment,
			"Grass",
			Vector3.new(GRASS_WIDTH, 1, length),
			placeAt(side * (fullWidth / 2 + BARRIER_SIZE.X + GRASS_WIDTH / 2), mid, surface - 0.6),
			Color3.fromRGB(70, 120, 55),
			Enum.Material.Grass
		)
	end

	for lane = 1, Highway.LaneCount - 1 do
		local lateral = -roadWidth / 2 + lane * Highway.LaneWidth
		local along = segmentStart + 5
		while along + DASH_LENGTH < segmentStart + length do
			local dash = makePart(
				segment,
				"LaneDash",
				Vector3.new(0.5, 0.05, DASH_LENGTH),
				placeAt(lateral, along + DASH_LENGTH / 2, surface + 0.025),
				Color3.fromRGB(240, 240, 240),
				Enum.Material.SmoothPlastic
			)
			decal(dash)
			along += DASH_SPACING
		end
	end

	segment.Parent = map
	segmentStart += length
	task.wait()
end

local startWall = makePart(
	map,
	"StartWall",
	Vector3.new(fullWidth + 2 * BARRIER_SIZE.X, 6, 2),
	placeAt(0, startAlong - 1, surface + 3),
	Color3.fromRGB(170, 170, 165),
	Enum.Material.Concrete
)
CollectionService:AddTag(startWall, "Barrier")

return `Built {segmentIndex} segments, {#map:GetDescendants()} instances`
