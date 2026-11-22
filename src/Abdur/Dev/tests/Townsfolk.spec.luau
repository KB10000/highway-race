-- Lune tests for Townsfolk. Run from the repo root:
--   lune run src/Abdur/Dev/tests/Townsfolk.spec.luau

local Townsfolk = require("../../Shared/Townsfolk")

local failures = 0
local function fail(msg: string)
	failures += 1
	if failures <= 20 then
		print("FAIL " .. msg)
	end
end

local rng = {
	NextInteger = function(_, min: number, max: number): number
		return math.random(min, max)
	end,
	NextNumber = function(_, min: number, max: number): number
		return min + math.random() * (max - min)
	end,
}
math.randomseed(7)

-- No duplicate ids across the lists.
local seen = {}
for _, id in Townsfolk.AllIds() do
	if seen[id] then
		fail(`duplicate catalog id {id}`)
	end
	seen[id] = true
end

-- Picks are varied and stay in range.
local signatures = {}
local distinct = 0
for _ = 1, Townsfolk.Count do
	local look = Townsfolk.Pick(rng)
	if look.height < 0.9 or look.height > 1.08 then
		fail(`height {look.height}`)
	end
	if not look.face then
		fail("no face")
	end
	local sig = `{look.skin[1]}/{look.hair}/{look.shirt}/{look.pants}/{look.hat}`
	if not signatures[sig] then
		signatures[sig] = true
		distinct += 1
	end
	local plain = Townsfolk.Plain(look)
	if plain.hair or plain.shirt or plain.face or plain.hat then
		fail("Plain kept catalog items")
	end
	if plain.height ~= look.height then
		fail("Plain lost the body shape")
	end
end
if distinct < Townsfolk.Count * 0.9 then
	fail(`only {distinct} distinct looks out of {Townsfolk.Count}`)
end

if failures > 0 then
	error(`{failures} failure(s)`)
end
print(`Townsfolk: ok ({distinct}/{Townsfolk.Count} distinct looks)`)
