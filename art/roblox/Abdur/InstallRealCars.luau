--!strict
-- Installs the real-size kit cars (Abdur, 2026-12-10; art/blender/Abdur/carkit_abdur.py, exported by
-- art/blender/Abdur/export_real_cars_abdur.py at 4 studs per metre).
--
-- 1. File > Import 3D each art/export/Abdur/<Id>Car.fbx (Scale Unit Stud, Anchored off, Set Pivot to
--    Scene Origin on, Merge Meshes off, Add to Workspace on).
-- 2. Run this in the command bar (or execute_luau). For each Workspace model "<Id>Car" it moves the
--    installed ReplicatedStorage/Assets/Nafis/Vehicles/<Id> to ServerStorage/OldCarSkins/<Id>_<date>
--    (rollback: move it back and rename it to <Id>), installs the new one and paints it by part name.
-- Same paint table as tools/roblox/SetupCarSkins.luau, except Accents: red only on the cars whose
-- accents are red in the build (Civix, Kamri, Elantis); black trim on the others.
-- Rollback for all seven: ROLLBACK = true below.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ROLLBACK = false

local PAINT = {
	TLS = Color3.fromRGB(230, 230, 232),
	CivixR = Color3.fromRGB(226, 228, 230),
	MercC3 = Color3.fromRGB(168, 171, 176),
	AvdiS5 = Color3.fromRGB(14, 30, 86),
	BmvM44 = Color3.fromRGB(16, 26, 62),
	KamriTRS = Color3.fromRGB(230, 230, 232),
	ElantisN = Color3.fromRGB(141, 143, 148),
}
local RIMS = {
	TLS = Color3.fromRGB(60, 62, 66), -- Shark Gray
	CivixR = Color3.fromRGB(14, 14, 16),
	MercC3 = Color3.fromRGB(158, 160, 168),
	AvdiS5 = Color3.fromRGB(140, 143, 153),
	BmvM44 = Color3.fromRGB(40, 41, 44),
	KamriTRS = Color3.fromRGB(12, 12, 14),
	ElantisN = Color3.fromRGB(16, 16, 18),
}
local CALIPERS = {
	MercC3 = Color3.fromRGB(82, 82, 88),
	BmvM44 = Color3.fromRGB(14, 58, 190),
}
local RED_ACCENTS = { CivixR = true, KamriTRS = true, ElantisN = true }
local RED = Color3.fromRGB(196, 12, 16)
local BLACK = Color3.fromRGB(18, 18, 20)
local GLOSS: { [string]: number } = {
	Body = 0.12,
	Mirrors = 0.12,
	Chrome = 0.35,
	Rims = 0.15,
	Trim = 0.05,
	Spoiler = 0.08,
	RearGlass = 0.15,
	Screens = 0.3,
}

type Style = { color: Color3, material: Enum.Material, transparency: number? }
local function styleFor(id: string, name: string): Style?
	local byName: { [string]: Style } = {
		Body = { color = PAINT[id], material = Enum.Material.SmoothPlastic },
		Mirrors = { color = PAINT[id], material = Enum.Material.SmoothPlastic },
		Glass = { color = Color3.fromRGB(25, 35, 45), material = Enum.Material.Glass },
		-- CarBuilder only styles "Glass" (the front glass it seats the driver from); match it here
		RearGlass = { color = Color3.fromRGB(25, 35, 45), material = Enum.Material.Glass, transparency = 0.5 }, -- v15: windows are open, show the cabin
		Trim = { color = BLACK, material = Enum.Material.SmoothPlastic },
		Chrome = { color = Color3.fromRGB(200, 202, 208), material = Enum.Material.Metal },
		Accents = {
			color = if RED_ACCENTS[id] then RED else BLACK,
			material = Enum.Material.SmoothPlastic,
		},
		GrilleMesh = { color = Color3.fromRGB(32, 32, 34), material = Enum.Material.Metal },
		Headlights = { color = Color3.fromRGB(255, 250, 240), material = Enum.Material.Neon },
		Taillights = { color = Color3.fromRGB(200, 12, 12), material = Enum.Material.Neon },
		Wheels = { color = Color3.fromRGB(22, 22, 24), material = Enum.Material.SmoothPlastic },
		Rims = { color = RIMS[id], material = Enum.Material.Metal },
		Brakes = { color = Color3.fromRGB(92, 92, 98), material = Enum.Material.Metal },
		Calipers = { color = CALIPERS[id] or RED, material = Enum.Material.SmoothPlastic },
		Interior = { color = Color3.fromRGB(20, 20, 22), material = Enum.Material.Fabric },
		-- v16 cabin: satin metal bezels, pedals and handles; gloss-black screens
		InteriorTrim = { color = Color3.fromRGB(110, 112, 118), material = Enum.Material.Metal },
		Screens = { color = Color3.fromRGB(8, 10, 14), material = Enum.Material.Glass },
		Spoiler = { color = Color3.fromRGB(14, 14, 16), material = Enum.Material.SmoothPlastic },
	}
	return byName[name]
end

local function paintSkin(id: string, model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local style = styleFor(id, part.Name)
			if style then
				part.Color = style.color
				part.Material = style.material
				part.Reflectance = GLOSS[part.Name] or 0
				if style.transparency then
					part.Transparency = style.transparency
				end
			end
			part.Anchored = false
		end
	end
	model:SetAttribute("RealSize", true)
	model:SetAttribute("StudsPerMetre", 4)
end

local vehicles = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Nafis"):WaitForChild("Vehicles")
local backup = ServerStorage:FindFirstChild("OldCarSkins")
if not backup then
	backup = Instance.new("Folder")
	backup.Name = "OldCarSkins"
	backup.Parent = ServerStorage
end

local report = {}
for id in PAINT do
	local current = vehicles:FindFirstChild(id)
	if ROLLBACK then
		-- newest backup that is not a real-size car
		local best: Instance? = nil
		for _, m in backup:GetChildren() do
			if m.Name:sub(1, #id + 1) == id .. "_" and not m:GetAttribute("RealSize") then
				if not best or m.Name > best.Name then
					best = m
				end
			end
		end
		if best and current and current:GetAttribute("RealSize") then
			current.Name = id .. "_real_" .. os.date("%Y%m%d%H%M")
			current.Parent = backup
			best.Name = id
			best.Parent = vehicles
			table.insert(report, id .. ": rolled back")
		end
		continue
	end
	local fresh = workspace:FindFirstChild(id .. "Car")
	if fresh and fresh:IsA("Model") then
		if current then
			current.Name = id .. "_" .. os.date("%Y%m%d%H%M")
			current.Parent = backup
		end
		fresh.Name = id
		fresh.Parent = vehicles
		paintSkin(id, fresh)
		table.insert(report, id .. ": installed")
	else
		table.insert(report, id .. ": nothing in Workspace")
	end
end
table.sort(report)
return table.concat(report, "\n")
