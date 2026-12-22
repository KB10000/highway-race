--!strict
-- Quest Board rules as pure maths (no Roblox services), so the lune spec runs them:
-- src/Abdur/Dev/tests/Quests.spec.luau. Callers pass QuestConfig, Scenarios and Shared/Jobs in.
-- Plan space is Shared/MapPlan's (x, a): world X = x, world Z = -a.

local QuestMath = {}

export type Phase = "Accepted" | "Pickup" | "Chase" | "Clean" | "Dropoff" | "Done" | "Failed"
export type Spot = { x: number, a: number, dir: { number }, side: { number }, area: string }
export type Card = {
	id: string,
	kind: string, -- "Cash" | "Wildcard" | "Race" | "Delivery"
	locked: string?, -- why it can't be taken yet
	title: string,
	giver: number, -- index into QuestConfig.Givers
	scenario: string,
	risk: number,
	bags: number,
	length: number, -- pickup -> drop-off by road, studs
	time: number, -- seconds from the pickup
	level: number,
	pickup: Spot?,
	drop: Spot?,
}
export type Result = {
	bags: number,
	bagsTotal: number,
	late: boolean,
	timeLeft: number, -- 0..1 of the bonus window
	unspotted: boolean, -- never wanted again after getting clean
	neverWanted: boolean,
	nearMisses: number,
	damage: number, -- 0..1 taken since the pickup
	streak: number, -- missions in a row BEFORE this one
}
export type Row = { label: string, amount: number }

-- What may follow what. Anything unfinished can also fail.
local NEXT: { [string]: { [string]: boolean } } = {
	Accepted = { Pickup = true },
	Pickup = { Accepted = true, Chase = true, Clean = true },
	Chase = { Clean = true },
	Clean = { Chase = true, Dropoff = true },
	Dropoff = { Clean = true, Chase = true, Done = true },
}

function QuestMath.canMove(from: string, to: string): boolean
	local row = NEXT[from]
	return row ~= nil and (to == "Failed" or row[to] == true)
end

-- The one rule for handing over: clean, and no cop watching.
function QuestMath.dropOpen(phase: string, stars: number, copWatching: boolean): boolean
	return (phase == "Clean" or phase == "Dropoff") and stars == 0 and not copWatching
end

-- Handing over: rolling in slowly counts at once, a fast entry has to stop for a while.
-- `stopped` = seconds stopped in the zone so far.
function QuestMath.handedOver(drop: any, entryMph: number, stopped: number): boolean
	return entryMph < drop.SlowMph or stopped >= drop.StopSeconds
end

function QuestMath.streakBonus(pay: any, streak: number): number
	local best = 0
	for _, step in pay.Streak do
		if streak >= step.at then
			best = math.max(best, step.bonus)
		end
	end
	return best
end

local function round(pay: any, amount: number): number
	return math.floor(amount / pay.RoundTo + 0.5) * pay.RoundTo
end

function QuestMath.base(pay: any, tier: number, risk: number, length: number, factor: number): number
	local t = math.clamp(math.floor(tier), 1, #pay.GrindPerMinute)
	local target = pay.GrindPerMinute[t] * pay.GrindMinutes[t]
	local dist = math.clamp(pay.DistBase + length / pay.DistScale, pay.DistMin, pay.DistMax)
	return round(pay, target * pay.BaseShare * pay.Risk[math.clamp(risk, 1, #pay.Risk)] * dist * factor)
end

-- The whole payout with its breakdown. `base` = QuestMath.base for a full load.
function QuestMath.payout(pay: any, base: number, stealth: number, r: Result): (number, { Row })
	local rows: { Row } = {}
	local share = math.clamp(r.bags / math.max(r.bagsTotal, 1), 0, 1)
	local loaded = round(pay, base * share)
	table.insert(rows, { label = `{r.bags} of {r.bagsTotal} bags`, amount = loaded })
	if r.late then
		local kept = round(pay, loaded * pay.LateShare)
		table.insert(rows, { label = "Called off: 25% kept", amount = kept - loaded })
		return kept, rows
	end
	local total = loaded
	local function add(label: string, amount: number)
		local rounded = round(pay, amount)
		if rounded ~= 0 then
			table.insert(rows, { label = label, amount = rounded })
			total += rounded
		end
	end
	add("Time bonus", loaded * pay.TimeBonus * math.clamp(r.timeLeft, 0, 1))
	if r.neverWanted and stealth > 0 then
		add("Stealth: never wanted", loaded * stealth)
	end
	if r.unspotted then
		add("Clean: never spotted", loaded * pay.CleanBonus)
	end
	add(`{r.nearMisses} near misses`, loaded * math.min(r.nearMisses * pay.NearMissEach, pay.NearMissMax))
	add("Car damage", -loaded * pay.DamagePenalty * math.clamp(r.damage, 0, 1))
	local streak = QuestMath.streakBonus(pay, r.streak + 1)
	if streak > 0 then
		add(`Streak x{r.streak + 1}`, total * streak)
	end
	return math.max(total, 0), rows
end

-- Lowest / highest full-load payout for a card (without the streak).
function QuestMath.range(pay: any, base: number, stealth: number): (number, number)
	local low = QuestMath.payout(pay, base, stealth, {
		bags = 1,
		bagsTotal = 1,
		late = false,
		timeLeft = 0,
		unspotted = false,
		neverWanted = false,
		nearMisses = 0,
		damage = 1,
		streak = 0,
	})
	local high = QuestMath.payout(pay, base, stealth, {
		bags = 1,
		bagsTotal = 1,
		late = false,
		timeLeft = 1,
		unspotted = true,
		neverWanted = stealth > 0,
		nearMisses = if stealth > 0 then 0 else 999,
		damage = 0,
		streak = 0,
	})
	return low, high
end

function QuestMath.timeLimit(time: any, length: number): number
	return math.floor(time.Base + length / time.AvgSpeed + 0.5)
end

-- Seconds a move of `studs` since the last sample has to be waited out for (0 = a real drive).
function QuestMath.jumpDebt(time: any, studs: number, dt: number): number
	if studs <= time.MaxSpeed * dt * 1.5 + time.JumpSlack then
		return 0
	end
	return studs / time.MaxSpeed
end

-- The spot's unit vector from the street toward its block, from the block's centre.
local function sideOf(spot: any, b: any): { number }
	local cx, ca = (b.x0 + b.x1) / 2 - spot.x, (b.a0 + b.a1) / 2 - spot.a
	local nx, na = -spot.dir[2], spot.dir[1]
	if nx * cx + na * ca < 0 then
		nx, na = -nx, -na
	end
	return { nx, na }
end

local function dist(ax: number, aa: number, bx: number, ba: number): number
	return math.sqrt((ax - bx) ^ 2 + (aa - ba) ^ 2)
end

-- One kerb spot beside a random block `min`..`max` studs from (x, a), or nil.
local function kerbSpot(
	jobs: any,
	plan: any,
	route: any,
	x: number,
	a: number,
	min: number,
	max: number,
	roll: () -> number,
	avoid: { { number } },
	notArea: string?
): Spot?
	local list = {}
	for _, b in plan.blocks do
		local d = dist(x, a, (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2)
		if d >= min and d <= max then
			table.insert(list, b)
		end
	end
	for _ = 1, math.min(#list * 2, 24) do
		local b = list[1 + math.floor(roll() * #list)]
		local spot = jobs.VanSpot(plan, b, roll)
		if spot and spot.area ~= notArea then
			local clear = true
			for _, p in avoid do
				if dist(spot.x, spot.a, p[1], p[2]) < route.AvoidRadius then
					clear = false
					break
				end
			end
			if clear then
				local side = sideOf(spot, b)
				-- Jobs puts vans in the lane; missions park against the kerb.
				local shift = route.CurbLateral - jobs.Config.CurbLane
				return {
					x = spot.x + side[1] * shift,
					a = spot.a + side[2] * shift,
					dir = spot.dir,
					side = side,
					area = spot.area,
				}
			end
		end
	end
	return nil
end

-- A board of five cards for a player at (x, a). Same seed and place = same board.
function QuestMath.board(
	config: any,
	scenarios: any,
	jobs: any,
	plan: any,
	findRoute: (number, number, number, number) -> { length: number }?,
	x: number,
	a: number,
	level: number,
	seed: number,
	avoid: { { number } }
): { Card }
	local roll = jobs.Rng(seed)
	local route = config.Route
	-- Out in the country: work from the nearest block instead.
	local near, nearD = nil, math.huge
	for _, b in plan.blocks do
		local d = dist(x, a, (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2)
		if d < nearD then
			near, nearD = b, d
		end
	end
	if near and nearD > route.PickupMax then
		x, a = (near.x0 + near.x1) / 2, (near.a0 + near.a1) / 2
	end
	local cards: { Card } = {}
	local order = table.clone(scenarios.List)
	for i = #order, 2, -1 do
		local j = 1 + math.floor(roll() * i)
		order[i], order[j] = order[j], order[i]
	end
	local titleAt = math.floor(roll() * #config.Titles)
	for i, kind in { "Cash", "Cash", "Wildcard" } do
		local s = order[1 + (i - 1) % #order]
		local pickup: Spot?, drop: Spot?, length = nil, nil, 0
		for try = 0, 11 do
			local wide = 1 + math.floor(try / 3) * 0.8
			local p = kerbSpot(jobs, plan, route, x, a, route.PickupMin, route.PickupMax * wide, roll, avoid, nil)
			local d = p
				and kerbSpot(jobs, plan, route, p.x, p.a, route.DropMin, route.DropMax * wide, roll, avoid, p.area)
			local r = p and d and findRoute(p.x, p.a, d.x, d.a)
			if p and d and r then
				pickup, drop, length = p, d, r.length
				break
			end
		end
		if not pickup or not drop then
			continue
		end
		-- The first card is always one the player is allowed to take.
		local risks = {}
		for _, risk in s.risks do
			if i > 1 or config.Board.RiskLevel[risk] <= level then
				table.insert(risks, risk)
			end
		end
		local risk = if #risks > 0 then risks[1 + math.floor(roll() * #risks)] else s.risks[1]
		table.insert(cards, {
			id = `{seed}-{i}`,
			kind = kind,
			title = config.Titles[1 + (titleAt + i) % #config.Titles],
			giver = 1 + math.floor(roll() * #config.Givers),
			scenario = s.id,
			risk = risk,
			bags = s.bags[1] + math.floor(roll() * (s.bags[2] - s.bags[1] + 1)),
			length = length,
			time = QuestMath.timeLimit(config.Time, length),
			level = config.Board.RiskLevel[risk],
			pickup = pickup,
			drop = drop,
		})
	end
	for i, kind in { "Race", "Delivery" } do
		table.insert(cards, {
			id = `{seed}-locked{i}`,
			kind = kind,
			locked = "COMING SOON",
			title = if kind == "Race" then "Street Race" else "Special Delivery",
			giver = 1,
			scenario = "",
			risk = 0,
			bags = 0,
			length = 0,
			time = 0,
			level = 1,
		})
	end
	return cards
end

return QuestMath
