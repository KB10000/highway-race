--!strict
-- lune run src/Abdur/Dev/tests/EventMath.spec.luau
local M = require("../../Shared/EventMath")

local failed = 0
local function check(name: string, got: any, want: any)
	if got ~= want then
		failed += 1
		print(`FAIL {name}: got {got}, want {want}`)
	end
end

local corner = { { 0, 0 }, { 1600, 0 }, { 1600, 1600 } }
local gates, step = M.gates(corner, 800, 2, 8)
check("a gate every 800 studs", #gates, 4)
check("studs between them", step, 800)
check("the first one", gates[1][1], 800)
check("the way through it", gates[1][3], 1)
check("not in the corner itself", gates[2][1] < 1600 or gates[2][2] > 0, true)
check("round the corner", gates[3][2], 800)
check("the finish is the end of the road", gates[4][2], 1600)
check("never more than the most", #M.gates({ { 0, 0 }, { 20000, 0 } }, 800, 5, 8), 8)
check("never fewer than the least", #M.gates({ { 0, 0 }, { 2000, 0 } }, 800, 5, 8), 5)
local moved = M.gates({ { 0, 0 }, { 4000, 0 } }, 800, 5, 8, function(x)
	return math.abs(x - 800) > 45
end)
check("moves out of a junction", math.abs(moved[1][1] - 800) > 45, true)
local a, b, c = { gate = 2, left = 300 }, { gate = 3, left = 700 }, { gate = 2, left = 100 }
check("most gates leads", M.place(b, { a, b, c }), 1)
check("then the nearer one", M.place(c, { a, b, c }), 2)
check("last", M.place(a, { a, b, c }), 3)
check("winner's pay", M.pay(1), 6000)
check("fourth gets nothing", M.pay(4), 0)
if failed > 0 then
	error(`{failed} failed`)
end
print("EventMath: all passed")
