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

-- Drifting.
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end
check("slip straight ahead", ScoreMath.slipAngle(0, 50), 0)
check("slip 45", near(ScoreMath.slipAngle(10, 10), 45), true)
check("slip ignores side", near(ScoreMath.slipAngle(-10, 10), 45), true)
check("slip pure sideways", near(ScoreMath.slipAngle(10, 0), 90), true)
check("slip reversing", ScoreMath.slipAngle(0, -10) > 90, true)
check("slip at rest", ScoreMath.slipAngle(0, 0), 0)

local drift = ScoreMath.newDrift()
local t = 0
local function step(seconds: number, mph: number, slip: number): (boolean, number)
	local endedAny, scored = false, 0
	local steps = math.floor(seconds * 10 + 0.5)
	for _ = 1, steps do
		t += 0.1
		local stepEnded, stepPoints = ScoreMath.stepDrift(cfg, drift, 0.1, t, mph, slip)
		if stepEnded then
			endedAny, scored = true, stepPoints
		end
	end
	return endedAny, scored
end
-- Too slow / too little angle / a spin: no drift.
step(1, cfg.DriftMinMph - 1, 30)
check("slow slide is no drift", drift.active, false)
step(1, 60, cfg.DriftMinAngle - 1)
check("small angle is no drift", drift.active, false)
step(1, 60, cfg.DriftMaxAngle + 1)
check("spin is no drift", drift.active, false)
-- 2 s at min speed and min angle = 2 * DriftPointsPerSecond, scored after the grace.
step(2, cfg.DriftMinMph, cfg.DriftMinAngle)
check("drift active while sliding", drift.active, true)
local ended, scored = step(0.4, 60, 0)
check("grace keeps the drift", ended, false)
ended, scored = step(0.3, 60, 0)
check("drift ends after grace", ended, true)
check("drift points", scored, math.floor(2 * cfg.DriftPointsPerSecond + 1e-6))
check("drift reset", drift.active or drift.points ~= 0, false)
-- Faster and wider scores more (angle bonus capped).
step(1, cfg.DriftMinMph * 2, cfg.DriftMinAngle * 100)
check("over max angle never starts", drift.active, cfg.DriftMinAngle * 100 <= cfg.DriftMaxAngle)
step(1, cfg.DriftMinMph * 2, cfg.DriftMinAngle * 2)
ended, scored = step(1, 60, 0)
check("fast wide drift", scored, math.floor(cfg.DriftPointsPerSecond * 2 * 2 + 1e-6))
-- Too short scores nothing.
step(cfg.DriftMinTime - 0.2, 60, 30)
ended, scored = step(1, 60, 0)
check("short slide ends", ended, true)
check("short slide scores 0", scored, 0)
-- Crash drops it.
step(1, 60, 30)
check("crash loses drift points", ScoreMath.loseDrift(drift) > 0, true)
check("crash ends drift", drift.active, false)

-- A finished drift joins the combo but never sets up a lane split.
local driftRun = ScoreMath.newRun()
ScoreMath.addNearMiss(cfg, driftRun, 100, 100, 1, carA)
ScoreMath.addDrift(cfg, driftRun, 100.1, 300)
check("drift extends combo", driftRun.comboCount, 2)
check("drift adds combo points", driftRun.comboPoints, 400)
check("drift resets combo timer", driftRun.comboExpiresAt, 100.1 + cfg.ComboWindow)
check("no lane split after drift", ScoreMath.isLaneSplit(cfg, driftRun, 100.2, -1, carB), false)
local cashT, cashN = ScoreMath.addDrift(cfg, driftRun, 200, 50)
check("expired combo cashes before a drift", cashN, 2)
check("expired combo total", cashT, ScoreMath.comboTotal(cfg, 400, 2))

-- Heat bonus while wanted.
check("heat x1 at 0 stars", ScoreMath.heatMultiplier(cfg, 0), 1)
check("heat x1 for NaN", ScoreMath.heatMultiplier(cfg, 0 / 0), 1)
check("heat 3 stars", ScoreMath.heatMultiplier(cfg, 3), 1 + 3 * cfg.HeatBonusPerStar)
check("heat floors stars", ScoreMath.heatMultiplier(cfg, 3.9), ScoreMath.heatMultiplier(cfg, 3))
local heatPoints, heatLabel = ScoreMath.applyHeat(cfg, 250, 0)
check("no heat keeps points", heatPoints, 250)
check("no heat no label", heatLabel, nil)
heatPoints, heatLabel = ScoreMath.applyHeat(cfg, 250, 3)
check("heat points rounded to 10", heatPoints % 10, 0)
check("heat points", heatPoints, math.floor(250 * (1 + 3 * cfg.HeatBonusPerStar) / 10 + 0.5) * 10)
check("heat label", heatLabel, "WANTED x" .. string.format("%.1f", 1 + 3 * cfg.HeatBonusPerStar):gsub("%.0$", ""))
heatPoints, heatLabel = ScoreMath.applyHeat(cfg, 0, 5)
check("heat zero points", heatPoints, 0)
check("heat zero points no label", heatLabel, nil)

-- Multi-takedowns.
local chain, mult, chainLabel = ScoreMath.takedownChain(cfg, nil, 0, 10)
check("takedown: first is single", chain, 1)
check("takedown: single x1", mult, 1)
check("takedown: single no label", chainLabel, nil)
chain, mult, chainLabel = ScoreMath.takedownChain(cfg, 10, 1, 10 + cfg.MultiTakedownWindow)
check("takedown: double at window edge", chain, 2)
check("takedown: double mult", mult, cfg.MultiTakedownMultipliers[2])
check("takedown: double label", chainLabel, "DOUBLE TAKEDOWN")
chain, _, chainLabel = ScoreMath.takedownChain(cfg, 12, 2, 13)
check("takedown: triple", chainLabel, "TRIPLE TAKEDOWN")
chain, mult, chainLabel = ScoreMath.takedownChain(cfg, 12, 5, 13)
check("takedown: pileup chain", chain, 6)
check("takedown: pileup caps mult", mult, cfg.MultiTakedownMultipliers[#cfg.MultiTakedownMultipliers])
check("takedown: pileup label", chainLabel, "PILEUP x6")
chain = ScoreMath.takedownChain(cfg, 10, 3, 10 + cfg.MultiTakedownWindow + 0.1)
check("takedown: too late resets", chain, 1)

-- Slipstream wake and SLINGSHOT window.
local fast = cfg.SlipstreamMinMph + 10
check("wake: in it", ScoreMath.inWake(cfg, 20, 1, fast), true)
check("wake: too slow", ScoreMath.inWake(cfg, 20, 1, cfg.SlipstreamMinMph), false)
check("wake: too close", ScoreMath.inWake(cfg, cfg.SlipstreamMinGap, 1, fast), false)
check("wake: too far", ScoreMath.inWake(cfg, cfg.SlipstreamMaxGap, 1, fast), false)
check("wake: off the line", ScoreMath.inWake(cfg, 20, cfg.SlipstreamOffLine, fast), false)
check("slingshot: never drafted", ScoreMath.isSlingshot(cfg, nil, 10), false)
check("slingshot: just left the wake", ScoreMath.isSlingshot(cfg, 9.5, 10), true)
check("slingshot: window edge", ScoreMath.isSlingshot(cfg, 10 - cfg.SlingshotWindow, 10), true)
check("slingshot: too late", ScoreMath.isSlingshot(cfg, 10 - cfg.SlingshotWindow - 0.1, 10), false)

print(`{passes} passed, {failures} failed`)
if failures > 0 then
	error("ScoreMath tests failed")
end
