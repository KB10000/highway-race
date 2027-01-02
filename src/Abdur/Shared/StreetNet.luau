--!strict
-- Lanes and sidewalks for the whole map (Abdur 2026-12-22: "why is there no npc or car activity
-- other than the city vicinity ... have it spread out all over the map").
-- Shared/Roads only knows the old downtown grid. This adds every other street, farm lane and
-- freeway of Shared/MapPlan, joined to the downtown lanes at the edge of the grid:
--   Nafis/Server/CityTraffic drives on it (same calls as Shared/Roads, which it falls back to),
--   Abdur/Client/CityLife walks its sidewalks.
-- Turning lanes are made the first time a car asks for them, so the graph stays small.
-- Signals: the city's junctions use their own groups (SignalBoard); the other streets' cycle is
-- worked out from the server clock, exactly as Server/StreetSignals lights the lamps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPlan = require(script.Parent.MapPlan)
local MapRoute = require(script.Parent.MapRoute)
local JunctionShape = require(script.Parent.JunctionShape)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Roads = require(Shared:WaitForChild("Roads"))
local SignalBoard = require(Shared:WaitForChild("SignalBoard"))

local StreetNet = {}

local ROAD_Y = 0.5
local WALK_Y = 1.1
local WALK_OFF = 34 -- walking line: between the lamp posts (30) and the trees (37)
local CELL = 64
-- lane centres from the road's centre line (driver's right), inner lane first
local OFFSETS: { [string]: { number } } = { street = { 7, 20.5 }, freeway = { 8, 21 }, lane = { 6 } }
local MPH: { [string]: number } = { street = 35, freeway = 55, lane = 30 }
local HALF: { [string]: number } = { street = 28, city = 28, freeway = 30, lane = 12, apron = 30 }

-- Same timing as Server/StreetSignals.
local GREEN_A, GREEN_X, YELLOW, ALL_RED = 22, 16, 3, 1.5
local X_START = GREEN_A + YELLOW + ALL_RED
local CYCLE = X_START + GREEN_X + YELLOW + ALL_RED

export type Lane = Roads.Lane
type Pt = { number }
type Node = {
	x: number,
	a: number,
	city: string?, -- the city junction's id ("E3_14")
	axis: Pt?, -- first road's direction: the "A" signal group (nil: no signals)
	offset: number,
	arms: { { seg: number, fin: number } },
	leave: { any },
}
type Seg = {
	kind: string,
	road: number,
	line: { Pt }, -- centre line, junction to junction (not trimmed)
	cum: { number },
	length: number,
	nodes: { Node },
	trim: { number }, -- lanes stop this far short of each end
	walk: { number }, -- sidewalks likewise
	painted: { boolean }, -- a crosswalk is painted over this end (Shared/JunctionShape)
}
export type Corner = {
	side: string,
	k: number, -- road piece
	j: number, -- its end (1 | 2)
	sx: number, -- which side of the road (1 = right of the piece's direction)
	sy: number,
	cross: boolean?, -- reached over the crosswalk of piece k at end j
}

local segs: { Seg } = {}
local cityNodes: { [string]: Node } = {}
local graphReady = false
local lanesReady = false

local function norm(dx: number, da: number): (number, number, number)
	local len = math.max(math.sqrt(dx * dx + da * da), 1e-6)
	return dx / len, da / len, len
end

-- Point and direction at distance d along a polyline.
local function at(line: { Pt }, cum: { number }, d: number): (number, number, number, number)
	local k = 1
	while k < #line - 1 and cum[k + 1] < d do
		k += 1
	end
	local p, q = line[k], line[k + 1]
	local ux, ua, len = norm(q[1] - p[1], q[2] - p[2])
	local t = math.clamp(d - cum[k], 0, len)
	return p[1] + ux * t, p[2] + ua * t, ux, ua
end

local function cumulative(line: { Pt }): { number }
	local cum = { 0 }
	for k = 2, #line do
		cum[k] = cum[k - 1] + math.sqrt((line[k][1] - line[k - 1][1]) ^ 2 + (line[k][2] - line[k - 1][2]) ^ 2)
	end
	return cum
end

-- The city junction at a plan point, if one stands within 75 studs.
local function cityJunction(x: number, a: number): (string?, number, number)
	local j = math.round((a - MapPlan.CityA0) / MapPlan.CityStep)
	if j < 0 or j >= MapPlan.CityStreets then
		return nil, 0, 0
	end
	local ja = MapPlan.CityA0 + j * MapPlan.CityStep
	for side, xs in { E = MapPlan.CityAvenuesE, W = MapPlan.CityAvenuesW } do
		for k, cx in xs do
			if (cx - x) ^ 2 + (ja - a) ^ 2 < 75 * 75 then
				return `{side}{k - 1}_{j}`, cx, ja
			end
		end
	end
	return nil, 0, 0
end

local endGrid: { [number]: { Corner } } = {}
local END_CELL = 200
local function endKey(x: number, a: number): number
	return (math.floor(x / END_CELL) + 500) * 4096 + math.floor(a / END_CELL) + 500
end

-- Is this point on a carriageway (street, farm lane, freeway, ramp)? (Abdur 2026-12-24: people
-- stay on the sidewalks and crosswalks, "never on highway or roads".)
local ASPHALT: { [string]: number } =
	{ street = 27.5, city = 27.5, freeway = 30, lane = 12, ramp = 15, bridge = 28, apron = 28, beltway = 85 }
local ROAD_CELL = 200
local roadGrid: { [number]: { { half: number, p: Pt, q: Pt } } }? = nil
local function roadKey(x: number, a: number): number
	return math.floor(x / ROAD_CELL) * 100003 + math.floor(a / ROAD_CELL)
end
local function buildRoadGrid(): { [number]: { { half: number, p: Pt, q: Pt } } }
	local new: { [number]: { { half: number, p: Pt, q: Pt } } } = {}
	for _, road in MapPlan.Get().roads do
		local half = ASPHALT[road.kind]
		if not half then
			continue
		end
		for i = 1, #road.line - 1 do
			local p, q = road.line[i], road.line[i + 1]
			local entry = { half = half, p = p, q = q }
			local steps = math.max(1, math.ceil(math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2) / 100))
			local seen: { [number]: boolean } = {}
			for s = 0, steps do
				local x, a = p[1] + (q[1] - p[1]) * s / steps, p[2] + (q[2] - p[2]) * s / steps
				for ix = -1, 1 do
					for ia = -1, 1 do
						local key = roadKey(x + ix * ROAD_CELL, a + ia * ROAD_CELL)
						if not seen[key] then
							seen[key] = true
							new[key] = new[key] or {}
							table.insert(new[key], entry)
						end
					end
				end
			end
		end
	end
	return new
end

function StreetNet.OnRoad(position: Vector3): boolean
	local roads = roadGrid or buildRoadGrid()
	roadGrid = roads
	local x, a = position.X, -position.Z
	for _, s in roads[roadKey(x, a)] or {} do
		local px, pa = s.p[1], s.p[2]
		local dx, da = s.q[1] - px, s.q[2] - pa
		local len2 = dx * dx + da * da
		local t = if len2 > 0 then math.clamp(((x - px) * dx + (a - pa) * da) / len2, 0, 1) else 0
		if (px + dx * t - x) ^ 2 + (pa + da * t - a) ^ 2 < s.half * s.half then
			return true
		end
	end
	return false
end

-- Can someone walk straight from one point to the other without stepping on a road?
function StreetNet.ClearWalk(from: Vector3, to: Vector3): boolean
	local steps = math.max(1, math.ceil((to - from).Magnitude / 6))
	for s = 0, steps do
		if StreetNet.OnRoad(from:Lerp(to, s / steps)) then
			return false
		end
	end
	return true
end

-- The graph: pieces of road between junctions. Cheap, no lanes yet.
local function buildGraph()
	if graphReady then
		return
	end
	graphReady = true
	local plan = MapPlan.Get()
	local roads = plan.roads
	local route = MapRoute.Build(roads :: any, plan.junctions :: any)
	local nodes: { [number]: Node } = {}
	for i, j in plan.junctions do
		local hasCity, hasStreet = false, false
		for _, r in j.roads do
			hasCity = hasCity or roads[r].kind == "city"
			hasStreet = hasStreet or roads[r].kind == "street"
		end
		local id, cx, ca = nil, 0, 0
		if hasCity then
			id, cx, ca = cityJunction(j.x, j.a)
		end
		if id then
			local node = cityNodes[id]
			if not node then
				node = { x = cx, a = ca, city = id, axis = { 0, 1 }, offset = 0, arms = {}, leave = {} }
				cityNodes[id] = node
			end
			nodes[i] = node
		else
			nodes[i] = {
				x = j.x,
				a = j.a,
				axis = if hasStreet and not hasCity then MapPlan.DirAt(roads[j.roads[1]], j.x, j.a) else nil,
				offset = (j.x * 0.0097 + j.a * 0.0071) % CYCLE,
				arms = {},
				leave = {},
			}
		end
	end
	local function flyover(x: number, a: number): boolean
		for _, z in plan.interchanges do
			if (z[1] - x) ^ 2 + (z[2] - a) ^ 2 < 120 * 120 then
				return true
			end
		end
		return false
	end
	for ri, road in roads do
		if not OFFSETS[road.kind] then
			continue
		end
		-- (a freeway passes over or under another at an interchange: no junction there)
		local stops: { { s: number, node: Node?, j: any, i: number } } = {}
		local line, cum = route.lines[ri], route.cum[ri]
		for _, st in route.stations[ri] do
			if road.kind == "freeway" and flyover(route.nodes[st.node][1], route.nodes[st.node][2]) then
				continue
			end
			table.insert(stops, { s = st.s, node = nodes[st.node], j = plan.junctions[st.node], i = st.node })
		end
		local total = cum[#cum]
		if road.closed and #stops > 1 then
			table.insert(stops, { s = stops[1].s + total, node = stops[1].node, j = stops[1].j, i = stops[1].i })
		end
		for k = 2, #stops do
			local p, q = stops[k - 1], stops[k]
			if not p.node or not q.node or p.node == q.node then
				continue
			end
			local mx, ma = at(line, cum, ((p.s + q.s) / 2) % math.max(total, 1))
			local skipped = false
			for _, s in road.skip or {} do
				local v = if math.abs(line[2][1] - line[1][1]) > math.abs(line[2][2] - line[1][2]) then mx else ma
				if v >= s[1] - 1 and v <= s[2] + 1 then
					skipped = true -- the city's own street
				end
			end
			if skipped then
				continue
			end
			-- cut the centre line out of the road
			local pts: { Pt } = {}
			local function push(d: number)
				local x, a = at(line, cum, if d > total then d - total else d)
				table.insert(pts, { x, a })
			end
			push(p.s)
			for _, lap in if road.closed then { 0, total } else { 0 } do
				for i = 2, #line - 1 do
					local c = cum[i] + lap
					if c > p.s + 2 and c < q.s - 2 then
						push(c)
					end
				end
				if lap == 0 and road.closed and total > p.s + 2 and total < q.s - 2 then
					push(total)
				end
			end
			push(q.s)
			local c2 = cumulative(pts)
			local seg: Seg = {
				kind = road.kind,
				road = ri,
				line = pts,
				cum = c2,
				length = c2[#c2],
				nodes = { p.node :: Node, q.node :: Node },
				trim = { 0, 0 },
				walk = { 0, 0 },
				painted = { false, false },
			}
			for e, stop in { p, q } do
				local node = stop.node :: Node
				local ep = pts[if e == 1 then 1 else #pts]
				local off = math.sqrt((ep[1] - node.x) ^ 2 + (ep[2] - node.a) ^ 2)
				local lanes, walk = if node.city then 42 else 16, if node.city then 34 else 16
				for _, o in stop.j.roads do
					local kind = roads[o].kind
					if o ~= ri and HALF[kind] then
						local sn = MapPlan.SinAt(road, roads[o], node.x, node.a)
						if sn > 0.06 then
							sn = math.max(sn, 0.5)
							lanes = math.max(lanes, (HALF[kind] + 14) / sn)
							walk = math.max(walk, (HALF[kind] + (if kind == "freeway" then 12 else 6)) / sn)
						end
					end
				end
				if node.city then
					walk = 32 -- the middle of downtown's stripes (Server/MapRebuild)
				end
				seg.trim[e] = math.clamp(lanes - off, 0, seg.length * 0.42)
				-- (below 0: the street stops short of downtown's stripes, walk on past its end)
				seg.walk[e] = math.clamp(walk - off, if node.city then -20 else 0, seg.length * 0.42)
				-- as built: cars wait behind the stop line, people cross on the stripes
				local arm = JunctionShape.Arm(plan, stop.i, ri, if e == 1 then 1 else -1)
				seg.painted[e] = node.city ~= nil or (arm ~= nil and arm.z ~= nil)
				if arm and not node.city then
					if arm.stop then
						-- (Server/CityTraffic halts a car's nose some 13 short of its lane's end)
						seg.trim[e] = math.min((arm.stop :: number) - 9, seg.length * 0.45)
					end
					if arm.z then
						seg.walk[e] = math.min(arm.z :: number, seg.length * 0.45)
					elseif arm.sides[1] and not arm.bend then
						seg.walk[e] = math.min(math.max(arm.sides[1].f, arm.sides[-1].f, 34) + 2, seg.length * 0.45)
					end
				end
			end
			table.insert(segs, seg)
			for e = 1, 2 do
				table.insert(seg.nodes[e].arms, { seg = #segs, fin = e })
			end
		end
	end
	-- signals need three ways out (as Server/StreetSignals); the city's own always have them
	for _, seg in segs do
		for _, node in seg.nodes do
			if not node.city and #node.arms < 3 then
				node.axis = nil
			end
		end
	end
	for i, seg in segs do
		if seg.kind == "street" then
			for e = 1, 2 do
				for _, s in { -1, 1 } do
					local c: Corner = { side = "N", k = i, j = e, sx = s, sy = 0 }
					local p = StreetNet.CornerPosition(c)
					if StreetNet.OnRoad(p) then
						continue -- (freeway joins, sharp corners)
					end
					local key = endKey(p.X, -p.Z)
					endGrid[key] = endGrid[key] or {}
					table.insert(endGrid[key], c)
				end
			end
		end
	end
end

-------------------------------------------------------------------------------------------------
-- signals

-- Seconds since this axis last turned green, and how long its green lasts.
local function phase(node: Node, dx: number, da: number): (number, number)
	local axis = node.axis :: Pt
	local t = (workspace:GetServerTimeNow() + node.offset) % CYCLE
	if math.abs(axis[1] * dx + axis[2] * da) > 0.7 then
		return t, GREEN_A
	end
	return (t - X_START) % CYCLE, GREEN_X
end

local function green(node: Node, dx: number, da: number): boolean
	if node.city then
		local state = SignalBoard.Get(`{node.city}_{if math.abs(da) > 0.7 then "A" else "X"}`)
		return state == nil or state == "Green"
	elseif not node.axis then
		return true
	end
	local t, long = phase(node, dx, da)
	return t < long
end

-------------------------------------------------------------------------------------------------
-- lanes (server)

local lanes: { [string]: any } = {}
local laneCount = 0
local grid: { [number]: { { lane: any, index: number } } } = {}
local cityLanes: { [string]: any } = {}
local nexts: { [string]: { any } } = {}
local function cellKey(cx: number, cz: number): number
	return cx * 1000003 + cz
end

local function newLane(id: string, points: { Vector3 }, mph: number): any
	local cum = { 0 }
	for i = 2, #points do
		cum[i] = cum[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	local lane = {
		id = id,
		kind = "Street",
		points = points,
		cumulative = cum,
		length = cum[#cum],
		width = 12,
		speedMph = mph,
		nextIds = {},
		branches = {},
		net = true,
	}
	lanes[id] = lane
	return lane
end

local function indexLane(lane: any)
	for i = 1, #lane.points - 1 do
		local a, b = lane.points[i], lane.points[i + 1]
		local last = nil
		local n = math.max(1, math.ceil((b - a).Magnitude / 32))
		for s = 0, n do
			local p = a:Lerp(b, s / n)
			local key = cellKey(math.floor(p.X / CELL), math.floor(p.Z / CELL))
			if key ~= last then
				last = key
				grid[key] = grid[key] or {}
				table.insert(grid[key], { lane = lane, index = i })
			end
		end
	end
end

-- Surface height of a freeway's centre line (flyovers): its own road parts only.
local function heightsFor(): (any, number, number) -> number
	local byName: { [string]: { Instance } } = {}
	local nafis = workspace:FindFirstChild("Nafis")
	local folder = nafis and nafis:FindFirstChild("Interchanges")
	if folder then
		for _, d in folder:GetChildren() do
			byName[d.Name] = byName[d.Name] or {}
			table.insert(byName[d.Name], d)
		end
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	local current: string? = nil
	return function(road: any, x: number, a: number): number
		if not byName[road.name] then
			return ROAD_Y
		end
		if current ~= road.name then
			current = road.name
			rp.FilterDescendantsInstances = byName[road.name]
		end
		local from = Vector3.new(x, 120, -a)
		for _ = 1, 4 do
			local hit = workspace:Raycast(from, Vector3.new(0, -140, 0), rp)
			if not hit then
				break
			end
			if hit.Instance.Name == "Road" then
				return hit.Position.Y
			end
			from = hit.Position - Vector3.new(0, 0.1, 0)
		end
		return ROAD_Y
	end
end

-- Builds the lanes (server, once the map is up). Yields now and then.
function StreetNet.Init()
	if lanesReady then
		return
	end
	lanesReady = true
	buildGraph()
	Roads.Init()
	local plan = MapPlan.Get()
	local height = heightsFor()
	for i, seg in segs do
		local road = plan.roads[seg.road]
		local fine = false
		if seg.kind == "freeway" then
			for _, z in plan.interchanges do
				for k = 1, #seg.line - 1 do
					if MapPlan.SegDist(z, seg.line[k], seg.line[k + 1]) < 1500 then
						fine = true
						break
					end
				end
			end
		end
		-- stations along the piece: its own corners, closer together where it may climb
		local ds = { seg.trim[1] }
		local last = seg.length - seg.trim[2]
		for k = 2, #seg.line - 1 do
			if seg.cum[k] > ds[1] + 4 and seg.cum[k] < last - 4 then
				table.insert(ds, seg.cum[k])
			end
		end
		table.insert(ds, last)
		if fine then
			local more = { ds[1] }
			for k = 2, #ds do
				local n = math.max(1, math.ceil((ds[k] - ds[k - 1]) / 30))
				for s = 1, n do
					table.insert(more, ds[k - 1] + (ds[k] - ds[k - 1]) * s / n)
				end
			end
			ds = more
		end
		local mids = {}
		for _, d in ds do
			local x, a, ux, ua = at(seg.line, seg.cum, d)
			table.insert(mids, { x, a, ux, ua, if fine then height(road, x, a) else ROAD_Y })
		end
		for way = 1, 2 do
			local offsets = OFFSETS[seg.kind]
			local dir = if way == 1 then 1 else -1
			local from, to = seg.nodes[way], seg.nodes[3 - way]
			for index, off in offsets do
				local points = {}
				for m = 1, #mids do
					local mid = mids[if way == 1 then m else #mids + 1 - m]
					-- the driver's right of (ux, ua) is (ua, -ux)
					local rx, ra = mid[4] * dir, -mid[3] * dir
					table.insert(points, Vector3.new(mid[1] + rx * off, mid[5], -(mid[2] + ra * off)))
				end
				local lane = newLane(`N{i}_{way}_{index}`, points, MPH[seg.kind])
				lane.node = to
				lane.index, lane.count = index, #offsets
				lane.freeway, lane.road = seg.kind == "freeway", seg.road
				local n = #points
				local e, s = points[n] - points[n - 1], points[2] - points[1]
				lane.outX, lane.outA = norm(e.X, -e.Z)
				lane.inX, lane.inA = norm(s.X, -s.Z)
				table.insert(from.leave, lane)
				indexLane(lane)
				laneCount += 1
			end
		end
		if i % 60 == 0 then
			task.wait()
		end
	end
	-- the downtown lanes, at every junction this net reaches
	for _, lane in Roads.AllLanes() do
		local head = string.sub(lane.id, 1, 3)
		if head == "AV_" or head == "ST_" then
			local index = tonumber(string.match(lane.id, "_(%d+)$")) or 1
			local count = if string.match(lane.id, "^AV_%a0_") then 4 else 2
			local s, e = lane.points[1], lane.points[#lane.points]
			local ux, ua = norm(e.X - s.X, -(e.Z - s.Z))
			local info = { lane = lane, index = index, count = count, inX = ux, inA = ua, outX = ux, outA = ua }
			local to = cityJunction(e.X + ux * 40, -e.Z + ua * 40)
			local from = cityJunction(s.X - ux * 40, -s.Z - ua * 40)
			if to and cityNodes[to] then
				cityLanes[lane.id] = { node = cityNodes[to], info = info }
			end
			if from and cityNodes[from] then
				table.insert(cityNodes[from].leave, info)
			end
		end
	end
	table.clear(nexts)
end

-- A turning (or straight-on) lane from the end of `from` to the start of `to`.
local function connector(from: any, to: any, fx: number, fa: number): any
	local a: Vector3, b: Vector3 = from.points[#from.points], to.points[1]
	local id = `C_{from.id}>{to.id}`
	local dir = Vector3.new(fx, 0, -fa)
	local flat = (b - a) * Vector3.new(1, 0, 1)
	local points
	local along = flat:Dot(dir)
	local side = (flat - dir * along).Magnitude
	if side < 3 then
		points = { a, b }
	else
		local c = a + dir * math.max(along, 12)
		points = {}
		for s = 0, 6 do
			local t = s / 6
			table.insert(points, a:Lerp(c, t):Lerp(c:Lerp(b, t), t))
		end
	end
	local lane = newLane(id, points, math.max(to.speedMph * 0.55, 16))
	nexts[id] = { to }
	return lane
end

-- Does a turning lane run through a barrier, a sound wall or a lamp post?
local solid: RaycastParams? = nil
local function throughWall(points: { Vector3 }): boolean
	if not solid then
		local list = {}
		for _, path in { "Nafis.Interchanges", "Nafis.City.Props", "Abdur.SoundWalls", "Abdur.Streets" } do
			local node: Instance? = workspace
			for _, name in string.split(path, ".") do
				node = node and node:FindFirstChild(name)
			end
			if node then
				table.insert(list, node)
			end
		end
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Include
		p.RespectCanCollide = true
		p.FilterDescendantsInstances = list
		solid = p
	end
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		for _, height in { 1.8, 4.6 } do
			local up = Vector3.yAxis * height
			local hit = if height < 2
				then workspace:Raycast(a + up, b - a, solid)
				else workspace:Spherecast(a + up, 2.9, b - a, solid)
			if hit and math.abs(hit.Normal.Y) < 0.5 then
				return true
			end
		end
	end
	return false
end

function StreetNet.GetNextLanes(lane: any): { any }
	local known = nexts[lane.id]
	if known then
		return known
	end
	local list: { any } = {}
	local node, info
	if lane.net then
		node, info = lane.node, lane
	else
		list = table.clone(Roads.GetNextLanes(lane))
		local city = cityLanes[lane.id]
		if city then
			node, info = city.node, city.info
		end
	end
	if node then
		-- Freeways are left and joined on the right only: a left turn cuts across the oncoming side
		-- (Abdur 2027-01-01: cars "coming out of nowhere or driving in the wrong lane").
		local straight, turns, across = {}, {}, {}
		local function add(target: any)
			local turn = connector(lane, target, info.outX, info.outA)
			if not throughWall(turn.points) then
				table.insert(list, turn)
			end
		end
		for _, out in node.leave do
			local target = out.lane or out
			if out.lane and not lane.net then
				continue -- city to city: Shared/Roads has it
			end
			local dot = info.outX * out.inX + info.outA * out.inA
			local cross = info.outX * out.inA - info.outA * out.inX -- + = turning left
			if dot < -0.75 or target == lane then
				continue -- no U-turns
			end
			if dot > 0.75 then
				if out.index == math.min(info.index, out.count) then
					table.insert(straight, target)
				end
			elseif cross > 0 then
				if out.index == 1 then
					-- (a sharp bend of the freeway itself is no turn)
					local cuts = (lane.freeway or target.freeway) and lane.road ~= target.road
					table.insert(if cuts then across else turns, { lane = target, from = 1 })
				end
			elseif out.index == out.count then
				table.insert(turns, { lane = target, from = info.count })
			end
		end
		for _, target in straight do
			add(target)
		end
		if #list == 0 and #turns == 0 then
			turns = across -- no other way on
		end
		-- turns leave from the outside lanes, unless there is no straight on
		local onlyTurns = #list == 0
		for _, t in turns do
			if info.index == t.from or onlyTurns then
				add(t.lane)
			end
		end
		if #list == 0 and lane.net and not lane.freeway then
			-- the end of the road: turn round (on a freeway Server/CityTraffic fades the car out)
			for _, out in node.leave do
				if out.net and out.index == 1 then
					table.insert(list, connector(lane, out, info.outX, info.outA))
				end
			end
		end
	end
	nexts[lane.id] = list
	return list
end

function StreetNet.GetLane(id: string): any
	return lanes[id] or Roads.GetLane(id)
end
StreetNet.GetPointAt = Roads.GetPointAt

function StreetNet.IsGreen(lane: any): boolean
	if not lane.net then
		return Roads.IsGreen(lane)
	end
	return lane.node == nil or green(lane.node, lane.outX, lane.outA)
end

-- As Roads.FindNearestLane, over both graphs (turning lanes of this one are left out).
function StreetNet.FindNearestLane(position: Vector3, maxDistance: number?): (any, number, number)
	local limit = maxDistance or 40
	local best: any, bestD, bestLat = Roads.FindNearestLane(position, limit)
	local bestDist = if best then math.abs(bestLat) else math.huge
	local cx, cz = math.floor(position.X / CELL), math.floor(position.Z / CELL)
	local flat = Vector3.new(position.X, 0, position.Z)
	for ix = -1, 1 do
		for iz = -1, 1 do
			for _, entry in grid[cellKey(cx + ix, cz + iz)] or {} do
				local lane = entry.lane
				local a, b = lane.points[entry.index], lane.points[entry.index + 1]
				local seg = (b - a) * Vector3.new(1, 0, 1)
				local len = seg.Magnitude
				if len < 0.01 or math.abs(position.Y - a.Y) > 14 then
					continue
				end
				local dir = seg / len
				local a0 = Vector3.new(a.X, 0, a.Z)
				local t = math.clamp((flat - a0):Dot(dir), 0, len)
				local offset = flat - (a0 + dir * t)
				local dist = offset.Magnitude
				if dist < bestDist and dist <= limit then
					best, bestDist = lane, dist
					bestD, bestLat = lane.cumulative[entry.index] + t, offset:Dot(dir:Cross(Vector3.yAxis))
				end
			end
		end
	end
	return best, bestD, bestLat
end

-- How many cars / people a place should have, 0..1 (no cars on the beltway: it has its own).
local CARS: { [string]: number } =
	{ Downtown = 1, Industrial = 0.9, Hood = 0.9, Ghetto = 0.8, Suburb = 0.8, Rural = 0.5 }
local PEOPLE: { [string]: number } =
	{ Downtown = 1, Industrial = 0.5, Hood = 0.85, Ghetto = 0.8, Suburb = 0.65, Rural = 0.3 }
function StreetNet.CarShare(position: Vector3): number
	local x, a = position.X, -position.Z
	if MapPlan.BeltDepth(x, a) < 250 then
		return 0
	end
	return CARS[MapPlan.ZoneAt(x, a) or ""] or 0
end
function StreetNet.PeopleShare(position: Vector3): number
	return PEOPLE[MapPlan.ZoneAt(position.X, -position.Z) or ""] or 0
end

function StreetNet.Stats(): string
	return `{#segs} road pieces, {laneCount} lanes`
end

-------------------------------------------------------------------------------------------------
-- sidewalks (client)

function StreetNet.CornerPosition(c: Corner): Vector3
	local seg = segs[c.k]
	local d = if c.j == 1 then seg.walk[1] else seg.length - seg.walk[2]
	local on = math.clamp(d, 0, seg.length)
	local x, a, ux, ua = at(seg.line, seg.cum, on)
	x, a = x + ux * (d - on), a + ua * (d - on)
	return Vector3.new(x + ua * WALK_OFF * c.sx, WALK_Y, -(a - ux * WALK_OFF * c.sx))
end

-- The nearest sidewalk corner to a world position (nil: no street with sidewalks near).
function StreetNet.NearestCorner(position: Vector3): Corner?
	buildGraph()
	if position.Y > 120 or position.Y < -20 then
		return nil
	end
	local best: Corner?, bestDist = nil, 330
	for ix = -2, 2 do
		for ia = -2, 2 do
			for _, c in endGrid[endKey(position.X + ix * END_CELL, -position.Z + ia * END_CELL)] or {} do
				local dist = ((StreetNet.CornerPosition(c) - position) * Vector3.new(1, 0, 1)).Magnitude
				if dist < bestDist then
					best, bestDist = c, dist
				end
			end
		end
	end
	return best
end

-- Where a walker can go from a corner: along the street, round the corner onto the next one, or
-- over a crosswalk (`cross`). Never over asphalt, except on a painted crosswalk.
local ways: { [string]: { Corner } } = {}
-- Round a corner onto the next street: right beside, or a little further over paving (slanted ones).
local function turns(here: Vector3, there: Vector3): boolean
	local gap = (there - here).Magnitude
	return gap < 16 or gap < 45 and StreetNet.ClearWalk(here, there)
end
function StreetNet.Neighbours(c: Corner): { Corner }
	local key = `{c.k}_{c.j}_{c.sx}`
	local known = ways[key]
	if known then
		return table.clone(known)
	end
	local seg = segs[c.k]
	local here = StreetNet.CornerPosition(c)
	local list: { Corner } = {}
	for _, arm in seg.nodes[c.j].arms do
		if segs[arm.seg].kind ~= "street" then
			continue
		end
		for _, s in { -1, 1 } do
			local same: Corner = { side = "N", k = arm.seg, j = arm.fin, sx = s, sy = 0 }
			if (arm.seg == c.k and s == c.sx) or turns(here, StreetNet.CornerPosition(same)) then
				local along: Corner = { side = "N", k = arm.seg, j = 3 - arm.fin, sx = s, sy = 0 }
				if StreetNet.ClearWalk(here, StreetNet.CornerPosition(along)) then
					table.insert(list, along)
				end
				local over: Corner = { side = "N", k = arm.seg, j = arm.fin, sx = -s, sy = 0, cross = true }
				if segs[arm.seg].painted[arm.fin] and not StreetNet.OnRoad(StreetNet.CornerPosition(over)) then
					table.insert(list, over)
				end
			end
		end
	end
	ways[key] = list
	return table.clone(list)
end

-- May a walker step onto this crosswalk now? Only in the first seconds of the red for that arm.
function StreetNet.CanCross(c: Corner): boolean
	local seg = segs[c.k]
	local node = seg.nodes[c.j]
	local _, _, ux, ua = at(seg.line, seg.cum, if c.j == 1 then 0 else seg.length)
	if node.city then
		local walk = SignalBoard.Get(`{node.city}_{if math.abs(ua) > 0.7 then "WalkX" else "WalkA"}`)
		return walk == nil or walk == "Walk"
	elseif not node.axis then
		return true
	end
	local t, long = phase(node, ux, ua)
	return t > long + YELLOW + 1 and t < CYCLE - 11
end

return StreetNet
