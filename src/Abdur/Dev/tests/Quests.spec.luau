-- Lune tests for the Quest Board (Shared/Quests). Run from the repo root:
--   lune run src/Abdur/Dev/tests/Quests.spec.luau
-- Payout maths, board seeding on the real map, state rules, hand-over and teleport rules.

local Config = require("../../Shared/Quests/QuestConfig")
local Scenarios = require("../../Shared/Quests/Scenarios")
local M = require("../../Shared/Quests/QuestMath")
local Jobs = require("../../Shared/Jobs")
local MapPlan = require("../../Shared/MapPlan")
local MapRoute = require("../../Shared/MapRoute")

local failures, checks = 0, 0
local function check(ok: boolean, msg: string)
	checks += 1
	if not ok then
		failures += 1
		if failures <= 30 then
			print("FAIL " .. msg)
		end
	end
end
local Pay = Config.Pay

local function result(over: any): any
	local r = {
		bags = 3,
		bagsTotal = 3,
		late = false,
		timeLeft = 0,
		unspotted = false,
		neverWanted = false,
		nearMisses = 0,
		damage = 0,
		streak = 0,
	}
	for k, v in over do
		(r :: any)[k] = v
	end
	return r
end

-- Payout: rows add up, every bonus helps, partial / late / damage shares.
local base = 3000
check(M.payout(Pay, base, 0, result({})) == base, "plain delivery pays the base")
check(M.payout(Pay, base, 0, result({ bags = 1 })) == 1000, "1 of 3 bags is a third")
check(M.payout(Pay, base, 0, result({ late = true, timeLeft = 1, nearMisses = 50 })) == 750, "late pays 25% flat")
check(M.payout(Pay, base, 0, result({ timeLeft = 1 })) == 3750, "full time bonus is 25%")
check(M.payout(Pay, base, 0, result({ unspotted = true })) == 3300, "clean bonus is 10%")
check(M.payout(Pay, base, 0.2, result({ neverWanted = true })) == 3600, "stealth bonus is 20%")
check(M.payout(Pay, base, 0, result({ neverWanted = true })) == base, "no stealth bonus without the scenario")
check(M.payout(Pay, base, 0, result({ nearMisses = 9999 })) == 3600, "near-miss bonus is capped")
check(M.payout(Pay, base, 0, result({ damage = 5 })) == 2400, "damage penalty is capped")
for _, over in
	{
		{ timeLeft = 0.37, nearMisses = 7, damage = 0.21, streak = 4, unspotted = true },
		{ bags = 2, timeLeft = 0.9, streak = 9 },
		{ late = true, bags = 1 },
	}
do
	local total, rows = M.payout(Pay, 2870, 0.2, result(over))
	local sum = 0
	for _, row in rows do
		sum += row.amount
	end
	check(sum == total, `rows add up to {sum}, total {total}`)
end

-- Streak steps: the 3rd, 5th and 10th in a row.
for streak, want in { [0] = 0, [2] = 0, [3] = 0.1, [4] = 0.1, [5] = 0.25, [9] = 0.25, [10] = 0.5, [40] = 0.5 } do
	check(M.streakBonus(Pay, streak) == want, `streak {streak} bonus`)
end
check(M.payout(Pay, base, 0, result({ streak = 2 })) == 3300, "the third in a row pays +10%")

-- Tuning (Abdur 2026-12-23, lowered): a typical run is worth about 8 min of grinding at tier 1, 6 at 4-5.
local function minutes(tier: number, risk: number, length: number): number
	local b = M.base(Pay, tier, risk, length, 1)
	local total = M.payout(Pay, b, 0, result({ timeLeft = 0.5, unspotted = true, nearMisses = 8, damage = 0.15 }))
	return total / Pay.GrindPerMinute[tier]
end
for _, case in { { 1, 3, 7, 9 }, { 4, 3, 5, 7 }, { 5, 3, 5, 7 } } do
	local m = minutes(case[1], case[2], 6000)
	check(m >= case[3] and m <= case[4], string.format("tier %d risk %d = %.1f min", case[1], case[2], m))
end
for tier = 2, 5 do
	check(M.base(Pay, tier, 3, 6000, 1) > M.base(Pay, tier - 1, 3, 6000, 1), "higher tiers pay more")
end
check(M.base(Pay, 99, 9, 1e9, 1) < 20000, "nothing runs away at the top")
-- Per minute, against normal driving: worth doing, never the only thing worth doing. Times are
-- estimates of a very good run: `length` is by road, plus the drive to the pickup, faster cars,
-- and 45 s of stops and losing the cops.
for _, scenario in Scenarios.List do
	for _, risk in scenario.risks do
		for tier = 1, 5 do
			for _, length in { 3000, 6000, 9000, 12000 } do
				local spent = ((2600 + length) / (80 + 15 * tier) + 45) / 60
				local rate = minutes(tier, risk, length) * scenario.pay / spent
				local label =
					string.format("%s tier %d risk %d %d studs = %.1fx", scenario.id, tier, risk, length, rate)
				check(rate > 1.6 and rate < 5, label)
			end
		end
	end
end

-- States.
check(M.canMove("Accepted", "Pickup") and M.canMove("Pickup", "Accepted"), "loading can be cancelled")
check(not M.canMove("Accepted", "Clean") and not M.canMove("Accepted", "Done"), "no skipping the pickup")
check(not M.canMove("Chase", "Dropoff") and not M.canMove("Chase", "Done"), "no drop-off in a chase")
check(M.canMove("Chase", "Failed") and not M.canMove("Done", "Failed") and not M.canMove("Failed", "Done"), "ends stay")
check(M.dropOpen("Clean", 0, false), "clean opens the drop-off")
check(not M.dropOpen("Clean", 1, false) and not M.dropOpen("Clean", 0, true), "wanted or watched locks it")
check(not M.dropOpen("Chase", 0, false) and not M.dropOpen("Accepted", 0, false), "only when clean")
check(M.handedOver(Config.Dropoff, 14, 0), "rolling in slowly hands over")
check(not M.handedOver(Config.Dropoff, 90, 2.9) and M.handedOver(Config.Dropoff, 90, 3), "fast entry must stop 3 s")

-- Teleports.
check(M.jumpDebt(Config.Time, 367 * 0.2, 0.2) == 0, "top speed is no teleport")
check(M.jumpDebt(Config.Time, 367 * 0.6, 0.6) == 0, "nor is a late sample")
check(M.jumpDebt(Config.Time, 5000, 0.2) > 13, "5000 studs in a tick is")

-- Boards on the real map.
local plan = MapPlan.Get()
local graph = MapRoute.Build(plan.roads, plan.junctions)
local function route(fx: number, fa: number, tx: number, ta: number)
	return MapRoute.Find(graph, fx, fa, tx, ta)
end
local function boardAt(x: number, a: number, level: number, seed: number)
	return M.board(Config, Scenarios, Jobs, plan, route, x, a, level, seed, {})
end
local starts = {}
for i = 1, 12 do
	local b = plan.blocks[1 + (i * 97) % #plan.blocks]
	table.insert(starts, { (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2 })
end
table.insert(starts, { 0, 0 })
table.insert(starts, { -9000, 60000 }) -- far outside every street
for i, s in starts do
	local cards = boardAt(s[1], s[2], 1, 1000 + i)
	check(#cards == Config.Board.Cards, `board {i} has {#cards} cards`)
	local again = boardAt(s[1], s[2], 1, 1000 + i)
	local seen = {}
	for k, card in cards do
		check(again[k].id == card.id and again[k].length == card.length and again[k].risk == card.risk, "seeded")
		if card.locked then
			check(not card.pickup and not card.drop, "locked cards go nowhere")
			continue
		end
		check(not seen[card.scenario], `board {i} repeats {card.scenario}`)
		seen[card.scenario] = true
		local scenario = Scenarios.Get(card.scenario) :: any
		check(card.bags >= 2 and card.bags <= 4, "2-4 bags")
		check(table.find(scenario.risks, card.risk) ~= nil, "a risk of its scenario")
		check(card.level == Config.Board.RiskLevel[card.risk], "level by risk")
		check(card.length > Config.Route.DropMin * 0.8, `short run {card.length}`)
		check(card.time > card.length / 100, "time to drive it")
		local p, d = card.pickup :: any, card.drop :: any
		check(p.area ~= d.area, "two districts")
		check(math.abs(p.dir[1] * p.side[1] + p.dir[2] * p.side[2]) < 1e-6, "parked along the kerb")
	end
	check(cards[1].level <= 1, `board {i}: a new player can take the first card`)
end
check(boardAt(0, 0, 1, 5)[1].id ~= boardAt(0, 0, 1, 6)[1].id, "a new seed is a new board")

if failures > 0 then
	print(`{failures} of {checks} checks failed`)
	require("@lune/process").exit(1)
end
print(`Quests: all {checks} checks passed`)
