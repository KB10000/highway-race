--!strict
-- Which buildings can be entered and what's inside (Abdur 2026-11-20: "about 90% of the
-- buildings accessible and interactive"). Pure data + maths, no Roblox services, so the lune
-- spec (Dev/tests/BuildingDoors.spec.luau) runs it too.
--
-- Every enterable building gets one real door on its street face (Server/DistrictBuilder via
-- Server/Interiors.AddDoor). A door doesn't hold an interior: it leads to a shared room for its
-- building type, built once far under the map (Server/Interiors), and the room's exit puts you
-- back outside the door you came in by. Lobbies (towers, hotels, malls, apartment blocks) have a
-- lift panel up to themed floors. Rooms are furnished from Nafis's FloorThemes props; the
-- extra themes below (corner store, diner, bar, garage, farmhouse, barn ...) use the same props.

local BuildingDoors = {}

local PI = math.pi
local WARM = { 255, 236, 205 }
local COOL = { 220, 235, 255 }

export type Room = {
	theme: string, -- FloorThemes.Themes or BuildingDoors.Themes
	label: string,
	floors: { string }?, -- lift floors (theme names), for lobbies
}

-- Rooms by id. A floor reached by lift is its own room (Interiors keys it "floor:<theme>").
BuildingDoors.Rooms = {
	Tower = {
		theme = "Lobby",
		label = "Tower lobby",
		floors = { "Offices", "MeetingRooms", "TechLab", "Restaurant", "Gym", "Club", "PoolSpa" },
	},
	Hotel = { theme = "Lobby", label = "Hotel lobby", floors = { "MotelRoom", "Restaurant", "Gym", "PoolSpa", "Club" } },
	Mall = { theme = "MallHall", label = "Mall", floors = { "Arcade", "Restaurant", "Gym", "Gallery" } },
	ApartmentLobby = { theme = "Hallway", label = "Apartments", floors = { "Apartments", "Home" } },
	Offices = { theme = "Offices", label = "Offices" },
	CornerStore = { theme = "CornerStore", label = "Corner store" },
	Diner = { theme = "Diner", label = "Diner" },
	Bar = { theme = "Bar", label = "Bar" },
	Club = { theme = "Club", label = "Night club" },
	Gym = { theme = "Gym", label = "Gym" },
	Arcade = { theme = "Arcade", label = "Arcade" },
	Restaurant = { theme = "Restaurant", label = "Restaurant" },
	Gallery = { theme = "Gallery", label = "Gallery" },
	Library = { theme = "Library", label = "Library" },
	Warehouse = { theme = "Warehouse", label = "Warehouse" },
	Workshop = { theme = "Construction", label = "Workshop" },
	Garage = { theme = "Garage", label = "Garage" },
	AutoShop = { theme = "Garage", label = "Auto shop" },
	Chapel = { theme = "Chapel", label = "Chapel" },
	Motel = { theme = "MotelRoom", label = "Motel" },
	Home = { theme = "Home", label = "Home" },
	Farmhouse = { theme = "Farmhouse", label = "Farmhouse" },
	Barn = { theme = "Barn", label = "Barn" },
} :: { [string]: Room }

-- Building kind -> room id, or a list (picked by the building's seed), or false: not enterable
-- (tanks, scrapyards, burnt-out and boarded shells, silos). Kinds that aren't buildings at all
-- (courts, empty lots, gardens, plazas) are in NOT_BUILDINGS. Also covers the city's own kinds
-- (Tower / Apartments / Shop, Server/Interiors.DoorCityBuildings) and Nafis's Skyline towers.
local SHOPS = { "CornerStore", "Diner", "Arcade", "Gym", "Gallery", "Restaurant", "Bar", "Library" }
BuildingDoors.Kinds = {
	-- downtown + skyscraper ends: a lobby with a lift to the themed floors
	Tower = "Tower",
	TowerSlim = "Tower",
	DowntownTower = "Tower",
	DowntownStepped = "Tower",
	DowntownTwin = "Tower",
	DowntownRound = "Tower",
	DowntownLShape = "Tower",
	DowntownOffice = "Tower",
	DowntownMidrise = { "Tower", "Offices" },
	DowntownHotel = "Hotel",
	DowntownPrewar = "ApartmentLobby",
	Skyline = "Tower",
	-- industrial
	IndustrialWarehouse = "Warehouse",
	IndustrialDepot = "Warehouse",
	IndustrialCold = "Warehouse",
	IndustrialHangar = "Warehouse",
	IndustrialFactory = "Workshop",
	IndustrialSawtooth = "Workshop",
	IndustrialAuto = "AutoShop",
	IndustrialOffice = "Offices",
	IndustrialTanks = false,
	IndustrialScrap = false,
	-- hood + ghetto
	HoodWalkUp = "ApartmentLobby",
	HoodBrownstones = "ApartmentLobby",
	HoodMixed = { "CornerStore", "Diner", "Arcade", "Gym", "ApartmentLobby" },
	HoodCornerStore = "CornerStore",
	HoodBar = { "Bar", "Club" },
	HoodChurch = "Chapel",
	GhettoProjects = "ApartmentLobby",
	GhettoTenement = "ApartmentLobby",
	GhettoMotel = "Motel",
	GhettoLiquor = "CornerStore",
	GhettoBoarded = false,
	GhettoBurnt = false,
	-- suburbs
	SuburbHouse = "Home",
	SuburbDuplex = "Home",
	SuburbRanch = "Home",
	SuburbColonial = "Home",
	SuburbModern = "Home",
	SuburbBungalow = "Home",
	SuburbTownhouses = "Home",
	SuburbCottage = "Home",
	SuburbChurch = "Chapel",
	SuburbDiner = "Diner",
	SuburbShop = SHOPS,
	SuburbMall = "Mall",
	SuburbGas = "CornerStore",
	-- farms
	RuralFarmhouse = "Farmhouse",
	RuralBarn = "Barn",
	RuralSilo = false,
	-- the city's saved buildings
	Apartments = "ApartmentLobby",
	Shop = "Offices", -- (no sign on them: an office, not a surprise diner)
} :: { [string]: string | { string } | false }

BuildingDoors.NotBuildings =
	{ HoodCourt = true, GhettoLot = true, HoodGarden = true, TowerPlaza = true, DowntownPlaza = true }

-- What the sign over the door says decides the room and the prompt (Abdur 2026-12-22: "make every
-- single interactable thing accurate"): a barber's door used to open a gym. { theme, label }.
BuildingDoors.Signs = {
	BAKERY = { "Diner", "Bakery" },
	CAFE = { "Diner", "Cafe" },
	["COFFEE"] = { "Diner", "Cafe" },
	DONUTS = { "Diner", "Donut shop" },
	PIZZA = { "Diner", "Pizza place" },
	RAMEN = { "Diner", "Ramen bar" },
	NOODLES = { "Diner", "Noodle bar" },
	TACOS = { "Diner", "Taco shop" },
	KEBAB = { "Diner", "Kebab shop" },
	CHICKEN = { "Diner", "Chicken shop" },
	SUSHI = { "Restaurant", "Sushi bar" },
	["ICE CREAM"] = { "Diner", "Ice cream shop" },
	DINER = { "Diner", "Diner" },
	EAT = { "Diner", "Diner" },
	["BURGERS 24H"] = { "Diner", "Burger diner" },
	["STARLITE DINER"] = { "Diner", "Starlite Diner" },
	DELI = { "CornerStore", "Deli" },
	BODEGA = { "CornerStore", "Bodega" },
	["24/7"] = { "CornerStore", "24/7 store" },
	GROCERY = { "CornerStore", "Grocery" },
	["MINI MART"] = { "CornerStore", "Mini mart" },
	PRODUCE = { "CornerStore", "Produce store" },
	PHARMACY = { "CornerStore", "Pharmacy" },
	PHONES = { "CornerStore", "Phone shop" },
	VAPE = { "CornerStore", "Vape shop" },
	FLOWERS = { "Flowers", "Flower shop" },
	HARDWARE = { "Garage", "Hardware store" },
	RECORDS = { "Records", "Record shop" },
	VINYL = { "Records", "Record shop" },
	BOOKS = { "Library", "Book shop" },
	GAS = { "CornerStore", "Gas station shop" },
	BARBER = { "Salon", "Barber" },
	NAILS = { "Salon", "Nail salon" },
	TATTOO = { "Salon", "Tattoo studio" },
	LAUNDRY = { "Laundry", "Laundry" },
	ARCADE = { "Arcade", "Arcade" },
	GYM = { "Gym", "Gym" },
	CLUB = { "Club", "Night club" },
	LOUNGE = { "Club", "Lounge" },
	KARAOKE = { "Club", "Karaoke bar" },
	JAZZ = { "Club", "Jazz club" },
	BAR = { "Bar", "Bar" },
	TAVERN = { "Bar", "Tavern" },
	["SPORTS BAR"] = { "Bar", "Sports bar" },
	["THE PIT"] = { "Bar", "The Pit bar" },
	CINEMA = { "Cinema", "Cinema" },
	BANK = { "Offices", "Bank" },
	HOTEL = { "Lobby", "Hotel lobby" },
	["AUTO BODY"] = { "Garage", "Auto body shop" },
	["QUICK LUBE"] = { "Garage", "Quick lube shop" },
	["SPEED SHOP"] = { "Garage", "Speed shop" },
	["TYRES & EXHAUSTS"] = { "Garage", "Tyre shop" },
} :: { [string]: { string } }
for sign, room in BuildingDoors.Signs do
	BuildingDoors.Rooms[`Sign_{sign}`] = {
		theme = room[1],
		label = room[2],
		floors = if sign == "HOTEL" then BuildingDoors.Rooms.Hotel.floors else nil,
	}
end

-- The room for a building with these signs on it (adverts and graffiti aren't in Signs).
function BuildingDoors.RoomForSigns(texts: { string }): string?
	for _, text in texts do
		if BuildingDoors.Signs[text] then
			return `Sign_{text}`
		end
	end
	return nil
end

-- Room id for a building of `kind` (nil: no door). `seed` picks among a kind's rooms.
function BuildingDoors.RoomFor(kind: string, seed: number?): string?
	local entry = BuildingDoors.Kinds[kind]
	if type(entry) == "string" then
		return entry
	elseif type(entry) == "table" then
		return entry[1 + math.floor(math.abs(seed or 0)) % #entry]
	end
	return nil
end

-- Door placement. `boxes` are a building's solid parts in its lot frame (x across, y up from
-- the ground, z deep with the street at -z), as centre + half extents. The door goes on the
-- street face of the big block nearest the street that stands on the ground (a podium, a
-- shopfront, a farmhouse; not a fence, canopy roof, pillar or sign), as near the lot's middle
-- as the block allows. Returns the door's x and the face's z, or nil.
export type Box = { x: number, y: number, z: number, hx: number, hy: number, hz: number }

local MIN_HEIGHT = 8 -- a door is 8 tall
local MIN_WIDTH = 7 -- door 5 + frame
local MIN_DEPTH = 5 -- walls deeper than a fence
local GROUND_SLACK = 3 -- the block reaches down to within this of the ground

function BuildingDoors.FrontDoor(boxes: { Box }): (number?, number?)
	local best: Box? = nil
	for _, b in boxes do
		if
			b.hy * 2 >= MIN_HEIGHT
			and b.hx * 2 >= MIN_WIDTH
			and b.hz * 2 >= MIN_DEPTH
			and b.y - b.hy <= GROUND_SLACK
			and (best == nil or b.z - b.hz < best.z - best.hz)
		then
			best = b
		end
	end
	if not best then
		return nil, nil
	end
	local edge = MIN_WIDTH / 2
	local x = math.clamp(0, best.x - best.hx + edge, best.x + best.hx - edge)
	return x, best.z - best.hz
end

-- Axis-aligned half extents of a box of `size` turned by a rotation whose columns are the
-- unit vectors r (x axis), u (y axis), l (z axis), each as {x, y, z}.
function BuildingDoors.HalfExtents(
	size: { number },
	r: { number },
	u: { number },
	l: { number }
): (number, number, number)
	local sx, sy, sz = size[1] / 2, size[2] / 2, size[3] / 2
	return math.abs(r[1]) * sx + math.abs(u[1]) * sy + math.abs(l[1]) * sz,
		math.abs(r[2]) * sx + math.abs(u[2]) * sy + math.abs(l[2]) * sz,
		math.abs(r[3]) * sx + math.abs(u[3]) * sy + math.abs(l[3]) * sz
end

-- Where a player stands on arriving in a room: by the entrance (room-local z), spread across so
-- a group arriving together doesn't stack. `n` counts arrivals.
function BuildingDoors.ArrivalOffset(n: number): number
	local slot = n % 5
	return (slot - 2) * 2.5
end

-- Extra room themes in FloorThemes' shape (light, cluster, wall ...), plus: `room` = {width,
-- depth} for rooms smaller than the standard 76 x 56, `floor` / `walls` colours, `tint` per
-- prop colour.
BuildingDoors.Themes = {
	Hallway = {
		name = "Hallway",
		label = "Apartments",
		light = WARM,
		brightness = 1.3,
		mood = "lobby",
		cluster = { { "Sofa", 0, -1.5, PI }, { "CoffeeTable", 0, 2, 0 } },
		cell = { 16, 10 },
		maxClusters = 1,
		wall = { "Planter", "Painting", "VendingMachine", "Painting", "Plant" },
		wallGap = 6,
		room = { 52, 36 },
		floor = { 120, 100, 85 },
	},
	MallHall = {
		name = "MallHall",
		label = "Mall",
		light = WARM,
		brightness = 1.6,
		mood = "lobby",
		feature = "Fountain",
		cluster = { { "Planter", 0, 0, 0 } },
		cell = { 18, 10 },
		maxClusters = 4,
		wall = { "VendingMachine", "Painting", "IndoorTree", "VendingMachine", "Plant" },
		wallGap = 5,
		floor = { 225, 222, 215 },
	},
	CornerStore = {
		name = "CornerStore",
		label = "Corner store",
		light = COOL,
		brightness = 1.6,
		mood = "shop",
		cluster = { { "Bookshelf", 0, -1, 0 }, { "Bookshelf", 0, 1, PI } },
		cell = { 10, 8 },
		maxClusters = 6,
		wall = { "ReceptionDesk", "Fridge", "Fridge", "VendingMachine", "Bookshelf", "Fridge" },
		wallGap = 1,
		once = { "ReceptionDesk" },
		room = { 44, 34 },
		floor = { 200, 200, 195 },
		tint = { Bookshelf = { 200, 60, 50 }, Fridge = { 225, 235, 240 } },
	},
	Diner = {
		name = "Diner",
		label = "Diner",
		light = WARM,
		brightness = 1.6,
		mood = "restaurant",
		cluster = { { "DiningSet", 0, 0, 0 } },
		cell = { 11, 10 },
		wall = { "BarCounter", "BarStool", "BarStool", "BarStool", "Kitchen", "Fridge", "VendingMachine" },
		wallGap = 1.5,
		once = { "BarCounter", "Kitchen" },
		room = { 56, 36 },
		floor = { 235, 235, 235 },
		tint = { DiningSet = { 200, 40, 50 }, BarStool = { 200, 40, 50 } },
	},
	Bar = {
		name = "Bar",
		label = "Bar",
		light = { 255, 170, 90 },
		brightness = 1.4,
		mood = "club",
		cluster = { { "PoolTable", 0, 0, 0 } },
		cell = { 16, 11 },
		maxClusters = 2,
		wall = { "BarCounter", "BarStool", "BarStool", "BarStool", "LoungeBooth", "ArcadeCabinet", "VendingMachine" },
		wallGap = 2,
		once = { "BarCounter" },
		room = { 50, 36 },
		floor = { 90, 60, 40 },
		tint = { PoolTable = { 30, 110, 60 } },
	},
	Salon = {
		name = "Salon",
		label = "Salon",
		light = COOL,
		brightness = 1.6,
		mood = "shop",
		cluster = { { "Armchair", 0, 0, 0 } },
		cell = { 9, 10 },
		maxClusters = 4,
		wall = { "ReceptionDesk", "Painting", "Wardrobe", "Painting", "Plant", "Sofa" },
		wallGap = 3,
		once = { "ReceptionDesk", "Sofa" },
		room = { 40, 32 },
		floor = { 60, 62, 68 },
		tint = { Armchair = { 190, 40, 50 } },
	},
	Laundry = {
		name = "Laundry",
		label = "Laundry",
		light = COOL,
		brightness = 1.7,
		mood = "shop",
		cluster = { { "Sofa", 0, 0, 0 } },
		cell = { 14, 10 },
		maxClusters = 2,
		wall = { "Copier", "Copier", "Copier", "Copier", "VendingMachine" },
		wallGap = 0.6,
		room = { 44, 32 },
		floor = { 205, 215, 220 },
		tint = { Copier = { 240, 244, 248 } },
	},
	Flowers = {
		name = "Flowers",
		label = "Flower shop",
		light = WARM,
		brightness = 1.6,
		mood = "shop",
		cluster = { { "Planter", 0, 0, 0 }, { "Plant", 4, 0, 0 } },
		cell = { 11, 8 },
		maxClusters = 6,
		wall = { "ReceptionDesk", "Plant", "Planter", "Plant", "IndoorTree" },
		wallGap = 1.5,
		once = { "ReceptionDesk" },
		room = { 40, 32 },
		floor = { 150, 120, 95 },
	},
	Records = {
		name = "Records",
		label = "Record shop",
		light = WARM,
		brightness = 1.4,
		mood = "shop",
		cluster = { { "Bookshelf", 0, -1, 0 }, { "Bookshelf", 0, 1, PI } },
		cell = { 11, 9 },
		maxClusters = 4,
		wall = { "ReceptionDesk", "Painting", "DJBooth", "Bookshelf", "Painting", "Bookshelf" },
		wallGap = 2,
		once = { "ReceptionDesk", "DJBooth" },
		room = { 44, 34 },
		floor = { 100, 70, 50 },
	},
	Cinema = {
		name = "Cinema",
		label = "Cinema",
		light = { 255, 190, 140 },
		brightness = 0.9,
		mood = "lobby",
		cluster = { { "Sofa", -5, 0, PI }, { "Sofa", 5, 0, PI } },
		cell = { 22, 7 },
		wall = { "ReceptionDesk", "Painting", "VendingMachine", "Painting", "Plant" },
		wallGap = 4,
		once = { "ReceptionDesk" },
		room = { 56, 52 },
		floor = { 95, 25, 35 },
		walls = { 70, 30, 40 },
		tint = { Sofa = { 160, 25, 40 } },
	},
	Warehouse = {
		name = "Warehouse",
		label = "Warehouse",
		light = COOL,
		brightness = 1.3,
		mood = "industrial",
		cluster = { { "CementBags", -4, -2, 0 }, { "CementBags", 4, -2, 0 }, { "BeamStack", 0, 3, 0 } },
		cell = { 16, 12 },
		wall = { "Scaffold", "Workbench", "FileCabinet", "Scaffold", "VendingMachine" },
		wallGap = 3,
		floor = { 130, 130, 128 },
		walls = { 160, 160, 155 },
	},
	Garage = {
		name = "Garage",
		label = "Garage",
		light = COOL,
		brightness = 1.5,
		mood = "industrial",
		cluster = { { "Workbench", 0, 0, 0 } },
		cell = { 14, 10 },
		maxClusters = 4,
		wall = { "Workbench", "FileCabinet", "Scaffold", "VendingMachine", "Workbench" },
		wallGap = 2,
		floor = { 110, 110, 112 },
		walls = { 170, 165, 150 },
		tint = { Workbench = { 190, 40, 35 } },
	},
	Chapel = {
		name = "Chapel",
		label = "Chapel",
		light = WARM,
		brightness = 1.2,
		mood = "lobby",
		cluster = { { "Sofa", -4.5, 0, PI }, { "Sofa", 4.5, 0, PI } },
		cell = { 20, 6 },
		wall = { "Pedestal", "Planter", "Painting", "Planter", "Painting" },
		wallGap = 4,
		once = { "Pedestal" },
		room = { 44, 56 },
		floor = { 110, 80, 60 },
		tint = { Sofa = { 110, 70, 45 } },
	},
	MotelRoom = {
		name = "MotelRoom",
		label = "Rooms",
		light = WARM,
		brightness = 1.1,
		mood = "home",
		cluster = { { "Bed", 0, 0, 0 } },
		cell = { 12, 12 },
		maxClusters = 3,
		wall = { "Nightstand", "TVStand", "Wardrobe", "FloorLamp", "VendingMachine" },
		wallGap = 2,
		room = { 44, 32 },
		floor = { 120, 90, 80 },
	},
	Home = {
		name = "Home",
		label = "Home",
		light = WARM,
		brightness = 1.2,
		mood = "home",
		feature = "DiningSet",
		cluster = { { "Sofa", 0, -2.5, PI }, { "CoffeeTable", 0, 1, 0 }, { "Armchair", 5.5, 1, -PI / 2 } },
		cell = { 16, 12 },
		maxClusters = 1,
		wall = { "Kitchen", "Fridge", "TVStand", "Bookshelf", "FloorLamp", "Bed", "Wardrobe", "Plant" },
		wallGap = 2,
		once = { "Kitchen", "Fridge", "Bed" },
		room = { 48, 36 },
	},
	Farmhouse = {
		name = "Farmhouse",
		label = "Farmhouse",
		light = { 255, 220, 170 },
		brightness = 1.1,
		mood = "home",
		feature = "DiningSet",
		cluster = { { "Sofa", 0, -2.5, PI }, { "CoffeeTable", 0, 1, 0 } },
		cell = { 14, 12 },
		maxClusters = 1,
		wall = { "Kitchen", "Fridge", "Bookshelf", "Armchair", "FloorLamp", "Wardrobe", "Bed" },
		wallGap = 2,
		once = { "Kitchen", "Fridge", "Bed" },
		room = { 50, 38 },
		floor = { 125, 85, 55 },
		walls = { 230, 220, 195 },
	},
	Barn = {
		name = "Barn",
		label = "Barn",
		light = { 255, 220, 160 },
		brightness = 1.0,
		mood = "industrial",
		cluster = { { "CementBags", 0, -1.6, 0 }, { "CementBags", 0, 1.6, 0 } },
		cell = { 10, 9 },
		maxClusters = 6,
		wall = { "BeamStack", "Workbench", "CementBags", "Scaffold" },
		wallGap = 3,
		floor = { 120, 95, 60 },
		walls = { 150, 50, 40 },
		tint = { CementBags = { 215, 185, 90 }, BeamStack = { 130, 95, 60 } },
	},
} :: { [string]: any }

return BuildingDoors
