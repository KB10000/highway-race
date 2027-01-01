-- Lune tests for BlastMath. Run from the repo root:
--   lune run src/Abdur/Dev/tests/BlastMath.spec.luau

local BlastMath = require("../../Shared/BlastMath")

local failures = 0
local passes = 0

local function check(name: string, ok: boolean)
	if ok then
		passes += 1
	else
		failures += 1
		print(`FAIL {name}`)
	end
end

local hatch, sedan, bus, semi =
	BlastMath.Size(12, 1), BlastMath.Size(15, 1), BlastMath.Size(36, 1), BlastMath.Size(60, 1)
check("bigger vehicle, bigger blast", hatch < sedan and sedan < bus and bus < semi)
check("a lone sedan stays about its own length", sedan * 1.3 <= 15 * 1.25)
check("a lone sedan is under half a bus", sedan < bus / 2)
check("each car in the pile adds", BlastMath.Size(15, 2) > sedan and BlastMath.Size(15, 3) > BlastMath.Size(15, 2))
check("a four-car pile is huge", BlastMath.Size(15, 4) > sedan * 2)
check("piles are capped", BlastMath.Size(36, 20) <= 38 and BlastMath.Size(15, 20) <= 38)
check("a pile never shrinks a big truck", BlastMath.Size(60, 5) >= semi)
check("odd sizes are safe", BlastMath.Size(0, 0) >= 9 and BlastMath.Size(500, 1) <= 50)

local smallRadius, smallPower = BlastMath.Force(sedan)
local bigRadius, bigPower = BlastMath.Force(bus)
check("force follows size", smallRadius < bigRadius and smallPower < bigPower)
check("a sedan pushes less than the old one-size blast", smallRadius < 24 and smallPower < 75000)
check("the reach is capped", (BlastMath.Force(1000)) <= 32)

check("a bump between players does not explode", BlastMath.Players(40) == nil)
local hard, harder = BlastMath.Players(80), BlastMath.Players(150)
check("players: harder is bigger", hard ~= nil and harder ~= nil and hard < harder and hard > sedan)

check("a chain is rare from one blast", BlastMath.ChainChance(0) < 0.1)
check("likelier in a row of blasts", BlastMath.ChainChance(3) > BlastMath.ChainChance(1))
check("never certain", BlastMath.ChainChance(50) <= 0.5)

print(`BlastMath: {passes} passed, {failures} failed`)
if failures > 0 then
	error("tests failed")
end
