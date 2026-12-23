--!strict
-- Supertall skyline (docs/design-beltway.md, "Skyline from the curves"): towers from
-- tools/blender/skyline.py (Assets/Nafis/Skyline: Spire, Needle, Twist, Drum, Slab, Obelisk,
-- 1,050-2,040 studs tall) in districts around the city, kept off every road, interchange and city
-- building. Persistent streaming so they show from anywhere on the beltway, hazy through the
-- Atmosphere. Adds a cloud layer the tallest towers rise through. Waits for the import.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Highway = Contract.Highway

local SEED = 20261115
local SPACING = 300 -- grid spacing between tower sites
local JITTER = 70
-- Districts in (x = old lateral, a = old along) ranges: the land beside the city on both
-- sides, and a band inside the loop between the city and straight B.
local DISTRICTS = {
	{ name = "West", x0 = -3300, x1 = -1500, a0 = 2600, a1 = 10600, fill = 0.75 },
	{ name = "EastNear", x0 = 1500, x1 = 3600, a0 = 2600, a1 = 10600, fill = 0.6 },
	{ name = "EastFar", x0 = 3600, x1 = 7200, a0 = 1800, a1 = 12000, fill = 0.22 },
}
-- Once the city has moved to the middle of the beltway (task 5), the supertalls stand only in
-- the downtown core (inside 0.8 of the inner ring: along +-4880, across +-1560 round the centre
-- x 6000 / a 15000), in the two bands beyond the ends of the city grid (along +-3000).
if CityLayout.Moved() then
	DISTRICTS = {
		{ name = "CoreSouth", x0 = 4500, x1 = 7500, a0 = 10200, a1 = 11900, fill = 0.7 },
		{ name = "CoreNorth", x0 = 4500, x1 = 7500, a0 = 18100, a1 = 19800, fill = 0.7 },
	}
end
local NAMES = { "Spire", "Needle", "Twist", "Drum", "Slab", "Obelisk" }

-- Abdur's map (2026-11-17): the supertalls stand on downtown blocks between the new streets
-- (Abdur/MapPlan), placed once those streets are built (Abdur/MapRebuild sets StreetsReady).
-- "SkylineDone" on Workspace.Nafis tells Abdur/DistrictBuilder which blocks are taken.
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local nafisRoot = workspace:WaitForChild("Nafis")
local function done()
	nafisRoot:SetAttribute("SkylineDone", true)
end

local assets = ReplicatedStorage:WaitForChild("Assets", 30)
local skyline = assets and assets:WaitForChild("Nafis", 30)
skyline = skyline and skyline:WaitForChild("Skyline", 30)
if not skyline then
	print("[Skyline] Assets/Nafis/Skyline not imported yet (docs/import-list.md); no supertalls")
	done()
	return
end

-- Cloud layer: the tallest towers poke through it.
local terrain = workspace.Terrain
local clouds = terrain:FindFirstChildOfClass("Clouds")
if not clouds then
	clouds = Instance.new("Clouds")
	clouds.Cover = 0.58
	clouds.Density = 0.5
	clouds.Parent = terrain
end

local root = workspace:WaitForChild("Nafis")
local folder = Instance.new("Folder")
folder.Name = "Skyline"
folder:SetAttribute("Owner", "Nafis")

-- Things a tower may not overlap: interchange roads, the beltway's map (except the ground),
-- the city's buildings and props.
local blockers: { Instance } = {}
local abdurRoot = workspace:WaitForChild("Abdur", 120)
if abdurRoot and not abdurRoot:GetAttribute("StreetsReady") then
	abdurRoot:GetAttributeChangedSignal("StreetsReady"):Wait()
end
for _, name in { "Interchanges", "City", "Map" } do
	local found = root:FindFirstChild(name)
	if found then
		table.insert(blockers, found)
	end
end
local streets = abdurRoot and abdurRoot:FindFirstChild("Streets")
if streets then
	table.insert(blockers, streets)
end
local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = blockers

local function clear(centre: Vector3, size: Vector3): boolean
	-- From under the ground up (the old box started 10 studs up and missed ground-level
	-- roads: a tower stood on a connector, play test 2026-11-15).
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(centre + Vector3.new(0, size.Y / 2 - 5, 0)), size, params) do
		if part.Name ~= "GroundCell" and part.Name ~= "Ground" and part.Name ~= "Base" then
			return false
		end
	end
	return true
end

local templates = {}
for _, name in NAMES do
	local model = skyline:FindFirstChild(name)
	if model and model:IsA("Model") then
		table.insert(templates, model)
	end
end
if #templates == 0 then
	print("[Skyline] no tower models in Assets/Nafis/Skyline")
	done()
	return
end

local random = Random.new(SEED)
local placed = 0
if CityLayout.Moved() then
	-- one supertall on every other downtown block big enough for it
	DISTRICTS = {}
	for i, b in MapPlan.Get().blocks do
		if b.zone == "Downtown" and i % 2 == 0 then
			local template = templates[random:NextInteger(1, #templates)]
			local _, size = template:GetBoundingBox()
			local w, d = b.x1 - b.x0, b.a1 - b.a0
			if math.min(w, d) >= math.max(size.X, size.Z) + 10 then
				local x, a = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
				table.insert(
					DISTRICTS,
					{ name = "Block", x0 = x, x1 = x, a0 = a, a1 = a, fill = 1, template = template }
				)
			end
		end
	end
end
for _, d in DISTRICTS do
	for x = d.x0, d.x1, SPACING do
		for a = d.a0, d.a1, SPACING do
			if random:NextNumber() > d.fill then
				continue
			end
			local jitter = if (d :: any).template then 0 else JITTER
			local px = x + random:NextNumber(-jitter, jitter)
			local pa = a + random:NextNumber(-jitter, jitter)
			local template = (d :: any).template or templates[random:NextInteger(1, #templates)]
			local _, size = template:GetBoundingBox()
			local footprint = math.max(size.X, size.Z) + (if (d :: any).template then 4 else 40)
			local ground = Highway.Origin + Highway.Direction * pa + Highway.GetRight() * px
			ground = Vector3.new(ground.X, Highway.Origin.Y - 0.2, ground.Z)
			if not clear(ground, Vector3.new(footprint, 100, footprint)) then
				continue
			end
			local tower = template:Clone()
			tower:PivotTo(CFrame.new(ground) * CFrame.Angles(0, math.rad(90 * random:NextInteger(0, 3)), 0))
			for _, part in tower:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
				end
			end
			-- Protect the full height, including the roof, with one hull per tower.
			local collider = Instance.new("Part")
			collider.Name = "Collider"
			collider.Anchored = true
			collider.Transparency = 1
			collider.CastShadow = false
			local centre, bounds = tower:GetBoundingBox()
			if template.Name == "Drum" then
				collider.Shape = Enum.PartType.Cylinder
				collider.Size = Vector3.new(bounds.Y, bounds.X, bounds.Z)
				collider.CFrame = centre * CFrame.Angles(0, 0, math.pi/2)
			else
				collider.Size = bounds
				collider.CFrame = centre
			end
			collider.Parent = tower
			tower.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			tower:SetAttribute("Owner", "Nafis")
			tower.Name = `{template.Name}_{placed + 1}`
			tower.Parent = folder
			placed += 1
		end
	end
end

folder.Parent = root
print("[Skyline] placed", placed, "supertalls")
done()
