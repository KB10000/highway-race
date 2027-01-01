-- Lune tests for CombatMath and Config.Combat. Run from the repo root:
--   lune run src/Abdur/Dev/tests/CombatMath.spec.luau

local Config = require("../../Shared/Config")
local M = require("../../Shared/CombatMath")

local C = Config.Combat
local failures, passes = 0, 0
local function check(name: string, actual: any, expected: any)
	if actual == expected then
		passes += 1
	else
		failures += 1
		print(`FAIL {name}: expected {expected}, got {actual}`)
	end
end

for kind, list in C.Hits do
	for stars = 1, 7 do
		check(`{kind} never easier at {stars} stars`, M.hits(list, stars) <= M.hits(list, stars + 1), true)
	end
end
check("no stars counts as one", M.hits(C.Hits.Police, 0), 10)
check("police at 7", M.hits(C.Hits.Police, 7), 25)
check("tank at 7", M.hits(C.Hits.Tank, 7), 90)

check("both high enough", M.mayFight(5, 5, 9), true)
check("new shooter", M.mayFight(5, 4, 9), false)
check("new target", M.mayFight(5, 9, 4), false)

check("blast centre", M.falloff(0, 10), 1)
check("blast edge", M.falloff(10, 10), 0.5)
check("outside", M.falloff(10.1, 10), 0)

-- Holding the trigger at 60 frames a second.
local gun = C.Turret
local state, now = M.newHeat(), 0
local function hold(seconds: number): number
	local shots, stop = 0, now + seconds
	while now < stop and now >= state.lockedUntil do
		if now - state.at >= gun.Interval and M.shoot(state, now, gun) then
			shots += 1
		end
		now += 1 / 60
	end
	return shots
end
local shots = hold(20)
check("overheats after about 6 s", now > 5.5 and now < 7, true)
check("about 37 shots", shots >= 34 and shots <= 40, true)
check("full when it locks", M.heatAt(state, now, gun) > 0.95, true)
check("no shot while locked", M.shoot(state, now + gun.LockSeconds - 0.1, gun), false)
check(
	"half way it is half full",
	math.abs(M.heatAt(state, state.lockedUntil - gun.LockSeconds / 2, gun) - 0.5) < 0.01,
	true
)
check("cold after the lock", M.heatAt(state, state.lockedUntil, gun), 0)
check("fires again after the lock", M.shoot(state, state.lockedUntil, gun), true)
check("too fast is refused", M.shoot(state, state.at + 0.03, gun), false)

-- Two-second bursts with a two-second pause never lock it.
state, now = M.newHeat(), 0
for _ = 1, 20 do
	hold(2)
	now += 2
end
check("bursts never overheat", state.lockedUntil, -math.huge)

check("ray hits the saucer", math.abs((M.raySaucer(0, -55, 0, 0, 1, 0, 18, 4) or 0) - 51) < 1e-6, true)
check("ray beside it", M.raySaucer(19, -55, 0, 0, 1, 0, 18, 4), nil)
check("ray the other way", M.raySaucer(0, -55, 0, 0, -1, 0, 18, 4), nil)

local function v(x: number, y: number, z: number): any
	return setmetatable({ X = x, Y = y, Z = z }, {
		__sub = function(a: any, b: any)
			return v(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
		end,
	})
end
check("beside the line", M.segmentDistance(v(5, 3, 0), v(0, 0, 0), v(10, 0, 0)), 3)
check("past its end", M.segmentDistance(v(14, 3, 0), v(0, 0, 0), v(10, 0, 0)), 5)
check("a blast is a point", M.segmentDistance(v(0, 3, 4), v(0, 0, 0), v(0, 0, 0)), 5)

print(`CombatMath: {passes} passed, {failures} failed`)
if failures > 0 then
	error("tests failed")
end
