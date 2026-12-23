--!strict
-- Gearbox model (pure logic, no Roblox instances), used by the client car controller. Each car
-- drives its own real gearbox (Abdur/Gearboxes): 6 to 10 gears, its own redline and gear
-- speeds. A shift eases the pull down and back up while the revs glide to the next gear, so
-- nothing jumps. Modes: Auto (shifts early when you cruise, at the redline flat out), Sport
-- (holds the revs) and Manual (shifts only when told to).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CarConfig = require(script.Parent.CarConfig)
local Gearboxes = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Gearboxes"))
local Units = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Units"))

local T = CarConfig.Transmission

export type Mode = "Auto" | "Sport" | "Manual"

export type State = {
	mode: Mode,
	box: Gearboxes.Box,
	gear: number, -- 1..n, or 0 = neutral (any mode: the Neutral key)
	rpm: number,
	reverse: boolean,
	stretch: number, -- longer gearing when upgrades / nitro outrun the last gear (1 = stock)
	demand: number, -- 0..1 how hard the driver is pushing: up at once, down slowly
	shiftedAt: number, -- os.clock() of the last shift (shifter animation, gear readout)
	shiftUntil: number, -- os.clock() when the shift is finished
	shiftFrom: number, -- rpm when it started
	lastUpdate: number,
}

local Transmission = {}

-- How each kind of box shifts: seconds, and how much of the pull goes away half-way through.
local SHIFTS = {
	DCT = { time = 0.12, dip = 0.35 },
	Auto = { time = 0.2, dip = 0.5 },
	Manual = { time = 0.28, dip = 0.85 },
}
-- Automatic shift points, shares of the redline: { cruising, flat out }.
local UP_AT = { 0.42, 0.965 }
local DOWN_AT = { 0.2, 0.46 }
local KICK_BELOW = 0.48 -- floor it under this and the box drops to the lowest gear that fits...
local KICK_FITS = 0.86 -- ...below this
local DEMAND_FALL = 0.55 -- per second off the throttle
local SPORT_DEMAND = 0.85
local SETTLE = 0.12 -- seconds between automatic shifts
local REV_FOLLOW = 20 -- 1/s, how closely the revs follow the wheels
local TRIM = 0.93 -- shifts no longer cut the power, so a little less pull keeps every car as quick as before

function Transmission.new(mode: Mode?, vehicleId: any): State
	local box = Gearboxes.Get(vehicleId)
	return {
		mode = mode or T.DefaultMode :: Mode,
		box = box,
		gear = 1,
		rpm = box.Idle,
		reverse = false,
		stretch = 1,
		demand = 0,
		shiftedAt = 0,
		shiftUntil = 0,
		shiftFrom = box.Idle,
		lastUpdate = 0,
	}
end

function Transmission.Gears(state: State): number
	return #state.box.Ratios
end

-- Speed (studs/s) at the redline in `gear`.
function Transmission.GearTop(state: State, gear: number): number
	return Units.MphToStudsPerSecond(Gearboxes.TopMph(state.box, gear)) * state.stretch
end

local function lerp(range: { number }, t: number): number
	return range[1] + (range[2] - range[1]) * t
end

-- Engine speed for a road speed in `gear`, as a share of the redline (may pass 1).
local function revs(state: State, gear: number, speed: number): number
	return math.abs(speed) / Transmission.GearTop(state, gear)
end

-- Pull from the engine at this RPM: weak low down, full in the mid-range, a little less right
-- at the redline.
local function powerBand(box: Gearboxes.Box, rpm: number): number
	local r = (rpm - box.Idle) / (box.Redline - box.Idle)
	if r < 0.3 then
		return 0.55 + math.max(r, 0) * 1.5
	elseif r < 0.85 then
		return 1
	end
	return 1 - (r - 0.85) / 0.15 * 0.1
end

local function shift(state: State, gear: number, now: number)
	state.gear = gear
	state.shiftFrom = state.rpm
	state.shiftUntil = now + SHIFTS[state.box.Kind].time
	state.shiftedAt = now
end

-- The lowest gear that keeps the revs under `share` of the redline at this speed.
local function gearFor(state: State, speed: number, share: number): number
	local last = Transmission.Gears(state)
	for g = 1, last do
		if revs(state, g, speed) <= share then
			return g
		end
	end
	return last
end

-- Shift up. Returns false when already in top gear. Out of neutral it drops into the gear that
-- suits the speed, or 1st when standing.
function Transmission.ShiftUp(state: State, now: number, _maxSpeed: number?, speed: number?): boolean
	if state.gear >= Transmission.Gears(state) then
		return false
	end
	shift(state, if state.gear == 0 and speed then gearFor(state, speed, 0.9) else state.gear + 1, now)
	return true
end

-- Shift down (Q), at any speed (Nafis 2026-11-26). A gear too low for the speed is allowed: the
-- engine sits on the rev limiter while the car slows. Below 1st is neutral, at any speed: the
-- revs fall slowly and W free-revs the engine, so people can rev and pop mid-chase. In Auto and
-- Sport, Q goes straight to neutral and E (ShiftUp) drops back into the gear that suits the speed.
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

local function autoShift(state: State, speed: number, throttle: number, now: number)
	local r = revs(state, state.gear, speed)
	local up = lerp(UP_AT, state.demand)
	if r >= up and state.gear < Transmission.Gears(state) then
		shift(state, state.gear + 1, now)
	elseif state.gear > 1 then
		if throttle > 0.7 and r < KICK_BELOW then
			local gear = gearFor(state, speed, KICK_FITS)
			if gear < state.gear then
				shift(state, gear, now)
			end
		elseif r < lerp(DOWN_AT, state.demand) and revs(state, state.gear - 1, speed) < up * 0.92 then
			shift(state, state.gear - 1, now)
		end
	end
end

-- Updates RPM and (in Auto / Sport) the gear. Returns the acceleration multiplier for this frame
-- and the speed cap in the current gear.
function Transmission.Update(
	state: State,
	maxSpeed: number,
	speed: number,
	throttle: number,
	now: number
): (number, number)
	local box = state.box
	state.reverse = speed < -0.5
	local dt = math.clamp(now - state.lastUpdate, 0, 0.1)
	state.lastUpdate = now

	-- Neutral: no drive at all; W revs the engine on its own (quick to rise, slower to fall)
	-- and bounces off the limiter at redline. The speed cap of 0 lets the car coast down.
	if state.gear == 0 then
		local target = box.Idle + math.clamp(throttle, 0, 1) * (box.Redline * 1.04 - box.Idle)
		local rate = if target > state.rpm then 9 else 0.6 -- revs fall slowly in neutral
		state.rpm += (target - state.rpm) * math.min(rate * dt, 1)
		if throttle > 0.9 and state.rpm > box.Redline * 0.985 then
			state.rpm = box.Redline * 0.93 -- limiter cut
		end
		state.rpm = math.clamp(state.rpm, box.Idle, box.Redline)
		return 0, 0
	end

	local follow = 1 - math.exp(-REV_FOLLOW * dt)
	if state.reverse then
		local target = math.clamp(revs(state, 1, speed) * box.Redline, box.Idle, box.Redline)
		state.rpm += (target - state.rpm) * follow
		return 1, maxSpeed
	end

	-- Upgrades and nitro can outrun the last gear: the gearing gets longer, little by little.
	local last = Transmission.Gears(state)
	local need = maxSpeed * 1.04 / Transmission.GearTop(state, last)
	if need > 1 then
		state.stretch *= 1 + math.min(need - 1, 0.1 * dt)
	end

	state.demand = math.max(throttle, state.demand - DEMAND_FALL * dt, if state.mode == "Sport" then SPORT_DEMAND else 0)
	if state.mode == "Manual" then
		-- Rolling to a near stop drops back to 1st, so the car never crawls away in 6th (an
		-- anti-stall, not a real shift: the pull stays).
		if state.gear > 1 and speed < Transmission.GearTop(state, 1) * 0.15 then
			state.gear = 1
		end
	elseif now >= state.shiftUntil + SETTLE then
		autoShift(state, speed, throttle, now)
	end

	local target = math.clamp(revs(state, state.gear, speed) * box.Redline, box.Idle, box.Redline)
	-- Pulling away: the clutch slips and the engine revs above the wheels.
	target = math.max(target, box.Idle + 1800 * throttle)

	local kind = SHIFTS[box.Kind]
	local pull = 1
	if now < state.shiftUntil then
		local x = math.clamp(1 - (state.shiftUntil - now) / kind.time, 0, 1)
		state.rpm = state.shiftFrom + (target - state.shiftFrom) * x * x * (3 - 2 * x)
		pull = 1 - kind.dip * math.sin(math.pi * x)
	else
		state.rpm += (target - state.rpm) * follow
	end

	-- Low gears pull harder: up to +40% in a first gear that tops out at a quarter of the car's speed.
	local gearTop = Transmission.GearTop(state, state.gear)
	local short = math.clamp(1 - (gearTop / maxSpeed - 0.24) / 0.76, -0.25, 1)
	return TRIM * pull * powerBand(box, target) * (1 + T.LowGearBoost * 5 * short), gearTop
end

-- What to show on a gear indicator.
function Transmission.GearLabel(state: State, speed: number): string
	if state.reverse then
		return "R"
	elseif state.gear == 0 then
		return "N"
	elseif state.mode ~= "Manual" and math.abs(speed) < 0.5 and state.gear == 1 then
		return "N"
	end
	return tostring(state.gear)
end

-- 0..1 position of the RPM needle (share of the redline).
function Transmission.RpmFraction(state: State): number
	return math.clamp(state.rpm / state.box.Redline, 0, 1)
end

return Transmission
