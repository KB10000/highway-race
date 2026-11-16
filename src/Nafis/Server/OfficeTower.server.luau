--!strict
-- Hero building 3 (overnight plan A22): the 40-floor glass office tower from
-- tools/blender/officetower.py, on the East block after the tech store (between cross
-- streets 12 and 13), its entrance facing the frontage. Waits for Assets/Nafis/City/OfficeTower.
-- Clears its plot, adds invisible colliders (glass shell with the entrance gap, every floor
-- slab, the elevator cores) and an elevator on each walkable floor: ProximityPrompts on the
-- elevator bank take you to the lobby or floors 10 / 20 / 30 (server-checked: on foot, near
-- the bank, once a second). Keep the numbers in sync with officetower.py.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local FloorThemes = require(ReplicatedStorage.Nafis.FloorThemes)
local Highway = Contract.Highway

local STREET = 12
local DOOR_YAW = 0 -- verify after import (entrance must face the frontage road)
local HX, HY = 45, 35
local FLOOR_H = 14
local FLOORS = 40
local WALKABLE = { 0, 10, 20, 30 }
local DOOR_HALF, DOOR_H = 12, 11
local ELEVATOR_Y = 26
local FOOTPRINT = Vector3.new(HX * 2 + 4, 200, HY * 2 + 4)

local assets = ReplicatedStorage:WaitForChild("Assets", 30)
local cityAssets = assets and assets:WaitForChild("Nafis", 30)
cityAssets = cityAssets and cityAssets:WaitForChild("City", 30)
local template = cityAssets and cityAssets:FindFirstChild("OfficeTower")
if not template then
	print("[OfficeTower] model not imported yet (docs/import-list.md); tower not placed")
	return
end

local along = CityLayout.StreetAlong(STREET) + CityLayout.BlockAlong / 2
local blockNear = CityLayout.AvenueX("E", 0) + CityLayout.StreetWidth / 2
local x = blockNear + 20 + HY
local base = CityLayout.Point(x, along)
local hit = workspace:Raycast(base + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0))
local ground = if hit then hit.Position.Y else base.Y
local right = Highway.GetRight()
local origin = CFrame.lookAt(Vector3.new(base.X, ground, base.Z), Vector3.new(base.X, ground, base.Z) + right)
	* CFrame.Angles(0, DOOR_YAW, 0)

-- Blender (x, y, z) -> this frame: X -> X, Y -> -Z, Z (up) -> Y.
local function at(bx: number, by: number, bz: number): CFrame
	return origin * CFrame.new(bx, bz, -by)
end

-- Clear the plot (runtime only): anything with a part inside the footprint.
local city = workspace:WaitForChild("Nafis"):WaitForChild("City", 30)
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
folder.Name = "OfficeTower"
folder:SetAttribute("Owner", "Nafis")

local function box(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number)
	local p = Instance.new("Part")
	p.Name = "Collider"
	p.Anchored = true
	p.Transparency = 1
	p.Size = Vector3.new(x1 - x0, z1 - z0, y1 - y0)
	p.CFrame = at((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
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

local top = FLOOR_H * FLOORS
box(-HX, -HX + 1, -HY, HY, 0, top)
box(HX - 1, HX, -HY, HY, 0, top)
box(-HX, HX, HY - 1, HY, 0, top)
box(-HX, -DOOR_HALF, -HY, -HY + 1, 0, top)
box(DOOR_HALF, HX, -HY, -HY + 1, 0, top)
box(-DOOR_HALF, DOOR_HALF, -HY, -HY + 1, DOOR_H, top)
box(-HX, HX, -HY, HY, -1, 0.25) -- ground floor
for n = 1, FLOORS do
	box(-HX, HX, -HY, HY, n * FLOOR_H - 0.6, n * FLOOR_H + 0.25) -- slabs + roof
end

-- Elevators: a bank on each walkable floor with prompts to every other walkable floor.
-- Floor names follow the furnished themes (Client/TowerInterior, Shared/FloorThemes).
local SEED = 3001
local NAMES: { [number]: string } = {}
for i, n in WALKABLE do
	local theme = FloorThemes.ThemeFor(SEED, i - 1, #WALKABLE)
	NAMES[n] = if n == 0 then "Lobby" else `Floor {n} - {theme.label}`
end

-- Enterable marker for Client/TowerInterior: floor-0 centre, -Z towards the entrance (the
-- collider frame has the entrance at +Z, so turn it round).
local marker = Instance.new("Part")
marker.Name = "InteriorFrame"
marker.Anchored = true
marker.CanCollide = false
marker.CanQuery = false
marker.CanTouch = false
marker.Transparency = 1
marker.Size = Vector3.new(1, 1, 1)
marker.CFrame = at(0, 0, 0) * CFrame.Angles(0, math.pi, 0)
marker:SetAttribute("Seed", SEED)
marker:SetAttribute("FloorH", FLOOR_H)
marker:SetAttribute("Walkable", table.concat(WALKABLE, ","))
marker:SetAttribute("Width", HX * 2 - 2)
marker:SetAttribute("Depth", HY * 2 - 2)
-- Elevator core + the pads in front of it (collider frame y ELEVATOR_Y - 3 .. HY -> z here).
marker:SetAttribute("CoreMin", Vector2.new(-15, ELEVATOR_Y - 4))
marker:SetAttribute("CoreMax", Vector2.new(15, HY))
marker.Parent = folder
CollectionService:AddTag(marker, "Enterable")
local pads: { [number]: BasePart } = {}
for _, n in WALKABLE do
	local z = n * FLOOR_H
	box(-14, 14, ELEVATOR_Y + 2, HY, z, z + FLOOR_H - 0.6) -- elevator core
	local pad = Instance.new("Part")
	pad.Name = `ElevatorPad_{n}`
	pad.Anchored = true
	pad.CanCollide = false
	pad.Transparency = 1
	pad.Size = Vector3.new(24, 1, 4)
	pad.CFrame = at(0, ELEVATOR_Y - 1, z + 3)
	pad.Parent = folder
	pads[n] = pad
end
local lastRide: { [Player]: number } = {}
for _, from in WALKABLE do
	for _, to in WALKABLE do
		if to ~= from then
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = NAMES[to]
			prompt.ObjectText = "Elevator"
			prompt.HoldDuration = 0.3
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = pads[from]
			prompt.Triggered:Connect(function(player: Player)
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not humanoid or humanoid.SeatPart or not root or not root:IsA("BasePart") then
					return
				end
				if (root.Position - pads[from].Position).Magnitude > 16 then
					return
				end
				local now = os.clock()
				if now - (lastRide[player] or 0) < 1 then
					return
				end
				lastRide[player] = now
				-- Step out of the doors facing the floor (towards the entrance side).
				local destination = at(0, ELEVATOR_Y - 5, to * FLOOR_H + 3.5)
				character:PivotTo(CFrame.lookAt(destination.Position, (at(0, -HY, to * FLOOR_H + 3.5)).Position))
			end)
		end
	end
end
Players.PlayerRemoving:Connect(function(player)
	lastRide[player] = nil
end)

folder.Parent = workspace
print("[OfficeTower] placed at along", math.floor(along), "lateral", math.floor(x))
