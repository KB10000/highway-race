--!strict
-- The tuning shop warehouse in the world (Nafis spec 2026-11-12). Waits for the imported kit
-- (ReplicatedStorage.Assets.Nafis.TuningShop: TuningShop, CarLift, ExhaustRig - see
-- docs/import-list.md); until then it does nothing.
--
-- Places the warehouse beside the highway outside the city, adds invisible colliders (floor +
-- walls with the door gap), car lifts in the side bays, dyno rollers in the drive-in lane, the
-- exhaust display, and a drive-in zone: while a player's car is inside, the player attribute
-- "TuningShop" is true (Server/TuningShop can then require it; Client/TuningShop opens anywhere
-- while REQUIRE_IN_SHOP is off).
--
-- After the import: check the spot and DOOR_YAW in Studio once (door must face the highway).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway

local ALONG = 900 -- studs along the highway
local LATERAL = 190 -- studs right of the centre line (outside the road and shoulder)
local DOOR_YAW = math.rad(-90) -- the door faces the highway
local HX, HY, EAVES = 80, 60, 34 -- footprint half sizes and wall height (tools/blender/tuningshop.py)
local DOOR_W = 40
local BAYS_X = { -52, -26, 26, 52 }
local FLOOR = 0.46 -- the painted floor's height above the ground
-- The way in (Abdur 2026-12-30): the roadside wall is open between these two light poles.
local OPEN_FROM, OPEN_TO = 826, 946 -- studs along the highway
local LANE_HALF = 28 -- half the width of the lane to the door

local assets = ReplicatedStorage:WaitForChild("Assets", 30)
local nafis = assets and assets:WaitForChild("Nafis", 30)
local kit = nafis and nafis:WaitForChild("TuningShop", 60)
if not kit or not kit:FindFirstChild("TuningShop") then
	print("[TuningShopBuilding] kit not imported yet (docs/import-list.md); shop not placed")
	return
end

local base = Highway.Origin + Highway.Direction * ALONG + Highway.GetRight() * LATERAL
local hit = workspace:Raycast(base + Vector3.new(0, 500, 0), Vector3.new(0, -1000, 0))
local ground = if hit then hit.Position.Y else base.Y
local facing = CFrame.lookAt(Vector3.zero, Highway.Direction)
local origin = CFrame.new(base.X, ground, base.Z) * facing * CFrame.Angles(0, DOOR_YAW, 0)

local folder = Instance.new("Folder")
folder.Name = "TuningShop"
folder:SetAttribute("Origin", origin) -- Server/ShopMechanics places its work spots from this

-- Opens the wall, takes the trees out of the lane and paves it from the shoulder to the door.
local function openEntrance()
	local edge = Highway.GetRoadWidth() / 2 + 10 -- where the paved shoulder ends
	local door = LATERAL - HY
	for _, model in workspace:WaitForChild("Nafis"):WaitForChild("Map"):GetDescendants() do
		if not model:IsA("Model") then
			continue
		end
		local at = model:GetPivot().Position
		local lateral, along = Highway.GetLateralOffset(at), Highway.GetDistanceAlong(at)
		if model.Name == "PineTree" or model.Name == "OakTree" then
			if lateral > edge and lateral < door + 4 and along > OPEN_FROM - 12 and along < OPEN_TO + 12 then
				model:Destroy()
			end
		elseif model.Name == "Barrier" and math.abs(lateral - edge) < 6 and along > OPEN_FROM and along < OPEN_TO + 128 then
			-- What is left of this stretch: from the far end of the opening to its own end.
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					local finish = Highway.GetDistanceAlong(part.Position) + part.Size.Z / 2
					local share = (finish - OPEN_TO) / part.Size.Z
					part.Size *= Vector3.new(1, 1, share)
					part.CFrame += Highway.Direction * (part.Size.Z / share - part.Size.Z) / 2
				end
			end
		end
	end

	local function pave(part: BasePart, size: Vector3, cf: CFrame)
		part.Name = "Entrance"
		part.Anchored = true
		part.Material = Enum.Material.Asphalt
		part.Color = Color3.fromRGB(58, 58, 62)
		part.TopSurface = Enum.SurfaceType.Smooth
		part.Size = size
		part.CFrame = cf
		game:GetService("CollectionService"):AddTag(part, "Road") -- driving on it isn't a crash
		part.Parent = folder
	end
	local right, up = Highway.GetRight(), Vector3.yAxis
	local function spot(along: number, lateral: number): Vector3
		return Highway.Point(along, lateral) - up * 0.5 -- 1 stud thick, flush with the road
	end
	local deep = door - edge
	pave(Instance.new("Part"), Vector3.new(deep, 1, LANE_HALF * 2), CFrame.fromMatrix(spot(ALONG, edge + deep / 2), right, up))
	-- The two corners, cut at an angle so cars can swing in and out at speed.
	for _, side in { -1, 1 } do
		local mouth = if side < 0 then ALONG - OPEN_FROM else OPEN_TO - ALONG
		local wide, long = mouth - LANE_HALF, math.min(deep, (mouth - LANE_HALF) * 1.4)
		local out = Highway.Direction * side
		-- A wedge is highest at its back (+Z) and falls towards its front: back to the lane... on its side.
		local cf = CFrame.fromMatrix(spot(ALONG + side * (LANE_HALF + wide / 2), edge + long / 2), right:Cross(out), out, -right)
		pave(Instance.new("WedgePart"), Vector3.new(1, wide, long), cf)
	end
	-- A short ramp up to the shop floor.
	local lip = Instance.new("WedgePart")
	local rise = ground + FLOOR - Highway.Point(ALONG, 0).Y
	pave(lip, Vector3.new(DOOR_W, rise, 5), CFrame.fromMatrix(Highway.Point(ALONG, door - 2.5) + up * rise / 2, up:Cross(right), up, right))
end

local function place(name: string, cf: CFrame): Instance?
	local template = kit:FindFirstChild(name)
	if not template then
		return nil
	end
	local copy = template:Clone()
	if copy:IsA("Model") then
		copy:PivotTo(cf * CFrame.Angles(0, math.pi, 0)) -- imports arrive turned 180 from the lp frame
	elseif copy:IsA("BasePart") then
		copy.CFrame = cf
	end
	for _, p in copy:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false -- visuals only; colliders below
		end
	end
	if copy:IsA("BasePart") then
		copy.Anchored = true
		copy.CanCollide = false
	end
	copy.Parent = folder
	return copy
end

local function collider(size: Vector3, cf: CFrame, name: string?): Part
	local p = Instance.new("Part")
	p.Name = name or "Collider"
	p.Anchored = true
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = folder
	return p
end

-- Local frame: Blender X -> X, Blender Y (door at -Y) -> -Z, Blender Z (up) -> Y.
local function lp(x: number, y: number, z: number): CFrame
	return origin * CFrame.new(x, z, -y)
end

openEntrance()
local shop = place("TuningShop", origin)
local tyres = shop and shop:FindFirstChild("Tyres")
if tyres then
	tyres:Destroy() -- this mesh came in broken: bars sticking out through both side walls
end
collider(Vector3.new(HX * 2, 1, HY * 2), lp(0, 0, FLOOR - 0.5), "Floor")
for _, side in { -1, 1 } do
	collider(Vector3.new(2, EAVES, HY * 2), lp(side * HX, 0, EAVES / 2))
	local sideW = HX - DOOR_W / 2
	collider(Vector3.new(sideW, EAVES, 2), lp(side * (DOOR_W / 2 + sideW / 2), -HY, EAVES / 2))
end
collider(Vector3.new(HX * 2, EAVES, 2), lp(0, HY, EAVES / 2))
for _, x in BAYS_X do
	place("CarLift", lp(x, -6, 0))
end

-- Project cars: two of the bays have a customer car raised on its lift (any player-car body
-- from Assets/Nafis/Vehicles, picked at random each server), the others stand empty for work.
local vehicles = ReplicatedStorage:FindFirstChild("Assets")
vehicles = vehicles and vehicles:FindFirstChild("Nafis")
vehicles = vehicles and vehicles:FindFirstChild("Vehicles")
if vehicles then
	local bodies = {}
	for _, body in vehicles:GetChildren() do
		if body:IsA("Model") and body.Name ~= "Armored" then
			table.insert(bodies, body)
		end
	end
	local random = Random.new()
	for i, x in { BAYS_X[1], BAYS_X[4] } do
		if #bodies > 0 then
			local car = bodies[random:NextInteger(1, #bodies)]:Clone()
			car.Name = `ProjectCar_{i}`
			-- Raised ~5.5 studs on the lift arms, nose towards the back wall like a driven-in car.
			car:PivotTo(lp(x, -6, 5.5)) -- lp -Z = towards the back wall = the car's front
			for _, p in car:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = true
					p.CanCollide = false
				end
			end
			car.Parent = folder
		end
	end
end
place("ExhaustRig", lp(-30, HY - 34, 0))

-- Dyno rollers in the drive-in lane.
for _, y in { -12, 0 } do
	local roller = Instance.new("Part")
	roller.Name = "DynoRoller"
	roller.Shape = Enum.PartType.Cylinder
	roller.Anchored = true
	roller.CanCollide = false
	roller.Material = Enum.Material.DiamondPlate
	roller.Color = Color3.fromRGB(70, 72, 78)
	roller.Size = Vector3.new(10, 1.6, 1.6)
	roller.CFrame = lp(0, y, 0.3)
	roller.Parent = folder
end

local zone = collider(Vector3.new(HX * 2 - 6, 20, HY * 2 - 4), lp(0, 0, 10), "DriveInZone")
require(ReplicatedStorage.Nafis.SafeZones).Add("TuningShop", zone.CFrame, zone.Size + Vector3.new(20, 20, 20))
zone.CanCollide = false
zone.CanQuery = false
zone.CanTouch = false

folder.Parent = workspace
print("[TuningShopBuilding] placed at along", ALONG, "lateral", LATERAL)

-- Drive-in zone: TuningShop attribute while the player's car is inside.
local function inside(position: Vector3): boolean
	local rel = zone.CFrame:PointToObjectSpace(position)
	local half = zone.Size / 2
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z
end

while true do
	task.wait(0.5)
	for _, player in Players:GetPlayers() do
		local car = Contract.GetPlayerCar(player)
		local isIn = car ~= nil and inside(car:GetPivot().Position)
		if (player:GetAttribute("TuningShop") == true) ~= isIn then
			player:SetAttribute("TuningShop", if isIn then true else nil)
		end
	end
end
