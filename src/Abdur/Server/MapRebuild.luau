--!strict
-- Abdur's map rebuild (2026-11-17, "Highway Race Map.pdf"), run at server start before the
-- districts: checks Shared/MapPlan's road graph, rebuilds the freeway network from it
-- (ServerStorage.NafisTools.BuildInterchanges: 12 exits, 12 radials, both rings, cross links),
-- builds every street and farm lane (Server/StreetBuilder), puts doors on the city's buildings
-- (Server/Interiors), tidies the leftovers (the origin spawn pad) and dresses the land outside
-- the beltway with hills and a ring of mountains. Sets Workspace.Abdur's "StreetsReady" (the
-- districts and Nafis's Skyline wait for it) and "MapReady" attributes, and logs timings and
-- part counts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local Countryside = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Countryside"))
local StreetBuilder = require(script.Parent.StreetBuilder)
local Interiors = require(script.Parent.Interiors)

local MapRebuild = {}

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
	local hills = 0
	for i, f in layout.forests do
		local r = math.min(f.rx, f.rz)
		if r > 250 then
			local model = Instance.new("Model")
			model.Name = "Hill"
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			local height = random:NextNumber(70, 220)
			local green = Color3.fromRGB(78 + random:NextInteger(0, 25), 118 + random:NextInteger(0, 25), 58)
			-- a squashed dome: wide footprint, `height` above the ground
			rock(
				model,
				Vector3.new(2 * f.rx, 2 * height, 2 * f.rz),
				Vector3.one,
				CFrame.new(f.x, 0, f.z),
				green,
				Enum.Material.Grass
			)
			model.Parent = folder
			hills += 1
		end
		if i % 20 == 0 then
			task.wait()
		end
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
	local step = 3000
	for x = b.x0 - 1500, b.x1 + 1500, step do
		mountain(x + random:NextNumber(-500, 500), b.z0 - 1800 - random:NextNumber(0, 900))
		mountain(x + random:NextNumber(-500, 500), b.z1 + 1800 + random:NextNumber(0, 900))
	end
	for z = b.z0 + 1500, b.z1 - 1500, step do
		mountain(b.x0 - 1800 - random:NextNumber(0, 900), z + random:NextNumber(-500, 500))
		mountain(b.x1 + 1800 + random:NextNumber(0, 900), z + random:NextNumber(-500, 500))
	end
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
		abdur:SetAttribute("StreetsReady", true)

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
		abdur:SetAttribute("MapReady", true)
	end)
end

return MapRebuild
