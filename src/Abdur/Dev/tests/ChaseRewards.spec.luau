-- Lune tests for ChaseRewards (chase economy). Run from the repo root:
--   lune run src/Abdur/Dev/tests/ChaseRewards.spec.luau
-- Also prints the escape / bust table per star level.

local Config = require("../../Shared/Config")
local ChaseRewards = require("../../Shared/ChaseRewards")

local cfg = Config.ChaseRewards
local maxStars = Config.Police.MaxStars
local failures = 0
local passes = 0

local function check(name: string, ok: boolean)
	if ok then
		passes += 1
	else
		failures += 1
		print(`FAIL {name}`)
	end
end

local function crateExists(id: string): boolean
	for _, crate in Config.PaintCrates.Boxes do
		if crate.Id == id then
			return true
		end
	end
	return false
end

-- Tables cover every star level.
check("EscapeCash per star", #cfg.EscapeCash == maxStars)
check("EscapeXp per star", #cfg.EscapeXp == maxStars)
check("BustCap per star", #cfg.BustCap == maxStars)

-- No stars: nothing either way.
check("0 stars no cash", ChaseRewards.escapeCash(cfg, 0) == 0)
check("0 stars no xp", ChaseRewards.escapeXp(cfg, 0) == 0)
check("0 stars no crate", ChaseRewards.escapeCrate(cfg, 0, 0) == nil)
check("0 stars no fine", ChaseRewards.bustCash(cfg, 0, 1e9) == 0)
check("above max uses last", ChaseRewards.escapeCash(cfg, 99) == cfg.EscapeCash[maxStars])

local wallets = { 0, 999, 5000, 20000, 100000, 1e6, 1e9 }
for stars = 1, maxStars do
	local cash, xp = ChaseRewards.escapeCash(cfg, stars), ChaseRewards.escapeXp(cfg, stars)
	if stars > 1 then
		-- Each star clearly beats the one below (at least +40%).
		check(`{stars}* cash grows`, cash >= ChaseRewards.escapeCash(cfg, stars - 1) * 1.4)
		check(`{stars}* xp grows`, xp >= ChaseRewards.escapeXp(cfg, stars - 1) * 1.4)
		check(
			`{stars}* crate chance never drops`,
			(ChaseRewards.crateDrop(cfg, stars) or { Chance = 0 }).Chance
				>= (ChaseRewards.crateDrop(cfg, stars - 1) or { Chance = 0 }).Chance
		)
	end
	for _, wallet in wallets do
		local fine = ChaseRewards.bustCash(cfg, stars, wallet)
		check(`{stars}* fine >= 0 ({wallet})`, fine >= 0)
		check(`{stars}* fine within share ({wallet})`, fine <= wallet * cfg.BustMaxShare)
		check(`{stars}* fine within cap ({wallet})`, fine <= cfg.BustCap[stars])
		-- Easier to gain than to lose: an escape always pays more than the worst bust.
		check(`{stars}* escape beats bust ({wallet})`, cash > fine)
	end
	check(`{stars}* small wallet safe`, ChaseRewards.bustCash(cfg, stars, cfg.BustMinWallet - 1) == 0)
	-- Never more than ~6 minutes of good driving to earn a bust back.
	check(`{stars}* earn back`, ChaseRewards.minutesToEarnBack(cfg.BustCap[stars], cfg.CashPerMinute.Good) <= 6.5)
end
check("fine scales gently", ChaseRewards.bustCash(cfg, 7, 1e9) > ChaseRewards.bustCash(cfg, 1, 1e9))
check("share capped", ChaseRewards.bustShare(cfg, 99) == cfg.BustMaxShare)

-- Crates: none at 1-2 stars, real crate ids, roll edges.
check("no crate at 1*", ChaseRewards.crateDrop(cfg, 1) == nil)
check("no crate at 2*", ChaseRewards.crateDrop(cfg, 2) == nil)
for level, entry in cfg.EscapeCrates do
	check(`crate {level} exists`, crateExists(entry.Crate))
	check(`crate {level} chance 0..1`, entry.Chance > 0 and entry.Chance <= 1)
	check(`crate {level} roll 0 drops`, ChaseRewards.escapeCrate(cfg, level, 0) == entry.Crate)
	check(`crate {level} roll at chance misses`, ChaseRewards.escapeCrate(cfg, level, entry.Chance) == nil)
end

-- The table for Abdur.
local function money(n: number): string
	local s = tostring(math.floor(n))
	return "$" .. s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end
print("stars | escape cash | escape XP | crate          | bust fine (max)   | earn back casual / good")
for stars = 1, maxStars do
	local drop = ChaseRewards.crateDrop(cfg, stars)
	local crate = if drop then `{math.floor(drop.Chance * 100)}% {drop.Crate}` else "-"
	local cap = cfg.BustCap[stars]
	local share = ChaseRewards.bustShare(cfg, stars)
	print(
		string.format(
			"  %d   | %-11s | %-9d | %-14s | %-6s (%.1f%%)   | %.1f / %.1f min",
			stars,
			money(ChaseRewards.escapeCash(cfg, stars)),
			ChaseRewards.escapeXp(cfg, stars),
			crate,
			money(cap),
			share * 100,
			ChaseRewards.minutesToEarnBack(cap, cfg.CashPerMinute.Casual),
			ChaseRewards.minutesToEarnBack(cap, cfg.CashPerMinute.Good)
		)
	)
end

print(`ChaseRewards: {passes} passed, {failures} failed`)
if failures > 0 then
	error("ChaseRewards spec failed")
end
