-- Lune tests for BuildingDoors (enterable buildings: room picking + door placement). Run from
-- the repo root:
--   lune run src/Abdur/Dev/tests/BuildingDoors.spec.luau

local BuildingDoors = require("../../Shared/BuildingDoors")
local FloorThemes = require("../../../Nafis/Shared/FloorThemes")

local failures = 0
local function fail(msg: string)
	failures += 1
	if failures <= 30 then
		print("FAIL " .. msg)
	end
end
local function near(a: number?, b: number, what: string)
	if a == nil or math.abs(a - b) > 1e-6 then
		fail(`{what}: got {a}, want {b}`)
	end
end

local function themeOf(name: string): any
	return BuildingDoors.Themes[name] or FloorThemes.Themes[name]
end

-- Every kind's rooms exist; every room's theme and lift floors exist.
for kind, entry in BuildingDoors.Kinds do
	local list = if type(entry) == "table" then entry elseif type(entry) == "string" then { entry } else {}
	for _, room in list do
		if not BuildingDoors.Rooms[room] then
			fail(`kind {kind}: no room {room}`)
		end
	end
end
for id, room in BuildingDoors.Rooms do
	if not themeOf(room.theme) then
		fail(`room {id}: no theme {room.theme}`)
	end
	for _, floor in room.floors or {} do
		if not themeOf(floor) then
			fail(`room {id}: no floor theme {floor}`)
		end
	end
	if room.floors and #room.floors > 8 then
		fail(`room {id}: lift panel too long ({#room.floors})`)
	end
end

-- The extra themes only use kit props, and furnish a room with something in it.
for name, theme in BuildingDoors.Themes do
	local props = {}
	for _, p in theme.wall do
		table.insert(props, p)
	end
	for _, c in theme.cluster or {} do
		table.insert(props, c[1])
	end
	if theme.feature then
		table.insert(props, theme.feature)
	end
	for _, p in props do
		if not FloorThemes.Size[p] then
			fail(`theme {name}: unknown prop {p}`)
		end
	end
	local w = theme.room and theme.room[1] or 76
	local d = theme.room and theme.room[2] or 56
	local keep = { { x0 = -6, x1 = 8 + 8 * 3, z0 = -d / 2, z1 = -d / 2 + 8 } }
	local plan = FloorThemes.Plan(theme, w, d, keep, 3)
	if #plan < 4 then
		fail(`theme {name}: only {#plan} props`)
	end
	for _, p in plan do
		if math.abs(p.x) > w / 2 or math.abs(p.z) > d / 2 then
			fail(`theme {name}: {p.prop} outside the room`)
		end
		if p.z < -d / 2 + 8 and p.x > -6 and p.x < 32 and FloorThemes.Size[p.prop][1] < 6 then
			fail(`theme {name}: {p.prop} in the entrance strip at {p.x}, {p.z}`)
		end
	end
end

-- About 90% of building kinds are enterable (district kinds; not courts/lots/plazas).
local enterable, total = 0, 0
for kind, entry in BuildingDoors.Kinds do
	if kind ~= "Apartments" and kind ~= "Shop" and kind ~= "Skyline" and not BuildingDoors.NotBuildings[kind] then
		total += 1
		if entry then
			enterable += 1
		end
	end
end
local share = enterable / total
if share < 0.85 or share > 0.97 then
	fail(`enterable share {share}`)
end
print(`enterable kinds: {enterable}/{total} ({math.floor(share * 100 + 0.5)}%)`)
for kind in BuildingDoors.NotBuildings do
	if BuildingDoors.Kinds[kind] then
		fail(`{kind} isn't a building but has a door`)
	end
end

-- RoomFor: strings as-is, lists by seed (any seed, stays in the list), false / unknown -> nil.
if BuildingDoors.RoomFor("SuburbDiner") ~= "Diner" then
	fail("SuburbDiner -> Diner")
end
if BuildingDoors.RoomFor("RuralSilo", 3) ~= nil or BuildingDoors.RoomFor("NoSuchKind") ~= nil then
	fail("silo / unknown kind should have no door")
end
local seen = {}
for seed = -20, 200, 7 do
	local room = BuildingDoors.RoomFor("SuburbShop", seed + 0.5)
	if not room or not BuildingDoors.Rooms[room] then
		fail(`SuburbShop seed {seed}: {room}`)
	else
		seen[room] = true
	end
	if BuildingDoors.RoomFor("SuburbShop", seed) ~= BuildingDoors.RoomFor("SuburbShop", seed) then
		fail("RoomFor not deterministic")
	end
end
local kinds = 0
for _ in seen do
	kinds += 1
end
if kinds < 4 then
	fail(`SuburbShop picks only {kinds} rooms`)
end

-- FrontDoor: a tower podium behind a fence and a gas canopy -> the podium's street face.
local podium = { x = 0, y = 11, z = 10, hx = 50, hy = 11, hz = 40 }
local fence = { x = 0, y = 4, z = -40, hx = 30, hy = 4, hz = 0.25 } -- thin
local canopyRoof = { x = 0, y = 18, z = -35, hx = 20, hy = 1, hz = 12 } -- off the ground
local pillar = { x = 10, y = 9, z = -35, hx = 1, hy = 9, hz = 1 } -- narrow
local sign = { x = 0, y = 3, z = -38, hx = 8, hy = 3, hz = 3 } -- low
local x, z = BuildingDoors.FrontDoor({ fence, canopyRoof, pillar, sign, podium })
near(x, 0, "podium door x")
near(z, -30, "podium door z")

-- Off-centre building: door clamped inside its front (3.5 from the corner).
x, z = BuildingDoors.FrontDoor({ { x = 20, y = 10, z = 0, hx = 10, hy = 10, hz = 10 } })
near(x, 13.5, "off-centre door x")
near(z, -10, "off-centre door z")

-- Of two blocks the one nearer the street wins.
x, z = BuildingDoors.FrontDoor({
	{ x = 0, y = 30, z = 10, hx = 20, hy = 30, hz = 20 },
	{ x = -5, y = 5, z = -15, hx = 12, hy = 5, hz = 5 },
})
near(x, 0, "shopfront door x")
near(z, -20, "shopfront door z")

-- Nothing big enough: no door.
x, z = BuildingDoors.FrontDoor({ fence, pillar, sign })
if x ~= nil or z ~= nil then
	fail("no door expected without a building")
end

-- HalfExtents: a quarter turn about y swaps x and z.
local hx, hy, hz = BuildingDoors.HalfExtents({ 10, 4, 2 }, { 0, 0, -1 }, { 0, 1, 0 }, { 1, 0, 0 })
near(hx, 1, "turned hx")
near(hy, 2, "turned hy")
near(hz, 5, "turned hz")
hx, hy, hz = BuildingDoors.HalfExtents({ 10, 4, 2 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 })
near(hx, 5, "plain hx")
near(hz, 1, "plain hz")

-- Arrivals spread across the entrance, never far from the door.
local spots = {}
for n = 1, 10 do
	local o = BuildingDoors.ArrivalOffset(n)
	if math.abs(o) > 5 then
		fail(`arrival {n} at {o}`)
	end
	spots[o] = true
end
local distinct = 0
for _ in spots do
	distinct += 1
end
if distinct ~= 5 then
	fail(`arrival spots: {distinct}`)
end

if failures > 0 then
	error(`{failures} BuildingDoors check(s) failed`)
end
print("BuildingDoors: all checks passed")
