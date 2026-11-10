-- Lune tests for ScoreMath. Run from the repo root:
--   lune run src/Abdur/Dev/tests/ScoreMath.spec.luau

local Config = require("../../Shared/Config")
local ScoreMath = require("../../Shared/ScoreMath")

local cfg = Config.Scoring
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

local none = { laneSplit = false, oncoming = false }

-- Below MinMph scores nothing.
local points, labels = ScoreMath.nearMissPoints(cfg, cfg.MinMph - 1, 10, none)
check("below min speed", points, 0)
check("below min speed labels", #labels, 0)

-- At MinMph and far: base points, no labels.
points, labels = ScoreMath.nearMissPoints(cfg, cfg.MinMph, 10, none)
check("base points", points, cfg.BasePoints)
check("base labels", #labels, 0)

-- Double MinMph doubles points.
points = ScoreMath.nearMissPoints(cfg, cfg.MinMph * 2, 10, none)
check("speed scaling", points, cfg.BasePoints * 2)

-- Close call.
points, labels = ScoreMath.nearMissPoints(cfg, cfg.MinMph, cfg.CloseDistance, none)
check("close call points", points, cfg.BasePoints * cfg.CloseMultiplier)
check("close call label", labels[1], "CLOSE CALL")

-- Every bonus stacks, labels in order.
points, labels = ScoreMath.nearMissPoints(cfg, cfg.TopSpeedMph, 0, { laneSplit = true, oncoming = true })
local expected = math.floor(
	cfg.BasePoints
		* (cfg.TopSpeedMph / cfg.MinMph)
		* cfg.CloseMultiplier
		* cfg.LaneSplitMultiplier
		* cfg.OncomingMultiplier
		* cfg.TopSpeedMultiplier
)
check("all bonuses points", points, expected)
check("all bonuses label count", #labels, 4)
check("label order", table.concat(labels, ","), "CLOSE CALL,LANE SPLIT,ONCOMING,TOP SPEED")

-- NaN and negative input are rejected.
check("nan speed", (ScoreMath.nearMissPoints(cfg, 0 / 0, 1, none)), 0)
check("negative distance", (ScoreMath.nearMissPoints(cfg, 100, -1, none)), 0)

-- Multiplier.
check("multiplier 0", ScoreMath.multiplier(cfg, 0), 1)
check("multiplier 1", ScoreMath.multiplier(cfg, 1), 1)
check("multiplier 2", ScoreMath.multiplier(cfg, 2), 1 + cfg.MultiplierStep)
check("multiplier cap", ScoreMath.multiplier(cfg, 1000), cfg.MaxMultiplier)

-- Combo total and cash.
check("combo total", ScoreMath.comboTotal(cfg, 1000, 3), math.floor(1000 * (1 + 2 * cfg.MultiplierStep)))
check("score to cash", ScoreMath.scoreToCash(cfg, 1234), math.floor(1234 / cfg.ScorePerCash))

print(`{passes} passed, {failures} failed`)
if failures > 0 then
	error("ScoreMath tests failed")
end
