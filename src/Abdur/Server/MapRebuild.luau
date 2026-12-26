--!strict
-- Abdur's map rebuild (2026-11-17, "Highway Race Map.pdf"), run at server start before the
-- districts: checks Shared/MapPlan's road graph, rebuilds the freeway network from it
-- (ServerStorage.NafisTools.BuildInterchanges: 12 exits, 12 radials, both rings, cross links),
-- builds every street and farm lane (Server/StreetBuilder), puts doors on the city's buildings
-- (Server/Interiors), lights the freeways (Server/FreewayLamps), tidies the leftovers (the
-- origin spawn pad) and dresses the land outside the beltway with hills and a ring of mountains.
-- Sets Workspace.Abdur's "StreetsReady" (the districts and Nafis's Skyline wait for it) and
-- "MapReady" attributes, and logs timings and part counts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local Countryside = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Countryside"))
local Highway = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Highway"))
local StreetBuilder = require(script.Parent.StreetBuilder)
local FreewayLamps = require(script.Parent.FreewayLamps)
local SoundWalls = require(script.Parent.SoundWalls)
local Interiors = require(script.Parent.Interiors)

local MapRebuild = {}

-- Beltway lateral of the outskirts fence (outside the loop; the outside exit ramps reach ~-711).
local OUTSKIRTS_FENCE = -850

local function countParts(root: Instance?): number
	if not root then
		return 0
	end
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function rock(parent: Instance, size: Vector3, scale: Vector3, cf: CFrame, colour: Color3, mat: Enum.Material)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = mat
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = scale
	mesh.Parent = p
	p.Parent = parent
	return p
end

-- Outside the beltway: plain fields (Countryside), rolling hills where the forest patches are
-- (their trees aren't imported), and mountains all round the edge of the ground.
local function outskirts(parent: Instance): number
	local folder = Instance.new("Folder")
	folder.Name = "Outskirts"
	local random = Random.new(20261117)
	local layout = Countryside.Layout()
	-- Background only (Abdur 2026-11-19: "a nice view from afar", out of reach): three rows of
	-- rolling hills round the whole loop beyond the fence (lateral OUTSKIRTS_FENCE), each row
	-- higher than the one before, then the mountains. Smooth squashed domes; the near two rows
	-- carry dark clumps of woodland. Persistent: the place streams, and a view from afar needs
	-- them loaded everywhere. Never on a countryside forest (its real trees stand there).
	-- (only when the forests really have trees: until PineTree / OakTree are imported they are
	-- empty, and the woodland clumps on the hills stand in for them)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local cityAssets = assets and assets:FindFirstChild("Nafis")
	cityAssets = cityAssets and cityAssets:FindFirstChild("City")
	local planted = cityAssets ~= nil and cityAssets:FindFirstChild("PineTree") ~= nil
	local function inForest(x: number, z: number, pad: number): boolean
		if not planted then
			return false
		end
		for _, f in layout.forests do
			local dx, dz = (x - f.x) / (f.rx + pad), (z - f.z) / (f.rz + pad)
			if dx * dx + dz * dz < 1 then
				return true
			end
		end
		return false
	end
	local rows = {
		-- lateral of the row's middle, half-width across, half-length along, height, woods
		{ lateral = -1560, across = { 420, 560 }, along = { 650, 1000 }, height = { 45, 110 }, woods = 5 },
		{ lateral = -2150, across = { 560, 760 }, along = { 900, 1400 }, height = { 120, 260 }, woods = 3 },
		{ lateral = -2900, across = { 700, 950 }, along = { 1100, 1700 }, height = { 260, 480 }, woods = 0 },
	}
	local loop = Highway.LoopLength
	local hills = 0
	for r, row in rows do
		local along = random:NextNumber(0, 600)
		local prev = Highway.Point(along, row.lateral)
		local stepWanted = 0
		while along < loop do
			-- walk until this row (wider than the road on the curves) has moved `stepWanted`
			local p = Highway.Point(along, row.lateral)
			if (p - prev).Magnitude >= stepWanted then
				prev = p
				local A = random:NextNumber(row.across[1], row.across[2])
				local B = random:NextNumber(row.along[1], row.along[2])
				local H = random:NextNumber(row.height[1], row.height[2])
				stepWanted = B * random:NextNumber(1.1, 1.5)
				local jitter = random:NextNumber(-120, 120)
				local centre = Highway.Point(along, row.lateral + jitter)
				centre = Vector3.new(centre.X, 0, centre.Z)
				if not inForest(centre.X, centre.Z, 150) then
					local model = Instance.new("Model")
					model.Name = "Hill"
					model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
					local cf = CFrame.lookAt(centre, centre + Highway.DirectionAt(along))
						* CFrame.Angles(0, random:NextNumber(-0.25, 0.25), 0)
					local shade = random:NextInteger(-12, 12)
					local green = Color3.fromRGB(80 + shade, 122 + shade + 4 * r, 58 + 3 * r)
					-- (parts stop at 2,048 a side; the mesh scale stretches the rest)
					local dims = Vector3.new(2 * A, 2 * H, 2 * B)
					local size = Vector3.new(math.min(dims.X, 2048), math.min(dims.Y, 2048), math.min(dims.Z, 2048))
					rock(model, size, dims / size, cf, green, Enum.Material.Grass)
					for _ = 1, row.woods do
						if random:NextNumber() < 0.6 then
							-- a clump of trees sitting on the dome's surface
							local u, v = random:NextNumber(-0.6, 0.6), random:NextNumber(-0.6, 0.6)
							local s = 1 - u * u - v * v
							if s > 0.1 then
								local w = random:NextNumber(70, 160)
								local y = H * math.sqrt(s)
								rock(
									model,
									Vector3.new(w, w * 0.55, w * random:NextNumber(0.8, 1.6)),
									Vector3.one,
									cf * CFrame.new(u * A, y + w * 0.1, v * B),
									Color3.fromRGB(38 + shade, 70 + shade, 40),
									Enum.Material.LeafyGrass
								)
							end
						end
					end
					model.Parent = folder
					hills += 1
				end
			end
			along += 40
		end
		task.wait()
	end
	local b = Countryside.Bounds
	local mountains = 0
	local function mountain(x: number, z: number)
		local model = Instance.new("Model")
		model.Name = "Mountain"
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local w = random:NextNumber(2600, 4200)
		local h = random:NextNumber(1400, 2600)
		local cf = CFrame.new(x, -100, z) * CFrame.Angles(0, random:NextNumber(0, math.pi), 0)
		local grey = random:NextInteger(95, 125)
		rock(
			model,
			Vector3.new(2048, 2048, 2048),
			Vector3.new(w / 2048, 2 * h / 2048, w * 0.8 / 2048),
			cf,
			Color3.fromRGB(grey, grey - 4, grey - 10),
			Enum.Material.Rock
		)
		-- a lower green shoulder and a snow cap
		rock(
			model,
			Vector3.new(2048, 2048, 2048),
			Vector3.new(w * 1.25 / 2048, h * 0.7 / 2048, w / 2048),
			cf * CFrame.new(w * 0.15, 0, 0),
			Color3.fromRGB(70, 100, 55),
			Enum.Material.Grass
		)
		rock(
			model,
			Vector3.new(2048, 2048, 2048),
			Vector3.new(w * 0.32 / 2048, h * 0.42 / 2048, w * 0.26 / 2048),
			cf * CFrame.new(0, h * 0.8, 0),
			Color3.fromRGB(240, 242, 246),
			Enum.Material.Snow
		)
		model.Parent = folder
		mountains += 1
	end
	-- two ranges: a close one just past the ground's edge, a taller one behind it (gaps between
	-- the first range's peaks show the second, so the skyline never repeats)
	for range = 0, 1 do
		local step = if range == 0 then 2300 else 3400
		local out = 1800 + range * 3600
		local jitter = 700 + range * 500
		for x = b.x0 - 1500 - range * 3000, b.x1 + 1500 + range * 3000, step do
			mountain(x + random:NextNumber(-jitter, jitter), b.z0 - out - random:NextNumber(0, 900))
			mountain(x + random:NextNumber(-jitter, jitter), b.z1 + out + random:NextNumber(0, 900))
		end
		for z = b.z0 + 1500, b.z1 - 1500, step do
			mountain(b.x0 - out - random:NextNumber(0, 900), z + random:NextNumber(-jitter, jitter))
			mountain(b.x1 + out + random:NextNumber(0, 900), z + random:NextNumber(-jitter, jitter))
		end
		task.wait()
	end
	-- One far ground layer under everything out to past the mountains, just under the real ground
	-- (which streams out with distance; this stays, so the horizon is never the void)
	local apron = Instance.new("Model")
	apron.Name = "HorizonGround"
	apron.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local margin = 12000
	local w, d = b.x1 - b.x0 + 2 * margin, b.z1 - b.z0 + 2 * margin
	local slab = Instance.new("Part")
	slab.Name = "Ground"
	slab.Anchored = true
	slab.CanCollide = false
	slab.CanQuery = false
	slab.CanTouch = false
	slab.CastShadow = false
	slab.Size = Vector3.new(2048, 1, 2048)
	slab.CFrame = CFrame.new((b.x0 + b.x1) / 2, -0.6, (b.z0 + b.z1) / 2)
	slab.Color = Color3.fromRGB(74, 116, 56)
	slab.Material = Enum.Material.Grass
	local slabMesh = Instance.new("BlockMesh")
	slabMesh.Scale = Vector3.new(w / 2048, 1, d / 2048)
	slabMesh.Parent = slab
	slab.Parent = apron
	apron.Parent = folder
	folder.Parent = parent
	return hills * 1 + mountains * 3
end

-- The open grass (Nafis/Map/Ground, 2048 cells) sat with its top at -0.25: 0.75 under every road
-- (0.5) and the grass verges (0.40). Cars that ran off a road onto it couldn't climb back
-- (Abdur's play test 2026-11-19, beside the inner ring). Lift it to just under the verges, so
-- every road edge is a small lip. Runs before anything is placed on the ground (fields, trees
-- and districts raycast for it).
local GROUND_TOP = 0.34
local function liftGround()
	local nafis = workspace:FindFirstChild("Nafis")
	local map = nafis and nafis:FindFirstChild("Map")
	local ground = map and map:FindFirstChild("Ground")
	if not ground then
		warn("[MapRebuild] Nafis/Map/Ground missing: ground not lifted")
		return 0
	end
	local n = 0
	for _, cell in ground:GetChildren() do
		if cell:IsA("BasePart") and cell.Name == "GroundCell" then
			local top = cell.Position.Y + cell.Size.Y / 2
			if top < GROUND_TOP then
				cell.CFrame += Vector3.new(0, GROUND_TOP - top, 0)
				n += 1
			end
		end
	end
	return n
end

-- An invisible wall round the edge of the ground (mountains stand beyond it): past it the world
-- just ended and cars fell off. Pieces at most 2,000 long (part size limit).
local function edgeWalls(parent: Instance): number
	local folder = Instance.new("Folder")
	folder.Name = "EdgeWalls"
	local b = Countryside.Bounds
	local inset, height, thick = 12, 300, 8
	local x0, x1, z0, z1 = b.x0 + inset, b.x1 - inset, b.z0 + inset, b.z1 - inset
	local n = 0
	local function wall(p: Vector3, q: Vector3)
		local len = (q - p).Magnitude
		local pieces = math.ceil(len / 2000)
		for i = 0, pieces - 1 do
			local a = p:Lerp(q, i / pieces)
			local c = p:Lerp(q, (i + 1) / pieces)
			local w = Instance.new("Part")
			w.Name = "EdgeWall"
			w.Anchored = true
			w.CanQuery = false
			w.CanTouch = false
			w.CastShadow = false
			w.Transparency = 1
			w.Size = Vector3.new(thick, height, (c - a).Magnitude + thick)
			w.CFrame = CFrame.lookAt((a + c) / 2, c) + Vector3.new(0, height / 2 - 1, 0)
			w.Parent = folder
			n += 1
		end
	end
	wall(Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z0))
	wall(Vector3.new(x1, 0, z0), Vector3.new(x1, 0, z1))
	wall(Vector3.new(x1, 0, z1), Vector3.new(x0, 0, z1))
	wall(Vector3.new(x0, 0, z1), Vector3.new(x0, 0, z0))
	-- The outskirts fence: all the way round the loop just past the outside exit ramps (they
	-- reach lateral ~-711), so the hills and mountains stay a view, never a place to drive to.
	local along = 0
	local prev = Highway.Point(0, OUTSKIRTS_FENCE)
	while along < Highway.LoopLength do
		along = math.min(along + 250, Highway.LoopLength)
		local p = Highway.Point(along, OUTSKIRTS_FENCE)
		wall(Vector3.new(prev.X, 0, prev.Z), Vector3.new(p.X, 0, p.Z))
		prev = p
	end
	folder.Parent = parent
	return n
end

function MapRebuild.Start()
	local lifted = liftGround()
	print(`[MapRebuild] ground lifted to {GROUND_TOP}: {lifted} cells`)
	task.spawn(function()
		local t0 = os.clock()
		local abdur = workspace:FindFirstChild("Abdur") or Instance.new("Folder")
		abdur.Name = "Abdur"
		abdur.Parent = workspace
		local plan = MapPlan.Get()
		local check = MapPlan.Check(plan)
		print(
			`[MapRebuild] plan: {#plan.roads} roads, {#plan.junctions} junctions, {#plan.exits} exits, {#plan.blocks} blocks; network parts {check.components}, dead ends {#check.deadEnds} ({math.floor(
				(os.clock() - t0) * 1000
			)} ms)`
		)
		local nafis = workspace:WaitForChild("Nafis", 60)

		-- The old origin spawn pad sat on the beltway: move it to the city lobby (the menu
		-- characters stand there; cars spawn only at the two lobbies) and sink the baseplate.
		local spawn = workspace:FindFirstChild("SpawnLocation")
		if spawn and spawn:IsA("SpawnLocation") then
			spawn.CFrame = CFrame.new(6420, 0.6, -12700)
			spawn.Transparency = 1
			spawn.CanCollide = false
		end
		local baseplate = workspace:FindFirstChild("Baseplate")
		if baseplate and baseplate:IsA("BasePart") then
			baseplate.CFrame = CFrame.new(0, -60, 0)
			baseplate.Transparency = 1
		end

		local t1 = os.clock()
		local tools = ServerStorage:FindFirstChild("NafisTools")
		local builder = tools and tools:FindFirstChild("BuildInterchanges")
		if builder and builder:IsA("ModuleScript") then
			local ok, result = pcall(require, builder)
			print(`[MapRebuild] freeways: {result} ({math.floor((os.clock() - t1) * 10) / 10} s)`)
			if not ok then
				warn("[MapRebuild] BuildInterchanges failed:", result)
			end
		else
			warn("[MapRebuild] ServerStorage.NafisTools.BuildInterchanges missing: keeping the saved network")
		end

		local ok, result = pcall(StreetBuilder.Build, plan)
		print(`[MapRebuild] streets: {result}`)
		if not ok then
			warn("[MapRebuild] StreetBuilder failed:", result)
		end
		-- Downtown's crosswalks were painted inside the junction box, so people crossed beside them.
		-- Stretched, the stripes lie between the kerbs, where CityTraffic and the walkers have them
		-- (Abdur 2026-12-24). Paint only.
		local city = nafis and nafis:FindFirstChild("City")
		local cityStreets = city and city:FindFirstChild("Streets")
		for _, junction in if cityStreets then cityStreets:GetChildren() else {} do
			local paint = junction.Name == "Intersection" and junction:FindFirstChild("Markings")
			if paint and paint:IsA("BasePart") and paint.Size.X < 60 then
				paint.Size = Vector3.new(72, paint.Size.Y, 72)
				paint.Position += Vector3.new(0, 0.03, 0)
			end
		end
		abdur:SetAttribute("StreetsReady", true)
		local okLamps, lamps = pcall(FreewayLamps.Build)
		print(`[MapRebuild] freeway lights: {lamps}`)
		if not okLamps then
			warn("[MapRebuild] FreewayLamps failed:", lamps)
		end
		local okSound, sound = pcall(SoundWalls.Build, plan)
		print(`[MapRebuild] sound walls: {sound}`)
		if not okSound then
			warn("[MapRebuild] SoundWalls failed:", sound)
		end

		local doors = Interiors.DoorCityBuildings()
		local scenery = outskirts(abdur)
		local walls = edgeWalls(abdur)
		print(`[MapRebuild] edge walls: {walls}`)
		local interchanges = nafis and nafis:FindFirstChild("Interchanges")
		print(
			`[MapRebuild] done in {math.floor((os.clock() - t0) * 10) / 10} s: {doors} city doors, {scenery} outskirts parts; parts: Interchanges {countParts(
				interchanges
			)}, Streets {countParts(abdur:FindFirstChild("Streets"))}, City {countParts(
				nafis and nafis:FindFirstChild("City")
			)}, Map {countParts(nafis and nafis:FindFirstChild("Map"))}`
		)
		abdur:SetAttribute("CityDoors", doors)
		-- The ramps are built beside the lane, so Nafis's EntryRamps left them where they are; without this
		-- mark its second pass leaves their street lamps standing too (else they move into the lane).
		for _, ramp in if interchanges then interchanges:GetChildren() else {} do
			if ramp:GetAttribute("BesideLane") == 0 then
				ramp:SetAttribute("BesideLane", nil)
			end
		end
		abdur:SetAttribute("MapReady", true)
	end)
end

return MapRebuild
