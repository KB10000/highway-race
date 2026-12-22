-- Lune tests for BoxMath. Run from the repo root:
--   lune run src/Abdur/Dev/tests/BoxMath.spec.luau

local Config = require("../../Shared/Config")
local BoxMath = require("../../Shared/BoxMath")

local cfg = Config.MysteryBox :: any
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

local standard = BoxMath.findBox(cfg, "Standard") :: any
local premium = BoxMath.findBox(cfg, "Premium") :: any
check("standard box exists", standard ~= nil, true)
check("premium box exists", premium ~= nil, true)
check("unknown box", BoxMath.findBox(cfg, "Nope"), nil)

-- Every box's odds add up to 100 and only use known ranks.
for _, box in cfg.Boxes do
	local total = 0
	for rankId, weight in box.Odds do
		check(`{box.Id} rank {rankId} known`, BoxMath.rankIndex(cfg, rankId) > 0, true)
		total += weight
	end
	check(`{box.Id} odds sum to 100`, math.abs(total - 100) < 1e-6, true)
end
check("8 ranks", #cfg.Ranks, 8)
check("Singularity is last", cfg.Ranks[#cfg.Ranks].Id, "Singularity")
check("Calamity is just below it", cfg.Ranks[#cfg.Ranks - 1].Id, "Calamity")
check("street box never gives Singularity", (standard.Odds.Singularity or 0), 0)
check("Singularity is the rarest in the midnight box", premium.Odds.Singularity < premium.Odds.Mythic, true)
check("Mythic is the rarest in the street box", standard.Odds.Mythic < standard.Odds.Legendary, true)

-- Rolling: r near 0 is Common, r near 1 is Mythic, boundaries follow the weights.
local noPity = {}
check("r=0 common", (BoxMath.rollRank(cfg, standard, 0, noPity)), "Common")
check("r=0.5499 common", (BoxMath.rollRank(cfg, standard, 0.5499, noPity)), "Common")
check("r=0.5501 rare", (BoxMath.rollRank(cfg, standard, 0.5501, noPity)), "Rare")
check("r=0.9999 mythic", (BoxMath.rollRank(cfg, standard, 0.9999, noPity)), "Mythic")
check("r=1 clamps to mythic", (BoxMath.rollRank(cfg, standard, 1, noPity)), "Mythic")
check("premium never common", (BoxMath.rollRank(cfg, premium, 0, noPity)), "Rare")
local _, forced = BoxMath.rollRank(cfg, standard, 0.1, noPity)
check("not forced without pity", forced, false)

-- Distribution over a fine grid matches the odds.
local counts: { [string]: number } = {}
local steps = 200000
for i = 0, steps - 1 do
	local rank = BoxMath.rollRank(cfg, standard, i / steps, noPity)
	counts[rank] = (counts[rank] or 0) + 1
end
for rankId, weight in standard.Odds do
	local share = (counts[rankId] or 0) / steps * 100
	check(`grid share {rankId}`, math.abs(share - weight) < 0.01, true)
end

-- Pity: the 40th spin without Legendary+ is at least Legendary; the 100th at least Mythic.
local legendaryDue = { Legendary = 39, Mythic = 39 }
local rank, isForced = BoxMath.rollRank(cfg, standard, 0, legendaryDue)
check("legendary pity forces legendary", rank, "Legendary")
check("legendary pity flagged", isForced, true)
check("legendary pity can still roll higher", (BoxMath.rollRank(cfg, standard, 0.9999, legendaryDue)), "Mythic")
check("pity not due at 38", (BoxMath.rollRank(cfg, standard, 0, { Legendary = 38, Mythic = 38 })), "Common")
check(
	"mythic pity wins over legendary",
	(BoxMath.rollRank(cfg, standard, 0, { Legendary = 39, Mythic = 99 })),
	"Mythic"
)

-- Counters: reset at or above the rule's rank, otherwise count up.
local after = BoxMath.nextPity(cfg, { Legendary = 5, Mythic = 5 }, "Common")
check("common counts legendary up", after.Legendary, 6)
check("common counts mythic up", after.Mythic, 6)
after = BoxMath.nextPity(cfg, { Legendary = 5, Mythic = 5 }, "Legendary")
check("legendary resets legendary", after.Legendary, 0)
check("legendary counts mythic up", after.Mythic, 6)
after = BoxMath.nextPity(cfg, { Legendary = 5, Mythic = 5 }, "Mythic")
check("top resets both", after.Legendary + after.Mythic, 0)
after = BoxMath.nextPity(cfg, {}, "Common")
check("empty pity starts at 1", after.Legendary, 1)

-- Simulated: a guaranteed Legendary+ within 40 spins even on worst-case rolls.
local pity = {}
local gotLegendary = false
for spin = 1, 40 do
	local result = BoxMath.rollRank(cfg, standard, 0, pity)
	pity = BoxMath.nextPity(cfg, pity, result)
	if BoxMath.rankIndex(cfg, result) >= BoxMath.rankIndex(cfg, "Legendary") then
		gotLegendary = true
		check("legendary arrives on spin 40", spin, 40)
		break
	end
end
check("worst luck still gets legendary", gotLegendary, true)

-- Picking a car.
local cars = {
	{ Id = "Sedan", Rarity = "Common" },
	{ Id = "Hatch", Rarity = "Common" },
	{ Id = "Coupe", Rarity = "Rare" },
	{ Id = "Hyper", Rarity = "Legendary" },
}
check("pick common first", (BoxMath.pickCar(cfg, cars, "Common", 0)), "Sedan")
check("pick common last", (BoxMath.pickCar(cfg, cars, "Common", 0.99)), "Hatch")
local car, from = BoxMath.pickCar(cfg, cars, "Epic", 0)
check("epic falls back to rare", car, "Coupe")
check("fallback rank reported", from, "Rare")
check("calamity falls back to legendary", (BoxMath.pickCar(cfg, cars, "Calamity", 0)), "Hyper")
check("uncommon falls back to common", (BoxMath.pickCar(cfg, cars, "Uncommon", 0)), "Sedan")
check("nothing lower goes higher", (BoxMath.pickCar(cfg, { { Id = "Only", Rarity = "Mythic" } }, "Common", 0)), "Only")
check("no cars", (BoxMath.pickCar(cfg, {}, "Common", 0)), nil)

-- Display odds.
local list = BoxMath.oddsList(cfg, standard)
check("street box lists 5 ranks", #list, 5)
check("common shows 55%", list[1].text, "55%")
check("legendary shows 5.5%", list[4].text, "5.5%")
check("mythic shows 2.5%", list[5].text, "2.5%")
check("premium hides 0% common", #BoxMath.oddsList(cfg, premium), 5)
check("singularity shows 0.04%", BoxMath.oddsList(cfg, premium)[5].text, "0.04%")

-- Refunds and announcements.
check("duplicate refund", BoxMath.duplicateRefund(cfg, 10000), 3000) -- DuplicateRefund 0.3 (2026-11-17)
check("rare not announced", BoxMath.isAnnounced(cfg, "Rare"), false)
check("legendary announced", BoxMath.isAnnounced(cfg, "Legendary"), true)
check("calamity announced", BoxMath.isAnnounced(cfg, "Calamity"), true)

-- Paint crates use the same rules: odds add up, every rank has a paint.
local crates = Config.PaintCrates :: any
for _, crate in crates.Boxes do
	local total = 0
	for rankId, weight in crate.Odds do
		check(`crate {crate.Id} rank {rankId} known`, BoxMath.rankIndex(crates, rankId) > 0, true)
		total += weight
	end
	check(`crate {crate.Id} odds sum to 100`, math.abs(total - 100) < 1e-6, true)
end
local paintRanks: { [string]: boolean } = {}
local paintIds: { [string]: boolean } = {}
for _, paint in Config.Paints do
	paintRanks[paint.Rank] = true
	check(`paint {paint.Id} unique`, paintIds[paint.Id], nil)
	paintIds[paint.Id] = true
end
for _, crateRank in crates.Ranks do
	check(`a {crateRank.Id} paint exists`, paintRanks[crateRank.Id], true)
end

-- Pity bars (Client/MysteryBox): count/total, spins left, fill, due.
do
	local fresh = BoxMath.pityProgress(15, nil)
	check("pity bar fresh count", fresh.count, 0)
	check("pity bar fresh left", fresh.left, 15)
	check("pity bar fresh fill", fresh.fill, 0)
	check("pity bar fresh due", fresh.due, false)
	local mid = BoxMath.pityProgress(15, 9)
	check("pity bar 9/15 left", mid.left, 6)
	check("pity bar 9/15 fill", math.abs(mid.fill - 0.6) < 1e-9, true)
	local due = BoxMath.pityProgress(15, 14)
	check("pity bar due left", due.left, 1)
	check("pity bar due", due.due, true)
	check("pity bar over-count clamps", BoxMath.pityProgress(15, 99).count, 14)
	check("pity bar negative clamps", BoxMath.pityProgress(15, -3).count, 0)
	-- The bar agrees with the roll: due exactly when pityDue fires for that rule.
	for _, rule in cfg.Pity do
		for done = 0, rule.Spins do
			local fires = BoxMath.pityDue(
				{ Ranks = cfg.Ranks, Pity = { rule } } :: any,
				{ [rule.Rank] = done },
				rule.Box
			) ~= nil
			check(`pity bar {rule.Rank} {done} due matches roll`, BoxMath.pityProgress(rule.Spins, done).due, fires)
		end
	end
	-- After a pity spin the counter resets, and so does the bar.
	local reset = BoxMath.nextPity(cfg, { Legendary = 39, Mythic = 39 }, "Legendary")
	check("pity bar resets after the guarantee", BoxMath.pityProgress(40, reset.Legendary).fill, 0)
end

-- Box-scoped pity (EXOTIC): the Singularity guarantee counts and pays out on the Midnight Box only.
do
	local due = { Legendary = 0, Mythic = 0, Singularity = 1999 }
	check("singularity pity due on midnight", (BoxMath.rollRank(cfg, premium, 0, due)), "Singularity")
	check("singularity pity ignored on street", (BoxMath.rollRank(cfg, standard, 0, due)), "Common")
	local afterStreet = BoxMath.nextPity(cfg, { Legendary = 0, Mythic = 0, Singularity = 10 }, "Common", "Standard")
	check("street spin does not move the singularity counter", afterStreet.Singularity, 10)
	local afterMidnight = BoxMath.nextPity(cfg, { Legendary = 0, Mythic = 0, Singularity = 10 }, "Rare", "Premium")
	check("midnight spin counts toward singularity", afterMidnight.Singularity, 11)
	local afterWin = BoxMath.nextPity(cfg, { Legendary = 3, Mythic = 3, Singularity = 10 }, "Singularity", "Premium")
	check("singularity win resets every counter", afterWin.Singularity + afterWin.Legendary + afterWin.Mythic, 0)
end

print(`{passes} passed, {failures} failed`)
if failures > 0 then
	error("BoxMath tests failed")
end
