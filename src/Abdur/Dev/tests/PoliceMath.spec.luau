-- Lune tests for PoliceMath. Run from the repo root:
--   lune run src/Abdur/Dev/tests/PoliceMath.spec.luau

local Config = require("../../Shared/Config")
local PoliceMath = require("../../Shared/PoliceMath")

local cfg = Config.Police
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

local function near(name: string, actual: number, expected: number)
	check(name, math.abs(actual - expected) < 1e-6, true)
end

-- Stars from heat.
check("no heat", PoliceMath.starsForHeat(cfg, 0), 0)
check("just under 1 star", PoliceMath.starsForHeat(cfg, cfg.StarHeat[1] - 0.01), 0)
check("exactly 1 star", PoliceMath.starsForHeat(cfg, cfg.StarHeat[1]), 1)
check("3 stars", PoliceMath.starsForHeat(cfg, cfg.StarHeat[3] + 1), 3)
check("capped at max", PoliceMath.starsForHeat(cfg, 1e9), cfg.MaxStars)

-- Progress to next star.
near("progress at 0", PoliceMath.progressToNextStar(cfg, 0), 0)
near("progress halfway to 1", PoliceMath.progressToNextStar(cfg, cfg.StarHeat[1] / 2), 0.5)
near("progress halfway 1->2", PoliceMath.progressToNextStar(cfg, (cfg.StarHeat[1] + cfg.StarHeat[2]) / 2), 0.5)
near("progress at max", PoliceMath.progressToNextStar(cfg, 1e9), 1)

-- Cruiser counts and interceptor.
check("no cruisers at 0", PoliceMath.cruiserCount(cfg, 0), 0)
check("cruisers at 1", PoliceMath.cruiserCount(cfg, 1), cfg.CruisersPerStar[1])
check("cruisers clamp above max", PoliceMath.cruiserCount(cfg, 99), cfg.CruisersPerStar[cfg.MaxStars])
check("no interceptor at 4", PoliceMath.hasInterceptor(cfg, 4), false)
check("interceptor at 5", PoliceMath.hasInterceptor(cfg, 5), true)

-- Cruiser top speed.
near("cruiser speed 1 star", PoliceMath.cruiserMaxSpeed(cfg, 1, 100, false), 100 * cfg.CruiserSpeedFactor[1])
near("interceptor speed", PoliceMath.cruiserMaxSpeed(cfg, 5, 100, true), 100 * cfg.InterceptorSpeedFactor)
check("1-star cruisers are slower than the player", PoliceMath.cruiserMaxSpeed(cfg, 1, 100, false) < 100, true)

-- Forward speed: matches the player when on target, catches up, never exceeds max or goes negative.
near("on target", PoliceMath.forwardSpeed(cfg, 50, 100, 100, 200), 50)
near("catch up capped", PoliceMath.forwardSpeed(cfg, 50, 0, 1000, 1000), 50 + cfg.MaxCatchUp)
near("max speed cap", PoliceMath.forwardSpeed(cfg, 50, 0, 1000, 60), 60)
near("no reverse", PoliceMath.forwardSpeed(cfg, 0, 1000, 0, 100), 0)

-- Lateral speed.
near("lateral on target", PoliceMath.lateralSpeed(cfg, 5, 5), 0)
near("lateral right capped", PoliceMath.lateralSpeed(cfg, 0, 1000), cfg.MaxLateralSpeed)
near("lateral left capped", PoliceMath.lateralSpeed(cfg, 0, -1000), -cfg.MaxLateralSpeed)

print(`{passes} passed, {failures} failed`)
if failures > 0 then
	error("PoliceMath tests failed")
end
