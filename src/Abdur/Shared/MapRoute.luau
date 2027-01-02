--!strict
-- GPS routing over the map's road network (Abdur 2026-11-26: "when an area is pinged make the
-- map follow a route like a gps would on google maps", with the distance left to drive).
-- The graph comes from Shared/MapPlan: every road is a polyline in plan space (x, a) and the
-- plan's junctions say which roads meet where. A road's junction points (and its ends) are graph
-- nodes; consecutive ones along the road are joined by an edge as long as the road between them.
-- Closed roads (the beltway loop) also join their last node to their first across the seam.
-- Find() attaches both ends to the nearest point of any road and runs Dijkstra.
-- Pure (no Roblox services): Nafis/Client/MapGui draws the result, the lune spec tests it.

local MapRoute = {}

export type Pt = { number } -- { x, a }; a route's points also name the road that leads to them: { x, a, road }
type Edge = { to: number, cost: number, road: number, s0: number, s1: number }
export type Graph = {
	nodes: { Pt },
	adj: { { Edge } },
	lines: { { Pt } }, -- each road's polyline (closed roads repeat their first point at the end)
	cum: { { number } }, -- arc length at each polyline point
	stations: { { { s: number, node: number } } }, -- sorted by arc length
	closed: { boolean },
}
export type Route = { points: { Pt }, length: number }

local function dist(ax: number, aa: number, bx: number, ba: number): number
	return math.sqrt((ax - bx) ^ 2 + (aa - ba) ^ 2)
end

-- Nearest point on polyline `line` to (x, a): arc length there and the distance to it.
local function project(line: { Pt }, cum: { number }, x: number, a: number): (number, number)
	local bestS, bestD = 0, math.huge
	for i = 2, #line do
		local p, q = line[i - 1], line[i]
		local dx, da = q[1] - p[1], q[2] - p[2]
		local len2 = dx * dx + da * da
		local t = if len2 > 0 then math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / len2, 0, 1) else 0
		local px, pa = p[1] + dx * t, p[2] + da * t
		local d = dist(x, a, px, pa)
		if d < bestD then
			bestD = d
			bestS = cum[i - 1] + t * (cum[i] - cum[i - 1])
		end
	end
	return bestS, bestD
end

-- The point at arc length s along a polyline.
local function pointAt(line: { Pt }, cum: { number }, s: number): Pt
	local n = #line
	if s <= 0 then
		return { line[1][1], line[1][2] }
	end
	for i = 2, n do
		if cum[i] >= s then
			local seg = cum[i] - cum[i - 1]
			local t = if seg > 0 then (s - cum[i - 1]) / seg else 0
			local p, q = line[i - 1], line[i]
			return { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t }
		end
	end
	return { line[n][1], line[n][2] }
end

-- The polyline's points from arc s0 to arc s1 (either direction), ends included. On a closed
-- road s1 may run past the seam (s1 > length): the path wraps through the start.
local function stretch(g: Graph, road: number, s0: number, s1: number, out: { Pt })
	local line, cum = g.lines[road], g.cum[road]
	local total = cum[#cum]
	local function push(p: Pt)
		local last = out[#out]
		if not last or dist(last[1], last[2], p[1], p[2]) > 0.5 then
			table.insert(out, p)
		end
	end
	local function run(from: number, to: number)
		push(pointAt(line, cum, from))
		if to >= from then
			for i = 1, #line do
				if cum[i] > from and cum[i] < to then
					push({ line[i][1], line[i][2] })
				end
			end
		else
			for i = #line, 1, -1 do
				if cum[i] < from and cum[i] > to then
					push({ line[i][1], line[i][2] })
				end
			end
		end
		push(pointAt(line, cum, to))
	end
	if s1 > total + 1e-6 then
		run(s0, total)
		run(0, s1 - total)
	elseif s1 < -1e-6 then
		run(s0, 0)
		run(total, total + s1)
	else
		run(s0, s1)
	end
end

function MapRoute.Build(
	roads: { { line: { Pt }, closed: boolean?, kind: string?, name: string? } }, -- a "ramp" is one way, along its line
	junctions: { { x: number, a: number, roads: { number } } }
): Graph
	local g: Graph = { nodes = {}, adj = {}, lines = {}, cum = {}, stations = {}, closed = {} }
	for i, road in roads do
		local line: { Pt } = table.clone(road.line)
		if road.closed and #line > 1 then
			table.insert(line, line[1])
		end
		local cum = { 0 }
		for k = 2, #line do
			cum[k] = cum[k - 1] + dist(line[k - 1][1], line[k - 1][2], line[k][1], line[k][2])
		end
		g.lines[i], g.cum[i], g.stations[i], g.closed[i] = line, cum, {}, road.closed == true
	end
	local function addNode(x: number, a: number): number
		table.insert(g.nodes, { x, a })
		table.insert(g.adj, {})
		return #g.nodes
	end
	for _, j in junctions do
		local node = addNode(j.x, j.a)
		for _, r in j.roads do
			if g.lines[r] then
				local s = project(g.lines[r], g.cum[r], j.x, j.a)
				table.insert(g.stations[r], { s = s, node = node })
			end
		end
	end
	for i in roads do
		local st, cum, line = g.stations[i], g.cum[i], g.lines[i]
		local total = cum[#cum]
		if not g.closed[i] and #line > 1 then
			for _, e in { 0, total } do -- road ends that no junction sits on
				local seen = false
				for _, s in st do
					if math.abs(s.s - e) < 2 then
						seen = true
						break
					end
				end
				if not seen then
					local p = pointAt(line, cum, e)
					table.insert(st, { s = e, node = addNode(p[1], p[2]) })
				end
			end
		end
		table.sort(st, function(p, q)
			return p.s < q.s
		end)
		local function link(u: number, v: number, s0: number, s1: number)
			local cost = math.abs(s1 - s0)
			table.insert(g.adj[u], { to = v, cost = cost, road = i, s0 = s0, s1 = s1 })
			-- shortcut: Exit12's four ramps are listed end to start in MapPlan, so they stay two-way here
			if roads[i].kind ~= "ramp" or string.find(roads[i].name or "", "^Exit12_") then
				table.insert(g.adj[v], { to = u, cost = cost, road = i, s0 = s1, s1 = s0 })
			end
		end
		for k = 2, #st do
			if st[k].node ~= st[k - 1].node then
				link(st[k - 1].node, st[k].node, st[k - 1].s, st[k].s)
			end
		end
		if g.closed[i] and #st > 1 then
			link(st[#st].node, st[1].node, st[#st].s, st[1].s + total) -- across the seam
		end
	end
	return g
end

-- The road point nearest to (x, a): road index, arc length, distance.
function MapRoute.Nearest(g: Graph, x: number, a: number): (number, number, number)
	local bestR, bestS, bestD = 0, 0, math.huge
	for i, line in g.lines do
		if #line > 1 then
			local s, d = project(line, g.cum[i], x, a)
			if d < bestD then
				bestR, bestS, bestD = i, s, d
			end
		end
	end
	return bestR, bestS, bestD
end

-- Binary min-heap of { cost, node }.
local function push(heap: { { number } }, item: { number })
	table.insert(heap, item)
	local i = #heap
	while i > 1 do
		local p = i // 2
		if heap[p][1] <= heap[i][1] then
			break
		end
		heap[p], heap[i] = heap[i], heap[p]
		i = p
	end
end
local function pop(heap: { { number } }): { number }?
	local n = #heap
	if n == 0 then
		return nil
	end
	local top = heap[1]
	heap[1] = heap[n]
	heap[n] = nil
	n -= 1
	local i = 1
	while true do
		local l, r, m = i * 2, i * 2 + 1, i
		if l <= n and heap[l][1] < heap[m][1] then
			m = l
		end
		if r <= n and heap[r][1] < heap[m][1] then
			m = r
		end
		if m == i then
			break
		end
		heap[m], heap[i] = heap[i], heap[m]
		i = m
	end
	return top
end

-- Shortest drive from (fx, fa) to (tx, ta): the route's points (from the start, along the roads,
-- to the target) and its length in studs. nil if the two can't be joined.
function MapRoute.Find(g: Graph, fx: number, fa: number, tx: number, ta: number): Route?
	local fr, fs, fd = MapRoute.Nearest(g, fx, fa)
	local tr, ts, td = MapRoute.Nearest(g, tx, ta)
	if fr == 0 or tr == 0 then
		return nil
	end
	local START, GOAL = #g.nodes + 1, #g.nodes + 2
	-- Extra edges for the two attach points (kept out of the graph itself).
	local extra: { [number]: { Edge } } = { [START] = {} }
	local function attach(road: number, s: number, isStart: boolean)
		local st = g.stations[road]
		local total = g.cum[road][#g.cum[road]]
		local before, after = nil, nil
		for _, p in st do
			if p.s <= s then
				before = p
			elseif not after then
				after = p
			end
		end
		local function join(p: { s: number, node: number }, s1: number)
			local cost = math.abs(s1 - s)
			if isStart then
				table.insert(extra[START], { to = p.node, cost = cost, road = road, s0 = s, s1 = s1 })
			else
				extra[p.node] = extra[p.node] or {}
				table.insert(extra[p.node], { to = GOAL, cost = cost, road = road, s0 = s1, s1 = s })
			end
		end
		if before then
			join(before, before.s)
		elseif g.closed[road] and #st > 0 then
			join(st[#st], st[#st].s - total) -- back across the seam
		end
		if after then
			join(after, after.s)
		elseif g.closed[road] and #st > 0 then
			join(st[1], st[1].s + total)
		end
	end
	attach(fr, fs, true)
	attach(tr, ts, false)
	if fr == tr then -- same road: straight along it
		table.insert(extra[START], { to = GOAL, cost = math.abs(ts - fs), road = fr, s0 = fs, s1 = ts })
		if g.closed[fr] then -- or the other way round the loop, across the seam
			local total = g.cum[fr][#g.cum[fr]]
			local s1 = if ts > fs then ts - total else ts + total
			table.insert(extra[START], { to = GOAL, cost = math.abs(s1 - fs), road = fr, s0 = fs, s1 = s1 })
		end
	end

	local best: { [number]: number } = { [START] = 0 }
	local via: { [number]: Edge & { from: number } } = {}
	local heap: { { number } } = {}
	push(heap, { 0, START })
	while true do
		local item = pop(heap)
		if not item then
			break
		end
		local cost, u = item[1], item[2]
		if cost > (best[u] or math.huge) then
			continue
		end
		if u == GOAL then
			break
		end
		local function relax(e: Edge)
			local c = cost + e.cost
			if c < (best[e.to] or math.huge) then
				best[e.to] = c
				via[e.to] = { to = e.to, cost = e.cost, road = e.road, s0 = e.s0, s1 = e.s1, from = u }
				push(heap, { c, e.to })
			end
		end
		for _, e in g.adj[u] or {} do
			relax(e)
		end
		for _, e in extra[u] or {} do
			relax(e)
		end
	end
	if not best[GOAL] then
		return nil
	end
	local chain: { Edge & { from: number } } = {}
	local at = GOAL
	while at ~= START do
		local e = via[at]
		table.insert(chain, 1, e)
		at = e.from
	end
	local points: { Pt } = { { fx, fa } }
	for _, e in chain do
		local s0, s1 = e.s0, e.s1
		local total = g.cum[e.road][#g.cum[e.road]]
		-- edges across a closed road's seam store s past the end (or below zero)
		if s0 > total + 1e-6 then
			s0 -= total
			s1 -= total
		elseif s0 < -1e-6 then
			s0 += total
			s1 += total
		end
		local n = #points
		stretch(g, e.road, s0, s1, points)
		for i = n + 1, #points do
			points[i][3] = e.road
		end
	end
	table.insert(points, { tx, ta })
	return { points = points, length = fd + best[GOAL] + td }
end

-- Distance (studs) from (x, a) to the nearest point of a route's polyline, and the index of the
-- segment it is on (so callers can drop the part already driven).
function MapRoute.Progress(points: { Pt }, x: number, a: number): (number, number)
	local bestD, bestI = math.huge, 1
	for i = 2, #points do
		local p, q = points[i - 1], points[i]
		local dx, da = q[1] - p[1], q[2] - p[2]
		local len2 = dx * dx + da * da
		local t = if len2 > 0 then math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / len2, 0, 1) else 0
		local d = dist(x, a, p[1] + dx * t, p[2] + da * t)
		if d < bestD then
			bestD, bestI = d, i - 1
		end
	end
	return bestD, bestI
end

-- Length of a route's polyline from segment `from` onwards, starting at (x, a).
function MapRoute.Remaining(points: { Pt }, from: number, x: number, a: number): number
	local n = #points
	if n == 0 then
		return 0
	end
	local nextP = points[math.min(from + 1, n)]
	local total = dist(x, a, nextP[1], nextP[2])
	for i = from + 2, n do
		total += dist(points[i - 1][1], points[i - 1][2], points[i][1], points[i][2])
	end
	return total
end

return MapRoute
