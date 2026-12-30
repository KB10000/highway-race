--!strict
-- Supply crates by rarity (Abdur 2026-12-30): how often each kind comes, which chests its key can open
-- and how many stars it brings. Pure numbers, Lune-tested; Server/Crates runs them, Client/CrateFX shows
-- them. Never a key for a chest that is sold for Robux (his choice).
local CrateMath = {}

export type Kind = { Rank: string, Chance: number, Stars: number, Keys: { string } }

-- Rank = Config.MysteryBox.Ranks, Chance in percent, Keys = chest ids (Config).
CrateMath.Kinds = {
	{ Rank = "Common", Chance = 50, Stars = 2, Keys = { "SprayCrate", "Standard" } },
	{ Rank = "Rare", Chance = 28, Stars = 2, Keys = { "NeonCrate", "NitroCan" } },
	{ Rank = "Epic", Chance = 15, Stars = 3, Keys = { "Premium", "VoidCrate", "OverdriveCan" } },
	{ Rank = "Legendary", Chance = 5, Stars = 4, Keys = { "ApexBox", "PulseCan" } },
	{ Rank = "Mythic", Chance = 1.5, Stars = 5, Keys = { "VaultCrate" } },
	{ Rank = "Calamity", Chance = 0.5, Stars = 6, Keys = { "PrismCrate" } },
} :: { Kind }

CrateMath.Most = 2 -- crates in a server at once
CrateMath.Fall = 14 -- seconds under the parachute
CrateMath.Life = 180 -- seconds on the ground, the first time
CrateMath.DropLife = 90 -- seconds on the ground after somebody lost it
CrateMath.Wait = 8 -- seconds before the one who lost it may take it again
CrateMath.Range = 15 -- studs: touching it with the car
CrateMath.Near = 2000 -- studs: who hears about the ordinary ones
CrateMath.LoudFrom = "Legendary" -- from here on the whole server hears it

local function indexOf(rank: string): number
	for i, kind in CrateMath.Kinds do
		if kind.Rank == rank then
			return i
		end
	end
	return 0
end

function CrateMath.kind(rank: string): Kind?
	return CrateMath.Kinds[indexOf(rank)]
end

-- `r` is 0..1.
function CrateMath.pick(r: number): Kind
	local left = r * 100
	for _, kind in CrateMath.Kinds do
		if left < kind.Chance then
			return kind
		end
		left -= kind.Chance
	end
	return CrateMath.Kinds[1]
end

function CrateMath.key(kind: Kind, r: number): string
	return kind.Keys[math.min(math.floor(r * #kind.Keys) + 1, #kind.Keys)]
end

function CrateMath.isLoud(rank: string): boolean
	return indexOf(rank) >= indexOf(CrateMath.LoudFrom)
end

function CrateMath.mayTake(who: number, lostBy: number?, lostAt: number, now: number): boolean
	return who ~= lostBy or now - lostAt >= CrateMath.Wait
end

return CrateMath
