--!strict
-- Pure police formulas. No Roblox APIs and no requires, so Lune tests can load it.

local PoliceMath = {}

export type PoliceConfig = {
	StarHeat: { number },
	MaxStars: number,
	CruisersPerStar: { number },
	CruiserSpeedFactor: { number },
	InterceptorFromStars: number,
	InterceptorSpeedFactor: number,
	CatchUpGain: number,
	MaxCatchUp: number,
	LateralGain: number,
	MaxLateralSpeed: number,
}

-- Stars earned by `heat` (0..MaxStars).
function PoliceMath.starsForHeat(config: PoliceConfig, heat: number): number
	local stars = 0
	for star = 1, config.MaxStars do
		local needed = config.StarHeat[star]
		if needed and heat >= needed then
			stars = star
		end
	end
	return stars
end

-- Progress from the current star to the next (0..1); 1 at MaxStars.
function PoliceMath.progressToNextStar(config: PoliceConfig, heat: number): number
	local stars = PoliceMath.starsForHeat(config, heat)
	if stars >= config.MaxStars then
		return 1
	end
	local from = if stars == 0 then 0 else config.StarHeat[stars]
	local to = config.StarHeat[stars + 1]
	return math.clamp((heat - from) / (to - from), 0, 1)
end

-- Regular cruisers wanted at `stars` (the interceptor is extra).
function PoliceMath.cruiserCount(config: PoliceConfig, stars: number): number
	if stars <= 0 then
		return 0
	end
	return config.CruisersPerStar[math.min(stars, config.MaxStars)]
end

function PoliceMath.hasInterceptor(config: PoliceConfig, stars: number): boolean
	return stars >= config.InterceptorFromStars
end

-- Top speed (studs/s) of a cruiser chasing a car whose top speed is `playerMaxSpeed`.
function PoliceMath.cruiserMaxSpeed(
	config: PoliceConfig,
	stars: number,
	playerMaxSpeed: number,
	interceptor: boolean
): number
	local factor = if interceptor
		then config.InterceptorSpeedFactor
		else config.CruiserSpeedFactor[math.clamp(stars, 1, config.MaxStars)]
	return playerMaxSpeed * factor
end

-- Forward speed (studs/s) to reach `targetAlong` while matching the player's speed.
function PoliceMath.forwardSpeed(
	config: PoliceConfig,
	playerSpeed: number,
	along: number,
	targetAlong: number,
	maxSpeed: number
): number
	local catchUp = math.clamp((targetAlong - along) * config.CatchUpGain, -config.MaxCatchUp, config.MaxCatchUp)
	return math.clamp(playerSpeed + catchUp, 0, maxSpeed)
end

-- Sideways speed (studs/s, positive = right) to reach `targetLateral`.
function PoliceMath.lateralSpeed(config: PoliceConfig, lateral: number, targetLateral: number): number
	return math.clamp((targetLateral - lateral) * config.LateralGain, -config.MaxLateralSpeed, config.MaxLateralSpeed)
end

return PoliceMath
