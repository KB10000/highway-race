--!strict
-- Districts inside the beltway (Abdur 2026-11-17: "downtown, skyscraper districts at the top and
-- bottom, hoods, ghettos, towns, rural next to the beltway"). Builds on Nafis's ZonePlan rings
-- (same network (x, a) coordinates: world X = x, world Z = -a) and splits them further:
--   Downtown    inside 0.8 of the inner ring, but only outside the city grid (keepOut rects)
--   Skyscraper  an ellipse in each rounded beltway end, past the middle ring
--   Ghetto      the hood band in two opposite quadrants (NW + SE of the centre)
--   Hood        the hood band in the other two quadrants
--   Industrial / Suburb / Rural as ZonePlan has them
-- Pure maths (ZonePlan is passed in), so lune tests run it: src/Abdur/Dev/tests/Districts.spec.luau.
-- Buildings come in neighbourhoods: a short street with rows of lots on both sides, capped per
-- zone so the part count stays sane. Server/DistrictBuilder turns them into parts.

local Districts = {}

export type Site = { kind: string, x: number, a: number, face: { number }, lot: number }
export type Hood = {
	zone: string,
	x: number,
	a: number,
	turned: boolean, -- street runs along x (true) or along a (false)
	spanX: number,
	spanA: number,
	sites: { Site },
}
export type Rect = { x0: number, a0: number, x1: number, a1: number }
type ZonePlanLike = {
	ZoneAt: (number, number) -> string?,
	BeltDepth: (number, number) -> number,
	RoadClearance: (number, number, { any }) -> number,
}

local CENTRE_X, CENTRE_A = 6000, 15000
local INNER_ALONG, INNER_ACROSS = 6100, 1950
local GRID = 900
-- Skyscraper districts: centres in the two curve ends (radius 6000 round a = 0 / 30000).
local TOWER_ENDS = { { 6000, 1000 }, { 6000, 29000 } }
local TOWER_ALONG, TOWER_ACROSS = 1700, 3000

-- Per zone: chance a grid point gets a neighbourhood, lots per side x rows, lot size, cap.
local LAYOUT: { [string]: { fill: number, cols: number, rows: number, lot: number, cap: number } } = {
	Downtown = { fill = 0.9, cols = 3, rows = 2, lot = 110, cap = 60 },
	Skyscraper = { fill = 0.9, cols = 2, rows = 2, lot = 140, cap = 150 },
	Industrial = { fill = 0.7, cols = 4, rows = 2, lot = 130, cap = 200 },
	Ghetto = { fill = 0.85, cols = 6, rows = 2, lot = 80, cap = 280 },
	Hood = { fill = 0.85, cols = 6, rows = 2, lot = 75, cap = 320 },
	Suburb = { fill = 0.7, cols = 8, rows = 2, lot = 70, cap = 480 },
	Rural = { fill = 0.4, cols = 3, rows = 1, lot = 120, cap = 90 },
}
local KINDS: { [string]: { string } } = {
	Downtown = { "DowntownMidrise", "DowntownMidrise", "DowntownTower", "DowntownPlaza" },
	Skyscraper = { "Tower", "Tower", "Tower", "TowerSlim", "TowerPlaza" },
	Industrial = { "IndustrialWarehouse", "IndustrialWarehouse", "IndustrialFactory", "IndustrialDepot" },
	Ghetto = { "GhettoProjects", "GhettoProjects", "GhettoBoarded", "GhettoBoarded", "GhettoLot", "HoodWalkUp" },
	Hood = { "HoodWalkUp", "HoodWalkUp", "HoodWalkUp", "HoodCornerStore", "HoodCourt" },
	Suburb = { "SuburbHouse", "SuburbHouse", "SuburbHouse", "SuburbHouse", "SuburbDuplex" },
	Rural = { "RuralFarmhouse", "RuralBarn", "RuralSilo" }, -- in this order along the lane
}
Districts.Layout = LAYOUT
Districts.Kinds = KINDS
Districts.Centre = { x = CENTRE_X, a = CENTRE_A }

local function ellipse(x: number, a: number, cx: number, ca: number, along: number, across: number): number
	local u = (a - ca) / along
	local v = (x - cx) / across
	return math.sqrt(u * u + v * v)
end

local function inRects(x: number, a: number, rects: { Rect }?): boolean
	for _, r in rects or {} do
		if x >= r.x0 and x <= r.x1 and a >= r.a0 and a <= r.a1 then
			return true
		end
	end
	return false
end

-- District at (x, a), or nil (outside the beltway, on its verge, or in the city grid).
function Districts.ZoneAt(zonePlan: ZonePlanLike, x: number, a: number, keepOut: { Rect }?): string?
	local depth = zonePlan.BeltDepth(x, a)
	if depth < 250 or inRects(x, a, keepOut) then
		return nil
	end
	if ellipse(x, a, CENTRE_X, CENTRE_A, INNER_ALONG, INNER_ACROSS) < 0.8 then
		return "Downtown"
	end
	if depth > 900 then
		for _, c in TOWER_ENDS do
			if ellipse(x, a, c[1], c[2], TOWER_ALONG, TOWER_ACROSS) < 1 then
				return "Skyscraper"
			end
		end
	end
	local zone = zonePlan.ZoneAt(x, a)
	if zone == "Hood" and (x < CENTRE_X) == (a > CENTRE_A) then
		return "Ghetto"
	end
	return zone
end

local function rng(seed: number): () -> number
	local state = (math.floor(seed) % 2147483646) + 1
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- Kind for lot i (0-based column) in a neighbourhood: a few zones get one special lot.
local function pickKind(zone: string, i: number, roll: () -> number): string
	local kinds = KINDS[zone]
	if zone == "Rural" then
		return kinds[1 + i % #kinds]
	end
	return kinds[1 + math.floor(roll() * #kinds)]
end

-- All neighbourhoods. `roads` = network lines to keep clear of; `keepOut` = rects with no
-- buildings at all (the city grid).
function Districts.Hoods(zonePlan: ZonePlanLike, roads: { any }, keepOut: { Rect }?, seed: number?): { Hood }
	local roll = rng(seed or 20261117)
	local out: { Hood } = {}
	local count: { [string]: number } = {}
	local points = {}
	for x = GRID / 2, 12000, GRID do
		for a = -6000 + GRID / 2, 36000, GRID do
			table.insert(points, { x, a })
		end
	end
	-- Downtown and the tower districts are dense: a finer grid (still capped), blocks of
	-- towers with avenue-wide gaps between them.
	for _, area in
		{
			{ CENTRE_X, CENTRE_A, INNER_ACROSS, INNER_ALONG },
			{ TOWER_ENDS[1][1], TOWER_ENDS[1][2], TOWER_ACROSS, TOWER_ALONG },
			{ TOWER_ENDS[2][1], TOWER_ENDS[2][2], TOWER_ACROSS, TOWER_ALONG },
		}
	do
		for x = area[1] - area[3], area[1] + area[3], 450 do
			for a = area[2] - area[4], area[2] + area[4], 450 do
				table.insert(points, { x, a, 1 })
			end
		end
	end
	for i = #points, 2, -1 do
		local j = 1 + math.floor(roll() * i)
		points[i], points[j] = points[j], points[i]
	end
	for _, pt in points do
		local jitter = if pt[3] then 0.15 else 0.4
		local cx = pt[1] + (roll() - 0.5) * GRID * jitter
		local ca = pt[2] + (roll() - 0.5) * GRID * jitter
		local zone = Districts.ZoneAt(zonePlan, cx, ca, keepOut)
		local layout = zone and LAYOUT[zone]
		-- The fine grid only seeds the dense districts, the coarse one the rest.
		local dense = zone == "Downtown" or zone == "Skyscraper"
		if zone and layout and (pt[3] ~= nil) == dense and roll() < layout.fill then
			local used = count[zone] or 0
			local cols, rows, lot = layout.cols, layout.rows, layout.lot
			-- Suburbs: some neighbourhoods are one mall, some a main street of shops.
			local special = if zone == "Suburb" then roll() else 1
			if special < 0.12 then
				cols, rows, lot = 1, 1, 230
			end
			local turned = roll() < 0.5
			local spanX = (if turned then rows else cols) * lot
			local spanA = (if turned then cols else rows) * lot
			local radius = math.sqrt(spanX * spanX + spanA * spanA) / 2
			if
				used + cols * rows <= layout.cap
				and zonePlan.BeltDepth(cx, ca) > radius + 250
				and zonePlan.RoadClearance(cx, ca, roads) > radius + 50
			then
				local hood: Hood =
					{ zone = zone, x = cx, a = ca, turned = turned, spanX = spanX, spanA = spanA, sites = {} }
				local gasLot = if zone == "Suburb" and special < 0.4 then math.floor(roll() * cols) else -1
				for i = 0, cols - 1 do
					for j = 0, rows - 1 do
						-- Rows face a shared street through the middle of the neighbourhood.
						local u = (i - (cols - 1) / 2) * lot
						local v = (j - (rows - 1) / 2) * lot
						local toward = if v > 0 then -1 else 1
						local x, a, face
						if turned then
							x, a, face = cx + v, ca + u, { toward, 0 }
						else
							x, a, face = cx + u, ca + v, { 0, toward }
						end
						if Districts.ZoneAt(zonePlan, x, a, keepOut) == zone then
							local kind = pickKind(zone, i, roll)
							if special < 0.12 then
								kind = "SuburbMall"
							elseif special < 0.3 then
								kind = "SuburbShop" -- main street
							elseif i == gasLot and j == 0 then
								kind = "SuburbGas"
							end
							table.insert(hood.sites, { kind = kind, x = x, a = a, face = face, lot = lot })
						end
					end
				end
				if #hood.sites > 0 then
					count[zone] = used + #hood.sites
					table.insert(out, hood)
				end
			end
		end
	end
	return out
end

return Districts
