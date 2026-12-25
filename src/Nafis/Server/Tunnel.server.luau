--!strict
-- A twin-bore tunnel on the open highway (one bore per carriageway) between
-- Tunnel.Start and Tunnel.End along the road: Blender segments (Assets/Nafis/Tunnel/
-- TunnelSegment, 100 studs each) end to end, a TunnelPortal at both ends of each bore,
-- a grass hill over the roof (terrain) and a few lights. The Blender meshes are
-- non-colliding (a mesh collision box would seal the bore); invisible box colliders make
-- the walls, the central wall and the roof solid instead (Abdur 2026-12-02: no driving
-- through the tunnel). Light poles inside the bores are removed (runtime only).
-- The bores are 90 studs wide but only 82 apart, so the Blender portal's inner pier and
-- wing walls stood across the OTHER carriageway's lanes at every entrance and cars drove
-- straight through them. The portal facade is built from parts here instead, without
-- those pieces: outer pier and wings, a lintel, and one shared pier in the median.
-- workspace.Nafis.Tunnel gets attributes Start / End for the client (engine echo).
-- Skipped until the models are imported.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway

-- studs along the highway (flat, clear of ramps/fuel/city); Abdur's map moved it off the
-- a 15000 exit (Abdur/MapPlan.Tunnel)
local START, FINISH =
	table.unpack(require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan")).Tunnel :: { number })
local SEGMENT = 100
local PORTAL_FLIP = false -- set after the import check if the portals face into the bore

local function template(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local node = assets and assets:FindFirstChild("Nafis")
	node = node and node:FindFirstChild("Tunnel")
	node = node and node:FindFirstChild(name)
	return if node and node:IsA("Model") then node else nil
end

local segmentTemplate, portalTemplate = template("TunnelSegment"), template("TunnelPortal")
if not (segmentTemplate and portalTemplate) then
	return -- not imported yet
end

local root = workspace:WaitForChild("Nafis")
-- Stream the paired shell and collision together so a fast approach never
-- exposes the grass under the hill or lets a car cross an unloaded wall.
local folder = Instance.new("Model")
folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
folder.Name = "Tunnel"
folder:SetAttribute("Owner", "Nafis")
folder:SetAttribute("Start", START)
folder:SetAttribute("End", FINISH)

-- FBX imports arrive grey: finish them by part name.
local LOOKS: { [string]: { color: Color3, material: Enum.Material } } = {
	Shell = { color = Color3.fromRGB(108, 108, 104), material = Enum.Material.Concrete },
	Facade = { color = Color3.fromRGB(118, 117, 112), material = Enum.Material.Concrete },
	Tiles = { color = Color3.fromRGB(212, 212, 200), material = Enum.Material.SmoothPlastic },
	Lights = { color = Color3.fromRGB(255, 236, 200), material = Enum.Material.Neon },
	Walkway = { color = Color3.fromRGB(150, 150, 146), material = Enum.Material.Concrete },
	Fans = { color = Color3.fromRGB(90, 94, 100), material = Enum.Material.DiamondPlate },
	HeaderBand = { color = Color3.fromRGB(30, 33, 38), material = Enum.Material.SmoothPlastic },
}

local function finish(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			local look = LOOKS[part.Name]
			if look then
				part.Color = look.color
				part.Material = look.material
			end
		end
	end
end

local function at(along: number, lateral: number): Vector3
	return Highway.Point(along, lateral)
end

-- Bore cross-section (tools/blender/tunnel.py): inner half-width, clear height, wall.
local HALF, HEIGHT, WALL = 42, 24, 3
local FACADE_LOOK = LOOKS.Facade

-- A box spanning lateral `fromLat`..`toLat`, `bottom`..`top` above the road and `depth`
-- studs along the road centred on `along`. Visible concrete, or an invisible collider.
local function slab(
	parent: Instance,
	name: string,
	along: number,
	depth: number,
	fromLat: number,
	toLat: number,
	bottom: number,
	top: number,
	visible: boolean
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = true
	part.CanTouch = false
	part.CanQuery = true
	part.Size = Vector3.new(math.abs(toLat - fromLat), top - bottom, depth)
	local centre = at(along, (fromLat + toLat) / 2) + Highway.Up * ((bottom + top) / 2)
	part.CFrame = CFrame.lookAt(centre, centre + Highway.Direction)
	if visible then
		part.Color = FACADE_LOOK.color
		part.Material = FACADE_LOOK.material
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	else
		part.Transparency = 1
		part.CastShadow = false
	end
	part.Parent = parent
	return part
end

-- Remove light poles (and trees) that would poke through the roof.
for _, model in root:GetDescendants() do
	if model:IsA("Model") and (model.Name == "LightPole" or model.Name == "PineTree" or model.Name == "OakTree") then
		local position = model:GetPivot().Position
		local along = Highway.GetDistanceAlong(position)
		local lateral = Highway.GetLateralOffset(position)
		if along > START - 20 and along < FINISH + 20 and lateral > -130 and lateral < 50 then
			model.Parent = nil
		end
	end
end

local bores = { 0, Highway.GetSouthboundOffset() } -- carriageway centres (lateral)
for _, centre in bores do
	local along = START + SEGMENT / 2
	while along < FINISH do
		local segment = segmentTemplate:Clone()
		segment.Name = "TunnelSegment"
		finish(segment)
		local position = at(along, centre)
		segment:PivotTo(CFrame.lookAt(position, position + Highway.Direction))
		segment.Parent = folder
		along += SEGMENT
	end
	-- Colliders: the outer wall (with its kerb walkway) and the roof, the whole bore long.
	local outer = if centre == bores[1] then 1 else -1 -- away from the other bore
	local length = FINISH - START
	local mid = (START + FINISH) / 2
	local colliders = Instance.new("Folder")
	colliders.Name = "Colliders"
	colliders.Parent = folder
	slab(
		colliders,
		"OuterWall",
		mid,
		length,
		centre + outer * (HALF - 3),
		centre + outer * (HALF + WALL),
		0,
		HEIGHT + WALL,
		false
	)
	slab(colliders, "Roof", mid, length, centre - HALF - WALL, centre + HALF + WALL, HEIGHT, HEIGHT + WALL, false)
	-- Portals face out of the bore at both ends.
	for _, endAlong in { START, FINISH } do
		local outward = if endAlong == START then -Highway.Direction else Highway.Direction
		if PORTAL_FLIP then
			outward = -outward
		end
		local portal = portalTemplate:Clone()
		portal.Name = "TunnelPortal"
		finish(portal)
		local position = at(endAlong, centre)
		portal:PivotTo(CFrame.lookAt(position, position + outward))
		-- The mesh facade's inner pier and wing walls stood on the other carriageway: swap
		-- it for solid parts with only the outer side (the median pier is built once below).
		local meshFacade = portal:FindFirstChild("Facade", true)
		if meshFacade then
			meshFacade:Destroy()
		end
		local back = if endAlong == START then 1 else -1 -- into the hill, along the road
		local innerEdge = (bores[1] + bores[2]) / 2 -- middle of the median
		local outerEdge = centre + outer * (HALF + 8)
		slab(portal, "Lintel", endAlong, 4, innerEdge, outerEdge, HEIGHT, HEIGHT + 8, true)
		slab(portal, "Pier", endAlong, 4, centre + outer * HALF, outerEdge, 0, HEIGHT, true)
		for i = 0, 2 do
			local fromLat = centre + outer * (HALF + 8 + i * 8)
			slab(
				portal,
				"Wing",
				endAlong + back * (2 + i * 3),
				4,
				fromLat,
				fromLat + outer * 8,
				0,
				HEIGHT + 8 - i * 7,
				true
			)
		end
		-- Name board on the header band.
		local band = portal:FindFirstChild("HeaderBand", true)
		if band and band:IsA("BasePart") then
			-- Both big faces (which one faces out depends on the import's axes), sized per
			-- stud so the text keeps the band's 10:1 shape instead of being squashed.
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				local gui = Instance.new("SurfaceGui")
				gui.Face = face
				gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				gui.PixelsPerStud = 20
				gui.LightInfluence = 0.3
				local text = Instance.new("TextLabel")
				text.Size = UDim2.fromScale(0.9, 0.75)
				text.Position = UDim2.fromScale(0.05, 0.125)
				text.BackgroundTransparency = 1
				text.Font = Enum.Font.GothamBold
				text.Text = "HUDSON TUNNEL"
				text.TextColor3 = Color3.fromRGB(245, 245, 240)
				text.TextScaled = true
				text.Parent = gui
				gui.Parent = band
			end
		end
		portal.Parent = folder
	end
	-- A few lights along the bore (the neon strips glow but don't light the road).
	for lightAlong = START + 100, FINISH - 100, 200 do
		local holder = Instance.new("Part")
		holder.Name = "TunnelLight"
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.Transparency = 1
		holder.Size = Vector3.one
		holder.Position = at(lightAlong, centre) + Highway.Up * 20
		local light = Instance.new("PointLight")
		light.Range = 60
		light.Brightness = 1.6
		light.Color = Color3.fromRGB(255, 226, 180)
		light.Parent = holder
		holder.Parent = folder
	end
end

-- The wall between the bores: the two Blender inner walls (and their walkways) overlap in the
-- median, so one collider covers both, and one concrete pier closes the median at each end.
do
	local fromLat, toLat = bores[1] - HALF - WALL, bores[2] + HALF + WALL
	slab(folder, "CentralWall", (START + FINISH) / 2, FINISH - START, fromLat, toLat, 0, HEIGHT + WALL, false)
	local carriageway = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth
	for _, endAlong in { START, FINISH } do
		slab(folder, "MedianPier", endAlong, 4, bores[1] - carriageway, bores[2] + carriageway, 0, HEIGHT + 8, true)
	end
end

-- Grass hill over the roof so it reads as a tunnel through a rise, not a box.
local terrain = workspace.Terrain
local length = FINISH - START
local mid = at((START + FINISH) / 2, (bores[1] + bores[2]) / 2)
local frame = CFrame.lookAt(mid, mid + Highway.Direction)
local across = 2 * 42 + math.abs(bores[2] - bores[1]) + 6 -- both bores plus walls
-- The slopes start this far outside the walls: right against them the grass showed through as brown
-- patches. Their feet stay where they were.
local CLEAR = 4
terrain:FillBlock(frame * CFrame.new(0, 31, 0), Vector3.new(across + 2 * CLEAR, 8, length - 8), Enum.Material.Grass)
for _, side in { -1, 1 } do
	-- Wedges sloping down from the roof edge to the ground on each side. A wedge is full
	-- height at its local +Z face, so turn -90 degrees: +Z points back at the tunnel.
	local wedge = frame * CFrame.new(side * (across / 2 + 18 + CLEAR / 2), 17.5, 0)
	if side < 0 then
		wedge = wedge * CFrame.Angles(0, math.pi, 0)
	end
	terrain:FillWedge(wedge * CFrame.Angles(0, -math.pi / 2, 0), Vector3.new(length - 8, 35, 36 - CLEAR), Enum.Material.Grass)
end

folder.Parent = root
