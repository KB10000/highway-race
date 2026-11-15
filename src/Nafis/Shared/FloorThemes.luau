--!strict
-- Floor themes for the enterable city buildings (task 5 step 4, docs/plan-task5-city.md).
-- Every walkable floor gets a theme (offices, club, gym, restaurant, apartments, arcade, ...)
-- and a furniture plan built from the InteriorKit props (tools/blender/propkit.py,
-- Assets/Nafis/InteriorKit/<Prop>). Pure data + maths, no Roblox services, so it runs the same
-- on the server, the client and in lune tests (tools/tests/floorthemes.luau).
--
-- Floor-local frame: x across, z deep, (0, 0) at the floor centre, the entrance / window side
-- at -z. A placement's yaw is CFrame.Angles(0, yaw, 0) (radians): yaw 0 = the prop's front
-- faces -z like the kit (Blender -Y front), pi faces +z, -pi/2 faces +x, pi/2 faces -x.
-- A chair's front is the way its sitter looks; Painting / Whiteboard are wall-hung, so the
-- client lifts them (WALL_HUNG). Sizes are the props' measured footprints in studs
-- (width along the prop's own x, depth along its front axis).

local FloorThemes = {}

export type Placement = { prop: string, x: number, z: number, yaw: number }
export type Rect = { x0: number, x1: number, z0: number, z1: number }
export type Theme = {
	name: string,
	label: string,
	-- Lighting: PointLight colour, brightness and the client ambience tag for the floor.
	light: { number },
	brightness: number,
	mood: string,
	-- One big prop in the middle of the free floor (dance floor, pool, fountain...).
	feature: string?,
	-- A furniture group repeated over the free floor on a grid: each item is
	-- { prop, dx, dz, yaw } relative to the cell centre; cell = { width, depth } in studs.
	cluster: { { any } }?,
	cell: { number }?,
	maxClusters: number?,
	-- Props stood against the walls, facing in, cycling through the list.
	wall: { string },
	wallGap: number,
	-- Wall props used at most once per floor (one DJ booth, one reception desk).
	once: { string }?,
}

local SIZE: { [string]: { number } } = {
	OfficeDesk = { 6, 3 },
	OfficeChair = { 2.2, 2.3 },
	MeetingTable = { 12, 8.6 },
	FileCabinet = { 1.8, 2.5 },
	Whiteboard = { 8.2, 0.5 },
	Plant = { 2.9, 3 },
	WaterCooler = { 1.4, 1.4 },
	Copier = { 3, 2.5 },
	Sofa = { 7, 3 },
	CoffeeTable = { 4, 2.2 },
	TVStand = { 7, 1.8 },
	Bed = { 5.8, 7.9 },
	Nightstand = { 1.8, 1.6 },
	Wardrobe = { 5, 2.5 },
	Kitchen = { 10.2, 2.6 },
	Fridge = { 3, 2.8 },
	DiningSet = { 7, 6.8 },
	Rug = { 9, 6 },
	FloorLamp = { 1.7, 1.8 },
	Bookshelf = { 6, 1.6 },
	BarCounter = { 12.4, 6 },
	BarStool = { 1.6, 1.6 },
	DJBooth = { 13.2, 2.9 },
	LoungeBooth = { 8, 5 },
	DanceFloor = { 17.9, 17.9 },
	Treadmill = { 2.6, 6.5 },
	WeightRack = { 8.1, 2.4 },
	BenchPress = { 7, 5.3 },
	PunchingBag = { 2, 3 },
	ServerRack = { 2.6, 3.7 },
	Workbench = { 8, 3 },
	ArcadeCabinet = { 2.6, 3.6 },
	PoolTable = { 9, 5 },
	VendingMachine = { 3.2, 2.9 },
	ReceptionDesk = { 12.4, 3 },
	ElevatorDoors = { 9, 1.2 },
	Planter = { 8, 3 },
	IndoorTree = { 8.3, 8.3 },
	Fountain = { 10, 10 },
	Armchair = { 3.2, 3.2 },
	ReadingTable = { 8, 3.6 },
	PoolBasin = { 25.6, 13.6 },
	Lounger = { 2.4, 6.8 },
	Pedestal = { 3, 3 },
	Painting = { 6.4, 0.4 },
	Scaffold = { 6.6, 3.4 },
	CementBags = { 6.4, 3 },
	BeamStack = { 12, 4.2 },
}
FloorThemes.Size = SIZE
FloorThemes.WallHung = { Painting = 3.5, Whiteboard = 1.5 } -- lift in studs

local PI = math.pi
local WARM = { 255, 236, 205 }
local COOL = { 220, 235, 255 }

local THEMES: { [string]: Theme } = {
	Lobby = {
		name = "Lobby",
		label = "Lobby",
		light = WARM,
		brightness = 1.4,
		mood = "lobby",
		feature = "Fountain",
		cluster = { { "Sofa", 0, -2.5, PI }, { "CoffeeTable", 0, 1.5, 0 }, { "Armchair", 5.5, 1.5, -PI / 2 } },
		cell = { 22, 14 },
		maxClusters = 2,
		wall = { "Planter", "Painting", "IndoorTree", "Painting" },
		wallGap = 6,
	},
	Offices = {
		name = "Offices",
		label = "Offices",
		light = COOL,
		brightness = 1.2,
		mood = "office",
		cluster = {
			{ "OfficeDesk", -3.5, 1.5, 0 },
			{ "OfficeChair", -3.5, -1.5, PI },
			{ "OfficeDesk", 3.5, 1.5, 0 },
			{ "OfficeChair", 3.5, -1.5, PI },
		},
		cell = { 17, 9 },
		wall = { "FileCabinet", "Whiteboard", "WaterCooler", "Copier", "Plant", "FileCabinet" },
		wallGap = 4,
	},
	MeetingRooms = {
		name = "MeetingRooms",
		label = "Meeting rooms",
		light = COOL,
		brightness = 1.1,
		mood = "office",
		cluster = {
			{ "MeetingTable", 0, 0, 0 },
			{ "OfficeChair", -4, -5.8, PI },
			{ "OfficeChair", 0, -5.8, PI },
			{ "OfficeChair", 4, -5.8, PI },
			{ "OfficeChair", -4, 5.8, 0 },
			{ "OfficeChair", 0, 5.8, 0 },
			{ "OfficeChair", 4, 5.8, 0 },
		},
		cell = { 20, 18 },
		wall = { "Whiteboard", "Plant", "WaterCooler", "Painting" },
		wallGap = 6,
	},
	Club = {
		name = "Club",
		label = "Night club",
		light = { 255, 60, 200 },
		brightness = 2.2,
		mood = "club",
		feature = "DanceFloor",
		cluster = { { "LoungeBooth", 0, 0, 0 } },
		cell = { 12, 9 },
		maxClusters = 4,
		wall = { "DJBooth", "BarCounter", "BarStool", "BarStool", "VendingMachine" },
		wallGap = 3,
		once = { "DJBooth" },
	},
	Gym = {
		name = "Gym",
		label = "Gym",
		light = COOL,
		brightness = 1.5,
		mood = "gym",
		cluster = {
			{ "Treadmill", -4, 0, 0 },
			{ "Treadmill", 0, 0, 0 },
			{ "Treadmill", 4, 0, 0 },
		},
		cell = { 15, 10 },
		maxClusters = 3,
		wall = { "WeightRack", "BenchPress", "PunchingBag", "BenchPress", "WaterCooler", "PunchingBag" },
		wallGap = 4,
	},
	Restaurant = {
		name = "Restaurant",
		label = "Restaurant",
		light = WARM,
		brightness = 1.1,
		mood = "restaurant",
		cluster = { { "DiningSet", 0, 0, 0 } },
		cell = { 12, 11 },
		wall = { "Kitchen", "Fridge", "BarCounter", "Plant", "Painting" },
		wallGap = 4,
	},
	Apartments = {
		name = "Apartments",
		label = "Apartments",
		light = WARM,
		brightness = 0.9,
		mood = "home",
		cluster = {
			{ "Rug", 0, 0, 0 },
			{ "Sofa", 0, 1.5, 0 },
			{ "CoffeeTable", 0, -1.5, 0 },
			{ "FloorLamp", 5.5, 1.5, 0 },
		},
		cell = { 15, 11 },
		maxClusters = 4,
		wall = { "Bed", "Nightstand", "Wardrobe", "Kitchen", "Fridge", "TVStand", "Bookshelf" },
		wallGap = 4,
	},
	Arcade = {
		name = "Arcade",
		label = "Arcade",
		light = { 120, 200, 255 },
		brightness = 1.9,
		mood = "arcade",
		cluster = { { "PoolTable", 0, 0, 0 } },
		cell = { 15, 11 },
		maxClusters = 4,
		wall = { "ArcadeCabinet", "ArcadeCabinet", "ArcadeCabinet", "VendingMachine" },
		wallGap = 1.5,
	},
	Library = {
		name = "Library",
		label = "Library",
		light = WARM,
		brightness = 0.9,
		mood = "quiet",
		cluster = {
			{ "ReadingTable", 0, 0, 0 },
			{ "OfficeChair", -2.5, -3, PI },
			{ "OfficeChair", 2.5, -3, PI },
			{ "OfficeChair", -2.5, 3, 0 },
			{ "OfficeChair", 2.5, 3, 0 },
		},
		cell = { 13, 12 },
		wall = { "Bookshelf", "Bookshelf", "Armchair", "FloorLamp" },
		wallGap = 1,
	},
	PoolSpa = {
		name = "PoolSpa",
		label = "Pool & spa",
		light = { 180, 230, 255 },
		brightness = 1.3,
		mood = "spa",
		feature = "PoolBasin",
		cluster = { { "Lounger", -2, 0, 0 }, { "Lounger", 2, 0, 0 } },
		cell = { 9, 10 },
		maxClusters = 6,
		wall = { "Planter", "IndoorTree", "VendingMachine", "Planter" },
		wallGap = 6,
	},
	TechLab = {
		name = "TechLab",
		label = "Tech lab",
		light = { 160, 220, 255 },
		brightness = 1.4,
		mood = "lab",
		cluster = {
			{ "Workbench", 0, 1.5, 0 },
			{ "OfficeChair", -2, -1.6, PI },
			{ "OfficeChair", 2, -1.6, PI },
		},
		cell = { 13, 9 },
		wall = { "ServerRack", "ServerRack", "ServerRack", "Whiteboard", "Copier" },
		wallGap = 1.5,
	},
	Gallery = {
		name = "Gallery",
		label = "Art gallery",
		light = { 255, 245, 230 },
		brightness = 1.6,
		mood = "quiet",
		cluster = { { "Pedestal", 0, 0, 0 } },
		cell = { 11, 11 },
		maxClusters = 8,
		wall = { "Painting", "Painting", "Painting", "Plant" },
		wallGap = 6,
	},
	Construction = {
		name = "Construction",
		label = "Under construction",
		light = { 255, 220, 160 },
		brightness = 0.8,
		mood = "site",
		cluster = { { "BeamStack", 0, -2, 0 }, { "CementBags", 0, 3, 0 } },
		cell = { 16, 12 },
		maxClusters = 4,
		wall = { "Scaffold", "CementBags", "Scaffold", "Workbench" },
		wallGap = 5,
	},
}
FloorThemes.Themes = THEMES

-- Themes a middle floor can get; the lobby is floor 0, PENTHOUSE picks the top floor.
local FLOOR_POOL = {
	"Offices",
	"MeetingRooms",
	"Club",
	"Gym",
	"Restaurant",
	"Apartments",
	"Arcade",
	"Library",
	"TechLab",
	"Gallery",
	"Construction",
}
local PENTHOUSE = { "Club", "PoolSpa", "Restaurant" }
FloorThemes.Pool = FLOOR_POOL

-- Small deterministic generator (same plan on every machine, no Random dependency).
local function rng(seed: number): () -> number
	local state = (math.floor(seed) % 2147483646) + 1
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- Theme for floor `floor` (0 = ground) of a building with `floors` walkable floors.
-- Middle floors walk a per-building shuffle of FLOOR_POOL, so no theme repeats until all
-- have been used and neighbouring floors always differ.
function FloorThemes.ThemeFor(buildingSeed: number, floor: number, floors: number): Theme
	if floor <= 0 then
		return THEMES.Lobby
	end
	local roll = rng(buildingSeed)
	local order = table.clone(FLOOR_POOL)
	for i = #order, 2, -1 do
		local j = 1 + math.floor(roll() * i)
		order[i], order[j] = order[j], order[i]
	end
	if floor >= floors - 1 and floors > 2 then
		-- Penthouse: never the same theme as the floor below.
		local below = if floor > 1 then order[1 + (floor - 2) % #order] else "Lobby"
		local pick = 1 + (buildingSeed % #PENTHOUSE)
		if PENTHOUSE[pick] == below then
			pick = pick % #PENTHOUSE + 1
		end
		return THEMES[PENTHOUSE[pick]]
	end
	return THEMES[order[1 + (floor - 1) % #order]]
end

local function footprint(prop: string, yaw: number): (number, number)
	local s = SIZE[prop]
	local quarter = math.floor(yaw / (PI / 2) + 0.5) % 2
	if quarter == 1 then
		return s[2], s[1]
	end
	return s[1], s[2]
end

local function overlaps(a: Rect, b: Rect, gap: number): boolean
	return a.x0 < b.x1 + gap and b.x0 < a.x1 + gap and a.z0 < b.z1 + gap and b.z0 < a.z1 + gap
end

local function rectAt(prop: string, x: number, z: number, yaw: number): Rect
	local w, d = footprint(prop, yaw)
	return { x0 = x - w / 2, x1 = x + w / 2, z0 = z - d / 2, z1 = z + d / 2 }
end

-- Furniture plan for one floor of `width` x `depth` studs (inside the walls). `keepOut` holds
-- rects to leave empty (elevator core, stairs, the entrance strip). Returns placements that
-- stay inside the floor, clear of the keep-outs and of each other (with a walkway gap).
function FloorThemes.Plan(theme: Theme, width: number, depth: number, keepOut: { Rect }?, seed: number?): { Placement }
	local roll = rng((seed or 1) * 7919 + #theme.name)
	local taken: { Rect } = {}
	for _, r in keepOut or {} do
		table.insert(taken, r)
	end
	local out: { Placement } = {}
	local hw, hd = width / 2, depth / 2
	local MARGIN = 0.5

	local function fits(r: Rect, gap: number): boolean
		if r.x0 < -hw + MARGIN or r.x1 > hw - MARGIN or r.z0 < -hd + MARGIN or r.z1 > hd - MARGIN then
			return false
		end
		for _, t in taken do
			if overlaps(r, t, gap) then
				return false
			end
		end
		return true
	end

	local function put(prop: string, x: number, z: number, yaw: number, gap: number): boolean
		if not SIZE[prop] then
			return false
		end
		local r = rectAt(prop, x, z, yaw)
		if not fits(r, gap) then
			return false
		end
		table.insert(taken, r)
		table.insert(out, { prop = prop, x = x, z = z, yaw = yaw })
		return true
	end

	-- 1. Walls: walk the four walls, each prop backed against the wall and facing in.
	local WALL_OFF = MARGIN + 0.1
	local cursor = 1
	local used: { [string]: boolean } = {}
	local sides = {
		-- { along-axis length, place(t, d) -> x, z, yaw }
		{
			width,
			function(t: number, d: number)
				return t, hd - WALL_OFF - d / 2, 0
			end,
		}, -- back wall
		{
			depth,
			function(t: number, d: number)
				return -hw + WALL_OFF + d / 2, t, -PI / 2
			end,
		}, -- left
		{
			depth,
			function(t: number, d: number)
				return hw - WALL_OFF - d / 2, t, PI / 2
			end,
		}, -- right
		{
			width,
			function(t: number, d: number)
				return t, -hd + WALL_OFF + d / 2, PI
			end,
		}, -- front (windows)
	}
	-- yaw 0 faces -z, so on the back wall (+z) yaw 0 faces into the room; the front wall props
	-- turn round (yaw pi) to face +z, the side walls turn a quarter.
	for side, info in sides do
		local length = info[1] :: number
		local place = info[2] :: (number, number) -> (number, number, number)
		local t = -length / 2 + 2
		local guard = 0
		while t < length / 2 - 2 and guard < 200 do
			guard += 1
			local prop = theme.wall[1 + (cursor - 1) % #theme.wall]
			local s = SIZE[prop]
			if not s then
				break
			end
			-- Big flat props (pools, dance floors) never go on walls; the front wall skips
			-- tall storage so the windows stay clear.
			local w, d = s[1], s[2]
			local x, z, yaw = place(t + w / 2, d)
			if
				(side == 4 and (prop == "Wardrobe" or prop == "Bookshelf" or prop == "Kitchen"))
				or (used[prop] and theme.once and table.find(theme.once, prop))
			then
				cursor += 1
				t += 1
			elseif put(prop, x, z, yaw, 0.2) then
				used[prop] = true
				cursor += 1
				t += w + theme.wallGap
			else
				t += 2
			end
		end
	end

	-- 2. Feature: centred in the floor, nudged if the core is in the way.
	if theme.feature then
		local nudges = { { 0, 0 }, { 0, -hd / 3 }, { 0, hd / 3 }, { -hw / 3, 0 }, { hw / 3, 0 } }
		for _, n in nudges do
			if put(theme.feature, n[1], n[2], 0, 3) then
				break
			end
		end
	end

	-- 3. Clusters on a grid over what is left, in a shuffled order so floors of the same
	-- theme still differ, until maxClusters.
	local cluster, cell = theme.cluster, theme.cell
	if cluster and cell then
		local cw, cd = cell[1], cell[2]
		local nx = math.max(1, math.floor((width - 8) / cw))
		local nz = math.max(1, math.floor((depth - 8) / cd))
		local cells = {}
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				table.insert(cells, { -(nx * cw) / 2 + cw * (i + 0.5), -(nz * cd) / 2 + cd * (j + 0.5) })
			end
		end
		for i = #cells, 2, -1 do
			local j = 1 + math.floor(roll() * i)
			cells[i], cells[j] = cells[j], cells[i]
		end
		local limit = theme.maxClusters or 8 -- keeps a floor near 60-90 parts'-worth of props
		local placed = 0
		for _, c in cells do
			if placed >= limit then
				break
			end
			-- All of a cluster or nothing: test every item first.
			local ok = true
			local rects = {}
			for _, item in cluster do
				local r = rectAt(item[1], c[1] + item[2], c[2] + item[3], item[4])
				if not fits(r, 1) then
					ok = false
					break
				end
				-- Items inside one cluster may touch each other (chairs at a desk).
				for _, other in rects do
					if overlaps(r, other, -0.05) and item[1] ~= "Rug" then
						ok = false
					end
				end
				if item[1] ~= "Rug" then
					table.insert(rects, r)
				end
			end
			if ok then
				placed += 1
				for _, item in cluster do
					table.insert(out, { prop = item[1], x = c[1] + item[2], z = c[2] + item[3], yaw = item[4] })
				end
				for _, r in rects do
					table.insert(taken, r)
				end
				-- The rug's own rect is not reserved, so reserve the cell's footprint instead.
				table.insert(
					taken,
					{ x0 = c[1] - cw / 2 + 1, x1 = c[1] + cw / 2 - 1, z0 = c[2] - cd / 2 + 1, z1 = c[2] + cd / 2 - 1 }
				)
			end
		end
	end
	return out
end

return FloorThemes
