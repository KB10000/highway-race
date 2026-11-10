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

-- Crossing a spike line.
check("crossed forward", PoliceMath.crossed(90, 110, 100), true)
check("landed exactly on line", PoliceMath.crossed(90, 100, 100), true)
check("started on line", PoliceMath.crossed(100, 110, 100), false)
check("not reached", PoliceMath.crossed(80, 95, 100), false)
check("already past", PoliceMath.crossed(105, 120, 100), false)
check("backwards", PoliceMath.crossed(110, 90, 100), false)
check("loop jump back", PoliceMath.crossed(39600, 400, 1000), false)

-- Spike lanes.
local function lanesKey(lanes: { number }): string
	local parts = {}
	for _, lane in lanes do
		table.insert(parts, tostring(lane))
	end
	return table.concat(parts, ",")
end
check("spikes centre + right", lanesKey(PoliceMath.spikeLanes(2, 4, 2, true)), "2,3")
check("spikes centre + left", lanesKey(PoliceMath.spikeLanes(2, 4, 2, false)), "1,2")
check("spikes at left edge fall back right", lanesKey(PoliceMath.spikeLanes(1, 4, 2, false)), "1,2")
check("spikes at right edge fall back left", lanesKey(PoliceMath.spikeLanes(4, 4, 2, true)), "3,4")
check("spikes off-road use lane 1", lanesKey(PoliceMath.spikeLanes(nil, 4, 1, true)), "1")
check("spikes never cover every lane", #PoliceMath.spikeLanes(2, 4, 4, true), 3)
check("spikes on a 1-lane road", #PoliceMath.spikeLanes(1, 1, 2, true), 0)

print(`{passes} passed, {failures} failed`)
if failures > 0 then
	error("PoliceMath tests failed")
end
