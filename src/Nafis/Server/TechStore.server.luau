--!strict
-- Hero building 2 (overnight plan A21): the walk-in tech store from tools/blender/techstore.py,
-- on the East block next to the hero tower (between cross streets 11 and 12), its glass
-- front facing the highway frontage. Waits for Assets/Nafis/City/TechStore. Hides the saved
-- buildings / trees / props on its plot and adds invisible colliders matching techstore.py's
-- SHELL (the door gap stays open). After the import: check the glass front faces the road
-- (flip DOOR_YAW by 180 degrees if not).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Highway = Contract.Highway

local STREET = 11
local DOOR_YAW = 0
-- Must match techstore.py SHELL.
local HX, HY, H, WALL, DOOR_HALF, DOOR_H = 40, 30, 30, 1, 8, 12
local FRONT_OFFSET = 30 -- studs from the frontage side of the block, so the store sits near the street
local FOOTPRINT = Vector3.new(HX * 2 + 4, H + 10, HY * 2 + 4)

local assets = ReplicatedStorage:WaitForChild("Assets", 30)
local cityAssets = assets and assets:WaitForChild("Nafis", 30)
cityAssets = cityAssets and cityAssets:WaitForChild("City", 30)
local template = cityAssets and cityAssets:FindFirstChild("TechStore")
if not template then
	print("[TechStore] model not imported yet (docs/import-list.md); store not placed")
	return
end

local along = CityLayout.StreetAlong(STREET) + CityLayout.BlockAlong / 2
local blockNear = CityLayout.AvenueX("E", 0) + CityLayout.StreetWidth / 2 -- frontage-side kerb of the block
local x = blockNear + FRONT_OFFSET + HY
local base = CityLayout.Point(x, along)
local hit = workspace:Raycast(base + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0))
local ground = if hit then hit.Position.Y else base.Y
local right = Highway.GetRight()
local origin = CFrame.lookAt(Vector3.new(base.X, ground, base.Z), Vector3.new(base.X, ground, base.Z) + right)
	* CFrame.Angles(0, DOOR_YAW, 0)

-- Clear the store's plot plus a forecourt to the street (runtime only).
local city = workspace:WaitForChild("Nafis"):WaitForChild("City", 30)
if city then
	for _, folderName in { "Buildings", "Trees", "Props" } do
		local folder = city:FindFirstChild(folderName)
		if folder then
			for _, model in folder:GetChildren() do
				local p = model:IsA("Model") and model:GetPivot().Position or (model:IsA("BasePart") and model.Position)
				if p then
					local a = Highway.GetDistanceAlong(p)
					local l = Highway.GetLateralOffset(p)
					if math.abs(a - along) < HX + 6 and l > blockNear - 2 and l < x + HY + 6 then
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
folder.Name = "TechStore"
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

box(-HX, -HX + WALL, -HY, HY, 0, H)
box(HX - WALL, HX, -HY, HY, 0, H)
box(-HX, HX, HY - WALL, HY, 0, H)
box(-HX, HX, -HY, HY, H - 1.2, H)
box(-HX, -DOOR_HALF, -HY, -HY + WALL, 0, H)
box(DOOR_HALF, HX, -HY, -HY + WALL, 0, H)
box(-DOOR_HALF, DOOR_HALF, -HY, -HY + WALL, DOOR_H, H)
box(-HX, HX, -HY, HY, -1, 0.3) -- floor
for _, t in { { -22, -12 }, { -22, 8 }, { 0, -2 }, { 22, -12 }, { 22, 8 } } do -- display tables
	box(t[1] - 7, t[1] + 7, t[2] - 2.5, t[2] + 2.5, 0.3, 3.5)
end
box(-10, 10, HY - 9, HY - 6, 0.3, 3.8) -- checkout counter

folder.Parent = workspace
print("[TechStore] placed at along", math.floor(along), "lateral", math.floor(x))
