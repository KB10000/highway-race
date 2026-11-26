--!strict
-- Gearbox model (pure logic, no Roblox instances), used by the client car
-- controller. Gives each car 6 forward gears with an RPM, a power band, a rev
-- limiter and short shift cuts. Automatic mode shifts by itself; manual mode
-- shifts only when told to.

local CarConfig = require(script.Parent.CarConfig)

local T = CarConfig.Transmission
local GEARS = #T.GearTopFractions

export type Mode = "Auto" | "Manual"

export type State = {
	mode: Mode,
	gear: number, -- 1..GEARS, or 0 = neutral (either gearbox: the Neutral key)
	rpm: number,
	reverse: boolean,
	shiftUntil: number, -- os.clock() until which power is cut for a shift
	shiftedAt: number, -- os.clock() of the last shift (for the shifter animation)
	lastUpdate: number, -- os.clock() of the last Update (neutral free-revving needs dt)
}

local Transmission = {}

Transmission.Gears = GEARS

function Transmission.new(mode: Mode?): State
	return {
		mode = mode or T.DefaultMode :: Mode,
		gear = 1,
		rpm = T.IdleRPM,
		reverse = false,
		shiftUntil = 0,
		shiftedAt = 0,
		lastUpdate = 0,
	}
end

-- Top speed (studs/s) in `gear` for a car whose overall top speed is `maxSpeed`.
function Transmission.GearTop(maxSpeed: number, gear: number): number
	return maxSpeed * T.GearTopFractions[math.clamp(gear, 1, GEARS)]
end

local function rpmFor(maxSpeed: number, gear: number, speed: number): number
	local fraction = math.clamp(math.abs(speed) / Transmission.GearTop(maxSpeed, gear), 0, 1)
	return T.IdleRPM + fraction * (T.RedlineRPM - T.IdleRPM)
end

-- Pull from the engine at this RPM: weak low down, full in the mid-range, a
-- little less right at the redline.
local function powerBand(rpm: number): number
	local r = (rpm - T.IdleRPM) / (T.RedlineRPM - T.IdleRPM)
	if r < 0.3 then
		return 0.55 + r * 1.5
	elseif r < 0.88 then
		return 1
	end
	return 0.9
end

local function shift(state: State, gear: number, now: number)
	state.gear = gear
	state.shiftUntil = now + T.ShiftTime
	state.shiftedAt = now
end

-- The lowest gear that won't over-rev at this speed (leaving neutral on the move).
local function gearFor(maxSpeed: number, speed: number): number
	for g = 1, GEARS do
		if math.abs(speed) <= Transmission.GearTop(maxSpeed, g) * 0.92 then
			return g
		end
	end
	return GEARS
end

-- Manual shift up. Returns false when already in top gear. Out of neutral it drops into the gear
-- that suits the speed (pass maxSpeed and speed), or 1st when standing.
function Transmission.ShiftUp(state: State, now: number, maxSpeed: number?, speed: number?): boolean
	if state.gear >= GEARS then
		return false
	end
	if state.gear == 0 and maxSpeed and speed then
		shift(state, gearFor(maxSpeed, speed), now)
		return true
	end
	shift(state, state.gear + 1, now)
	return true
end

-- Shift down (Q), at any speed (Nafis 2026-11-26). A gear too low for the speed is allowed: the
-- engine sits on the rev limiter while the car slows. Below 1st is neutral, at any speed: the
-- revs fall slowly and W free-revs the engine, so people can rev and pop mid-chase. In Auto, Q
-- goes straight to neutral and E (ShiftUp) drops back into the gear that suits the speed.
function Transmission.ShiftDown(state: State, _maxSpeed: number, _speed: number, now: number): boolean
	if state.gear <= 0 then
		return false
	end
	if state.gear == 1 or state.mode ~= "Manual" then
		state.gear = 0
		state.shiftedAt = now
		return true
	end
	shift(state, state.gear - 1, now)
	return true
end

-- Updates RPM and (in Auto) the gear. Returns the acceleration multiplier for
-- this frame (0 during a shift) and the speed cap in the current gear.
function Transmission.Update(
	state: State,
	maxSpeed: number,
	speed: number,
	throttle: number,
	now: number
): (number, number)
	state.reverse = speed < -0.5
	local dt = math.clamp(now - state.lastUpdate, 0, 0.1)
	state.lastUpdate = now

	-- Neutral: no drive at all; W revs the engine on its own (quick to rise, slower to fall)
	-- and bounces off the limiter at redline. The speed cap of 0 lets the car coast down.
	if state.gear == 0 then
		local target = T.IdleRPM + math.clamp(throttle, 0, 1) * (T.RedlineRPM * 1.04 - T.IdleRPM)
		local rate = if target > state.rpm then 9 else 0.6 -- revs fall slowly in neutral
		state.rpm += (target - state.rpm) * math.min(rate * dt, 1)
		if throttle > 0.9 and state.rpm > T.RedlineRPM * 0.985 then
			state.rpm = T.RedlineRPM * 0.93 -- limiter cut
		end
		state.rpm = math.clamp(state.rpm, T.IdleRPM, T.RedlineRPM)
		return 0, 0
	end

	if state.reverse then
		state.rpm = T.IdleRPM
			+ math.clamp(-speed / (maxSpeed * T.GearTopFractions[1]), 0, 1) * (T.RedlineRPM - T.IdleRPM)
		return 1, maxSpeed
	end

	-- Manual: rolling to a near stop drops back to 1st, so the car never
	-- crawls away in 6th (an anti-stall, not a real shift: no power cut).
	if state.mode == "Manual" and state.gear > 1 and speed < Transmission.GearTop(maxSpeed, 1) * 0.15 then
		state.gear = 1
	end

	local rpm = rpmFor(maxSpeed, state.gear, speed)
	if state.mode == "Auto" and now >= state.shiftUntil then
		if rpm >= T.AutoUpshiftRPM and state.gear < GEARS then
			shift(state, state.gear + 1, now)
		elseif rpm < T.AutoDownshiftRPM and state.gear > 1 then
			-- Only drop a gear when it won't over-rev.
			if speed < Transmission.GearTop(maxSpeed, state.gear - 1) * 0.92 then
				shift(state, state.gear - 1, now)
			end
		end
		rpm = rpmFor(maxSpeed, state.gear, speed)
	end
	-- Revving with the clutch slipping at a standstill.
	if throttle > 0.05 and rpm < T.IdleRPM + 1800 * throttle then
		rpm = T.IdleRPM + 1800 * throttle
	end
	state.rpm = rpm

	if now < state.shiftUntil then
		return 0, Transmission.GearTop(maxSpeed, state.gear)
	end
	local boost = 1 + T.LowGearBoost * (GEARS - state.gear)
	return powerBand(rpm) * boost, Transmission.GearTop(maxSpeed, state.gear)
end

-- What to show on a gear indicator.
function Transmission.GearLabel(state: State, speed: number): string
	if state.reverse then
		return "R"
	elseif state.gear == 0 then
		return "N"
	elseif state.mode == "Auto" and math.abs(speed) < 0.5 and state.gear == 1 then
		return "N"
	end
	return tostring(state.gear)
end

-- 0..1 position of the RPM needle.
function Transmission.RpmFraction(state: State): number
	return math.clamp(state.rpm / T.RedlineRPM, 0, 1)
end

return Transmission
