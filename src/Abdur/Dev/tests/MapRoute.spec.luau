-- Lune tests for MapRoute (GPS routes over MapPlan's roads). Run from the repo root:
--   lune run src/Abdur/Dev/tests/MapRoute.spec.luau
-- A hand-made grid (straight, turning, wrapping round a loop), then the real map: routes between
-- far-apart blocks exist, start and end at the asked points, stay on roads, are no shorter than
-- the straight line and not absurdly longer.

local MapRoute = require("../../Shared/MapRoute")
local MapPlan = require("../../Shared/MapPlan")

local failures = 0
local function fail(msg: string)
	failures += 1
	if failures <= 30 then
		print("FAIL " .. msg)
	end
end
local function near(a: number, b: number, tol: number): boolean
	return math.abs(a - b) <= tol
end

-- Two crossing straight roads and a square loop around them.
--   road 1: x 0..1000 at a = 500;  road 2: a 0..1000 at x = 500;  road 3: closed square 0..1000
local roads = {
	{ line = { { 0, 500 }, { 1000, 500 } } },
	{ line = { { 500, 0 }, { 500, 1000 } } },
	{ line = { { 0, 0 }, { 1000, 0 }, { 1000, 1000 }, { 0, 1000 } }, closed = true },
}
local junctions = {
	{ x = 500, a = 500, roads = { 1, 2 } },
	{ x = 0, a = 500, roads = { 1, 3 } },
	{ x = 1000, a = 500, roads = { 1, 3 } },
	{ x = 500, a = 0, roads = { 2, 3 } },
	{ x = 500, a = 1000, roads = { 2, 3 } },
}
local g = MapRoute.Build(roads, junctions)

local r = MapRoute.Find(g, 100, 500, 900, 500) -- along road 1
if not r or not near(r.length, 800, 1) then
	fail(`straight route length {r and r.length}, want 800`)
end
r = MapRoute.Find(g, 100, 500, 500, 900) -- turn at the middle
if not r or not near(r.length, 800, 1) then
	fail(`turning route length {r and r.length}, want 800`)
end
-- (100, 0) to (0, 100) on the loop: shortest is round the corner at (0, 0), across the seam.
r = MapRoute.Find(g, 100, 0, 0, 100)
if not r or not near(r.length, 200, 1) then
	fail(`seam route length {r and r.length}, want 200`)
else
	local passed = false
	for _, p in r.points do
		if near(p[1], 0, 0.5) and near(p[2], 0, 0.5) then
			passed = true
		end
	end
	if not passed then
		fail("seam route doesn't go through the corner (0, 0)")
	end
end
-- Off-road ends: the straight legs to the nearest road count.
r = MapRoute.Find(g, 100, 560, 900, 440)
if not r or not near(r.length, 60 + 800 + 60, 1) then
	fail(`off-road route length {r and r.length}, want 920`)
end
-- Progress / Remaining along a route.
r = MapRoute.Find(g, 100, 500, 500, 900)
if r then
	local d, seg = MapRoute.Progress(r.points, 300, 510)
	if not near(d, 10, 0.5) then
		fail(`progress distance {d}, want 10`)
	end
	local left = MapRoute.Remaining(r.points, seg, 300, 500)
	if not near(left, 600, 1) then
		fail(`remaining {left}, want 600`)
	end
end

-- The real map.
local plan = MapPlan.Get()
local t0 = os.clock()
local real = MapRoute.Build(plan.roads, plan.junctions)
local built = os.clock() - t0
if built > 0.5 then
	fail(`building the graph took {built} s`)
end
local blocks = plan.blocks
local tried, longest = 0, 0
for k = 1, 12 do
	local b1 = blocks[(k * 37) % #blocks + 1]
	local b2 = blocks[(k * 91 + 300) % #blocks + 1]
	local fx, fa = (b1.x0 + b1.x1) / 2, (b1.a0 + b1.a1) / 2
	local tx, ta = (b2.x0 + b2.x1) / 2, (b2.a0 + b2.a1) / 2
	local t1 = os.clock()
	local route = MapRoute.Find(real, fx, fa, tx, ta)
	longest = math.max(longest, os.clock() - t1)
	tried += 1
	if not route then
		fail(`no route from block {k}`)
		continue
	end
	local straight = math.sqrt((tx - fx) ^ 2 + (ta - fa) ^ 2)
	if route.length + 1 < straight then
		fail(`route {k} ({route.length}) shorter than the straight line ({straight})`)
	end
	if route.length > straight * 4 + 3000 then
		fail(`route {k} ({route.length}) far longer than the straight line ({straight})`)
	end
	local first, last = route.points[1], route.points[#route.points]
	if
		not (
			near(first[1], fx, 0.01)
			and near(first[2], fa, 0.01)
			and near(last[1], tx, 0.01)
			and near(last[2], ta, 0.01)
		)
	then
		fail(`route {k} doesn't start / end at the asked points`)
	end
	-- every inner point lies on some road
	for i = 2, #route.points - 1 do
		local p = route.points[i]
		local _, _, d = MapRoute.Nearest(real, p[1], p[2])
		if d > 1 then
			fail(`route {k} point {i} is {d} studs off the roads`)
			break
		end
	end
end
if longest > 0.25 then
	fail(`a route took {longest} s`)
end

print(
	`MapRoute: {tried} map routes, graph {#real.nodes} nodes in {math.floor(built * 1000)} ms, slowest route {math.floor(
		longest * 1000
	)} ms`
)
if failures > 0 then
	error(`{failures} failure(s)`)
end
print("MapRoute: all good")
