-- lune test for src/Shared/Countryside.luau: run `lune run tools/tests/countryside`.
local Countryside = require("../../src/Shared/Countryside")
local failures = 0
local function fail(msg: string)
	failures += 1
	if failures <= 15 then
		print("FAIL " .. msg)
	end
end
local layout = Countryside.Layout()
local b = Countryside.Bounds
local trees = 0
for _, f in layout.forests do
	trees += f.trees
	if Countryside.BeltOutside(f.x, f.z) - math.max(f.rx, f.rz) < 440 then
		fail(`forest at {math.floor(f.x)},{math.floor(f.z)} reaches the road`)
	end
	if f.x - f.rx < b.x0 - 200 or f.x + f.rx > b.x1 + 200 or f.z - f.rz < b.z0 - 200 or f.z + f.rz > b.z1 + 200 then
		fail("forest off the ground")
	end
end
for _, f in layout.fields do
	local half = math.sqrt(f.w * f.w + f.d * f.d) / 2
	if Countryside.BeltOutside(f.x, f.z) - half < 440 then
		fail(`field at {math.floor(f.x)},{math.floor(f.z)} reaches the road`)
	end
	if not Countryside.Crops[f.crop] then
		fail("unknown crop " .. f.crop)
	end
end
-- Centre line checks.
for _, p in { { 0, -15000 }, { 12000, -15000 }, { 6000, 6000 }, { 6000, -36000 } } do
	if math.abs(Countryside.BeltOutside(p[1], p[2])) > 1 then
		fail(`BeltOutside({p[1]},{p[2]}) should be 0`)
	end
end
print(`{#layout.forests} forests ({trees} trees), {#layout.fields} fields`)
if #layout.forests < 60 or #layout.fields < 60 then
	fail("too little countryside")
end
print(if failures == 0 then "ALL OK" else `{failures} failures`)
