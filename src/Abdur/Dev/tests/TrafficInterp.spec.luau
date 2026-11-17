-- Lune tests for Nafis/Shared/TrafficInterp (city traffic pose smoothing).
-- Run from the repo root:
--   lune run src/Abdur/Dev/tests/TrafficInterp.spec.luau

local M = require("../../../Nafis/Shared/TrafficInterp")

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

local function at(buffer, t: number): number
	local a, b, alpha = M.Sample(buffer, t)
	return a + (b - a) * alpha
end

local step = 0.05

-- Empty buffer: nothing to show.
do
	local a = M.Sample({}, 1)
	check("empty buffer gives nil", a == nil)
end

-- Evenly spaced poses: linear motion in between.
do
	local buf = {}
	for i = 0, 4 do
		M.Push(buf, i * step, i * 10, step)
	end
	check("before first sample holds first", at(buf, -1) == 0)
	check("halfway between samples", near(at(buf, 0.075), 15))
	check("no extrapolation past newest", at(buf, 10) == 40)
end

-- Jittery arrival is smoothed toward even spacing.
do
	local buf = {}
	M.Push(buf, 0, 0, step)
	M.Push(buf, 0.08, 10, step) -- late by 0.03
	check("late sample timed near one step", buf[2].t < 0.06 and buf[2].t > 0.05)
	M.Push(buf, 0.081, 20, step) -- arrived in the same burst
	check("burst sample keeps increasing time", buf[3].t > buf[2].t)
end

-- Long gap (car stood still): hold until just before the new pose, no slow creep.
do
	local buf = {}
	M.Push(buf, 0, 5, step)
	M.Push(buf, 3, 9, step)
	check("hold sample inserted", #buf == 3 and buf[2].v == 5)
	check("still holding mid-gap", at(buf, 1.5) == 5)
	check("moves only in the last step", at(buf, 3 - step / 2) > 5 and at(buf, 3) == 9)
end

-- Buffer stays short.
do
	local buf = {}
	for i = 0, 40 do
		M.Push(buf, i * step, i, step)
	end
	check("buffer capped", #buf <= M.MAX_SAMPLES)
	M.Sample(buf, 40 * step - M.DELAY)
	check("old samples dropped on sample", #buf <= 4)
end

print(`TrafficInterp: {passes} passed, {failures} failed`)
if failures > 0 then
	error("TrafficInterp spec failed")
end
