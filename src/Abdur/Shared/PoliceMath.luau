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
	PursuitBoostFromStars: number,
	PursuitBoostGap: number,
	PursuitBoost: number,
	CatchUpFloor: number,
	CatchUpFloorGap: number,
	CatchUpGain: number,
	MaxCatchUp: number,
	LateralGain: number,
	MaxLateralSpeed: number,
	EscapeTime: number,
	EscapeTimePerStar: number,
	RoadblockInterval: number,
	SpikeInterval: number,
	FirstTrapDelay: number,
}

-- The survival milestone passed going from `before` to `after` seconds of chase (the
-- smallest one if several were skipped), or nil.
function PoliceMath.survivalMilestone(milestones: { number }, before: number, after: number): number?
	for _, mark in milestones do
		if before < mark and after >= mark then
			return mark
		end
	end
	return nil
end

-- 65 -> "1:05" (chase clock).
function PoliceMath.formatClock(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- Seconds out of sight needed to escape at `stars`: longer at higher levels, so flooring
-- it at 5 stars can't escape before the first roadblock or spike strip shows up.
function PoliceMath.escapeTime(config: PoliceConfig, stars: number): number
	return config.EscapeTime + math.max(stars - 1, 0) * config.EscapeTimePerStar
end

-- "Last trap" time to store when a trap type unlocks, so the first one comes
-- FirstTrapDelay seconds later instead of a full interval later.
function PoliceMath.firstTrapClock(now: number, interval: number, firstDelay: number): number
	return now - interval + firstDelay
end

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

-- Heat after cooling for `dt` seconds while not wanted. Cooling waits HeatCoolDelay after
-- the last gain, never goes below 0, and never applies during a chase (stars > 0).
function PoliceMath.coolHeat(
	config: { HeatCoolPerSecond: number, HeatCoolDelay: number },
	heat: number,
	stars: number,
	secondsSinceGain: number,
	dt: number
): number
	if stars > 0 or secondsSinceGain < config.HeatCoolDelay then
		return heat
	end
	return math.max(heat - config.HeatCoolPerSecond * dt, 0)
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
-- Scales with whichever is higher, the car's top speed or how fast it's really going
-- (`playerSpeed`), so nitro and tuning can't leave every cop behind. A cruiser more than
-- PursuitBoostGap studs behind the player (`gapBehind`, from PursuitBoostFromStars) gets
-- PursuitBoost on top to close back in.
function PoliceMath.cruiserMaxSpeed(
	config: PoliceConfig,
	stars: number,
	playerMaxSpeed: number,
	interceptor: boolean,
	playerSpeed: number?,
	gapBehind: number?
): number
	local factor = if interceptor
		then config.InterceptorSpeedFactor
		else config.CruiserSpeedFactor[math.clamp(stars, 1, config.MaxStars)]
	local cap = math.max(playerMaxSpeed, playerSpeed or 0) * factor
	if gapBehind and stars >= config.PursuitBoostFromStars and gapBehind > config.PursuitBoostGap then
		cap *= config.PursuitBoost
	end
	return cap
end

-- Catch-up floor (car physics pass 2026-11-17): from PursuitBoostFromStars, a cruiser more
-- than CatchUpFloorGap studs behind may always go CatchUpFloor x the player's speed (or
-- top speed), whatever its agency's SpeedFactor. Without it a 0.95x County car settled
-- ~PursuitBoostGap behind a flat-out player for ever and could never bump or PIT them.
-- `cap` is the cruiser's top speed after the agency factor.
function PoliceMath.withCatchUpFloor(
	config: PoliceConfig,
	stars: number,
	cap: number,
	playerMaxSpeed: number,
	playerSpeed: number,
	gapBehind: number
): number
	if stars < config.PursuitBoostFromStars or gapBehind <= config.CatchUpFloorGap then
		return cap
	end
	return math.max(cap, math.max(playerMaxSpeed, playerSpeed) * config.CatchUpFloor)
end

-- Forward speed (studs/s) to reach `targetAlong` while matching the player's speed.
function PoliceMath.forwardSpeed(
	config: PoliceConfig,
	playerSpeed: number,
	along: number,
	targetAlong: number,
	maxSpeed: number,
	minSpeed: number? -- default 0 (no reversing); negative lets it back up to that speed
): number
	local catchUp = math.clamp((targetAlong - along) * config.CatchUpGain, -config.MaxCatchUp, config.MaxCatchUp)
	return math.clamp(playerSpeed + catchUp, minSpeed or 0, maxSpeed)
end

-- Travel frames (two-way highway). A frame is one carriageway seen by a driver on it:
-- `sign` = 1 drives along Highway.Direction (northbound), -1 against it (southbound);
-- `centre` = the carriageway centre line as a world lateral offset. In frame coordinates
-- "along" grows the way traffic drives and "lateral" is positive to the driver's right,
-- so lane 1 (next to the median) is at the same frame lateral on both carriageways.
function PoliceMath.toFrame(sign: number, centre: number, along: number, lateral: number): (number, number)
	return sign * along, sign * (lateral - centre)
end

function PoliceMath.fromFrame(sign: number, centre: number, frameAlong: number, frameLateral: number): (number, number)
	return sign * frameAlong, centre + sign * frameLateral
end

-- Lane (1 = leftmost as the driver sees it) at a frame lateral, or nil off the lanes.
function PoliceMath.laneAt(frameLateral: number, laneCount: number, laneWidth: number): number?
	local fromLeft = frameLateral + laneCount * laneWidth / 2
	if fromLeft < 0 or fromLeft >= laneCount * laneWidth then
		return nil
	end
	return math.floor(fromLeft / laneWidth) + 1
end

-- Whether a jump in highway "along" between two ticks is the highway loop (either way):
-- within 2000 studs of the wrap distance. A respawn to the start is rarely that size.
function PoliceMath.isLoopJump(delta: number, wrapDistance: number): boolean
	return math.abs(math.abs(delta) - wrapDistance) < 2000
end

-- Whether a car moving from `previousAlong` to `currentAlong` (distance along the highway)
-- drove over the line at `lineAlong` this step. Forward only.
function PoliceMath.crossed(previousAlong: number, currentAlong: number, lineAlong: number): boolean
	return previousAlong < lineAlong and currentAlong >= lineAlong
end

-- Lanes to cover with spike strips: the player's lane (or lane 1 if off the lanes) plus
-- neighbours, up to `maxLanes`, never every lane. `pickRight` chooses which neighbour
-- (right when true) is added first.
function PoliceMath.spikeLanes(playerLane: number?, laneCount: number, maxLanes: number, pickRight: boolean): { number }
	local limit = math.min(maxLanes, laneCount - 1)
	if limit <= 0 then
		return {}
	end
	local centre = math.clamp(playerLane or 1, 1, laneCount)
	local lanes = { centre }
	local step = if pickRight then 1 else -1
	local offset = 1
	while #lanes < limit and offset < laneCount do
		for _, candidate in { centre + step * offset, centre - step * offset } do
			if #lanes < limit and candidate >= 1 and candidate <= laneCount then
				table.insert(lanes, candidate)
			end
		end
		offset += 1
	end
	table.sort(lanes)
	return lanes
end

export type Obstacle = {
	along: number, -- centre, distance along the highway
	lateral: number, -- centre, sideways offset from the road centre
	halfLength: number,
	halfWidth: number,
	speed: number, -- studs/s along the highway
}

export type Mover = {
	along: number,
	lateral: number,
	halfLength: number,
	halfWidth: number,
}

-- The first obstacle in a straight run at `lateral`, from just behind `mover` to
-- `lookAhead` studs in front of it; nil if the run is clear.
function PoliceMath.blockingObstacle(
	mover: Mover,
	lateral: number,
	obstacles: { Obstacle },
	lookAhead: number
): Obstacle?
	local nearest: Obstacle? = nil
	local nearestGap = math.huge
	for _, obstacle in obstacles do
		local ahead = obstacle.along - mover.along
		local lateralGap = math.abs(obstacle.lateral - lateral)
		if
			ahead > -(obstacle.halfLength + mover.halfLength)
			and ahead < lookAhead + obstacle.halfLength
			and lateralGap < obstacle.halfWidth + mover.halfWidth + 0.5
			and ahead < nearestGap
		then
			nearest = obstacle
			nearestGap = ahead
		end
	end
	return nearest
end

-- Where a police car should steer to get past traffic. Keeps `targetLateral` if both the
-- current line and the target line are clear; otherwise picks the clear lane centre
-- nearest the target. Returns (lateral to steer to, obstacle to slow behind or nil).
function PoliceMath.dodge(
	mover: Mover,
	targetLateral: number,
	obstacles: { Obstacle },
	laneCentres: { number },
	lookAhead: number
): (number, Obstacle?)
	local onCurrent = PoliceMath.blockingObstacle(mover, mover.lateral, obstacles, lookAhead)
	local onTarget = PoliceMath.blockingObstacle(mover, targetLateral, obstacles, lookAhead)
	if not onCurrent and not onTarget then
		return targetLateral, nil
	end
	local candidates = table.clone(laneCentres)
	table.sort(candidates, function(a, b)
		return math.abs(a - targetLateral) < math.abs(b - targetLateral)
	end)
	for _, lateral in candidates do
		if not PoliceMath.blockingObstacle(mover, lateral, obstacles, lookAhead) then
			return lateral, onCurrent
		end
	end
	return mover.lateral, onCurrent or onTarget
end

-- Sideways speed (studs/s, positive = right) to reach `targetLateral`.
function PoliceMath.lateralSpeed(config: PoliceConfig, lateral: number, targetLateral: number): number
	return math.clamp((targetLateral - lateral) * config.LateralGain, -config.MaxLateralSpeed, config.MaxLateralSpeed)
end

return PoliceMath
