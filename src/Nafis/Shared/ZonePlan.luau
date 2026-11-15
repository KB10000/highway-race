--!strict
-- Zone rings between downtown and the beltway (task 5 step 3, docs/plan-task5-city.md).
-- Pure maths in network (x, a) coordinates (x = lateral from straight A, a = along), so it runs
-- in lune tests (tools/tests/zoneplan.luau) as well as in Server/ZoneBuildings.
--
--   d = normalised ellipse distance from CENTRE, 1 on the inner ring
--   d < 0.8        downtown core (city grid + supertalls; no zone buildings)
--   0.8 .. 1.4     industrial
--   1.4 .. middle  hoods
--   beyond         suburbs / towns
--   last RURAL studs before the beltway: rural
--
-- Buildings come in small neighbourhoods (clusters) on a coarse grid rather than everywhere,
-- capped at MAX_BUILDINGS, so the land stays mostly open and the part count stays sane.

local ZonePlan = {}

-- face = unit (x, a) direction the building's front (its street side) points.
export type Site = { kind: string, zone: string, x: number, a: number, face: { number } }
export type Line = { points: { { number } }, half: number } -- polyline in (x, a), road half-width

local CENTRE_X, CENTRE_A = 6000, 15000
local INNER_ALONG, INNER_ACROSS = 6100, 1950
local MIDDLE_ALONG, MIDDLE_ACROSS = 11800, 3850
local BELT_R = 6000 -- beltway: straights at x 0 / 12000 for a 0..30000, curve ends radius 6000
local BELT_LEN = 30000
local RURAL = 1500
local GRID = 900 -- neighbourhood spacing
local MAX_BUILDINGS = 700

ZonePlan.Centre = { x = CENTRE_X, a = CENTRE_A }

local KINDS: { [string]: { string } } = {
	Industrial = { "IndustrialWarehouse", "IndustrialFactory", "IndustrialDepot" },
	Hood = { "HoodWalkUp", "HoodWalkUp", "HoodCornerStore", "HoodProjects" },
	Suburb = { "SuburbHouse", "SuburbHouse", "SuburbHouse", "SuburbDuplex", "SuburbStrip" },
	Rural = { "RuralFarmhouse", "RuralBarn", "RuralSilo" },
}
-- Per zone: chance a grid point gets a neighbourhood, buildings per side (cols x rows) and lot size.
local LAYOUT: { [string]: { fill: number, cols: number, rows: number, lot: number } } = {
	Industrial = { fill = 0.55, cols = 3, rows = 2, lot = 120 },
	Hood = { fill = 0.6, cols = 4, rows = 3, lot = 75 },
	Suburb = { fill = 0.35, cols = 4, rows = 3, lot = 65 },
	Rural = { fill = 0.25, cols = 3, rows = 1, lot = 110 },
}
ZonePlan.Kinds = KINDS
ZonePlan.Layout = LAYOUT

local function ellipse(x: number, a: number, along: number, across: number): number
	local u = (a - CENTRE_A) / along
	local v = (x - CENTRE_X) / across
	return math.sqrt(u * u + v * v)
end

-- Distance inside the beltway to its centre line (negative outside).
function ZonePlan.BeltDepth(x: number, a: number): number
	local ac = math.clamp(a, 0, BELT_LEN)
	local r = math.sqrt((x - CENTRE_X) ^ 2 + (a - ac) ^ 2)
	return BELT_R - r
end

function ZonePlan.ZoneAt(x: number, a: number): string?
	local depth = ZonePlan.BeltDepth(x, a)
	if depth < 250 then
		return nil
	end
	local d = ellipse(x, a, INNER_ALONG, INNER_ACROSS)
	if d < 0.8 then
		return nil
	end
	if depth < RURAL then
		return "Rural"
	end
	if d < 1.4 then
		return "Industrial"
	end
	if ellipse(x, a, MIDDLE_ALONG, MIDDLE_ACROSS) < 1 then
		return "Hood"
	end
	return "Suburb"
end

local function segDistance(px: number, pa: number, x0: number, a0: number, x1: number, a1: number): number
	local dx, da = x1 - x0, a1 - a0
	local len2 = dx * dx + da * da
	local t = if len2 > 0 then math.clamp(((px - x0) * dx + (pa - a0) * da) / len2, 0, 1) else 0
	local cx, ca = x0 + dx * t, a0 + da * t
	return math.sqrt((px - cx) ^ 2 + (pa - ca) ^ 2)
end

-- Distance from (x, a) to the nearest road edge (centre-line distance minus half-width).
function ZonePlan.RoadClearance(x: number, a: number, roads: { Line }): number
	local best = math.huge
	for _, line in roads do
		local pts = line.points
		for i = 1, #pts - 1 do
			local p, q = pts[i], pts[i + 1]
			-- Cheap reject on the segment's bounding box.
			if
				x > math.min(p[1], q[1]) - best - line.half
				and x < math.max(p[1], q[1]) + best + line.half
				and a > math.min(p[2], q[2]) - best - line.half
				and a < math.max(p[2], q[2]) + best + line.half
			then
				local dist = segDistance(x, a, p[1], p[2], q[1], q[2]) - line.half
				if dist < best then
					best = dist
				end
			end
		end
	end
	return best
end

local function rng(seed: number): () -> number
	local state = (math.floor(seed) % 2147483646) + 1
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- All building sites. `roads` are the network roads to keep clear of (rings, radials, links,
-- the beltway is handled by ZoneAt). Each neighbourhood is aligned with the axes, turned a
-- quarter at random; buildings face their neighbourhood's street.
function ZonePlan.Sites(roads: { Line }, seed: number?): { Site }
	local roll = rng(seed or 20261115)
	local out: { Site } = {}
	local points = {}
	for x = -BELT_R + GRID / 2, BELT_R * 2 + BELT_R, GRID do
		for a = -BELT_R + GRID / 2, BELT_LEN + BELT_R, GRID do
			table.insert(points, { x, a })
		end
	end
	-- Shuffle so the cap does not favour one end of the map.
	for i = #points, 2, -1 do
		local j = 1 + math.floor(roll() * i)
		points[i], points[j] = points[j], points[i]
	end
	for _, pt in points do
		if #out >= MAX_BUILDINGS then
			break
		end
		local cx = pt[1] + (roll() - 0.5) * GRID * 0.4
		local ca = pt[2] + (roll() - 0.5) * GRID * 0.4
		local zone = ZonePlan.ZoneAt(cx, ca)
		local layout = zone and LAYOUT[zone]
		if zone and layout and roll() < layout.fill then
			local cols, rows, lot = layout.cols, layout.rows, layout.lot
			local turned = roll() < 0.5
			local spanX = (if turned then rows else cols) * lot
			local spanA = (if turned then cols else rows) * lot
			local radius = math.sqrt(spanX * spanX + spanA * spanA) / 2
			if ZonePlan.RoadClearance(cx, ca, roads) > radius + 60 then
				local kinds = KINDS[zone]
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
						if #out < MAX_BUILDINGS and ZonePlan.ZoneAt(x, a) == zone then
							local kind = kinds[1 + math.floor(roll() * #kinds)]
							table.insert(out, { kind = kind, zone = zone, x = x, a = a, face = face })
						end
					end
				end
			end
		end
	end
	return out
end

-- The two rings as Lines, for tests and as a fallback when no path data is available.
function ZonePlan.RingLines(): { Line }
	local lines = {}
	for _, ring in { { INNER_ALONG, INNER_ACROSS }, { MIDDLE_ALONG, MIDDLE_ACROSS } } do
		local pts = {}
		for k = 0, 96 do
			local t = k / 96 * math.pi * 2
			table.insert(pts, { CENTRE_X + ring[2] * math.sin(t), CENTRE_A + ring[1] * math.cos(t) })
		end
		table.insert(lines, { points = pts, half = 40 })
	end
	return lines
end

return ZonePlan
