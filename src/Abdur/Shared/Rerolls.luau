--!strict
-- Robux rerolls for chests (Abdur 2026-12-25): hand back the prize you just won and open the same
-- chest again. The better the chest, the dearer the reroll. Pure data; Server/ChestReroll does the work.
-- A bought reroll waits in the player's box keys under the level's Id until it is used.

local Rerolls = {}

export type Level = { Id: string, Product: number, Price: number }

Rerolls.Levels = {
	{ Id = "Reroll1", Product = 3752451162, Price = 99 },
	{ Id = "Reroll2", Product = 3752451167, Price = 150 },
	{ Id = "Reroll3", Product = 3752451174, Price = 200 },
} :: { Level }

-- Chest id -> level.
Rerolls.LevelOf = {
	Standard = 1,
	Premium = 2,
	ApexBox = 3,
	CrownBox = 3,
	ZenithBox = 3,
	SprayCrate = 1,
	NeonCrate = 1,
	VoidCrate = 2,
	VaultCrate = 3,
	PrismCrate = 3,
	CrownCrate = 3,
	ZenithCrate = 3,
	NitroCan = 1,
	OverdriveCan = 2,
	PulseCan = 3,
	NitroTier1 = 1,
	NitroTier2 = 2,
	NitroTier3 = 3,
} :: { [string]: number }

-- The reroll for a chest, or nil. `keyPrice` = what a new key for it costs in Robux, if sold: a
-- reroll is never offered when a whole new key (which keeps the first prize too) costs no more.
function Rerolls.forChest(boxId: string, keyPrice: number?): Level?
	local level = Rerolls.Levels[Rerolls.LevelOf[boxId] or 0]
	if not level or level.Product <= 0 or (keyPrice and keyPrice <= level.Price) then
		return nil
	end
	return level
end

return Rerolls
