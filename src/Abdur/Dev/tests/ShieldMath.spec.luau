--!strict
-- lune run src/Abdur/Dev/tests/ShieldMath.spec.luau
local Shield = require("../../Shared/ShieldMath")

local failed = 0
local function check(name: string, got: any, want: any)
	if got ~= want then
		failed += 1
		print(`FAIL {name}: got {got}, want {want}`)
	end
end

-- Three crashes, then nothing.
local hits, soak = Shield.Hits, 0
for i = 1, 3 do
	local blocked
	blocked, hits, soak = Shield.Take(hits, soak, 5, 0.12, false)
	check(`crash {i} blocked`, blocked, true)
	check(`crash {i} hits left`, hits, 3 - i)
end
check("no shield, no block", (Shield.Take(0, 0, 5, 0.12, false)), false)
-- The rest of the crash that broke it is still blocked.
check("same crash as the break", (Shield.Take(0, 0, 0.3, 0.3, false)), true)
-- One crash, several reports: one hit.
local _, left = Shield.Take(2, 0, 0.4, 0.2, false)
check("same crash counts once", left, 2)
-- Bullets: two rifle hits together cost one.
local _, h1, s1 = Shield.Take(3, 0, 5, 0.065, true)
check("first bullet costs nothing", h1, 3)
local _, h2, s2 = Shield.Take(h1, s1, 5, 0.065, true)
check("second bullet costs a hit", h2, 2)
check("soak starts again", s2, 0)
-- A light bump is blocked and costs nothing yet.
local bumped, h3 = Shield.Take(3, 0, 5, 0.03, false)
check("bump blocked", bumped, true)
check("bump is free", h3, 3)

if failed > 0 then
	error(`{failed} failed`)
end
print("ShieldMath: all passed")
