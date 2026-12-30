-- Lune test for JunctionShape. From the repo root: lune run src/Abdur/Dev/tests/JunctionShape.spec.luau
local MapPlan = require("../../Shared/MapPlan")
local Shape = require("../../Shared/JunctionShape")

local plan = MapPlan.Get()
local t = os.clock()
Shape.Load(plan)
print(`shapes in {math.floor((os.clock() - t) * 1000)} ms`)

local failures = 0
local function want(ok: boolean, msg: string)
	if not ok then
		failures += 1
		if failures <= 25 then
			print("FAIL " .. msg)
		end
	end
end
local function near(a: number?, b: number, e: number?): boolean
	return a ~= nil and math.abs(a - b) <= (e or 0.1)
end

local n = { arms = 0, z = 0, stop = 0, bare = 0, bend = 0, sharp = 0 }
local plainList, bareList = {}, {}
for i, j in plan.junctions do
	local street, square, freeway, city = false, true, false, false
	for _, r in j.roads do
		local k = plan.roads[r].kind
		street = street or k == "street"
		freeway = freeway or k == "freeway"
		city = city or k == "city"
		square = square and #plan.roads[r].line == 2
		for _, o in j.roads do
			local sn = MapPlan.SinAt(plan.roads[r], plan.roads[o], j.x, j.a)
			square = square and (sn < 0.01 or sn > 0.999)
		end
	end
	local arms = Shape.Arms(plan, i)
	for _, arm in arms do
		n.arms += 1
		if arm.kind ~= "street" or city then
			continue
		end
		local id = `{i} road {plan.roads[arm.road].name} {arm.sign}`
		n.z += if arm.z then 1 else 0
		n.stop += if arm.stop then 1 else 0
		if arm.bend then
			n.bend += 1
			want(arm.z == nil and arm.stop == nil, "paint on a bend " .. id)
			continue
		end
		if arm.bare then
			table.insert(bareList, id)
		elseif not arm.z and #arms >= 3 then
			table.insert(plainList, id)
		end
		want(#arms < 3 or arm.bare or arm.stop ~= nil, "no stop line " .. id)
		if arm.z then
			-- stripes on this road only, behind both corners, with the stop line behind them
			want((arm.stop :: number) > (arm.z :: number) + 3.5, "stop line inside the stripes " .. id)
			for _, s in { 1, -1 } do
				want((arm.z :: number) - 3.5 >= arm.sides[s].p - 0.1, "stripes on the other road " .. id)
				want(
					arm.sides[s].f <= (arm.z :: number) + 7,
					`stripes end off the sidewalk {id} f {arm.sides[s].f} z {arm.z}`
				)
			end
		end
		if square and not freeway and #arms >= 3 and arm.z then
			want(near(arm.z, 34), `square stripes at {arm.z} {id}`)
			for _, s in { 1, -1 } do
				local side = arm.sides[s]
				want(
					(side.kind == nil and side.p == 0) or (near(side.p, 28) and near(side.f, 40)),
					`square corner p {side.p} f {side.f} {id}`
				)
			end
		end
	end
end
print(`{n.arms} arms, {n.z} crosswalks, {n.stop} stop lines, {n.bend} bend arms`)
print(`stop line only ({#plainList}): ` .. table.concat(plainList, "; "))
print(`no room for paint ({#bareList}): ` .. table.concat(bareList, "; "))
print(if failures == 0 then "OK" else `{failures} FAILED`)
if failures > 0 then
	error("failed")
end
