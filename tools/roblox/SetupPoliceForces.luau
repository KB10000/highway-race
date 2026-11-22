--!strict
-- Installs the detailed 5+ star police forces (art/blender/Abdur/HeavyForces.py, 2026-11-19):
-- ArmyTank, SwatVan, ArmyTruck, PoliceHelicopter, UFO.
--
-- 1. File > Import 3D each art/export/Abdur/<Name>.fbx (Scale Unit Stud, Anchored off,
--    Set Pivot to Scene Origin on, Merge Meshes off, Insert into Workspace on).
-- 2. Run this file in the Studio command bar (or execute_luau). For every Workspace model named
--    after one of the five it moves the old ReplicatedStorage/Assets/Abdur/Vehicles/<Name> to
--    ServerStorage/OldPoliceSkins (rollback), copies the old model's attributes, paints every
--    part by name (Import 3D drops the Blender colours) and parents it into Assets/Abdur/Vehicles.
-- Running it again with nothing in Workspace re-applies the paint to the installed models.
-- Colours are the ones HeavyForces.py prints (sRGB); keep the two in step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local M = Enum.Material
type Paint = { any }

-- [part] = { r, g, b, material, transparency? }
local PAINT: { [string]: { [string]: Paint } } = {
	ArmyTank = {
		Hull = { 101, 111, 76, M.Metal },
		Armour = { 108, 117, 83, M.Metal },
		Tracks = { 52, 52, 52, M.DiamondPlate },
		Wheels = { 41, 41, 43, M.Rubber },
		Hubs = { 97, 104, 71, M.Metal },
		Turret = { 101, 111, 76, M.Metal },
		Barrel = { 85, 93, 65, M.Metal },
		Details = { 62, 64, 65, M.Metal },
		Gear = { 148, 138, 108, M.Fabric },
		CamoDark = { 56, 62, 48, M.Metal },
		CamoTan = { 160, 148, 111, M.Metal },
		Glass = { 43, 71, 81, M.Glass },
		Headlights = { 255, 249, 230, M.Neon },
		Taillights = { 230, 43, 43, M.Neon },
	},
	SwatVan = {
		Body = { 43, 47, 53, M.Metal },
		Doors = { 79, 81, 87, M.DiamondPlate },
		Glass = { 52, 62, 76, M.Glass, 0.2 },
		Wheels = { 41, 41, 43, M.Rubber },
		Rims = { 97, 97, 101, M.Metal },
		Trim = { 56, 56, 59, M.Metal },
		Livery = { 230, 230, 228, M.SmoothPlastic },
		LightLeft = { 255, 59, 59, M.Neon },
		LightRight = { 59, 108, 255, M.Neon },
		PushBar = { 65, 65, 68, M.DiamondPlate },
		Headlights = { 255, 249, 230, M.Neon },
		Taillights = { 230, 43, 43, M.Neon },
	},
	ArmyTruck = {
		Body = { 101, 111, 76, M.Metal },
		Doors = { 93, 103, 71, M.Metal },
		Canvas = { 123, 120, 90, M.Fabric },
		Straps = { 85, 83, 62, M.Fabric },
		Glass = { 52, 62, 76, M.Glass, 0.2 },
		Wheels = { 41, 41, 43, M.Rubber },
		Rims = { 90, 97, 68, M.Metal },
		Trim = { 62, 64, 65, M.Metal },
		Livery = { 230, 230, 228, M.SmoothPlastic },
		LightLeft = { 255, 59, 59, M.Neon },
		LightRight = { 59, 108, 255, M.Neon },
		PushBar = { 59, 60, 59, M.Metal },
		Headlights = { 255, 249, 230, M.Neon },
		Taillights = { 230, 43, 43, M.Neon },
	},
	PoliceHelicopter = {
		Body = { 52, 62, 93, M.SmoothPlastic },
		Glass = { 65, 81, 97, M.Glass, 0.25 },
		Livery = { 230, 230, 228, M.SmoothPlastic },
		TailBoom = { 52, 62, 93, M.SmoothPlastic },
		Rotor = { 59, 59, 62, M.Metal },
		TailRotor = { 59, 59, 62, M.Metal },
		Skids = { 65, 65, 68, M.Metal },
		Trim = { 71, 74, 79, M.Metal },
		Searchlight = { 255, 251, 241, M.Neon },
		LightLeft = { 255, 59, 59, M.Neon },
		LightRight = { 59, 108, 255, M.Neon },
	},
	UFO = {
		Hull = { 186, 191, 202, M.Metal },
		Seams = { 90, 93, 104, M.Metal },
		Dome = { 97, 255, 168, M.Neon, 0.35 },
		DomeFrame = { 148, 152, 164, M.Metal },
		Pilot = { 43, 65, 52, M.SmoothPlastic },
		RimLights = { 217, 136, 255, M.Neon },
		Pods = { 117, 120, 133, M.Metal },
		Thrusters = { 136, 138, 148, M.Metal },
		Core = { 123, 249, 255, M.Neon },
		Emitter = { 158, 255, 202, M.Neon },
		Legs = { 148, 150, 158, M.Metal },
	},
}

local function paint(model: Model, scheme: { [string]: Paint })
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local p = scheme[part.Name]
		if not p then
			continue
		end
		part.Color = Color3.fromRGB(p[1], p[2], p[3])
		part.Material = p[4]
		part.Transparency = p[5] or 0
		part.CastShadow = p[4] ~= M.Neon and p[4] ~= M.Glass
		if part:IsA("MeshPart") then
			part.DoubleSided = false
		end
	end
end

local vehicles = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Abdur"):WaitForChild("Vehicles")
local backup = ServerStorage:FindFirstChild("OldPoliceSkins")
if not backup then
	backup = Instance.new("Folder")
	backup.Name = "OldPoliceSkins"
	backup.Parent = ServerStorage
end

local report = {}
for name, scheme in PAINT do
	local fresh = workspace:FindFirstChild(name)
	if fresh and fresh:IsA("Model") then
		local old = vehicles:FindFirstChild(name)
		if old then
			for key, value in old:GetAttributes() do
				if string.sub(key, 1, 4) ~= "RBX_" then -- Studio's own (e.g. RBX_ReimportId) can't be set
					fresh:SetAttribute(key, value)
				end
			end
			old.Name = name .. "_" .. os.date("%Y%m%d")
			old.Parent = backup
		end
		fresh:SetAttribute("Owner", "Abdur")
		fresh.Parent = vehicles
		table.insert(report, name .. " installed")
	end
	local installed = vehicles:FindFirstChild(name)
	if installed and installed:IsA("Model") then
		paint(installed, scheme)
		table.insert(report, name .. " painted")
	end
end
print("SetupPoliceForces: " .. table.concat(report, ", "))
return report
