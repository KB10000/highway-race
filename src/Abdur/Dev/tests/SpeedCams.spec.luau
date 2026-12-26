--!strict
-- lune run src/Abdur/Dev/tests/SpeedCams.spec.luau
local Cams = require("../../Shared/SpeedCams")
local MapPlan = require("../../Shared/MapPlan")

local failed = 0
local function check(name: string, got: any, want: any)
	if got ~= want then
		failed += 1
		print(`FAIL {name}: got {got}, want {want}`)
	end
end

local plan = MapPlan.Get()
local ids = {}
for _, s in Cams.Spots do
	check(`{s.id} once`, ids[s.id], nil)
	ids[s.id] = true
	check(`{s.id} direction`, math.abs(s.dx ^ 2 + s.da ^ 2 - 1) < 0.01, true)
	-- on a road that runs the same way
	local near = math.huge
	for _, road in plan.roads do
		for k = 2, #road.line do
			local p, q = road.line[k - 1], road.line[k]
			local vx, va = q[1] - p[1], q[2] - p[2]
			local len = math.sqrt(vx * vx + va * va)
			if len > 0 and math.abs(vx / len * s.dx + va / len * s.da) > 0.99 then
				local t = math.clamp(((s.x - p[1]) * vx + (s.a - p[2]) * va) / (len * len), 0, 1)
				near = math.min(near, math.sqrt((p[1] + vx * t - s.x) ^ 2 + (p[2] + va * t - s.a) ^ 2))
			end
		end
	end
	check(`{s.id} on its road`, near < 2, true)
	for _, way in { 1, -1 } do
		local x, a = s.dx * 20 * way, s.da * 20 * way
		check(`{s.id} crossed {way}`, Cams.Crossed(s, s.x - x, s.a - a, s.x + x, s.a + a), true)
		check(`{s.id} not yet {way}`, Cams.Crossed(s, s.x - x * 2, s.a - a * 2, s.x - x, s.a - a), false)
	end
	local ox, oa = s.da * s.width, -s.dx * s.width
	check(
		`{s.id} beside the road`,
		Cams.Crossed(s, s.x + ox - s.dx * 20, s.a + oa - s.da * 20, s.x + ox + s.dx * 20, s.a + oa + s.da * 20),
		false
	)
end
check("twelve", #Cams.Spots, 12)
local clean = Cams.Clean({ Avenue = 143.7, Boulevard = "x", LinkWest = 5, Gone = 90, SpurNorth = 1e9 })
check("clean keeps", clean.Avenue, 143)
check("clean drops text", clean.Boulevard, nil)
check("clean drops slow", clean.LinkWest, nil)
check("clean drops unknown", clean.Gone, nil)
check("clean drops absurd", clean.SpurNorth, nil)
print(if failed == 0 then "SpeedCams: all checks passed" else `SpeedCams: {failed} failed`)
