--!nocheck
-- Economy + progression simulation (Lune). Run from the repo root:
--   lune run src/Abdur/Dev/EconomySim.luau            (before / after tables + targets)
--   lune run src/Abdur/Dev/EconomySim.luau -- quick   (fewer hours and seeds, a few seconds)
--
-- Plays three kinds of player (casual / good / expert) second by second through the REAL
-- rules (ScoreMath, PoliceMath, ProgressMath, BoxMath) with the numbers in Shared/Config,
-- and reports cash and XP per hour, where they come from, and how long the milestones
-- take. "BEFORE" re-runs the same players with the numbers from before the
-- 2026-11-17 balance pass (applyBefore below), so every change can be compared.
--
-- The driving itself (how many near misses a minute, how often a player gets busted...)
-- is an ESTIMATE in PROFILES below: no telemetry yet. When play-tests give real rates,
-- change PROFILES and re-run; the conclusions follow the rules, not the guesses.
--
-- It exits with an error when a hard rule of the economy is broken (see "Hard rules").

local process = require("@lune/process")

local Config = require("../Shared/Config")
local ScoreMath = require("../Shared/ScoreMath")
local PoliceMath = require("../Shared/PoliceMath")
local ProgressMath = require("../Shared/ProgressMath")
local BoxMath = require("../Shared/BoxMath")
local ChaseRewards = require("../Shared/ChaseRewards")

local quick = false
for _, arg in process.args do
	if arg == "quick" then
		quick = true
	end
end

local HOURS = if quick then 60 else 240 -- play hours per career
local SEEDS = if quick then 2 else 5 -- careers per profile (results are averaged)

-- Car prices before the 2026-11-17 pass raised tiers 3-5 (for the BEFORE table).
local CARS_BEFORE = {
	{ 1, 12900 },
	{ 1, 8600 },
	{ 1, 11500 },
	{ 1, 12100 },
	{ 2, 18000 },
	{ 2, 22000 },
	{ 2, 16000 },
	{ 2, 24000 },
	{ 3, 32000 },
	{ 3, 45000 },
	{ 3, 40000 },
	{ 3, 42000 },
	{ 3, 38000 },
	{ 4, 110000 },
	{ 4, 105000 },
	{ 4, 100000 },
	{ 4, 130000 },
	{ 5, 300000 },
	{ 5, 320000 },
	{ 5, 450000 },
	{ 5, 750000 },
	{ 5, 1000000 },
}

-- Nafis's numbers (read-only mirrors of src/Nafis: CarConfig + DailyReward), as they are in
-- his files today. Update this when his prices change.
local NAFIS = {
	Now = {
		StartingCash = 15000,
		-- { tier, price } for every car in CarConfig.Vehicles
		Cars = {
			{ 1, 12900 },
			{ 1, 8600 },
			{ 1, 11500 },
			{ 1, 12100 },
			{ 2, 18000 },
			{ 2, 22000 },
			{ 2, 16000 },
			{ 2, 24000 },
			{ 3, 42000 },
			{ 3, 58000 },
			{ 3, 52000 },
			{ 3, 55000 },
			{ 3, 50000 },
			{ 4, 155000 },
			{ 4, 145000 },
			{ 4, 140000 },
			{ 4, 180000 },
			{ 5, 450000 },
			{ 5, 480000 },
			{ 5, 650000 },
			{ 5, 1000000 },
			{ 5, 1400000 },
		},
		UpgradeLevelPrices = { 1500, 3500, 7500, 15000, 30000 }, -- x the car's tier
		DailyBase = 250,
		DailyMaxStreak = 7,
	},
}

local NAFIS_BEFORE = table.clone(NAFIS.Now)
NAFIS_BEFORE.Cars = CARS_BEFORE

-- How each kind of player drives (estimates, per minute of driving unless noted).
-- Stars-indexed tables are { 1 star, ..., 7 stars }.
local PROFILES = {
	{
		Name = "Casual",
		HoursPerDay = 0.5,
		Driving = 0.65, -- share of the session spent driving (the rest: garage, menus, afk)
		Mph = 95,
		TopMph = 150,
		NearMisses = 5,
		Close = 0.12, -- share of near misses that are a Close Call
		Oncoming = 0.02,
		LaneSplit = 0.02,
		Slingshot = 0.03,
		Crashes = 1.6, -- combo-breaking crashes
		CrashesPerStar = 0.25, -- extra per star (rammed by cops)
		DriftPoints = 60,
		Smashes = 0.5,
		Jumps = 0.05,
		Pedestrians = 0.05,
		Demolitions = 0.02,
		Takedowns = { 0, 0.05, 0.08, 0.1, 0.12, 0.12, 0.12 }, -- police wrecked
		Busts = { 0.3, 0.4, 0.55, 0.8, 1.0, 1.3, 1.6 }, -- busts per minute
		CashOutAfter = 40, -- seconds into a chase before trying to get away
		EvadeBase = 40, -- extra seconds (on top of the rule's escape time) it takes to lose them
		EvadePerStar = 14,
	},
	{
		Name = "Good",
		HoursPerDay = 1,
		Driving = 0.75,
		Mph = 125,
		TopMph = 185,
		NearMisses = 11,
		Close = 0.28,
		Oncoming = 0.05,
		LaneSplit = 0.08,
		Slingshot = 0.1,
		Crashes = 0.7,
		CrashesPerStar = 0.12,
		DriftPoints = 350,
		Smashes = 1,
		Jumps = 0.15,
		Pedestrians = 0.08,
		Demolitions = 0.15,
		Takedowns = { 0, 0.2, 0.35, 0.45, 0.5, 0.5, 0.5 },
		Busts = { 0.05, 0.08, 0.13, 0.2, 0.28, 0.4, 0.55 },
		CashOutAfter = 150,
		EvadeBase = 18,
		EvadePerStar = 8,
	},
	{
		Name = "Expert",
		HoursPerDay = 2,
		Driving = 0.85,
		Mph = 155,
		TopMph = 215,
		NearMisses = 20,
		Close = 0.45,
		Oncoming = 0.1,
		LaneSplit = 0.18,
		Slingshot = 0.2,
		Crashes = 0.3,
		CrashesPerStar = 0.06,
		DriftPoints = 900,
		Smashes = 1.5,
		Jumps = 0.3,
		Pedestrians = 0.1,
		Demolitions = 0.5,
		Takedowns = { 0, 0.5, 0.8, 1.0, 1.1, 1.1, 1.1 },
		Busts = { 0.01, 0.02, 0.04, 0.06, 0.09, 0.13, 0.18 },
		CashOutAfter = 430, -- holds on for the 7:00 survival bonus
		EvadeBase = 8,
		EvadePerStar = 5,
	},
}

-- The numbers before the 2026-11-17 balance pass (only the ones the pass changed), so the
-- BEFORE table shows what each change did. Keep in step with the comments in Shared/Config.
local function applyBefore(config)
	config.Police.SurvivalCashPerStarSecond = 3
	-- Escape pay before the 2026-11-24 chase rewards: 100 cash and 60 XP per star.
	for stars = 1, #config.ChaseRewards.EscapeCash do
		config.ChaseRewards.EscapeCash[stars] = stars * 100
		config.ChaseRewards.EscapeXp[stars] = stars * 60
	end
	config.MysteryBox.DuplicateRefund = 0.4
	config.MysteryBox.Boxes[2].Odds =
		{ Common = 0, Uncommon = 45, Rare = 32, Epic = 15, Legendary = 6, Mythic = 1.8, Calamity = 0.2 }
	local crates = config.PaintCrates.Boxes
	crates[2].Odds = { Common = 0, Uncommon = 40, Rare = 34, Epic = 17, Legendary = 6.5, Mythic = 2.2, Calamity = 0.3 }
	crates[3].Price = 350000
	crates[3].Odds = { Common = 0, Uncommon = 0, Rare = 40, Epic = 35, Legendary = 16, Mythic = 7, Calamity = 2 }
	crates[4].Odds = { Common = 0, Uncommon = 0, Rare = 42, Epic = 32, Legendary = 18, Mythic = 6.5, Calamity = 1.5 }
end

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- Small deterministic generator, so two runs print the same tables.
local function newRandom(seed: number)
	local state = (seed * 2654435761) % 4294967296
	return function(): number
		state = (state * 1664525 + 1013904223) % 4294967296
		return state / 4294967296
	end
end

local AGENCIES = { "County", "Sheriff", "State", "Swat", "Army" }

-- One player's career: HOURS of play from a fresh account. Returns totals and milestones.
local function career(config, nafis, profile, seed: number)
	local scoring, progress, police = config.Scoring, config.Progress, config.Police
	local rand = newRandom(seed)
	local function chance(perMinute: number): boolean
		return rand() < perMinute / 60
	end

	local cash = { Banked = 0, Escape = 0, Survival = 0, LevelUp = 0, Missions = 0, Achievements = 0, Daily = 0 }
	local xpFrom = { Stunts = 0, Banked = 0, Escape = 0, Survival = 0, Missions = 0 }
	local xp, earned = 0, 0
	local clock = 0 -- play seconds
	local milestones: { [string]: number } = {}
	local earnedAt: { { number } } = {} -- { hours, cash earned so far } each minute for 3 h, then hourly
	local chases, escapes, busts, lostScore, bankedScore, chaseSeconds = 0, 0, 0, 0, 0, 0
	local starsSeen = table.create(police.MaxStars, 0)

	-- Cheapest car of each tier (the cheapest way up the ladder).
	local cheapest = {}
	for _, car in nafis.Cars do
		cheapest[car[1]] = math.min(cheapest[car[1]] or math.huge, car[2])
	end
	local ladder, ladderSum = {}, 0
	for tier = 2, 5 do
		ladderSum += cheapest[tier]
		ladder[tier] = ladderSum
	end

	local lifetime, unlocked = {}, {}
	local missions = {}
	local carTier = 1

	local function pay(source: string, amount: number)
		cash[source] += amount
		earned += amount
	end

	local function gainXp(source: string, amount: number)
		if amount <= 0 then
			return
		end
		local before = ProgressMath.levelForXp(progress, xp)
		xp += math.floor(amount + 0.5)
		xpFrom[source] += amount
		local after = ProgressMath.levelForXp(progress, xp)
		for level = before + 1, after do
			pay("LevelUp", level * progress.LevelUpCashPerLevel)
			if level == progress.CarLevelGates.Rare then
				milestones.Level10 = clock
			end
			if level == 25 then
				milestones.Level25 = clock
			end
			if level == progress.MaxLevel then
				milestones.MaxLevel = clock
			end
		end
	end

	local function record(stat: string, amount: number)
		for _, mission in missions do
			if ProgressMath.advance(mission, stat, amount) then
				pay("Missions", mission.Cash)
				gainXp("Missions", mission.Xp)
			end
		end
		for _, achievement in ProgressMath.unlocks(progress, lifetime, unlocked, stat, amount) do
			pay("Achievements", achievement.Cash)
		end
	end

	local function stunt(amount: number)
		gainXp("Stunts", amount)
	end

	local day = -1
	local secondsPerDay = profile.HoursPerDay * 3600
	local horizon = HOURS * 3600
	local run = ScoreMath.newRun()
	local heat, stars = 0, 0
	local chaseStart, survived, wantOut = 0, 0, false
	local resting = 0 -- seconds of downtime left (respawn after a bust, a breather after an escape)
	local miles = 0

	local function bonus(points: number): number
		local heated = ScoreMath.applyHeat(scoring, points, stars)
		ScoreMath.addBonus(scoring, run, clock, heated)
		return heated
	end

	local function endChase()
		record("ChaseTime", clock - chaseStart)
		chaseSeconds += clock - chaseStart
		heat, stars, wantOut = 0, 0, false
	end

	while clock < horizon do
		clock += 1
		-- A new day: daily reward (streak kept, they play every day) and new missions.
		local today = math.floor(clock / secondsPerDay)
		if today ~= day then
			day = today
			pay("Daily", nafis.DailyBase * math.min(day + 1, nafis.DailyMaxStreak))
			missions = ProgressMath.missionsForDay(progress, 20000 + day, 1234567 + seed)
		end
		if clock % 60 == 0 and (clock <= 3 * 3600 or clock % 3600 == 0) then
			table.insert(earnedAt, { clock / 3600, earned })
		end
		-- Moving up the car ladder (CarTier achievements, "starter car" missions).
		while carTier < 5 and earned >= ladder[carTier + 1] do
			carTier += 1
			record("CarTier", carTier)
		end

		if rand() > profile.Driving then
			continue -- in the garage / a menu: nothing happens this second
		end
		if resting > 0 then
			resting -= 1
			continue
		end

		local evading = wantOut and stars > 0
		local pace = if evading then 0.5 else 1 -- breaking the line of sight scores less
		miles += profile.Mph / 3600
		if miles >= 1 then
			miles -= 1
			record("Miles", 1)
		end
		if rand() < 1 / 600 then
			record("TopSpeed", profile.TopMph)
		end
		if profile.Mph > police.SpeedingMph then
			heat += police.HeatPerSecondSpeeding
		end

		if ScoreMath.comboExpired(run, clock) then
			local _, count = ScoreMath.cashInCombo(scoring, run)
			record("ComboSize", count)
			if stars == 0 then -- paid at once without police (Server/Scoring)
				local got, banked = ScoreMath.bank(scoring, run)
				pay("Banked", got)
				bankedScore += banked
				record("CashBanked", got)
				gainXp("Banked", banked * progress.XpPerBankedScore)
			end
		end

		if chance(profile.NearMisses * pace) then
			local mph = profile.Mph * (0.85 + rand() * 0.3)
			local distance = if rand() < profile.Close then 2 else 6
			local flags = { laneSplit = rand() < profile.LaneSplit, oncoming = rand() < profile.Oncoming }
			local points = ScoreMath.nearMissPoints(scoring, mph, distance, flags)
			if points > 0 then
				if rand() < profile.Slingshot then
					points = math.floor(points * scoring.SlingshotMultiplier)
				end
				points = ScoreMath.applyHeat(scoring, points, stars)
				ScoreMath.addNearMiss(scoring, run, clock, points, 1, clock)
				heat += points * police.HeatPerNearMissPoint
				stunt(progress.XpPerNearMiss)
				record("NearMiss", 1)
				if carTier <= 2 then
					record("StarterNearMiss", 1)
				end
			end
		end
		if chance(profile.DriftPoints * pace / 400) then -- a typical drift is ~400 points
			local points = bonus(250 + math.floor(rand() * 300))
			stunt(points * progress.XpPerDriftPoint)
			record("DriftPoints", points)
		end
		if chance(profile.Smashes) then
			bonus(scoring.SmashPoints)
			stunt(progress.XpPerSmash)
			record("Smashes", 1)
		end
		if chance(profile.Jumps) then
			local air = 0.8 + rand() * 1.4
			bonus(math.floor(scoring.AirPointsPerSecond * air ^ 1.5))
			stunt(air * progress.XpPerAirSecond)
			record("Jumps", 1)
			record("BestAir", air)
		end
		if chance(profile.Pedestrians) then
			bonus(scoring.PedestrianPoints)
			heat += police.HeatPerPedestrian
		end
		if chance(profile.Demolitions) then
			bonus(scoring.DemolitionPoints)
		end
		if chance(profile.Crashes + profile.CrashesPerStar * stars) then
			ScoreMath.crash(run)
			heat += police.HeatPerCrash.TrafficCar
		end

		-- Police.
		local newStars = PoliceMath.starsForHeat(police, heat)
		if newStars > stars then
			if stars == 0 then
				chases += 1
				chaseStart, survived = clock, 0
			end
			stars = newStars
			record("ReachStars", stars)
		end
		if stars == 0 then
			continue
		end
		starsSeen[stars] += 1

		if chance(profile.Takedowns[stars]) then
			local weights = police.AgencyByStar[stars]
			local pick, kind = rand() * (weights[1] + weights[2] + weights[3] + weights[4] + weights[5]), "County"
			for index, weight in weights do
				if pick < weight then
					kind = AGENCIES[index]
					break
				end
				pick -= weight
			end
			local chain = if rand() < 0.15 then 2 else 1
			local points = scoring.TakedownPoints[kind] * scoring.MultiTakedownMultipliers[chain]
			ScoreMath.addBonus(scoring, run, clock, math.floor(points / 10 + 0.5) * 10)
			stunt(progress.XpPerTakedown)
			record("Takedowns", 1)
			record("TakedownChain", chain)
		end

		local seconds = clock - chaseStart
		local mark = PoliceMath.survivalMilestone(police.SurvivalMilestones, survived, seconds)
		survived = seconds
		if mark then
			bonus(mark * police.SurvivalPointsPerSecond)
			if stars >= police.SurvivalCashFromStars then
				pay("Survival", math.floor(mark * stars * police.SurvivalCashPerStarSecond))
				gainXp("Survival", mark * stars * progress.XpPerSurvivalStarSecond)
			end
		end

		if chance(profile.Busts[stars]) then
			busts += 1
			lostScore += ScoreMath.loseRun(run)
			endChase()
			resting = 25
			continue
		end
		if not wantOut and seconds >= profile.CashOutAfter then
			wantOut = true
		end
		if wantOut then
			local needed = PoliceMath.escapeTime(police, stars) + profile.EvadeBase + profile.EvadePerStar * stars
			if rand() < 1 / needed then
				local got, banked, _, count =
					ScoreMath.bank(scoring, run, ChaseRewards.escapeCash(config.ChaseRewards, stars))
				local bonusCash = ChaseRewards.escapeCash(config.ChaseRewards, stars)
				pay("Banked", got - bonusCash)
				pay("Escape", bonusCash)
				bankedScore += banked
				escapes += 1
				record("ComboSize", count)
				record("CashBanked", got)
				record("Escapes", 1)
				record("EscapeStars", stars)
				gainXp("Banked", banked * progress.XpPerBankedScore)
				gainXp("Escape", ChaseRewards.escapeXp(config.ChaseRewards, stars))
				endChase()
				resting = 15
			end
		end
	end

	-- Play hours until `amount` cash has been earned in total (extrapolated past the end).
	local function hoursToEarn(amount: number): number
		for _, point in earnedAt do
			if point[2] >= amount then
				return point[1]
			end
		end
		local tailFrom = earnedAt[math.max(1, #earnedAt - math.floor(HOURS / 2))]
		local last = earnedAt[#earnedAt]
		local rate = (last[2] - tailFrom[2]) / math.max(last[1] - tailFrom[1], 1)
		return last[1] + (amount - last[2]) / rate
	end

	local tail = earnedAt[#earnedAt - math.floor(HOURS / 2)] -- the hour HOURS / 2
	return {
		cash = cash,
		xpFrom = xpFrom,
		xp = xp,
		earned = earned,
		-- steady rate: the second half of the career (one-time achievements mostly behind)
		lateCashPerHour = (earned - tail[2]) / (HOURS - tail[1]),
		level = ProgressMath.levelForXp(progress, xp),
		milestones = milestones,
		hoursToEarn = hoursToEarn,
		chases = chases,
		escapes = escapes,
		busts = busts,
		lostScore = lostScore,
		bankedScore = bankedScore,
		chaseSeconds = chaseSeconds,
		starsSeen = starsSeen,
	}
end

-- Boxes ----------------------------------------------------------------------------------

local function tierRarityCars(config, nafis)
	local cars, prices = {}, {}
	for index, car in nafis.Cars do
		local id = `Car{string.format("%02d", index)}`
		table.insert(cars, { Id = id, Rarity = config.MysteryBox.TierRarity[car[1]] })
		prices[id] = car[2]
	end
	return cars, prices
end

-- Opens `box` over and over from an empty garage until `stopRank` (or better) comes up.
-- Returns average spins, cash paid, and cash paid minus duplicate refunds.
local function boxRun(config, nafis, boxId: string, stopRank: string, trials: number)
	local boxConfig = config.MysteryBox
	local box = BoxMath.findBox(boxConfig, boxId)
	local cars, prices = tierRarityCars(config, nafis)
	local stopIndex = BoxMath.rankIndex(boxConfig, stopRank)
	local rand = newRandom(77)
	local spinsTotal, paidTotal, netTotal, worst = 0, 0, 0, 0
	for _ = 1, trials do
		local pity, owned, spins, refunds = {}, {}, 0, 0
		while true do
			spins += 1
			local rank = BoxMath.rollRank(boxConfig, box, rand(), pity)
			local id = BoxMath.pickCar(boxConfig, cars, rank, rand())
			if owned[id] then
				refunds += BoxMath.duplicateRefund(boxConfig, prices[id])
			else
				owned[id] = true
			end
			pity = BoxMath.nextPity(boxConfig, pity, rank)
			if BoxMath.rankIndex(boxConfig, rank) >= stopIndex then
				break
			end
		end
		spinsTotal += spins
		paidTotal += spins * box.Price
		netTotal += spins * box.Price - refunds
		worst = math.max(worst, spins)
	end
	return spinsTotal / trials, paidTotal / trials, netTotal / trials, worst
end

-- What one spin pays back when every car is already owned (must stay under the price,
-- or opening boxes prints money), and the shop value of an average spin.
local function boxValue(config, nafis, box)
	local boxConfig = config.MysteryBox
	local byRank, countByRank = {}, {}
	for _, car in nafis.Cars do
		local rank = boxConfig.TierRarity[car[1]]
		byRank[rank] = (byRank[rank] or 0) + car[2]
		countByRank[rank] = (countByRank[rank] or 0) + 1
	end
	local value, fallback = 0, 0
	for _, rank in boxConfig.Ranks do
		if byRank[rank.Id] then
			fallback = byRank[rank.Id] / countByRank[rank.Id]
		end
		value += (box.Odds[rank.Id] or 0) / 100 * fallback
	end
	return value, value * boxConfig.DuplicateRefund
end

local function shareFrom(boxConfig, box, rankId: string): number
	local from, total = BoxMath.rankIndex(boxConfig, rankId), 0
	for index, rank in boxConfig.Ranks do
		if index >= from then
			total += box.Odds[rank.Id] or 0
		end
	end
	return total / 100
end

-- Expected spins until `rankId`+ with the pity rule for it (if any).
local function expectedSpins(boxConfig, box, rankId: string): number
	local p = shareFrom(boxConfig, box, rankId)
	local cap = math.huge
	for _, rule in boxConfig.Pity do
		if BoxMath.rankIndex(boxConfig, rule.Rank) >= BoxMath.rankIndex(boxConfig, rankId) then
			cap = math.min(cap, rule.Spins)
		end
	end
	if p <= 0 then
		return cap
	end
	if cap == math.huge then
		return 1 / p
	end
	return (1 - (1 - p) ^ cap) / p
end

-- Reporting ------------------------------------------------------------------------------

local function money(n: number): string
	if n >= 1e6 then
		return string.format("$%.2fM", n / 1e6)
	elseif n >= 10000 then
		return string.format("$%.0fk", n / 1000)
	end
	return string.format("$%d", math.floor(n + 0.5))
end

local function hours(h: number?): string
	if not h then
		return "never"
	elseif h < 1 then
		return string.format("%d min", math.floor(h * 60 + 0.5))
	elseif h < 100 then
		return string.format("%.1f h", h)
	end
	return string.format("%.0f h", h)
end

local function pad(text: string, width: number): string
	return text .. string.rep(" ", math.max(width - #text, 1))
end

local function row(cells: { string }, widths: { number })
	local out = ""
	for index, cell in cells do
		out ..= pad(cell, widths[index] or 12)
	end
	print(out)
end

type Summary = { [string]: any }

local function summarise(config, nafis, profile): Summary
	local runs = {}
	for seed = 1, SEEDS do
		table.insert(runs, career(config, nafis, profile, seed))
	end
	local function mean(get: (any) -> number?): number?
		local total, count = 0, 0
		for _, result in runs do
			local value = get(result)
			if value then
				total += value
				count += 1
			end
		end
		return if count > 0 then total / count else nil
	end
	local summary: Summary = { profile = profile.Name, hoursPerDay = profile.HoursPerDay }
	summary.cashPerHour = mean(function(r)
		return r.earned / HOURS
	end)
	summary.lateCashPerHour = mean(function(r)
		return r.lateCashPerHour
	end)
	summary.xpPerHour = mean(function(r)
		return r.xp / HOURS
	end)
	summary.level = mean(function(r)
		return r.level
	end)
	summary.cash, summary.xpFrom = {}, {}
	for source in runs[1].cash do
		summary.cash[source] = mean(function(r)
			return r.cash[source] / HOURS
		end)
	end
	for source in runs[1].xpFrom do
		summary.xpFrom[source] = mean(function(r)
			return r.xpFrom[source] / HOURS
		end)
	end
	for _, name in { "Level10", "Level25", "MaxLevel" } do
		local h = mean(function(r)
			return if r.milestones[name] then r.milestones[name] / 3600 else nil
		end)
		summary[name] = h
	end
	summary.hoursToEarn = function(amount: number): number
		return mean(function(r)
			return r.hoursToEarn(amount)
		end) :: number
	end
	summary.escapeShare = mean(function(r)
		return r.escapes / math.max(r.chases, 1)
	end)
	summary.chasesPerHour = mean(function(r)
		return r.chases / HOURS
	end)
	summary.chaseLength = mean(function(r)
		return r.chaseSeconds / math.max(r.chases, 1)
	end)
	summary.scorePerEscape = mean(function(r)
		return r.bankedScore / math.max(r.escapes, 1)
	end)
	summary.highStarShare = mean(function(r)
		local high, all = 0, 0
		for star, secondsAt in r.starsSeen do
			all += secondsAt
			if star >= 6 then
				high += secondsAt
			end
		end
		return high / math.max(all, 1)
	end)
	return summary
end

local function topBoost(config): number
	local price = 0
	for _, colour in config.BoostColors do
		price = math.max(price, colour.Price or 0) -- only the shop ones have a price
	end
	return price
end

local function report(title: string, config, nafis): { Summary }
	print("")
	print(`==== {title} ====`)
	local summaries = {}
	for _, profile in PROFILES do
		table.insert(summaries, summarise(config, nafis, profile))
	end
	local widths = { 34, 14, 14, 14 }
	local function line(label: string, get: (Summary) -> string)
		row({ label, get(summaries[1]), get(summaries[2]), get(summaries[3]) }, widths)
	end
	row({ "", "Casual", "Good", "Expert" }, widths)
	line("play per day", function(s)
		return hours(s.hoursPerDay)
	end)
	line("chases / h, avg length", function(s)
		return string.format("%.0f, %.0f s", s.chasesPerHour, s.chaseLength)
	end)
	line("chases escaped", function(s)
		return string.format("%.0f%%", s.escapeShare * 100)
	end)
	line("chase time at 6-7 stars", function(s)
		return string.format("%.0f%%", s.highStarShare * 100)
	end)
	line("score banked per escape", function(s)
		return string.format("%.0fk", s.scorePerEscape / 1000)
	end)
	line("CASH / h (whole career)", function(s)
		return money(s.cashPerHour)
	end)
	line("CASH / h (steady, late)", function(s)
		return money(s.lateCashPerHour)
	end)
	for _, source in { "Banked", "Escape", "Survival", "LevelUp", "Missions", "Achievements", "Daily" } do
		line(`  from {source}`, function(s)
			return money(s.cash[source])
		end)
	end
	line("XP / h", function(s)
		return string.format("%.0f", s.xpPerHour)
	end)
	for _, source in { "Stunts", "Banked", "Escape", "Survival", "Missions" } do
		line(`  from {source}`, function(s)
			return string.format("%.0f", s.xpFrom[source])
		end)
	end
	line(`level after {HOURS} h`, function(s)
		return string.format("%.0f", s.level)
	end)

	print("")
	print("Milestones (play time from a fresh account)")
	local cheapest = {}
	for _, car in nafis.Cars do
		cheapest[car[1]] = math.min(cheapest[car[1]] or math.huge, car[2])
	end
	local leftover = nafis.StartingCash - 11275 -- after an average starter car
	local upgrade = nafis.UpgradeLevelPrices[1]
	local function toBuy(price: number): (Summary) -> string
		return function(s)
			local need = price - leftover
			return if need <= 0 then "at once" else hours(s.hoursToEarn(need))
		end
	end
	line(`first tuning upgrade ({money(upgrade)})`, toBuy(upgrade))
	line(`all 4 level-1 upgrades ({money(upgrade * 4)})`, toBuy(upgrade * 4))
	line(`first Entry car ({money(cheapest[2])})`, toBuy(cheapest[2]))
	line(`first Rare car ({money(cheapest[3])})`, toBuy(cheapest[3]))
	line(`first Epic car ({money(cheapest[4])})`, toBuy(cheapest[4]))
	line(`level {config.Progress.CarLevelGates.Rare} (may drive Rare, mid cars)`, function(s)
		return hours(s.Level10)
	end)
	line("level 25", function(s)
		return hours(s.Level25)
	end)
	line(`level {config.Progress.MaxLevel} (max)`, function(s)
		return hours(s.MaxLevel)
	end)
	line(`first Legendary, bought ({money(cheapest[5])})`, toBuy(cheapest[5]))
	local boxConfig = config.MysteryBox
	for _, box in boxConfig.Boxes do
		local spins, paid, net = boxRun(config, nafis, box.Id, "Legendary", 4000)
		line(`first Legendary, {box.Name} (~{math.floor(spins + 0.5)} spins, {money(paid)})`, function(s)
			return hours(s.hoursToEarn(net))
		end)
	end
	line(`top nitro colour ({money(topBoost(config))})`, toBuy(topBoost(config)))
	for _, crate in config.PaintCrates.Boxes do
		if crate.Id == "VaultCrate" then
			line(`one Royal Vault open ({money(crate.Price)})`, toBuy(crate.Price))
		end
	end
	line(`Calamity car, bought ({money(boxConfig.CalamityPrice)})`, toBuy(boxConfig.CalamityPrice))
	local hasCalamityPity = false
	for _, rule in boxConfig.Pity do
		if rule.Rank == "Calamity" then
			hasCalamityPity = true
		end
	end
	for _, box in boxConfig.Boxes do
		local spins = expectedSpins(boxConfig, box, "Calamity")
		local _, refund = boxValue(config, nafis, box)
		local net = spins * (box.Price - refund) -- by then nearly every spin is a duplicate
		local label = if hasCalamityPity then "Calamity, pity incl." else "Calamity, no pity"
		line(`{label}, {box.Name} (~{math.floor(spins + 0.5)} spins)`, function(s)
			return hours(s.hoursToEarn(net))
		end)
	end
	local crates = config.PaintCrates
	for _, crate in crates.Boxes do
		local spins = expectedSpins(crates, crate, "Calamity")
		local net = spins * crate.Price * (1 - crates.DuplicateRefund * 0.8)
		line(`Calamity paint, {crate.Name} (~{math.floor(spins + 0.5)} spins)`, function(s)
			return hours(s.hoursToEarn(net))
		end)
	end

	print("")
	print("Boxes: price, shop value of an average spin, refund when all owned, cost per Legendary+ / Calamity")
	for _, box in boxConfig.Boxes do
		local value, refund = boxValue(config, nafis, box)
		print(
			`  {pad(box.Name, 14)} {pad(money(box.Price), 8)} value {pad(money(value), 8)} all-dupes {pad(
				money(refund),
				8
			)}`
				.. ` Legendary+ {pad(money(expectedSpins(boxConfig, box, "Legendary") * box.Price), 8)}`
				.. ` Calamity {money(expectedSpins(boxConfig, box, "Calamity") * box.Price)}`
		)
	end
	for _, crate in crates.Boxes do
		print(
			`  {pad(crate.Name, 14)} {pad(money(crate.Price), 8)}`
				.. ` Legendary+ {pad(money(expectedSpins(crates, crate, "Legendary") * crate.Price), 8)}`
				.. ` Mythic+ {pad(money(expectedSpins(crates, crate, "Mythic") * crate.Price), 8)}`
				.. ` Calamity {money(expectedSpins(crates, crate, "Calamity") * crate.Price)}`
		)
	end
	return summaries
end

-- Run --------------------------------------------------------------------------------------

local before = deepCopy(Config)
applyBefore(before)
before.PaintCrates.Ranks = before.MysteryBox.Ranks
local old = report("BEFORE (Config and car prices until the 2026-11-17 pass)", before, NAFIS_BEFORE)
local now = report("AFTER (Shared/Config today)", Config, NAFIS.Now)

-- Targets (soft: printed, not enforced). Times are play time from a fresh account that
-- bought an average starter car with the starting cash.
print("")
print("==== Targets (before -> after) ====")
local cheapestTier = {}
for _, car in NAFIS.Now.Cars do
	cheapestTier[car[1]] = math.min(cheapestTier[car[1]] or math.huge, car[2])
end
local starterLeft = NAFIS.Now.StartingCash - 11275
local vaultPrice = 0
for _, crate in Config.PaintCrates.Boxes do
	if crate.Id == "VaultCrate" then
		vaultPrice = crate.Price
	end
end
local function hoursFor(price: number): (Summary) -> number
	return function(s)
		return s.hoursToEarn(math.max(price - starterLeft, 1))
	end
end
-- Survival milestones are the one payout that grows by just staying alive at high stars;
-- they must not carry the economy. (Banked score is many actions: the game itself.)
local function survivalShare(s: Summary): number
	return s.cash.Survival / s.cashPerHour * 100
end
local function target(name: string, low: number, high: number, get: (Summary) -> number, index: number, unit: string)
	local a, b = get(old[index]), get(now[index])
	local mark = if b >= low and b <= high then "ok  " else "MISS"
	print(
		`  {pad(name, 40)} {pad(`{low}-{high} {unit}`, 12)} {pad(string.format("%.2f", a), 8)} -> {mark} {string.format(
			"%.2f",
			b
		)}`
	)
end
target("Casual: better (Entry) car", 0, 1, hoursFor(cheapestTier[2]), 1, "h")
target("Good: better (Entry) car", 0.15, 0.5, hoursFor(cheapestTier[2]), 2, "h")
target("Good: first Legendary car", 4, 12, hoursFor(cheapestTier[5]), 2, "h")
target("Good: one Royal Vault open", 10, 25, hoursFor(vaultPrice), 2, "h")
target("Expert: one Royal Vault open", 3, 8, hoursFor(vaultPrice), 3, "h")
target("Good: cash from survival milestones", 0, 40, survivalShare, 2, "%")
target("Expert: cash from survival milestones", 0, 40, survivalShare, 3, "%")

-- Hard rules: break one and this script fails.
print("")
print("==== Hard rules ====")
local broken = 0
local function rule(name: string, ok: boolean)
	print(`  {if ok then "ok  " else "FAIL"} {name}`)
	if not ok then
		broken += 1
	end
end
rule("the starting cash buys a car at once", NAFIS.Now.StartingCash >= cheapestTier[1])
for _, box in Config.MysteryBox.Boxes do
	local _, refund = boxValue(Config, NAFIS.Now, box)
	rule(`{box.Name}: duplicates refund less than 60% of the price`, refund < box.Price * 0.6)
end
do
	local boxConfig = Config.MysteryBox
	local street, midnight = boxConfig.Boxes[1], boxConfig.Boxes[2]
	rule(
		"Midnight Box is the cheaper way to a Legendary+ than the Street Box",
		expectedSpins(boxConfig, midnight, "Legendary") * midnight.Price
			< expectedSpins(boxConfig, street, "Legendary") * street.Price
	)
	rule(
		"Midnight Box is the cheaper way to a Calamity than the Street Box",
		expectedSpins(boxConfig, midnight, "Calamity") * midnight.Price
			< expectedSpins(boxConfig, street, "Calamity") * street.Price
	)
	rule(
		"buying a Calamity car outright costs less than the average box route",
		boxConfig.CalamityPrice < expectedSpins(boxConfig, midnight, "Calamity") * midnight.Price
	)
	local crates = Config.PaintCrates
	for index = 2, #crates.Boxes do
		local cheap, dear = crates.Boxes[index - 1], crates.Boxes[index]
		-- The Royal Vault drops only its own exclusive paints, so it is not on this ladder.
		if dear.Id == "VaultCrate" then
			continue
		end
		rule(
			`{dear.Name} is the cheaper way to a Mythic+ paint than the {cheap.Name}`,
			expectedSpins(crates, dear, "Mythic") * dear.Price < expectedSpins(crates, cheap, "Mythic") * cheap.Price
		)
	end
	rule("paint duplicates refund less than half a crate", crates.DuplicateRefund < 0.5)
	local last = 0
	local rising = true
	for _, colour in Config.BoostColors do
		if colour.Price then -- shop variants only
			rising = rising and colour.Price >= last
			last = colour.Price
		end
	end
	rule("shop nitro variants get dearer with rank", rising)
	rule(
		"the level gate for Legendary cars comes before an expert can afford one",
		(now[3].Level10 or math.huge) < now[3].hoursToEarn(300000)
	)
end
if broken > 0 then
	error(`{broken} economy rule(s) broken`)
end
