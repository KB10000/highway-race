-- Lune tests for Nafis/Shared/CarPhysicsMath (drift, crash contacts, touch steering).
-- Run from the repo root:
--   lune run src/Abdur/Dev/tests/CarPhysicsMath.spec.luau

local M = require("../../../Nafis/Shared/CarPhysicsMath")

local failures = 0
local passes = 0

local function check(name: string, ok: boolean)
	if ok then
		passes += 1
	else
		failures += 1
		print(`FAIL {name}`)
	end
end

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) < (eps or 1e-6)
end

-- Same numbers as CarConfig.Drift (CarConfig needs Roblox types, so they're copied).
local tune: M.DriftTuning = {
	GrowRate = 1.9,
	CatchRate = 2.6,
	HoldDecay = 0.35,
	LiftDecay = 1.1,
	ExitRate = 2.6,
	FlickShare = 0.35,
	SlipPath = 0.6,
	SteerDeadZone = 0.08,
	PowerOver = 1.1,
}
local maxSlip = math.rad(42)
local dt = 1 / 60

local function run(slip: number, steer: number, throttle: number, seconds: number, side: number?): number
	local committed = side or (if slip > 0 then 1 elseif slip < 0 then -1 else 0)
	for _ = 1, math.floor(seconds / dt + 0.5) do
		slip, committed = M.driftSlipStep(slip, steer, throttle, maxSlip, dt, tune, committed)
	end
	return slip
end

-- Steering left builds a positive slip up to full lock, not past it.
local built = run(0, -1, 0.5, 2)
check("steer left builds + slip", built > 0)
check("reaches full lock", near(built, maxSlip, 1e-3))
check("power-over capped at max", run(0, -1, 1, 3) <= maxSlip + 1e-9)
-- Centred wheel on the throttle HOLDS the angle (only bleeds slowly).
local held = run(maxSlip, 0, 1, 1)
check("held drift keeps most of its angle after 1 s", held > maxSlip * 0.45)
check("held drift bleeds a little", held < maxSlip)
-- Lifting off straightens it faster than holding the throttle.
check("lift straightens faster", run(maxSlip, 0, 0, 0.5) < run(maxSlip, 0, 1, 0.5))
-- Counter-steer catches quickly but only flicks a little the other way.
local caught = run(maxSlip, 1, 0.5, 0.35)
check("counter-steer catches quickly", math.abs(caught) < maxSlip * 0.25)
check("a held counter-steer never snaps to full opposite lock in 0.6 s", run(maxSlip, 1, 0.5, 0.6) > -maxSlip * 0.5)
-- Less lock than the current angle settles slowly (no snap back).
local settle = M.driftSlipStep(maxSlip, -0.3, 0.5, maxSlip, dt, tune, 1)
check("partial lock settles at the hold rate", near(maxSlip - settle, tune.HoldDecay * dt))

-- Flick zone holds while counter-steering for a long time; a dead slide frees the side.
check("long counter-steer stays in the flick zone", run(maxSlip, 1, 0.5, 3) >= -maxSlip * tune.FlickShare - 1e-9)
local _, freed = M.driftSlipStep(0, 0, 0.5, maxSlip, dt, tune, 1)
check("dead slide + centred wheel frees the side", freed == 0)
local _, fresh = M.driftSlipStep(0, 1, 0.5, maxSlip, dt, tune, 0)
check("fresh drift commits to the steering side", fresh == -1)

-- Path share: a held slide keeps carving the same way; counter-steer opens the line.
check("held drift keeps turning", M.driftPathShare(maxSlip, maxSlip, 0, tune) > 0.5)
check("into the slide turns hardest", near(M.driftPathShare(maxSlip, maxSlip, -1, tune), 1))
local opened = M.driftPathShare(maxSlip, maxSlip, 1, tune)
check("counter-steer opens the line but still carves", opened > 0 and opened < 0.5)

check("ease to zero", near(M.easeToZero(0.5, 2, 0.1), 0.3))
check("ease to zero stops at zero", M.easeToZero(0.05, 2, 0.1) == 0)
check("ease negative", near(M.easeToZero(-0.5, 2, 0.1), -0.3))

-- Closest point on a long barrier (100 long, car beside its far end).
local x, y, z = M.closestOnBox(3, 0, 45, 1, 2, 50)
check("closest point on box", x == 1 and y == 0 and z == 45)
x, y, z = M.closestOnBox(0, 0, 0, 1, 2, 50)
check("point inside stays", x == 0 and y == 0 and z == 0)

-- Yaw kick: front-left contact pushed right turns the nose right; rear-left turns it left.
check("front-left hit -> nose right", M.yawKick(-1, -2, 1, 0) == -1)
check("rear-left hit -> nose left", M.yawKick(-1, 2, 1, 0) == 1)
check("centre push -> no kick", M.yawKick(0, 0, 1, 0) == 0)

-- Deflect: nose angled into a wall on the RIGHT (normal points left, -X) turns left (+).
local fx, fz = math.sin(math.rad(15)), -math.cos(math.rad(15)) -- 15 degrees right of forward
local yaw = M.deflectYaw(fx, fz, -1, 0, 6, 1.6)
check("wall on the right -> turn left", yaw > 0)
check("deflect proportional", near(yaw, math.sin(math.rad(15)) * 6))
check("wall on the left -> turn right", M.deflectYaw(-fx, fz, 1, 0, 6, 1.6) < 0)
check("running along the wall -> no deflect", M.deflectYaw(0, -1, -1, 0, 6, 1.6) == 0)
check("pointing away -> no deflect", M.deflectYaw(-fx, fz, -1, 0, 6, 1.6) == 0)
check("deflect capped", M.deflectYaw(0.9, -0.43, -1, 0, 6, 1.6) == 1.6)

-- Glance speed keep.
check("gentle glance keeps 88%", near(M.glanceKeep(20, 0.006, 0.85), 0.88))
check("glance keep floor", M.glanceKeep(100, 0.006, 0.85) == 0.85)
check("no closing speed keeps all", M.glanceKeep(0, 0.006, 0.85) == 1)

-- Touch steering curve.
check("dead zone", M.steerCurve(0.1, 0.12, 1.5) == 0)
check("full lock reachable", near(M.steerCurve(1, 0.12, 1.5), 1))
check("full lock left", near(M.steerCurve(-1, 0.12, 1.5), -1))
check("gentle middle", M.steerCurve(0.5, 0.12, 1.5) < 0.5 and M.steerCurve(0.5, 0.12, 1.5) > 0)
check("monotonic", M.steerCurve(0.6, 0.12, 1.5) > M.steerCurve(0.5, 0.12, 1.5))

-- Spring: settles on the target, overshoots a little when under-damped, stable at big dt.
local sx, sv = 0, 0
local peak = 0
for _ = 1, 120 do
	sx, sv = M.springStep(sx, sv, 1, 140, 0.42, 1 / 60)
	peak = math.max(peak, sx)
end
check("spring settles", near(sx, 1, 0.02))
check("spring bounces a little", peak > 1.02 and peak < 1.5)
local bx, bv = M.springStep(0, 0, 1, 140, 0.42, 0.5)
check("spring stable at a long frame", math.abs(bx) < 3 and math.abs(bv) < 50)
local cx = 0
local cv = 0
local over = 0
for _ = 1, 240 do
	cx, cv = M.springStep(cx, cv, 1, 140, 1, 1 / 60)
	over = math.max(over, cx)
end
check("critically damped never overshoots", over <= 1 + 1e-6)

-- Step-up hop: rises exactly step + clearance against gravity.
local hopV = M.stepHopSpeed(0.16, 0.12, 196.2)
check("hop reaches step + clearance", near(hopV * hopV / (2 * 196.2), 0.28, 1e-9))
check("no negative hop", M.stepHopSpeed(-1, 0, 196.2) == 0)

-- Steering rack and yaw lag (CarConfig.Steering).
check("quality stock", M.steerQuality(0, 5) == 0)
check("quality max", M.steerQuality(5, 5) == 1)
check("quality clamps", M.steerQuality(9, 5) == 1)
local wheel = 0
for _ = 1, 6 do
	wheel = M.steerRack(wheel, 1, 1 / 60, 3, 4)
end
check("rack turns in at the in rate", near(wheel, 6 * 3 / 60))
for _ = 1, 60 do
	wheel = M.steerRack(wheel, 1, 1 / 60, 3, 4)
end
check("rack reaches full lock and stops", wheel == 1)
local crossed = 1
local hitCentre = false
for _ = 1, 60 do
	crossed = M.steerRack(crossed, -1, 1 / 60, 3, 4)
	hitCentre = hitCentre or crossed == 0
end
check("reversing passes through centre", hitCentre and crossed == -1)
check("centring uses the out rate", near(M.steerRack(0.5, 0, 0.1, 3, 4), 0.1))
check("centring never overshoots", M.steerRack(0.05, 0, 0.1, 3, 4) == 0)
check("partial input holds", M.steerRack(0.4, 0.4, 1 / 60, 3, 4) == 0.4)
check("easing back out of a turn uses the out rate", near(M.steerRack(1, 0.5, 0.05, 3, 4), 0.8))
local lagged = 0
for _ = 1, 6 do
	lagged = M.lag(lagged, 1, 1 / 60, 0.1)
end
check("lag reaches 63% after one time constant", near(lagged, 1 - math.exp(-1), 1e-9))
local slowFrames = M.lag(0, 1, 0.1, 0.1)
local fastFrames = 0
for _ = 1, 10 do
	fastFrames = M.lag(fastFrames, 1, 0.01, 0.1)
end
check("lag is frame-rate independent", near(slowFrames, fastFrames, 1e-9))
check("zero lag snaps", M.lag(0, 1, 1 / 60, 0) == 1)

print(`{passes} passed, {failures} failed`)
if failures > 0 then
	error("CarPhysicsMath tests failed")
end
