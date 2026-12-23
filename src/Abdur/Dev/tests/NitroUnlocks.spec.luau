-- Lune tests for the nitro variants (Config.BoostColors) and Shared/NitroUnlocks. Run from
-- the repo root:
--   lune run src/Abdur/Dev/tests/NitroUnlocks.spec.luau

local Config = require("../../Shared/Config")
local NitroUnlocks = require("../../Shared/NitroUnlocks")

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

local ranks = {}
for index, rank in Config.MysteryBox.Ranks do
	ranks[rank.Id] = index
end
local tierOf = {} -- rank -> nitro tier
for tier, info in Config.NitroTiers do
	for _, rank in info.Ranks do
		check(`{rank} is in one tier`, tierOf[rank], nil)
		tierOf[rank] = tier
	end
end

-- Every variant: unique id, a real rank and tier, colours, a rank price, and a way to get it.
local seen = {}
local perRank = {}
local crateRanks = {}
for _, variant in Config.BoostColors do
	check(`{variant.Id} id is unique`, seen[variant.Id], nil)
	seen[variant.Id] = true
	check(`{variant.Id} rank is real`, ranks[variant.Rank] ~= nil, true)
	check(`{variant.Id} tier follows its rank`, variant.Tier, tierOf[variant.Rank])
	check(
		`{variant.Id} price follows its rank`,
		variant.Price,
		if variant.Id == "Stock" then 0 else Config.NitroPrices[variant.Rank]
	)
	check(`{variant.Id} says what it looks like`, typeof(variant.Look) == "string" and #variant.Look > 0, true)
	check(`{variant.Id} has core + edge`, #variant.Core == 3 and #variant.Edge == 3, true)
	check(`{variant.Id} is obtainable`, NitroUnlocks.obtainable(variant), true)
	check(`{variant.Id} has a how-to line`, #NitroUnlocks.howToGet(variant) > 0 or variant.Price ~= nil, true)
	perRank[variant.Rank] = (perRank[variant.Rank] or 0) + 1
	if variant.Crate then
		crateRanks[variant.Rank] = true
	end
end
check("Stock exists and is free", seen.Stock and Config.BoostColors[1].Price == 0, true)
for rankId in ranks do
	check(`at least one {rankId} variant`, (perRank[rankId] or 0) > 0, true)
end

-- Prices rise with every rank, so a higher tier always costs more.
for index = 2, #Config.MysteryBox.Ranks do
	local low, high = Config.MysteryBox.Ranks[index - 1].Id, Config.MysteryBox.Ranks[index].Id
	check(`{high} costs more than {low}`, Config.NitroPrices[high] > Config.NitroPrices[low], true)
	check(`{high} is not in a lower tier than {low}`, tierOf[high] >= tierOf[low], true)
end

-- Looks taken out of the game: gone from the list, and each has a replacement at least as good.
for id, rule in Config.NitroRetired do
	check(`{id} is out of the list`, seen[id], nil)
	check(`{id} has a real replacement`, seen[rule.To], true)
	check(`{id} has a refund`, (Config.NitroRefunds[rule.Rank] or 0) > 0, true)
	for _, variant in Config.BoostColors do
		if variant.Id == rule.To then
			check(`{id} is not swapped down`, ranks[variant.Rank] >= ranks[rule.Rank], true)
		end
	end
end
do
	local function migrate(owned, equipped)
		return NitroUnlocks.migrate(owned, equipped, Config.NitroRetired, Config.NitroRefunds)
	end
	local owned: { [string]: boolean } = { Stock = true, Lime = true, Nebula = true }
	local equipped, cash, swapped = migrate(owned, "Nebula")
	check("equipped old look becomes its replacement", equipped, "Galaxy")
	check("a plain swap pays nothing", cash, 0)
	check("Lime became Toxic", owned.Toxic == true and owned.Lime == nil, true)
	check("both swaps are reported", swapped.Lime == "Toxic" and swapped.Nebula == "Galaxy", true)
	local again, more, none = migrate(owned, equipped)
	check("a second run changes nothing", again == "Galaxy" and more == 0 and next(none) == nil, true)
	-- Two old looks share AbsoluteZero, which this player has already: both are paid.
	local rich: { [string]: boolean } = { Stock = true, AbsoluteZero = true, Glacier = true, IcePhoenix = true }
	local _, paid = migrate(rich, "Stock")
	check("already owned: both refunds", paid, Config.NitroRefunds.Epic + Config.NitroRefunds.Legendary)
	check("an old look equipped but not owned falls back", (migrate({ Stock = true }, "Abyss")), "Stock")
	check("a current look stays equipped", (migrate({ Stock = true, Wraith = true }, "Wraith")), "Wraith")
end

-- The daily wheel's pool is tier 1 only.
for _, item in NitroUnlocks.cratePool(Config.BoostColors, 1) do
	check(`{item.Id} may be on the wheel`, tierOf[item.Rarity], 1)
end

-- Every rank a canister can roll has a variant of that rank in the pool.
for _, crate in Config.NitroCrates.Boxes do
	for rankId, weight in crate.Odds do
		if weight > 0 then
			check(`{crate.Id} can drop a {rankId}`, crateRanks[rankId] == true, true)
		end
	end
end

-- The Boost keys in Config.Police.EscapeUnlocks mirror the Escape fields.
for stars = 1, Config.Police.MaxStars do
	local mirror = Config.Police.EscapeUnlocks[stars]
	local exact = {}
	for _, variant in Config.BoostColors do
		if variant.Escape == stars then
			table.insert(exact, variant.Id)
		end
	end
	check(`escape {stars} variants`, #exact <= 1, true)
	check(`escape {stars} mirror`, mirror and mirror.Boost or nil, exact[1])
end

-- Level / escape unlocks are cumulative.
local sample = {
	{ Id = "A", Name = "A", Rank = "Common", Level = 5 },
	{ Id = "B", Name = "B", Rank = "Rare", Level = 10, Drop = true },
	{ Id = "C", Name = "C", Rank = "Epic", Escape = 4, Drop = true },
	{ Id = "D", Name = "D", Rank = "Mythic", Escape = 7, Drop = true },
}
check("level 4 unlocks none", #NitroUnlocks.forLevel(sample, 4), 0)
check("level 5 unlocks one", #NitroUnlocks.forLevel(sample, 5), 1)
check("level 30 unlocks both", #NitroUnlocks.forLevel(sample, 30), 2)
check("3 stars unlock none", #NitroUnlocks.forEscape(sample, 3), 0)
check("7 stars unlock both", #NitroUnlocks.forEscape(sample, 7), 2)

-- Drop chance: the highest entry at or below the stars.
local chances = { [4] = 0.1, [6] = 0.3 }
check("no drop at 3", NitroUnlocks.dropChance(chances, 3), 0)
check("drop at 5 uses 4", NitroUnlocks.dropChance(chances, 5), 0.1)
check("drop at 7 uses 6", NitroUnlocks.dropChance(chances, 7), 0.3)

-- Drop pick: only unowned Drop variants, by weight.
local weights = { Rare = 10, Epic = 10, Mythic = 0 }
check("first half picks B", NitroUnlocks.pickDrop(sample, {}, weights, 0.2), "B")
check("second half picks C", NitroUnlocks.pickDrop(sample, {}, weights, 0.8), "C")
check("owned are skipped", NitroUnlocks.pickDrop(sample, { B = true }, weights, 0.2), "C")
check("zero weight never drops", NitroUnlocks.pickDrop(sample, { B = true, C = true }, weights, 0.5), nil)
check(
	"real drop table has a pick",
	NitroUnlocks.pickDrop(Config.BoostColors, {}, Config.NitroDrops.Weights, 0.99) ~= nil,
	true
)

print(`NitroUnlocks: {passes} passed, {failures} failed`)
if failures > 0 then
	error(`{failures} test(s) failed`)
end
