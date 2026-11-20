-- Lune tests for the performance pass rules (Shared/Quality, Server/ShadowPass). Run from
-- the repo root:
--   lune run src/Abdur/Dev/tests/Quality.spec.luau

local Quality = require("../../Shared/Quality")
local ShadowPass = require("../../Server/ShadowPass")

local failures = 0
local passes = 0

local function check(name: string, actual: any, expected: any)
	if actual == expected then
		passes += 1
	else
		failures += 1
		print(`FAIL {name}: expected {expected}, got {actual}`)
	end
end

-- Which budget.
check("phone on Auto is low", Quality.Pick(nil, true, 0).low, true)
check("PC on Automatic is high", Quality.Pick(nil, false, 0).low, false)
check("PC slider 3 is low", Quality.Pick("Auto", false, 3).low, true)
check("PC slider 5 is high", Quality.Pick("Auto", false, 5).low, false)
check("phone forced High", Quality.Pick("High", true, 0).low, false)
check("PC forced Low", Quality.Pick("Low", false, 10).low, true)
check("unknown slider reading is high", Quality.Pick(nil, false, nil).low, false)

-- Low is always the smaller budget.
local high, low = Quality.High, Quality.Low
for _, key in { "lightRadius", "lamps", "carBeams", "cones", "tails", "signs", "crowd", "hangoutRadius" } do
	check(`low {key} below high`, (low :: any)[key] < (high :: any)[key], true)
end
check("low has no bloom", low.effects, false)
check("modes cycle list", table.concat(Quality.Modes, ","), "Auto,Low,High")

-- Shadow rule. Sizes are plain {X,Y,Z} tables here (no Vector3 in Lune).
local function part(x: number, y: number, z: number, extra: { [string]: any }?): any
	local p: any = {
		anchored = true,
		castShadow = true,
		size = { X = x, Y = y, Z = z },
		neon = false,
		transparency = 0,
		canCollide = true,
	}
	for k, v in extra or {} do
		p[k] = v
	end
	return p
end
check("small bin drops", ShadowPass.ShouldDrop(part(2, 3, 2)), true)
check("building wall keeps", ShadowPass.ShouldDrop(part(40, 60, 2)), false)
check("neon sign drops", ShadowPass.ShouldDrop(part(20, 6, 1, { neon = true })), true)
check("glass skin drops", ShadowPass.ShouldDrop(part(30, 80, 0.3, { transparency = 0.75 })), true)
check("thin trim strip drops", ShadowPass.ShouldDrop(part(40, 0.3, 1, { canCollide = false })), true)
check("thin solid deck keeps", ShadowPass.ShouldDrop(part(40, 0.3, 40)), false)
check("unanchored car part keeps", ShadowPass.ShouldDrop(part(2, 2, 2, { anchored = false })), false)
check("already off stays off", ShadowPass.ShouldDrop(part(2, 2, 2, { castShadow = false })), false)

print(`Quality: {passes} passed, {failures} failed`)
if failures > 0 then
	error(`{failures} failure(s)`)
end
