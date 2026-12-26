-- Lune tests for WheelMath. Run from the repo root:
--   lune run src/Abdur/Dev/tests/WheelMath.spec.luau

local WheelMath = require("../../Shared/WheelMath")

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

local slices = WheelMath.layout(20000)
check("slice count", #slices, WheelMath.SLICES)
check("same day, same wheel", WheelMath.layout(20000)[1].label, slices[1].label)
check("top prize", WheelMath.topCash(slices), 150000)

local weight, average = 0, 0
for _, slice in slices do
	weight += slice.weight
	if slice.kind == "Cash" then
		check(`{slice.label} smallest`, WheelMath.rollCash(slice, 0), slice.min)
		check(`{slice.label} largest`, WheelMath.rollCash(slice, 0.999999), slice.max)
		average += slice.weight / 100 * ((slice.min :: number) + (slice.max :: number)) / 2
	end
end
for _, slice in slices do
	check(`{slice.label} is not an extra spin`, slice.kind == "Spin", false)
end
check("weights add up to 100", weight, 100)
check("average cash per spin", average, 16000)
check("pick start", WheelMath.pick(slices, 0), 1)
check("pick end", WheelMath.pick(slices, 0.999999), #slices)

print(`WheelMath: {passes} passed, {failures} failed`)
if failures > 0 then
	error("WheelMath tests failed")
end
