--!strict
-- Installs the Blender street props (art/blender/Abdur/StreetProps.py, 2026-11-20): StreetLamp,
-- HighwayLamp, StreetTree, PineTree, OakTree, TrashCan -> ReplicatedStorage/Assets/Abdur/Props.
-- Server/PropKit then uses them for every street / district / freeway lamp and tree (and a bin by
-- every third lamp), and Server/CountrysidePlanter for its forests. Takes effect next server start.
--
-- 1. File > Import 3D each art/export/Abdur/<Name>.fbx (Scale Unit Stud, Anchored off,
--    Set Pivot to Scene Origin on, Merge Meshes off, Insert into Workspace on).
-- 2. Run this file in the Studio command bar. Each Workspace model named <Name> is coloured by
--    part name and moved into Assets/Abdur/Props (an older one goes to ServerStorage/OldProps).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local M = Enum.Material
local NAMES = { "StreetLamp", "HighwayLamp", "StreetTree", "PineTree", "OakTree", "TrashCan" }
local STYLE: { [string]: { Color3 | Enum.Material } } = {
	LampPole = { Color3.fromRGB(58, 61, 66), M.Metal },
	LampHead = { Color3.fromRGB(70, 72, 76), M.SmoothPlastic },
	Trunk = { Color3.fromRGB(95, 70, 50), M.Wood },
	Leaves = { Color3.fromRGB(80, 128, 60), M.Grass },
	Bin = { Color3.fromRGB(30, 80, 52), M.Metal },
	Lid = { Color3.fromRGB(38, 38, 42), M.Metal },
}
local PINE = Color3.fromRGB(50, 92, 58)

local assets = ReplicatedStorage:WaitForChild("Assets")
local abdur = assets:FindFirstChild("Abdur") or Instance.new("Folder")
abdur.Name = "Abdur"
abdur.Parent = assets
local props = abdur:FindFirstChild("Props") or Instance.new("Folder")
props.Name = "Props"
props.Parent = abdur
local backup = ServerStorage:FindFirstChild("OldProps") or Instance.new("Folder")
backup.Name = "OldProps"
backup.Parent = ServerStorage

local report = {}
for _, name in NAMES do
	local fresh = workspace:FindFirstChild(name)
	if fresh and fresh:IsA("Model") then
		local old = props:FindFirstChild(name)
		if old then
			old.Name = name .. "_" .. os.date("%Y%m%d%H%M")
			old.Parent = backup
		end
		fresh.Parent = props
		table.insert(report, name .. ": installed")
	end
	local model = props:FindFirstChild(name)
	if not model then
		table.insert(report, name .. ": MISSING")
		continue
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local style = STYLE[part.Name]
			if style then
				part.Color = if name == "PineTree" and part.Name == "Leaves" then PINE else style[1] :: Color3
				part.Material = style[2] :: Enum.Material
			end
			part.Anchored = true
		end
	end
	table.insert(report, name .. ": painted")
end
table.sort(report)
print(table.concat(report, "\n"))
return table.concat(report, "\n")
