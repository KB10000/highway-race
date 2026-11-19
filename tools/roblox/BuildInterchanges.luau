-- Edit-time builder for the beltway interchanges and the connector freeways into the city
-- (docs/design-beltway.md, "Exits and entrances" + "Connector highways: the maze").
-- Run its contents in Studio's Edit DataModel AFTER tools/roblox/BuildHighway.luau (it opens
-- the beltway's outer barriers at every exit and entrance). Not synced by Rojo.
--
-- Every interchange: a two-way cross road bridges over the beltway (30 up); on each
-- carriageway an exit ramp leaves before the bridge and climbs to it, and an entrance ramp
-- comes down from it after the bridge (so you can also turn round). From the bridge a
-- connector freeway rolls up and down across the inside of the loop into one of the city's
-- cross streets; where two connectors cross, the later one flies over the other.
-- Rebuilds Workspace.Nafis.Interchanges. Plain parts (Road / Barrier tags), anchored.
--
-- Abdur 2026-11-17 (map rebuild): the network now comes from ReplicatedStorage.Abdur.MapPlan
-- (the blueprint: 12 exits, 12 radials to the inner ring, both rings, 4 cross links), the
-- freeways are flat (no more rolling humps), exits on straight A's viaduct climb from it, and
-- the barriers open wherever a street or farm lane meets a freeway. Server/MapRebuild requires
-- this module at server start (it still runs in the Edit DataModel too).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Require clones in Edit mode (it caches requires); the real modules at runtime.
local Highway, CityLayout, MapPlan
if RunService:IsRunning() then
	Highway = require(ReplicatedStorage.Shared.Highway) :: any
	CityLayout = require(ReplicatedStorage.Shared.CityLayout) :: any
	MapPlan = require(ReplicatedStorage.Abdur.MapPlan) :: any
else
	local shared = Instance.new("Folder")
	for _, name in { "Highway", "CityLayout" } do
		ReplicatedStorage.Shared[name]:Clone().Parent = shared
	end
	ReplicatedStorage.Abdur.MapPlan:Clone().Parent = shared
	Highway = require(shared.Highway) :: any
	CityLayout = require(shared.CityLayout) :: any
	MapPlan = require(shared.MapPlan) :: any
end
local plan = MapPlan.Get()

local BRIDGE_H = 30
local RAMP_W = 34
local ROAD_W = 60
local DROP = 0.03 -- ramp ends sit this far under the surface they join (no z-fighting)
local STEP = 8 -- spline sample spacing

local LA = Highway.StraightLength
local R = Highway.CurveRadius
local Y0 = Highway.Origin.Y

local root = workspace:WaitForChild("Nafis")
local old = root:FindFirstChild("Interchanges")
if old then
	old:Destroy()
end
local out = Instance.new("Folder")
out.Name = "Interchanges"
out:SetAttribute("Owner", "Nafis")

-- Beltway frame (along, lateral, height) and world frame (x = old lateral, a = old along).
local function bw(along: number, lateral: number, h: number): Vector3
	local p = Highway.Point(along, lateral)
	return Vector3.new(p.X, Y0 + h, p.Z)
end
local function world(x: number, a: number, h: number): Vector3
	local p = Highway.Origin + Highway.Direction * a + Highway.GetRight() * x
	return Vector3.new(p.X, Y0 + h, p.Z)
end

local function spline(points: { Vector3 }): { Vector3 }
	local result = {}
	local n = #points
	for i = 1, n - 1 do
		local p0, p1, p2, p3 = points[math.max(i - 1, 1)], points[i], points[i + 1], points[math.min(i + 2, n)]
		local steps = math.max(1, math.ceil((p2 - p1).Magnitude / STEP))
		for k = 0, steps - 1 do
			local t = k / steps
			local t2, t3 = t * t, t * t * t
			table.insert(
				result,
				0.5
					* (
						(2 * p1)
						+ (p2 - p0) * t
						+ (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
						+ (3 * p1 - p0 - 3 * p2 + p3) * t3
					)
			)
		end
	end
	table.insert(result, points[n])
	return result
end

-- Groups samples into straight pieces (chord sag under 0.25 studs, at most 160 long).
local function pieceRanges(samples: { Vector3 }): { { number } }
	local ranges = {}
	local i = 1
	while i < #samples do
		local j = i + 1
		while j < #samples do
			local c = j + 1
			local a, b = samples[i], samples[c]
			if (b - a).Magnitude > 160 then
				break
			end
			local dir = (b - a).Unit
			local ok = true
			for k = i + 1, c - 1 do
				local v = samples[k] - a
				if (v - dir * v:Dot(dir)).Magnitude > 0.25 then
					ok = false
					break
				end
			end
			if not ok then
				break
			end
			j = c
		end
		table.insert(ranges, { i, j })
		i = j
	end
	return ranges
end

local CONCRETE = Color3.fromRGB(165, 163, 157)
local ASPHALT = Color3.fromRGB(52, 52, 56)
local WHITE = Color3.fromRGB(232, 232, 226)
local YELLOW = Color3.fromRGB(230, 180, 40)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function mark(p: Part)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

-- Places without barriers (junction pads), and points where connectors cross (no piers).
local openZones: { { pos: Vector3, r: number } } = {}
local crossings: { Vector3 } = {}

local function flatDist(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end
local function inOpenZone(p: Vector3): boolean
	for _, z in openZones do
		if flatDist(p, z.pos) < z.r then
			return true
		end
	end
	return false
end
local function nearCrossing(p: Vector3): boolean
	for _, c in crossings do
		if flatDist(p, c) < 70 then
			return true
		end
	end
	return false
end
local function onBeltway(p: Vector3): boolean
	local _, lateral = Highway.Locate(p)
	return lateral > -152 and lateral < 48
end

type Path = {
	name: string,
	points: { Vector3 },
	width: number,
	twoWay: boolean,
	openStart: number,
	openEnd: number,
	endWall: boolean?,
}
local paths: { Path } = {}
local built: { { samples: { Vector3 }, width: number } } = {}

-- Spatial hash of every road's surface samples, built on first use (all paths are known by
-- then): is `point` on another road's surface at about this height?
local surfaceHash: { [string]: { { p: Vector3, half: number, owner: Path } } }? = nil
local HASH_CELL = 24
local function joinsOtherRoad(self: Path, point: Vector3): boolean
	if not surfaceHash then
		local hash = {}
		for _, other in paths do
			for _, p in spline(other.points) do
				local key = `{math.floor(p.X / HASH_CELL)},{math.floor(p.Z / HASH_CELL)}`
				hash[key] = hash[key] or {}
				table.insert(hash[key], { p = p, half = other.width / 2 + 2, owner = other })
			end
		end
		surfaceHash = hash
	end
	local hash = surfaceHash :: any
	local cx, cz = math.floor(point.X / HASH_CELL), math.floor(point.Z / HASH_CELL)
	for dx = -2, 2 do
		for dz = -2, 2 do
			for _, s in hash[`{cx + dx},{cz + dz}`] or {} do
				if s.owner ~= self and math.abs(s.p.Y - point.Y) < 4 then
					if Vector2.new(s.p.X - point.X, s.p.Z - point.Z).Magnitude < s.half then
						return true
					end
				end
			end
		end
	end
	return false
end

-- Is there any other road (at any height) under or over this ground spot? For piers and
-- sign posts, which must never stand in a lane (play-test sweep 2026-11-15).
local function anyRoadAt(self: Path?, point: Vector3, pad: number): boolean
	joinsOtherRoad(paths[1], point) -- builds the hash on first use
	local hash = surfaceHash :: any
	local cx, cz = math.floor(point.X / HASH_CELL), math.floor(point.Z / HASH_CELL)
	for dx = -3, 3 do
		for dz = -3, 3 do
			for _, s in hash[`{cx + dx},{cz + dz}`] or {} do
				if s.owner ~= self and Vector2.new(s.p.X - point.X, s.p.Z - point.Z).Magnitude < s.half + pad then
					return true
				end
			end
		end
	end
	return false
end

local function buildPath(path: Path)
	local folder = Instance.new("Folder")
	folder.Name = path.name
	local samples = spline(path.points)
	table.insert(built, { samples = samples, width = path.width })
	local dist = { 0 }
	for k = 2, #samples do
		dist[k] = dist[k - 1] + (samples[k] - samples[k - 1]).Magnitude
	end
	local total = dist[#samples]
	local W = path.width
	local sincePier = 999
	local ranges = pieceRanges(samples)
	-- Box pieces leave a wedge gap on the outside of every bend (half the width times the turn
	-- between pieces): the play-test sweep found the inner ring's tight ends missing their outer
	-- lane edge. Each piece reaches past its ends by enough to close that wedge.
	local function flatHeading(range: { number }): Vector3
		local v = samples[range[2]] - samples[range[1]]
		local f = Vector3.new(v.X, 0, v.Z)
		return if f.Magnitude > 1e-4 then f.Unit else Vector3.zero
	end
	for index, range in ranges do
		local a, b = samples[range[1]], samples[range[2]]
		local len = (b - a).Magnitude
		if len < 0.05 then
			continue
		end
		local here = flatHeading(range)
		local reach = 0
		for _, other in { ranges[index - 1], ranges[index + 1] } do
			local h = if other then flatHeading(other) else Vector3.zero
			if h ~= Vector3.zero and here ~= Vector3.zero then
				local angle = math.acos(math.clamp(here:Dot(h), -1, 1))
				reach = math.max(reach, W / 2 * math.tan(math.min(angle, 1) / 2))
			end
		end
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, b)
		local road = part(
			folder,
			"Road",
			Vector3.new(W, 1, len + 0.8 + 2 * reach),
			cf * CFrame.new(0, -0.5, 0),
			ASPHALT,
			Enum.Material.Asphalt
		)
		CollectionService:AddTag(road, "Road")
		-- Lines: edges, then a double yellow centre (two-way) or a dashed lane divider.
		for _, x in { -W / 2 + 1.5, W / 2 - 1.5 } do
			mark(
				part(
					folder,
					"EdgeLine",
					Vector3.new(0.45, 0.05, len + 0.8),
					cf * CFrame.new(x, 0.03, 0),
					WHITE,
					Enum.Material.SmoothPlastic
				)
			)
		end
		local dashes = if path.twoWay then { -W / 4, W / 4 } else { 0 }
		if path.twoWay then
			for _, x in { -0.35, 0.35 } do
				mark(
					part(
						folder,
						"CentreLine",
						Vector3.new(0.3, 0.05, len + 0.8),
						cf * CFrame.new(x, 0.03, 0),
						YELLOW,
						Enum.Material.SmoothPlastic
					)
				)
			end
		end
		local z = -len / 2 + 6
		while z < len / 2 - 6 do
			for _, x in dashes do
				mark(
					part(
						folder,
						"LaneDash",
						Vector3.new(0.4, 0.05, 10),
						cf * CFrame.new(x, 0.03, z),
						WHITE,
						Enum.Material.SmoothPlastic
					)
				)
			end
			z += 36
		end
		-- Piers under the raised parts (never in the beltway's lanes or under a crossing).
		local h = mid.Y - Y0
		sincePier += len
		if
			h > 9
			and sincePier >= 64
			and not onBeltway(mid)
			and not nearCrossing(mid)
			and not anyRoadAt(path, mid, 6)
		then
			sincePier = 0
			local height = h - 1.2
			part(
				folder,
				"Pier",
				Vector3.new(W * 0.55, 3, 5),
				CFrame.new(mid.X, Y0 + h - 2.5, mid.Z) * cf.Rotation,
				CONCRETE,
				Enum.Material.Concrete
			)
			part(
				folder,
				"Pier",
				Vector3.new(5, height, 5),
				CFrame.new(mid.X, Y0 + height / 2 - 0.5, mid.Z),
				CONCRETE,
				Enum.Material.Concrete
			)
		end
	end
	-- Barriers: one continuous line per side, following the road's own curve (the old
	-- per-piece barriers left wedge gaps on the outside of every bend; Nafis 2026-11-15).
	-- Open near the merging ends and wherever another road joins at the same height.
	for _, side in { -1, 1 } do
		local pts: { Vector3 } = {}
		local opens: { boolean } = {}
		for i, s in samples do
			local a, b = samples[math.max(i - 1, 1)], samples[math.min(i + 1, #samples)]
			local t = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local right = if t.Magnitude > 1e-4 then t.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
			local q = s + right * side * (W / 2 + 0.75)
			pts[i] = q
			opens[i] = dist[i] < path.openStart
				or dist[i] > total - path.openEnd
				or joinsOtherRoad(path, q)
				or inOpenZone(q)
		end
		local i = 1
		while i <= #pts do
			if opens[i] then
				i += 1
				continue
			end
			local j = i
			while j < #pts and not opens[j + 1] do
				j += 1
			end
			local a = i
			while a < j do
				local b = a + 1
				while b < j do
					local c = b + 1
					local span = pts[c] - pts[a]
					local ok = span.Magnitude < 80
					local dir = span.Unit
					for k = a + 1, c - 1 do
						local v = pts[k] - pts[a]
						if (v - dir * v:Dot(dir)).Magnitude > 0.15 then
							ok = false
							break
						end
					end
					if not ok then
						break
					end
					b = c
				end
				local p, q = pts[a], pts[b]
				local len = (q - p).Magnitude
				if len > 0.05 then
					local barrier = part(
						folder,
						"Barrier",
						Vector3.new(1.5, 3.5, len + 0.6),
						CFrame.lookAt((p + q) / 2, q) * CFrame.new(0, 1.25, 0),
						CONCRETE,
						Enum.Material.Concrete
					)
					CollectionService:AddTag(barrier, "Barrier")
				end
				a = b
			end
			i = j + 1
		end
	end
	if path.endWall then
		local e, before = samples[1], samples[2]
		local cf = CFrame.lookAt(e, before)
		local wall = part(
			folder,
			"EndWall",
			Vector3.new(W + 3, 4, 2),
			cf * CFrame.new(0, 1.5, 1),
			CONCRETE,
			Enum.Material.Concrete
		)
		CollectionService:AddTag(wall, "Barrier")
	end
	folder.Parent = out
end

-- Interchanges: 12 (MapPlan.exits, sorted by along): 5 on each straight + both curve apexes.
type Spec = { along: number, street: number, elevated: boolean, bridgeEnd: number }
local specs: { Spec } = {}
for _, e in plan.exits do
	table.insert(specs, {
		along = e.along,
		street = 0,
		elevated = e.elevated,
		bridgeEnd = if e.elevated then 1100 else 820,
	})
end
table.sort(specs, function(x, y)
	return x.along < y.along
end)
local _ = CityLayout

-- Ramp shapes (Abdur 2026-11-18, "smooth beltway exits"): the heading eases through each turn
-- (smoothstep), so a ramp leaves the beltway exactly along its lane with zero curvature and
-- arrives on the bridge exactly along it. Inside ramps: a straight lead along the lane, then one
-- 90 degree right turn (tightest radius ~190). Outside ramps used to hook round past the bridge's
-- walled outer end (radius ~25, a hole and a 3.5 step at every exit; play-test sweep): now they
-- veer out 60 degrees and sweep 150 degrees back left onto the bridge's outer end (radius ~255).
-- Returns { along, lateral } every ~20 studs from (0, 0), starting along `heading` (radians,
-- 0 = +along, pi/2 = +lateral).
local function easedLine(heading: number, segs: { { number } }): { { number } }
	local a, l, th0 = 0, 0, heading
	local list = { { 0, 0 } }
	local walked = 0
	for _, seg in segs do
		local len, turn = seg[1], math.rad(seg[2])
		local n = math.max(1, math.floor(len))
		local stepLen = len / n
		for i = 0, n - 1 do
			local u = (i + 0.5) / n
			local th = th0 + turn * u * u * (3 - 2 * u)
			a += math.cos(th) * stepLen
			l += math.sin(th) * stepLen
			walked += stepLen
			if walked >= 20 then
				walked = 0
				table.insert(list, { a, l })
			end
		end
		th0 += turn
	end
	if walked > 0 then
		table.insert(list, { a, l })
	end
	return list
end
local INNER_TURN = easedLine(0, { { 445, 90 } }) -- right turn: +along -> +lateral
local OUTER_TURN = easedLine(math.pi, { { 700, 60 }, { 1000, -150 } }) -- -along, out, back in
local OUTER_END = -113 + OUTER_TURN[#OUTER_TURN][2] -- the bridge's outer end (about -278)

local gores: { { along: number, lateral: number, half: number } } = {} -- mainline barrier openings
local signs: { { along: number, south: boolean, exit: number, street: number } } = {}
-- Highway network (world x/a lines): radials, rings and links. CENTRE = (x, a) of the city centre;
-- (MapPlan has the plan; these are its world lines.)
local CENTRE = Vector2.new(R, LA / 2)
local network: { { name: string, kind: string, line: { Vector2 } } } = {}
local bridgePoints: { [number]: { Vector3 } } = {}
local connectors = network -- (older code below reads it)

for index, spec in specs do
	local s = spec.along
	local name = `Exit{index}`
	-- Ramps (beltway frame). North side = +lateral (inside of the loop), south = outer side.
	-- Each ramp is one smooth cubic curve: it leaves the beltway along the road, sweeps round
	-- while it climbs and arrives at the bridge already running along it (Nafis's tests
	-- 2026-11-15: the old ramps ran beside the beltway and whipped 65 degrees onto the bridge).
	local hb = Highway.GetElevation(s) + BRIDGE_H
	-- An exit ramp as { along, lateral } (beltway side first) -> path points with heights: the
	-- beltway's own height (straight A's viaduct) for the first 12%, a smoothstep climb to the
	-- bridge over the middle, level on the bridge for the last 15%. `mirror` turns an exit into
	-- the entry on the other side of the bridge (reflected about `s`, driven the other way).
	-- Also returns how far along the ramp it is clear of the beltway's barrier (`clearAt`) and
	-- the beltway alongs that need their barrier opened.
	local function ramp(line: { { number } }, mirror: boolean): ({ Vector3 }, number, number, number)
		local dist = { 0 }
		for k = 2, #line do
			dist[k] = dist[k - 1] + math.sqrt((line[k][1] - line[k - 1][1]) ^ 2 + (line[k][2] - line[k - 1][2]) ^ 2)
		end
		local total = dist[#line]
		local list, clearAt, lo, hi = {}, 0, math.huge, -math.huge
		for k, q in line do
			local a = if mirror then 2 * s - q[1] else q[1]
			local f = math.clamp((dist[k] / total - 0.12) / 0.73, 0, 1)
			local g = f * f * (3 - 2 * f)
			local h = Highway.GetElevation(a) * (1 - g) + hb * g
			if k <= 2 or k >= #line - 1 then
				h -= DROP
			end
			table.insert(list, bw(a, q[2], h))
			if math.abs(q[2] - line[1][2]) < 75 then
				clearAt = math.max(clearAt, dist[k])
				lo, hi = math.min(lo, a), math.max(hi, a)
			end
		end
		if mirror then
			local reversed = {}
			for k = #list, 1, -1 do
				table.insert(reversed, list[k])
			end
			list = reversed
		end
		return list, clearAt + 30, lo, hi
	end
	-- inside: lead straight along the lane from s - 900, then the turn, ending at (s - 15, 300)
	local tEnd = INNER_TURN[#INNER_TURN]
	local inner = {}
	local leadFrom = s - 900
	local turnFrom = s - 15 - tEnd[1]
	for a = leadFrom, turnFrom - 10, 20 do
		table.insert(inner, { a, 300 - tEnd[2] })
	end
	for _, q in INNER_TURN do
		table.insert(inner, { turnFrom + q[1], 300 - tEnd[2] + q[2] })
	end
	-- outside: from the southbound lane at lateral -113 to (s + 12, OUTER_END), heading in
	local oEnd = OUTER_TURN[#OUTER_TURN]
	local outer = {}
	for _, q in OUTER_TURN do
		table.insert(outer, { s + 12 - oEnd[1] + q[1], -113 + q[2] })
	end
	local nExit, nClear, nLo, nHi = ramp(inner, false)
	local nEntry = ramp(inner, true)
	local sExit, sClear, sLo, sHi = ramp(outer, false)
	local sEntry = ramp(outer, true)
	table.insert(paths, {
		name = name .. "_NorthExit",
		points = nExit,
		width = RAMP_W,
		twoWay = false,
		openStart = nClear,
		openEnd = 0,
	})
	table.insert(paths, {
		name = name .. "_NorthEntry",
		points = nEntry,
		width = RAMP_W,
		twoWay = false,
		openStart = 0,
		openEnd = nClear,
	})
	table.insert(paths, {
		name = name .. "_SouthExit",
		points = sExit,
		width = RAMP_W,
		twoWay = false,
		openStart = sClear,
		openEnd = 0,
	})
	table.insert(paths, {
		name = name .. "_SouthEntry",
		points = sEntry,
		width = RAMP_W,
		twoWay = false,
		openStart = 0,
		openEnd = sClear,
	})
	-- the beltway's outer barrier opens over each ramp's merge (its 256-long pieces go by their middles)
	local nHalf, sHalf = (nHi - nLo) / 2 + 140, (sHi - sLo) / 2 + 140
	table.insert(gores, { along = (nLo + nHi) / 2, lateral = 39, half = nHalf })
	table.insert(gores, { along = 2 * s - (nLo + nHi) / 2, lateral = 39, half = nHalf })
	table.insert(gores, { along = (sLo + sHi) / 2, lateral = Highway.GetSouthboundOffset() - 39, half = sHalf })
	table.insert(gores, { along = 2 * s - (sLo + sHi) / 2, lateral = Highway.GetSouthboundOffset() - 39, half = sHalf })
	table.insert(openZones, { pos = bw(s, 250, BRIDGE_H), r = 75 })
	table.insert(signs, { along = s - 1700, south = false, exit = index, street = spec.street })
	table.insert(signs, { along = s + 1700, south = true, exit = index, street = spec.street })
	-- Cross road: starts where the outer ramps join (no dead-end stub), over the beltway,
	-- down the inside into the radial. On straight A's viaduct the bridge stands on top of it
	-- and comes down further in (MapPlan: the radial starts at lateral 1100 there).
	local cross = {}
	bridgePoints[index] = cross
	-- The outer end is fed end-on by the two outside ramps (no dead-end stub, no end wall); the
	-- way down is one smoothstep from lateral 340 to the radial (no crest kink, 2026-11-18).
	local profile = {
		{ OUTER_END, hb },
		{ OUTER_END + 40, hb },
		{ -150, hb },
		{ -53, hb },
		{ 100, hb },
		{ 250, hb },
		{ 340, hb },
	}
	local downSteps = 14
	for k = 1, downSteps do
		local f = k / downSteps
		table.insert(profile, { 340 + (spec.bridgeEnd - 340) * f, hb * (1 - f * f * (3 - 2 * f)) })
	end
	for _, q in profile do
		table.insert(cross, bw(s, q[1], q[2]))
	end
	table.insert(paths, {
		name = name .. "_Bridge",
		points = cross,
		width = ROAD_W,
		twoWay = true,
		openStart = 0,
		openEnd = 0,
	})
end

-- Freeways from MapPlan (radials, both rings, cross links), all flat at ground level. Two
-- freeways meeting are a junction (barriers open where they overlap); streets and farm lanes
-- (Server/StreetBuilder) open the barriers where they meet a freeway.
for _, road in plan.roads do
	if road.kind == "freeway" then
		local line = {}
		for _, q in road.line do
			table.insert(line, Vector2.new(q[1], q[2]))
		end
		table.insert(network, {
			name = road.name,
			kind = if road.closed then "ring" elseif string.find(road.name, "Link") then "link" else "radial",
			line = line,
		})
	end
end
for _, j in plan.junctions do
	local freeway, other = nil, nil
	for _, r in j.roads do
		local road = plan.roads[r]
		if road.kind == "freeway" then
			freeway = road
		elseif road.kind == "street" or road.kind == "lane" or road.kind == "city" then
			other = road
		end
	end
	if freeway and other then
		-- the street's footprint along the freeway's edge grows as the crossing gets shallower
		local sn = math.max(MapPlan.SinAt(freeway, other, j.x, j.a), 0.25)
		local cs = math.sqrt(1 - sn * sn)
		local r = other.width / 2 / sn + (ROAD_W / 2 + 1) * cs / sn + 12
		table.insert(openZones, { pos = world(j.x, j.a, 0), r = math.sqrt(r * r + (ROAD_W / 2 + 1) ^ 2) })
	end
end
for _, road in network do
	local line = road.line
	local lengths, total = { 0 }, 0
	for k = 2, #line do
		total += (line[k] - line[k - 1]).Magnitude
		lengths[k] = total
	end
	local points = {}
	local d = 0
	local seg = 1
	local step = if road.kind == "ring" then 120 else 140
	while true do
		while seg < #line - 1 and d > lengths[seg + 1] do
			seg += 1
		end
		local t = (d - lengths[seg]) / math.max(lengths[seg + 1] - lengths[seg], 1e-6)
		local p = line[seg]:Lerp(line[seg + 1], math.clamp(t, 0, 1))
		local atEnd = road.kind ~= "ring" and (d < 1 or d >= total - 1)
		table.insert(points, world(p.X, p.Y, -(if atEnd then DROP else 0)))
		if d >= total then
			break
		end
		d = math.min(d + step, total)
	end
	table.insert(paths, {
		name = road.name,
		points = points,
		width = ROAD_W,
		twoWay = true,
		openStart = if road.kind == "radial" then 60 else 0,
		openEnd = 0,
	})
end

-- Clear what's in the way: scenery models near any path, and the beltway's outer barrier at
-- every gore.
local function clearScenery()
	local hash: { [string]: boolean } = {}
	local CELL = 40
	for _, path in paths do
		local pad = path.width / 2 + 14
		for _, p in spline(path.points) do
			for dx = -pad, pad, CELL / 2 do
				for dz = -pad, pad, CELL / 2 do
					hash[`{math.floor((p.X + dx) / CELL)},{math.floor((p.Z + dz) / CELL)}`] = true
				end
			end
		end
	end
	local function blocked(p: Vector3): boolean
		return hash[`{math.floor(p.X / CELL)},{math.floor(p.Z / CELL)}`] == true
	end
	local names = {
		PineTree = true,
		OakTree = true,
		LightPole = true,
		SignGantry = true,
		Overpass = true,
		OfficeTower = true,
		OfficeBlock = true,
	}
	local removed = 0
	local map = root:FindFirstChild("Map")
	if map then
		for _, tile in map:GetChildren() do
			for _, model in tile:GetChildren() do
				local nearExit = false
				if model:IsA("Model") and (model.Name == "Overpass" or model.Name == "SignGantry") then
					-- The big decorative overpasses span the whole road: their centre is never near a
					-- ramp, but their decks were (Exit 4's ramp ran into one, play test 2026-11-15).
					local along = Highway.Locate(model:GetPivot().Position)
					for _, spec in specs do
						if math.abs(Highway.Delta(spec.along, along)) < 1300 then
							nearExit = true
						end
					end
				end
				if model:IsA("Model") and names[model.Name] and (nearExit or blocked(model:GetPivot().Position)) then
					model:Destroy()
					removed += 1
				elseif model:IsA("Model") and model.Name == "Barrier" then
					local along, lateral = Highway.Locate(model:GetPivot().Position)
					for _, g in gores do
						if math.abs(Highway.Delta(g.along, along)) < g.half and math.abs(lateral - g.lateral) < 6 then -- whole merge zone open (Nafis 2026-11-15)
							model:Destroy()
							removed += 1
							break
						end
					end
				end
			end
		end
	end
	local city = root:FindFirstChild("City")
	if city then
		-- Billboards too: roadside billboard poles stood in two outer exit ramps (map fix 2026-11-18)
		for _, group in { "Buildings", "Trees", "Props", "Billboards" } do
			local f = city:FindFirstChild(group)
			if f then
				for _, model in f:GetChildren() do
					local pos = if model:IsA("Model")
						then model:GetPivot().Position
						elseif model:IsA("BasePart") then model.Position
						else nil
					local inWay = pos ~= nil and blocked(pos)
					if not inWay and group == "Billboards" then
						-- a billboard's pivot is its board; its poles can stand in a ramp
						for _, d in model:GetDescendants() do
							if d:IsA("BasePart") and blocked(d.Position) then
								inWay = true
								break
							end
						end
					end
					if inWay then
						model:Destroy()
						removed += 1
					end
				end
			end
		end
	end
	-- Roadside grass strips under any ground-level stretch of road: their top sits 0.07 under
	-- the road surface and flickered through it (Nafis's test 2026-11-15). The big ground
	-- cells under them stay, so the verge still looks green.
	if map then
		local grassParams = OverlapParams.new()
		grassParams.FilterType = Enum.RaycastFilterType.Include
		grassParams.FilterDescendantsInstances = { map }
		for _, path in paths do
			for _, p in spline(path.points) do
				if p.Y - Y0 < 3 then
					for _, part in
						workspace:GetPartBoundsInBox(
							CFrame.new(p),
							Vector3.new(path.width + 10, 3, path.width + 10),
							grassParams
						)
					do
						if part.Name == "Ground" and part.Parent then
							part:Destroy()
							removed += 1
						end
					end
				end
			end
		end
	end
	-- City ground pieces (parks) that stand proud of a connector's city end: cut a corridor
	-- through them (the connector arrives along world X at the street's Z), keeping the rest
	-- of the park (play-test sweep 2026-11-15: a park sat 0.6 above the road).
	local cityGround = city and city:FindFirstChild("Ground")
	if cityGround then
		for _, connector in connectors do
			local last = connector.line[#connector.line]
			local endPos = world(last.X, last.Y, 0)
			local half = ROAD_W / 2 + 4
			for _, piece in cityGround:GetChildren() do
				if piece:IsA("BasePart") and piece.Name == "Park" then
					local lo = piece.Position - piece.Size / 2
					local hi = piece.Position + piece.Size / 2
					local inX = endPos.X < hi.X + 600 and endPos.X + 0 > lo.X - 600
					local inZ = endPos.Z + half > lo.Z and endPos.Z - half < hi.Z
					if inX and inZ then
						for _, band in { { lo.Z, endPos.Z - half }, { endPos.Z + half, hi.Z } } do
							if band[2] - band[1] > 2 then
								local copy = piece:Clone()
								copy.Size = Vector3.new(piece.Size.X, piece.Size.Y, band[2] - band[1])
								copy.Position = Vector3.new(piece.Position.X, piece.Position.Y, (band[1] + band[2]) / 2)
								copy.Parent = cityGround
							end
						end
						piece:Destroy()
						removed += 1
					end
				end
			end
		end
	end
	return removed
end

local removed = clearScenery()
for _, path in paths do
	buildPath(path)
	task.wait()
end

-- HD visuals (tools/blender/interchanges.py -> Assets/Nafis/InterchangesHD/Interchange<n>):
-- placed at each exit's origin (the bridge's middle point, rounded, y = 0); the parts above
-- then become invisible colliders and the painted lines go.
local hdFolder = ReplicatedStorage:FindFirstChild("Assets")
hdFolder = hdFolder and hdFolder:FindFirstChild("Nafis")
hdFolder = hdFolder and hdFolder:FindFirstChild("InterchangesHD")
local hdPlaced = 0
-- Each HD model's origin is what tools/blender/interchanges.py used: the bridge's middle point
-- (exits) or the city centre (the rings and links, "InterchangeNetwork").
local function placeHD(template: Instance, origin: Vector3, folderMatch: (string) -> boolean)
	local model = template:Clone()
	model:PivotTo(CFrame.new(origin))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	model.Parent = out
	hdPlaced += 1
	for _, folder in out:GetChildren() do
		if folder:IsA("Folder") and folderMatch(folder.Name) then
			for _, part in folder:GetChildren() do
				if part.Name == "EdgeLine" or part.Name == "CentreLine" or part.Name == "LaneDash" then
					part:Destroy()
				elseif part:IsA("BasePart") then
					part.Transparency = 1
					part.CastShadow = false
				end
			end
		end
	end
end
for index, spec in specs do
	local template = hdFolder and hdFolder:FindFirstChild(`Interchange{index}`)
	local bridge = out:FindFirstChild(`Exit{index}_Bridge`)
	if template and template:IsA("Model") and bridge then
		local pts = (bridgePoints :: any)[index]
		local mid = pts[math.floor(#pts / 2) + 1]
		placeHD(template, Vector3.new(math.floor(mid.X + 0.5), 0, math.floor(mid.Z + 0.5)), function(name)
			return string.match(name, `^Exit{index}_`) ~= nil
		end)
	end
end
local networkTemplate = hdFolder and hdFolder:FindFirstChild("InterchangeNetwork")
if networkTemplate and networkTemplate:IsA("Model") then
	local centre = world(CENTRE.X, CENTRE.Y, 0)
	placeHD(networkTemplate, Vector3.new(centre.X, 0, centre.Z), function(name)
		return string.match(name, "^Exit") == nil
	end)
end

-- Exit signs beside the outer shoulder, 1,700 before each exit.
for _, sign in signs do
	local dir = Highway.DirectionAt(sign.along) * (if sign.south then -1 else 1)
	local lateral = if sign.south then Highway.GetSouthboundOffset() - 48 else 48
	local base = bw(sign.along, lateral, 0)
	if anyRoadAt(nil, base, 14) then
		continue -- a ramp of another exit runs here: no posts in its lanes
	end
	local folder = Instance.new("Model")
	folder.Name = `ExitSign_{sign.exit}`
	for _, off in { -9, 9 } do
		local post = base + Highway.RightAt(sign.along) * 0 + dir:Cross(Vector3.yAxis) * off
		part(
			folder,
			"Post",
			Vector3.new(1, 18, 1),
			CFrame.new(post + Vector3.new(0, 9, 0)),
			Color3.fromRGB(120, 122, 126),
			Enum.Material.Metal
		)
	end
	local board = part(
		folder,
		"Board",
		Vector3.new(26, 11, 0.6),
		CFrame.lookAt(base + Vector3.new(0, 20, 0), base + Vector3.new(0, 20, 0) - dir),
		Color3.fromRGB(16, 102, 52),
		Enum.Material.SmoothPlastic
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.MaxDistance = 1800
	for k, text in { `EXIT {sign.exit}`, "DOWNTOWN", "1 MILE" } do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.05, 0.06 + (k - 1) * 0.31)
		label.Size = UDim2.fromScale(0.9, 0.28)
		label.FontFace = Font.new("rbxasset://fonts/families/Arimo.json", Enum.FontWeight.Bold)
		label.Text = text
		label.TextColor3 = Color3.fromRGB(245, 245, 240)
		label.TextScaled = true
		label.Parent = gui
	end
	gui.Parent = board
	folder.Parent = out
end

-- Path data for tools/blender/interchanges.py (save the StringValue to tools/blender/data/interchanges.json).
do
	local data = { paths = {}, openZones = {}, crossings = {} }
	local function r3(v: number): number
		return math.floor(v * 1000 + 0.5) / 1000
	end
	for _, path in paths do
		local pts = {}
		for _, q in path.points do
			table.insert(pts, { r3(q.X), r3(q.Y), r3(q.Z) })
		end
		table.insert(data.paths, {
			name = path.name,
			width = path.width,
			twoWay = path.twoWay,
			openStart = path.openStart,
			openEnd = path.openEnd,
			endWall = path.endWall == true,
			points = pts,
		})
	end
	for _, c in crossings do
		table.insert(data.crossings, { c.X, c.Y, c.Z })
	end
	local holder = Instance.new("StringValue")
	holder.Name = "InterchangePathData"
	holder.Value = game:GetService("HttpService"):JSONEncode(data)
	holder.Parent = out
end
out.Parent = root
return `Built {#specs} interchanges ({hdPlaced} HD), {#paths} roads, {#crossings} flyovers; cleared {removed}; {#out:GetDescendants()} instances`
