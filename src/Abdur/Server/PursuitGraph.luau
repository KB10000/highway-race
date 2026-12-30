--!strict
-- The road map police drive by: every street, freeway, ramp, bridge and both carriageways of the
-- beltway, with their real heights and one-way directions.
-- 2026-12-29 (Abdur: "if a player takes a beltway the cops become stupid and dont chase"): it used
-- to be flat and left the beltway out, so nobody on a street knew the way up a ramp.
--
-- Streets come from Shared/MapPlan (at ground level); freeways, bridges and ramps from the lines
-- they were built along (Workspace.Nafis.Interchanges.InterchangePathData); the beltway from
-- Shared/Highway. Lines are joined where they meet at the same height, so a route never "turns"
-- from a street onto a flyover above it.
--   PursuitGraph.Nearest(position, reach) -> Hit?   closest point on any road, on that level
--   PursuitGraph.Route(from, to, reach) -> { Vector3 }?    flat waypoints along the roads (A*)
--   PursuitGraph.SpawnPoint(position, min, max) -> (Vector3?, Vector3?)  a road spot + facing
--   PursuitGraph.Ahead(position, heading, distance) -> Hit?  follow the road the way you face

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local Highway = require(ReplicatedStorage:WaitForChild("Shared").Contract).Highway

local PursuitGraph = {}

export type Hit = {
	point: Vector3, -- flat (Y = 0) point on the road's centre line
	y: number, -- height of the road there
	direction: Vector3, -- flat unit vector along the road
	width: number, -- the road's full width (studs)
	kind: string, -- street | city | lane | apron | freeway | bridge | ramp | beltway
	edge: number,
	at: number, -- studs along that edge
	room: number?, -- studs to the nearer end of that edge: the next junction
	distance: number, -- flat distance from the query position
}

type Line = { points: { Vector3 }, width: number, kind: string, oneWay: boolean, closed: boolean, stops: { Stop } }
type Stop = { s: number, node: number }
type Edge = { a: number, b: number, points: { Vector3 }, length: number, width: number, kind: string, oneWay: boolean }

local CELL = 200
local LEVEL = 6 -- studs of height that still count as the same road level
local JOIN = 50 -- a ramp's end joins the road this close to it
local OFF_LEVEL = 5 -- each stud of height difference counts like this many studs sideways
local WRONG_WAY = 3 -- a one-way road driven the wrong way costs this many times its length
local BELTWAY_STEP = 100
local MAX_EXPAND = 9000
local FLAT = Vector3.new(1, 0, 1)

local nodes: { Vector3 } = {}
local edges: { Edge } = {}
local ways: { [number]: { number } } = {} -- node -> edges that start or end there
local cells: { [number]: { { number } } } = {} -- cell key -> { edge, point index, studs along }
local built = false

local function cellKey(cx: number, cz: number): number
	return (cx + 4096) * 8192 + cz + 4096
end

local function lengthOf(points: { Vector3 }): number
	local total = 0
	for i = 2, #points do
		total += (points[i] - points[i - 1]).Magnitude
	end
	return total
end

-- The closest point of `line` to `position` (flat, on its level): studs along, distance, height.
local function project(points: { Vector3 }, position: Vector3): (number, number, number)
	local best, bestS, bestY, walked = math.huge, 0, 0, 0
	for i = 1, #points - 1 do
		local a, ab = points[i], points[i + 1] - points[i]
		local flat = ab * FLAT
		local span = flat:Dot(flat)
		local t = if span > 0.01 then math.clamp(((position - a) * FLAT):Dot(flat) / span, 0, 1) else 0
		local p = a + ab * t
		local d = ((p - position) * FLAT).Magnitude
		if math.abs(p.Y - position.Y) > LEVEL then
			d += 1e4
		end
		if d < best then
			best, bestS, bestY = d, walked + ab.Magnitude * t, p.Y
		end
		walked += ab.Magnitude
	end
	return bestS, best, bestY
end

-- The piece of `points` between two distances along it.
local function cut(points: { Vector3 }, from: number, to: number): { Vector3 }
	local out: { Vector3 } = {}
	local walked = 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local leg = (b - a).Magnitude
		if leg > 0.001 and walked + leg >= from and walked <= to then
			local p = a:Lerp(b, math.clamp((from - walked) / leg, 0, 1))
			local q = a:Lerp(b, math.clamp((to - walked) / leg, 0, 1))
			if #out == 0 then
				table.insert(out, p)
			end
			if (q - out[#out]).Magnitude > 0.01 then
				table.insert(out, q)
			end
		end
		walked += leg
	end
	return out
end

local function newNode(position: Vector3): number
	table.insert(nodes, position)
	ways[#nodes] = {}
	return #nodes
end

local function kindOf(name: string): string
	if name:find("Bridge", 1, true) then
		return "bridge"
	elseif name:find("^Fly_") or name:find("^Corner_") or name:find("Entry", 1, true) or name:find("Exit$") then
		return "ramp"
	end
	return "freeway"
end

local function readLines(): ({ Line }, { [number]: { Line } })
	local lines: { Line } = {}
	local function add(points: { Vector3 }, width: number, kind: string, oneWay: boolean, closed: boolean): Line
		local line: Line =
			{ points = points, width = width, kind = kind, oneWay = oneWay, closed = closed, stops = {} }
		table.insert(lines, line)
		return line
	end
	local laid: { [string]: Line } = {}
	local nafis = workspace:FindFirstChild("Nafis")
	local interchanges = nafis and nafis:WaitForChild("Interchanges", 20)
	local data = interchanges and interchanges:FindFirstChild("InterchangePathData")
	if data and data:IsA("StringValue") and data.Value ~= "" then
		for _, path in HttpService:JSONDecode(data.Value).paths do
			local points = {}
			for _, p in path.points do
				table.insert(points, Vector3.new(p[1], p[2], p[3]))
			end
			if #points > 1 then
				local closed = (points[1] - points[#points]).Magnitude < 1
				laid[path.name] = add(points, path.width, kindOf(path.name), path.twoWay ~= true, closed)
			end
		end
	end
	-- Which lines each plan road became (junctions name roads by their place in the plan).
	local ofRoad: { [number]: { Line } } = {}
	for index, road in MapPlan.Get().roads do
		if road.kind == "beltway" then
			continue
		elseif laid[road.name] then
			ofRoad[index] = { laid[road.name] }
		elseif road.kind ~= "ramp" and #road.line > 1 then
			local points = {}
			for _, p in road.line do
				table.insert(points, Vector3.new(p[1], 0, -p[2]))
			end
			ofRoad[index] = { add(points, road.width, road.kind, false, road.closed == true) }
		end
	end
	for _, side in { 1, -1 } do
		local lateral = if side == 1 then 0 else Highway.GetSouthboundOffset()
		local points = {}
		for along = 0, Highway.LoopLength, BELTWAY_STEP do
			table.insert(points, Highway.Point(along, lateral))
		end
		table.insert(points, points[1])
		if side == -1 then
			local back = {}
			for i = #points, 1, -1 do
				table.insert(back, points[i])
			end
			points = back
		end
		add(points, Highway.GetRoadWidth() + 2 * Highway.ShoulderWidth, "beltway", true, true)
	end
	return lines, ofRoad
end

function PursuitGraph.Init()
	if built then
		return
	end
	built = true
	local lines, ofRoad = readLines()
	-- Where the plan says roads meet, those on the same level share a node.
	for _, junction in MapPlan.Get().junctions do
		local here = Vector3.new(junction.x, 0, -junction.a)
		local levels: { { y: number, node: number } } = {}
		for _, roadIndex in junction.roads do
			for _, line in ofRoad[roadIndex] or {} do
				-- (Try the ground first, then up on a flyover.)
				local s, away, y = project(line.points, here)
				if away > line.width then
					s, away, y = project(line.points, here + Vector3.new(0, 28, 0))
				end
				if away > line.width then
					continue
				end
				local node: number? = nil
				for _, level in levels do
					if math.abs(level.y - y) <= LEVEL then
						node = level.node
					end
				end
				if not node then
					node = newNode(here + Vector3.new(0, y, 0))
					table.insert(levels, { y = y, node = node :: number })
				end
				table.insert(line.stops, { s = s, node = node :: number })
			end
		end
	end
	-- Ends of ramps, bridges and freeways join the road they run into.
	for _, line in lines do
		if line.closed or not (line.kind == "ramp" or line.kind == "bridge" or line.kind == "freeway") then
			continue
		end
		for _, ending in { 1, #line.points } do
			local point = line.points[ending]
			local node = newNode(point)
			table.insert(line.stops, { s = if ending == 1 then 0 else lengthOf(line.points), node = node })
			for _, other in lines do
				if other ~= line then
					local s, away = project(other.points, point)
					if away <= math.max(JOIN, other.width / 2 + 12) then
						table.insert(other.stops, { s = s, node = node })
					end
				end
			end
		end
	end
	for _, line in lines do
		local total = lengthOf(line.points)
		table.sort(line.stops, function(p: Stop, q: Stop)
			return p.s < q.s
		end)
		local stops = line.stops
		if line.closed and #stops > 0 then
			-- Round the back: from the last stop over the seam to the first.
			local doubled = table.clone(line.points)
			for i = 2, #line.points do
				table.insert(doubled, line.points[i])
			end
			line.points = doubled
			table.insert(stops, { s = stops[1].s + total, node = stops[1].node })
		elseif #stops == 0 then
			table.insert(stops, { s = 0, node = newNode(line.points[1]) })
			table.insert(stops, { s = total, node = newNode(line.points[#line.points]) })
		else
			if stops[1].s > 1 then
				table.insert(stops, 1, { s = 0, node = newNode(line.points[1]) })
			end
			if total - stops[#stops].s > 1 then
				table.insert(stops, { s = total, node = newNode(line.points[#line.points]) })
			end
		end
		for i = 1, #stops - 1 do
			local a, b = stops[i], stops[i + 1]
			local points = if b.s - a.s > 0.5
				then cut(line.points, a.s, b.s)
				else { nodes[a.node], nodes[b.node] }
			if a.node ~= b.node and #points >= 2 then
				table.insert(edges, {
					a = a.node,
					b = b.node,
					points = points,
					length = lengthOf(points),
					width = line.width,
					kind = line.kind,
					oneWay = line.oneWay,
				})
				table.insert(ways[a.node], #edges)
				table.insert(ways[b.node], #edges)
			end
		end
	end
	for index, edge in edges do
		local walked = 0
		for i = 1, #edge.points - 1 do
			local a, b = edge.points[i], edge.points[i + 1]
			local leg = (b - a).Magnitude
			local seen: { [number]: boolean } = {}
			for step = 0, math.ceil(leg / (CELL / 2)) do
				local p = a:Lerp(b, math.min(step * CELL / 2 / math.max(leg, 0.01), 1))
				local key = cellKey(math.floor(p.X / CELL), math.floor(p.Z / CELL))
				if not seen[key] then
					seen[key] = true
					local cell = cells[key]
					if not cell then
						cell = {}
						cells[key] = cell
					end
					table.insert(cell, { index, i, walked })
				end
			end
			walked += leg
		end
	end
end

-- The closest point on any road within `reach` studs (flat), or nil. Roads on another level (the
-- street under a flyover) only count when there is nothing on this one.
function PursuitGraph.Nearest(position: Vector3, reach: number): Hit?
	PursuitGraph.Init()
	local span = math.ceil(reach / CELL)
	local cx0, cz0 = math.floor(position.X / CELL), math.floor(position.Z / CELL)
	local best: Hit?, bestCost: number = nil, math.huge
	for cx = cx0 - span, cx0 + span do
		for cz = cz0 - span, cz0 + span do
			for _, entry in cells[cellKey(cx, cz)] or {} do
				local edge = edges[entry[1]]
				local a = edge.points[entry[2]]
				local ab = edge.points[entry[2] + 1] - a
				local flat = ab * FLAT
				local span2 = flat:Dot(flat)
				local t = if span2 > 0.01 then math.clamp(((position - a) * FLAT):Dot(flat) / span2, 0, 1) else 0
				local p = a + ab * t
				local away = ((p - position) * FLAT).Magnitude
				-- (A car's middle is a couple of studs over the road.)
				local cost = away + math.max(math.abs(position.Y - 2 - p.Y) - 3, 0) * OFF_LEVEL
				if away <= reach and cost < bestCost then
					bestCost = cost
					best = {
						point = p * FLAT,
						y = p.Y,
						direction = if span2 > 0.01 then flat.Unit else Vector3.new(0, 0, -1),
						width = edge.width,
						kind = edge.kind,
						edge = entry[1],
						at = entry[3] + ab.Magnitude * t,
						room = math.min(entry[3] + ab.Magnitude * t, edge.length - entry[3] - ab.Magnitude * t),
						distance = away,
					}
				end
			end
		end
	end
	return best
end

-- Cheapest way from one road spot to another: the edges to drive and which way round.
local function search(from: Hit, to: Hit): { { number } }?
	local target = to.point + Vector3.new(0, to.y, 0)
	local cost: { [number]: number } = {}
	local came: { [number]: { number } } = {} -- node -> { edge, node before }
	local heap: { { number } } = {} -- { estimate, node }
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
	local function reach(node: number, g: number, edge: number, before: number)
		if not cost[node] or g < cost[node] - 0.01 then
			cost[node] = g
			came[node] = { edge, before }
			push(g + (nodes[node] - target).Magnitude, node)
		end
	end
	local first, last = edges[from.edge], edges[to.edge]
	local function price(edge: Edge, length: number, forward: boolean): number
		return length * (if edge.oneWay and not forward then WRONG_WAY else 1)
	end
	reach(first.b, price(first, first.length - from.at, true), from.edge, 0)
	reach(first.a, price(first, from.at, false), from.edge, 0)
	local expanded = 0
	local done: { [number]: boolean } = {}
	local bestEnd, bestCost = 0, math.huge
	while #heap > 0 and expanded < MAX_EXPAND do
		local entry = pop()
		local node = entry[2]
		if entry[1] >= bestCost then
			break
		end
		if done[node] then
			continue
		end
		done[node] = true
		expanded += 1
		local g = cost[node]
		for _, ending in { last.a, last.b } do
			if node == ending then
				local total = g
					+ (if ending == last.a then price(last, to.at, true) else price(last, last.length - to.at, false))
				if total < bestCost then
					bestEnd, bestCost = node, total
				end
			end
		end
		for _, index in ways[node] do
			local edge = edges[index]
			if edge.a == node then
				reach(edge.b, g + price(edge, edge.length, true), index, node)
			else
				reach(edge.a, g + price(edge, edge.length, false), index, node)
			end
		end
	end
	if bestEnd == 0 then
		return nil
	end
	local path: { { number } } = {}
	local node = bestEnd
	while came[node] do
		local step = came[node]
		table.insert(path, 1, { step[1], node })
		node = step[2]
		if node == 0 then
			break
		end
	end
	return path
end

local function addPiece(out: { Vector3 }, points: { Vector3 })
	for _, p in points do
		local flat = p * FLAT
		if #out == 0 or (out[#out] - flat).Magnitude > 0.5 then
			table.insert(out, flat)
		end
	end
end

local function reversed(points: { Vector3 }): { Vector3 }
	local out = {}
	for i = #points, 1, -1 do
		table.insert(out, points[i])
	end
	return out
end

-- `points` moved over to the right-hand lanes on a two-way road (in driving order), so nobody
-- drives down the middle into the oncoming traffic.
local function keepRight(points: { Vector3 }, edge: Edge): { Vector3 }
	local over = if edge.oneWay then 0 else math.min(edge.width * 0.18, 12)
	if over == 0 or #points < 2 then
		return points
	end
	local out = {}
	for i, p in points do
		local way = (points[math.min(i + 1, #points)] - points[math.max(i - 1, 1)]) * FLAT
		table.insert(out, if way.Magnitude > 0.01 then p + way.Unit:Cross(Vector3.yAxis) * over else p)
	end
	return out
end

-- Where two roads join, the lines may overlap a little: drops the short steps back.
local function smooth(points: { Vector3 }): { Vector3 }
	local i = 2
	while i < #points do
		local before, after = points[i] - points[i - 1], points[i + 1] - points[i]
		if before:Dot(after) < -0.1 * before.Magnitude * after.Magnitude and math.min(before.Magnitude, after.Magnitude) < 70 then
			table.remove(points, i)
			i = math.max(i - 1, 2)
		else
			i += 1
		end
	end
	return points
end

-- Flat waypoints from `from` to `to` along the roads (both points snapped to their roads), or
-- nil when either is more than `reach` from a road or no route exists.
function PursuitGraph.Route(from: Vector3, to: Vector3, reach: number): { Vector3 }?
	local fromHit = PursuitGraph.Nearest(from, reach)
	local toHit = PursuitGraph.Nearest(to, reach)
	if not fromHit or not toHit then
		return nil
	end
	local out: { Vector3 } = {}
	if fromHit.edge == toHit.edge then
		local edge = edges[fromHit.edge]
		local forward = toHit.at >= fromHit.at
		if forward or not edge.oneWay or fromHit.at - toHit.at < 250 then
			local piece = cut(edge.points, math.min(fromHit.at, toHit.at), math.max(fromHit.at, toHit.at))
			addPiece(out, keepRight(if forward then piece else reversed(piece), edge))
			return if #out > 1 then out else { fromHit.point, toHit.point }
		end
	end
	local path = search(fromHit, toHit)
	if not path or #path == 0 then
		return nil
	end
	local first = edges[fromHit.edge]
	addPiece(
		out,
		keepRight(
			if path[1][2] == first.b
				then cut(first.points, fromHit.at, first.length)
				else reversed(cut(first.points, 0, fromHit.at)),
			first
		)
	)
	for i = 2, #path do
		local edge = edges[path[i][1]]
		addPiece(out, keepRight(if path[i][2] == edge.b then edge.points else reversed(edge.points), edge))
	end
	local last = edges[toHit.edge]
	addPiece(
		out,
		keepRight(
			if path[#path][2] == last.a
				then cut(last.points, 0, toHit.at)
				else reversed(cut(last.points, toHit.at, last.length)),
			last
		)
	)
	return if #out > 1 then smooth(out) else nil
end

-- A road spot between `minRadius` and `maxRadius` studs from `position` and on its level, facing
-- along its road (towards `position` when that is roughly along it). Nil if none was found this try.
local random = Random.new()
function PursuitGraph.SpawnPoint(position: Vector3, minRadius: number, maxRadius: number): (Vector3?, Vector3?)
	for _ = 1, 16 do
		local angle = random:NextNumber(0, math.pi * 2)
		local radius = random:NextNumber(minRadius, maxRadius)
		local probe = position + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local hit = PursuitGraph.Nearest(probe, 60)
		if hit and hit.kind ~= "ramp" and hit.kind ~= "beltway" and math.abs(hit.y - position.Y) < 14 then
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
	local forward = heading * FLAT
	if not hit or forward.Magnitude < 0.01 then
		return nil
	end
	local edge = edges[hit.edge]
	local onward = hit.direction:Dot(forward) >= 0
	local left = distance
	local at = hit.at
	local index = hit.edge
	for _ = 1, 64 do
		local room = if onward then edge.length - at else at
		if room >= left then
			local s = if onward then at + left else at - left
			local piece = cut(edge.points, math.max(s - 2, 0), math.min(s + 2, edge.length))
			local point = piece[1]:Lerp(piece[#piece], 0.5)
			local way = (piece[#piece] - piece[1]) * FLAT
			if way.Magnitude < 0.01 then
				return nil
			end
			return {
				point = point * FLAT,
				y = point.Y,
				direction = if onward then way.Unit else -way.Unit,
				width = edge.width,
				kind = edge.kind,
				edge = index,
				at = s,
				distance = 0,
			}
		end
		left -= room
		local node = if onward then edge.b else edge.a
		local points = edge.points
		local out = if onward then points[#points] - points[#points - 1] else points[1] - points[2]
		out *= FLAT
		if out.Magnitude < 0.01 then
			return nil
		end
		-- Straightest continuation (never straight back).
		local bestEdge, bestOnward, bestDot = 0, true, -0.2
		for _, nextIndex in ways[node] do
			if nextIndex ~= index then
				local other = edges[nextIndex]
				local starts = other.a == node
				local p = other.points
				local way = (if starts then p[2] - p[1] else p[#p - 1] - p[#p]) * FLAT
				if way.Magnitude > 0.01 and (starts or not other.oneWay) then
					local dot = way.Unit:Dot(out.Unit)
					if dot > bestDot then
						bestEdge, bestOnward, bestDot = nextIndex, starts, dot
					end
				end
			end
		end
		if bestEdge == 0 then
			return nil
		end
		index, onward = bestEdge, bestOnward
		edge = edges[index]
		at = if onward then 0 else edge.length
	end
	return nil
end

return PursuitGraph
