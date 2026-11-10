-- Edit-time map builder. Run its contents in Studio's Edit DataModel (Studio MCP
-- execute_luau or the command bar). Not synced by Rojo.
-- Rebuilds Workspace.Nafis.Map from Shared.Highway, so the road always matches the
-- lane helpers. Uses the Blender pieces in ReplicatedStorage/Assets/Nafis/Highway when
-- they're imported, otherwise builds the block version.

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

-- Blender pieces (docs/art-pipeline.md), once imported to ReplicatedStorage/Assets/Nafis/Highway.
local highwayAssets = ReplicatedStorage:FindFirstChild("Assets")
highwayAssets = highwayAssets and highwayAssets:FindFirstChild("Nafis")
highwayAssets = highwayAssets and highwayAssets:FindFirstChild("Highway")
local function template(name: string): Model?
	local found = highwayAssets and highwayAssets:FindFirstChild(name)
	return if found and found:IsA("Model") then found else nil
end
local pieces = {
	road = template("RoadTile"),
	barrier = template("Barrier"),
	pole = template("LightPole"),
	gantry = template("SignGantry"),
}

-- Roadside scenery (Blender), in ReplicatedStorage/Assets/Nafis/Scenery. Optional.
local sceneryAssets = ReplicatedStorage:FindFirstChild("Assets")
sceneryAssets = sceneryAssets and sceneryAssets:FindFirstChild("Nafis")
sceneryAssets = sceneryAssets and sceneryAssets:FindFirstChild("Scenery")
local function sceneryTemplate(name: string): Model?
	local found = sceneryAssets and sceneryAssets:FindFirstChild(name)
	return if found and found:IsA("Model") then found else nil
end
local scenery = {
	trees = {} :: { Model },
	buildings = {} :: { Model },
	overpass = sceneryTemplate("Overpass"),
}
for _, name in { "PineTree", "OakTree" } do
	local found = sceneryTemplate(name)
	if found then
		table.insert(scenery.trees, found)
	end
end
for _, name in { "OfficeTower", "OfficeBlock" } do
	local found = sceneryTemplate(name)
	if found then
		table.insert(scenery.buildings, found)
	end
end

-- Clones `piece` so its bottom centre sits at `cframe` (facing the direction of travel).
-- With `rightInset`, the point `rightInset` studs in from the piece's right (+X) edge
-- goes to `cframe` instead of its centre (light poles: the post, not the post + arm).
-- The FBX import mirrors X, so a pole whose arm points +X in Blender points -X here.
local function place(piece: Model, parent: Instance, cframe: CFrame, rightInset: number?): Model
	local model = piece:Clone()
	local box, size = model:GetBoundingBox()
	local anchorX = if rightInset then size.X / 2 - rightInset else 0
	local bottomCentre = box * CFrame.new(anchorX, -size.Y / 2, 0)
	model:PivotTo(cframe * bottomCentre:Inverse() * model:GetPivot())
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = parent
	return model
end

local function setup(model: Model, apply: (BasePart) -> ())
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			apply(part)
		end
	end
end

local function buildFromMeshes()
	local TILE = 256
	local POLE_SPACING = 128
	local GANTRY_SPACING = 2048
	local OVERPASS_SPACING = 4096
	local TREES_PER_SIDE = 6 -- per tile
	local BUILDING_CHANCE = 0.35 -- per tile side
	local rng = Random.new(20261110) -- fixed seed: the same map every rebuild
	local tiles = 0
	local along = startAlong + TILE / 2
	while along - TILE / 2 < endAlong do
		tiles += 1
		local chunk = Instance.new("Folder")
		chunk.Name = `Tile_{tiles}`

		local road = place(pieces.road :: Model, chunk, placeAt(0, along, surface - 1))
		setup(road, function(part)
			if part.Name == "Markings" then
				decal(part :: any)
			else
				part.CanCollide = true
				CollectionService:AddTag(part, "Road")
			end
		end)
		for _, side in { -1, 1 } do
			local barrier = place(pieces.barrier :: Model, chunk, placeAt(side * (fullWidth / 2 + 1), along, surface))
			setup(barrier, function(part)
				CollectionService:AddTag(part, "Barrier")
			end)
			local grass = makePart(
				chunk,
				"Grass",
				Vector3.new(GRASS_WIDTH, 1, TILE),
				placeAt(side * (fullWidth / 2 + BARRIER_SIZE.X + GRASS_WIDTH / 2), along, surface - 0.6),
				Color3.fromRGB(70, 120, 55),
				Enum.Material.Grass
			)
			grass.Name = "Ground"
		end
		local hasOverpass = scenery.overpass ~= nil and along > 300 and (along - startAlong) % OVERPASS_SPACING < TILE
		if hasOverpass then
			place(scenery.overpass :: Model, chunk, placeAt(0, along, surface))
		end
		for _, side in { -1, 1 } do
			for _ = 1, if #scenery.trees > 0 then TREES_PER_SIDE else 0 do
				local tree = scenery.trees[rng:NextInteger(1, #scenery.trees)]
				local lateral = side * rng:NextNumber(fullWidth / 2 + 14, fullWidth / 2 + 190)
				local spot = placeAt(lateral, along + rng:NextNumber(-TILE / 2, TILE / 2), surface - 0.1) -- on the grass
				place(tree, chunk, spot * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			end
			if #scenery.buildings > 0 and rng:NextNumber() < BUILDING_CHANCE then
				local building = scenery.buildings[rng:NextInteger(1, #scenery.buildings)]
				local lateral = side * rng:NextNumber(fullWidth / 2 + 230, fullWidth / 2 + 380)
				place(building, chunk, placeAt(lateral, along + rng:NextNumber(-60, 60), surface - 0.1))
			end
		end
		local hasGantry = pieces.gantry ~= nil and (along - startAlong) % GANTRY_SPACING < TILE
		if pieces.pole and not hasOverpass and not hasGantry then
			for offset = -TILE / 2, TILE / 2 - 1, POLE_SPACING do
				-- Right side; after the import's X mirror the arm points -X, over the road.
				-- 0.9 = the base plate radius: the post's centre is 0.9 in from the right edge.
				place(pieces.pole, chunk, placeAt(fullWidth / 2 + 4, along + offset, surface), 0.9)
			end
		end
		if hasGantry then
			place(pieces.gantry :: Model, chunk, placeAt(0, along, surface))
		end

		chunk.Parent = map
		along += TILE
		if tiles % 4 == 0 then
			task.wait()
		end
	end
	return tiles
end

if pieces.road and pieces.barrier then
	local tiles = buildFromMeshes()
	local startWall = makePart(
		map,
		"StartWall",
		Vector3.new(fullWidth + 2 * BARRIER_SIZE.X, 6, 2),
		placeAt(0, startAlong - 1, surface + 3),
		Color3.fromRGB(170, 170, 165),
		Enum.Material.Concrete
	)
	CollectionService:AddTag(startWall, "Barrier")
	return `Built {tiles} Blender tiles, {#map:GetDescendants()} instances`
end

-- Fallback: block map (until the Blender pieces are imported).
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
