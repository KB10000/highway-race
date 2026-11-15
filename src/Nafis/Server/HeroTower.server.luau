--!strict
-- Hero building 1 (overnight plan A20): the Art Deco tower from tools/blender/herotower.py,
-- on an East-side city block facing the highway frontage, with a walkable lobby.
-- Waits for Assets/Nafis/City/HeroTower (docs/import-list.md). At runtime it hides the saved
-- buildings, trees and props on that block, places the model (visual only) and adds invisible
-- colliders that match herotower.py's LOBBY / PODIUM / SETBACKS. Nothing in the place changes.
-- After the import: check once in Studio that the entrance faces the frontage road
-- (flip DOOR_YAW by 180 degrees if it faces the back).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Highway = Contract.Highway

local STREET = 10 -- block between cross streets 10 and 11 (along 5000..5200)
local DOOR_YAW = 0 -- radians; verify after import
-- Must match herotower.py.
local HALF = 50
local PODIUM_TOP = 60
local LOBBY = { x = 30, y0 = -50, y1 = 10, h = 24, doorHalf = 15, doorH = 18 }
local SETBACKS = { { 40, 60, 180 }, { 30, 180, 300 }, { 22, 300, 380 }, { 14, 380, 420 } }
local FOOTPRINT = Vector3.new(HALF * 2 + 4, 200, HALF * 2 + 4)

local assets = ReplicatedStorage:WaitForChild("Assets", 30)
local cityAssets = assets and assets:WaitForChild("Nafis", 30)
cityAssets = cityAssets and cityAssets:WaitForChild("City", 30)
local template = cityAssets and cityAssets:FindFirstChild("HeroTower")
if not template then
	print("[HeroTower] model not imported yet (docs/import-list.md); tower not placed")
	return
end

local along = CityLayout.StreetAlong(STREET) + CityLayout.BlockAlong / 2
local x = CityLayout.AvenueX("E", 0) + CityLayout.AvenueSpacing / 2
local base = CityLayout.Point(x, along)
local hit = workspace:Raycast(base + Vector3.new(0, 300, 0), Vector3.new(0, -600, 0))
local ground = if hit then hit.Position.Y else base.Y
local right = Highway.GetRight()
-- The model's door (-Y in Blender) comes in on local +Z; turn it towards the frontage (-right).
local origin = CFrame.lookAt(Vector3.new(base.X, ground, base.Z), Vector3.new(base.X, ground, base.Z) + right)
	* CFrame.Angles(0, DOOR_YAW, 0)

-- Clear the block (runtime only).
local city = workspace:WaitForChild("Nafis"):WaitForChild("City", 30)
local clearHalfAlong = (CityLayout.BlockAlong - CityLayout.StreetWidth) / 2
local clearHalfX = (CityLayout.AvenueSpacing - CityLayout.StreetWidth) / 2
if city then
	for _, folderName in { "Buildings", "Trees", "Props" } do
		local folder = city:FindFirstChild(folderName)
		if folder then
			for _, model in folder:GetChildren() do
				local p = model:IsA("Model") and model:GetPivot().Position or (model:IsA("BasePart") and model.Position)
				if p then
					local a = Highway.GetDistanceAlong(p)
					local l = Highway.GetLateralOffset(p)
					if math.abs(a - along) < clearHalfAlong and math.abs(l - x) < clearHalfX then
						model.Parent = nil
					end
				end
			end
		end
	end
end

-- Also anything whose body reaches into the footprint (big buildings pivot outside it).
if city then
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { city }
	for _, part in workspace:GetPartBoundsInBox(origin * CFrame.new(0, FOOTPRINT.Y / 2, 0), FOOTPRINT, params) do
		local node: Instance? = part
		while node and node.Parent and node.Parent.Parent ~= city do
			node = node.Parent
		end
		local group = node and node.Parent
		if node and group and (group.Name == "Buildings" or group.Name == "Trees" or group.Name == "Props") then
			node.Parent = nil
		end
	end
end

local folder = Instance.new("Folder")
folder.Name = "HeroTower"
folder:SetAttribute("Owner", "Nafis")

-- Blender (x, y, z) -> this frame: X -> X, Y -> -Z, Z (up) -> Y.
local function box(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number)
	local p = Instance.new("Part")
	p.Name = "Collider"
	p.Anchored = true
	p.Transparency = 1
	p.Size = Vector3.new(x1 - x0, z1 - z0, y1 - y0)
	p.CFrame = origin * CFrame.new((x0 + x1) / 2, (z0 + z1) / 2, -(y0 + y1) / 2)
	p.Parent = folder
end

local model = template:Clone()
-- Imported Blender models arrive turned 180 degrees from the (x, z, -y) frame the colliders
-- use (measured 2026-11-15: Blender -Y front -> Roblox -Z), so turn the model to match.
model:PivotTo(origin * CFrame.Angles(0, math.pi, 0))
for _, part in model:GetDescendants() do
	if part:IsA("BasePart") then
		part.Anchored = true
		part.CanCollide = false
	end
end
model.Parent = folder

local L = LOBBY
box(-HALF, -L.x, -HALF, HALF, 0, PODIUM_TOP)
box(L.x, HALF, -HALF, HALF, 0, PODIUM_TOP)
box(-L.x, L.x, L.y1, HALF, 0, PODIUM_TOP)
box(-L.x, L.x, -HALF, L.y1, L.h, PODIUM_TOP)
box(-L.x, -L.doorHalf, -HALF, -HALF + 2, 0, L.h)
box(L.doorHalf, L.x, -HALF, -HALF + 2, 0, L.h)
box(-L.doorHalf, L.doorHalf, -HALF, -HALF + 2, L.doorH, L.h)
box(-L.x, L.x, L.y0, L.y1, -1, 0.3) -- lobby floor
for _, s in SETBACKS do
	box(-s[1], s[1], -s[1], s[1], s[2], s[3])
end
box(-8, 8, -12, -9, 0.3, 4.2) -- reception desk

folder.Parent = workspace
print("[HeroTower] placed at along", math.floor(along), "lateral", math.floor(x))
