-- Clean joins for the freeway network (Abdur 2026-12-26: "make all of the intersections connect and
-- also the same colour ... as smooth as possible"). Used by tools/roblox/BuildInterchanges.
--
-- Every road there is its own full-width slab with its own lines. Where two overlap (a merge, an
-- exit, a T junction) both surfaces used to sit at the same height and both sets of lines ran on
-- through each other. The rules here make a join read as one piece of road:
--   * every road has a rank; where a lower road overlaps a higher one its surface tucks GAP under
--     it and eases back out past the join (never two surfaces at one height);
--   * edge lines and barriers are drawn only along the outside of the joined shape, cut exactly
--     where they reach the other road, so two edge lines meet in a point;
--   * centre lines and lane dashes stop at the edge of the higher road;
--   * a higher road's edge line turns into short dots along the mouth of a ramp.
-- Pure geometry (no instances), so it also runs outside Studio.

local RoadJoins = {}

RoadJoins.GAP = 0.03 -- a lower road's surface sits this far under the one it joins
RoadJoins.LINE_INSET = 1.5 -- edge lines run this far inside a road's edge
RoadJoins.BARRIER_OFF = 0.75 -- a barrier's centre line, outside the road's edge

local CELL = 64
local EASE = 0.002 -- how fast a tucked surface comes back up (studs per stud)
local EASE_UP = 0.012 -- and how fast a lifted one comes back down

export type Road = {
	name: string,
	samples: { Vector3 }, -- centre line; heights are rewritten by Prepare
	width: number,
	rank: number, -- lower number = on top
	ramp: boolean, -- a one-way ramp (the road it joins gets a dotted edge along its mouth)
	drop: { number }?, -- filled by Prepare
	ranges: { { number } }?, -- filled by Prepare: the straight pieces (first and last sample)
}
type Segment = { road: Road, i: number }
-- The beltway's decks are meshes, not roads of this network: for a point, how far it is from the
-- middle of its carriageway, and the deck's height there.
export type Deck = { half: number, line: number, at: (Vector3) -> (number, number) }
-- Streets that end at a freeway's edge (centre line ends and half width): they open edge lines.
export type Street = { a: Vector3, b: Vector3, half: number }

local function key(x: number, z: number): number
	return x * 100003 + z
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- A ring: its last point is its first.
function RoadJoins.Closed(pts: { Vector3 }): boolean
	return #pts > 3 and flat(pts[1] - pts[#pts]).Magnitude < 0.05
end

-- The points before and after point `i` (round the seam of a ring).
function RoadJoins.Around(pts: { Vector3 }, i: number): (Vector3, Vector3)
	local n = #pts
	local closed = (i == 1 or i == n) and RoadJoins.Closed(pts)
	local before = if i > 1 then pts[i - 1] elseif closed then pts[n - 1] else pts[1]
	local after = if i < n then pts[i + 1] elseif closed then pts[2] else pts[n]
	return before, after
end

function RoadJoins.new(roads: { Road }, deck: Deck, streets: { Street })
	local self = {}
	local hash: { [number]: { Segment } } = {}
	local streetHash: { [number]: { Street } } = {}

	local function cells(a: Vector3, b: Vector3, pad: number, visit: (number) -> ())
		for cx = math.floor((math.min(a.X, b.X) - pad) / CELL), math.floor((math.max(a.X, b.X) + pad) / CELL) do
			for cz = math.floor((math.min(a.Z, b.Z) - pad) / CELL), math.floor((math.max(a.Z, b.Z) + pad) / CELL) do
				visit(key(cx, cz))
			end
		end
	end
	for _, road in roads do
		for i = 1, #road.samples - 1 do
			local segment = { road = road, i = i }
			cells(road.samples[i], road.samples[i + 1], road.width / 2 + 2, function(k)
				local list = hash[k]
				if not list then
					list = {}
					hash[k] = list
				end
				table.insert(list, segment)
			end)
		end
	end
	for _, street in streets do
		cells(street.a, street.b, street.half + 2, function(k)
			streetHash[k] = streetHash[k] or {}
			table.insert(streetHash[k], street)
		end)
	end

	-- Every other road whose surface covers `p` (its edge pulled in by `inset`) within `dy` in
	-- height: calls visit(road, surfaceY, segment index); stops when it returns true.
	local function covers(
		own: Road?,
		p: Vector3,
		inset: number,
		dy: number,
		visit: (Road, number, number) -> boolean
	): boolean
		for _, segment in hash[key(math.floor(p.X / CELL), math.floor(p.Z / CELL))] or {} do
			local road = segment.road
			if road == own then
				continue
			end
			local a, b = road.samples[segment.i], road.samples[segment.i + 1]
			local dx, dz = b.X - a.X, b.Z - a.Z
			local len2 = dx * dx + dz * dz
			if len2 < 1e-6 then
				continue
			end
			local raw = ((p.X - a.X) * dx + (p.Z - a.Z) * dz) / len2
			-- (past the road's own ends is outside it; between segments the bend is rounded)
			if (raw < -1e-3 and segment.i == 1) or (raw > 1.001 and segment.i == #road.samples - 1) then
				continue
			end
			-- (a bend's outside wedge is under 3 studs; more is past this segment)
			local over = math.max(-raw, raw - 1, 0)
			if over * over * len2 > 9 then
				continue
			end
			local t = math.clamp(raw, 0, 1)
			local ex, ez = p.X - (a.X + dx * t), p.Z - (a.Z + dz * t)
			local half = road.width / 2 - inset
			if ex * ex + ez * ez >= half * half then
				continue
			end
			local y = a.Y + (b.Y - a.Y) * t
			if math.abs(y - p.Y) < dy and visit(road, y, segment.i) then
				return true
			end
		end
		return false
	end
	self.Covers = covers

	local function sideways(samples: { Vector3 }, i: number): Vector3
		local before, after = RoadJoins.Around(samples, i)
		local v = flat(after - before)
		return if v.Magnitude > 1e-4 then v.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	end

	-- Tuck every road under the higher ones it overlaps. Highest rank first, so a third road in the
	-- same place goes under the second one's new height.
	-- `pieces` groups a road's samples into its straight slabs; the samples in between then sit on the
	-- slab, so lines and lower roads follow the surface that is really there.
	function self.Prepare(pieces: ({ Vector3 }, { number }) -> { { number } }, pause: (() -> ())?)
		local order = table.clone(roads)
		table.sort(order, function(x, y)
			return x.rank < y.rank
		end)
		for _, road in order do
			local samples = road.samples
			local n = #samples
			local dist, need = { 0 }, {}
			for i = 2, n do
				dist[i] = dist[i - 1] + flat(samples[i] - samples[i - 1]).Magnitude
			end
			for i, s in samples do
				local right = sideways(samples, i)
				local cap = math.huge -- (the lowest surface over it; also lifts a ramp with a climbing road)
				for u = -1, 1, 0.5 do
					local p = s + right * (u * road.width / 2)
					covers(road, p, 0, 1.5, function(other, y)
						if other.rank < road.rank then
							cap = math.min(cap, y - RoadJoins.GAP)
						end
						return false
					end)
					local v, y = deck.at(p)
					if v < deck.half and math.abs(y - s.Y) < 1.5 then
						cap = math.min(cap, y - RoadJoins.GAP)
					end
				end
				need[i] = if cap < math.huge then s.Y - cap else 0
			end
			-- hold the tuck (or lift, need < 0) a little past the overlap, then ease out of it
			local drop = table.clone(need)
			for i = 1, n do
				local amount = math.abs(need[i])
				local rate = if need[i] > 0 then EASE else EASE_UP
				if amount > 0 then
					for _, dir in { -1, 1 } do
						local k = i + dir
						while k >= 1 and k <= n do
							local d = amount - math.max(math.abs(dist[k] - dist[i]) - 12, 0) * rate
							if d <= 0 or need[k] ~= 0 then
								break
							end
							if need[i] > 0 then
								drop[k] = math.max(drop[k], d)
							elseif drop[k] <= 0 then
								drop[k] = math.min(drop[k], -d)
							end
							k += dir
						end
					end
				end
			end
			for i = 1, n do
				samples[i] -= Vector3.new(0, drop[i], 0)
			end
			road.drop = drop
			local ranges = pieces(samples, drop)
			for _, range in ranges do
				local a, b = range[1], range[2]
				local length = math.max(dist[b] - dist[a], 1e-6)
				for i = a + 1, b - 1 do
					local s = samples[i]
					local y = samples[a].Y + (samples[b].Y - samples[a].Y) * (dist[i] - dist[a]) / length
					samples[i] = Vector3.new(s.X, y, s.Z)
				end
			end
			road.ranges = ranges
			if pause then
				pause()
			end
		end
	end

	-- A line `offset` to the right of the road's centre, lifted onto whatever surface is on top.
	function self.Offset(road: Road, offset: number): { Vector3 }
		local pts = {}
		for i, s in road.samples do
			local p = s + sideways(road.samples, i) * offset
			local top = p.Y
			covers(road, p, 0, 1.5, function(_, y)
				top = math.max(top, y)
				return false
			end)
			local v, y = deck.at(p)
			if v < deck.half + 0.1 and math.abs(y - p.Y) < 1.5 then
				top = math.max(top, y + 0.05) -- (the mouth's patch over the deck's rumble strip)
			end
			pts[i] = Vector3.new(p.X, top, p.Z)
		end
		return pts
	end

	local function onStreet(p: Vector3): boolean
		for _, street in streetHash[key(math.floor(p.X / CELL), math.floor(p.Z / CELL))] or {} do
			local d = flat(street.b - street.a)
			local t = flat(p - street.a):Dot(d) / math.max(d:Dot(d), 1e-6)
			if t > 0 and t < 1 and math.abs(p.Y - street.a.Y) < 1.5 then
				if flat(p - (street.a + d * t)).Magnitude < street.half then
					return true
				end
			end
		end
		return false
	end

	-- Is this point of the road's edge line on the outside of the joined shape?
	function self.EdgeVisible(road: Road, p: Vector3): boolean
		if covers(road, p, RoadJoins.LINE_INSET + 0.05, 1.5, function()
			return true
		end) then
			return false
		end
		local v, y = deck.at(p)
		if v < deck.line - 0.05 and math.abs(y - p.Y) < 1.5 then
			return false
		end
		return not onStreet(p)
	end

	-- Is this point of a centre line or lane dash clear of every higher road?
	function self.InnerVisible(road: Road, p: Vector3): boolean
		if covers(road, p, 0, 1.5, function(other)
			return other.rank < road.rank
		end) then
			return false
		end
		local v, y = deck.at(p)
		return not (v < deck.half and math.abs(y - p.Y) < 1.5)
	end

	-- Does a ramp's mouth open here in the edge of the higher road `road`, heading along `dir`?
	function self.AtMouth(road: Road, p: Vector3, dir: Vector3): boolean
		return covers(road, p, RoadJoins.LINE_INSET, 1.5, function(other, _, i)
			if not other.ramp or other.rank < road.rank then
				return false
			end
			local along = flat(other.samples[i + 1] - other.samples[i])
			return along.Magnitude > 1e-4 and math.abs(along.Unit:Dot(dir)) > 0.9
		end)
	end

	-- Would a barrier here stand in another road's lane? (Where two edges run together only the
	-- higher road keeps its barrier.)
	function self.BarrierOpen(road: Road, p: Vector3): boolean
		if covers(road, p, -0.8, 4, function(other, _, _)
			return other.rank < road.rank
		end) then
			return true
		end
		return covers(road, p, -0.7, 4, function(other)
			return other.rank > road.rank
		end)
	end

	return self
end

-- Stretches of a line where `visible` holds, their ends found to within a few hundredths of a stud.
function RoadJoins.Runs(pts: { Vector3 }, visible: (Vector3) -> boolean): { { Vector3 } }
	local runs = {}
	local current: { Vector3 }? = nil
	local before = false
	for i, p in pts do
		local now = visible(p)
		if i > 1 and now ~= before then
			local a, b = pts[i - 1], p
			for _ = 1, 8 do
				local m = (a + b) / 2
				if visible(m) == before then
					a = m
				else
					b = m
				end
			end
			local edge = (a + b) / 2
			if now then
				current = { edge }
			elseif current then
				table.insert(current, edge)
				table.insert(runs, current)
				current = nil
			end
		elseif now and not current then
			current = {}
		end
		if now and current then
			table.insert(current, p)
		end
		before = now
	end
	if current then
		table.insert(runs, current)
	end
	return runs
end

-- Join up lines that carry on from one road to the next. Two ends that face each other, in line and
-- less than BRIDGE apart, both move to the middle (a street's mouth is wider than that); an end
-- beside one of the `fixed` ends (`away`: the way that line runs from there) moves onto it, whether
-- it carries on from it or parts from it. The move fades out over FADE studs, so the line stays smooth.
local BRIDGE = 20
local FADE = 40
export type FixedEnd = { at: Vector3, away: Vector3 }
function RoadJoins.JoinEnds(runs: { { pts: { Vector3 }, joined: boolean? } }, fixed: { FixedEnd })
	local ends = {}
	for _, run in runs do
		local pts = run.pts
		if #pts >= 2 and not RoadJoins.Closed(pts) then
			for _, first in { true, false } do
				local e = if first then pts[1] else pts[#pts]
				local inner = e
				for k = 2, #pts do
					inner = if first then pts[k] else pts[#pts + 1 - k]
					if flat(e - inner).Magnitude > 2 then
						break
					end
				end
				local v = flat(e - inner)
				if v.Magnitude > 1e-3 then
					table.insert(ends, { run = run, first = first, at = e, dir = v.Unit, done = false })
				end
			end
		end
	end
	local function move(e: any, to: Vector3)
		e.done = true
		e.run.joined = true
		local pts = e.run.pts
		local n = #pts
		local by = flat(to - e.at)
		local walked = 0
		local before = e.at
		for k = 1, n do
			local i = if e.first then k else n + 1 - k
			local p = pts[i]
			walked += flat(p - before).Magnitude
			before = p
			-- (the run's other end stays put)
			if walked >= FADE or k == n then
				break
			end
			pts[i] = p + by * (1 - walked / FADE)
		end
	end
	for _, e in ends do
		for _, f in fixed do
			local d = f.at - e.at
			if not e.done and math.abs(d.Y) < 1 and math.abs(e.dir:Dot(f.away)) > 0.6 then
				local side = flat(d) - e.dir * flat(d):Dot(e.dir)
				if flat(d).Magnitude < 8 and side.Magnitude < 2.5 then
					move(e, f.at)
				end
			end
		end
	end
	local facing = {}
	for i, e in ends do
		for k = i + 1, #ends do
			local o = ends[k]
			if e.run ~= o.run and e.dir:Dot(o.dir) < -0.6 and math.abs(e.at.Y - o.at.Y) < 1 then
				local d = flat(o.at - e.at)
				local ahead = d:Dot(e.dir)
				if d.Magnitude < 4 or (d.Magnitude < BRIDGE and ahead > 0 and (d - e.dir * ahead).Magnitude < 3) then
					table.insert(facing, { e, o, d.Magnitude })
				end
			end
		end
	end
	table.sort(facing, function(a, b)
		return a[3] < b[3]
	end)
	for _, pair in facing do
		local e, o = pair[1], pair[2]
		if not e.done and not o.done then
			local mid = (e.at + o.at) / 2
			move(e, mid)
			move(o, mid)
		end
	end
end

-- The fewest straight pieces that follow a line within `tol` studs (`rise` in height), each at most
-- `longest` and turning at most `maxTurn` degrees (tight corners then stay round).
function RoadJoins.Chords(
	pts: { Vector3 },
	tol: number,
	rise: number,
	longest: number,
	maxTurn: number?
): { { Vector3 } }
	local pieces = {}
	local i = 1
	while i < #pts do
		local j = i + 1
		while j < #pts do
			local span = pts[j + 1] - pts[i]
			if span.Magnitude > longest or span.Magnitude < 1e-4 then
				break
			end
			local dir = span.Unit
			local ok = true
			if maxTurn then
				local v, w = flat(pts[i + 1] - pts[i]), flat(pts[j + 1] - pts[j])
				if v.Magnitude > 1e-3 and w.Magnitude > 1e-3 then
					ok = v.Unit:Dot(w.Unit) > math.cos(math.rad(maxTurn))
				end
			end
			for k = i + 1, j do
				local v = pts[k] - pts[i]
				local off = v - dir * v:Dot(dir)
				if off.Magnitude > tol or math.abs(off.Y) > rise then
					ok = false
					break
				end
			end
			if not ok then
				break
			end
			j += 1
		end
		if (pts[j] - pts[i]).Magnitude > 0.05 then
			table.insert(pieces, { pts[i], pts[j] })
		end
		i = j
	end
	return pieces
end

-- The corner of a junction: a short curved lane tangent to both roads, so the corner is round and a
-- right turn has room. Legs run outward from the junction; returns nil when the angle needs none.
export type Leg = { road: Road, at: (number) -> (Vector3, Vector3)?, dir: Vector3 }
function RoadJoins.Corner(a: Leg, b: Leg, width: number, laneOff: number): { Vector3 }?
	local cos = math.clamp(a.dir:Dot(b.dir), -1, 1)
	local angle = math.acos(cos)
	if angle < math.rad(30) or angle > math.rad(160) then
		return nil
	end
	local s = math.sin(angle / 2)
	local rounding = math.min(60, 0.9 * width * s / (1 - s)) -- radius of the outside corner
	local r = rounding + width / 2
	local d = (laneOff + r) / math.tan(angle / 2)
	local pa, da = a.at(d)
	local pb, db = b.at(d)
	if not pa or not pb then
		return nil
	end
	-- each road's side facing the other leg
	local function toward(dir: Vector3, other: Vector3): Vector3
		local side = dir:Cross(Vector3.yAxis)
		return if side:Dot(other) > 0 then side else -side
	end
	local ra, rb = toward(da, b.dir), toward(db, a.dir)
	local p0, p3 = pa + ra * laneOff, pb + rb * laneOff
	local handle = 4 / 3 * math.tan((math.pi - angle) / 4) * r
	local p1, p2 = p0 - da * handle, p3 - db * handle
	local pts = { p0 + da * 12 }
	local n = math.max(6, math.ceil((math.pi - angle) * r / 6))
	for k = 0, n do
		local t = k / n
		local m = 1 - t
		table.insert(pts, p0 * (m * m * m) + p1 * (3 * m * m * t) + p2 * (3 * m * t * t) + p3 * (t * t * t))
	end
	table.insert(pts, p3 + db * 12)
	return pts
end

return RoadJoins
