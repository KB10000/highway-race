--!strict
-- Installs Nafis's interior props, interior shells and zone buildings (2026-11-21):
--   art/export/Nafis/InteriorKit.fbx    (tools/blender/propkit.py, 48 props)  -> Assets/Nafis/InteriorKit/<Prop>
--   art/export/Nafis/InteriorShells.fbx (tools/blender/interiorshell.py)      -> Assets/Nafis/InteriorShells/<Shell>
--   art/export/Nafis/ZoneKit.fbx        (tools/blender/zonekit.py, 16 bldgs)  -> Assets/Nafis/ZoneKit/<Building>
--
-- 1. File > Import 3D each FBX (Scale Unit Stud, Anchored off, Set Pivot to Scene Origin on,
--    Merge Meshes off, Insert into Workspace on). If Start Import does nothing, double-click
--    the queued row and press Import in its own preview window.
-- 2. Run this file in the command bar. The kit and shells import as flat lists of
--    "<Prop>__<Material>" parts; each prop becomes a Model named <Prop> holding parts named
--    <Material>. Every part is painted from the Blender material colours (Import 3D drops them).
-- Running it again with nothing in Workspace just re-paints the installed kits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local M = Enum.Material

local function srgb(r: number, g: number, b: number): Color3
	local function c(v: number): number
		return math.clamp(v, 0, 1) ^ (1 / 2.2)
	end
	return Color3.new(c(r), c(g), c(b))
end

type Paint = { Color3 | Enum.Material | number }

-- propkit.py MATS + interiorshell.py materials (linear RGB -> sRGB), Roblox material, transparency
local KIT: { [string]: Paint } = {
	Wood = { srgb(0.45, 0.3, 0.18), M.Wood },
	DarkWood = { srgb(0.2, 0.13, 0.08), M.Wood },
	Metal = { srgb(0.62, 0.64, 0.67), M.Metal },
	Black = { srgb(0.05, 0.05, 0.055), M.SmoothPlastic },
	White = { srgb(0.9, 0.9, 0.88), M.SmoothPlastic },
	Fabric = { srgb(0.2, 0.28, 0.4), M.Fabric },
	Leather = { srgb(0.32, 0.16, 0.1), M.Leather },
	Velvet = { srgb(0.45, 0.08, 0.2), M.Fabric },
	Screen = { srgb(0.3, 0.6, 1.0), M.Neon },
	Neon = { srgb(1.0, 0.2, 0.75), M.Neon },
	NeonCyan = { srgb(0.1, 0.9, 1.0), M.Neon },
	Lamp = { srgb(1.0, 0.88, 0.62), M.Neon },
	Plant = { srgb(0.16, 0.42, 0.15), M.Grass },
	Pot = { srgb(0.55, 0.32, 0.22), M.Brick },
	Glass = { srgb(0.6, 0.75, 0.82), M.Glass, 0.4 },
	Water = { srgb(0.1, 0.45, 0.65), M.Glass, 0.3 },
	Felt = { srgb(0.05, 0.38, 0.18), M.Fabric },
	Rubber = { srgb(0.12, 0.12, 0.13), M.Rubber },
	Concrete = { srgb(0.55, 0.55, 0.53), M.Concrete },
	Yellow = { srgb(0.95, 0.72, 0.1), M.SmoothPlastic },
	Red = { srgb(0.75, 0.1, 0.1), M.SmoothPlastic },
	Marble = { srgb(0.88, 0.87, 0.84), M.Marble },
	Gold = { srgb(0.9, 0.7, 0.3), M.Metal },
	Carpet = { srgb(0.18, 0.19, 0.22), M.Fabric },
	Ceiling = { srgb(0.82, 0.82, 0.8), M.SmoothPlastic },
	Wall = { srgb(0.72, 0.7, 0.66), M.SmoothPlastic },
	Panel = { srgb(1.0, 0.97, 0.9), M.Neon },
	Window = { srgb(0.25, 0.35, 0.45), M.Glass, 0.5 },
	Mullion = { srgb(0.15, 0.16, 0.18), M.Metal },
	Steel = { srgb(0.7, 0.72, 0.75), M.Metal },
}

-- zonekit.py materials
local Z = {
	brick = { srgb(0.45, 0.2, 0.15), M.Brick },
	brickDark = { srgb(0.3, 0.14, 0.11), M.Brick },
	concrete = { srgb(0.62, 0.61, 0.58), M.Concrete },
	metal = { srgb(0.55, 0.58, 0.6), M.CorrodedMetal },
	rust = { srgb(0.45, 0.25, 0.12), M.CorrodedMetal },
	glass = { srgb(0.1, 0.14, 0.2), M.Glass },
	lit = { srgb(1.0, 0.85, 0.55), M.Neon },
	siding = { srgb(0.85, 0.83, 0.76), M.WoodPlanks },
	sidingBlue = { srgb(0.48, 0.6, 0.72), M.WoodPlanks },
	roof = { srgb(0.22, 0.22, 0.24), M.Slate },
	red = { srgb(0.55, 0.08, 0.06), M.WoodPlanks },
	wood = { srgb(0.5, 0.36, 0.22), M.Wood },
	awning = { srgb(0.1, 0.45, 0.25), M.Fabric },
	sign = { srgb(0.95, 0.3, 0.15), M.Neon },
	steel = { srgb(0.15, 0.15, 0.16), M.Metal },
} :: { [string]: Paint }

-- building kind -> part -> material (zonekit.py's builders)
local ZONE: { [string]: { [string]: Paint } } = {
	Warehouse = { Walls = Z.metal, Roof = Z.rust, Doors = Z.steel },
	Factory = { Walls = Z.brickDark, Windows = Z.lit, Stacks = Z.concrete },
	Depot = { Walls = Z.concrete, Doors = Z.metal },
	WalkUp = { Walls = Z.brick, Windows = Z.glass, FireEscape = Z.steel },
	CornerStore = { Walls = Z.brickDark, Windows = Z.lit, Awning = Z.awning, Sign = Z.sign },
	Projects = { Walls = Z.brick, Windows = Z.glass },
	House = { Walls = Z.siding, Roof = Z.roof, Windows = Z.lit, GarageDoor = Z.concrete },
	Duplex = { Walls = Z.sidingBlue, Roof = Z.roof, Windows = Z.glass },
	Strip = { Walls = Z.concrete, Windows = Z.lit, Signs = Z.sign },
	Farmhouse = { Walls = Z.siding, Roof = Z.roof, Porch = Z.wood, Windows = Z.lit },
	Barn = { Walls = Z.red, Roof = Z.roof, Door = Z.wood },
	Silo = { Walls = Z.concrete, Dome = Z.metal },
}

local function apply(part: BasePart, p: Paint?, solid: boolean?)
	if not p then
		return
	end
	part.Color = p[1] :: Color3
	part.Material = p[2] :: Enum.Material
	part.Transparency = (p[3] :: number?) or 0
	part.CastShadow = p[2] ~= M.Neon and p[2] ~= M.Glass
	part.Anchored = true
	part.CanCollide = solid == true
	part.CanQuery = solid == true
	part.CanTouch = false
end

local assets = ReplicatedStorage:WaitForChild("Assets")
local nafis = assets:WaitForChild("Nafis")
local function folder(name: string): Folder
	local f = nafis:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = nafis
	end
	return f :: Folder
end

local report = {}

-- InteriorKit / InteriorShells: flat "<Prop>__<Material>" parts -> one Model per prop
for _, kitName in { "InteriorKit", "InteriorShells" } do
	local target = folder(kitName)
	local imported = workspace:FindFirstChild(kitName)
	if imported then
		local made = 0
		for _, part in imported:GetDescendants() do
			if part:IsA("BasePart") then
				local prop, mat = part.Name:match("^(.-)__(.+)$")
				if prop and mat then
					local model = target:FindFirstChild(prop)
					if not model then
						model = Instance.new("Model")
						model.Name = prop
						model.Parent = target
						made += 1
					end
					part.Name = mat
					part.Parent = model
				end
			end
		end
		imported:Destroy()
		table.insert(report, `{kitName}: {made} models grouped`)
	end
	for _, model in target:GetChildren() do
		if model:IsA("Model") then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					apply(part, KIT[part.Name])
				end
			end
			-- pivot at the prop's bottom centre: TowerInterior / Interiors PivotTo the floor spot
			model.PrimaryPart = nil
			local box, size = model:GetBoundingBox()
			model.WorldPivot = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))
		end
	end
	table.insert(report, `{kitName}: {#target:GetChildren()} installed`)
end

-- ZoneKit: one Model per building already; paint by building kind + part name
local zone = folder("ZoneKit")
local zoneImport = workspace:FindFirstChild("ZoneKit")
if zoneImport then
	for _, building in zoneImport:GetChildren() do
		local old = zone:FindFirstChild(building.Name)
		if old then
			old:Destroy()
		end
		building.Parent = zone
	end
	zoneImport:Destroy()
end
for _, building in zone:GetChildren() do
	local kind = building.Name:gsub("^(%u%l+)", ""):gsub("%d+$", "")
	local scheme = ZONE[kind]
	if scheme then
		if building.Name == "SuburbHouse2" then
			scheme = table.clone(scheme)
			scheme.Walls = Z.sidingBlue
		end
		for _, part in building:GetDescendants() do
			if part:IsA("BasePart") then
				local suffix = part.Name:match("_(%w+)$") or part.Name
				apply(part, scheme[suffix], true) -- buildings stay solid
			end
		end
	end
end
table.insert(report, `ZoneKit: {#zone:GetChildren()} installed`)

print("SetupInteriorAndZoneKits: " .. table.concat(report, ", "))
return table.concat(report, ", ")
