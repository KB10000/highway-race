-- Lune tests for MapPlan: the road graph of the whole map. Run from the repo root:
--   lune run src/Abdur/Dev/tests/MapPlan.spec.luau
-- One connected network (beltway, ramps, bridges, radials, rings, links, the city grid, every
-- street and farm lane), no dead ends, no street meeting the beltway at grade, 12 exits whose
-- radials all reach the inner ring, blocks and fields off every road.

local MapPlan = require("../../Shared/MapPlan")

local failures = 0
local function fail(msg: string)
	failures += 1
	if failures <= 30 then
		print("FAIL " .. msg)
	end
end

local t0 = os.clock()
local plan = MapPlan.Get()
local took = os.clock() - t0

local check = MapPlan.Check(plan)
if check.components ~= 1 then
	fail(`network has {check.components} separate parts, want 1`)
end
for _, d in check.deadEnds do
	fail("dead end: " .. d)
end
for _, b in check.bad do
	fail("at-grade meeting with the beltway: " .. b)
end

-- 12 exits; every radial ends on the inner ring or on an apex radial that does.
if #plan.exits ~= 12 then
	fail(`{#plan.exits} exits, want 12`)
end
local byName = {}
for i, r in plan.roads do
	byName[r.name] = i
end
local inner = byName.InnerRing
local function touches(a: number, b: number): boolean
	for _, j in plan.junctions do
		if table.find(j.roads, a) and table.find(j.roads, b) then
			return true
		end
	end
	return false
end
local apexRadials = {}
for _, e in plan.exits do
	if e.side == "C1" or e.side == "C2" then
		table.insert(apexRadials, byName[e.name .. "_Radial"])
	end
end
for _, e in plan.exits do
	local radial = byName[e.name .. "_Radial"]
	if not radial then
		fail(`{e.name} has no radial`)
	elseif not touches(radial, inner) then
		local viaApex = false
		for _, apex in apexRadials do
			if touches(radial, apex) and touches(apex, inner) then
				viaApex = true
			end
		end
		if not viaApex then
			fail(`{e.name}'s radial doesn't reach the inner ring`)
		end
	end
	if radial and not touches(radial, byName.MiddleRing) and e.side ~= "C1" and e.side ~= "C2" then
		-- every straight radial crosses the middle ring (the apex ones cross it at its tips)
		fail(`{e.name}'s radial doesn't cross the middle ring`)
	end
end

-- The city meets the inner ring through the new downtown streets.
local cityToRing = 0
for _, j in plan.junctions do
	local hasRing, hasDowntown = false, false
	for _, r in j.roads do
		if r == inner then
			hasRing = true
		elseif string.find(plan.roads[r].name, "Downtown") or string.find(plan.roads[r].name, "Cap") then
			hasDowntown = true
		end
	end
	if hasRing and hasDowntown then
		cityToRing += 1
	end
end
if cityToRing < 30 then
	fail(`only {cityToRing} downtown streets meet the inner ring`)
end

-- No street or lane rides alongside a freeway (overlapping surfaces / barriers in the lanes):
-- every sample closer than both half-widths must be near a junction of the two.
do
	local freeways = {}
	for i, r in plan.roads do
		if r.kind == "freeway" then
			table.insert(freeways, i)
		end
	end
	local alongside = 0
	for i, r in plan.roads do
		if r.kind == "street" or r.kind == "lane" then
			local line = r.line
			for k = 1, #line - 1 do
				local p, q = line[k], line[k + 1]
				local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
				for d = 0, len, 20 do
					local s = { p[1] + (q[1] - p[1]) * d / len, p[2] + (q[2] - p[2]) * d / len }
					for _, fi in freeways do
						local f = plan.roads[fi]
						local fl = f.line
						for m = 1, #fl - 1 do
							if MapPlan.SegDist(s, fl[m], fl[m + 1]) < (r.width + f.width) / 2 then
								local nearJunction = false
								for _, j in plan.junctions do
									if
										math.abs(j.x - s[1]) < 160
										and math.abs(j.a - s[2]) < 160
										and table.find(j.roads, i)
										and table.find(j.roads, fi)
									then
										nearJunction = true
										break
									end
								end
								if not nearJunction then
									alongside += 1
									if alongside <= 5 then
										fail(
											`{r.name} runs on top of {f.name} at ({math.floor(s[1])}, {math.floor(s[2])})`
										)
									end
								end
								break
							end
						end
					end
				end
			end
		end
	end
end

-- Blocks and fields stay off the roads; zones are where the blueprint puts them.
for _, list in { plan.blocks, plan.fields } do
	for _, b in list do
		if MapPlan.RoadClearance((b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2, 50) < 0 then
			fail(`block at ({b.x0}, {b.a0}) sits on a road`)
		end
	end
end
local zones = {}
for _, b in plan.blocks do
	zones[b.zone] = (zones[b.zone] or 0) + 1
end
for _, z in { "Downtown", "Industrial", "Hood", "Ghetto", "Suburb" } do
	if (zones[z] or 0) < 10 then
		fail(`only {zones[z] or 0} {z} blocks`)
	end
end
if #plan.farms < 20 or #plan.fields < 200 then
	fail(`rural too thin: {#plan.farms} farms, {#plan.fields} fields`)
end
for _, c in
	{
		{ 6000, 15000, "Downtown" },
		{ 6000 + 2200, 15000, "Industrial" },
		{ 6000 - 3000, 15000 + 3000, "Ghetto" },
		{ 6000 + 3000, 15000 + 3000, "Hood" },
		{ 6000 + 4000, 15000, "Suburb" },
		{ 500, 15000, "Rural" },
		{ -100, 15000, nil },
	}
do
	local z = MapPlan.ZoneAt(c[1], c[2])
	if z ~= c[3] then
		fail(`ZoneAt({c[1]}, {c[2]}) = {z}, want {c[3]}`)
	end
end

local kinds = {}
for _, r in plan.roads do
	kinds[r.kind] = (kinds[r.kind] or 0) + 1
end
local summary = {}
for k, n in kinds do
	table.insert(summary, `{k} {n}`)
end
table.sort(summary)
local zs = {}
for k, n in zones do
	table.insert(zs, `{k} {n}`)
end
table.sort(zs)
print(
	`MapPlan: {#plan.roads} roads ({table.concat(summary, ", ")}), {#plan.junctions} junctions, {#plan.blocks} blocks ({table.concat(
		zs,
		", "
	)}), {#plan.parks} parks, {#plan.fields} fields, {#plan.farms} farms; built in {math.floor(took * 1000)} ms`
)
if failures > 0 then
	print(`{failures} failure(s)`)
	error("MapPlan spec failed")
end
print("MapPlan spec: all passed")
