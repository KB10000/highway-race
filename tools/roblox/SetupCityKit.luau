-- Edit-time: run after Nafis imports the City*.fbx kit into Workspace. Moves each
-- "City<Name>" model to ReplicatedStorage/Assets/Nafis/City/<Name>, sets colours and
-- materials per part name (FBX imports arrive grey), anchoring, collision fidelity and
-- Owner/SourceFbx attributes. Then run BuildCity again.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = Color3.fromRGB
local M = Enum.Material

-- Part name -> { colour, material, transparency? }
local LOOKS: { [string]: { any } } = {
	-- buildings
	Body = { C(120, 55, 40), M.Brick },
	Trim = { C(185, 175, 155), M.Limestone },
	Windows = { C(25, 32, 40), M.Glass, 0.1 },
	Stoop = { C(95, 60, 45), M.Sandstone },
	Railings = { C(20, 20, 20), M.Metal },
	Door = { C(50, 22, 12), M.Wood },
	Shopfront = { C(255, 225, 160), M.Neon, 0.35 },
	Awning1 = { C(140, 20, 18), M.Fabric },
	Awning2 = { C(20, 80, 35), M.Fabric },
	Awning3 = { C(140, 20, 18), M.Fabric },
	Awning4 = { C(30, 40, 90), M.Fabric },
	FireEscape = { C(22, 22, 22), M.Metal },
	TankLegs = { C(30, 30, 30), M.Metal },
	WaterTank = { C(85, 60, 40), M.WoodPlanks },
	AC = { C(160, 160, 160), M.DiamondPlate },
	Crown = { C(200, 200, 205), M.Metal },
	Entrance = { C(190, 170, 110), M.Metal },
	Glass = { C(40, 62, 82), M.Glass, 0.05 },
	Mullions = { C(140, 145, 150), M.Metal },
	Podium = { C(150, 150, 150), M.Concrete },
	ScreenFrames = { C(15, 15, 15), M.Metal },
	ScreenFront = { C(240, 240, 255), M.SmoothPlastic },
	ScreenLeft = { C(240, 240, 255), M.SmoothPlastic },
	ScreenRight = { C(240, 240, 255), M.SmoothPlastic },
	Ticker = { C(240, 240, 255), M.SmoothPlastic },
	-- streets
	Road = { C(38, 38, 42), M.Asphalt },
	Sidewalk = { C(150, 148, 142), M.Concrete },
	Kerb = { C(120, 120, 118), M.Concrete },
	CentreLine = { C(220, 170, 30), M.SmoothPlastic },
	Markings = { C(230, 230, 225), M.SmoothPlastic },
	Manhole = { C(30, 30, 30), M.DiamondPlate },
	Joints = { C(110, 110, 108), M.Concrete },
	Walls = { C(160, 160, 155), M.Concrete },
	-- props
	Pole = { C(30, 32, 30), M.Metal },
	Housing = { C(25, 25, 10), M.SmoothPlastic },
	RedLamp = { C(40, 20, 20), M.Glass },
	YellowLamp = { C(40, 35, 15), M.Glass },
	GreenLamp = { C(15, 40, 25), M.Glass },
	Post = { C(28, 34, 28), M.Metal },
	Lamp = { C(255, 225, 170), M.Neon },
	Hydrant = { C(150, 20, 15), M.Metal },
	Railing = { C(30, 65, 40), M.Metal },
	Stairs = { C(115, 115, 112), M.Concrete },
	Globes = { C(60, 230, 90), M.Neon },
	Kiosk = { C(25, 65, 40), M.Metal },
	Roof = { C(40, 40, 40), M.Metal },
	Magazines = { C(205, 140, 80), M.SmoothPlastic },
	BladeAvenue = { C(0, 84, 46), M.SmoothPlastic },
	BladeStreet = { C(0, 84, 46), M.SmoothPlastic },
	-- highway signs
	Truss = { C(140, 145, 150), M.Metal },
	SignLeft = { C(0, 82, 46), M.SmoothPlastic },
	SignRight = { C(0, 82, 46), M.SmoothPlastic },
	ExitTab = { C(0, 82, 46), M.SmoothPlastic },
	ShieldBack = { C(245, 245, 245), M.SmoothPlastic },
	ShieldTop = { C(180, 15, 20), M.SmoothPlastic },
	ShieldFace = { C(0, 50, 140), M.SmoothPlastic },
	-- bridge
	Tower = { C(158, 148, 128), M.Limestone },
	Deck = { C(38, 38, 42), M.Asphalt },
	Girders = { C(105, 115, 128), M.Metal },
	-- viaduct
	Girder = { C(160, 158, 150), M.Concrete },
	Fascia = { C(110, 108, 102), M.Concrete },
	Pier = { C(165, 162, 155), M.Concrete },
	Cables = { C(75, 80, 90), M.Metal },
}

-- Per-model overrides (same part names, different look).
local MODEL_LOOKS: { [string]: { [string]: { any } } } = {
	Brownstone = { Body = { C(95, 60, 45), M.Sandstone } },
	ArtDecoTower = { Body = { C(200, 190, 170), M.Limestone } },
	BillboardTower = { Body = { C(50, 50, 55), M.Concrete } },
	TrafficLight = { Pole = { C(30, 32, 30), M.Metal } },
}

-- Collision shapes. A Hull wraps every piece of a mesh in one convex shape, so meshes made
-- of separate strips (kerbs, sidewalks, pole + arm) would grow invisible slabs over the
-- road: those use PreciseConvexDecomposition. Small solid props use a Box.
local PRECISE = {
	BridgeDeck = true,
	BridgeTower = true,
	ExitSign = true,
	RampTile = true,
	StreetSegment = true,
	Intersection = true,
	TrafficLight = true,
	StreetLamp = true,
	RoadsideBillboard = true,
	ViaductDeck = true,
	ViaductPier = true,
	SubwayEntrance = true,
}
local BOX = { Hydrant = true, Newsstand = true, StreetSign = true, RouteShield = true }
-- Facade details never block anything (the building Body does).
local NO_COLLIDE = {
	Windows = true,
	Trim = true,
	Railings = true,
	FireEscape = true,
	AC = true,
	Awning1 = true,
	Awning2 = true,
	Awning3 = true,
	Awning4 = true,
	Mullions = true,
	Crown = true,
	ScreenFrames = true,
	Stoop = true,
	Door = true,
	TankLegs = true,
	WaterTank = true,
	Shopfront = true,
	Entrance = true,
	Cables = true,
	Lids = true,
	Joints = true,
}

local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = ReplicatedStorage
local nafis = assets:FindFirstChild("Nafis") or Instance.new("Folder")
nafis.Name = "Nafis"
nafis.Parent = assets
local cityFolder = nafis:FindFirstChild("City") or Instance.new("Folder")
cityFolder.Name = "City"
cityFolder.Parent = nafis

-- Imported models sit in Workspace as "City<Name>"; models already in the folder are
-- re-processed too (rerunning this script after changing the tables above).
local candidates = {}
for _, model in workspace:GetChildren() do
	if model:IsA("Model") and model.Name:sub(1, 4) == "City" then
		table.insert(candidates, { model = model, name = model.Name:sub(5) })
	end
end
for _, model in cityFolder:GetChildren() do
	if model:IsA("Model") then
		table.insert(candidates, { model = model, name = model.Name })
	end
end

local moved = {}
for _, candidate in candidates do
	local model = candidate.model
	local name = candidate.name
	local overrides = MODEL_LOOKS[name] or {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local look = overrides[part.Name] or LOOKS[part.Name]
			if look then
				part.Color = look[1]
				part.Material = look[2]
				part.Transparency = look[3] or 0
			end
			part.Anchored = true
			if part:IsA("MeshPart") then
				part.CollisionFidelity = if PRECISE[name]
					then Enum.CollisionFidelity.PreciseConvexDecomposition
					elseif BOX[name] then Enum.CollisionFidelity.Box
					else Enum.CollisionFidelity.Hull
			end
			-- Decorative bits never block cars.
			if
				NO_COLLIDE[part.Name]
				or part.Name == "Markings"
				or part.Name == "CentreLine"
				or part.Name == "Manhole"
			then
				part.CanCollide = false
				part.CanQuery = false
			end
		end
	end
	local old = cityFolder:FindFirstChild(name)
	if old and old ~= model then
		old:Destroy()
	end
	model.Name = name
	model:SetAttribute("Owner", "Nafis")
	model:SetAttribute("SourceFbx", `art/export/Nafis/City{name}.fbx`)
	model.Parent = cityFolder
	table.insert(moved, name)
end
table.sort(moved)
return `Moved {#moved}: {table.concat(moved, ", ")}`
