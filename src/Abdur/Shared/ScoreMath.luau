--!strict
-- Pure scoring formulas. No Roblox APIs and no requires, so Lune tests can load it.

local ScoreMath = {}

export type ScoringConfig = {
	LaneSplitWindow: number,
	ComboWindow: number,
	MinMph: number,
	BasePoints: number,
	CloseDistance: number,
	CloseMultiplier: number,
	LaneSplitMultiplier: number,
	OncomingMultiplier: number,
	TopSpeedMph: number,
	TopSpeedMultiplier: number,
	MultiplierStep: number,
	MaxMultiplier: number,
	HeatBonusPerStar: number,
	SlipstreamMinMph: number,
	SlipstreamMinGap: number,
	SlipstreamMaxGap: number,
	SlipstreamOffLine: number,
	SlingshotWindow: number,
	SlingshotMultiplier: number,
	MultiTakedownWindow: number,
	MultiTakedownMultipliers: { number },
	ScorePerCash: number,
}

export type NearMissFlags = {
	laneSplit: boolean,
	oncoming: boolean,
}

-- Points for one near miss and the bonus labels earned. Returns 0 points (and no
-- labels) below MinMph or for invalid input.
function ScoreMath.nearMissPoints(
	config: ScoringConfig,
	mph: number,
	distance: number,
	flags: NearMissFlags
): (number, { string })
	if mph ~= mph or distance ~= distance or mph < config.MinMph or distance < 0 then
		return 0, {}
	end

	local labels = {}
	local points = config.BasePoints * (mph / config.MinMph)

	if distance <= config.CloseDistance then
		points *= config.CloseMultiplier
		table.insert(labels, "CLOSE CALL")
	end
	if flags.laneSplit then
		points *= config.LaneSplitMultiplier
		table.insert(labels, "LANE SPLIT")
	end
	if flags.oncoming then
		points *= config.OncomingMultiplier
		table.insert(labels, "ONCOMING")
	end
	if mph >= config.TopSpeedMph then
		points *= config.TopSpeedMultiplier
		table.insert(labels, "TOP SPEED")
	end

	return math.floor(points), labels
end

-- Combo multiplier for a combo of `comboCount` near misses (x1 for the first).
function ScoreMath.multiplier(config: ScoringConfig, comboCount: number): number
	if comboCount <= 1 then
		return 1
	end
	return math.min(1 + (comboCount - 1) * config.MultiplierStep, config.MaxMultiplier)
end

-- Multi-takedowns. `previousAt` / `previousChain`: the last takedown's time and chain
-- length (nil = none yet). Returns the new chain length, the points multiplier and the
-- popup label (nil for a single takedown).
function ScoreMath.takedownChain(
	config: ScoringConfig,
	previousAt: number?,
	previousChain: number,
	now: number
): (number, number, string?)
	local chain = if previousAt and now - previousAt <= config.MultiTakedownWindow then previousChain + 1 else 1
	local multipliers = config.MultiTakedownMultipliers
	local multiplier = multipliers[math.min(chain, #multipliers)]
	local label = if chain == 2
		then "DOUBLE TAKEDOWN"
		elseif chain == 3 then "TRIPLE TAKEDOWN"
		elseif chain >= 4 then `PILEUP x{chain}`
		else nil
	return chain, multiplier, label
end

-- In another car's wake (Nafis's slipstream): `ahead` studs in front along our heading,
-- `offLine` studs from our line, going `mph`.
function ScoreMath.inWake(config: ScoringConfig, ahead: number, offLine: number, mph: number): boolean
	return mph > config.SlipstreamMinMph
		and ahead > config.SlipstreamMinGap
		and ahead < config.SlipstreamMaxGap
		and offLine < config.SlipstreamOffLine
end

-- A near miss at `now` is a SLINGSHOT if we were in a wake within SlingshotWindow s.
function ScoreMath.isSlingshot(config: ScoringConfig, lastWake: number?, now: number): boolean
	return lastWake ~= nil and now - lastWake >= 0 and now - lastWake <= config.SlingshotWindow
end

-- Heat bonus while wanted: x(1 + stars * HeatBonusPerStar). 0 stars (or bad input) = x1.
function ScoreMath.heatMultiplier(config: ScoringConfig, stars: number): number
	if stars ~= stars or stars < 1 then
		return 1
	end
	return 1 + math.floor(stars) * config.HeatBonusPerStar
end

-- Stunt points with the heat bonus applied (rounded to 10) and the popup label for it
-- ("WANTED x1.6"), or the points unchanged and nil when not wanted.
function ScoreMath.applyHeat(config: ScoringConfig, points: number, stars: number): (number, string?)
	local mult = ScoreMath.heatMultiplier(config, stars)
	if mult <= 1 or points <= 0 then
		return points, nil
	end
	local heated = math.floor(points * mult / 10 + 0.5) * 10
	local shown = string.format("%.1f", mult):gsub("%.0$", "")
	return heated, `WANTED x{shown}`
end

-- Score a finished combo adds to the run.
function ScoreMath.comboTotal(config: ScoringConfig, comboPoints: number, comboCount: number): number
	return math.floor(comboPoints * ScoreMath.multiplier(config, comboCount))
end

-- Cash awarded for banking `score` points.
function ScoreMath.scoreToCash(config: ScoringConfig, score: number): number
	return math.floor(score / config.ScorePerCash)
end

-- One player's run: the unbanked score plus the active combo. Every rule about how the
-- run changes lives in the functions below, so Lune can test it without Roblox.
export type RunState = {
	runScore: number,
	comboPoints: number,
	comboCount: number,
	comboExpiresAt: number,
	lastMissTime: number?,
	lastMissSide: number?, -- -1 = traffic car was on the left, 1 = on the right
	lastMissCar: any, -- identity of the last traffic car passed
}

function ScoreMath.newRun(): RunState
	return {
		runScore = 0,
		comboPoints = 0,
		comboCount = 0,
		comboExpiresAt = 0,
		lastMissTime = nil,
		lastMissSide = nil,
		lastMissCar = nil,
	}
end

local function clearCombo(run: RunState)
	run.comboPoints = 0
	run.comboCount = 0
	run.comboExpiresAt = 0
	run.lastMissTime = nil
	run.lastMissSide = nil
	run.lastMissCar = nil
end

-- A near miss on `side` within LaneSplitWindow of one on the other side, on a different car.
function ScoreMath.isLaneSplit(config: ScoringConfig, run: RunState, now: number, side: number, car: any): boolean
	return run.lastMissTime ~= nil
		and now - run.lastMissTime <= config.LaneSplitWindow
		and run.lastMissSide ~= side
		and run.lastMissCar ~= car
end

-- Whether the active combo has run out and should cash in.
function ScoreMath.comboExpired(run: RunState, now: number): boolean
	return run.comboCount > 0 and now >= run.comboExpiresAt
end

-- Adds the active combo (with its multiplier) to the run score.
-- Returns (total added, near misses in the combo); (0, 0) when there was no combo.
function ScoreMath.cashInCombo(config: ScoringConfig, run: RunState): (number, number)
	if run.comboCount == 0 then
		return 0, 0
	end
	local total = ScoreMath.comboTotal(config, run.comboPoints, run.comboCount)
	local count = run.comboCount
	run.runScore += total
	clearCombo(run)
	return total, count
end

-- Adds a scored near miss to the combo. A combo that had already run out cashes in
-- first; returns that cash-in as (total, count), or (0, 0).
function ScoreMath.addNearMiss(
	config: ScoringConfig,
	run: RunState,
	now: number,
	points: number,
	side: number,
	car: any
): (number, number)
	local cashedTotal, cashedCount = 0, 0
	if ScoreMath.comboExpired(run, now) then
		cashedTotal, cashedCount = ScoreMath.cashInCombo(config, run)
	end
	run.comboCount += 1
	run.comboPoints += points
	run.comboExpiresAt = now + config.ComboWindow
	run.lastMissTime = now
	run.lastMissSide = side
	run.lastMissCar = car
	return cashedTotal, cashedCount
end

-- A crash throws away the active combo (the banked-later run score is kept).
-- Returns the combo points lost.
function ScoreMath.crash(run: RunState): number
	local lost = run.comboPoints
	clearCombo(run)
	return lost
end

-- Banks the run (active combo included) into cash plus `bonusCash`.
-- Returns (cash, score banked, combo total cashed, combo count).
function ScoreMath.bank(config: ScoringConfig, run: RunState, bonusCash: number?): (number, number, number, number)
	local comboTotal, comboCount = ScoreMath.cashInCombo(config, run)
	local banked = run.runScore
	local cash = ScoreMath.scoreToCash(config, banked) + math.floor(bonusCash or 0)
	run.runScore = 0
	return cash, banked, comboTotal, comboCount
end

-- Drifting --------------------------------------------------------------------------
-- A drift is a slide: the car moves at DriftMinAngle..DriftMaxAngle degrees off where it
-- faces, at DriftMinMph or more. Points build while it lasts (faster and wider = more);
-- it ends after DriftGrace seconds without a slide, and scores if it lasted DriftMinTime.

export type DriftConfig = {
	DriftMinMph: number,
	DriftMinAngle: number,
	DriftMaxAngle: number,
	DriftPointsPerSecond: number,
	DriftMaxAngleBonus: number,
	DriftGrace: number,
	DriftMinTime: number,
}

export type DriftState = {
	active: boolean,
	points: number,
	time: number,
	lastSlideAt: number,
}

function ScoreMath.newDrift(): DriftState
	return { active = false, points = 0, time = 0, lastSlideAt = 0 }
end

-- Angle in degrees (0..180) between where the car faces and where it moves, flat on
-- the ground, from the car-space velocity: `sideways` (X) and `ahead` (-Z, forward).
function ScoreMath.slipAngle(sideways: number, ahead: number): number
	if sideways == 0 and ahead == 0 then
		return 0
	end
	return math.deg(math.atan2(math.abs(sideways), ahead))
end

-- Advances a drift by `dt` seconds. Returns (ended, points): `ended` is true on the
-- step a drift finishes; `points` is what it scored (0 if it was too short).
function ScoreMath.stepDrift(
	config: DriftConfig,
	drift: DriftState,
	dt: number,
	now: number,
	mph: number,
	slip: number
): (boolean, number)
	local sliding = mph >= config.DriftMinMph and slip >= config.DriftMinAngle and slip <= config.DriftMaxAngle
	if sliding then
		drift.active = true
		drift.time += dt
		local angleFactor = math.clamp(slip / config.DriftMinAngle, 1, config.DriftMaxAngleBonus)
		drift.points += config.DriftPointsPerSecond * dt * (mph / config.DriftMinMph) * angleFactor
		drift.lastSlideAt = now
		return false, 0
	end
	if drift.active and now - drift.lastSlideAt > config.DriftGrace then
		local points = if drift.time >= config.DriftMinTime then math.floor(drift.points) else 0
		drift.active, drift.points, drift.time = false, 0, 0
		return true, points
	end
	return false, 0
end

-- A crash (or wreck) throws the drift away. Returns the points lost.
function ScoreMath.loseDrift(drift: DriftState): number
	local lost = math.floor(drift.points)
	drift.active, drift.points, drift.time = false, 0, 0
	return lost
end

-- Adds a finished drift's points to the combo like a near miss (keeps the combo going).
-- It isn't a pass, so it never counts towards a lane split. Returns any cash-in of an
-- expired combo first, as (total, count).
function ScoreMath.addDrift(config: ScoringConfig, run: RunState, now: number, points: number): (number, number)
	local cashedTotal, cashedCount = 0, 0
	if ScoreMath.comboExpired(run, now) then
		cashedTotal, cashedCount = ScoreMath.cashInCombo(config, run)
	end
	run.comboCount += 1
	run.comboPoints += points
	run.comboExpiresAt = now + config.ComboWindow
	run.lastMissTime = nil
	run.lastMissSide = nil
	run.lastMissCar = nil
	return cashedTotal, cashedCount
end

-- Throws away the unbanked run and the active combo (busted). Returns the score lost
-- (combo counted without its multiplier).
function ScoreMath.loseRun(run: RunState): number
	local lost = run.runScore + run.comboPoints
	run.runScore = 0
	clearCombo(run)
	return lost
end

-- Any combo bonus that isn't a pass (a drift, a cop takedown): same rules as addDrift.
ScoreMath.addBonus = ScoreMath.addDrift

return ScoreMath
