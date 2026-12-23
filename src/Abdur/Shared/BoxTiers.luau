--!strict
-- In-experience keys for untitled highway. Each developer product grants exactly one key.
-- A zero ID disables the prompt without turning its case into a free opening.
local Products: { [string]: number } = {
	CrownBox = 3748614426,
	ZenithBox = 3748614432,
	CrownCrate = 3748614437,
	ZenithCrate = 3748614444,
	CrownCan = 3748614457,
	ZenithCan = 3748614466,
	-- Nitro keys, one per nitro tier (Abdur 2026-12-23). They replace the Crown / Zenith canisters.
	NitroTier1 = 3750714148,
	NitroTier2 = 3750714514,
	NitroTier3 = 3750714520,
}
local Prices: { [string]: number } = {
	CrownBox = 99,
	ZenithBox = 199,
	CrownCrate = 99,
	ZenithCrate = 199,
	CrownCan = 99,
	ZenithCan = 199,
	NitroTier1 = 99,
	NitroTier2 = 299,
	NitroTier3 = 599,
}
return table.freeze({ Products = table.freeze(Products), Prices = table.freeze(Prices) })
