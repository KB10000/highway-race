--!strict
-- Pure scoring formulas. No Roblox APIs and no requires, so Lune tests can load it.

local ScoreMath = {}

export type ScoringConfig = {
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

-- Score a finished combo adds to the run.
function ScoreMath.comboTotal(config: ScoringConfig, comboPoints: number, comboCount: number): number
	return math.floor(comboPoints * ScoreMath.multiplier(config, comboCount))
end

-- Cash awarded for banking `score` points.
function ScoreMath.scoreToCash(config: ScoringConfig, score: number): number
	return math.floor(score / config.ScorePerCash)
end

return ScoreMath
