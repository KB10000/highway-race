--!strict
-- The road graph police use off the beltway, built from Shared/MapPlan (every street, farm lane,
-- freeway, ramp and bridge the map rebuild lays down). 2026-11-26: police "never came" because
-- CityPursuit still routed over Shared/Roads, which only knows the old downtown grid: anywhere
-- else in the rebuilt map its spawn search found no lane and Police dropped every cruiser.
--
-- Plan coordinates (x, a) map to world X = x, Z = -a. Nodes sit at road vertices and junctions;
-- junction nodes are shared by the roads that meet there, except where only freeways meet (the
-- flyover stacks are grade-separated, so a route must not "turn" there).
--   PursuitGraph.Nearest(position, reach) -> Hit?   closest point on any road
--   PursuitGraph.Route(from, to) -> { Vector3 }?    flat waypoints along the roads (A*)
--   PursuitGraph.SpawnPoint(position, min, max) -> (Vector3?, Vector3?)  a road spot + facing
--   PursuitGraph.Ahead(position, heading, distance) -> Hit?  follow the road the way you face

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))

local PursuitGraph = {}

export type Hit = {
	point: Vector3, -- flat (Y = 0) point on the road's centre line
	direction: Vector3, -- flat unit vector along the edge (a -> b)
	width: number, -- the road's full width (studs)
	kind: string,
	a: number, -- node ids at the edge ends
	b: number,
	t: number, -- 0..1 along the edge
	distance: number, -- flat distance from the query position
}

type Edge = { a: number, b: number, width: number, kind: string }

local CELL = 200
local SKIP_KINDS = { beltway = true } -- the beltway itself: Police's highway lane model drives it

local nodeX: { number } = {}
local nodeZ: { number } = {}
local links: { { number } } = {} -- node -> neighbour nodes
local edges: { Edge } = {}
local edgeBetween: { [number]: { [number]: number } } = {} -- node -> neighbour -> edge index
local cells: { [number]: { number } } = {} -- cell key -> edge indices
local built = false

local function cellKey(cx: number, cz: number): number
	return (cx + 4096) * 8192 + (cz + 4096)
end

local function addNode(x: number, z: number): number
	table.insert(nodeX, x)
	table.insert(nodeZ, z)
	table.insert(links, {})
	return #nodeX
end

local function link(a: number, b: number, width: number, kind: string)
	if a == b then
		return
	end
	table.insert(links[a], b)
	table.insert(links[b], a)
	table.insert(edges, { a = a, b = b, width = width, kind = kind })
	local index = #edges
	edgeBetween[a] = edgeBetween[a] or {}
	edgeBetween[b] = edgeBetween[b] or {}
	edgeBetween[a][b] = index
	edgeBetween[b][a] = index
	-- Register the edge in every cell its bounding box touches (padded by half a cell).
	local x0, x1 = math.min(nodeX[a], nodeX[b]), math.max(nodeX[a], nodeX[b])
	local z0, z1 = math.min(nodeZ[a], nodeZ[b]), math.max(nodeZ[a], nodeZ[b])
	for cx = math.floor(x0 / CELL), math.floor(x1 / CELL) do
		for cz = math.floor(z0 / CELL), math.floor(z1 / CELL) do
			local key = cellKey(cx, cz)
			local list = cells[key]
			if not list then
				list = {}
				cells[key] = list
			end
			table.insert(list, index)
		end
	end
end

-- Parameter of point (px, pz) along polyline `line` (plan coords, world Z = -a): cumulative
-- distance to its projection onto the closest segment.
local function project(line: { MapPlan.Pt }, px: number, pz: number): number
	local best, bestS = math.huge, 0
	local s = 0
	for i = 1, #line - 1 do
		local ax, az = line[i][1], -line[i][2]
		local bx, bz = line[i + 1][1], -line[i + 1][2]
		local dx, dz = bx - ax, bz - az
		local len2 = dx * dx + dz * dz
		local len = math.sqrt(len2)
		local t = if len2 > 0 then math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1) else 0
		local qx, qz = ax + dx * t, az + dz * t
		local d = (qx - px) ^ 2 + (qz - pz) ^ 2
		if d < best then
			best, bestS = d, s + len * t
		end
		s += len
	end
	return bestS
end

function PursuitGraph.Init()
	if built then
		return
	end
	built = true
	local plan = MapPlan.Get()
	-- Junction nodes: shared unless only freeways meet there (flyover stacks).
	type Stop = { s: number, node: number }
	local stops: { [number]: { Stop } } = {}
	for _, junction in plan.junctions do
		local onlyFreeways = true
		for _, roadIndex in junction.roads do
			if plan.roads[roadIndex].kind ~= "freeway" then
				onlyFreeways = false
			end
		end
		local shared = if onlyFreeways then nil else addNode(junction.x, -junction.a)
		for _, roadIndex in junction.roads do
			local road = plan.roads[roadIndex]
			if SKIP_KINDS[road.kind] then
				continue
			end
			local node = shared or addNode(junction.x, -junction.a)
			local list = stops[roadIndex]
			if not list then
				list = {}
				stops[roadIndex] = list
			end
			table.insert(list, { s = project(road.line, junction.x, -junction.a), node = node })
		end
	end
	for roadIndex, road in plan.roads do
		if SKIP_KINDS[road.kind] or #road.line < 2 then
			continue
		end
		local list = stops[roadIndex] or {}
		-- Every vertex is a stop too (curves), unless a junction already sits on it.
		local s = 0
		for i, pt in road.line do
			if i > 1 then
				local prev = road.line[i - 1]
				s += math.sqrt((pt[1] - prev[1]) ^ 2 + (pt[2] - prev[2]) ^ 2)
			end
			local taken = false
			for _, stop in list do
				if math.abs(stop.s - s) < 2 then
					taken = true
					break
				end
			end
			if not taken then
				table.insert(list, { s = s, node = addNode(pt[1], -pt[2]) })
			end
		end
		table.sort(list, function(p: Stop, q: Stop)
			return p.s < q.s
		end)
		for i = 1, #list - 1 do
			link(list[i].node, list[i + 1].node, road.width, road.kind)
		end
		if road.closed and #list > 2 then
			link(list[#list].node, list[1].node, road.width, road.kind)
		end
	end
end

local function edgeHit(index: number, px: number, pz: number): Hit
	local edge = edges[index]
	local ax, az = nodeX[edge.a], nodeZ[edge.a]
	local dx, dz = nodeX[edge.b] - ax, nodeZ[edge.b] - az
	local len2 = dx * dx + dz * dz
	local t = if len2 > 0 then math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1) else 0
	local qx, qz = ax + dx * t, az + dz * t
	local len = math.sqrt(len2)
	return {
		point = Vector3.new(qx, 0, qz),
		direction = if len > 0 then Vector3.new(dx / len, 0, dz / len) else Vector3.new(0, 0, -1),
		width = edge.width,
		kind = edge.kind,
		a = edge.a,
		b = edge.b,
		t = t,
		distance = math.sqrt((qx - px) ^ 2 + (qz - pz) ^ 2),
	}
end

-- The closest point on any road within `reach` studs (flat), or nil.
function PursuitGraph.Nearest(position: Vector3, reach: number): Hit?
	PursuitGraph.Init()
	local px, pz = position.X, position.Z
	local span = math.ceil(reach / CELL)
	local cx0, cz0 = math.floor(px / CELL), math.floor(pz / CELL)
	local best: Hit? = nil
	local seen: { [number]: boolean } = {}
	for cx = cx0 - span, cx0 + span do
		for cz = cz0 - span, cz0 + span do
			for _, index in cells[cellKey(cx, cz)] or {} do
				if seen[index] then
					continue
				end
				seen[index] = true
				local hit = edgeHit(index, px, pz)
				if hit.distance <= reach and (not best or hit.distance < best.distance) then
					best = hit
				end
			end
		end
	end
	return best
end

local function nodePoint(node: number): Vector3
	return Vector3.new(nodeX[node], 0, nodeZ[node])
end

local function heuristic(a: number, b: number): number
	return math.sqrt((nodeX[a] - nodeX[b]) ^ 2 + (nodeZ[a] - nodeZ[b]) ^ 2)
end

-- A* from either end of `from`'s edge to either end of `to`'s edge. Binary heap on f.
local MAX_EXPAND = 6000
local function search(from: Hit, to: Hit): { number }?
	local goal = { [to.a] = true, [to.b] = true }
	local g: { [number]: number } = {}
	local previous: { [number]: number } = {}
	local heap: { { number } } = {} -- { f, node }
	local function push(f: number, node: number)
		table.insert(heap, { f, node })
		local i = #heap
		while i > 1 do
			local parent = i // 2
			if heap[parent][1] <= heap[i][1] then
				break
			end
			heap[parent], heap[i] = heap[i], heap[parent]
			i = parent
		end
	end
	local function pop(): { number }
		local top = heap[1]
		local last = table.remove(heap) :: { number }
		if #heap > 0 then
			heap[1] = last
			local i = 1
			while true do
				local l, r, m = i * 2, i * 2 + 1, i
				if l <= #heap and heap[l][1] < heap[m][1] then
					m = l
				end
				if r <= #heap and heap[r][1] < heap[m][1] then
					m = r
				end
				if m == i then
					break
				end
				heap[m], heap[i] = heap[i], heap[m]
				i = m
			end
		end
		return top
	end
	local start = from.point
	for _, node in { from.a, from.b } do
		local cost = (nodePoint(node) - start).Magnitude
		if not g[node] or cost < g[node] then
			g[node] = cost
			push(cost + heuristic(node, to.a), node)
		end
	end
	local expanded = 0
	while #heap > 0 and expanded < MAX_EXPAND do
		local entry = pop()
		local node = entry[2]
		if goal[node] then
			local path = { node }
			while previous[node] do
				node = previous[node]
				table.insert(path, 1, node)
			end
			return path
		end
		expanded += 1
		for _, nextNode in links[node] do
			local cost = g[node] + heuristic(node, nextNode)
			if not g[nextNode] or cost < g[nextNode] - 0.01 then
				g[nextNode] = cost
				previous[nextNode] = node
				push(cost + heuristic(nextNode, to.a), nextNode)
			end
		end
	end
	return nil
end

-- Flat waypoints from `from` to `to` along the roads (both points snapped to their roads), or
-- nil when either is more than `reach` from a road or no route exists.
function PursuitGraph.Route(from: Vector3, to: Vector3, reach: number): { Vector3 }?
	local fromHit = PursuitGraph.Nearest(from, reach)
	local toHit = PursuitGraph.Nearest(to, reach)
	if not fromHit or not toHit then
		return nil
	end
	if (fromHit.a == toHit.a and fromHit.b == toHit.b) or (fromHit.a == toHit.b and fromHit.b == toHit.a) then
		return { fromHit.point, toHit.point }
	end
	local nodes = search(fromHit, toHit)
	if not nodes then
		return nil
	end
	local points = { fromHit.point }
	for _, node in nodes do
		table.insert(points, nodePoint(node))
	end
	table.insert(points, toHit.point)
	return points
end

-- A road spot between `minRadius` and `maxRadius` studs from `position`, facing along its road
-- (towards `position` when that is roughly along it). Nil if none was found this try.
local random = Random.new()
function PursuitGraph.SpawnPoint(position: Vector3, minRadius: number, maxRadius: number): (Vector3?, Vector3?)
	for _ = 1, 16 do
		local angle = random:NextNumber(0, math.pi * 2)
		local radius = random:NextNumber(minRadius, maxRadius)
		local probe = position + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local hit = PursuitGraph.Nearest(probe, 60)
		if hit and hit.kind ~= "ramp" then
			local flat = Vector3.new(position.X, 0, position.Z)
			local away = (hit.point - flat).Magnitude
			if away >= minRadius * 0.8 and away <= maxRadius * 1.2 then
				local facing = hit.direction
				if facing:Dot(flat - hit.point) < 0 then
					facing = -facing
				end
				-- Keep right of the centre line, like a car in its lane.
				local right = Vector3.new(-facing.Z, 0, facing.X)
				return hit.point + right * math.min(hit.width * 0.18, 10), facing
			end
		end
	end
	return nil, nil
end

-- Follows the road from the point nearest `position` for `distance` studs the way `heading`
-- points, taking the straightest way on at every junction. Nil when off the roads.
function PursuitGraph.Ahead(position: Vector3, heading: Vector3, distance: number): Hit?
	local hit = PursuitGraph.Nearest(position, 40)
	if not hit then
		return nil
	end
	local forward = Vector3.new(heading.X, 0, heading.Z)
	if forward.Magnitude < 0.01 then
		return nil
	end
	forward = forward.Unit
	local from, to = hit.a, hit.b
	if hit.direction:Dot(forward) < 0 then
		from, to = hit.b, hit.a
	end
	local at = hit.point
	local left = distance
	local width = hit.width
	local kind = hit.kind
	for _ = 1, 64 do
		local target = nodePoint(to)
		local leg = (target - at).Magnitude
		local direction = if leg > 0.01 then (target - at).Unit else forward
		if leg >= left then
			local point = at + direction * left
			return {
				point = point,
				direction = direction,
				width = width,
				kind = kind,
				a = from,
				b = to,
				t = 0,
				distance = 0,
			}
		end
		left -= leg
		at = target
		-- Straightest continuation (never straight back).
		local bestNode, bestDot = nil, -0.2
		for _, nextNode in links[to] do
			if nextNode ~= from then
				local out = nodePoint(nextNode) - target
				if out.Magnitude > 0.01 then
					local dot = out.Unit:Dot(direction)
					if dot > bestDot then
						bestNode, bestDot = nextNode, dot
					end
				end
			end
		end
		if not bestNode then
			return nil -- dead end
		end
		local edge = edges[edgeBetween[to][bestNode]]
		width, kind = edge.width, edge.kind
		from, to = to, bestNode
	end
	return nil
end

return PursuitGraph
