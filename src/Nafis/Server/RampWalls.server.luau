--!strict
-- City ramps: no side walls where the ramp is already down at street level.
-- Each ramp's last stretch curves into a cross street at ground height, and its walls
-- there only trapped cars (Nafis wrecked on one at along 3686 in his 2026-11-12 run).
-- Raised sections keep their walls. The map was built by tools/roblox/BuildCity.luau,
-- which now skips these walls too; this fixes the place as it stands.

local CollectionService = game:GetService("CollectionService")

local WALL_BASE_MAX = 2.6 -- wall bottom (deck height) below this = street level
local WALL_HALF_HEIGHT = 1.7

local nafis = workspace:WaitForChild("Nafis", 30)
local city = nafis and nafis:WaitForChild("City", 30)
local ramps = city and city:WaitForChild("Ramps", 30)
if not ramps then
	warn("[RampWalls] Workspace.Nafis.City.Ramps not found")
	return
end

local opened, hidden = 0, 0
for _, item in ramps:GetChildren() do
	if item:IsA("BasePart") and item.Name == "Collider" and CollectionService:HasTag(item, "Barrier") then
		if item.Position.Y - WALL_HALF_HEIGHT < WALL_BASE_MAX then
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			CollectionService:RemoveTag(item, "Barrier")
			opened += 1
		end
	elseif item:IsA("Model") and item.Name == "RampTile" then
		local road = item:FindFirstChild("Road")
		local walls = item:FindFirstChild("Walls")
		if road and walls and road:IsA("BasePart") and walls:IsA("BasePart") and road.Position.Y < WALL_BASE_MAX then
			walls.Transparency = 1
			hidden += 1
		end
	end
end
print(`[RampWalls] opened {opened} street-level ramp walls, hid {hidden} wall meshes`)
