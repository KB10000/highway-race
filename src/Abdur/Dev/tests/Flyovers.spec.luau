-- Lune tests for tools/roblox/Flyovers (the Springfield-style stacks). Run from the repo root:
--   lune run src/Abdur/Dev/tests/Flyovers.spec.luau
-- Every true freeway crossroads is designed; each built ramp's decks clear every other deck it
-- crosses by CLEAR studs, ramps start and end on their roads at ground, and climb no steeper
-- than 12 %.

local MapPlan = require("../../Shared/MapPlan")
local Flyovers = require("../../../../tools/roblox/Flyovers")

local failures = 0
local function fail(msg: string)
	failures += 1
	if failures <= 30 then
		print("FAIL " .. msg)
	end
end

local t0 = os.clock()
local design = Flyovers.Design(MapPlan.Get())
print(string.format("design: %d sites, %d ramps (%.2f s)", #design.sites, #design.ramps, os.clock() - t0))
local kinds = {}
for _, s in design.sites do
	kinds[s.kind] = (kinds[s.kind] or 0) + 1
	print(
		string.format(
			"  %-34s %5.0f,%5.0f %-8s up=%-14s ramps=%d %s",
			s.name,
			s.x,
			s.a,
			s.kind,
			s.upper or "-",
			s.ramps,
			s.note
		)
	)
end
if #design.sites < 16 then
	fail(`only {#design.sites} crossroads found, want 16`)
end
if (kinds.full or 0) + (kinds.partial or 0) < 8 then
	fail("fewer than 8 crossings got flyover ramps")
end

-- clearance between every pair of ramps, and grades
for i, r in design.ramps do
	local pts = r.points
	if pts[1][3] > 0.5 or pts[#pts][3] > 0.5 then
		fail(`{r.name}: an end is off the ground`)
	end
	for k = 2, #pts do
		local run = math.sqrt((pts[k][1] - pts[k - 1][1]) ^ 2 + (pts[k][2] - pts[k - 1][2]) ^ 2)
		if run > 1 and math.abs(pts[k][3] - pts[k - 1][3]) / run > 0.12 then
			fail(`{r.name}: grade {math.floor(math.abs(pts[k][3] - pts[k - 1][3]) / run * 100)} % at point {k}`)
			break
		end
	end
	-- no curve tighter than 75 (a fold puts the ramp's own barrier across its lane)
	for k = 2, #pts - 1 do
		local ux, ua = pts[k][1] - pts[k - 1][1], pts[k][2] - pts[k - 1][2]
		local wx, wa = pts[k + 1][1] - pts[k][1], pts[k + 1][2] - pts[k][2]
		local lu, lw = math.sqrt(ux * ux + ua * ua), math.sqrt(wx * wx + wa * wa)
		if lu > 1e-3 and lw > 1e-3 then
			local turn = math.acos(math.clamp((ux * wx + ua * wa) / (lu * lw), -1, 1))
			if turn > 1e-4 and (lu + lw) / 2 / turn < 75 then
				fail(`{r.name}: curve radius {math.floor((lu + lw) / 2 / turn)} at point {k}`)
				break
			end
		end
	end
	for k = i + 1, #design.ramps do
		local o = design.ramps[k]
		local bad = false
		for _, p in pts do
			for _, q in o.points do
				local ends = p[3] < 0 and q[3] < 0 -- both still on a road surface (ends side by side)
				if
					not bad
					and not ends
					and (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 < 37 ^ 2
					and math.abs(p[3] - q[3]) < Flyovers.CLEAR
				then
					fail(`{r.name} and {o.name} cross {math.floor(math.abs(p[3] - q[3]))} apart`)
					bad = true
				end
			end
		end
	end
end

if failures == 0 then
	print("Flyovers.spec: all passed")
else
	print(`Flyovers.spec: {failures} failures`)
end
