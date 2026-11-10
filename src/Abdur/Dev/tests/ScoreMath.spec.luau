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

-- Run flow: combos, expiry, lane splits, crashes, bank, bust.
local carA, carB, carC = {}, {}, {}
local run = ScoreMath.newRun()

local cashed, count = ScoreMath.addNearMiss(cfg, run, 0, 100, -1, carA)
check("first miss starts a combo", run.comboCount, 1)
check("first miss cashes nothing", cashed + count, 0)
check("combo expires after the window", run.comboExpiresAt, cfg.ComboWindow)
check("not a lane split on its own", ScoreMath.isLaneSplit(cfg, run, 0.1, -1, carB), false)
check("other side, other car, in time = lane split", ScoreMath.isLaneSplit(cfg, run, 0.1, 1, carB), true)
check("same car never splits", ScoreMath.isLaneSplit(cfg, run, 0.1, 1, carA), false)
check("too slow for a split", ScoreMath.isLaneSplit(cfg, run, cfg.LaneSplitWindow + 0.01, 1, carB), false)

ScoreMath.addNearMiss(cfg, run, 1, 200, 1, carB)
check("second miss extends the combo", run.comboCount, 2)
check("combo points add up", run.comboPoints, 300)
check("not expired inside the window", ScoreMath.comboExpired(run, 1 + cfg.ComboWindow - 0.01), false)
check("expired after the window", ScoreMath.comboExpired(run, 1 + cfg.ComboWindow), true)

-- A miss after the window cashes the old combo first, then starts a new one.
local late = 1 + cfg.ComboWindow + 0.5
cashed, count = ScoreMath.addNearMiss(cfg, run, late, 50, -1, carC)
check("late miss cashes the old combo", cashed, ScoreMath.comboTotal(cfg, 300, 2))
check("late miss reports old combo size", count, 2)
check("run score holds the cashed combo", run.runScore, ScoreMath.comboTotal(cfg, 300, 2))
check("new combo started", run.comboCount, 1)
check("new combo points", run.comboPoints, 50)

-- Crash loses only the active combo.
local before = run.runScore
check("crash returns combo points", ScoreMath.crash(run), 50)
check("crash clears combo", run.comboCount, 0)
check("crash keeps run score", run.runScore, before)
check("no lane split right after a crash", ScoreMath.isLaneSplit(cfg, run, late + 0.1, 1, carA), false)

-- Bank includes an active combo plus the bonus.
ScoreMath.addNearMiss(cfg, run, 10, 100, 1, carA)
ScoreMath.addNearMiss(cfg, run, 10.5, 100, -1, carB)
local comboValue = ScoreMath.comboTotal(cfg, 200, 2)
local expectedBanked = before + comboValue
local cash, banked, comboTotal, comboCount = ScoreMath.bank(cfg, run, 75)
check("bank cashes the combo", comboTotal, comboValue)
check("bank combo count", comboCount, 2)
check("bank score", banked, expectedBanked)
check("bank cash includes bonus", cash, ScoreMath.scoreToCash(cfg, expectedBanked) + 75)
check("bank empties the run", run.runScore + run.comboPoints + run.comboCount, 0)
check("bank with nothing pays only the bonus", (ScoreMath.bank(cfg, run, 10)), 10)

-- Bust loses run + combo points.
ScoreMath.addNearMiss(cfg, run, 20, 100, 1, carA)
ScoreMath.cashInCombo(cfg, run)
ScoreMath.addNearMiss(cfg, run, 30, 40, 1, carB)
check("bust loses run and combo", ScoreMath.loseRun(run), 140)
check("bust empties the run", run.runScore + run.comboPoints + run.comboCount, 0)
check("cash-in with no combo is a no-op", select(2, ScoreMath.cashInCombo(cfg, run)), 0)

print(`{passes} passed, {failures} failed`)
if failures > 0 then
	error("ScoreMath tests failed")
end
