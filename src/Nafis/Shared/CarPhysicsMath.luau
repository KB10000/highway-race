-- Pure maths for Client/CarController (drift, crash contacts, touch steering). Plain
-- numbers only, so it runs under Lune: src/Abdur/Dev/tests/CarPhysicsMath.spec.luau.
-- Tuning lives in CarConfig.Drift / CarConfig.Crash / CarConfig.Touch.
--
-- Conventions (car space, Roblox): +X = right, -Z = forward. Yaw rate + = turning left.
-- Drift slip angle + = the car slides right of where the nose points (nose left of path),
-- which is what steering left (steer < 0) builds.

local CarPhysicsMath = {}

export type DriftTuning = {
	GrowRate: number, -- rad/s the slip builds toward the steering's target
	CatchRate: number, -- rad/s counter-steer pulls the slip back
	HoldDecay: number, -- rad/s the slip bleeds away with the wheel centred and the throttle on
	LiftDecay: number, -- same, off the throttle (lift = the tyres bite again)
	ExitRate: number, -- rad/s the slip eases out after the drift key is released
	FlickShare: number, -- share of full lock a held counter-steer swings the slide the other way
	SlipPath: number, -- 0..1: how much of the path's turn comes from the slip (vs the wheel)
	SteerDeadZone: number,
	PowerOver: number, -- full throttle lets the slip reach this x the steering target
}

local function sign(x: number): number
	return if x > 0 then 1 elseif x < 0 then -1 else 0
end

-- One step of the drift slip angle. `steer` -1..1 (+ = right), `throttle` -1..1.
-- Steering into the slide grows it, a centred wheel holds it (bleeding slowly, faster off
-- the throttle), counter-steer catches it quickly and only swings it a little the other way.
-- `side` (-1 / 0 / 1) is the side the slide is committed to (start a drift with 0); pass the
-- returned side back next step. Counter-steer can't commit the slide to the other side
-- (no tank-slappers): only a slide that has died out and a centred wheel free it again.
function CarPhysicsMath.driftSlipStep(
	slip: number,
	steer: number,
	throttle: number,
	maxSlip: number,
	dt: number,
	tune: DriftTuning,
	side: number
): (number, number)
	local centred = math.abs(steer) < tune.SteerDeadZone
	if side ~= 0 and centred and math.abs(slip) < math.rad(2) then
		side = 0
	end
	local target, rate
	if centred then
		target = 0
		rate = if throttle > 0.3 then tune.HoldDecay else tune.LiftDecay
	else
		target = -steer * maxSlip
		if throttle > 0.8 then
			target *= tune.PowerOver
		end
		target = math.clamp(target, -maxSlip, maxSlip)
		if side == 0 then
			side = sign(target)
		end
		if sign(target) ~= side then
			target *= tune.FlickShare
			rate = tune.CatchRate
		elseif math.abs(target) < math.abs(slip) and sign(slip) == side then
			-- Less lock than the current angle: settle at the hold rate, don't snap back.
			rate = tune.HoldDecay
		else
			rate = tune.GrowRate
		end
	end
	return slip + math.clamp(target - slip, -rate * dt, rate * dt), side
end

-- The drift path's turn as a share (-1..1, + = left) of the car's steering rate: mostly
-- set by the slip angle (a held slide keeps carving round the corner), partly by the wheel
-- (counter-steer opens the line up and straightens the car out).
function CarPhysicsMath.driftPathShare(slip: number, maxSlip: number, steer: number, tune: DriftTuning): number
	local slipShare = math.clamp(slip / math.max(maxSlip, 1e-3), -1, 1)
	return math.clamp(tune.SlipPath * slipShare - (1 - tune.SlipPath) * steer, -1, 1)
end

-- Step a value toward 0 by at most rate * dt.
function CarPhysicsMath.easeToZero(value: number, rate: number, dt: number): number
	return value - math.clamp(value, -rate * dt, rate * dt)
end

-- Closest point of a box (half-size hx, hy, hz, centred at the origin of its own space)
-- to the point (px, py, pz) in that same space. For long barriers the part's centre can be
-- far down the road, so contact maths has to use this instead of the part's position.
function CarPhysicsMath.closestOnBox(
	px: number,
	py: number,
	pz: number,
	hx: number,
	hy: number,
	hz: number
): (number, number, number)
	return math.clamp(px, -hx, hx), math.clamp(py, -hy, hy), math.clamp(pz, -hz, hz)
end

-- Yaw torque sign from a push `n` (direction the obstacle pushes the car) at contact point
-- `p` (car space, flat): (p x n).y. Hit on the front-left corner from the left: the nose is
-- pushed right (-1); hit on the rear-left: the tail swings right, nose left (+1).
function CarPhysicsMath.yawKick(px: number, pz: number, nx: number, nz: number): number
	return sign(pz * nx - px * nz)
end

-- Yaw rate (+ = left) that turns a nose heading (fx, fz) pointing into a surface with
-- outward normal (nx, nz) back to running along it: proportional to how far it points in,
-- capped at maxRate. 0 when it already points along or away from the surface.
function CarPhysicsMath.deflectYaw(
	fx: number,
	fz: number,
	nx: number,
	nz: number,
	gain: number,
	maxRate: number
): number
	local into = -(fx * nx + fz * nz)
	if into <= 0 then
		return 0
	end
	local turn = sign(fz * nx - fx * nz) -- (f x n).y: + = turn left toward the normal
	if turn == 0 then
		turn = 1 -- dead head-on: pick a side
	end
	return turn * math.min(into * gain, maxRate)
end

-- Speed kept after a glancing hit with `closingMph` straight into the obstacle.
function CarPhysicsMath.glanceKeep(closingMph: number, lossPerMph: number, minKeep: number): number
	return math.clamp(1 - closingMph * lossPerMph, minKeep, 1)
end

-- One semi-implicit step of a damped spring pulling `x` (velocity `v`) toward `target`.
-- `damping` is the damping ratio (1 = critically damped). Stable for any dt the game
-- produces (sub-steps above 1/120 s).
function CarPhysicsMath.springStep(
	x: number,
	v: number,
	target: number,
	stiffness: number,
	damping: number,
	dt: number
): (number, number)
	local steps = math.max(1, math.ceil(dt * 120))
	local h = dt / steps
	local c = 2 * damping * math.sqrt(stiffness)
	for _ = 1, steps do
		v += (stiffness * (target - x) - c * v) * h
		x += v * h
	end
	return x, v
end

-- Upward speed that lifts a body `step` studs plus `clearance` against `gravity`
-- (ballistic: v = sqrt(2 g h)). For the step-up assist.
function CarPhysicsMath.stepHopSpeed(step: number, clearance: number, gravity: number): number
	return math.sqrt(2 * gravity * math.max(step + clearance, 0))
end

-- Touch thumbstick steering: a dead zone, then an expo curve (small thumb moves steer
-- gently) that still reaches full lock at the edge.
function CarPhysicsMath.steerCurve(x: number, deadZone: number, expo: number): number
	local magnitude = math.max(math.abs(x) - deadZone, 0) / math.max(1 - deadZone, 1e-3)
	return sign(x) * math.min(magnitude, 1) ^ expo
end

-- Steering quality 0..1 from the Grip upgrade level (0 = stock, maxLevel = best).
function CarPhysicsMath.steerQuality(level: number, maxLevel: number): number
	return math.clamp(level / math.max(maxLevel, 1), 0, 1)
end

-- One step of the steering rack: the wheel position (-1..1) moves toward the input at
-- `inRate` full locks per second while turning further in, and at `outRate` while coming
-- back toward centre. Reversing (left to right) comes back to centre first, never past it
-- in the same step, so a quick flick goes through straight-ahead instead of jumping.
function CarPhysicsMath.steerRack(wheel: number, target: number, dt: number, inRate: number, outRate: number): number
	if wheel ~= 0 and sign(target) ~= sign(wheel) then
		-- Heading back to (or through) centre: stop at centre this step.
		local step = outRate * dt
		if math.abs(wheel) <= step then
			return 0
		end
		return wheel - sign(wheel) * step
	end
	local gap = target - wheel
	local rate = if math.abs(target) > math.abs(wheel) then inRate else outRate
	local step = rate * dt
	if math.abs(gap) <= step then
		return target
	end
	return wheel + sign(gap) * step
end

-- First-order lag (frame-rate independent): `value` eases toward `target` with time
-- constant `tau` seconds. The car's yaw rate builds and settles like tyres taking a set.
function CarPhysicsMath.lag(value: number, target: number, dt: number, tau: number): number
	if tau <= 0 then
		return target
	end
	return target + (value - target) * math.exp(-dt / tau)
end

return CarPhysicsMath
