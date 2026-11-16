-- Edit-time city builder (docs/city-plan.md). Run AFTER BuildHighway, in Studio's Edit
-- DataModel. Rebuilds Workspace.Nafis.City from Shared.CityLayout and changes the highway
-- map where the city meets it:
--   * removes highway grass/trees/buildings inside the city and river ranges,
--   * cuts barrier gaps where ramps cross, adds ramp surfaces,
--   * replaces highway tiles over the rivers with bridge deck, adds towers and water,
--   * builds streets, intersections, buildings, props, signals and exit signs.
-- Uses the Blender kit in ReplicatedStorage/Assets/Nafis/City when imported (names without
-- the "City" prefix), otherwise realistic-coloured stand-in blocks.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function fresh(name: string)
	return require(ReplicatedStorage.Shared[name]:Clone())
end
local folder = Instance.new("Folder")
for _, name in { "Highway", "Roads", "CityLayout" } do
	ReplicatedStorage.Shared[name]:Clone().Parent = folder
end
local Highway = require(folder.Highway)
local City = require(folder.CityLayout)
local Roads = require(folder.Roads)
Roads.Init()
local _ = fresh

local root = workspace:FindFirstChild("Nafis")
assert(root and root:GetAttribute("Owner") == "Nafis", "run BuildHighway first")
local highwayMap = root:FindFirstChild("Map")
assert(highwayMap, "run BuildHighway first")
local old = root:FindFirstChild("City")
if old then
	old:Destroy()
end
local city = Instance.new("Folder")
city.Name = "City"
city:SetAttribute("Owner", "Nafis")
city.Parent = root

local surface = Highway.Origin.Y
local up = Vector3.yAxis
local rng = Random.new(495)
local SW = City.StreetWidth
local ROAD = 4 * City.LaneWidth
local KERB_TOP = surface + 0.6 -- sidewalk top above the road surface (Blender StreetSegment)

local kit = ReplicatedStorage:FindFirstChild("Assets")
kit = kit and kit:FindFirstChild("Nafis")
kit = kit and kit:FindFirstChild("City")
local function template(name: string): Model?
	local found = kit and kit:FindFirstChild(name)
	return if found and found:IsA("Model") then found else nil
end

-- Mesh collision hulls wrap separate pieces into one shape (kerbs, pole + arm, gantries),
-- so kit pieces that span roads are visual only and get invisible box colliders.
local function visualOnly(model: Instance)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		end
	end
end

-- Yield every BREATHE pieces so Studio (and the MCP link) stay responsive: building a whole
-- side of the city in one go froze Studio long enough to drop the MCP connection twice
-- (2026-11-15, task 5 city move).
local BREATHE = 150
local made = 0
local function breathe()
	made += 1
	if made % BREATHE == 0 then
		task.wait()
	end
end

local function collider(parent: Instance, size: Vector3, cf: CFrame, tag: string?): Part
	breathe()
	local p = Instance.new("Part")
	p.Name = "Collider"
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.CastShadow = false
	p.Parent = parent
	if tag then
		CollectionService:AddTag(p, tag)
	end
	return p
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	breathe()
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- CFrame on the road at (x, along), facing `forward` (a world vector), raised by `y`.
local function at(x: number, along: number, y: number, forward: Vector3?): CFrame
	local p = City.Point(x, along) + Vector3.new(0, y, 0)
	return CFrame.lookAt(p, p + (forward or Highway.Direction))
end

-- Like `at`, but on the highway: raised by the viaduct's elevation at `along`.
local function hat(x: number, along: number, y: number, forward: Vector3?): CFrame
	return at(x, along, y + Highway.GetElevation(along), forward)
end

-- Clones a kit piece so its bottom centre sits at `cf`; stretches it along its local
-- X/Z (Roblox axes) by sx/sz without changing height.
local function place(piece: Model, parent: Instance, cf: CFrame, sx: number?, sz: number?): Model
	-- Kit pieces are imported with "pivot at scene origin": the pivot is the Blender origin
	-- (bottom centre of the footprint, or the deck top for BridgeDeck, the pole base for
	-- lights), so placing by pivot keeps asymmetric pieces where they belong.
	breathe()
	local model = piece:Clone()
	model:PivotTo(cf)
	if (sx and sx ~= 1) or (sz and sz ~= 1) then
		local x, z = sx or 1, sz or 1
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				local l = cf:ToObjectSpace(p.CFrame)
				p.Size = Vector3.new(p.Size.X * x, p.Size.Y, p.Size.Z * z)
				p.CFrame = cf * CFrame.new(l.X * x, l.Y, l.Z * z) * l.Rotation
			end
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	model.Parent = parent
	return model
end

-- A painted line on a road surface: `cf` is its centre on the surface, facing along it.
-- Visual only.
local LINE_WHITE = Color3.fromRGB(232, 232, 226)
local function laneLine(parent: Instance, cf: CFrame, width: number, length: number, color: Color3?)
	breathe()
	local p = Instance.new("Part")
	p.Name = "LaneLine"
	p.Anchored = true
	p.Size = Vector3.new(width, 0.05, length)
	p.CFrame = cf
	p.Color = color or LINE_WHITE
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local ASPHALT = Color3.fromRGB(38, 38, 42)
local WALK = Color3.fromRGB(150, 148, 142)

-- ------------------------------------------------------------------ highway edits

local function inRange(along: number, a: number, b: number): boolean
	return along >= a and along <= b
end
local cityA, cityB = City.Start - SW, City.End + SW
-- Along range of the highway that runs through the city: empty once the city has moved to the
-- middle of the beltway (task 5), so the highway keeps its grass, walls and billboards.
local hwA, hwB = cityA, cityB
if City.Moved() then
	hwA, hwB = math.huge, -math.huge
end
local edited = { removed = 0, barriersCut = 0, decks = 0, curbCuts = 0 }
local ramps = {}
for _, lane in Roads.AllLanes() do
	if lane.kind == "Ramp" then
		table.insert(ramps, lane)
	end
end

local function nearRamp(position: Vector3, radius: number): boolean
	for _, lane in ramps do
		for _, point in lane.points do
			local d = Vector3.new(point.X - position.X, 0, point.Z - position.Z).Magnitude
			if d < radius then
				return true
			end
		end
	end
	return false
end

-- Does any ramp pass through the barrier line at `lateral` within this 256-long barrier
-- piece (centred at `along`)? Checks every ramp segment against the barrier strip.
local function rampCrossesBarrier(lateral: number, along: number): boolean
	for _, lane in ramps do
		for i = 1, #lane.points - 1 do
			local la = Highway.GetLateralOffset(lane.points[i])
			local lb = Highway.GetLateralOffset(lane.points[i + 1])
			local aa = Highway.GetDistanceAlong(lane.points[i])
			local ab = Highway.GetDistanceAlong(lane.points[i + 1])
			-- Ramp is 16 wide: treat the barrier as a band +-9 around its line.
			local lo, hi = math.min(la, lb) - 9, math.max(la, lb) + 9
			if
				lateral >= lo
				and lateral <= hi
				and math.max(aa, ab) > along - 128
				and math.min(aa, ab) < along + 128
			then
				return true
			end
		end
	end
	return false
end
local _ = nearRamp

-- Once moved there is nothing to edit on the highway (no city range, rivers or ramps), so skip
-- the walk over all ~64k map pieces.
for _, tile in if City.Moved() then {} else highwayMap:GetChildren() do
	if not tile:IsA("Folder") then
		continue
	end
	for _, child in tile:GetChildren() do
		local cf = if child:IsA("Model") then child:GetPivot() elseif child:IsA("BasePart") then child.CFrame else nil
		if not cf then
			continue
		end
		local along = Highway.GetDistanceAlong(cf.Position)
		local lateral = Highway.GetLateralOffset(cf.Position)
		local river = City.IsRiver(along)
		local scenery = child.Name == "PineTree"
			or child.Name == "OakTree"
			or child.Name == "OfficeTower"
			or child.Name == "OfficeBlock"
			or child.Name == "Ground"
		-- Road pieces over a river are replaced by the bridge deck below.
		local bridged = river
		if (scenery and (inRange(along, hwA, hwB) or river)) or bridged then
			child:Destroy()
			edited.removed += 1
		elseif
			(child.Name == "Barrier" or child.Name == "LightPole")
			and math.abs(lateral) > 30
			and rampCrossesBarrier(lateral, along)
		then
			child:Destroy()
			edited.barriersCut += 1
		end
	end
end

-- ------------------------------------------------------------------ rivers + bridges

local terrain = workspace.Terrain
local carriagewayCentre = Highway.GetSouthboundOffset() / 2
for _, range in City.Rivers do
	local length = range[2] - range[1]
	local mid = (range[1] + range[2]) / 2
	-- Water from -40 to -4 under the road, banks cut 3000 wide.
	terrain:FillBlock(at(0, mid, -22), Vector3.new(3000, 36, length), Enum.Material.Water)
	terrain:FillBlock(at(0, mid, -44), Vector3.new(3000, 8, length + 40), Enum.Material.Mud)
	local deck = template("BridgeDeck")
	local tower = template("BridgeTower")
	local bridge = Instance.new("Folder")
	bridge.Name = `Bridge_{math.floor(mid)}`
	bridge.Parent = city
	for along = range[1] + 128, range[2] - 128, 256 do
		if deck then
			local m = place(deck, bridge, hat(carriagewayCentre, along, 0)) -- origin = deck top = road surface
			visualOnly(m)
			collider(bridge, Vector3.new(170, 1, 256), hat(carriagewayCentre, along, -0.5), "Road")
			for _, side in { -1, 1 } do
				collider(bridge, Vector3.new(1, 4, 256), hat(carriagewayCentre + side * 84, along, 2), "Barrier")
			end
		else
			local d = part(
				bridge,
				"Deck",
				Vector3.new(170, 1, 256),
				hat(carriagewayCentre, along, -0.5),
				ASPHALT,
				Enum.Material.Asphalt
			)
			CollectionService:AddTag(d, "Road")
			for _, side in { -1, 1 } do
				local rail = part(
					bridge,
					"Railing",
					Vector3.new(1, 4, 256),
					hat(carriagewayCentre + side * 84, along, 2),
					Color3.fromRGB(90, 96, 105),
					Enum.Material.Metal
				)
				CollectionService:AddTag(rail, "Barrier")
			end
		end
		edited.decks += 1
	end
	-- Lane markings on the deck (the highway's own road tiles, which carry the
	-- markings, are removed over the river): dashed lane lines between the 4 lanes and
	-- solid edge lines on both carriageways, matching the highway.
	local half = Highway.GetRoadWidth() / 2
	for _, centre in { 0, Highway.GetSouthboundOffset() } do
		for k = 1, Highway.LaneCount - 1 do
			local x = centre - half + k * Highway.LaneWidth
			for dash = range[1] + 20, range[2] - 20, 40 do
				laneLine(bridge, hat(x, dash, 0.06), 0.5, 12)
			end
		end
		for _, side in { -1, 1 } do
			laneLine(bridge, hat(centre + side * (half - 0.5), mid, 0.06), 0.5, length)
		end
	end
	-- Median + lane barriers on the deck so drivers can't cross over.
	for _, x in { -39, 39, Highway.GetSouthboundOffset() - 39, Highway.GetSouthboundOffset() + 39 } do
		local b = part(
			bridge,
			"Barrier",
			Vector3.new(2, 3.2, length),
			hat(x, mid, 1.6),
			Color3.fromRGB(170, 170, 165),
			Enum.Material.Concrete
		)
		CollectionService:AddTag(b, "Barrier")
	end
	for _, along in { range[1] + 60, range[2] - 60 } do
		if tower then
			visualOnly(place(tower, bridge, at(carriagewayCentre, along, -40)))
			for _, side in { -1, 1 } do
				collider(bridge, Vector3.new(12, 200, 20), at(carriagewayCentre + side * 91, along, 60), "Barrier")
			end
		else
			for _, side in { -1, 1 } do
				part(
					bridge,
					"Tower",
					Vector3.new(12, 230, 20),
					at(carriagewayCentre + side * 91, along, 75),
					Color3.fromRGB(158, 148, 128),
					Enum.Material.Limestone
				)
			end
			part(
				bridge,
				"Portal",
				Vector3.new(194, 10, 14),
				at(carriagewayCentre, along, 175),
				Color3.fromRGB(158, 148, 128),
				Enum.Material.Limestone
			)
		end
	end
end

-- ------------------------------------------------------------------ streets

local streets = Instance.new("Folder")
streets.Name = "Streets"
streets.Parent = city
local segment, intersection = template("StreetSegment"), template("Intersection")

local function streetPiece(x: number, along: number, length: number, acrossHighway: boolean)
	-- `acrossHighway`: a cross street, running along Highway.GetRight().
	local forward = if acrossHighway then Highway.GetRight() else Highway.Direction
	local cf = at(x, along, surface - Highway.Origin.Y - 1, forward)
	if segment then
		visualOnly(place(segment, streets, cf, 1, length / 90))
		collider(streets, Vector3.new(ROAD, 1, length), cf * CFrame.new(0, 0.5, 0), "Road")
		for _, side in { -1, 1 } do
			collider(streets, Vector3.new(16, 1.6, length), cf * CFrame.new(side * (ROAD / 2 + 8), 0.8, 0))
		end
	else
		local road = part(
			streets,
			"Road",
			Vector3.new(ROAD, 1, length),
			cf * CFrame.new(0, 0.5, 0),
			ASPHALT,
			Enum.Material.Asphalt
		)
		CollectionService:AddTag(road, "Road")
		for _, side in { -1, 1 } do
			part(
				streets,
				"Sidewalk",
				Vector3.new(16, 1.6, length),
				cf * CFrame.new(side * (ROAD / 2 + 8), 0.8, 0),
				WALK,
				Enum.Material.Concrete
			)
		end
		part(
			streets,
			"CentreLine",
			Vector3.new(0.8, 0.05, length),
			cf * CFrame.new(0, 1.03, 0),
			Color3.fromRGB(220, 170, 30),
			Enum.Material.SmoothPlastic
		).CanCollide =
			false
	end
end

for _, side in { "E", "W" } do
	for k = 0, City.Avenues - 1 do
		local x = City.AvenueX(side, k)
		for j = 0, City.Streets - 1 do
			local along = City.StreetAlong(j)
			local cf = at(x, along, -1)
			if intersection then
				visualOnly(place(intersection, streets, cf))
				collider(streets, Vector3.new(SW, 1, SW), cf * CFrame.new(0, 0.5, 0), "Road")
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local o = ROAD / 2 + 8
						collider(streets, Vector3.new(16, 1.6, 16), cf * CFrame.new(sx * o, 0.8, sz * o))
					end
				end
			else
				local road = part(
					streets,
					"Intersection",
					Vector3.new(SW, 1, SW),
					cf * CFrame.new(0, 0.5, 0),
					ASPHALT,
					Enum.Material.Asphalt
				)
				CollectionService:AddTag(road, "Road")
			end
			if j < City.Streets - 1 then
				streetPiece(x, along + City.BlockAlong / 2, City.BlockAlong - SW, false)
			end
			if k < City.Avenues - 1 then
				local x2 = City.AvenueX(side, k + 1)
				streetPiece((x + x2) / 2, along, math.abs(x2 - x) - SW, true)
			end
		end
	end
	task.wait()
end

-- ------------------------------------------------------------------ ground

-- Base ground under the whole city on both sides (top just under the street surface), and
-- a pavement plate on every block at sidewalk height so nothing shows through between
-- buildings.
local ground = Instance.new("Folder")
ground.Name = "Ground"
ground.Parent = city
local cityLength = cityB - cityA
for _, side in { "E", "W" } do
	local inner = if side == "E" then 40 else Highway.GetSouthboundOffset() - 40
	local outer = if side == "E" then 1700 else Highway.GetSouthboundOffset() - 1700
	local width = math.abs(outer - inner)
	-- Parts max out at 2048 studs, so lay the long plates in 1024 chunks.
	local chunks = math.ceil(cityLength / 1024)
	local chunkLength = cityLength / chunks
	for c = 0, chunks - 1 do
		local a = cityA + (c + 0.5) * chunkLength
		part(
			ground,
			"Base",
			Vector3.new(width, 2, chunkLength),
			at((inner + outer) / 2, a, -1.1),
			Color3.fromRGB(88, 86, 82),
			Enum.Material.Concrete
		)
	end
	for k = 0, City.Avenues - 2 do
		local x0, x1 = City.AvenueX(side, k), City.AvenueX(side, k + 1)
		local w = math.abs(x1 - x0) - SW
		for j = 0, City.Streets - 2 do
			local a = City.StreetAlong(j) + City.BlockAlong / 2
			part(
				ground,
				"Block",
				Vector3.new(w, 1.6, City.BlockAlong - SW),
				at((x0 + x1) / 2, a, -0.2),
				WALK,
				Enum.Material.Pavement
			)
		end
	end
	-- Outside the last avenue: a park strip of grass with trees later.
	local lastX = City.AvenueX(side, City.Avenues - 1)
	local edge = lastX + (if side == "E" then SW / 2 else -SW / 2)
	for c = 0, chunks - 1 do
		local a = cityA + (c + 0.5) * chunkLength
		part(
			ground,
			"Park",
			Vector3.new(math.abs(outer - edge), 1.6, chunkLength),
			at((edge + outer) / 2, a, -0.2),
			Color3.fromRGB(70, 120, 55),
			Enum.Material.Grass
		)
	end
end

-- ------------------------------------------------------------------ sound walls

-- Concrete sound walls on the outer edge of both carriageways through the city, with
-- gaps where ramps cross. Tagged Barrier so cars crash into them like the Jersey barriers.
local walls = Instance.new("Folder")
walls.Name = "SoundWalls"
walls.Parent = city
local wallTemplate = template("SoundWall")
local WALL_LENGTH = 64
-- Where each ramp crosses a wall line (lateral x): ramps cross at a shallow angle, so a
-- 16-wide ramp needs a long gap.
local function rampCrossings(x: number): { number }
	local crossings = {}
	for _, lane in ramps do
		for i = 1, #lane.points - 1 do
			local la = Highway.GetLateralOffset(lane.points[i])
			local lb = Highway.GetLateralOffset(lane.points[i + 1])
			if (la - x) * (lb - x) <= 0 and la ~= lb then
				local t = (x - la) / (lb - la)
				local aa = Highway.GetDistanceAlong(lane.points[i])
				local ab = Highway.GetDistanceAlong(lane.points[i + 1])
				table.insert(crossings, aa + (ab - aa) * t)
			end
		end
	end
	return crossings
end
local WALL_GAP = 90 -- studs either side of a crossing
for _, x in { 41, Highway.GetSouthboundOffset() - 41 } do
	local crossings = rampCrossings(x)
	for along = hwA + WALL_LENGTH / 2, hwB - WALL_LENGTH / 2, WALL_LENGTH do
		local blocked = false
		for _, c in crossings do
			if math.abs(c - along) < WALL_GAP + WALL_LENGTH / 2 then
				blocked = true
				break
			end
		end
		if blocked then
			continue
		end
		local cf = hat(x, along, 0)
		local wall: Instance
		if wallTemplate then
			wall = place(wallTemplate, walls, cf)
		else
			wall = part(
				walls,
				"SoundWall",
				Vector3.new(1.2, 14, WALL_LENGTH),
				cf * CFrame.new(0, 7, 0),
				Color3.fromRGB(140, 135, 128),
				Enum.Material.Concrete
			)
		end
		for _, p in (if wall:IsA("BasePart") then { wall } else wall:GetDescendants()) do
			if p:IsA("BasePart") then
				CollectionService:AddTag(p, "Barrier")
			end
		end
	end
end

-- ------------------------------------------------------------------ gore points

-- Crash cushions where each off-ramp has pulled ~26 studs (centre to centre) clear of the highway's outer
-- lane, sitting between the two and facing oncoming traffic, plus painted gore chevrons.
local gores = Instance.new("Folder")
gores.Name = "Gores"
gores.Parent = city
local cushionTemplate = template("CrashCushion")
for _, lane in ramps do
	if lane.id:sub(-4) ~= "_OFF" then
		continue
	end
	local hwLateral = Highway.GetLateralOffset(lane.points[1])
	local step = 2
	for d = 0, lane.length, step do
		local p, dir = Roads.GetPointAt(lane, d)
		local split = math.abs(Highway.GetLateralOffset(p) - hwLateral)
		if split >= 26 then -- 7 + 8 half-widths + ~11 for the 9.6-wide cushion
			local mid = (Highway.GetLateralOffset(p) + hwLateral) / 2
			local along = Highway.GetDistanceAlong(p)
			local travel = Vector3.new(dir.X, 0, dir.Z).Unit
			local base = Vector3.new(City.Point(mid, along).X, p.Y, City.Point(mid, along).Z)
			local cf = CFrame.lookAt(base, base - travel) -- faces drivers
			if cushionTemplate then
				for _, piece in place(cushionTemplate, gores, cf):GetDescendants() do
					if piece:IsA("BasePart") then
						CollectionService:AddTag(piece, "Barrier")
					end
				end
			else
				local m = Instance.new("Model")
				m.Name = "CrashCushion"
				for r, count in { 1, 2, 3, 3 } do
					for c = 1, count do
						local x = (c - 1 - (count - 1) / 2) * 3.3
						local barrel = part(
							m,
							"Barrel",
							Vector3.new(3.6, 3, 3),
							cf * CFrame.new(x, 1.8, -6 + (r - 1) * 3.4) * CFrame.Angles(0, 0, math.rad(90)),
							Color3.fromRGB(240, 190, 15),
							Enum.Material.SmoothPlastic
						)
						barrel.Shape = Enum.PartType.Cylinder
						CollectionService:AddTag(barrel, "Barrier")
					end
				end
				m.Parent = gores
			end
			-- Chevron paint on the gore behind the cushion.
			for i = 1, 6 do
				local chev = part(
					gores,
					"GorePaint",
					Vector3.new(6, 0.05, 0.8),
					cf * CFrame.new(0, 0.03, -10 - i * 6) * CFrame.Angles(0, math.rad(35), 0),
					Color3.fromRGB(230, 230, 225),
					Enum.Material.SmoothPlastic
				)
				chev.CanCollide = false
				chev.CanQuery = false
			end
			break
		end
	end
end

-- ------------------------------------------------------------------ roadside billboards

-- Along the open highway (outside the city and rivers), alternating sides, facing the
-- traffic that approaches on that side. Faces get made-up ads from Client/CitySigns.
local boards = Instance.new("Folder")
boards.Name = "Billboards"
boards.Parent = city
local boardTemplate = template("RoadsideBillboard")
local carriageway = Highway.GetRoadWidth() + 2 * Highway.ShoulderWidth
local flip = false
-- Highway.WrapAt is math.huge since the highway became the closed beltway, so the old
-- "600 .. WrapAt - 600" loop never ended (it froze Studio and dropped the MCP link twice,
-- 2026-11-15). Go once round the loop instead, placed in the beltway's own frame.
for along = 600, Highway.LoopLength - 600, 1400 do
	flip = not flip
	local skip = along > hwA - 300 and along < hwB + 300
	for _, range in City.Rivers do
		skip = skip or (along > range[1] - 200 and along < range[2] + 200)
	end
	if skip then
		continue
	end
	-- East side faces northbound drivers (who see it ahead), west side southbound ones.
	local x = if flip then carriageway / 2 + 60 else Highway.GetSouthboundOffset() - carriageway / 2 - 60
	local dirHere = Highway.DirectionAt(along)
	local facing = if flip then -dirHere else dirHere
	local onRoad = Highway.Point(along, x)
	local base = Vector3.new(onRoad.X, Highway.Origin.Y - 0.1, onRoad.Z) -- on the ground, like before
	local cf = CFrame.lookAt(base, base + facing)
	local model: Model
	if boardTemplate then
		model = place(boardTemplate, boards, cf)
		visualOnly(model)
		for _, sx in { -12, 12 } do
			collider(model, Vector3.new(2, 34, 2), cf * CFrame.new(sx, 17, 1.5), "Barrier")
		end
	else
		model = Instance.new("Model")
		model.Name = "RoadsideBillboard"
		local steel = Color3.fromRGB(100, 105, 112)
		for _, sx in { -12, 12 } do
			part(model, "Column", Vector3.new(2, 34, 2), cf * CFrame.new(sx, 17, 1.5), steel, Enum.Material.Metal)
		end
		part(
			model,
			"Frame",
			Vector3.new(46, 17, 1),
			cf * CFrame.new(0, 34, 0),
			Color3.fromRGB(30, 30, 30),
			Enum.Material.Metal
		)
		part(
			model,
			"ScreenFace",
			Vector3.new(44, 15, 0.3),
			cf * CFrame.new(0, 34, -0.6),
			Color3.fromRGB(230, 230, 230),
			Enum.Material.SmoothPlastic
		)
		model.Parent = boards
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, "Billboard")
end

-- ------------------------------------------------------------------ street trees + parks

local scenery = ReplicatedStorage:FindFirstChild("Assets")
scenery = scenery and scenery:FindFirstChild("Nafis")
scenery = scenery and scenery:FindFirstChild("Scenery")
local oak = scenery and scenery:FindFirstChild("OakTree")
local pine = scenery and scenery:FindFirstChild("PineTree")
local trees = Instance.new("Folder")
trees.Name = "Trees"
trees.Parent = city
if oak and pine then
	-- Street trees in the outer sidewalk edge of avenues 1+ (kept clear of the walking line).
	local edgeOffset = ROAD / 2 + 13
	for _, side in { "E", "W" } do
		for k = 1, City.Avenues - 1 do
			local x = City.AvenueX(side, k)
			for j = 0, City.Streets - 2 do
				local a0 = City.StreetAlong(j) + SW / 2 + 15
				for i = 0, 2 do
					for _, s in { -1, 1 } do
						local spot = at(x + s * edgeOffset, a0 + i * 30 + rng:NextNumber(-3, 3), KERB_TOP - surface)
						local tree = place(oak, trees, spot * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
						-- Smaller street trees; re-seat on the sidewalk after scaling.
						tree:ScaleTo(rng:NextNumber(0.55, 0.75))
						local box, size = tree:GetBoundingBox()
						local bottom = box.Position.Y - size.Y / 2
						tree:PivotTo(tree:GetPivot() + Vector3.new(0, spot.Position.Y - bottom, 0))
					end
				end
			end
			task.wait()
		end
		-- Park strip beyond the last avenue: a loose grove.
		local lastX = City.AvenueX(side, City.Avenues - 1)
		local dir = if side == "E" then 1 else -1
		for along = cityA + 40, cityB - 40, 55 do
			for _ = 1, 3 do
				local x = lastX + dir * (SW / 2 + rng:NextNumber(20, 480))
				local spot = at(x, along + rng:NextNumber(-25, 25), KERB_TOP - surface)
				place(
					if rng:NextNumber() < 0.6 then oak else pine,
					trees,
					spot * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
				)
			end
		end
	end
end

-- ------------------------------------------------------------------ ramps

local rampFolder = Instance.new("Folder")
rampFolder.Name = "Ramps"
rampFolder.Parent = city
-- Real ramps: sloped decks with side walls, on columns where they're up in the air.
-- Only the part of each ramp in the corridor between the viaduct and the frontage road
-- gets a structure (on the viaduct it rides on the highway deck; at the far end it
-- merges onto the street, which is already there).
local rampTemplate = template("RampTile")
local CARRIAGEWAY_EDGE = (Highway.GetRoadWidth() + 2 * Highway.ShoulderWidth) / 2
-- `overlap` pulls the inner edge onto the highway shoulder, so the ramp deck meets the
-- highway road with no dip between them (walls still start at the corridor proper).
local function inCorridor(lateral: number, overlap: number?): boolean
	local inner = 1 - (overlap or 0)
	local eastIn = lateral > CARRIAGEWAY_EDGE + inner and lateral < City.AvenueX("E", 0) - SW / 2 + 4
	local westEdge = Highway.GetSouthboundOffset() - CARRIAGEWAY_EDGE
	local westIn = lateral < westEdge - inner and lateral > City.AvenueX("W", 0) + SW / 2 - 4
	return eastIn or westIn
end
local COLUMN_SPACING = 48 -- studs of ramp between support columns
for _, lane in ramps do
	local sinceColumn = COLUMN_SPACING
	for i = 1, #lane.points - 1 do
		local a, b = lane.points[i], lane.points[i + 1]
		local mid = (a + b) / 2
		if not inCorridor(Highway.GetLateralOffset(mid), 6) then
			continue
		end
		local length = (b - a).Magnitude + 1.5 -- overlap a little so joints don't gap
		local cf = CFrame.lookAt(mid, mid + (b - a).Unit)
		-- Walls only where both ends are clear of the highway (not across its lanes).
		-- No walls once the ramp is down at street level: they only trap cars where it curves
		-- into the cross street (Nafis 2026-11-12; Server/RampWalls fixes the built place).
		local hasWalls = inCorridor(Highway.GetLateralOffset(a))
			and inCorridor(Highway.GetLateralOffset(b))
			and math.min(a.Y, b.Y) > surface + 2.6
		if rampTemplate then
			-- Pieces overlapping the highway shoulder sit a hair higher so they don't flicker
			-- against the highway's own road surface.
			local lift = if inCorridor(Highway.GetLateralOffset(mid)) then 0 else 0.03
			visualOnly(place(rampTemplate, rampFolder, cf * CFrame.new(0, -1 + lift, 0), 1, length / 64))
		else
			part(
				rampFolder,
				"Ramp",
				Vector3.new(24, 1, length),
				cf * CFrame.new(0, -0.5, 0),
				ASPHALT,
				Enum.Material.Asphalt
			)
			if hasWalls then
				for _, side in { -1, 1 } do
					part(
						rampFolder,
						"RampWall",
						Vector3.new(1.2, 3.4, length),
						cf * CFrame.new(side * 12.6, 1.7, 0),
						Color3.fromRGB(160, 160, 155),
						Enum.Material.Concrete
					)
				end
			end
		end
		collider(rampFolder, Vector3.new(24, 1, length), cf * CFrame.new(0, -0.5, 0), "Road")
		if hasWalls then
			for _, side in { -1, 1 } do
				collider(rampFolder, Vector3.new(1.2, 3.4, length), cf * CFrame.new(side * 12.6, 1.7, 0), "Barrier")
			end
		end
		-- Columns under the raised part of the ramp, evenly spaced (not one per piece).
		local height = mid.Y - surface - 1.5
		sinceColumn += (b - a).Magnitude
		if height > 4 and sinceColumn >= COLUMN_SPACING then
			sinceColumn = 0
			local foot = Vector3.new(mid.X, surface, mid.Z)
			part(
				rampFolder,
				"RampColumn",
				Vector3.new(3.2, height, 3.2),
				CFrame.new(foot + Vector3.new(0, height / 2, 0)),
				Color3.fromRGB(158, 156, 150),
				Enum.Material.Concrete
			)
		end
	end
end

-- Curb cuts: where a ramp crosses a city sidewalk at street level, pave over the curb
-- with a gentle ramp-up / flat / ramp-down so cars don't jolt over a 0.6 stud step.
do
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { city:FindFirstChild("Streets") :: Instance }
	local cuts = 0
	for _, lane in ramps do
		local runStart: number? = nil
		local function pave(d0: number, d1: number)
			local a, b = Roads.GetPointAt(lane, math.max(d0 - 1, 0)), Roads.GetPointAt(lane, d1 + 1)
			local top = surface + 0.6 -- sidewalk top
			local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			if dir.Magnitude < 0.5 then
				return
			end
			local mid = Vector3.new((a.X + b.X) / 2, top, (a.Z + b.Z) / 2)
			local cf = CFrame.lookAt(mid, mid + dir.Unit)
			local flat = part(
				rampFolder,
				"CurbCut",
				Vector3.new(24, 0.6, dir.Magnitude),
				cf * CFrame.new(0, -0.3 + 0.02, 0),
				ASPHALT,
				Enum.Material.Asphalt
			)
			CollectionService:AddTag(flat, "Road")
			for _, sign in { -1, 1 } do
				-- Wedge rising from the road (0.6 lower) up to the sidewalk top over 6 studs.
				local w = Instance.new("WedgePart")
				w.Name = "CurbCut"
				w.Anchored = true
				w.Size = Vector3.new(24, 0.6, 6)
				w.Color = ASPHALT
				w.Material = Enum.Material.Asphalt
				w.CFrame = cf
					* CFrame.new(0, -0.3 + 0.02, sign * (dir.Magnitude / 2 + 3))
					* CFrame.Angles(0, if sign > 0 then math.pi else 0, 0)
				w.Parent = rampFolder
				CollectionService:AddTag(w, "Road")
			end
			cuts += 1
		end
		for d = 0, lane.length, 1.5 do
			local p = Roads.GetPointAt(lane, d)
			local hit = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -8, 0), params)
			local onCurb = hit ~= nil and hit.Position.Y > surface + 0.4 and p.Y < surface + 2
			if onCurb and not runStart then
				runStart = d
			elseif not onCurb and runStart then
				pave(runStart, d)
				runStart = nil
			end
		end
	end
	edited.curbCuts = cuts
end

-- ------------------------------------------------------------------ buildings

local buildings = Instance.new("Folder")
buildings.Name = "Buildings"
buildings.Parent = city

type Kind = { name: string, size: Vector3, color: Color3, material: Enum.Material }
local KINDS: { [string]: Kind } = {
	Brownstone = {
		name = "Brownstone",
		size = Vector3.new(24, 40, 44),
		color = Color3.fromRGB(95, 60, 45),
		material = Enum.Material.Brick,
	},
	Tenement = {
		name = "Tenement",
		size = Vector3.new(60, 96, 60),
		color = Color3.fromRGB(120, 55, 40),
		material = Enum.Material.Brick,
	},
	ArtDecoTower = {
		name = "ArtDecoTower",
		size = Vector3.new(70, 330, 70),
		color = Color3.fromRGB(200, 190, 170),
		material = Enum.Material.Limestone,
	},
	GlassTower = {
		name = "GlassTower",
		size = Vector3.new(64, 260, 64),
		color = Color3.fromRGB(40, 60, 80),
		material = Enum.Material.Glass,
	},
	BillboardTower = {
		name = "BillboardTower",
		size = Vector3.new(60, 150, 60),
		color = Color3.fromRGB(50, 50, 55),
		material = Enum.Material.SmoothPlastic,
	},
}

-- Taller buildings near the highway and the plaza, walk-ups and brownstones further out.
local function pickKind(side: string, k: number, along: number): Kind
	local plaza = math.abs(along - City.PlazaAlong) < City.BlockAlong * 1.6 and k <= 1
	if plaza then
		return KINDS.BillboardTower
	end
	local core = 1 - math.clamp(math.abs(along - City.PlazaAlong) / 3000, 0, 1) -- 1 at the plaza
	local nearHighway = 1 - k / (City.Avenues - 1)
	local tall = 0.15 + 0.5 * core * 0.7 + 0.3 * nearHighway
	local roll = rng:NextNumber()
	if roll < tall * 0.5 then
		return KINDS.GlassTower
	elseif roll < tall then
		return KINDS.ArtDecoTower
	elseif roll < tall + (1 - tall) * 0.55 then
		return KINDS.Tenement
	end
	local _ = side
	return KINDS.Brownstone
end

local function building(kind: Kind, x: number, along: number, facing: Vector3, lotW: number, lotD: number)
	local cf = at(x, along, KERB_TOP - surface, facing)
	local piece = template(kind.name)
	if piece then
		-- Fit the Blender building (stoops, fire escapes, awnings included) inside its lot:
		-- shrink uniformly if needed, then centre its footprint on the lot.
		local model = place(piece, buildings, cf)
		local _, size = model:GetBoundingBox()
		local fit = math.min(1, (lotW - 1) / size.X, (lotD - 1) / size.Z)
		if fit < 1 then
			model:ScaleTo(model:GetScale() * fit)
		end
		local box, newSize = model:GetBoundingBox()
		local target = cf.Position + Vector3.new(0, newSize.Y / 2, 0)
		local offset = target - box.Position
		model:PivotTo(model:GetPivot() + offset)
		return
	end
	local h = kind.size.Y * rng:NextNumber(0.75, 1.15)
	local body = part(
		buildings,
		kind.name,
		Vector3.new(kind.size.X, h, kind.size.Z),
		cf * CFrame.new(0, h / 2, 0),
		kind.color,
		kind.material
	)
	body.CastShadow = true
end

-- Each block: two rows of lots, one facing each cross street.
for _, side in { "E", "W" } do
	for k = 0, City.Avenues - 2 do
		local x0, x1 = City.AvenueX(side, k), City.AvenueX(side, k + 1)
		local innerA, innerB = math.min(x0, x1) + SW / 2, math.max(x0, x1) - SW / 2
		local width = innerB - innerA
		for j = 0, City.Streets - 2 do
			local a0 = City.StreetAlong(j) + SW / 2
			local a1 = City.StreetAlong(j + 1) - SW / 2
			local depth = (a1 - a0) / 2
			for _, row in { { a0 + depth / 2, -Highway.Direction }, { a1 - depth / 2, Highway.Direction } } do
				local cursor = innerA
				while cursor < innerB - 20 do
					local kind = pickKind(side, k, row[1])
					local w = math.min(kind.size.X, innerB - cursor)
					if w < 20 then
						break
					end
					building(kind, cursor + w / 2, row[1], row[2], w, depth)
					cursor += w + 1
				end
			end
		end
		local _ = width
		task.wait()
	end
end

-- ------------------------------------------------------------------ props + signals

local props = Instance.new("Folder")
props.Name = "Props"
props.Parent = city
local signalsFolder = ReplicatedStorage:FindFirstChild("RoadSignals")
if not signalsFolder then
	signalsFolder = Instance.new("Folder")
	signalsFolder.Name = "RoadSignals"
	signalsFolder.Parent = ReplicatedStorage
end
local lightTemplate, lampTemplate = template("TrafficLight"), template("StreetLamp")

local function trafficLight(position: Vector3, facing: Vector3, group: string)
	-- Pole on the far-right corner, arm reaching left over the approach lanes, lamps
	-- facing the oncoming drivers (`facing` = toward them).
	local cf = CFrame.lookAt(position, position + facing)
	local model: Model
	if lightTemplate then
		model = place(lightTemplate, props, cf)
		visualOnly(model)
		collider(model, Vector3.new(1, 20, 1), cf * CFrame.new(0, 10, 0), "Barrier")
	else
		model = Instance.new("Model")
		model.Name = "TrafficLight"
		local dark = Color3.fromRGB(30, 32, 30)
		part(model, "Pole", Vector3.new(1, 20, 1), cf * CFrame.new(0, 10, 0), dark, Enum.Material.Metal)
		part(model, "Arm", Vector3.new(24, 0.5, 0.5), cf * CFrame.new(12, 19.2, 0), dark, Enum.Material.Metal)
		part(
			model,
			"Housing",
			Vector3.new(1.6, 4.8, 1.4),
			cf * CFrame.new(18, 16.6, 0),
			Color3.fromRGB(25, 25, 10),
			Enum.Material.SmoothPlastic
		)
		for i, name in { "RedLamp", "YellowLamp", "GreenLamp" } do
			part(
				model,
				name,
				Vector3.new(1.1, 1.1, 0.2),
				cf * CFrame.new(18, 18.1 - (i - 1) * 1.5, -0.75),
				Color3.fromRGB(40, 40, 40),
				Enum.Material.SmoothPlastic
			)
		end
		model.Parent = props
	end
	model:SetAttribute("SignalGroup", group)
	CollectionService:AddTag(model, "TrafficLight")
end

local headings = {
	{ dir = Highway.Direction, axis = "A" },
	{ dir = -Highway.Direction, axis = "A" },
	{ dir = Highway.GetRight(), axis = "X" },
	{ dir = -Highway.GetRight(), axis = "X" },
}
local cornerOffset = ROAD / 2 + 4
for _, side in { "E", "W" } do
	for k = 0, City.Avenues - 1 do
		for j = 0, City.Streets - 1 do
			local id = `{side}{k}_{j}`
			signalsFolder:SetAttribute(`{id}_A`, "Green")
			signalsFolder:SetAttribute(`{id}_X`, "Red")
			local centre = City.Point(City.AvenueX(side, k), City.StreetAlong(j))
				+ Vector3.new(0, KERB_TOP - surface, 0)
			for _, h in headings do
				local right = h.dir:Cross(up)
				local corner = centre + h.dir * cornerOffset + right * cornerOffset
				-- Only where a road arrives from this heading.
				local from = centre - h.dir * SW
				local lane = Roads.FindNearestLane(from, 30)
				if lane and lane.kind == "Street" then
					trafficLight(corner, -h.dir, `{id}_{h.axis}`)
				end
			end
			-- Street lamps on two corners, a hydrant, sometimes a subway entrance.
			for _, c in { { 1, 1 }, { -1, -1 } } do
				local spot = centre
					+ Highway.Direction * (c[1] * (SW / 2 + 6))
					+ Highway.GetRight() * (c[2] * (ROAD / 2 + 3))
				if lampTemplate then
					-- The imported lamp's arm points local -X (FBX mirror): facing c2 * Direction
					-- makes local -X point back toward the avenue's centre.
					local lampCf = CFrame.lookAt(spot, spot + Highway.Direction * c[2])
					visualOnly(place(lampTemplate, props, lampCf))
					collider(props, Vector3.new(0.8, 27, 0.8), lampCf * CFrame.new(0, 13.5, 0), "Barrier")
				else
					part(
						props,
						"StreetLamp",
						Vector3.new(0.7, 28, 0.7),
						CFrame.new(spot + Vector3.new(0, 14, 0)),
						Color3.fromRGB(28, 34, 28),
						Enum.Material.Metal
					)
				end
			end
			-- Street name sign on the corner (blades read the avenue and the cross street).
			do
				local spot = centre
					+ Highway.Direction * -(ROAD / 2 + 3)
					+ Highway.GetRight() * (if side == "E" then ROAD / 2 + 3 else -(ROAD / 2 + 3))
				local cf = CFrame.lookAt(spot, spot + Highway.Direction)
				local sign: Model
				local signTemplate = template("StreetSign")
				if signTemplate then
					sign = place(signTemplate, props, cf)
					visualOnly(sign)
					collider(sign, Vector3.new(0.4, 13, 0.4), cf * CFrame.new(0, 6.5, 0), "Barrier")
				else
					sign = Instance.new("Model")
					sign.Name = "StreetSign"
					local green = Color3.fromRGB(0, 84, 46)
					part(
						sign,
						"Post",
						Vector3.new(0.36, 13, 0.36),
						cf * CFrame.new(0, 6.5, 0),
						Color3.fromRGB(90, 92, 96),
						Enum.Material.Metal
					)
					part(
						sign,
						"BladeAvenue",
						Vector3.new(0.12, 1.3, 7),
						cf * CFrame.new(0, 12.4, 0),
						green,
						Enum.Material.SmoothPlastic
					)
					part(
						sign,
						"BladeStreet",
						Vector3.new(7, 1.3, 0.12),
						cf * CFrame.new(0, 11, 0),
						green,
						Enum.Material.SmoothPlastic
					)
					sign.Parent = props
				end
				sign:SetAttribute("AvenueName", City.AvenueName(side, k))
				sign:SetAttribute("StreetName", City.StreetName(j))
				CollectionService:AddTag(sign, "StreetSign")
			end
			if rng:NextNumber() < 0.15 and template("SubwayEntrance") then
				local spot = centre + Highway.Direction * (SW / 2 + 30) + Highway.GetRight() * (ROAD / 2 + 9)
				place(template("SubwayEntrance") :: Model, props, CFrame.lookAt(spot, spot + Highway.Direction))
			end
		end
	end
	task.wait()
end

-- ------------------------------------------------------------------ exit signs

local signs = Instance.new("Folder")
signs.Name = "Signs"
signs.Parent = city
local exitTemplate, shieldTemplate = template("ExitSign"), template("RouteShield")
local ROUTES = { "I-95", "I-278", "I-87", "I-678", "NY 9A", "FDR Dr" }
for i, exit in City.Exits() do
	local north = exit.side == "E"
	local centre = if north then 0 else Highway.GetSouthboundOffset()
	local signAlong = if north then exit.streetAlong - 900 else exit.streetAlong + 900
	local facing = if north then -Highway.Direction else Highway.Direction -- faces drivers
	local cf = hat(centre, signAlong, 0, -facing)
	local gantry: Model
	if exitTemplate then
		gantry = place(exitTemplate, signs, cf)
		visualOnly(gantry)
		for _, sx in { -42, 42 } do
			collider(gantry, Vector3.new(1.8, 30, 1.8), cf * CFrame.new(sx, 15, 0), "Barrier")
		end
	else
		gantry = Instance.new("Model")
		gantry.Name = "ExitSign"
		local steel = Color3.fromRGB(140, 145, 150)
		for _, sx in { -42, 42 } do
			part(gantry, "Post", Vector3.new(1.8, 30, 1.8), cf * CFrame.new(sx, 15, 0), steel, Enum.Material.Metal)
		end
		part(gantry, "Truss", Vector3.new(84, 5, 3), cf * CFrame.new(0, 26.5, 1.5), steel, Enum.Material.Metal)
		local green = Color3.fromRGB(0, 82, 46)
		part(
			gantry,
			"SignLeft",
			Vector3.new(30, 12, 0.4),
			cf * CFrame.new(-17, 26.5, -0.6),
			green,
			Enum.Material.SmoothPlastic
		)
		part(
			gantry,
			"SignRight",
			Vector3.new(30, 12, 0.4),
			cf * CFrame.new(18, 26.5, -0.6),
			green,
			Enum.Material.SmoothPlastic
		)
		part(
			gantry,
			"ExitTab",
			Vector3.new(10, 3.2, 0.4),
			cf * CFrame.new(26, 34.1, -0.6),
			green,
			Enum.Material.SmoothPlastic
		)
		gantry.Parent = signs
	end
	gantry:SetAttribute("ExitNumber", exit.number)
	gantry:SetAttribute("LeftText", if north then "I-495 North\nThru Traffic" else "I-495 South\nThru Traffic")
	gantry:SetAttribute("RightText", `{ROUTES[(i - 1) // 2 % #ROUTES + 1]}\n{City.StreetName(exit.j)}\n1/2 MILE`)
	CollectionService:AddTag(gantry, "HighwaySign")
	if shieldTemplate then
		local shieldAlong = signAlong + (if north then 120 else -120)
		local shieldAt = hat(centre + (if north then 44 else -44), shieldAlong, 0, -facing)
		local shield = place(shieldTemplate, signs, shieldAt)
		shield:SetAttribute("Route", "495")
		CollectionService:AddTag(shield, "RouteShield")
	end
end

-- Streaming: scripted models (lamps, sign text, screens) must arrive whole on clients.
for _, tag in { "TrafficLight", "HighwaySign", "RouteShield", "StreetSign" } do
	for _, model in CollectionService:GetTagged(tag) do
		if model:IsA("Model") then
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		end
	end
end
for _, model in buildings:GetChildren() do
	if model:IsA("Model") and model.Name == "BillboardTower" then
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end
end

folder:Destroy()
return ("City built: %d instances | highway edits: %d removed, %d barriers cut, %d bridge decks, %d curb cuts | kit=%s"):format(
	#city:GetDescendants(),
	edited.removed,
	edited.barriersCut,
	edited.decks,
	edited.curbCuts,
	tostring(kit ~= nil)
)
