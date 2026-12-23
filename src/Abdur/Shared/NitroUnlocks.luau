--!strict
-- Nitro variant unlock rules (pure, Lune-tested): which variants a level or an escape
-- unlocks, the chase-drop pick, the canister pools and the "how to get it" text.
-- Config.BoostColors fields: Price, Crate, Level, Escape, Drop (see Config).

local NitroUnlocks = {}

export type Variant = {
	Id: string,
	Name: string,
	Rank: string,
	Price: number?,
	Crate: boolean?,
	Level: number?,
	Escape: number?,
	Drop: boolean?,
	Tier: number?,
}

export type Retired = { [string]: { To: string, Rank: string } }

-- True when the variant can be had at all (free, bought, rolled, earned or dropped).
function NitroUnlocks.obtainable(variant: Variant): boolean
	return variant.Price ~= nil
		or variant.Crate == true
		or variant.Level ~= nil
		or variant.Escape ~= nil
		or variant.Drop == true
end

-- Ids unlocked by reaching `level` (every variant whose Level is at or below it).
function NitroUnlocks.forLevel(variants: { Variant }, level: number): { string }
	local ids = {}
	for _, variant in variants do
		if variant.Level and level >= variant.Level then
			table.insert(ids, variant.Id)
		end
	end
	return ids
end

-- Ids unlocked by escaping at `stars` (every variant whose Escape is at or below it).
function NitroUnlocks.forEscape(variants: { Variant }, stars: number): { string }
	local ids = {}
	for _, variant in variants do
		if variant.Escape and stars >= variant.Escape then
			table.insert(ids, variant.Id)
		end
	end
	return ids
end

-- Drop chance for an escape at `stars`: the highest Chance entry at or below it (0 = none).
function NitroUnlocks.dropChance(chances: { [number]: number }, stars: number): number
	local best, bestAt = 0, -1
	for at, chance in chances do
		if stars >= at and at > bestAt then
			best, bestAt = chance, at
		end
	end
	return best
end

-- A Drop variant the player doesn't own yet, weighted by rank (r in [0, 1)). Nil when they
-- own them all.
function NitroUnlocks.pickDrop(
	variants: { Variant },
	owned: { [string]: boolean },
	weights: { [string]: number },
	r: number
): string?
	local pool: { Variant } = {}
	local total = 0
	for _, variant in variants do
		if variant.Drop and not owned[variant.Id] and (weights[variant.Rank] or 0) > 0 then
			table.insert(pool, variant)
			total += weights[variant.Rank]
		end
	end
	if total <= 0 then
		return nil
	end
	local at = r * total
	for _, variant in pool do
		at -= weights[variant.Rank]
		if at < 0 then
			return variant.Id
		end
	end
	return pool[#pool].Id
end

-- The canister pool: { Id, Rarity } of every Crate variant (Shared/BoxMath's car shape), or
-- only those up to `topTier` (the daily wheel gives tier 1).
function NitroUnlocks.cratePool(variants: { Variant }, topTier: number?): { { Id: string, Rarity: string } }
	local pool = {}
	for _, variant in variants do
		if variant.Crate and (variant.Tier or 1) <= (topTier or math.huge) then
			table.insert(pool, { Id = variant.Id, Rarity = variant.Rank })
		end
	end
	return pool
end

-- Swaps the looks that were taken out of the game for their replacement in a saved list, or
-- for cash when the player has the replacement already. Changes `owned` in place. Returns
-- the id to equip, the cash to pay and { old id = replacement id } (empty = nothing to do,
-- so running it twice pays once).
function NitroUnlocks.migrate(
	owned: { [string]: boolean },
	equipped: string,
	retired: Retired,
	refunds: { [string]: number }
): (string, number, { [string]: string })
	local cash = 0
	local swapped = {}
	local ids = {}
	for id in retired do
		table.insert(ids, id)
	end
	table.sort(ids) -- two old ones can share a replacement: always the same one swaps
	for _, id in ids do
		if owned[id] then
			local rule = retired[id]
			owned[id] = nil
			if owned[rule.To] then
				cash += refunds[rule.Rank] or 0
			else
				owned[rule.To] = true
			end
			swapped[id] = rule.To
		end
	end
	if retired[equipped] then
		local to = retired[equipped].To
		equipped = if owned[to] then to else "Stock"
	end
	return equipped, cash, swapped
end

-- Short lines saying how to get the variant, for the NITRO screen.
function NitroUnlocks.howToGet(variant: Variant): { string }
	local lines = {}
	if variant.Price == 0 then
		table.insert(lines, "Free")
	end
	if variant.Level then
		table.insert(lines, `Reach level {variant.Level}`)
	end
	if variant.Escape then
		table.insert(lines, `Escape at {variant.Escape}+ stars`)
	end
	if variant.Crate then
		table.insert(lines, "Nitro canisters")
	end
	if variant.Drop then
		table.insert(lines, "Rare drop: 4+ star escapes")
	end
	return lines
end

return NitroUnlocks
