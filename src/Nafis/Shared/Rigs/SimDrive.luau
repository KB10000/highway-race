--!strict
-- Straight-line physics for detailed cars (rig.Drive): engine power through the real gearbox, tyre
-- grip off the line, air drag, engine braking and road-car brakes. Steering is not touched.
-- Pure numbers, no Roblox calls. Any speed unit, as long as it is one unit (per second).
local M = {}

-- Engine torque by revs (0 idle .. 1 redline), 1 at its best. Turbo engines fill in early.
function M.torque(r: number, turbo: boolean): number
	r = math.clamp(r, 0, 1.02)
	if turbo then
		return if r < 0.25 then 0.55 + 1.8 * r elseif r < 0.75 then 1 else 1 - (r - 0.75) * 0.72
	end
	return if r < 0.7 then 0.62 + 0.543 * r else 1 - (r - 0.7) * 0.4
end

export type Car = { power: number, drag: number, roll: number, grip: number, turbo: boolean, gears: { number }, top: number }

-- Pull at `speed` in the gear that tops out at `gearTop`: torque x gearing, never more than the tyres hold.
function M.pull(car: Car, speed: number, gearTop: number, idleShare: number, throttle: number): number
	local revs = math.max(speed / gearTop, 0.32) -- the clutch slips below this
	local r = (revs - idleShare) / (1 - idleShare)
	return math.min(car.power / gearTop * M.torque(r, car.turbo), car.grip) * throttle
end

function M.resist(car: Car, speed: number): number
	return car.roll + car.drag * speed * speed
end

-- Lifting off: air, tyres and the engine holding the car back, more in a low gear and at high revs.
function M.coast(car: Car, speed: number, gearTop: number, engineBrake: number): number
	return M.resist(car, speed) + engineBrake * (0.35 + 0.65 * math.min(speed / gearTop, 1)) * math.min(car.top * 0.45 / gearTop, 2)
end

-- Best run to `target`: seconds, always in the gear that pulls hardest.
function M.time(car: Car, from: number, target: number, idleShare: number, shift: number): number
	local v, t, gear, dt = from, 0, 0, 0.02
	while v < target and t < 90 do
		local best, pull = 1, -1
		for i, top in car.gears do
			if v <= top * 0.985 then
				local p = M.pull(car, v, top, idleShare, 1)
				if p > pull then
					best, pull = i, p
				end
			end
		end
		if gear ~= 0 and best ~= gear then
			t += shift
		end
		gear = best
		v += math.max(pull - M.resist(car, v), 0.001) * dt
		t += dt
	end
	return t
end

-- The car whose best 0-60 and top speed are the ones on its spec sheet. `gears` = speed at the
-- redline in each gear, `sixty` = 60 mph in the same unit.
function M.fit(gears: { number }, top: number, zeroToSixty: number, sixty: number, turbo: boolean, idleShare: number, shift: number, grip: number, punch: number?): Car
	local car: Car = { power = 1, drag = 0, roll = sixty * 0.006, grip = grip, turbo = turbo, gears = gears, top = top }
	local low, high = sixty * 0.02 * top, sixty * 4 * top
	for _ = 1, 26 do
		car.power = (low + high) / 2
		-- Drag that balances the engine exactly at top speed, in the gear that pulls hardest there.
		local pull = 0
		for _, gearTop in gears do
			if gearTop >= top * 0.985 then
				pull = math.max(pull, M.pull(car, top, gearTop, idleShare, 1))
			end
		end
		car.drag = math.max(pull - car.roll, 0) / (top * top)
		if M.time(car, 0, sixty, idleShare, shift) > zeroToSixty then
			low = car.power
		else
			high = car.power
		end
	end
	-- Punch: more engine than the spec sheet for a livelier car, with the drag raised to keep its top speed.
	car.power *= punch or 1
	local pull = 0
	for _, gearTop in gears do
		if gearTop >= top * 0.985 then
			pull = math.max(pull, M.pull(car, top, gearTop, idleShare, 1))
		end
	end
	car.drag = math.max(pull - car.roll, 0) / (top * top)
	return car
end

return M
