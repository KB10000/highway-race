-- Lune tests for LoginMath. Run from the repo root:
--   lune run src/Abdur/Dev/tests/LoginMath.spec.luau

local LoginMath = require("../../Shared/LoginMath")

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

check("first time keeps the known streak", LoginMath.run(100, nil, nil, 5), 5)
check("first time, no streak yet", LoginMath.run(100, nil, nil, 0), 1)
check("same day", LoginMath.run(100, 100, 6, 6), 6)
check("next day", LoginMath.run(101, 100, 6, 7), 7)
check("missed a day", LoginMath.run(102, 100, 6, 1), 1)

-- 21 days in a row: a key on days 7, 14 and 21 only.
local run: number, day: number? = 0, nil
for today = 1, 21 do
	run = LoginMath.run(today, day, if day then run else nil, 1)
	day = today
	check(`day {today} count`, run, today)
	check(`day {today} key`, LoginMath.earnsKey(run), today % 7 == 0)
end
check("day 8 is day 1 again", LoginMath.dayOf(8), 1)

for _, week in LoginMath.Weeks do
	local total = 0
	for _, key in week.Keys do
		total += key.Chance
	end
	check(`{week.Kind} chances add up to 100`, total, 100)
end
-- Ten years of weeks: a new kind every week, and all four in each round.
local bad, before = 0, nil
local seen = {}
for index = 2900, 3419 do
	local monday = index * 7 - 3
	local kind = LoginMath.weekOf(monday).Kind
	if kind == before or kind ~= LoginMath.weekOf(monday + 6).Kind then
		bad += 1
	end
	before = kind
	if index % 4 == 0 then
		seen = {}
	end
	if seen[kind] then
		bad += 1
	end
	seen[kind] = true
end
check("weeks that repeat or change halfway", bad, 0)
check("key day from day 3", LoginMath.keyDay(100, 3), 104)
check("key day on day 7", LoginMath.keyDay(100, 14), 100)
local won = {}
local nitro = LoginMath.Weeks[1].Keys
for i = 0, 9999 do
	local box = LoginMath.pick(nitro, (i + 0.5) / 10000).Box
	won[box] = (won[box] or 0) + 1
end
check("tier 1 in 80 %", won.NitroTier1, 8000)
check("tier 2 in 15 %", won.NitroTier2, 1500)
check("tier 3 in 5 %", won.NitroTier3, 500)
check("find", (LoginMath.find("NitroTier2") :: any).Name, "Tier 2")

print(`LoginMath: {passes} passed, {failures} failed`)
if failures > 0 then
	error("LoginMath tests failed")
end
