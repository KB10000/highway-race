--!strict
-- Installs the rebuilt AI traffic vehicles (2026-11-20): Sedan, Hatchback, SUV
-- (tools/blender/trafficcars.py) and BoxTruck, OilTanker, CityBus, SchoolBus, GarbageTruck,
-- CementMixer, Ambulance, FireTruck (art/blender/Abdur/TrafficFleet.py).
--
-- 1. File > Import 3D each art/export/Nafis/Traffic<Skin>.fbx (Scale Unit Stud, Anchored off,
--    Set Pivot to Scene Origin on, Merge Meshes off, Insert into Workspace on).
-- 2. Run this file in the Studio command bar (or execute_luau). For every Workspace model named
--    "Traffic<Skin>" (or "<Skin>") it moves the old ReplicatedStorage/Assets/Nafis/Traffic/<Skin>
--    to ServerStorage/OldTrafficSkins (rollback), renames the new one to <Skin>, gives every part
--    its stock colour / material by name (Import 3D drops the Blender colours) and parents it
--    into Assets/Nafis/Traffic. CarBuilder / TrafficPaint / Server/Traffic still recolour Body,
--    Roof, Mirrors, Stripe, Ladder, LightBar* and the kit parts at spawn.
-- Running it again with nothing in Workspace just re-applies the colours.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local SKINS = {
	"Sedan",
	"Hatchback",
	"SUV",
	"BoxTruck",
	"OilTanker",
	"CityBus",
	"SchoolBus",
	"GarbageTruck",
	"CementMixer",
	"Ambulance",
	"FireTruck",
}

local M = Enum.Material
type Style = { color: Color3?, material: Enum.Material?, reflectance: number? }

local BY_NAME: { [string]: Style } = {
	Body = { material = M.SmoothPlastic, reflectance = 0.06 },
	Roof = { material = M.SmoothPlastic, reflectance = 0.06 },
	Mirrors = { material = M.SmoothPlastic },
	Glass = { color = Color3.fromRGB(30, 38, 48), material = M.Glass },
	Headlights = { color = Color3.fromRGB(255, 250, 237), material = M.Neon },
	Taillights = { color = Color3.fromRGB(200, 25, 25), material = M.Neon },
	Glow = { color = Color3.fromRGB(255, 177, 59), material = M.Neon },
	Trim = { color = Color3.fromRGB(205, 207, 211), material = M.Metal },
	Chrome = { color = Color3.fromRGB(205, 207, 211), material = M.Metal, reflectance = 0.2 },
	Rims = { color = Color3.fromRGB(190, 192, 198), material = M.Metal },
	Wheels = { color = Color3.fromRGB(30, 30, 32), material = M.SmoothPlastic },
	Brakes = { color = Color3.fromRGB(110, 110, 115), material = M.Metal },
	Detail = { color = Color3.fromRGB(45, 45, 48), material = M.SmoothPlastic },
	GrilleMesh = { color = Color3.fromRGB(25, 25, 27), material = M.SmoothPlastic },
	BPillar = { color = Color3.fromRGB(16, 16, 18), material = M.SmoothPlastic },
	Interior = { color = Color3.fromRGB(28, 28, 30), material = M.SmoothPlastic },
	Chassis = { color = Color3.fromRGB(55, 55, 58), material = M.Metal },
	Doors = { color = Color3.fromRGB(200, 202, 206), material = M.Metal },
	RoofUnit = { color = Color3.fromRGB(215, 218, 222), material = M.SmoothPlastic },
	WaterTank = { color = Color3.fromRGB(60, 120, 200), material = M.SmoothPlastic },
	StopArm = { color = Color3.fromRGB(200, 20, 20), material = M.SmoothPlastic },
	Stripe = { material = M.SmoothPlastic },
	Ladder = { color = Color3.fromRGB(190, 192, 196), material = M.Metal },
	LightBarA = { color = Color3.fromRGB(90, 10, 10), material = M.SmoothPlastic },
	LightBarB = { color = Color3.fromRGB(110, 110, 110), material = M.SmoothPlastic },
	LightBarB2 = { color = Color3.fromRGB(110, 110, 110), material = M.SmoothPlastic },
}
-- Per-vehicle colours: the stock Body (the spawn paints it anyway) and the Livery.
local BODY = {
	Sedan = Color3.fromRGB(150, 155, 170),
	Hatchback = Color3.fromRGB(190, 60, 55),
	SUV = Color3.fromRGB(60, 90, 70),
	BoxTruck = Color3.fromRGB(235, 235, 232),
	OilTanker = Color3.fromRGB(200, 204, 212),
	CityBus = Color3.fromRGB(242, 244, 247),
	SchoolBus = Color3.fromRGB(255, 184, 0),
	GarbageTruck = Color3.fromRGB(26, 115, 38),
	CementMixer = Color3.fromRGB(217, 217, 209),
	Ambulance = Color3.fromRGB(240, 240, 236),
	FireTruck = Color3.fromRGB(190, 18, 18),
}
local LIVERY = {
	OilTanker = Color3.fromRGB(190, 25, 25),
	CityBus = Color3.fromRGB(20, 90, 200),
	GarbageTruck = Color3.fromRGB(235, 235, 230),
	CementMixer = Color3.fromRGB(235, 110, 20),
}
local STRIPE = {
	Ambulance = Color3.fromRGB(210, 20, 20),
	FireTruck = Color3.fromRGB(240, 210, 60),
}

local function paintSkin(skin: string, model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local style = BY_NAME[part.Name]
			local color = style and style.color
			if part.Name == "Body" or part.Name == "Roof" or part.Name == "Mirrors" then
				color = BODY[skin]
			elseif part.Name == "Livery" then
				color = LIVERY[skin]
				style = { material = M.SmoothPlastic }
			elseif part.Name == "Stripe" then
				color = STRIPE[skin]
			end
			if color then
				part.Color = color
			end
			if style then
				part.Material = style.material or part.Material
				part.Reflectance = style.reflectance or 0
			end
			part.Anchored = false
			part.CanCollide = false
		end
	end
end

local assets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Nafis")
local traffic = assets:FindFirstChild("Traffic")
if not traffic then
	traffic = Instance.new("Folder")
	traffic.Name = "Traffic"
	traffic.Parent = assets
end
local backup = ServerStorage:FindFirstChild("OldTrafficSkins")
if not backup then
	backup = Instance.new("Folder")
	backup.Name = "OldTrafficSkins"
	backup.Parent = ServerStorage
end

local report = {}
for _, skin in SKINS do
	local fresh = workspace:FindFirstChild("Traffic" .. skin) or workspace:FindFirstChild(skin)
	if fresh and fresh:IsA("Model") then
		local old = traffic:FindFirstChild(skin)
		if old then
			old.Name = skin .. "_" .. os.date("%Y%m%d%H%M")
			old.Parent = backup
		end
		fresh.Name = skin
		fresh.Parent = traffic
		table.insert(report, skin .. ": installed")
	end
	local model = traffic:FindFirstChild(skin)
	if model and model:IsA("Model") then
		paintSkin(skin, model)
		table.insert(report, skin .. ": painted")
	else
		table.insert(report, skin .. ": MISSING")
	end
end
table.sort(report)
print(table.concat(report, "\n"))
return table.concat(report, "\n")
