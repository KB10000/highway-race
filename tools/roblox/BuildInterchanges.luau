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

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Require clones (Edit mode caches requires).
local shared = Instance.new("Folder")
for _, name in { "Highway", "CityLayout" } do
	ReplicatedStorage.Shared[name]:Clone().Parent = shared
end
local Highway = require(shared.Highway) :: any
local CityLayout = require(shared.CityLayout) :: any

local BRIDGE_H = 30
local RAMP_W = 34
local ROAD_W = 60
local DROP = 0.03 -- ramp ends sit this far under the surface they join (no z-fighting)
local FLY_H = 46 -- flyover height where two connectors cross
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
local function toXA(p: Vector3): (number, number)
	local rel = p - Highway.Origin
	return rel:Dot(Highway.GetRight()), rel:Dot(Highway.Direction)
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
	for _, range in pieceRanges(samples) do
		local a, b = samples[range[1]], samples[range[2]]
		local len = (b - a).Magnitude
		if len < 0.05 then
			continue
		end
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, b)
		local road = part(
			folder,
			"Road",
			Vector3.new(W, 1, len + 0.8),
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
			opens[i] = dist[i] < path.openStart or dist[i] > total - path.openEnd or joinsOtherRoad(path, q)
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

-- Interchanges: on straight B opposite the city's cross streets, plus one on each curve apex.
local function bAlong(a: number): number
	return Highway.StraightBStart + (LA - a)
end
local cityX = CityLayout.AvenueX("E", CityLayout.Avenues - 1) + CityLayout.StreetWidth / 2 -- outer kerb
type Spec = { along: number, street: number, via: { { number } }? }
-- World plan (Nafis approved 2026-11-15, https://claude.ai/artifact/WNFXaRjmAb2vZGCsXLR2Du):
-- the city goes to the centre of the beltway (x 6000, a 15000). Exits on straight B and the
-- two curve apexes now; the 5 straight-A exits come when the old city moves (task 5).
local specs: { Spec } = {
	{ along = Highway.Curve2Start + math.pi * R / 2, street = 0 },
	{ along = bAlong(3500), street = 0 },
	{ along = bAlong(9000), street = 0 },
	{ along = bAlong(15000), street = 0 },
	{ along = bAlong(21000), street = 0 },
	{ along = bAlong(26500), street = 0 },
	{ along = Highway.Curve1Start + math.pi * R / 2, street = 0 },
}
table.sort(specs, function(x, y)
	return x.along < y.along
end)

local gores: { { along: number, lateral: number } } = {} -- mainline barrier openings
local signs: { { along: number, south: boolean, exit: number, street: number } } = {}
-- Highway network (world x/a lines): radials, rings and links. CENTRE = (x, a) of the city centre;
-- INNER / MIDDLE = ring half-lengths (X = along the long axis, Y = across).
local CENTRE = Vector2.new(R, LA / 2)
local INNER = Vector2.new(6100, 1950)
local MIDDLE = Vector2.new(11800, 3850)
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
	local function ramp(
		a0: number,
		l0: number,
		da0: number,
		dl0: number,
		a3: number,
		l3: number,
		da3: number,
		dl3: number,
		climbing: boolean
	): { Vector3 }
		local r1 = 0.6 * math.abs(a3 - a0)
		local r2 = 0.8 * math.abs(l3 - l0)
		if not climbing then
			r1, r2 = 0.8 * math.abs(l3 - l0), 0.6 * math.abs(a3 - a0)
		end
		local c1a, c1l = a0 + da0 * r1, l0 + dl0 * r1
		local c2a, c2l = a3 - da3 * r2, l3 - dl3 * r2
		local list = {}
		local steps = 16
		for k = 0, steps do
			local t = k / steps
			local u = 1 - t
			local a = a0 * u * u * u + c1a * 3 * u * u * t + c2a * 3 * u * t * t + a3 * t * t * t
			local l = l0 * u * u * u + c1l * 3 * u * u * t + c2l * 3 * u * t * t + l3 * t * t * t
			local f = if climbing then (t - 0.25) / 0.55 else 1 - (t - 0.2) / 0.55
			f = math.clamp(f, 0, 1)
			local h = BRIDGE_H * f * f * (3 - 2 * f)
			if k <= 1 or k >= steps - 1 then
				h -= DROP
			end
			table.insert(list, bw(a, l, h))
		end
		return list
	end
	local nExit = ramp(s - 900, 31, 1, 0, s - 15, 300, 0, 1, true)
	local nEntry = ramp(s + 15, 300, 0, -1, s + 900, 31, 1, 0, false)
	local sExit = ramp(s + 900, -113, -1, 0, s, -300, 0, 1, true)
	local sEntry = ramp(s, -300, 0, -1, s - 900, -113, -1, 0, false)
	table.insert(
		paths,
		{ name = name .. "_NorthExit", points = nExit, width = RAMP_W, twoWay = false, openStart = 520, openEnd = 0 }
	)
	table.insert(
		paths,
		{ name = name .. "_NorthEntry", points = nEntry, width = RAMP_W, twoWay = false, openStart = 0, openEnd = 520 }
	)
	table.insert(
		paths,
		{ name = name .. "_SouthExit", points = sExit, width = RAMP_W, twoWay = false, openStart = 520, openEnd = 0 }
	)
	table.insert(
		paths,
		{ name = name .. "_SouthEntry", points = sEntry, width = RAMP_W, twoWay = false, openStart = 0, openEnd = 520 }
	)
	table.insert(gores, { along = s - 620, lateral = 39 })
	table.insert(gores, { along = s + 620, lateral = 39 })
	table.insert(gores, { along = s + 620, lateral = Highway.GetSouthboundOffset() - 39 })
	table.insert(gores, { along = s - 620, lateral = Highway.GetSouthboundOffset() - 39 })
	table.insert(openZones, { pos = bw(s, 250, BRIDGE_H), r = 75 })
	table.insert(openZones, { pos = bw(s, -338, BRIDGE_H), r = 75 })
	table.insert(signs, { along = s - 1700, south = false, exit = index, street = spec.street })
	table.insert(signs, { along = s + 1700, south = true, exit = index, street = spec.street })
	-- Cross road: starts where the outer ramps join (no dead-end stub), over the beltway,
	-- down the inside into the connector.
	local cross = {}
	bridgePoints[index] = cross
	for _, q in
		{
			{ -360, BRIDGE_H },
			{ -300, BRIDGE_H },
			{ -250, BRIDGE_H },
			{ -53, BRIDGE_H },
			{ 100, BRIDGE_H },
			{ 250, BRIDGE_H },
			{ 340, BRIDGE_H },
			{ 450, 24 },
			{ 640, 8 },
			{ 820, 0 },
		}
	do
		table.insert(cross, bw(s, q[1], q[2]))
	end
	table.insert(paths, {
		name = name .. "_Bridge",
		points = cross,
		width = ROAD_W,
		twoWay = true,
		openStart = 0,
		openEnd = 0,
		endWall = true,
	})
	-- Radial freeway (world x/a): from the bridge's inner end straight in to a ring.
	local sx, sa = toXA(cross[#cross])
	local ix, ia = toXA(cross[#cross] + Highway.RightAt(s))
	local p0 = Vector2.new(sx, sa)
	local d0 = (Vector2.new(ix, ia) - p0).Unit
	local target: Vector2
	if math.abs(d0.Y) > 0.9 then
		-- curve apex: along the long axis to the inner ring's end
		target = Vector2.new(CENTRE.X, CENTRE.Y + (if d0.Y > 0 then -INNER.X else INNER.X))
	else
		local ring = if math.abs(sa - CENTRE.Y) < INNER.X - 200 then INNER else MIDDLE
		local k = math.sqrt(math.max(0, 1 - ((sa - CENTRE.Y) / ring.X) ^ 2))
		target = Vector2.new(CENTRE.X + math.sign(sx - CENTRE.X) * ring.Y * k, sa)
	end
	local overshoot = target + (target - p0).Unit * 25 -- runs onto the ring so the junction joins
	table.insert(network, { name = name .. "_Radial", kind = "radial", line = { p0, overshoot } })
end

-- Rings round the city centre: inner (round downtown) and middle (through the towns).
local function ellipse(rx: number, ry: number): { Vector2 }
	local line = {}
	local steps = 120
	for k = 0, steps do
		local t = k / steps * math.pi * 2
		table.insert(line, Vector2.new(CENTRE.X + ry * math.sin(t), CENTRE.Y + rx * math.cos(t)))
	end
	return line
end
table.insert(network, { name = "InnerRing", kind = "ring", line = ellipse(INNER.X, INNER.Y) })
table.insert(network, { name = "MiddleRing", kind = "ring", line = ellipse(MIDDLE.X, MIDDLE.Y) })

-- Cross links between neighbouring radials (world x, a), each ending 25 studs past the radial's
-- centre line so it joins it. Two of them cut across the middle ring on flyovers.
local function link(name: string, a: Vector2, b: Vector2, bow: Vector2)
	local line = {}
	for k = 0, 40 do
		local t = k / 40
		local u = 1 - t
		local c = (a + b) / 2 + bow
		table.insert(line, a * (u * u) + c * (2 * u * t) + b * (t * t))
	end
	local function extend(p: Vector2, q: Vector2): Vector2
		return p + (p - q).Unit * 25
	end
	line[1] = extend(line[1], line[2])
	line[#line] = extend(line[#line], line[#line - 1])
	table.insert(network, { name = name, kind = "link", line = line })
end
link("Link_3500_9000", Vector2.new(10600, 3500), Vector2.new(10600, 9000), Vector2.new(500, 0))
link("Link_21000_26500", Vector2.new(10600, 21000), Vector2.new(10600, 26500), Vector2.new(500, 0))
link("Link_9000_15000", Vector2.new(7400, 9000), Vector2.new(10600, 15000), Vector2.new(0, 0))
link("Link_15000_21000", Vector2.new(10600, 15000), Vector2.new(7400, 21000), Vector2.new(0, 0))
link("Link_ApexW", Vector2.new(CENTRE.X, 800), Vector2.new(10000, 3500), Vector2.new(1200, -900))
link("Link_ApexE", Vector2.new(CENTRE.X, 29200), Vector2.new(10000, 26500), Vector2.new(1200, 900))

-- Where roads meet: radial x ring and link x radial are junctions (both roads flat, at grade,
-- barriers open: you can turn); link x ring is a flyover (the link goes over).
local function segIntersect(p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2): Vector2?
	local d = (p2.X - p1.X) * (p4.Y - p3.Y) - (p2.Y - p1.Y) * (p4.X - p3.X)
	if math.abs(d) < 1e-6 then
		return nil
	end
	local t = ((p3.X - p1.X) * (p4.Y - p3.Y) - (p3.Y - p1.Y) * (p4.X - p3.X)) / d
	local u = ((p3.X - p1.X) * (p2.Y - p1.Y) - (p3.Y - p1.Y) * (p2.X - p1.X)) / d
	if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
		return p1 + (p2 - p1) * t
	end
	return nil
end
local junctionsAt: { [number]: { Vector2 } } = {}
local overAt: { [number]: { Vector2 } } = {}
for i = 1, #network do
	junctionsAt[i], overAt[i] = {}, {}
end
local junctionCount = 0
for i = 1, #network do
	for j = i + 1, #network do
		local ni, nj = network[i], network[j]
		local kinds = { [ni.kind] = true, [nj.kind] = true }
		local isFlyover = kinds.link and kinds.ring
		local li, lj = ni.line, nj.line
		for a = 1, #li - 1 do
			for b = 1, #lj - 1 do
				local hit = segIntersect(li[a], li[a + 1], lj[b], lj[b + 1])
				if hit then
					if isFlyover then
						local over = if ni.kind == "link" then i else j
						table.insert(overAt[over], hit)
						table.insert(crossings, world(hit.X, hit.Y, 0))
					else
						table.insert(junctionsAt[i], hit)
						table.insert(junctionsAt[j], hit)
						junctionCount += 1
					end
				end
			end
		end
	end
end
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
for i, road in network do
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
		local h = 0
		if road.kind ~= "ring" then
			-- rolling hills between junctions, 0..22 (links a little gentler)
			local amp = if road.kind == "link" then 7 else 11
			h = (amp - amp * math.cos(d / 1900 * math.pi * 2)) * smooth(d / 600) * smooth((total - d) / 600)
		end
		for _, c in junctionsAt[i] do
			h *= smooth(((p - c).Magnitude - 150) / 350)
		end
		for _, c in overAt[i] do
			h = math.max(h, FLY_H * smooth(1 - ((p - c).Magnitude - 120) / 480))
		end
		local atEnd = road.kind ~= "ring" and (d < 1 or d >= total - 1)
		table.insert(points, world(p.X, p.Y, h - (if atEnd then DROP else 0)))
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
						if math.abs(Highway.Delta(g.along, along)) < 440 and math.abs(lateral - g.lateral) < 6 then -- whole merge zone open (Nafis 2026-11-15)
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
		for _, group in { "Buildings", "Trees", "Props" } do
			local f = city:FindFirstChild(group)
			if f then
				for _, model in f:GetChildren() do
					local pos = if model:IsA("Model")
						then model:GetPivot().Position
						elseif model:IsA("BasePart") then model.Position
						else nil
					if pos and blocked(pos) then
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
