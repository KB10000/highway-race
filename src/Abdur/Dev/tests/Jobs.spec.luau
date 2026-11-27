-- Lune tests for Jobs (hood job boards -> black van deliveries). Run from the repo root:
--   lune run src/Abdur/Dev/tests/Jobs.spec.luau
-- On the real map: boards stand in both hoods, far apart, on a sidewalk beside a street; every
-- board gets 2-3 offers to different areas, vans park in a street's curb lane, routes exist, and
-- pay / time stay inside the economy's bands.

local Jobs = require("../../Shared/Jobs")
local MapPlan = require("../../Shared/MapPlan")
local MapRoute = require("../../Shared/MapRoute")

local failures = 0
local function fail(msg: string)
	failures += 1
	if failures <= 30 then
		print("FAIL " .. msg)
	end
end

local cfg = Jobs.Config

-- Pay / XP / time bands.
if Jobs.Pay(0) ~= cfg.PayMin then
	fail(`pay at 0 studs {Jobs.Pay(0)}, want the minimum {cfg.PayMin}`)
end
if Jobs.Pay(1e6) ~= cfg.PayMax then
	fail(`pay at a huge route {Jobs.Pay(1e6)}, want the cap {cfg.PayMax}`)
end
if Jobs.Pay(5000) % 50 ~= 0 then
	fail(`pay not rounded to $50: {Jobs.Pay(5000)}`)
end
local last = 0
for len = 0, 20000, 500 do
	local p = Jobs.Pay(len)
	if p < last then
		fail(`pay falls with distance at {len}`)
	end
	last = p
end
-- Under the 3-star escape ($1,000) at a short hop, under the 5-star one ($2,500) at the cap.
if Jobs.Pay(3000) > 1000 or cfg.PayMax > 2600 then
	fail(`pay too high against escapes: 3k studs {Jobs.Pay(3000)}, cap {cfg.PayMax}`)
end
if Jobs.TimeLimit(8000) < 8000 / 100 then
	fail("time limit shorter than a fast drive")
end

-- Nearest curb road (street / city) distance, for checks.
local plan = MapPlan.Get()
local function curbDistance(x: number, a: number): number
	local best = math.huge
	for _, road in plan.roads do
		if road.kind == "street" or road.kind == "city" then
			local line = road.line
			for i = 2, #line do
				local p, q = line[i - 1], line[i]
				local dx, da = q[1] - p[1], q[2] - p[2]
				local len2 = dx * dx + da * da
				if len2 > 0 then
					local t = math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / len2, 0, 1)
					best = math.min(best, math.sqrt((x - p[1] - dx * t) ^ 2 + (a - p[2] - da * t) ^ 2))
				end
			end
		end
	end
	return best
end
-- Inside any block (buildings) or on any other road?
local function inBlock(x: number, a: number): boolean
	for _, b in plan.blocks do
		if x > b.x0 and x < b.x1 and a > b.a0 and a < b.a1 then
			return true
		end
	end
	return false
end

local boards = Jobs.BoardSites(plan)
if #boards < cfg.Boards then
	fail(`only {#boards} boards, want {cfg.Boards}`)
end
local east = 0
for i, b in boards do
	if b.x > 6000 then
		east += 1
	end
	if not string.find(b.area, "Hoods") and not string.find(b.area, "Ghetto") then
		fail(`board {i} in {b.area}, not a hood`)
	end
	local d = curbDistance(b.x, b.a)
	if d < 29 or d > 39 then
		fail(`board {i} {d} studs from the street centre, want the sidewalk (28..40)`)
	end
	if inBlock(b.x, b.a) then
		fail(`board {i} inside a block`)
	end
	for j = 1, i - 1 do
		local o = boards[j]
		if math.sqrt((o.x - b.x) ^ 2 + (o.a - b.a) ^ 2) < cfg.BoardSpacing then
			fail(`boards {j} and {i} too close`)
		end
	end
end
if east == 0 or east == #boards then
	fail(`boards in one hood only ({east} of {#boards} east)`)
end

local graph = MapRoute.Build(plan.roads, plan.junctions)
local function find(fx: number, fa: number, tx: number, ta: number)
	return MapRoute.Find(graph, fx, fa, tx, ta)
end
local minPay, maxPay = math.huge, 0
for i, b in boards do
	local roll = Jobs.Rng(i * 7919)
	local offers = Jobs.Offers(plan, find, b.x, b.a, b.area, roll)
	if #offers < 2 then
		fail(`board {i} ({b.area}) has {#offers} offers, want 2-3`)
	end
	local seen: { [string]: boolean } = {}
	local line = {}
	for _, o in offers do
		if seen[o.area] then
			fail(`board {i} offers {o.area} twice`)
		end
		seen[o.area] = true
		if o.area == b.area then
			fail(`board {i} offers its own area`)
		end
		local d = curbDistance(o.x, o.a)
		if d > 20 then
			fail(`van for {o.area} {d} studs from a street`)
		end
		if inBlock(o.x, o.a) then
			fail(`van for {o.area} inside a block`)
		end
		if o.straight < cfg.MinDistance - 200 then
			fail(`delivery to {o.area} only {o.straight} studs away`)
		end
		if o.length < o.straight - 1 then
			fail(`route to {o.area} shorter than the straight line`)
		end
		if o.time < o.length / 100 then
			fail(`time for {o.area} too short`)
		end
		minPay, maxPay = math.min(minPay, o.pay), math.max(maxPay, o.pay)
		table.insert(line, `{o.area} {math.floor(o.length)}st ${o.pay} {o.xp}xp {o.time}s`)
	end
	print(`board {i} {b.area} ({math.floor(b.x)}, {math.floor(b.a)}): {table.concat(line, " | ")}`)
end
print(`pay range ${minPay}..${maxPay}`)

if failures > 0 then
	print(`Jobs.spec: {failures} failure(s)`)
	error("Jobs.spec failed")
end
print("Jobs.spec: all passed")
