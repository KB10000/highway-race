-- Springfield-style flyover stacks at the freeway x freeway crossroads (Abdur's go 2026-11-25,
-- Nafis's spec in docs/mail: "highways flying over each other on several levels, long curved
-- flyover ramps on single-column piers"; the Springfield Interchange is the style, not a replica).
--
-- Pure plan math in MapPlan coordinates (x, a) with heights in studs over the road datum, so it
-- runs in Lune (src/Abdur/Dev/tests/Flyovers.spec.luau) as well as in tools/roblox/BuildInterchanges,
-- which asks it how high each freeway runs (Height, Step) and which ramps to add (design.ramps).
--
-- Every true crossroads (both freeways run on through it) gets:
--   * one road lifted over the other (UPPER_H): the radial/link if it has room, else the ring;
--   * four right-turn slip ramps at ground through the corners;
--   * four left-turn flyovers, the pair leaving the lifted road at LEVELS[2], the other pair at
--     LEVELS[1] (point-symmetric pairs, so the two on one level pass each other at the centre).
-- Then the automatic checks: decks that cross in plan need CLEAR studs between them; ramps never
-- run into a street, block, lot, farm or another freeway at grade; ramp ends join their road
-- only where it is at ground. A ramp that fails at every size and level is left out, and a
-- crossing whose roads have no room to lift stays at grade (the junction as it was).

local Flyovers = {}

local ROAD_W, RAMP_W = 60, 34
Flyovers.UPPER_H = 28
Flyovers.LEVELS = { 50, 70 }
Flyovers.CLEAR = 18
Flyovers.TIGHT_RADIUS = 120 -- a ramp tighter than this is laid again, wider, where there is room
Flyovers.EASY_RADIUS = 180 -- ... aiming for about this
local LANE_OFF = ROAD_W / 2 - RAMP_W / 2 -- 13: a ramp end is the road's outer lane
local SIDE_OFF = ROAD_W / 2 + RAMP_W / 2 + 6 -- 53: running beside the road
local TAPER = 220 -- diverge / merge length along the road
local LIFT_RAMP = 400 -- the lifted road's climb (28 over 400: 7 %, peak 10.5 %)
local GRADE = 0.075 -- a flyover's average climb (smoothstep peak 11 %)
local DROP = 0.03 -- ramp ends sit this far under the road they join (no z-fighting)
local SAMPLE = 20 -- ramp point spacing
local NEAR = 3600 -- only roads and obstacles this close to a crossing are checked
local MIN_RADIUS = 80 -- tightest curve a ramp may have (34 wide: it folds under 17)

type V = { x: number, a: number }
type Line = { name: string, index: number, pts: { V }, cum: { number }, total: number, closed: boolean }
type Lift = { s: number, flat: number, h: number }
type Sample = { x: number, a: number, h: number, half: number, owner: any, taper: boolean? }
export type Ramp = { name: string, width: number, points: { { number } } }
export type Site = { name: string, x: number, a: number, kind: string, upper: string?, ramps: number, note: string }
export type Design = {
	sites: { Site },
	ramps: { Ramp },
	lifts: { [string]: { Lift } },
	lines: { [string]: Line },
	pierHash: { [string]: { Sample } },
}

local function v(x: number, a: number): V
	return { x = x, a = a }
end
local function add(p: V, q: V, k: number): V
	return { x = p.x + q.x * k, a = p.a + q.a * k }
end
local function dist(p: V, q: V): number
	return math.sqrt((p.x - q.x) ^ 2 + (p.a - q.a) ^ 2)
end
local function right(d: V): V -- (x right of a, like the world frame): north (0, 1) -> east (1, 0)
	return { x = d.a, a = -d.x }
end
local function cross(p: V, q: V): number
	return p.x * q.a - p.a * q.x
end
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function makeLine(road: any, index: number): Line
	local pts, cum = {}, { 0 }
	for k, q in road.line do
		pts[k] = v(q[1], q[2])
		if k > 1 then
			cum[k] = cum[k - 1] + dist(pts[k], pts[k - 1])
		end
	end
	return { name = road.name, index = index, pts = pts, cum = cum, total = cum[#cum], closed = road.closed == true }
end

local function wrap(line: Line, s: number): number
	if line.closed then
		return s % line.total
	end
	return math.clamp(s, 0, line.total)
end
-- Position and unit heading at arc length s.
local function at(line: Line, s: number): (V, V)
	s = wrap(line, s)
	local lo, hi = 1, #line.pts
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if line.cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local p, q = line.pts[lo], line.pts[hi]
	local len = math.max(line.cum[hi] - line.cum[lo], 1e-6)
	local t = (s - line.cum[lo]) / len
	local d = { x = (q.x - p.x) / len, a = (q.a - p.a) / len }
	return add(p, d, t * len), d
end
-- Arc length of the nearest point on the line.
local function project(line: Line, p: V): (number, number)
	local best, bestS = math.huge, 0
	for k = 1, #line.pts - 1 do
		local a, b = line.pts[k], line.pts[k + 1]
		local ab = { x = b.x - a.x, a = b.a - a.a }
		local len2 = ab.x * ab.x + ab.a * ab.a
		local t = if len2 > 0 then math.clamp(((p.x - a.x) * ab.x + (p.a - a.a) * ab.a) / len2, 0, 1) else 0
		local d = dist(p, add(a, ab, t))
		if d < best then
			best, bestS = d, line.cum[k] + t * math.sqrt(len2)
		end
	end
	return bestS, best
end
local function gap(line: Line, s1: number, s2: number): number
	local d = math.abs(s1 - s2)
	if line.closed then
		d = math.min(d, line.total - d)
	end
	return d
end

local function liftHeight(lifts: { Lift }?, line: Line, s: number): number
	local h = 0
	for _, l in lifts or {} do
		local d = gap(line, s, l.s)
		if d <= l.flat then
			h = math.max(h, l.h)
		elseif d < l.flat + LIFT_RAMP then
			h = math.max(h, l.h * (1 - smooth((d - l.flat) / LIFT_RAMP)))
		end
	end
	return h
end

-- How high freeway `name` runs at arc length s along its MapPlan line.
function Flyovers.Height(design: Design, name: string, s: number): number
	local line = design.lines[name]
	return if line then liftHeight(design.lifts[name], line, s) else 0
end
-- Sample spacing for that freeway at s: fine wherever it climbs.
function Flyovers.Step(design: Design, name: string, s: number, default: number): number
	local line = design.lines[name]
	for _, l in design.lifts[name] or {} do
		if line and gap(line, s, l.s) < l.flat + LIFT_RAMP + 60 then
			return math.min(default, 30)
		end
	end
	return default
end

local CELL = 50
local function key(x: number, a: number): string
	return `{math.floor(x / CELL)},{math.floor(a / CELL)}`
end
local function hashAdd(hash: { [string]: { Sample } }, s: Sample)
	local k = key(s.x, s.a)
	hash[k] = hash[k] or {}
	table.insert(hash[k], s)
end
local function hashNear(hash: { [string]: { Sample } }, x: number, a: number, r: number): { Sample }
	local out = {}
	local n = math.ceil(r / CELL)
	local cx, ca = math.floor(x / CELL), math.floor(a / CELL)
	for i = cx - n, cx + n do
		for k = ca - n, ca + n do
			for _, s in hash[`{i},{k}`] or {} do
				table.insert(out, s)
			end
		end
	end
	return out
end
-- Is a pier at plan point (x, a) in a street's or lane's lanes? (BuildInterchanges only knows
-- its own roads; the streets come later from Server/StreetBuilder.)
function Flyovers.PierBlocked(design: Design, x: number, a: number): boolean
	for _, s in hashNear(design.pierHash, x, a, 60) do
		if (s.x - x) ^ 2 + (s.a - a) ^ 2 < (s.half + 6) ^ 2 then
			return true
		end
	end
	return false
end

-- A ramp: diverge taper along `src` (travel sign ss), a level run beside it, a cubic curve, a
-- run beside `dst` (sign ds), the merge taper. ds0/dt0 = how far before / after the crossing the
-- curve starts / ends. Returns plan samples { x, a, h, zone } (zone 1 = on src, 3 = on dst).
type Leg = { line: Line, s: number, sign: number }
local function rampSamples(
	src: Leg,
	dst: Leg,
	ds0: number,
	dt0: number,
	runS: number,
	runT: number,
	level: number
): { { any } }
	local pts: { { any } } = {}
	local function along(leg: Leg, d: number, off: number): (V, V)
		local p, t = at(leg.line, leg.s + leg.sign * d)
		local dir = { x = t.x * leg.sign, a = t.a * leg.sign }
		return add(p, right(dir), off), dir
	end
	-- diverge (d counts down to the crossing) and the run beside src
	local d0 = ds0 + runS + TAPER
	local d = d0
	while d > ds0 + runS do
		local u = smooth((d0 - d) / TAPER)
		local p = along(src, -d, LANE_OFF + (SIDE_OFF - LANE_OFF) * u)
		table.insert(pts, { p, 1 })
		d -= SAMPLE
	end
	while d > ds0 do
		table.insert(pts, { (along(src, -d, SIDE_OFF)), 2 })
		d -= SAMPLE
	end
	local p1, h1 = along(src, -ds0, SIDE_OFF)
	local p2, h2 = along(dst, dt0, SIDE_OFF)
	local chord = dist(p1, p2)
	local c1, c2 = add(p1, h1, chord * 0.5), add(p2, h2, -chord * 0.5)
	local fine: { V } = {}
	for k = 0, 400 do
		local t = k / 400
		local m = 1 - t
		local w0, w1, w2, w3 = m * m * m, 3 * m * m * t, 3 * m * t * t, t * t * t
		fine[k + 1] = v(w0 * p1.x + w1 * c1.x + w2 * c2.x + w3 * p2.x, w0 * p1.a + w1 * c1.a + w2 * c2.a + w3 * p2.a)
	end
	local walked = 0
	table.insert(pts, { p1, 2 })
	for k = 2, #fine do
		walked += dist(fine[k], fine[k - 1])
		if walked >= SAMPLE then
			walked = 0
			table.insert(pts, { fine[k], 2 })
		end
	end
	local e = 0
	while e < runT do
		table.insert(pts, { (along(dst, dt0 + e, SIDE_OFF)), 2 })
		e += SAMPLE
	end
	e = 0
	while e <= TAPER + 0.01 do
		local u = smooth(e / TAPER)
		table.insert(pts, { (along(dst, dt0 + runT + e, SIDE_OFF + (LANE_OFF - SIDE_OFF) * u)), 3 })
		e += SAMPLE
	end
	-- heights: ground on the tapers, a smoothstep climb to `level` and back over the middle
	local first, last = 0, 0
	for i, q in pts do
		if q[2] == 2 then
			first = if first == 0 then i else first
			last = i
		end
	end
	local mid = { 0 }
	for i = first + 1, last do
		mid[i - first + 1] = mid[i - first] + dist(pts[i][1], pts[i - 1][1])
	end
	local M = mid[#mid]
	local climb = math.min(level / GRADE, M / 2)
	for i, q in pts do
		local h = -DROP
		if q[2] == 2 and level > 0 then
			local m = mid[i - first + 1]
			h = level * math.min(smooth(m / climb), smooth((M - m) / climb))
		elseif q[2] == 2 then
			h = 0
		end
		q[3] = h
	end
	if level > 0 and M < 2 * level / GRADE then
		return {} -- too short to climb that high
	end
	-- too tight anywhere: a curve that folds back on itself put a slip's own barrier across its
	-- lane at the shallow link x ring crossings (deck scan 2026-11-25)
	for i = 2, #pts - 1 do
		local a, b, c = pts[i - 1][1], pts[i][1], pts[i + 1][1]
		local u, w = { x = b.x - a.x, a = b.a - a.a }, { x = c.x - b.x, a = c.a - b.a }
		local lu, lw = math.sqrt(u.x * u.x + u.a * u.a), math.sqrt(w.x * w.x + w.a * w.a)
		if lu > 1e-3 and lw > 1e-3 then
			local turn = math.acos(math.clamp((u.x * w.x + u.a * w.a) / (lu * lw), -1, 1))
			if turn > 1e-4 and (lu + lw) / 2 / turn < MIN_RADIUS then
				return {}
			end
		end
	end
	return pts
end

-- The tightest curve anywhere on a ramp's samples.
local function tightest(pts: { { any } }): number
	local best = math.huge
	for i = 2, #pts - 1 do
		local a, b, c = pts[i - 1][1], pts[i][1], pts[i + 1][1]
		local u, w = { x = b.x - a.x, a = b.a - a.a }, { x = c.x - b.x, a = c.a - b.a }
		local lu, lw = math.sqrt(u.x * u.x + u.a * u.a), math.sqrt(w.x * w.x + w.a * w.a)
		if lu > 1 and lw > 1 then
			local turn = math.acos(math.clamp((u.x * w.x + u.a * w.a) / (lu * lw), -1, 1))
			if turn > 1e-4 then
				best = math.min(best, (lu + lw) / 2 / turn)
			end
		end
	end
	return best
end

function Flyovers.Design(plan: any): Design
	local lines: { [string]: Line } = {}
	local byIndex: { [number]: Line } = {}
	for i, road in plan.roads do
		if road.kind == "freeway" then
			local line = makeLine(road, i)
			lines[road.name] = line
			byIndex[i] = line
		end
	end
	local design: Design = { sites = {}, ramps = {}, lifts = {}, lines = lines, pierHash = {} }

	-- 1. True crossroads: two freeways that both run on through the point (deduped within 300).
	type Cand = { x: number, a: number, l1: Line, l2: Line, s1: number, s2: number }
	local cands: { Cand } = {}
	local junctionsOn: { [string]: { { s: number, x: number, a: number, other: boolean } } } = {}
	for _, j in plan.junctions do
		local p = v(j.x, j.a)
		local fw: { Line } = {}
		for _, r in j.roads do
			if byIndex[r] then
				table.insert(fw, byIndex[r])
			end
		end
		-- a street or lane meeting here: neither freeway can lift anywhere near it
		local hasOther = #fw < #j.roads
		for _, line in fw do
			junctionsOn[line.name] = junctionsOn[line.name] or {}
			table.insert(junctionsOn[line.name], { s = (project(line, p)), x = j.x, a = j.a, other = hasOther })
		end
		for i = 1, #fw do
			for k = i + 1, #fw do
				local l1, l2 = fw[i], fw[k]
				local s1, s2 = project(l1, p), project(l2, p)
				local through = (l1.closed or (s1 > 150 and s1 < l1.total - 150))
					and (l2.closed or (s2 > 150 and s2 < l2.total - 150))
				local dup = false
				for _, c in cands do
					if dist(v(c.x, c.a), p) < 300 and ((c.l1 == l1 and c.l2 == l2) or (c.l1 == l2 and c.l2 == l1)) then
						dup = true
					end
				end
				if through and not dup and not hasOther then
					table.insert(cands, { x = j.x, a = j.a, l1 = l1, l2 = l2, s1 = s1, s2 = s2 })
				end
			end
		end
	end
	table.sort(cands, function(p, q)
		return if p.x ~= q.x then p.x < q.x else p.a < q.a
	end)

	-- 2. Lifts: the radial/link over the ring if it has room (no other junction on it within the
	-- climb), else the ring over it; neither = stays at grade.
	type Live = { site: Site, up: Leg, low: Leg }
	local live: { Live } = {}
	for _, c in cands do
		local pair = if c.l1.closed
			then { { c.l2, c.s2, c.l1, c.s1 }, { c.l1, c.s1, c.l2, c.s2 } }
			else { { c.l1, c.s1, c.l2, c.s2 }, { c.l2, c.s2, c.l1, c.s1 } }
		local site: Site = { name = `{c.l1.name}x{c.l2.name}`, x = c.x, a = c.a, kind = "grade", ramps = 0, note = "" }
		table.insert(design.sites, site)
		local why = ""
		for _, choice in pair do
			local up, sU, low, sL = choice[1], choice[2], choice[3], choice[4]
			local _, du = at(up, sU)
			local _, dl = at(low, sL)
			local sin = math.max(math.abs(cross(du, dl)), 0.3)
			local flat = (ROAD_W / 2 + 12) / sin + ROAD_W / 2 + 20
			local reach = flat + LIFT_RAMP + 150
			local ok = true
			for _, j in junctionsOn[up.name] or {} do
				if (j.other or dist(v(j.x, j.a), v(c.x, c.a)) > 250) and gap(up, j.s, sU) < reach then
					ok = false
					why = `{up.name} meets another road {math.floor(gap(up, j.s, sU))} away`
				end
			end
			-- the lower road must be at ground here, and the upper not lifted by a neighbour
			if liftHeight(design.lifts[low.name], low, sL) > 0.5 or liftHeight(design.lifts[up.name], up, sU) > 0.5 then
				ok = false
			end
			for _, l in design.lifts[up.name] or {} do
				if gap(up, l.s, sU) < 2 * (flat + LIFT_RAMP) then
					ok = false
				end
			end
			if ok then
				design.lifts[up.name] = design.lifts[up.name] or {}
				table.insert(design.lifts[up.name], { s = sU, flat = flat, h = Flyovers.UPPER_H })
				site.kind, site.upper = "lifted", up.name
				table.insert(
					live,
					{ site = site, up = { line = up, s = sU, sign = 1 }, low = { line = low, s = sL, sign = 1 } }
				)
				break
			end
		end
		if site.kind == "grade" then
			site.note = "no room to lift: " .. why
		end
	end

	-- 3. What a ramp must not hit: every road near a crossing (freeways at their new heights),
	-- town blocks, lots, farms (any height), parks and fields (at ground).
	local hash: { [string]: { Sample } } = {}
	local function nearSite(x: number, a: number): boolean
		for _, l in live do
			if (l.site.x - x) ^ 2 + (l.site.a - a) ^ 2 < NEAR * NEAR then
				return true
			end
		end
		return false
	end
	for i, road in plan.roads do
		if road.kind == "beltway" or road.kind == "bridge" or road.kind == "ramp" or road.kind == "apron" then
			continue
		end
		local line = byIndex[i] or makeLine(road, i)
		local half = (road.width or ROAD_W) / 2
		if road.kind == "street" or road.kind == "city" then
			half = 28 -- the asphalt of an 80-wide street; the sidewalks may go under a ramp
		end
		local s = 0
		while s <= line.total do
			local p = at(line, s)
			if nearSite(p.x, p.a) then
				local h = if byIndex[i] then liftHeight(design.lifts[line.name], line, s) else 0
				local sample = { x = p.x, a = p.a, h = h, half = half, owner = line }
				hashAdd(hash, sample)
				if not byIndex[i] then
					hashAdd(design.pierHash, sample)
				end
			end
			s += 10
		end
	end
	type Box = { x0: number, a0: number, x1: number, a1: number, any: boolean, kind: string }
	local boxes: { Box } = {}
	local function box(x0: number, a0: number, x1: number, a1: number, anyHeight: boolean, kind: string)
		if nearSite((x0 + x1) / 2, (a0 + a1) / 2) then
			table.insert(boxes, { x0 = x0, a0 = a0, x1 = x1, a1 = a1, any = anyHeight, kind = kind })
		end
	end
	for _, b in plan.blocks or {} do
		box(b.x0, b.a0, b.x1, b.a1, true, "block")
	end
	for _, b in plan.parks or {} do
		box(b.x0, b.a0, b.x1, b.a1, false, "park/field")
	end
	for _, b in plan.fields or {} do
		box(b.x0, b.a0, b.x1, b.a1, false, "park/field")
	end
	for _, f in plan.farms or {} do
		box(f.x - 90, f.a - 90, f.x + 90, f.a + 90, true, "farm")
	end
	for _, f in plan.lots or {} do
		box(f.x - 60, f.a - 60, f.x + 60, f.a + 60, true, "lot")
	end

	-- (`redo`: the ramp being laid again, its own old samples do not count)
	local function fits(pts: { { any } }, src: Line, dst: Line, redo: string?): (boolean, string)
		local half = RAMP_W / 2
		for _, q in pts do
			local p, zone, h = q[1], q[2], q[3]
			for _, b in boxes do
				if
					(b.any or h < Flyovers.CLEAR)
					and p.x > b.x0 - half - 8
					and p.x < b.x1 + half + 8
					and p.a > b.a0 - half - 8
					and p.a < b.a1 + half + 8
				then
					return false, b.kind
				end
			end
			for _, s in hashNear(hash, p.x, p.a, 120) do
				if redo and s.owner == redo then
					continue
				end
				local r = half + s.half + 3
				if (s.x - p.x) ^ 2 + (s.a - p.a) ^ 2 < r * r then
					local dh = math.abs(s.h - h)
					-- (two ramp ends side by side on the same road surface are fine too)
					local own = (zone == 1 and s.owner == src)
						or (zone == 3 and s.owner == dst)
						or (zone ~= 2 and s.taper == true)
					if own then
						if dh > 1 then
							return false, "joins a raised deck"
						end
					elseif dh < Flyovers.CLEAR then
						return false,
							`hits {if type(s.owner) == "table" then s.owner.name else s.owner} at {math.floor(h)}/{math.floor(
								s.h
							)}`
					end
				end
			end
		end
		return true, ""
	end
	local function accept(pts: { { any } }, name: string): any
		local list = {}
		for _, q in pts do
			table.insert(list, { q[1].x, q[1].a, q[3] })
			hashAdd(hash, { x = q[1].x, a = q[1].a, h = q[3], half = RAMP_W / 2, owner = name, taper = q[2] ~= 2 })
		end
		table.insert(design.ramps, { name = name, width = RAMP_W, points = list })
		return design.ramps[#design.ramps]
	end
	type Laid = { ramp: any, src: Leg, dst: Leg, level: number, radius: number }
	local laid: { Laid } = {}

	-- 4. Ramps per lifted crossing: the left flyovers first (they need the long runs), then the
	-- right slips, each trying a few sizes (and the other level) until one fits. The lefts off the
	-- lifted road take the top level: the slips off that road leave it late, and pass under them.
	local SLIP_D = { 140, 260, 420, 620, 800 }
	local LEFT_D = { 160, 320 }

	for _, l in live do
		local legs = {}
		for _, base in { l.up, l.low } do
			for _, sign in { 1, -1 } do
				table.insert(legs, { line = base.line, s = base.s, sign = sign, upper = base == l.up })
			end
		end
		local notes = {}
		local function heading(leg: any): V
			local _, t = at(leg.line, leg.s)
			return { x = t.x * leg.sign, a = t.a * leg.sign }
		end
		for _, turn in { "L", "R" } do
			for n, src in legs do
				local hs = heading(src)
				local dst
				for _, cand in legs do
					if cand.line ~= src.line then
						local c = cross(hs, heading(cand))
						if (turn == "R" and c < -0.2) or (turn == "L" and c > 0.2) then
							dst = cand
						end
					end
				end
				if not dst then
					continue
				end
				local name = `Fly_{l.site.name}_{turn}{n}`
				local done, slipWhy = false, ""
				if turn == "R" then
					for _, d1 in SLIP_D do
						for _, d2 in SLIP_D do
							if done then
								break
							end
							local pts = rampSamples(src, dst, d1, d2, 0, 0, 0)
							local ok, reason = fits(pts, src.line, dst.line)
							slipWhy = reason
							if #pts > 0 and ok then
								local ramp = accept(pts, name)
								table.insert(
									laid,
									{ ramp = ramp, src = src, dst = dst, level = 0, radius = tightest(pts) }
								)
								done = true
							end
						end
					end
				else
					local levels = if src.upper
						then { Flyovers.LEVELS[2], Flyovers.LEVELS[1] }
						else { Flyovers.LEVELS[1], Flyovers.LEVELS[2] }
					local why = ""
					for _, level in levels do
						for _, d in LEFT_D do
							if done then
								break
							end
							-- the runs beside the roads hold most of the climb and the descent
							local run = math.max(level / GRADE - d + 120, 200)
							local pts = rampSamples(src, dst, d, d, run, run, level)
							if #pts > 0 then
								local ok, reason = fits(pts, src.line, dst.line)
								if ok then
									local ramp = accept(pts, name)
									table.insert(
										laid,
										{ ramp = ramp, src = src, dst = dst, level = level, radius = tightest(pts) }
									)
									done = true
								else
									why = reason
								end
							end
						end
					end
					if not done then
						table.insert(notes, `left {n}: {why}`)
					end
				end
				if done then
					l.site.ramps += 1
				elseif turn == "R" then
					table.insert(notes, `right {n}: {slipWhy}`)
				end
			end
		end
		l.site.kind = if l.site.ramps >= 8 then "full" elseif l.site.ramps > 0 then "partial" else "lifted"
		l.site.note = if #notes > 0 then "no room: " .. table.concat(notes, ", ") else ""
	end

	-- 5. Ease the tight ones: the first size that fits is the smallest, so once every ramp has its
	-- place each tight ramp is laid again on the widest curve that still fits (Abdur 2026-12-26:
	-- cars hit the barrier on the Exit 10 loop). No ramp is ever lost to this.
	table.sort(laid, function(p, q)
		return if p.radius ~= q.radius then p.radius < q.radius else p.ramp.name < q.ramp.name
	end)
	for _, r in laid do
		if r.radius >= Flyovers.TIGHT_RADIUS then
			continue
		end
		local tries = {}
		for d1 = 140, 800, 60 do
			for d2 = 140, 800, 60 do
				if r.level > 0 and math.abs(d1 - d2) > 120 then
					continue
				end
				local run1 = if r.level > 0 then math.max(r.level / GRADE - d1 + 120, 200) else 0
				local run2 = if r.level > 0 then math.max(r.level / GRADE - d2 + 120, 200) else 0
				local pts = rampSamples(r.src, r.dst, d1, d2, run1, run2, r.level)
				local radius = if #pts > 0 then tightest(pts) else 0
				if radius > r.radius * 1.1 then
					table.insert(
						tries,
						{ pts = pts, radius = math.min(radius, Flyovers.EASY_RADIUS * 1.5), size = d1 + d2 }
					)
				end
			end
		end
		table.sort(tries, function(p, q)
			return if p.radius ~= q.radius then p.radius > q.radius else p.size < q.size
		end)
		for _, try in tries do
			if fits(try.pts, r.src.line, r.dst.line, r.ramp.name) then
				for _, cell in hash do
					for k = #cell, 1, -1 do
						if cell[k].owner == r.ramp.name then
							table.remove(cell, k)
						end
					end
				end
				local list = {}
				for _, q in try.pts do
					local p = q[1]
					table.insert(list, { p.x, p.a, q[3] })
					hashAdd(
						hash,
						{ x = p.x, a = p.a, h = q[3], half = RAMP_W / 2, owner = r.ramp.name, taper = q[2] ~= 2 }
					)
				end
				r.ramp.points = list
				break
			end
		end
	end

	return design
end

return Flyovers
