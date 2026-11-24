-- Lune tests for ProgressMath. Run from the repo root:
--   lune run src/Abdur/Dev/tests/ProgressMath.spec.luau

local Config = require("../../Shared/Config")
local ProgressMath = require("../../Shared/ProgressMath")

local cfg = Config.Progress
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

-- Levels
check("level 1 needs 0", ProgressMath.xpForLevel(cfg, 1), 0)
check("level 2 needs base", ProgressMath.xpForLevel(cfg, 2), cfg.LevelBaseXp)
check("xp 0 is level 1", ProgressMath.levelForXp(cfg, 0), 1)
check("just under level 2", ProgressMath.levelForXp(cfg, cfg.LevelBaseXp - 1), 1)
check("exactly level 2", ProgressMath.levelForXp(cfg, cfg.LevelBaseXp), 2)
check("capped at max", ProgressMath.levelForXp(cfg, 1e12), cfg.MaxLevel)
local increasing = true
for level = 2, cfg.MaxLevel - 1 do
	local step = ProgressMath.xpForLevel(cfg, level + 1) - ProgressMath.xpForLevel(cfg, level)
	local before = ProgressMath.xpForLevel(cfg, level) - ProgressMath.xpForLevel(cfg, level - 1)
	if step < before then
		increasing = false
	end
end
check("each level costs at least as much as the last", increasing, true)
local into, need = ProgressMath.levelProgress(cfg, cfg.LevelBaseXp + 10)
check("progress into level 2", into, 10)
check("level 2 -> 3 cost", need, ProgressMath.xpForLevel(cfg, 3) - ProgressMath.xpForLevel(cfg, 2))
local maxInto, maxNeed = ProgressMath.levelProgress(cfg, 1e12)
check("max level progress", maxInto + maxNeed, 0)
check("level 10 is reachable in about an hour (< 30k XP)", ProgressMath.xpForLevel(cfg, 10) < 30000, true)
-- Steeper curve from LevelSteepFrom (gentle before it)
check("early step uses LevelGrowth", ProgressMath.stepXp(cfg, 9), math.floor(cfg.LevelBaseXp * 9 ^ cfg.LevelGrowth))
check(
	"late step uses LevelGrowthSteep",
	ProgressMath.stepXp(cfg, 10),
	math.floor(cfg.LevelBaseXp * 10 ^ cfg.LevelGrowthSteep)
)
check("level 15 (super gate) within 100k XP", ProgressMath.xpForLevel(cfg, 15) < 100000, true)
check("level 20 (hyper gate) within 250k XP", ProgressMath.xpForLevel(cfg, 20) < 250000, true)
local grows = true
for l = 1, cfg.MaxLevel - 2 do
	if ProgressMath.stepXp(cfg, l + 1) <= ProgressMath.stepXp(cfg, l) then
		grows = false
	end
end
check("each level costs more than the last", grows, true)
-- Car tier gates (Config.Progress.CarLevelGates, rarity order from Config.MysteryBox.Ranks)
local ranks = {}
for _, rank in Config.MysteryBox.Ranks do
	table.insert(ranks, rank.Id)
end
local gates = cfg.CarLevelGates
check("common (starting) cars are open", ProgressMath.carLevelNeed(gates, ranks, "Common"), nil)
check("uncommon needs level 5", ProgressMath.carLevelNeed(gates, ranks, "Uncommon"), 5)
check("rare needs level 10", ProgressMath.carLevelNeed(gates, ranks, "Rare"), 10)
check("epic needs level 15", ProgressMath.carLevelNeed(gates, ranks, "Epic"), 15)
check("legendary needs level 20", ProgressMath.carLevelNeed(gates, ranks, "Legendary"), 20)
check("mythic follows legendary", ProgressMath.carLevelNeed(gates, ranks, "Mythic"), 20)
check("calamity follows legendary", ProgressMath.carLevelNeed(gates, ranks, "Calamity"), 20)
check("unknown rarity is open", ProgressMath.carLevelNeed(gates, ranks, "Nope"), nil)
check("legacy alias is the hyper gate", cfg.EliteDriveLevel, gates.Legendary)

-- Daily missions
local a = ProgressMath.missionsForDay(cfg, 20400, 123456)
local b = ProgressMath.missionsForDay(cfg, 20400, 123456)
check("missions per day", #a, cfg.MissionsPerDay)
local same = true
for i = 1, #a do
	if a[i].Id ~= b[i].Id or a[i].Goal ~= b[i].Goal then
		same = false
	end
end
check("same day + player -> same missions", same, true)
local ids = {}
local unique = true
for _, mission in a do
	if ids[mission.Id] then
		unique = false
	end
	ids[mission.Id] = true
	local goalText = string.gsub(tostring(mission.Goal):reverse(), "(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	check(`{mission.Id} text has its goal`, string.find(mission.Text, goalText, 1, true) ~= nil, true)
	check(`{mission.Id} pays cash`, mission.Cash > 0, true)
end
check("no duplicate missions in a day", unique, true)
local different = false
for day = 20401, 20410 do
	local other = ProgressMath.missionsForDay(cfg, day, 123456)
	if other[1].Id ~= a[1].Id or other[2].Id ~= a[2].Id then
		different = true
	end
end
check("missions change between days", different, true)

-- Advancing missions
local mission: ProgressMath.Mission = {
	Id = "NearMiss",
	Stat = "NearMiss",
	Goal = 3,
	Text = "",
	Cash = 100,
	Xp = 10,
	Progress = 0,
	Done = false,
}
check("other stat ignored", ProgressMath.advance(mission, "Drift", 5), false)
check("not done yet", ProgressMath.advance(mission, "NearMiss", 2), false)
check("done on the goal", ProgressMath.advance(mission, "NearMiss", 2), true)
check("progress capped", mission.Progress, 3)
check("done only once", ProgressMath.advance(mission, "NearMiss", 1), false)
local speed: ProgressMath.Mission = {
	Id = "TopSpeed",
	Stat = "TopSpeed",
	Goal = 150,
	Text = "",
	Cash = 100,
	Xp = 10,
	Progress = 0,
	Done = false,
}
ProgressMath.advance(speed, "TopSpeed", 120)
ProgressMath.advance(speed, "TopSpeed", 90)
check("max stat keeps the best", speed.Progress, 120)
check("max stat completes", ProgressMath.advance(speed, "TopSpeed", 151), true)
-- Longest chase is a "best" stat: a 30 s milestone after a 90 s chase doesn't add up.
check("ChaseTime is a max stat", ProgressMath.isMaxStat("ChaseTime"), true)
local survive: ProgressMath.Mission = {
	Id = "Survive",
	Stat = "ChaseTime",
	Goal = 120,
	Text = "",
	Cash = 100,
	Xp = 10,
	Progress = 0,
	Done = false,
}
ProgressMath.advance(survive, "ChaseTime", 90)
ProgressMath.advance(survive, "ChaseTime", 30)
check("chase time keeps the best", survive.Progress, 90)
check("chase time completes", ProgressMath.advance(survive, "ChaseTime", 120), true)

-- Achievements
local lifetime, unlocked = {}, {}
local fresh = ProgressMath.unlocks(cfg, lifetime, unlocked, "Escapes", 1)
check("first escape unlocks", #fresh >= 1 and fresh[1].Id == "FirstEscape", true)
check("no repeat unlock", #ProgressMath.unlocks(cfg, lifetime, unlocked, "Escapes", 1), 0)
check("lifetime adds up", lifetime.Escapes, 2)
ProgressMath.unlocks(cfg, lifetime, unlocked, "EscapeStars", 5)
ProgressMath.unlocks(cfg, lifetime, unlocked, "EscapeStars", 3)
check("max lifetime keeps best", lifetime.EscapeStars, 5)
check("five-star unlocked", unlocked.FiveStar, true)
check("army escape still locked", unlocked.ArmyEscape, nil)

check("day number", ProgressMath.dayNumber(86400 * 3 + 5), 3)

print(`{passes} passed, {failures} failed`)
if failures > 0 then
	error("ProgressMath tests failed")
end
