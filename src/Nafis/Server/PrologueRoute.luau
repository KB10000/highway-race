--!strict
-- The road the prologue is driven on: the real one. Beltway (straight A northbound, through the
-- tunnel, round curve 1), up the exit at the curve's top, the long freeway straight at the city, a
-- slide across the ring road and down the avenue to the plaza. Worked out from Shared/Highway and
-- Abdur's MapPlan (read only), its heights felt out on the built map, once, on first use.
-- Get() -> { points = { Vector3 } every STEP studs, marks = { name = studs along } }
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Highway = require(ReplicatedStorage.Shared.Highway)
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan")) :: any

local Route = {}
local STEP = 8
Route.Start = 11390 -- along: puts the film's tunnel shots in the real tunnel (16900..18100)
local CENTRE_X, CITY_A = MapPlan.Centre.x, MapPlan.Centre.a
local AVENUE_X = MapPlan.CityAvenuesE[1]
local EXIT = Highway.StraightLength + math.pi * Highway.CurveRadius / 2 -- the top of curve 1

local cached: any = nil

local function build(): any
	local raw: { Vector3 } = {}
	local marksAt: { [string]: number } = {} -- index into raw
	local function add(p: Vector3)
		table.insert(raw, Vector3.new(p.X, 0, p.Z))
	end
	local function plan(x: number, a: number)
		add(Highway.Origin + Highway.GetRight() * x + Highway.Direction * a)
	end
	-- The exit ramp's own line (tools/roblox/BuildInterchanges: a lead along the lane, then a
	-- 445-stud right turn whose heading eases through 90 degrees, ending 13 short of the bridge).
	-- 2026-12-26 (Abdur's OK): the ramps now slide out from lateral 12 to 58.5 over 460 studs.
	local turn, ta, tl = {}, 0, 0
	for i = 0, 444 do
		local u = (i + 0.5) / 445
		local th = math.pi / 2 * u * u * (3 - 2 * u)
		ta += math.cos(th)
		tl += math.sin(th)
		if i % 8 == 7 then
			table.insert(turn, { ta, tl })
		end
	end
	local lead, turnFrom = 58.5, EXIT - 13 - ta
	for a = Route.Start, EXIT - 1350, STEP do
		add(Highway.Point(a, 0))
	end
	marksAt.exit = #raw
	for a = EXIT - 1350 + STEP, turnFrom, STEP do
		local j = math.clamp((a - (EXIT - 1350)) / 350, 0, 1) -- into the right-hand lane
		local k = math.clamp((a - (EXIT - 1000)) / 460, 0, 1) -- and out with the ramp
		add(Highway.Point(a, 12 * j * j * (3 - 2 * j) + (lead - 12) * k * k * (3 - 2 * k)))
	end
	marksAt.turn = #raw
	for _, q in turn do
		add(Highway.Point(turnFrom + q[1], lead + q[2]))
	end
	local apexA = Highway.StraightLength + Highway.CurveRadius
	local side = 13 * (1 - 328 / Highway.CurveRadius) -- those 13 along the curve, this far inside it
	for d = 336, 480, STEP do
		plan(CENTRE_X - side * (1 - (d - 336) / 144), apexA - d)
	end
	for a = apexA - 488, apexA - 1000, -STEP do
		plan(CENTRE_X, a)
	end
	marksAt.down = #raw
	-- The freeway, straight at the city, to the ring road round downtown.
	local ringA = CITY_A + MapPlan.Inner.along
	for a = apexA - 1008, ringA + 440, -STEP do
		plan(CENTRE_X, a)
	end
	marksAt.drift = #raw
	for a = ringA + 432, ringA + 36, -STEP do
		plan(CENTRE_X, a)
	end
	marksAt.corner1 = #raw
	-- Left along the ring, right down the avenue.
	local r = 34
	for k = 1, 7 do
		local t = k / 7 * math.pi / 2
		plan(CENTRE_X + r * (1 - math.cos(t)), ringA + 36 - r * math.sin(t))
	end
	for x = CENTRE_X + r + STEP, AVENUE_X - r, STEP do
		plan(x, ringA + 36 - r)
	end
	marksAt.corner2 = #raw
	for k = 1, 7 do
		local t = k / 7 * math.pi / 2
		plan(AVENUE_X - r + r * math.sin(t), ringA + 2 - r * (1 - math.cos(t)))
	end
	for a = ringA + 2 - r - STEP, CITY_A - 200, -STEP do
		plan(AVENUE_X, a)
	end

	-- Even spacing.
	local points: { Vector3 }, marks: { [string]: number } = { raw[1] }, {}
	local walked, nextAt = 0, STEP
	local names: { [number]: string } = {}
	for name, i in marksAt do
		names[i] = name
	end
	for i = 2, #raw do
		local a, b = raw[i - 1], raw[i]
		local d = (b - a).Magnitude
		while nextAt <= walked + d and d > 0 do
			table.insert(points, a:Lerp(b, (nextAt - walked) / d))
			nextAt += STEP
		end
		walked += d
		if names[i] then
			marks[names[i]] = walked
		end
	end
	marks.avenue = marks.corner2 + 130
	marks.plaza = walked - 200 - 40 -- the cross street at the plaza
	marks.finish = walked

	-- Feel out the surface, following it from the piece before so bridges overhead don't count.
	local map = {}
	for _, root in { workspace:FindFirstChild("Nafis"), workspace:FindFirstChild("Abdur") } do
		if root then
			for _, name in { "Map", "Interchanges", "City", "Streets", "StreetNet", "Roads" } do
				local f = root:FindFirstChild(name)
				if f then
					table.insert(map, f)
				end
			end
			if root.Name == "Abdur" then
				table.insert(map, root)
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, map
	local y, missed = Highway.Origin.Y, 0
	local heights = table.create(#points, y)
	for i, p in points do
		local hit = workspace:Raycast(Vector3.new(p.X, y + 5, p.Z), Vector3.new(0, -16, 0), params)
		if hit then
			y = hit.Position.Y
		else
			missed += 1
		end
		heights[i] = y
		if i % 400 == 0 then
			task.wait()
		end
	end
	for i, p in points do
		local sum, n = 0, 0
		for k = math.max(i - 2, 1), math.min(i + 2, #points) do
			sum += heights[k]
			n += 1
		end
		points[i] = Vector3.new(p.X, sum / n, p.Z)
	end
	if missed > #points * 0.03 then
		warn(`[Prologue] no road under {missed} of {#points} points of the route`)
	end
	return { points = points, step = STEP, marks = marks }
end

function Route.Get(): any
	if not cached then
		cached = build()
	end
	return cached
end

return Route
