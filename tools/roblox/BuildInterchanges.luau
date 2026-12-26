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
-- Springfield-style flyover stacks at the freeway crossroads (tools/roblox/Flyovers).
local flyModule = (if script then script.Parent:FindFirstChild("Flyovers") else nil)
	or game:GetService("ServerStorage").NafisTools.Flyovers
local Flyovers = require(if RunService:IsRunning() then flyModule else flyModule:Clone()) :: any
local fly = Flyovers.Design(plan)
-- Clean joins (tools/roblox/RoadJoins, Abdur 2026-12-26): one surface, one set of lines per join.
local joinsModule = (if script then script.Parent:FindFirstChild("RoadJoins") else nil)
	or game:GetService("ServerStorage").NafisTools.RoadJoins
local RoadJoins = require(if RunService:IsRunning() then joinsModule else joinsModule:Clone()) :: any

local BRIDGE_H = 30
local RAMP_W = 34
local ROAD_W = 60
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
local function planX(p: Vector3): number
	local d = p - Highway.Origin
	return Vector3.new(d.X, 0, d.Z):Dot(Highway.GetRight())
end
local function planA(p: Vector3): number
	local d = p - Highway.Origin
	return Vector3.new(d.X, 0, d.Z):Dot(Highway.Direction)
end

local function spline(points: { Vector3 }): { Vector3 }
	local result = {}
	local n = #points
	-- a ring runs on smoothly through its seam (it had a kink there: crossed lines, a slit in the rail)
	local closed = RoadJoins.Closed(points)
	for i = 1, n - 1 do
		local p1, p2 = points[i], points[i + 1]
		local p0 = if i > 1 then points[i - 1] elseif closed then points[n - 1] else p1
		local p3 = if i + 2 <= n then points[i + 2] elseif closed then points[2] else p2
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
-- Where the road is tucked under another one (`drop`) the heights are followed to 0.01, so no piece
-- cuts up through the surface above it.
local function pieceRanges(samples: { Vector3 }, drop: { number }): { { number } }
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
			-- on a climbing bend two pieces meet at different heights along the edge: slope x turn x half
			-- the width x 2 (0.37 studs on Exit 6's ring overpass); shorter pieces keep it under 0.1
			local first, last = samples[i + 1] - a, b - samples[c - 1]
			local cross = first.X * last.Z - first.Z * last.X
			local turn = math.abs(cross) / math.max(first.Magnitude * last.Magnitude, 1e-6)
			local ok = math.abs(dir.Y) * turn * ROAD_W / 2 < 0.1
			for k = i + 1, c - 1 do
				if not ok then
					break
				end
				local v = samples[k] - a
				local off = v - dir * v:Dot(dir)
				local rise = if drop[k] ~= 0 or drop[i] ~= 0 or drop[c] ~= 0 then 0.01 else 0.2
				if off.Magnitude > 0.25 or math.abs(off.Y) > rise then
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
-- One road colour everywhere: the average of the beltway deck's own asphalt texture, over the
-- MaterialVariant "HighwayAsphalt" (MaterialService: that deck's normal and roughness maps).
local ASPHALT = Color3.fromRGB(31, 30, 30)
local ASPHALT_VARIANT = "HighwayAsphalt"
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
	if material == Enum.Material.Asphalt then
		p.MaterialVariant = ASPHALT_VARIANT
	end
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
-- `out`: the zone only opens the side of the freeway its street comes from.
local openZones: { { pos: Vector3, r: number, out: Vector3 } } = {}
local crossings: { Vector3 } = {}

local function flatDist(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end
local function inOpenZone(p: Vector3): boolean
	for _, z in openZones do
		if flatDist(p, z.pos) < z.r and (p - z.pos):Dot(z.out) > -20 then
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

-- The beltway's two outer barrier lines (Map/BuildHighway: carriageway edge + 1), and how high a
-- ramp must be above the lanes before the beltway barrier runs on under it.
local BELT_INNER = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth + 1 -- 39, inside of the loop
local BELT_OUTER = Highway.GetSouthboundOffset() - BELT_INNER -- -121, outside of the loop
local UNDER_RAMP = 4.5 -- barrier top 3.4 + the ramp slab
local RAMP_RAIL_H = 6 -- a ramp's deck-side barrier starts once it is this far above the lanes
-- Is this ramp-edge point on the beltway's deck at about lane height? There the ramp is still a
-- lane of the beltway, so its barrier stays open (Abdur 2026-11-21, "no fence at the sides": the
-- ramps used to stay open for their whole merge, and so did the beltway beside them).
local function onDeck(p: Vector3): boolean
	local along, lateral = Highway.Locate(p)
	return lateral > BELT_OUTER -- (exactly the barrier line: rampOpenings opens the beltway's there)
		and lateral < BELT_INNER
		and p.Y - (Y0 + Highway.GetElevation(along)) < RAMP_RAIL_H
end

type Path = {
	name: string,
	points: { Vector3 },
	width: number,
	twoWay: boolean,
	openStart: number,
	openEnd: number,
	endWall: boolean?,
	deckAware: boolean?, -- a beltway ramp: its barriers open only while on the beltway's deck
	rank: number, -- where roads overlap the lower rank is on top (RoadJoins)
	corner: boolean?, -- the rounded corner of a junction: no lane dashes, not on the map
	road: any, -- its RoadJoins road (samples with the final heights)
}
local paths: { Path } = {}
local joins: any = nil -- RoadJoins over every path, made once all paths are known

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

-- Every road's rails and edge lines are cut on their own, so where one road hands over to the next
-- their ends could miss by up to 1.4 studs. They are kept here and joined up before any is built.
type Run = { pts: { Vector3 }, build: ({ Vector3 }) -> (), joined: boolean? }
local railRuns: { Run }, edgeRuns: { Run } = {}, {}

local function buildPath(path: Path)
	local folder = Instance.new("Folder")
	folder.Name = path.name
	if path.deckAware then
		folder:SetAttribute("BesideLane", 0) -- clear of the beltway's lane already: Nafis's EntryRamps moves it 0
	end
	local samples = path.road.samples
	local W = path.width
	local sincePier = 999
	local ranges = path.road.ranges
	-- Box pieces leave a wedge gap on the outside of every bend (half the width times the turn
	-- between pieces): the play-test sweep found the inner ring's tight ends missing their outer
	-- lane edge. Each piece reaches past its ends by enough to close that wedge.
	local function flatHeading(range: { number }): Vector3
		local v = samples[range[2]] - samples[range[1]]
		local f = Vector3.new(v.X, 0, v.Z)
		return if f.Magnitude > 1e-4 then f.Unit else Vector3.zero
	end
	local closed = RoadJoins.Closed(samples)
	for index, range in ranges do
		local a, b = samples[range[1]], samples[range[2]]
		local len = (b - a).Magnitude
		if len < 0.05 then
			continue
		end
		local here = flatHeading(range)
		local reach = 0
		local before = ranges[index - 1] or (if closed then ranges[#ranges] else nil)
		local after = ranges[index + 1] or (if closed then ranges[1] else nil)
		for _, other in { before or range, after or range } do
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
		-- Piers under the raised parts (never in the beltway's lanes or under a crossing).
		local h = mid.Y - Y0
		sincePier += len
		if
			h > 9
			and sincePier >= 64
			and not onBeltway(mid)
			and not nearCrossing(mid)
			and not anyRoadAt(path, mid, 6)
			and not Flyovers.PierBlocked(fly, planX(mid), planA(mid))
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
	-- Lines: edges, then a double yellow centre and lane dashes (two-way) or one dashed divider.
	-- They follow the road's own curve in one run and stop where they meet another road.
	-- (edge lines wait in `edgeRuns` until every road's ends are known: finishRuns)
	local function stripe(pts: { Vector3 }, name: string, width: number, color: Color3)
		for _, piece in RoadJoins.Chords(pts, 0.2, 0.025, 400) do
			local p, q = piece[1], piece[2]
			mark(
				part(
					folder,
					name,
					Vector3.new(width, 0.05, (q - p).Magnitude + 0.1),
					CFrame.lookAt((p + q) / 2, q) * CFrame.new(0, 0.03, 0),
					color,
					Enum.Material.SmoothPlastic
				)
			)
		end
	end
	-- `length` long marks every `every` studs along the line, each only where `show` holds at both ends
	local function dashes(
		pts: { Vector3 },
		length: number,
		every: number,
		width: number,
		show: (Vector3, Vector3) -> boolean
	)
		local seg, walked = 1, 0
		local function at(d: number): Vector3?
			while seg < #pts do
				local len = (pts[seg + 1] - pts[seg]).Magnitude
				if d <= walked + len and len > 1e-4 then
					return pts[seg]:Lerp(pts[seg + 1], (d - walked) / len)
				end
				walked += len
				seg += 1
			end
			return nil
		end
		local d = 4
		while true do
			local p = at(d)
			local q = at(d + length)
			if not p or not q then
				break
			end
			local dir = (q - p).Unit
			if show(p, dir) and show(q, dir) then
				stripe({ p, q }, "LaneDash", width, WHITE)
			end
			d += every
		end
	end
	for _, side in { -1, 1 } do
		local edge = joins.Offset(path.road, side * (W / 2 - RoadJoins.LINE_INSET))
		for _, run in
			RoadJoins.Runs(edge, function(p)
				return joins.EdgeVisible(path.road, p)
			end)
		do
			if #run >= 2 then
				table.insert(edgeRuns, {
					pts = run,
					build = function(pts)
						stripe(pts, "EdgeLine", 0.45, WHITE)
					end,
				})
			end
		end
		if not path.corner then
			dashes(edge, 4, 12, 0.45, function(p, dir)
				return joins.InnerVisible(path.road, p) and joins.AtMouth(path.road, p, dir)
			end)
		end
	end
	local function clear(p: Vector3): boolean
		return joins.InnerVisible(path.road, p)
	end
	if path.twoWay then
		for _, x in { -0.35, 0.35 } do
			for _, run in RoadJoins.Runs(joins.Offset(path.road, x), clear) do
				stripe(run, "CentreLine", 0.3, YELLOW)
			end
		end
	end
	if not path.corner then
		for _, x in if path.twoWay then { -W / 4, W / 4 } else { 0 } do
			dashes(joins.Offset(path.road, x), 10, 36, 0.4, clear)
		end
	end
	-- Barriers: one continuous line per side, following the road's own curve (the old
	-- per-piece barriers left wedge gaps on the outside of every bend; Nafis 2026-11-15).
	-- Open wherever another road joins at the same height, cut exactly at its edge.
	for _, side in { -1, 1 } do
		local pts: { Vector3 } = {}
		for i, s in samples do
			local a, b = RoadJoins.Around(samples, i)
			local t = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local right = if t.Magnitude > 1e-4 then t.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
			pts[i] = s + right * side * (W / 2 + RoadJoins.BARRIER_OFF)
		end
		for _, run in
			RoadJoins.Runs(pts, function(p)
				return not (joins.BarrierOpen(path.road, p) or inOpenZone(p) or (path.deckAware == true and onDeck(p)))
			end)
		do
			table.insert(railRuns, {
				pts = run,
				build = function(pts)
					for _, piece in RoadJoins.Chords(pts, 0.2, 0.2, 160, 6) do
						local p, q = piece[1], piece[2]
						local barrier = part(
							folder,
							"Barrier",
							Vector3.new(1.5, 3.5, (q - p).Magnitude + 0.6),
							CFrame.lookAt((p + q) / 2, q) * CFrame.new(0, 1.25, 0),
							CONCRETE,
							Enum.Material.Concrete
						)
						CollectionService:AddTag(barrier, "Barrier")
					end
				end,
			})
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
-- A ramp starts tucked under the beltway's outer lane, its own edge line exactly on the beltway's,
-- and slides out from there: the lane opens gradually and the lines part from one point
-- (Abdur 2026-12-26). LANE_START is that centre, measured from the middle of the carriageway.
local BELT_LINE = Highway.GetRoadWidth() / 2 - 0.5 -- the deck's painted edge line
local BELT_DECK = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth
local LANE_START = BELT_LINE - (RAMP_W / 2 - RoadJoins.LINE_INSET)
local BESIDE = BELT_DECK + RAMP_W / 2 + 3.5 -- inside ramps then run beside the deck, clear of it
local SLIDE = 460 -- length of that slide
local OUTER_START = Highway.GetSouthboundOffset() - LANE_START
local OUTER_END = OUTER_START + OUTER_TURN[#OUTER_TURN][2] -- the bridge's outer end (about -260)

-- Beltway barrier openings: every spot where a ramp's surface crosses one of the beltway's outer
-- barrier lines at lane height (`low` = the ramp's own first or last point, where it starts or
-- ends on the lanes; `centre` = the ramp's centre lateral). Only these stretches of the beltway
-- barrier are cut (clearScenery). The outer ramps veer away while still level, so only the very
-- end of a ramp may get a mouth cap: anywhere else a cap would cross the ramp.
type Opening = { line: number, along: number }
local openings: { Opening } = {}
-- The mouth of a ramp in the beltway's edge: `from` where the ramp starts, `tip` where its left edge
-- line leaves the beltway's, `to` where that line is off the deck (carriageway: +1 north, -1 south).
type Mouth = { side: number, from: number, tip: number, to: number }
local mouths: { Mouth } = {}
local function rampOpenings(points: { Vector3 }, side: number, exit: boolean)
	local samples = spline(points)
	local mouth: Mouth? = nil
	for k = if exit then 1 else #samples - 1, if exit then #samples - 1 else 1, if exit then 1 else -1 do
		for step = 0, 3 do
			local u = if exit then step / 4 else 1 - step / 4
			local p = samples[k]:Lerp(samples[k + 1], u)
			local along, lateral = Highway.Locate(p)
			local h = p.Y - (Y0 + Highway.GetElevation(along))
			for _, line in { BELT_INNER, BELT_OUTER } do
				if h < UNDER_RAMP and math.abs(lateral - line) < RAMP_W / 2 + RoadJoins.BARRIER_OFF then
					table.insert(openings, { line = line, along = along })
				end
			end
			local v = if side > 0 then lateral else Highway.GetSouthboundOffset() - lateral
			local left = v - (RAMP_W / 2 - RoadJoins.LINE_INSET)
			local m = mouth or { side = side, from = along, tip = along, to = along }
			mouth = m
			if h < 1 and m.to == m.tip and left < BELT_LINE then
				m.tip = along
				m.to = along
			elseif h < 1 and left < BELT_DECK + 0.5 then
				m.to = along
			end
		end
	end
	if mouth then
		table.insert(mouths, mouth)
	end
end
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
	-- beltway's own height until the whole ramp is clear of its deck, one smoothstep climb, and level
	-- with the bridge before it touches it (or the ramp beside it, on the outside). `mirror` turns an
	-- exit into the entry on the other side of the bridge (reflected about `s`, driven the other way).
	local function ramp(line: { { number } }, side: number, levelFor: number, mirror: boolean): { Vector3 }
		local dist = { 0 }
		for k = 2, #line do
			dist[k] = dist[k - 1] + math.sqrt((line[k][1] - line[k - 1][1]) ^ 2 + (line[k][2] - line[k - 1][2]) ^ 2)
		end
		local total = dist[#line]
		local from, to = 0, total - levelFor
		for k, q in line do
			local v = if side > 0 then q[2] else Highway.GetSouthboundOffset() - q[2]
			if v - RAMP_W / 2 < BELT_DECK + 1.5 then
				from = dist[k]
			else
				break
			end
		end
		from += 20
		local list = {}
		for k, q in line do
			local a = if mirror then 2 * s - q[1] else q[1]
			local f = math.clamp((dist[k] - from) / (to - from), 0, 1)
			local g = f * f * (3 - 2 * f)
			table.insert(list, bw(a, q[2], Highway.GetElevation(a) * (1 - g) + hb * g))
		end
		if mirror then
			local reversed = {}
			for k = #list, 1, -1 do
				table.insert(reversed, list[k])
			end
			list = reversed
		end
		return list
	end
	-- inside: slide out from under the beltway's lane, run beside it, then the turn, ending on the
	-- bridge's near lane (s - 13: the ramp's outer edge is the bridge's own edge)
	local tEnd = INNER_TURN[#INNER_TURN]
	local inner = {}
	local leadFrom = s - 1000
	local turnFrom = s - 13 - tEnd[1]
	for a = leadFrom, turnFrom - 10, 20 do
		local u = math.clamp((a - leadFrom) / SLIDE, 0, 1)
		table.insert(inner, { a, LANE_START + (BESIDE - LANE_START) * u * u * (3 - 2 * u) })
	end
	for _, q in INNER_TURN do
		table.insert(inner, { turnFrom + q[1], BESIDE + q[2] })
	end
	-- outside: from under the southbound outer lane to (s + 13, OUTER_END), heading in, and a little
	-- way on under the bridge's end
	local oEnd = OUTER_TURN[#OUTER_TURN]
	local outer = {}
	for _, q in OUTER_TURN do
		table.insert(outer, { s + 13 - oEnd[1] + q[1], OUTER_START + q[2] })
	end
	table.insert(outer, { s + 13, OUTER_END + 14 })
	-- Ramp barriers open only while the ramp is a lane on the beltway's deck (deckAware); the
	-- beltway's outer barrier opens only where a ramp crosses it at lane height.
	for _, r in
		{
			{ "_NorthExit", ramp(inner, 1, 160, false), 1, true },
			{ "_NorthEntry", ramp(inner, 1, 160, true), 1, false },
			{ "_SouthExit", ramp(outer, -1, 240, false), -1, true },
			{ "_SouthEntry", ramp(outer, -1, 240, true), -1, false },
		}
	do
		table.insert(
			paths,
			{
				name = name .. r[1],
				points = r[2],
				width = RAMP_W,
				twoWay = false,
				openStart = 0,
				openEnd = 0,
				deckAware = true,
				rank = 10,
			} :: Path
		)
		rampOpenings(r[2], r[3], r[4])
	end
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
	table.insert(
		paths,
		{
			name = name .. "_Bridge",
			points = cross,
			width = ROAD_W,
			twoWay = true,
			openStart = 0,
			openEnd = 0,
			rank = 1,
		} :: Path
	)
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
-- Where streets and lanes meet the freeways: one entry per street arm that really exists (a T has
-- one, a crossing two), so the barrier and the edge line open only on that side, only as wide as
-- the asphalt (Abdur 2026-12-26: they opened on both sides, a gap onto the grass behind every T).
local streetMouths = {}
do
	local function distTo(road: any, x: number, a: number): (number, number, number)
		local best, bx, ba = math.huge, x, a
		for k = 1, #road.line - 1 do
			local p, q = road.line[k], road.line[k + 1]
			local dx, da = q[1] - p[1], q[2] - p[2]
			local t = math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / math.max(dx * dx + da * da, 1e-9), 0, 1)
			local cx, ca = p[1] + dx * t, p[2] + da * t
			local d = math.sqrt((cx - x) ^ 2 + (ca - a) ^ 2)
			if d < best then
				best, bx, ba = d, cx, ca
			end
		end
		return best, bx, ba
	end
	for _, j in plan.junctions do
		local freeways, others = {}, {}
		for _, r in j.roads do
			local road = plan.roads[r]
			if road.kind == "freeway" then
				table.insert(freeways, road)
			elseif road.kind == "street" or road.kind == "lane" or road.kind == "city" then
				table.insert(others, road)
			end
		end
		for _, road in if #freeways > 0 then others else {} do
			local line = road.line
			local cum = { 0 }
			local here, hereD = 0, math.huge
			for k = 2, #line do
				local p, q = line[k - 1], line[k]
				local dx, da = q[1] - p[1], q[2] - p[2]
				local len = math.sqrt(dx * dx + da * da)
				cum[k] = cum[k - 1] + len
				local t = math.clamp(((j.x - p[1]) * dx + (j.a - p[2]) * da) / math.max(len * len, 1e-9), 0, 1)
				local d = math.sqrt((p[1] + dx * t - j.x) ^ 2 + (p[2] + da * t - j.a) ^ 2)
				if d < hereD then
					here, hereD = cum[k - 1] + len * t, d
				end
			end
			local total = cum[#line]
			local function at(d: number): (number, number)
				d = if road.closed then d % total else d
				local k = 1
				while k < #line - 1 and cum[k + 1] < d do
					k += 1
				end
				local t = (d - cum[k]) / math.max(cum[k + 1] - cum[k], 1e-9)
				return line[k][1] + (line[k + 1][1] - line[k][1]) * t, line[k][2] + (line[k + 1][2] - line[k][2]) * t
			end
			local half = (if road.kind == "lane" then MapPlan.LaneRoad else MapPlan.StreetRoad) / 2
			for _, freeway in freeways do
				-- the arm starts where the street's line is nearest the freeway's
				local mid, midD = here, math.huge
				for d = here - 60, here + 60, 4 do
					local x, a = at(d)
					local off = distTo(freeway, x, a)
					if off < midD then
						mid, midD = d, off
					end
				end
				for _, sign in { -1, 1 } do
					local left = if road.closed then math.huge elseif sign > 0 then total - mid else mid
					if left <= 40 then
						continue
					end
					for d = 0, math.min(left, 300), 4 do
						local x, a = at(mid + sign * d)
						local off, fx, fa = distTo(freeway, x, a)
						if off >= ROAD_W / 2 + 1 then
							local sn = math.max(MapPlan.SinAt(freeway, road, x, a), 0.25)
							local pos, foot = world(x, a, 0), world(fx, fa, 0)
							table.insert(openZones, { pos = pos, r = half / sn + 5, out = (pos - foot).Unit })
							break
						end
					end
					for d = 0, 140, 20 do
						if d + 20 <= left then
							local x0, a0 = at(mid + sign * d)
							local x1, a1 = at(mid + sign * (d + 20))
							table.insert(streetMouths, { a = world(x0, a0, 0), b = world(x1, a1, 0), half = half })
						end
					end
				end
			end
		end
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
		local u = math.clamp(t, 0, 1)
		local p = line[seg]:Lerp(line[seg + 1], u)
		if road.kind == "ring" then
			-- a true curve through the plan's points: straight between them, the climbing parts of the
			-- ring turned in corners, with a lip in the road at each
			local p1, p2 = line[seg], line[seg + 1]
			local p0 = if seg > 1 then line[seg - 1] else line[#line - 1]
			local p3 = if seg + 2 <= #line then line[seg + 2] else line[2]
			p = 0.5
				* (
					2 * p1
					+ (p2 - p0) * u
					+ (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u
					+ (3 * p1 - p0 - 3 * p2 + p3) * u * u * u
				)
		end
		table.insert(points, world(p.X, p.Y, Flyovers.Height(fly, road.name, d)))
		if d >= total then
			break
		end
		d = math.min(d + Flyovers.Step(fly, road.name, d, step), total)
	end
	table.insert(
		paths,
		{
			name = road.name,
			points = points,
			width = ROAD_W,
			twoWay = true,
			openStart = 0,
			openEnd = 0,
			rank = if road.kind == "ring" then 2 elseif road.kind == "radial" then 3 else 4,
		} :: Path
	)
end
-- The flyover ramps (one-way, ends on their roads' outer lanes) and the stacks' centres.
for _, ramp in fly.ramps do
	local pts = {}
	for _, q in ramp.points do
		table.insert(pts, world(q[1], q[2], q[3]))
	end
	table.insert(
		paths,
		{ name = ramp.name, points = pts, width = ramp.width, twoWay = false, openStart = 0, openEnd = 0, rank = 11 } :: Path
	)
end
for _, site in fly.sites do
	if site.kind ~= "grade" then
		table.insert(crossings, world(site.x, site.a, 0))
	end
end

-- Joins: every path as a RoadJoins road; rounded corners where freeways meet on the level; then the
-- final heights (a lower road tucks under a higher one wherever they overlap).
local cornerCount = 0
do
	local roads = {}
	local byName: { [string]: any } = {}
	local function addRoad(path: Path, index: number)
		local road = {
			name = path.name,
			samples = spline(path.points),
			width = path.width,
			rank = path.rank + index * 1e-3, -- (no two alike)
			ramp = not path.twoWay and not path.corner,
		}
		path.road = road
		table.insert(roads, road)
		byName[path.name] = road
	end
	for index, path in paths do
		addRoad(path, index)
	end
	-- A radial or link ends a little past the middle of the road it meets; where that road is crossed
	-- at an angle the end's corner stuck out of its far edge. Pull such ends back inside it.
	local function trimEnd(own: any, atStart: boolean)
		local function get(back: number): (Vector3, Vector3)
			local list = own.samples
			local i = if atStart then 1 + back else #list - back
			local v = list[i] - list[if atStart then i + 1 else i - 1]
			return list[i], Vector3.new(v.X, 0, v.Z).Unit
		end
		for _, other in roads do
			if other.rank >= own.rank or other.width ~= ROAD_W then
				continue
			end
			local function inside(p: Vector3): (boolean, Vector3)
				local best, k = math.huge, 1
				for i, q in other.samples do
					local d = flatDist(p, q)
					if d < best then
						best, k = d, i
					end
				end
				local a, b = other.samples[math.max(k - 1, 1)], other.samples[math.min(k + 1, #other.samples)]
				local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
				local side = dir:Cross(Vector3.yAxis)
				local off = p - other.samples[k]
				return math.abs(off:Dot(side)) < ROAD_W / 2 - 1 and best < 60 and math.abs(off.Y) < 1, dir
			end
			local tip, heading = get(0)
			local near, along = inside(tip)
			if near and math.abs(heading:Dot(along)) < 0.95 then
				for back = 0, 6 do
					local p, dir = get(back)
					local side = dir:Cross(Vector3.yAxis) * (ROAD_W / 2)
					if inside(p) and inside(p + side) and inside(p - side) then
						for _ = 1, back do
							table.remove(own.samples, if atStart then 1 else #own.samples)
						end
						break
					end
				end
				return
			end
		end
	end
	for _, road in network do
		if road.kind ~= "ring" then
			trimEnd(byName[road.name], true)
			trimEnd(byName[road.name], false)
		end
	end
	-- A leg of `road` leaving the spot `c` forwards (1) or backwards (-1): a position and outward
	-- heading `d` studs out, or nil past its end. Closed roads run on round their seam.
	local function legOf(road: any, c: Vector3, sign: number): any
		local samples = road.samples
		local n = #samples
		local closed = flatDist(samples[1], samples[n]) < 1
		local best, bestD = 1, math.huge
		for i, p in samples do
			local d = flatDist(p, c)
			if d < bestD then
				best, bestD = i, d
			end
		end
		local function at(d: number): (Vector3?, Vector3?)
			local i, left = best, d
			for _ = 1, n do
				local k = i + sign
				if closed then
					k = if k < 1 then n - 1 elseif k > n then 2 else k
				elseif k < 1 or k > n then
					return nil, nil
				end
				local len = flatDist(samples[k], samples[i])
				if len > 1e-4 then
					if left <= len then
						local v = samples[k] - samples[i]
						return samples[i]:Lerp(samples[k], left / len), Vector3.new(v.X, 0, v.Z).Unit
					end
					left -= len
				end
				i = k
			end
			return nil, nil
		end
		local far, _ = at(150)
		local near, _ = at(60)
		if not far or not near or bestD > 40 or math.abs(far.Y - Y0) > 0.5 or math.abs(near.Y - Y0) > 0.5 then
			return nil
		end
		local out60 = near - c
		return { road = road, at = at, dir = Vector3.new(out60.X, 0, out60.Z).Unit }
	end
	for _, j in plan.junctions do
		local c = world(j.x, j.a, 0)
		local legs = {}
		for _, r in j.roads do
			local road = plan.roads[r]
			if road.kind == "freeway" then
				for _, sign in { -1, 1 } do
					local leg = legOf(byName[road.name], c, sign)
					if leg then
						table.insert(legs, leg)
					end
				end
			end
		end
		table.sort(legs, function(x, y)
			return math.atan2(x.dir.Z, x.dir.X) < math.atan2(y.dir.Z, y.dir.X)
		end)
		for k, a in legs do
			local b = legs[k % #legs + 1]
			if #legs >= 3 and a.road ~= b.road then
				local pts = RoadJoins.Corner(a, b, RAMP_W, ROAD_W / 2 - RAMP_W / 2)
				if pts then
					cornerCount += 1
					local path = {
						name = `Corner_{cornerCount}`,
						points = pts,
						width = RAMP_W,
						twoWay = false,
						openStart = 0,
						openEnd = 0,
						corner = true,
						rank = 20,
					} :: Path
					table.insert(paths, path)
					addRoad(path, #paths)
				end
			end
		end
	end
	local deck = {
		half = BELT_DECK,
		line = BELT_LINE,
		at = function(p: Vector3): (number, number)
			local along, lateral = Highway.Locate(p)
			local v = math.min(math.abs(lateral), math.abs(lateral - Highway.GetSouthboundOffset()))
			return v, Y0 + Highway.GetElevation(along)
		end,
	}
	joins = RoadJoins.new(roads, deck, streetMouths)
	local n = 0
	joins.Prepare(pieceRanges, function()
		n += 1
		if n % 20 == 0 then
			task.wait()
		end
	end)
end

-- Beltway barrier openings as along intervals per barrier line (samples are under STEP apart).
type Interval = { line: number, a0: number, a1: number }
local intervals: { Interval } = {}
do
	table.sort(openings, function(x, y)
		if x.line ~= y.line then
			return x.line < y.line
		end
		return x.along < y.along
	end)
	local current: Interval? = nil
	for _, o in openings do
		local iv = current
		if iv and iv.line == o.line and o.along - iv.a1 < STEP * 2.5 then
			iv.a1 = o.along
		else
			iv = { line = o.line, a0 = o.along, a1 = o.along }
			table.insert(intervals, iv :: Interval)
			current = iv
		end
	end
	for _, iv in intervals do
		iv.a0 -= 0.5
		iv.a1 += 0.5
	end
end

-- One straight run of beltway-style barrier from p0 to p1 (base points on the road surface):
-- an invisible collider like Map's BarrierCollider, plus the Map's own HwBarrier mesh stretched
-- over it (a plain concrete part when the HD kit isn't in the place).
local barrierMesh: MeshPart? = nil
local barrierMeshOffset = CFrame.new(0, 1.625, 0)
local BARRIER_PIECE = 60 -- chord length on the curves (sag under 0.1 at radius 6,000)
local function barrierRun(parent: Instance, p0: Vector3, p1: Vector3)
	local len = (p1 - p0).Magnitude
	if len < 0.5 then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = "Barrier"
	local base = CFrame.lookAt((p0 + p1) / 2, p1)
	local collider = part(
		holder,
		"BarrierCollider",
		Vector3.new(2, 3.4, len + 0.05),
		base * CFrame.new(0, 1.7, 0),
		CONCRETE,
		Enum.Material.Concrete
	)
	CollectionService:AddTag(collider, "Barrier")
	collider.CastShadow = false
	local mesh = barrierMesh
	if mesh then
		collider.Transparency = 1
		local visual = mesh:Clone()
		visual.Size = Vector3.new(mesh.Size.X, mesh.Size.Y, len)
		visual.CFrame = base * barrierMeshOffset
		visual.Anchored = true
		visual.CanCollide = false
		visual.CanQuery = false
		visual.CanTouch = false
		visual.Parent = holder
	end
	holder.Parent = parent
end
local function beltwayRun(parent: Instance, line: number, u0: number, u1: number)
	local n = math.max(1, math.ceil((u1 - u0) / BARRIER_PIECE))
	for k = 0, n - 1 do
		local a, b = u0 + (u1 - u0) * k / n, u0 + (u1 - u0) * (k + 1) / n
		barrierRun(parent, bw(a, line, Highway.GetElevation(a)), bw(b, line, Highway.GetElevation(b)))
	end
end

-- The straight HD barrier's mesh from a Map "Barrier" piece, and where it sits over its collider.
local function takeTemplate(model: Instance)
	if barrierMesh then
		return
	end
	local hw = model:FindFirstChild("HwBarrier")
	local mesh = hw and hw:FindFirstChild("Barrier")
	local collider = model:FindFirstChild("BarrierCollider")
	if mesh and mesh:IsA("MeshPart") and collider and collider:IsA("BasePart") then
		barrierMesh = mesh:Clone()
		local rel = collider.CFrame:ToObjectSpace(mesh.CFrame)
		barrierMeshOffset = CFrame.new(rel.X, 1.7 + rel.Y, 0) * rel.Rotation
	end
end

-- A Map "Barrier" piece on one of the outer lines that a ramp crosses: replaced by runs that
-- stop exactly at the crossings (the whole 256-long piece used to go, plus the merge zone).
local cutCount = 0
local function cutBeltwayBarrier(model: Model): boolean
	local collider = model:FindFirstChild("BarrierCollider")
	if not (collider and collider:IsA("BasePart")) then
		return false
	end
	local along, lateral = Highway.Locate(collider.Position)
	local line = if math.abs(lateral - BELT_INNER) < 6
		then BELT_INNER
		elseif math.abs(lateral - BELT_OUTER) < 6 then BELT_OUTER
		else nil
	if not line then
		return false
	end
	local half = collider.Size.Z / 2
	local a0, a1 = along - half, along + half
	local cuts = {}
	for _, iv in intervals do
		if iv.line == line and iv.a1 > a0 and iv.a0 < a1 then
			table.insert(cuts, iv)
		end
	end
	if #cuts == 0 then
		return false
	end
	takeTemplate(model)
	table.sort(cuts, function(x, y)
		return x.a0 < y.a0
	end)
	local parent = model.Parent :: Instance
	local from = a0
	for _, iv in cuts do
		if iv.a0 > from then
			beltwayRun(parent, line, from, iv.a0)
		end
		from = math.max(from, iv.a1)
	end
	if from < a1 then
		beltwayRun(parent, line, from, a1)
	end
	model:Destroy()
	cutCount += 1
	return true
end

-- Around every exit, rebuild the beltway barrier wherever it is missing and no ramp crosses:
-- edit-time runs of the old builder saved the place with whole merge zones already cut out.
local EXIT_ZONE = 1400 -- the ramps reach about 1,150 either side of an exit
local function refillExitZones()
	local map = root:FindFirstChild("Map")
	if not map then
		return 0
	end
	local spans: { [number]: { { number } } } = { [BELT_INNER] = {}, [BELT_OUTER] = {} }
	for _, d in map:GetDescendants() do
		if d.Name == "BarrierCollider" and d:IsA("BasePart") then
			if not barrierMesh and d.Parent then
				takeTemplate(d.Parent)
			end
			local along, lateral = Highway.Locate(d.Position)
			for line, list in spans do
				if math.abs(lateral - line) < 2.5 then
					table.insert(list, { along - d.Size.Z / 2, along + d.Size.Z / 2 })
				end
			end
		end
	end
	for _, iv in intervals do
		table.insert(spans[iv.line], { iv.a0, iv.a1 })
	end
	local fill = Instance.new("Folder")
	fill.Name = "BeltwayBarrierFill"
	local RES = 4
	local filled = 0
	for _, spec in specs do
		for line, list in spans do
			local function covered(a: number): boolean
				for _, sp in list do
					if a >= sp[1] - 0.5 and a <= sp[2] + 0.5 then
						return true
					end
				end
				return false
			end
			local runFrom: number? = nil
			local z0, z1 = spec.along - EXIT_ZONE, spec.along + EXIT_ZONE
			for a = z0, z1, RES do
				local gap = not covered(a)
				if gap and not runFrom then
					runFrom = math.max(z0, a - RES) -- overlap the piece before rather than leave a slit
				elseif not gap and runFrom then
					beltwayRun(fill, line, runFrom, a)
					filled += a - runFrom
					runFrom = nil
				end
			end
			if runFrom then
				beltwayRun(fill, line, runFrom, z1)
				filled += z1 - runFrom
			end
		end
	end
	fill.Parent = out
	return filled
end

-- Ramp mouths: the beltway deck's rumble strip and edge line are part of its meshes, so across a
-- mouth a thin patch of the same asphalt covers them (up to the tip the solid line gives way to
-- dots; past it only the rumble strip goes, where the ramp's own line crosses it).
local function paveMouths()
	local folder = Instance.new("Folder")
	folder.Name = "RampMouths"
	for _, m in mouths do
		local function at(along: number, v: number, up: number): Vector3
			local lateral = if m.side > 0 then v else Highway.GetSouthboundOffset() - v
			return bw(along, lateral, Highway.GetElevation(along) + up)
		end
		local function strip(a0: number, a1: number, v0: number, v1: number, up: number, name: string, color, material)
			if math.abs(a1 - a0) < 0.5 then
				return
			end
			local n = math.max(1, math.ceil(math.abs(a1 - a0) / 60))
			for k = 0, n - 1 do
				local p = at(a0 + (a1 - a0) * k / n, (v0 + v1) / 2, up)
				local q = at(a0 + (a1 - a0) * (k + 1) / n, (v0 + v1) / 2, up)
				mark(
					part(
						folder,
						name,
						Vector3.new(v1 - v0, 0.05, (q - p).Magnitude + 0.05),
						CFrame.lookAt((p + q) / 2, q) * CFrame.new(0, -0.025, 0),
						color,
						material
					)
				)
			end
		end
		strip(m.from, m.tip, BELT_LINE - 0.7, BELT_DECK, 0.05, "MouthPatch", ASPHALT, Enum.Material.Asphalt)
		strip(m.tip, m.to, BELT_LINE + 0.4, BELT_DECK, 0.05, "MouthPatch", ASPHALT, Enum.Material.Asphalt)
		local dir = if m.tip > m.from then 1 else -1
		for a = m.from + 4 * dir, m.tip - 6 * dir, 12 * dir do
			strip(
				a,
				a + 4 * dir,
				BELT_LINE - 0.22,
				BELT_LINE + 0.22,
				0.1,
				"LaneDash",
				WHITE,
				Enum.Material.SmoothPlastic
			)
		end
	end
	folder.Parent = out
end

-- Clear what's in the way: scenery models near any path, and the beltway's outer barrier where
-- a ramp crosses it.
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
				-- The decorative overpasses were road bridges with no road at either end: both stopped
				-- in mid-air 30 up, and one stood over a petrol station. All go (Abdur 2026-12-26).
				local nearExit = model.Name == "Overpass"
				if model:IsA("Model") and model.Name == "SignGantry" then
					-- gantries span the whole road: their centre is never near a ramp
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
					if cutBeltwayBarrier(model) then
						removed += 1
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
local refilled = refillExitZones()
paveMouths()
for _, path in paths do
	buildPath(path)
	task.wait()
end
do
	-- the beltway's own rail ends: where its opening for a ramp begins and ends
	local fixed = {}
	for _, iv in intervals do
		for _, e in { { iv.a0, -1 }, { iv.a1, 1 } } do
			local along = e[1]
			table.insert(fixed, {
				at = bw(along, iv.line, Highway.GetElevation(along)),
				away = Highway.DirectionAt(along) * e[2],
			})
		end
	end
	RoadJoins.JoinEnds(railRuns, fixed)
	RoadJoins.JoinEnds(edgeRuns, {})
	for _, list in { railRuns, edgeRuns } do
		for k, run in list do
			-- (a stub on its own between two mouths goes; a raised one is sealed at the end)
			if run.joined or (run.pts[#run.pts] - run.pts[1]).Magnitude > 16 then
				run.build(run.pts)
			end
			if k % 100 == 0 then
				task.wait()
			end
		end
	end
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
		return math.floor(v * 100 + 0.5) / 100 -- (0.01 studs: the string is capped at 200k)
	end
	for _, path in paths do
		local pts = {}
		-- flyover ramps are sampled every 20: every fourth point keeps the string under its 200k cap
		-- (beltway ramps every other one); junction corners are left out
		if path.corner then
			continue
		end
		local stride = if string.sub(path.name, 1, 4) == "Fly_" then 4 elseif path.deckAware then 2 else 1
		for k, q in path.points do
			if (k - 1) % stride == 0 or k == #path.points then
				table.insert(pts, { r3(q.X), r3(q.Y), r3(q.Z) })
			end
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

-- No line may dip under the asphalt: where two slabs meet on a crest or a dip one stands a few
-- hundredths proud. Lift any line that is under or level with the surface there.
do
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { out } -- (a list of 13,000 roads made every ray slow: 48 s)
	local lines = { EdgeLine = true, CentreLine = true, LaneDash = true }
	local n = 0
	for _, d in out:GetDescendants() do
		if d:IsA("BasePart") and lines[d.Name] then
			local lift = 0
			for t = -0.5, 0.5, 0.125 do
				local top = d.CFrame:PointToWorldSpace(Vector3.new(0, d.Size.Y / 2, d.Size.Z * t * 0.98))
				local hit = workspace:Raycast(top + Vector3.new(0, 1, 0), Vector3.new(0, -2, 0), params)
				if hit then
					lift = math.max(lift, hit.Position.Y + 0.02 - top.Y)
				end
			end
			if lift > 0 then
				d.CFrame += Vector3.new(0, lift, 0)
			end
			n += 1
			if n % 2000 == 0 then
				task.wait()
			end
		end
	end
end

-- Seal open raised edges (Nafis play-test 2026-11-24: "the highway railings, some need to be
-- fixed"). Where a ramp meets its bridge, 30-54 studs up, the ramp's outer barrier stopped short
-- of the bridge's, leaving an open corner you could fly off at every exit. This pass walks both
-- side edges of every raised deck the builder made; wherever an edge has no barrier, no road
-- carrying on beside it (a merge / gore stays open) and a drop of over SEAL_DROP studs below,
-- it lays a concrete barrier along that stretch. Needs `out` in the workspace (raycasts).
local SEAL_STEP = 4 -- (was 8: an open stretch shorter than a step, where a ramp ends on its bridge, fell between samples)
local SEAL_DROP = 6
local sealed, sealedStuds = 0, 0
do
	local decks: { BasePart } = {}
	for _, d in out:GetDescendants() do
		if d:IsA("BasePart") and CollectionService:HasTag(d, "Road") and d.Position.Y + d.Size.Y / 2 > SEAL_DROP then
			table.insert(decks, d)
		end
	end
	local roadParams = RaycastParams.new()
	roadParams.FilterType = Enum.RaycastFilterType.Include
	roadParams.FilterDescendantsInstances = CollectionService:GetTagged("Road")
	local barrierParams = RaycastParams.new()
	barrierParams.FilterType = Enum.RaycastFilterType.Include
	barrierParams.FilterDescendantsInstances = CollectionService:GetTagged("Barrier")
	-- Does another road's deck carry on just past this edge at about the deck's height? Then the edge
	-- is inside that road (a ramp joining the deck overlaps it) and a seal would stand across its lane
	-- (deck scan 2026-11-25: one at every exit ramp's bridge end). Probed 1 stud outside, so of two
	-- overlapping edges only the outermost is sealed (inside, a ramp overhanging its bridge by under
	-- 1.5 studs got sealed by neither: 12-20 stud gaps at Exits 6 and 12).
	local overlapRoads = OverlapParams.new()
	overlapRoads.FilterType = Enum.RaycastFilterType.Include
	overlapRoads.FilterDescendantsInstances = CollectionService:GetTagged("Road")
	local function coveredByRoad(deck: BasePart, p: Vector3): boolean
		for _, other in workspace:GetPartBoundsInBox(CFrame.new(p), Vector3.new(2, 3, 2), overlapRoads) do
			-- (another road: pieces of the same road overlap at their joins)
			if other.Parent ~= deck.Parent and other:IsA("BasePart") then
				local q = other.CFrame:PointToObjectSpace(p)
				local surface = other.CFrame:PointToWorldSpace(Vector3.new(q.X, other.Size.Y / 2, q.Z))
				if
					math.abs(q.X) < other.Size.X / 2
					and math.abs(q.Z) < other.Size.Z / 2
					and math.abs(surface.Y - p.Y) < 1.5
				then
					return true
				end
			end
		end
		return false
	end
	local sealFolder = Instance.new("Folder")
	sealFolder.Name = "EdgeSeals"
	sealFolder.Parent = out
	for n, deck in decks do
		local size = deck.Size
		-- Length runs along local Z: every deck here is a buildPath piece (CFrame.lookAt along the road).
		-- (It used to pick the longer side: short pieces on curves, 34 wide and under 34 long, then had
		-- their ends checked instead of their sides, leaving the exit ramps' outer edges open.)
		local alongZ = true
		local len = if alongZ then size.Z else size.X
		local wid = if alongZ then size.X else size.Z
		if len >= 8 and wid >= 14 then -- (short pieces too: tight curves are made of them)
			local function localPoint(t: number, side: number, up: number): Vector3
				local offset = if alongZ
					then Vector3.new(side * wid / 2, size.Y / 2 + up, t)
					else Vector3.new(t, size.Y / 2 + up, side * wid / 2)
				return deck.CFrame:PointToWorldSpace(offset)
			end
			for _, side in { -1, 1 } do
				local outward =
					deck.CFrame:VectorToWorldSpace(if alongZ then Vector3.new(side, 0, 0) else Vector3.new(0, 0, side))
				local runStart: number? = nil
				local function close(runEnd: number)
					if runStart then
						local t0, t1 = runStart - SEAL_STEP / 2, runEnd + SEAL_STEP / 2
						local a = localPoint(t0, side, 0) - outward * 0.75
						local b = localPoint(t1, side, 0) - outward * 0.75
						local length = (b - a).Magnitude
						if length > 4 then
							local seal = part(
								sealFolder,
								"Barrier",
								Vector3.new(1.5, 3.5, length + 0.6),
								CFrame.lookAt((a + b) / 2, b, deck.CFrame.UpVector) * CFrame.new(0, 1.25, 0),
								CONCRETE,
								Enum.Material.Concrete
							)
							CollectionService:AddTag(seal, "Barrier")
							sealed += 1
							sealedStuds += length
						end
					end
					runStart = nil
				end
				local t = -len / 2 + SEAL_STEP / 2
				while t <= len / 2 - SEAL_STEP / 2 do
					local centre = localPoint(t, 0, 2.5)
					local open = false
					-- a barrier must stand AT this edge (a neighbour's 4-12 studs out left gaps you could fall
					-- through where exit ramps overhang their bridges: deck scan 2026-11-26)
					if
						not workspace:Raycast(centre, outward * (wid / 2 + 3), barrierParams)
						and not coveredByRoad(deck, localPoint(t, side, 0) + outward * 1)
					then
						local edge = localPoint(t, side, 0) + outward * 4
						if not workspace:Raycast(edge + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), roadParams) then
							local below = workspace:Raycast(edge + Vector3.new(0, 1, 0), Vector3.new(0, -400, 0))
							open = (if below then edge.Y - below.Position.Y else math.huge) > SEAL_DROP
						end
					end
					if open then
						runStart = runStart or t
					elseif runStart then
						close(t - SEAL_STEP)
					end
					t += SEAL_STEP
				end
				if runStart then
					close(t - SEAL_STEP)
				end
			end
		end
		if n % 150 == 0 then
			task.wait()
		end
	end
end

return `Built {#specs} interchanges ({hdPlaced} HD), {#paths - cornerCount} roads, {cornerCount} junction corners, {#crossings} flyovers; cleared {removed} ({cutCount} beltway barriers cut at {#intervals} ramp crossings, {math.floor(
	refilled
)} studs refilled); sealed {sealed} open raised edges ({math.floor(sealedStuds)} studs); {#out:GetDescendants()} instances`
