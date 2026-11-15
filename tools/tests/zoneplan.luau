-- lune test for src/Nafis/Shared/ZonePlan.luau: run `lune run tools/tests/zoneplan`.
local ZonePlan = require("../../src/Nafis/Shared/ZonePlan")

local failures = 0
local function fail(msg: string)
	failures += 1
	if failures <= 20 then
		print("FAIL " .. msg)
	end
end

-- Zones at known points.
local checks = {
	{ 6000, 15000, nil }, -- centre: downtown
	{ 6000 + 1950 * 1.1, 15000, "Industrial" },
	{ 6000 + 1950 * 1.7, 15000, "Hood" },
	{ 6000, 15000 + 6100 * 1.7, "Hood" },
	{ 6000 + 4400, 15000, "Suburb" },
	{ 300, 15000, "Rural" },
	{ -100, 15000, nil }, -- outside the beltway
	{ 6000, -5900, nil }, -- right on the curve
}
for _, c in checks do
	local z = ZonePlan.ZoneAt(c[1], c[2])
	if z ~= c[3] then
		fail(`ZoneAt({c[1]}, {c[2]}) = {z}, want {c[3]}`)
	end
end

-- A fake radial along x = 6000 from a = 0 to the inner ring, plus the two rings.
local roads = ZonePlan.RingLines()
table.insert(roads, { points = { { 6000, -6000 }, { 6000, 15000 - 6100 } }, half = 40 })
local sites = ZonePlan.Sites(roads, 1)
local perZone, perKind = {}, {}
for _, s in sites do
	perZone[s.zone] = (perZone[s.zone] or 0) + 1
	perKind[s.kind] = (perKind[s.kind] or 0) + 1
	if ZonePlan.ZoneAt(s.x, s.a) ~= s.zone then
		fail(`site {s.kind} at {s.x},{s.a} not in {s.zone}`)
	end
	if ZonePlan.RoadClearance(s.x, s.a, roads) < 60 then
		fail(`site {s.kind} at {math.floor(s.x)},{math.floor(s.a)} within 60 of a road`)
	end
	local f = s.face
	if math.abs(f[1]) + math.abs(f[2]) ~= 1 then
		fail("bad face vector")
	end
end
-- No two sites on top of each other.
table.sort(sites, function(p, q)
	return p.x < q.x
end)
for i = 1, #sites do
	for j = i + 1, #sites do
		if sites[j].x - sites[i].x > 60 then
			break
		end
		if math.abs(sites[j].a - sites[i].a) < 60 then
			fail(`sites overlap at {math.floor(sites[i].x)},{math.floor(sites[i].a)}`)
		end
	end
end
local parts = {}
for k, v in perZone do
	table.insert(parts, `{k} {v}`)
end
table.sort(parts)
print(`{#sites} sites: {table.concat(parts, ", ")}`)
for _, zone in { "Industrial", "Hood", "Suburb", "Rural" } do
	if (perZone[zone] or 0) < 20 then
		fail(`only {perZone[zone] or 0} {zone} sites`)
	end
end
if #sites > 700 then
	fail("over the cap")
end
print(if failures == 0 then "ALL OK" else `{failures} failures`)
