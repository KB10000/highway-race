--!strict
-- Installs the remodelled player cars (tools/blender/detailcars.py 2026-11-23, on startercars.py specs): the 7 starters
-- plus NissonZed, Stallion, AvdiRS3, Suprema, MercC63, BmvM3, NissonGTX and the supercars Porshe991,
-- CorvettZR1, AvdiR8, Hurricane, Ferrara812, McLaronP1, Chyron.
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
	NissonZed = Color3.fromRGB(242, 184, 10),
	Stallion = Color3.fromRGB(15, 108, 210), -- Grabber Blue (Stallion v2 rebuild, 2026-12-12)
	AvdiRS3 = Color3.fromRGB(36, 115, 41),
	Suprema = Color3.fromRGB(242, 90, 10),
	MercC63 = Color3.fromRGB(77, 82, 87),
	BmvM3 = Color3.fromRGB(10, 84, 56),
	NissonGTX = Color3.fromRGB(56, 61, 69),
	Porshe991 = Color3.fromRGB(31, 140, 184),
	CorvettZR1 = Color3.fromRGB(13, 84, 217),
	AvdiR8 = Color3.fromRGB(148, 153, 161),
	Hurricane = Color3.fromRGB(107, 199, 13),
	Ferrara812 = Color3.fromRGB(199, 8, 8),
	McLaronP1 = Color3.fromRGB(250, 107, 10),
	Chyron = Color3.fromRGB(13, 23, 61),
}
local RIMS = {
	ElantisN = Color3.fromRGB(16, 16, 18),
	CivixR = Color3.fromRGB(14, 14, 16),
	MercC3 = Color3.fromRGB(158, 160, 168),
	TLS = Color3.fromRGB(14, 14, 16),
	KamriTRS = Color3.fromRGB(12, 12, 14),
	AvdiS5 = Color3.fromRGB(140, 143, 153),
	BmvM44 = Color3.fromRGB(58, 58, 62),
	NissonZed = Color3.fromRGB(20, 20, 23),
	Stallion = Color3.fromRGB(15, 15, 17),
	AvdiRS3 = Color3.fromRGB(31, 31, 33),
	Suprema = Color3.fromRGB(179, 181, 189),
	MercC63 = Color3.fromRGB(13, 13, 14),
	BmvM3 = Color3.fromRGB(107, 82, 36),
	NissonGTX = Color3.fromRGB(26, 26, 28),
	Porshe991 = Color3.fromRGB(168, 171, 179),
	CorvettZR1 = Color3.fromRGB(20, 20, 23),
	AvdiR8 = Color3.fromRGB(26, 26, 28),
	Hurricane = Color3.fromRGB(15, 15, 17),
	Ferrara812 = Color3.fromRGB(31, 31, 33),
	McLaronP1 = Color3.fromRGB(26, 26, 28),
	Chyron = Color3.fromRGB(140, 143, 153),
}
local CALIPERS = {
	MercC3 = Color3.fromRGB(82, 82, 88),
	BmvM44 = Color3.fromRGB(14, 58, 190),
	MercC63 = Color3.fromRGB(217, 166, 10),
	CorvettZR1 = Color3.fromRGB(242, 191, 13),
	Hurricane = Color3.fromRGB(217, 140, 26),
	Ferrara812 = Color3.fromRGB(235, 191, 13),
	McLaronP1 = Color3.fromRGB(217, 217, 224),
	Chyron = Color3.fromRGB(13, 64, 204),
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

type Style = { color: Color3?, material: Enum.Material?, transparency: number? }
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
		-- clear cover over the lamp pockets (tools/blender/detailcars.py, 2026-11-23)
		Lens = { color = Color3.fromRGB(235, 240, 245), material = Enum.Material.Glass, transparency = 0.75 },
		Plate = { color = Color3.fromRGB(232, 234, 238), material = Enum.Material.SmoothPlastic }, -- blank plate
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
				if style.transparency then
					part.Transparency = style.transparency
					part.CastShadow = false
				end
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
