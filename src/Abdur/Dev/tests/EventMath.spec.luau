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

local gates = M.gates({ { 0, 0 }, { 1600, 0 }, { 1600, 1600 } }, 800, 8)
check("a gate every 800 studs", #gates, 4)
check("the first one", gates[1][1], 800)
check("round the corner", gates[3][2], 800)
check("the finish is the end of the road", gates[4][2], 1600)
check("never more than the most", #M.gates({ { 0, 0 }, { 20000, 0 } }, 800, 8), 8)
check("a short road still has a finish", #M.gates({ { 0, 0 }, { 100, 0 } }, 800, 8), 1)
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
