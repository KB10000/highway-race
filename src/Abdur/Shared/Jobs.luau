--!strict
-- Delivery jobs from the hood job boards (Abdur 2026-11-27: "add job boards in the hood areas that
-- let you pick a job that lets you deliver packages to areas of the map to a black van. make it
-- similar to the gps mechanic we added").
-- Pure maths over Shared/MapPlan's plan (plan space (x, a): world X = x, world Z = -a), no
-- requires (routes come in as a function: Shared/MapRoute.Find), so the lune spec runs it:
-- src/Abdur/Dev/tests/Jobs.spec.luau.
--   * BoardSites: a few boards on the sidewalks of Hood / Ghetto blocks, spread over both hoods.
--   * Offers: 2-3 deliveries from a board, each to a different named area of the map. The black
--     van parks in the curb lane of a street beside a block in that area.
--   * Pay / Xp / TimeLimit / MinTime: sized against the economy (escapes $300-6,500 by stars,
--     daily missions $600-900, normal driving ~$270-1,300 a minute): a delivery pays like a
--     minute or two of good driving, ~$700-2,600 by GPS route length.
-- Server/JobBoards builds the boards and vans and checks every delivery; Client/JobBoard shows the
-- offers; Nafis/Client/MapGui draws the route, the van and the boards.

local Jobs = {}

Jobs.Config = {
	Boards = 6, -- job boards over the two hoods
	BoardSpacing = 1400, -- studs (plan) at least between two boards
	Offers = 3,
	-- Pay by GPS route length (studs): Base + PerStud * length, rounded to $50, clamped.
	PayBase = 300,
	PayPerStud = 0.17,
	PayMin = 600,
	PayMax = 2600,
	XpBase = 80,
	XpPerStud = 0.015,
	-- Destinations: straight-line distance from the board.
	MinDistance = 1800,
	MaxDistance = 13000,
	-- Time to drive it: Base + length / AvgSpeed (studs/s, ~35 mph average with traffic and turns).
	TimeBase = 75,
	TimeAvgSpeed = 55,
	-- Faster than this (straight line / MaxSpeed) is a teleport, not a drive: no pay.
	MaxSpeed = 320,
	DeliverRange = 40, -- studs from the van's back doors
	DeliverMph = 12, -- nearly stopped
	Cooldown = 20, -- seconds after a delivery (or a failed job) before the next pick
	CancelCooldown = 45, -- seconds after cancelling
	PerHour = 15, -- deliveries paid per player per hour (a spoofed remote can't farm)
	AvoidRadius = 150, -- no van this close to a police hideout or tuning garage entrance
	CurbLane = 14, -- van: studs from the street's centre line toward the block (curb lane)
	BoardSetback = 34, -- board: studs from the street's centre line (sidewalk is 28..40)
}

-- Road kinds a van can park on / a board can stand beside (no freeways, ramps or the beltway).
local CURB_KINDS = { street = true, city = true }

export type Pt = { number }
export type BlockLike = { zone: string, x0: number, a0: number, x1: number, a1: number }
type RoadLike = { kind: string, line: { Pt }, closed: boolean? }
type PlanLike = { roads: { RoadLike }, junctions: { any }, blocks: { BlockLike } }
export type Spot = { x: number, a: number, dir: Pt, area: string, side: Pt? } -- side: toward the block
export type Offer = {
	area: string,
	x: number,
	a: number,
	dir: Pt, -- van heading (plan space, along the street)
	side: Pt?, -- toward the block
	length: number, -- GPS route length, studs
	straight: number, -- straight-line distance, studs
	pay: number,
	xp: number,
	time: number, -- seconds allowed
}

local HOOD_ZONES = { Hood = true, Ghetto = true }

-- The map's area names (same areas as Nafis/Client/MapGui's district labels).
-- North = bigger a (top of the map), east = bigger x.
function Jobs.AreaName(zone: string, x: number, a: number): string
	local north = a > 15000
	local east = x > 6000
	if zone == "Downtown" then
		return "Downtown"
	elseif zone == "Skyscraper" then
		return if north then "North Towers" else "South Towers"
	elseif zone == "Industrial" then
		return if north then "Industrial North" else "Industrial South"
	elseif zone == "Hood" or zone == "Ghetto" then
		-- The hood ring is split in quadrants (Shared/Districts): hoods NE + SW, ghettos NW + SE.
		return (if north then "North" else "South")
			.. (if east then "east " else "west ")
			.. (if zone == "Ghetto" then "Ghetto" else "Hoods")
	elseif zone == "Suburb" then
		return if north then "North Suburbs" else "South Suburbs"
	end
	return if east then "East Farmland" else "West Farmland"
end

local function dist(ax: number, aa: number, bx: number, ba: number): number
	return math.sqrt((ax - bx) ^ 2 + (aa - ba) ^ 2)
end

-- Nearest point of a curb road (street / city) to (x, a): the point, the road's direction there,
-- and the distance. nil when there is no curb road.
local function nearestCurb(plan: PlanLike, x: number, a: number): (Pt?, Pt?, number)
	local best: Pt?, bestDir: Pt?, bestD = nil, nil, math.huge
	for _, road in plan.roads do
		if CURB_KINDS[road.kind] then
			local line = road.line
			local n = #line
			for i = 2, n + (if road.closed then 1 else 0) do
				local p, q = line[i - 1], line[if i > n then 1 else i]
				local dx, da = q[1] - p[1], q[2] - p[2]
				local len2 = dx * dx + da * da
				if len2 > 0 then
					local t = math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / len2, 0, 1)
					local px, pa = p[1] + dx * t, p[2] + da * t
					local d = dist(x, a, px, pa)
					if d < bestD then
						local len = math.sqrt(len2)
						best, bestDir, bestD = { px, pa }, { dx / len, da / len }, d
					end
				end
			end
		end
	end
	return best, bestDir, bestD
end

-- The four sides of a block: midpoint on the block edge and the outward normal.
local function sides(b: BlockLike): { { mid: Pt, out: Pt } }
	local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
	return {
		{ mid = { b.x0, ca }, out = { -1, 0 } },
		{ mid = { b.x1, ca }, out = { 1, 0 } },
		{ mid = { cx, b.a0 }, out = { 0, -1 } },
		{ mid = { cx, b.a1 }, out = { 0, 1 } },
	}
end

-- A spot `setback` studs from the centre line of the street along side `s` of a block (toward the
-- block), or nil if no curb street runs along that side. Blocks sit 44 studs off their streets'
-- centre lines (MapPlan), so the street is looked for ~44 out from the edge.
local function besideStreet(plan: PlanLike, s: { mid: Pt, out: Pt }, setback: number): (Pt?, Pt?)
	local probeX, probeA = s.mid[1] + s.out[1] * 44, s.mid[2] + s.out[2] * 44
	local p, dir, d = nearestCurb(plan, probeX, probeA)
	if not p or not dir or d > 12 then
		return nil, nil
	end
	-- The street must run along the side, not end at it.
	if math.abs(dir[1] * s.out[1] + dir[2] * s.out[2]) > 0.3 then
		return nil, nil
	end
	return { p[1] - s.out[1] * setback, p[2] - s.out[2] * setback }, dir
end

local function rng(seed: number): () -> number
	local state = (math.floor(seed) % 2147483646) + 1
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end
Jobs.Rng = rng

-- Board sites on hood / ghetto sidewalks, facing the street (`dir` points from the board to the
-- street). Deterministic: the same boards on every server.
function Jobs.BoardSites(plan: PlanLike, seed: number?): { Spot }
	local cfg = Jobs.Config
	local roll = rng(seed or 20261127)
	local hoods: { BlockLike } = {}
	for _, b in plan.blocks do
		if HOOD_ZONES[b.zone] then
			table.insert(hoods, b)
		end
	end
	for i = #hoods, 2, -1 do
		local j = 1 + math.floor(roll() * i)
		hoods[i], hoods[j] = hoods[j], hoods[i]
	end
	local out: { Spot } = {}
	-- Alternate east / west so both hoods get boards.
	for pass = 1, 2 do
		for _, b in hoods do
			if #out >= cfg.Boards then
				break
			end
			local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
			local east = cx > 6000
			local eastCount = 0
			for _, o in out do
				if o.x > 6000 then
					eastCount += 1
				end
			end
			local wantEast = eastCount < #out - eastCount or (eastCount == #out - eastCount and pass == 1)
			local far = true
			for _, o in out do
				if dist(o.x, o.a, cx, ca) < cfg.BoardSpacing then
					far = false
					break
				end
			end
			if far and (pass == 2 or east == wantEast) then
				for _, s in sides(b) do
					local p = besideStreet(plan, s, cfg.BoardSetback)
					if p then
						table.insert(out, {
							x = p[1],
							a = p[2],
							dir = { s.out[1], s.out[2] },
							area = Jobs.AreaName(b.zone, cx, ca),
						})
						break
					end
				end
			end
		end
	end
	return out
end

-- A van spot in the curb lane beside block `b`, or nil. `roll` picks the side.
function Jobs.VanSpot(plan: PlanLike, b: BlockLike, roll: () -> number): Spot?
	local list = sides(b)
	local start = math.floor(roll() * 4)
	for k = 0, 3 do
		local s = list[1 + (start + k) % 4]
		local p, dir = besideStreet(plan, s, Jobs.Config.CurbLane)
		if p and dir then
			local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
			return {
				x = p[1],
				a = p[2],
				dir = dir,
				area = Jobs.AreaName(b.zone, cx, ca),
				side = { -s.out[1], -s.out[2] },
			}
		end
	end
	return nil
end

function Jobs.Pay(length: number): number
	local cfg = Jobs.Config
	local raw = cfg.PayBase + cfg.PayPerStud * length
	return math.clamp(math.floor(raw / 50 + 0.5) * 50, cfg.PayMin, cfg.PayMax)
end

function Jobs.Xp(length: number): number
	return math.floor(Jobs.Config.XpBase + Jobs.Config.XpPerStud * length + 0.5)
end

function Jobs.TimeLimit(length: number): number
	return math.floor(Jobs.Config.TimeBase + length / Jobs.Config.TimeAvgSpeed + 0.5)
end

function Jobs.MinTime(straight: number): number
	return straight / Jobs.Config.MaxSpeed
end

-- Up to Config.Offers deliveries from (fromX, fromA): each to a different area (never the board's
-- own), one short, one medium, one long where the map allows. `findRoute(fx, fa, tx, ta)`
-- is the GPS route (MapRoute.Find over the plan's graph); a spot with no route is skipped, and so
-- is one within Config.AvoidRadius of an `avoid` point (plan space: police hideout and tuning
-- garage entrances, play-test 2026-11-27: a van parked in a hideout's driveway).
function Jobs.Offers(
	plan: PlanLike,
	findRoute: (number, number, number, number) -> { length: number }?,
	fromX: number,
	fromA: number,
	fromArea: string,
	roll: () -> number,
	avoid: { Pt }?
): { Offer }
	local cfg = Jobs.Config
	-- Candidate blocks by distance band.
	local bands: { { BlockLike } } = { {}, {}, {} }
	local span = cfg.MaxDistance - cfg.MinDistance
	for _, b in plan.blocks do
		local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
		local d = dist(fromX, fromA, cx, ca)
		if d >= cfg.MinDistance and d <= cfg.MaxDistance and Jobs.AreaName(b.zone, cx, ca) ~= fromArea then
			local band = math.clamp(1 + math.floor((d - cfg.MinDistance) / span * 3), 1, 3)
			table.insert(bands[band], b)
		end
	end
	local out: { Offer } = {}
	local usedArea: { [string]: boolean } = {}
	for attempt = 1, 40 do
		if #out >= cfg.Offers then
			break
		end
		local band = bands[1 + (#out + math.floor(attempt / 8)) % 3]
		if #band > 0 then
			local b = band[1 + math.floor(roll() * #band)]
			local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
			local area = Jobs.AreaName(b.zone, cx, ca)
			if not usedArea[area] then
				local spot = Jobs.VanSpot(plan, b, roll)
				for _, p in avoid or {} do
					if spot and dist(spot.x, spot.a, p[1], p[2]) < cfg.AvoidRadius then
						spot = nil
					end
				end
				local route = spot and findRoute(fromX, fromA, spot.x, spot.a)
				if spot and route then
					usedArea[area] = true
					local straight = dist(fromX, fromA, spot.x, spot.a)
					table.insert(out, {
						area = area,
						x = spot.x,
						a = spot.a,
						dir = spot.dir,
						side = spot.side,
						length = route.length,
						straight = straight,
						pay = Jobs.Pay(route.length),
						xp = Jobs.Xp(route.length),
						time = Jobs.TimeLimit(route.length),
					})
				end
			end
		end
	end
	table.sort(out, function(p, q)
		return p.length < q.length
	end)
	return out
end

return Jobs
