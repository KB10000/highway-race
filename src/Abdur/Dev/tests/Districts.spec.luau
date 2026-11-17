-- Lune tests for Districts. Run from the repo root:
--   lune run src/Abdur/Dev/tests/Districts.spec.luau

local ZonePlan = require("../../../Nafis/Shared/ZonePlan")
local Districts = require("../../Shared/Districts")

local failures = 0
local function fail(msg: string)
	failures += 1
	if failures <= 20 then
		print("FAIL " .. msg)
	end
end

local city = { { x0 = 4700, a0 = 11900, x1 = 7300, a1 = 18100 } }
local checks = {
	{ 6000, 15000, nil }, -- in the city grid
	{ 6000, 19500, "Downtown" }, -- past the end of the grid, inside 0.8 of the inner ring
	{ 6000, 1000, "Skyscraper" }, -- the rounded ends
	{ 6000, 29000, "Skyscraper" },
	{ 6000 - 1950 * 1.7, 15000 + 2000, "Ghetto" }, -- NW quadrant of the hood band
	{ 6000 + 1950 * 1.7, 15000 - 2000, "Ghetto" }, -- SE
	{ 6000 + 1950 * 1.7, 15000 + 2000, "Hood" }, -- NE
	{ 6000 - 1950 * 1.7, 15000 - 2000, "Hood" }, -- SW
	{ 6000 + 1950 * 1.1, 15000, "Industrial" },
	{ 6000 + 4400, 15000, "Suburb" },
	{ 300, 15000, "Rural" },
	{ -100, 15000, nil },
}
for _, c in checks do
	local z = Districts.ZoneAt(ZonePlan, c[1], c[2], city)
	if z ~= c[3] then
		fail(`ZoneAt({c[1]}, {c[2]}) = {z}, want {c[3]}`)
	end
end

local roads = ZonePlan.RingLines()
table.insert(roads, { points = { { 6000, -6000 }, { 6000, 15000 - 6100 } }, half = 40 })
local hoods = Districts.Hoods(ZonePlan, roads, city, 1)
local perZone, perKind = {}, {}
for _, hood in hoods do
	for _, s in hood.sites do
		perZone[hood.zone] = (perZone[hood.zone] or 0) + 1
		perKind[s.kind] = (perKind[s.kind] or 0) + 1
		if Districts.ZoneAt(ZonePlan, s.x, s.a, city) ~= hood.zone then
			fail(`site {s.kind} at {s.x},{s.a} not in {hood.zone}`)
		end
		if ZonePlan.RoadClearance(s.x, s.a, roads) < s.lot / 2 then
			fail(`site {s.kind} at {s.x},{s.a} on a road`)
		end
		local cx, ca = s.x, s.a
		if cx > 4700 and cx < 7300 and ca > 11900 and ca < 18100 then
			fail(`site {s.kind} inside the city grid`)
		end
	end
end
for zone, layout in Districts.Layout do
	local n = perZone[zone] or 0
	if n == 0 then
		fail(`no sites in {zone}`)
	elseif n > layout.cap then
		fail(`{zone} has {n} sites, cap {layout.cap}`)
	end
end
for _, kind in { "SuburbMall", "SuburbGas", "SuburbShop", "HoodCourt", "GhettoLot", "Tower", "RuralBarn" } do
	if not perKind[kind] then
		fail(`no {kind}`)
	end
end
-- Deterministic.
local again = Districts.Hoods(ZonePlan, roads, city, 1)
if #again ~= #hoods or again[1].x ~= hoods[1].x then
	fail("not deterministic")
end

local total = 0
for zone, n in perZone do
	print(`{zone}: {n}`)
	total += n
end
print(`{#hoods} neighbourhoods, {total} sites`)
if failures > 0 then
	error(`{failures} failure(s)`)
end
print("Districts: all passed")
