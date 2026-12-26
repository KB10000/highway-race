-- Lune tests for Rerolls. Run from the repo root:
--   lune run src/Abdur/Dev/tests/Rerolls.spec.luau

local Rerolls = require("../../Shared/Rerolls")

local function check(name: string, actual: any, expected: any)
	assert(actual == expected, `{name}: expected {expected}, got {actual}`)
end

check("street box", (Rerolls.forChest("Standard") :: any).Price, 99)
check("midnight box", (Rerolls.forChest("Premium") :: any).Price, 150)
check("apex box", (Rerolls.forChest("ApexBox") :: any).Price, 200)
check("a new key costs the same", Rerolls.forChest("NitroTier1", 99), nil)
check("a new key costs less", Rerolls.forChest("ZenithBox", 199), nil)
check("a new key costs more", (Rerolls.forChest("NitroTier3", 599) :: any).Id, "Reroll3")
check("unknown chest", Rerolls.forChest("Nope"), nil)
for i, level in Rerolls.Levels do
	check(`level {i} costs more than the one below`, i == 1 or level.Price > Rerolls.Levels[i - 1].Price, true)
end
print("Rerolls: passed")
