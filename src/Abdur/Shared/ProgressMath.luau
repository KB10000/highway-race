--!strict
-- Pure progression rules (XP, levels, daily missions, achievements). No Roblox APIs and
-- no requires, so Lune tests can load it. Server/Progression wires it to the game.

local ProgressMath = {}

export type ProgressConfig = {
	LevelBaseXp: number,
	LevelGrowth: number,
	LevelSteepFrom: number?, -- optional: from this level on, the steeper growth applies
	LevelGrowthSteep: number?,
	CarLevelGates: { [string]: number }?, -- rarity -> player level that unlocks it and above
	MaxLevel: number,
	LevelUpCashPerLevel: number,
	MissionsPerDay: number,
	Missions: { MissionTemplate },
	Achievements: { Achievement },
}

-- What a mission or achievement counts. Progression feeds these from game events.
export type Stat =
	"NearMiss" -- near misses scored
	| "DriftPoints" -- points from finished drifts
	| "Takedowns" -- police cars wrecked
	| "Escapes" -- chases escaped (any stars)
	| "EscapeStars" -- best star level escaped from (a "max" stat)
	| "ReachStars" -- best star level reached (a "max" stat)
	| "TopSpeed" -- best speed in mph (a "max" stat)
	| "ComboSize" -- biggest combo (near misses in one combo; a "max" stat)
	| "CashBanked" -- cash banked from runs
	| "Smashes" -- street props smashed
	| "Jumps" -- big jumps landed
	| "BestAir" -- longest air time in seconds (a "max" stat)
	| "ChaseTime" -- longest police chase in seconds (a "max" stat)
	| "TakedownChain" -- most police cars wrecked in one multi-takedown chain (a "max" stat)
	| "CarTier" -- highest car tier driven (a "max" stat)

export type MissionTemplate = {
	Id: string,
	Stat: Stat,
	Goals: { number }, -- one is picked per day
	Text: string, -- "{goal}" is replaced: "Near-miss {goal} cars"
	Cash: number, -- reward at the first goal; scaled with the goal picked
	Xp: number,
}

export type Achievement = {
	Id: string,
	Stat: Stat,
	Goal: number,
	Name: string,
	Cash: number,
}

export type Mission = {
	Id: string,
	Stat: Stat,
	Goal: number,
	Text: string,
	Cash: number,
	Xp: number,
	Progress: number,
	Done: boolean,
}

-- Stats that keep the best value instead of adding up.
local MAX_STATS: { [string]: boolean } = {
	EscapeStars = true,
	ReachStars = true,
	TopSpeed = true,
	ComboSize = true,
	BestAir = true,
	ChaseTime = true,
	TakedownChain = true,
	CarTier = true,
}

function ProgressMath.isMaxStat(stat: string): boolean
	return MAX_STATS[stat] == true
end

-- XP to go from level `l` to `l + 1`. Gentle at first; from LevelSteepFrom on the steeper
-- exponent applies, so each next level costs more.
function ProgressMath.stepXp(config: ProgressConfig, l: number): number
	local growth = config.LevelGrowth
	if config.LevelSteepFrom and l >= config.LevelSteepFrom and config.LevelGrowthSteep then
		growth = config.LevelGrowthSteep
	end
	return math.floor(config.LevelBaseXp * l ^ growth)
end

-- Total XP needed to reach `level` (level 1 = 0 XP).
function ProgressMath.xpForLevel(config: ProgressConfig, level: number): number
	if level <= 1 then
		return 0
	end
	local total = 0
	for l = 1, level - 1 do
		total += ProgressMath.stepXp(config, l)
	end
	return total
end

-- Player level needed to drive a car of `rarity`: the highest gate whose rarity is at or
-- below it (ranks = rarity ids from lowest to highest). nil = open to everyone.
function ProgressMath.carLevelNeed(gates: { [string]: number }, ranks: { string }, rarity: string): number?
	local rankOf: { [string]: number } = {}
	for index, id in ranks do
		rankOf[id] = index
	end
	local rank = rankOf[rarity] or 0
	local need: number? = nil
	for gateRarity, level in gates do
		local gateRank = rankOf[gateRarity]
		if gateRank and rank >= gateRank and (need == nil or level > need) then
			need = level
		end
	end
	return need
end

-- Level for a total XP (capped at MaxLevel).
function ProgressMath.levelForXp(config: ProgressConfig, xp: number): number
	local level = 1
	while level < config.MaxLevel and xp >= ProgressMath.xpForLevel(config, level + 1) do
		level += 1
	end
	return level
end

-- (xp into the current level, xp the level needs); (0, 0) at MaxLevel.
function ProgressMath.levelProgress(config: ProgressConfig, xp: number): (number, number)
	local level = ProgressMath.levelForXp(config, xp)
	if level >= config.MaxLevel then
		return 0, 0
	end
	local base = ProgressMath.xpForLevel(config, level)
	return xp - base, ProgressMath.xpForLevel(config, level + 1) - base
end

-- 12000 -> "12,000" (mission texts).
local function withCommas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return if out:sub(1, 1) == "," then out:sub(2) else out
end

-- Small deterministic generator (LCG), so a day's missions are the same on every server.
local function nextRandom(seed: number): (number, number)
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed, seed / 2147483648
end

-- The day's missions for a player: MissionsPerDay different templates, each with a goal,
-- picked from (day, userId). Same inputs, same missions.
function ProgressMath.missionsForDay(config: ProgressConfig, day: number, userId: number): { Mission }
	local seed = (day * 7919 + userId % 100000 * 31) % 2147483648
	local pool = table.clone(config.Missions)
	local missions: { Mission } = {}
	for _ = 1, math.min(config.MissionsPerDay, #pool) do
		local roll
		seed, roll = nextRandom(seed)
		local index = math.floor(roll * #pool) + 1
		local template = table.remove(pool, index) :: MissionTemplate
		seed, roll = nextRandom(seed)
		local goalIndex = math.floor(roll * #template.Goals) + 1
		local goal = template.Goals[goalIndex]
		local scale = goal / template.Goals[1]
		table.insert(missions, {
			Id = template.Id,
			Stat = template.Stat,
			Goal = goal,
			Text = (string.gsub(template.Text, "{goal}", withCommas(goal))),
			Cash = math.floor(template.Cash * scale / 50 + 0.5) * 50,
			Xp = math.floor(template.Xp * scale),
			Progress = 0,
			Done = false,
		})
	end
	return missions
end

-- Applies `amount` of `stat` to a mission. Returns true the moment it becomes done.
function ProgressMath.advance(mission: Mission, stat: string, amount: number): boolean
	if mission.Done or mission.Stat ~= stat then
		return false
	end
	if ProgressMath.isMaxStat(stat) then
		mission.Progress = math.max(mission.Progress, amount)
	else
		mission.Progress += amount
	end
	if mission.Progress >= mission.Goal then
		mission.Progress = mission.Goal
		mission.Done = true
		return true
	end
	return false
end

-- Updates lifetime stats and returns the achievements newly unlocked by this event.
function ProgressMath.unlocks(
	config: ProgressConfig,
	lifetime: { [string]: number },
	unlocked: { [string]: boolean },
	stat: string,
	amount: number
): { Achievement }
	if ProgressMath.isMaxStat(stat) then
		lifetime[stat] = math.max(lifetime[stat] or 0, amount)
	else
		lifetime[stat] = (lifetime[stat] or 0) + amount
	end
	local fresh = {}
	for _, achievement in config.Achievements do
		if not unlocked[achievement.Id] and achievement.Stat == stat and lifetime[stat] >= achievement.Goal then
			unlocked[achievement.Id] = true
			table.insert(fresh, achievement)
		end
	end
	return fresh
end

-- UTC day number for a unix time (matches Nafis's DailyReward day).
function ProgressMath.dayNumber(unixTime: number): number
	return math.floor(unixTime / 86400)
end

return ProgressMath
