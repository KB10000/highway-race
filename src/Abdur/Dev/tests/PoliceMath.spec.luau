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
-- Nitro/tuning: cops follow the player's real speed when it's above the car's top speed.
near("cap follows nitro speed", PoliceMath.cruiserMaxSpeed(cfg, 3, 100, false, 130), 130 * cfg.CruiserSpeedFactor[3])
near(
	"slow player keeps the top-speed cap",
	PoliceMath.cruiserMaxSpeed(cfg, 3, 100, false, 40),
	100 * cfg.CruiserSpeedFactor[3]
)
check("3-star cops outrun a nitro player", PoliceMath.cruiserMaxSpeed(cfg, 3, 100, false, 130) > 130, true)
near(
	"pursuit boost when far behind",
	PoliceMath.cruiserMaxSpeed(cfg, 3, 100, false, 100, cfg.PursuitBoostGap + 1),
	100 * cfg.CruiserSpeedFactor[3] * cfg.PursuitBoost
)
near(
	"no boost when close",
	PoliceMath.cruiserMaxSpeed(cfg, 3, 100, false, 100, cfg.PursuitBoostGap - 1),
	100 * cfg.CruiserSpeedFactor[3]
)
near("no boost at 1 star", PoliceMath.cruiserMaxSpeed(cfg, 1, 100, false, 100, 999), 100 * cfg.CruiserSpeedFactor[1])

-- Catch-up floor: every agency can close on a flat-out player from 2 stars.
local slowest = math.huge
for _, agency in cfg.Agencies do
	slowest = math.min(slowest, agency.SpeedFactor or 1)
end
local slowCap = PoliceMath.cruiserMaxSpeed(cfg, 2, 100, false, 100, 50) * slowest
check("slowest agency alone can't catch a flat-out player", slowCap < 100, true)
check("floor lets the slowest agency close in", PoliceMath.withCatchUpFloor(cfg, 2, slowCap, 100, 100, 50) > 100, true)
near("floor value", PoliceMath.withCatchUpFloor(cfg, 2, slowCap, 100, 100, 50), 100 * cfg.CatchUpFloor)
near("no floor at 1 star", PoliceMath.withCatchUpFloor(cfg, 1, 90, 100, 100, 50), 90)
near("no floor alongside", PoliceMath.withCatchUpFloor(cfg, 3, 90, 100, 100, cfg.CatchUpFloorGap), 90)
near("no floor ahead", PoliceMath.withCatchUpFloor(cfg, 3, 90, 100, 100, -40), 90)
near("floor never slows a fast cop", PoliceMath.withCatchUpFloor(cfg, 5, 150, 100, 100, 50), 150)
near("floor follows nitro speed", PoliceMath.withCatchUpFloor(cfg, 2, 90, 100, 130, 50), 130 * cfg.CatchUpFloor)

-- Forward speed: matches the player when on target, catches up, never exceeds max or goes negative.
near("on target", PoliceMath.forwardSpeed(cfg, 50, 100, 100, 200), 50)
near("catch up capped", PoliceMath.forwardSpeed(cfg, 50, 0, 1000, 1000), 50 + cfg.MaxCatchUp)
near("max speed cap", PoliceMath.forwardSpeed(cfg, 50, 0, 1000, 60), 60)
near("no reverse", PoliceMath.forwardSpeed(cfg, 0, 1000, 0, 100), 0)
near("reverse allowed", PoliceMath.forwardSpeed(cfg, 0, 1000, 0, 100, -30), -30)
near("reverse limited by catch-up", PoliceMath.forwardSpeed(cfg, 0, 100, 99, 100, -30), -cfg.CatchUpGain)
near("min speed ignored when moving forward", PoliceMath.forwardSpeed(cfg, 0, 0, 1000, 60, -30), 60)

-- Escape time grows with stars; the first trap comes FirstTrapDelay after it unlocks.
near("escape 1 star", PoliceMath.escapeTime(cfg, 1), cfg.EscapeTime)
near("escape 5 stars", PoliceMath.escapeTime(cfg, 5), cfg.EscapeTime + 4 * cfg.EscapeTimePerStar)
near("escape 0 stars", PoliceMath.escapeTime(cfg, 0), cfg.EscapeTime)
for stars = 2, 7 do
	check(
		`range grows at {stars} stars`,
		PoliceMath.policeRange(cfg, stars, 0, false) > PoliceMath.policeRange(cfg, stars - 1, 0, false),
		true
	)
end
check("being tailed widens the range", PoliceMath.policeRange(cfg, 3, 1, false) > PoliceMath.policeRange(cfg, 3, 0, false), true)
check("range stays under LoseDistance", PoliceMath.policeRange(cfg, 7, 1, true) < cfg.LoseDistance, true)
check("bust zone is inside the smallest range", cfg.BustDistance < PoliceMath.policeRange(cfg, 1, 0, false), true)
near("tail builds up", PoliceMath.tailStep(cfg, 0, true, cfg.SightTailSeconds), 1)
near("tail fades", PoliceMath.tailStep(cfg, 1, false, cfg.SightTailFade), 0)
near("first trap clock", PoliceMath.firstTrapClock(100, 18, 3), 85)
check(
	"5-star escape outlasts the first spikes and roadblock",
	PoliceMath.escapeTime(cfg, 5) > cfg.FirstTrapDelay + 1 and PoliceMath.escapeTime(cfg, 4) > cfg.FirstTrapDelay + 1,
	true
)

-- Lateral speed.
near("lateral on target", PoliceMath.lateralSpeed(cfg, 5, 5), 0)
near("lateral right capped", PoliceMath.lateralSpeed(cfg, 0, 1000), cfg.MaxLateralSpeed)
near("lateral left capped", PoliceMath.lateralSpeed(cfg, 0, -1000), -cfg.MaxLateralSpeed)

-- Travel frames: southbound lane 1 (world lateral -61 with centre -82) sits at the same
-- frame lateral as northbound lane 1 (-21), and conversions round-trip.
local fa, fl = PoliceMath.toFrame(1, 0, 500, -21)
check("north frame along", fa, 500)
check("north frame lateral", fl, -21)
fa, fl = PoliceMath.toFrame(-1, -82, 500, -61)
check("south frame along runs backwards", fa, -500)
check("south lane 1 matches north lane 1", fl, -21)
local wa, wl = PoliceMath.fromFrame(-1, -82, fa, fl)
check("south round-trip along", wa, 500)
check("south round-trip lateral", wl, -61)
check("lane at frame lateral -21", PoliceMath.laneAt(-21, 4, 14), 1)
check("lane at frame lateral 21", PoliceMath.laneAt(21, 4, 14), 4)
check("off the lanes", PoliceMath.laneAt(40, 4, 14), nil)

-- Highway loop jumps (WrapDistance 39200): northbound jumps back, southbound jumps forward.
check("northbound loop jump", PoliceMath.isLoopJump(-39200, 39200), true)
check("southbound loop jump", PoliceMath.isLoopJump(39150, 39200), true)
check("normal driving is no jump", PoliceMath.isLoopJump(17, 39200), false)
check("respawn halfway is no jump", PoliceMath.isLoopJump(-20000, 39200), false)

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

-- Heat cooling.
near("no cooling during a chase", PoliceMath.coolHeat(cfg, 50, 1, 100, 1), 50)
near("no cooling right after a gain", PoliceMath.coolHeat(cfg, 50, 0, cfg.HeatCoolDelay - 0.1, 1), 50)
near("cools after the delay", PoliceMath.coolHeat(cfg, 50, 0, cfg.HeatCoolDelay, 1), 50 - cfg.HeatCoolPerSecond)
near("never below zero", PoliceMath.coolHeat(cfg, 1, 0, 100, 10), 0)

-- Config sanity: every per-star table covers every star, and thresholds rise.
check("StarHeat has MaxStars entries", #cfg.StarHeat, cfg.MaxStars)
check("CruisersPerStar has MaxStars entries", #cfg.CruisersPerStar, cfg.MaxStars)
check("CruiserSpeedFactor has MaxStars entries", #cfg.CruiserSpeedFactor, cfg.MaxStars)
local rising = true
for star = 2, cfg.MaxStars do
	rising = rising and cfg.StarHeat[star] > cfg.StarHeat[star - 1]
end
check("StarHeat rises", rising, true)
-- Stars 1-5 stay the agreed option B; 6 (SWAT) and 7 (army) were added on 2026-11-11.
check(
	"StarHeat 1-5 is the agreed option B",
	table.concat({ table.unpack(cfg.StarHeat, 1, 5) }, ","),
	"100,350,800,1400,2200"
)
check("7 stars", cfg.MaxStars, 7)
check("AgencyByStar has MaxStars rows", #cfg.AgencyByStar, cfg.MaxStars)
for star = 1, cfg.MaxStars do
	check(`AgencyByStar row {star} has 5 agencies`, #cfg.AgencyByStar[star], 5)
end
check("7 stars is army only", cfg.AgencyByStar[7][3], 0)
check("near-miss heat unchanged (not option C)", cfg.HeatPerNearMissPoint, 0.2)
check("bust zone is inside sight", cfg.BustDistance < cfg.SightDistance, true)
check("box-in distance is inside bust distance", cfg.BoxInDistance < cfg.BustDistance, true)
check("lost cruisers respawn slower than an escape", cfg.RespawnDelay > cfg.EscapeTime, true)
check("spike strips appear after roadblocks", cfg.SpikeFromStars >= cfg.RoadblockFromStars, true)
check("SUVs only once there are 2+ cruisers", cfg.CruisersPerStar[cfg.SuvFromStars] >= 2, true)
for kind, heat in cfg.HeatPerCrash do
	check(`crash heat {kind} is positive`, heat > 0, true)
end

-- Dodging traffic. Lanes are 14 wide on a 56-wide road: centres -21, -7, 7, 21.
local laneCentres = { -21, -7, 7, 21 }
local mover = { along = 0, lateral = -7, halfLength = 7.5, halfWidth = 3.5 }
local function car(along: number, lateral: number, speed: number?)
	return { along = along, lateral = lateral, halfLength = 7, halfWidth = 3.5, speed = speed or 30 }
end
local truck = { along = 30, lateral = -7, halfLength = 11, halfWidth = 4, speed = 25 }

local steer, blocker = PoliceMath.dodge(mover, -7, {}, laneCentres, 45)
check("dodge: clear road keeps target", steer, -7)
check("dodge: clear road no blocker", blocker, nil)

steer, blocker = PoliceMath.dodge(mover, -7, { car(30, -7) }, laneCentres, 45)
check("dodge: blocked lane moves to nearest clear lane", steer == -21 or steer == 7, true)
check("dodge: slows behind the car it's passing", blocker ~= nil, true)

steer = PoliceMath.dodge(mover, -7, { car(30, -7), car(25, -21) }, laneCentres, 45)
check("dodge: skips a blocked neighbour", steer, 7)

steer, blocker = PoliceMath.dodge(mover, -7, { car(100, -7) }, laneCentres, 45)
check("dodge: traffic beyond look-ahead ignored", steer, -7)
check("dodge: no blocker beyond look-ahead", blocker, nil)

steer, blocker = PoliceMath.dodge(mover, -7, { car(-30, -7) }, laneCentres, 45)
check("dodge: traffic behind ignored", blocker, nil)

steer = PoliceMath.dodge(mover, 7, { car(20, 7) }, laneCentres, 45)
check("dodge: blocked target lane picks another", steer ~= 7, true)

local all = { car(30, -21), car(30, -7), car(30, 7), car(30, 21) }
steer, blocker = PoliceMath.dodge(mover, -7, all, laneCentres, 45)
check("dodge: every lane blocked holds line", steer, -7)
check("dodge: every lane blocked brakes", blocker ~= nil, true)

check(
	"blocking: 22-stud truck overlapping alongside counts",
	PoliceMath.blockingObstacle({ along = 30, lateral = -7, halfLength = 7.5, halfWidth = 3.5 }, -7, { truck }, 45)
		~= nil,
	true
)
check("blocking: next lane over is clear", PoliceMath.blockingObstacle(mover, 7, { truck }, 45), nil)

-- Survival milestones and the chase clock.
local marks = { 30, 60, 120 }
check("survival: before first", PoliceMath.survivalMilestone(marks, 10, 29.9), nil)
check("survival: crosses 30", PoliceMath.survivalMilestone(marks, 29.9, 30), 30)
check("survival: already past 30", PoliceMath.survivalMilestone(marks, 30, 30.1), nil)
check("survival: crosses 60", PoliceMath.survivalMilestone(marks, 59.95, 60.05), 60)
check("survival: skipped two gives smallest", PoliceMath.survivalMilestone(marks, 0, 70), 30)
check("survival: after last", PoliceMath.survivalMilestone(marks, 500, 600), nil)
check(
	"survival: config sorted",
	(function()
		for i = 2, #cfg.SurvivalMilestones do
			if cfg.SurvivalMilestones[i] <= cfg.SurvivalMilestones[i - 1] then
				return false
			end
		end
		return true
	end)(),
	true
)
check("clock 0", PoliceMath.formatClock(0), "0:00")
check("clock 65", PoliceMath.formatClock(65.7), "1:05")
check("clock 600", PoliceMath.formatClock(600), "10:00")
check("clock negative", PoliceMath.formatClock(-3), "0:00")

-- Car-like steering: no turning on the spot, backs up to a goal just behind.
do
	local p = cfg.Steer
	local s = { yaw = 0, speed = 0, yawRate = 0 }
	for _ = 1, 6 do -- 0.1 s, want to go sideways fast from standing
		PoliceMath.steer(p, s, 120, 0, 1 / 60)
	end
	check("no pivot from standing", math.abs(s.yaw) < 0.1, true)
	local r = { yaw = 0, speed = 0, yawRate = 0 }
	for _ = 1, 60 do
		PoliceMath.steer(p, r, 0, -20, 1 / 60)
	end
	check("reverses to a goal just behind", r.speed < -10, true)
	check("reversing keeps its heading", math.abs(r.yaw) < 0.05, true)
	-- Lane change at speed: follows a pure-pursuit goal 12 studs over without spinning.
	local c = { yaw = 0, speed = 150, yawRate = 0 }
	local x, z, maxYaw = 0, 0, 0
	for _ = 1, 240 do
		local look = math.max(c.speed * cfg.LookAheadTime, cfg.LookAheadMin)
		local lat = math.clamp((12 - x) * 150 / look, -40, 40)
		PoliceMath.steer(p, c, lat, 150, 1 / 60)
		x += math.sin(c.yaw) * c.speed / 60
		z += math.cos(c.yaw) * c.speed / 60
		maxYaw = math.max(maxYaw, math.abs(c.yaw))
	end
	check("lane change settles", math.abs(x - 12) < 2, true)
	check("lane change never spins", maxYaw < 0.6, true)
	-- U-turn at speed: slows into it and comes round.
	local u = { yaw = 0, speed = 150, yawRate = 0 }
	local uSlowest = 150
	for _ = 1, 300 do
		PoliceMath.steer(p, u, 0, -150, 1 / 60)
		uSlowest = math.min(uSlowest, u.speed)
	end
	check("u-turn comes round", math.abs(math.abs(u.yaw) - math.pi) < 0.2, true)
	check("u-turn slows into it", uSlowest < 100, true)
end
local slots = PoliceMath.assignSlots(
	{ { 0, -40 }, { 0, 30 }, { -10, -5 } },
	{ { 0, -16 }, { -9, 0 }, { 9, 0 }, { 0, 16 } }
)
check("rear slot to the car behind", slots[1], 1)
check("front slot to the car ahead", slots[2], 4)
check("side slot to the car beside", slots[3], 2)

-- Edge hugging: lane edge and beyond count, the outer lane's centre doesn't.
check("outer lane centre is not the edge", PoliceMath.isEdge(21 - 7, 21, cfg.HugEdgeMargin), false)
check("on the edge line", PoliceMath.isEdge(20, 21, cfg.HugEdgeMargin), true)
check("median side edge", PoliceMath.isEdge(-20, 21, cfg.HugEdgeMargin), true)
check("on the shoulder", PoliceMath.isEdge(27, 21, cfg.HugEdgeMargin), true)
do
	-- A 1 s swerve onto the shoulder doesn't flag; holding it does; back on the lanes clears.
	local score, flagged = 0, false
	for _ = 1, 10 do
		score, flagged = PoliceMath.hugStep(score, flagged, true, 0.1, cfg.HugSeconds, cfg.HugDecay)
	end
	check("brief swerve not flagged", flagged, false)
	for _ = 1, 40 do
		score, flagged = PoliceMath.hugStep(score, flagged, false, 0.1, cfg.HugSeconds, cfg.HugDecay)
	end
	check("swerve drains", score, 0)
	for _ = 1, math.ceil(cfg.HugSeconds / 0.1) + 1 do
		score, flagged = PoliceMath.hugStep(score, flagged, true, 0.1, cfg.HugSeconds, cfg.HugDecay)
	end
	check("sustained hugging flagged", flagged, true)
	score, flagged = PoliceMath.hugStep(score, flagged, false, 0.1, cfg.HugSeconds, cfg.HugDecay)
	check("one tick back on the road stays flagged", flagged, true)
	for _ = 1, 100 do
		score, flagged = PoliceMath.hugStep(score, flagged, false, 0.1, cfg.HugSeconds, cfg.HugDecay)
	end
	check("back on the road clears", flagged, false)
end

print(`{passes} passed, {failures} failed`)
if failures > 0 then
	error("PoliceMath tests failed")
end
