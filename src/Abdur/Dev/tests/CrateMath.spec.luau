--!strict
-- lune run src/Abdur/Dev/tests/CrateMath.spec.luau
local M = require("../../Shared/CrateMath")
local BoxTiers = require("../../Shared/BoxTiers")

local failed = 0
local function check(name: string, got: any, want: any)
	if got ~= want then
		failed += 1
		print(`FAIL {name}: got {got}, want {want}`)
	end
end

local total = 0
for i, kind in M.Kinds do
	total += kind.Chance
	check(`{kind.Rank} has a key`, #kind.Keys > 0, true)
	for _, key in kind.Keys do
		check(`{key} is not sold for Robux`, BoxTiers.Products[key], nil)
	end
	if i > 1 then
		check(`{kind.Rank} is rarer than the one before`, kind.Chance < M.Kinds[i - 1].Chance, true)
		check(`{kind.Rank} is as hot as the one before`, kind.Stars >= M.Kinds[i - 1].Stars, true)
	end
end
check("the chances add up", total, 100)
check("lowest roll", M.pick(0).Rank, "Common")
check("just under half", M.pick(0.4999).Rank, "Common")
check("half", M.pick(0.5).Rank, "Rare")
check("a legendary roll", M.pick(0.95).Rank, "Legendary")
check("highest roll", M.pick(0.9999).Rank, "Calamity")
local epic = M.kind("Epic") :: M.Kind
check("first key", M.key(epic, 0), epic.Keys[1])
check("last key", M.key(epic, 1), epic.Keys[#epic.Keys])
check("epic is quiet", M.isLoud("Epic"), false)
check("legendary is loud", M.isLoud("Legendary"), true)
check("calamity is loud", M.isLoud("Calamity"), true)
check("the loser waits", M.mayTake(1, 1, 100, 107), false)
check("then may take it", M.mayTake(1, 1, 100, 108), true)
check("others at once", M.mayTake(2, 1, 100, 100), true)
if failed > 0 then
	error(`{failed} failed`)
end
print("CrateMath: all passed")
