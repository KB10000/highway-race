--!strict
-- Installs the 7 remodelled starter cars (tools/blender/startercars.py, 2026-11-17).
--
-- 1. File > Import 3D each art/export/Nafis/<Id>Car.fbx (Scale Unit Stud, Anchored off,
--    Set Pivot to Scene Origin on, Merge Meshes off, Insert into Workspace on).
-- 2. Run this file in the Studio command bar (or execute_luau). For every Workspace model named
--    "<Id>Car" (or "<Id>") it moves the old ReplicatedStorage/Assets/Nafis/Vehicles/<Id> to
--    ServerStorage/OldCarSkins (rollback), renames the new model to <Id>, gives every part its stock
--    colour / material by name and parents it into Assets/Nafis/Vehicles.
-- Running it again with nothing in Workspace just re-applies the colours to the installed skins.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local IDS = {
	ElantisN = Color3.fromRGB(141, 143, 148),
	CivixR = Color3.fromRGB(226, 228, 230),
	MercC3 = Color3.fromRGB(168, 171, 176),
	TLS = Color3.fromRGB(230, 230, 232),
	KamriTRS = Color3.fromRGB(230, 230, 232),
	AvdiS5 = Color3.fromRGB(14, 30, 86),
	BmvM44 = Color3.fromRGB(16, 26, 62),
}
local RIMS = {
	ElantisN = Color3.fromRGB(16, 16, 18),
	CivixR = Color3.fromRGB(14, 14, 16),
	MercC3 = Color3.fromRGB(158, 160, 168),
	TLS = Color3.fromRGB(14, 14, 16),
	KamriTRS = Color3.fromRGB(12, 12, 14),
	AvdiS5 = Color3.fromRGB(140, 143, 153),
	BmvM44 = Color3.fromRGB(58, 58, 62),
}
local CALIPERS = {
	MercC3 = Color3.fromRGB(82, 82, 88),
	BmvM44 = Color3.fromRGB(14, 58, 190),
}
local RED = Color3.fromRGB(196, 12, 16)
local GLOSS: { [string]: number } = {
	Body = 0.12,
	Roof = 0.12,
	Mirrors = 0.12,
	Chrome = 0.35,
	Rims = 0.15,
	Trim = 0.05,
	Wing = 0.08,
	Spoiler = 0.08,
}

type Style = { color: Color3?, material: Enum.Material? }
local function styleFor(id: string, name: string): Style?
	local paint = IDS[id]
	local byName: { [string]: Style } = {
		Body = { color = paint, material = Enum.Material.SmoothPlastic },
		Roof = { color = paint, material = Enum.Material.SmoothPlastic },
		Mirrors = { color = paint, material = Enum.Material.SmoothPlastic },
		Glass = { color = Color3.fromRGB(25, 35, 45), material = Enum.Material.Glass },
		Trim = { color = Color3.fromRGB(18, 18, 20), material = Enum.Material.SmoothPlastic },
		BPillar = { color = Color3.fromRGB(18, 18, 20), material = Enum.Material.SmoothPlastic },
		Chrome = { color = Color3.fromRGB(200, 202, 208), material = Enum.Material.Metal },
		Accents = { color = RED, material = Enum.Material.SmoothPlastic },
		GrilleMesh = { color = Color3.fromRGB(32, 32, 34), material = Enum.Material.Metal },
		Headlights = { color = Color3.fromRGB(255, 250, 240), material = Enum.Material.Neon },
		Taillights = { color = Color3.fromRGB(200, 12, 12), material = Enum.Material.Neon },
		Wheels = { color = Color3.fromRGB(22, 22, 24), material = Enum.Material.SmoothPlastic },
		Rims = { color = RIMS[id], material = Enum.Material.Metal },
		Brakes = { color = Color3.fromRGB(92, 92, 98), material = Enum.Material.Metal },
		Calipers = { color = CALIPERS[id] or RED, material = Enum.Material.SmoothPlastic },
		Interior = { color = Color3.fromRGB(20, 20, 22), material = Enum.Material.Fabric },
		Wing = { color = Color3.fromRGB(14, 14, 16), material = Enum.Material.SmoothPlastic },
		Spoiler = { color = Color3.fromRGB(14, 14, 16), material = Enum.Material.SmoothPlastic },
	}
	return byName[name]
end

local function paintSkin(id: string, model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local style = styleFor(id, part.Name)
			if style then
				part.Color = style.color or part.Color
				part.Material = style.material or part.Material
				-- glossy paint, bright chrome; CarBuilder only recolours, so this survives into each car
				part.Reflectance = GLOSS[part.Name] or 0
			end
			part:SetAttribute("StockColor", nil)
		end
	end
end

local vehicles = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Nafis"):WaitForChild("Vehicles")
local backup = ServerStorage:FindFirstChild("OldCarSkins")
if not backup then
	backup = Instance.new("Folder")
	backup.Name = "OldCarSkins"
	backup.Parent = ServerStorage
end

local report = {}
for id in IDS do
	local fresh = workspace:FindFirstChild(id .. "Car") or workspace:FindFirstChild(id)
	if fresh and fresh:IsA("Model") then
		local old = vehicles:FindFirstChild(id)
		if old then
			old.Name = id .. "_" .. os.date("%Y%m%d%H%M")
			old.Parent = backup
		end
		fresh.Name = id
		fresh.Parent = vehicles
		table.insert(report, id .. ": installed")
	end
	local skin = vehicles:FindFirstChild(id)
	if skin and skin:IsA("Model") then
		paintSkin(id, skin)
		table.insert(report, id .. ": painted")
	else
		table.insert(report, id .. ": MISSING")
	end
end
table.sort(report)
print(table.concat(report, "\n"))
return table.concat(report, "\n")
