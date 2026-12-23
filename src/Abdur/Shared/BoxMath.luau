--!strict
-- Pure mystery box rules (odds, pity, which car). No Roblox APIs and no requires, so Lune
-- tests can load it. The server rolls; the client only shows the odds and the reveal.

local BoxMath = {}

export type Rank = { Id: string, Name: string, Color: { number } }
export type Box = {
	Id: string,
	Name: string,
	Price: number,
	Odds: { [string]: number },
	Floor: string?, -- paid boxes: the lowest rank a key may give (Legendary unless set)
	Line: string?, -- paid boxes: what a key guarantees, in words
	Retired: boolean?, -- no longer sold: only shown to players who still hold a key
}
export type PityRule = { Rank: string, Spins: number, Box: string? } -- Box: only that box counts and pays it out
export type BoxConfig = {
	Ranks: { Rank },
	Boxes: { Box },
	Pity: { PityRule },
	DuplicateRefund: number,
	AnnounceFrom: string,
	CalamityPrice: number,
}
export type Car = { Id: string, Rarity: string }
-- Spins since the last result at or above each pity rank ({ [rankId] = spins }).
export type Pity = { [string]: number }

-- Position of a rank (1 = Common), or 0 if unknown.
function BoxMath.rankIndex(config: BoxConfig, rankId: string): number
	for index, rank in config.Ranks do
		if rank.Id == rankId then
			return index
		end
	end
	return 0
end

function BoxMath.findBox(config: BoxConfig, boxId: string): Box?
	for _, box in config.Boxes do
		if box.Id == boxId then
			return box
		end
	end
	return nil
end

-- Sum of the box's odds for ranks at or above `fromIndex`.
local function weightFrom(config: BoxConfig, box: Box, fromIndex: number): number
	local total = 0
	for index, rank in config.Ranks do
		if index >= fromIndex then
			total += box.Odds[rank.Id] or 0
		end
	end
	return total
end

-- The pity rule this spin triggers (the highest one due), or nil.
function BoxMath.pityDue(config: BoxConfig, pity: Pity, boxId: string?): PityRule?
	local due: PityRule? = nil
	for _, rule in config.Pity do
		if rule.Box and rule.Box ~= boxId then
			continue
		end
		if (pity[rule.Rank] or 0) >= rule.Spins - 1 then
			if not due or BoxMath.rankIndex(config, rule.Rank) > BoxMath.rankIndex(config, due.Rank) then
				due = rule
			end
		end
	end
	return due
end

-- Rolls a rank with `r` in [0, 1). A due pity rule limits the roll to that rank and above
-- (same relative odds). Returns the rank id and whether pity forced it.
function BoxMath.rollRank(config: BoxConfig, box: Box, r: number, pity: Pity?): (string, boolean)
	local due = if pity then BoxMath.pityDue(config, pity, box.Id) else nil
	local fromIndex = if due then BoxMath.rankIndex(config, due.Rank) else 1
	local total = weightFrom(config, box, fromIndex)
	if total <= 0 then
		return if due then due.Rank else config.Ranks[1].Id, due ~= nil
	end
	local pick = math.clamp(r, 0, 0.999999) * total
	local last = config.Ranks[fromIndex].Id
	for index, rank in config.Ranks do
		local weight = if index >= fromIndex then box.Odds[rank.Id] or 0 else 0
		if weight > 0 then
			last = rank.Id
			if pick < weight then
				return rank.Id, due ~= nil
			end
			pick -= weight
		end
	end
	return last, due ~= nil
end

-- Pity counters after a spin that gave `rankId` (new table).
function BoxMath.nextPity(config: BoxConfig, pity: Pity, rankId: string, boxId: string?): Pity
	local result: Pity = {}
	local got = BoxMath.rankIndex(config, rankId)
	for _, rule in config.Pity do
		if rule.Box and rule.Box ~= boxId then
			result[rule.Rank] = pity[rule.Rank] or 0 -- another box: this counter stands still
		elseif got >= BoxMath.rankIndex(config, rule.Rank) then
			result[rule.Rank] = 0
		else
			result[rule.Rank] = (pity[rule.Rank] or 0) + 1
		end
	end
	return result
end

-- Pity bar numbers for one rule: `count` spins done of `total` (the last one is the
-- guaranteed spin), `left` spins until it (counting that spin), `fill` 0..1 for the bar,
-- and `due` when the very next spin is guaranteed.
export type PityProgress = { count: number, total: number, left: number, fill: number, due: boolean }
function BoxMath.pityProgress(spins: number, done: number?): PityProgress
	local total = math.max(math.floor(spins), 1)
	local count = math.clamp(math.floor(done or 0), 0, total - 1)
	local left = total - count
	return { count = count, total = total, left = left, fill = count / total, due = left <= 1 }
end

-- A car of `rankId` chosen with `r` in [0, 1). If no car has that rank yet, the nearest
-- lower rank that has cars is used, then the nearest higher one. Returns the car id and
-- the rank it actually came from, or nil if there are no cars at all.
function BoxMath.pickCar(config: BoxConfig, cars: { Car }, rankId: string, r: number): (string?, string?)
	local wanted = BoxMath.rankIndex(config, rankId)
	local order: { number } = {}
	for index = wanted, 1, -1 do
		table.insert(order, index)
	end
	for index = wanted + 1, #config.Ranks do
		table.insert(order, index)
	end
	for _, index in order do
		local rank = config.Ranks[index]
		local pool: { Car } = {}
		for _, car in cars do
			if car.Rarity == rank.Id then
				table.insert(pool, car)
			end
		end
		if #pool > 0 then
			local pick = math.floor(math.clamp(r, 0, 0.999999) * #pool) + 1
			return pool[pick].Id, rank.Id
		end
	end
	return nil, nil
end

-- Odds for display: { { rank, percent text } } in rank order, ranks with 0% left out.
function BoxMath.oddsList(config: BoxConfig, box: Box): { { rank: Rank, text: string } }
	local total = weightFrom(config, box, 1)
	local list = {}
	for _, rank in config.Ranks do
		local weight = box.Odds[rank.Id] or 0
		if weight > 0 and total > 0 then
			local percent = weight / total * 100
			local text = string.format(if percent >= 1 then "%.1f%%" else "%.2f%%", percent)
			text = (string.gsub(text, "%.0%%$", "%%")) -- "55.0%" -> "55%"
			table.insert(list, { rank = rank, text = text })
		end
	end
	return list
end

-- Cash back for a duplicate car.
function BoxMath.duplicateRefund(config: BoxConfig, carPrice: number): number
	return math.floor(carPrice * config.DuplicateRefund + 0.5)
end

-- Whether a result is big enough to announce to the whole server.
function BoxMath.isAnnounced(config: BoxConfig, rankId: string): boolean
	return BoxMath.rankIndex(config, rankId) >= BoxMath.rankIndex(config, config.AnnounceFrom)
end

-- A single, exact ticket table for odds disclosure, paid rolls, and their reel.
-- One ticket is 0.000001%. Splitting cumulative endpoints resolves fractional
-- remainders deterministically. The displayed item percentages sum to 100%.
local TOTAL_TICKETS = 100000000

export type Entry = { id: string, rank: string, weight: number, percent: number, text: string }
export type Draw = { entries: { Entry }, odds: { { rank: string, text: string } }, forced: boolean }

local function percentText(tickets: number): string
	local s = string.format("%.6f", tickets / 1000000)
	return (s:gsub("0+$", ""):gsub("%.$", "")) .. "%"
end

function BoxMath.drawTable(
	config: BoxConfig,
	box: Box,
	pool: { Car },
	owned: { [string]: boolean },
	pity: Pity,
	paid: boolean,
	exoticRank: string?
): Draw
	local due = if paid then nil else BoxMath.pityDue(config, pity, box.Id)
	local from = if paid
		then BoxMath.rankIndex(config, box.Floor or "Legendary")
		elseif due then BoxMath.rankIndex(config, due.Rank)
		else 1
	local draw: Draw = { entries = {}, odds = {}, forced = due ~= nil }
	if from <= 0 then
		return draw
	end
	local byRank: { [number]: { string } } = {}
	local weights: { [number]: number } = {}
	local seen: { [string]: boolean } = {}
	for _, item in pool do
		local index = BoxMath.rankIndex(config, item.Rarity)
		if index < from or seen[item.Id] then
			continue
		end
		if (paid or item.Rarity == exoticRank) and owned[item.Id] then
			continue
		end
		if not byRank[index] then
			byRank[index] = {}
		end
		table.insert(byRank[index], item.Id)
		seen[item.Id] = true
	end
	local total = 0
	for index, rank in config.Ranks do
		local weight = box.Odds[rank.Id] or 0
		if index < from or weight <= 0 or weight ~= weight or weight == math.huge then
			continue
		end
		local target = index
		if not byRank[index] then
			-- Cash boxes retain the legacy nearest-rank rule, now represented in
			-- the advertised distribution. Premium boxes never use fallback ranks.
			if paid or rank.Id == exoticRank then
				continue
			end
			target = 0
			for j = index - 1, from, -1 do
				if byRank[j] and config.Ranks[j].Id ~= exoticRank then
					target = j
					break
				end
			end
			if target == 0 then
				for j = index + 1, #config.Ranks do
					if byRank[j] and config.Ranks[j].Id ~= exoticRank then
						target = j
						break
					end
				end
			end
			if target == 0 then
				continue
			end
		end
		weights[target] = (weights[target] or 0) + weight
		total += weight
	end
	if total <= 0 then
		return draw
	end
	local cumulative, tickets = 0, 0
	for index, rank in config.Ranks do
		local weight = weights[index]
		if not weight then
			continue
		end
		local group = byRank[index]
		local before = tickets
		cumulative += weight
		local last = math.round(TOTAL_TICKETS * cumulative / total)
		for j, id in group do
			local boundary = before + math.round((last - before) * j / #group)
			local amount = boundary - tickets
			tickets = boundary
			if amount > 0 then
				table.insert(
					draw.entries,
					{ id = id, rank = rank.Id, weight = amount, percent = amount / 1000000, text = percentText(amount) }
				)
			end
		end
		if last > before then
			table.insert(draw.odds, { rank = rank.Id, text = percentText(last - before) })
		end
	end
	assert(tickets == TOTAL_TICKETS)
	return draw
end

function BoxMath.choose(draw: Draw, r: number): Entry?
	local ticket = math.clamp(math.floor(r * TOTAL_TICKETS), 0, TOTAL_TICKETS - 1)
	for _, entry in draw.entries do
		if ticket < entry.weight then
			return entry
		end
		ticket -= entry.weight
	end
	return nil
end

function BoxMath.sample(draw: Draw, random: Random): Entry?
	-- Use the midpoint of each ticket to avoid any floating-point ambiguity.
	return BoxMath.choose(draw, (random:NextInteger(1, TOTAL_TICKETS) - 0.5) / TOTAL_TICKETS)
end

return BoxMath
