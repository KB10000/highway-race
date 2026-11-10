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
	gear: number, -- 1..GEARS
	rpm: number,
	reverse: boolean,
	shiftUntil: number, -- os.clock() until which power is cut for a shift
	shiftedAt: number, -- os.clock() of the last shift (for the shifter animation)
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

-- Manual shift up. Returns false when already in top gear.
function Transmission.ShiftUp(state: State, now: number): boolean
	if state.gear >= GEARS then
		return false
	end
	shift(state, state.gear + 1, now)
	return true
end

-- Manual shift down. Refused (returns false) if it would over-rev the engine.
function Transmission.ShiftDown(state: State, maxSpeed: number, speed: number, now: number): boolean
	if state.gear <= 1 then
		return false
	end
	if math.abs(speed) > Transmission.GearTop(maxSpeed, state.gear - 1) * 1.02 then
		return false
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
	elseif math.abs(speed) < 0.5 and state.gear == 1 then
		return "N"
	end
	return tostring(state.gear)
end

-- 0..1 position of the RPM needle.
function Transmission.RpmFraction(state: State): number
	return math.clamp(state.rpm / T.RedlineRPM, 0, 1)
end

return Transmission
