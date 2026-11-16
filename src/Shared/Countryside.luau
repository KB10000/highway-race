--!strict
-- The countryside round the beltway (Nafis 2026-11-16: "the map to be a big rectangle, forest and
-- fields, and the whole beltway (same size) still wrapped around"). The world's ground is one
-- rectangle (Server/BuildHighway's ground cells); outside the beltway it becomes forests and
-- farm fields, laid out here once so the world (Server/Countryside) and the map (Client/MapGui)
-- draw exactly the same thing. Pure maths in world X / Z (north = -Z), no services, so it runs
-- in lune tests (tools/tests/countryside.luau).

local Countryside = {}

-- The ground rectangle (measured from workspace.Nafis.Map.Ground, 2026-11-16).
Countryside.Bounds = { x0 = -3600, x1 = 16880, z0 = -40152, z1 = 9000 }

-- Beltway centre line in world X / Z: straights at x 0 and x 12000 from z 0 to z -30000, half
-- circles of radius 6000 round (6000, 0) and (6000, -30000).
local R = 6000
local CX = 6000
local Z_TOP, Z_BOTTOM = 0, -30000

-- Signed distance from the beltway centre line: positive outside the loop, negative inside.
function Countryside.BeltOutside(x: number, z: number): number
	local zc = math.clamp(z, Z_BOTTOM, Z_TOP)
	return math.sqrt((x - CX) ^ 2 + (z - zc) ^ 2) - R
end

export type Forest = { x: number, z: number, rx: number, rz: number, trees: number }
export type Field = { x: number, z: number, w: number, d: number, crop: string, angle: number }

-- Crop colours (RGB) for the map and the ground plates in the world.
Countryside.Crops = {
	Wheat = { 196, 176, 98 },
	Corn = { 122, 150, 62 },
	Hay = { 168, 160, 92 },
	Pasture = { 104, 142, 70 },
	Plowed = { 112, 88, 62 },
}
local CROP_NAMES = { "Wheat", "Corn", "Hay", "Pasture", "Plowed" }

local CELL = 1100 -- layout grid
local CLEAR = 450 -- nothing within this of the beltway's centre line (both carriageways + verge)

local function rng(seed: number): () -> number
	local state = (math.floor(seed) % 2147483646) + 1
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

local cache: { forests: { Forest }, fields: { Field } }? = nil

-- Forest patches (ellipses) and fields (rectangles) on a jittered grid over the ground
-- rectangle, outside the beltway only (the zones inside belong to Shared/ZonePlan). Forests
-- clump: a cell next to a forest is more likely to be forest too.
function Countryside.Layout(): { forests: { Forest }, fields: { Field } }
	if cache then
		return cache
	end
	local roll = rng(20261116)
	local b = Countryside.Bounds
	local forests: { Forest } = {}
	local fields: { Field } = {}
	local isForest: { [string]: boolean } = {}
	local i = 0
	for x = b.x0 + CELL / 2, b.x1 - CELL / 2, CELL do
		i += 1
		local j = 0
		for z = b.z0 + CELL / 2, b.z1 - CELL / 2, CELL do
			j += 1
			local cx = x + (roll() - 0.5) * CELL * 0.3
			local cz = z + (roll() - 0.5) * CELL * 0.3
			local out = Countryside.BeltOutside(cx, cz)
			local pick = roll()
			if out > CLEAR + CELL * 0.45 then
				local neighbours = (if isForest[`{i - 1},{j}`] then 1 else 0)
					+ (if isForest[`{i},{j - 1}`] then 1 else 0)
				local forestChance = 0.38 + 0.18 * neighbours
				if pick < forestChance then
					isForest[`{i},{j}`] = true
					local room = out - CLEAR
					local rx = math.min(CELL * (0.45 + roll() * 0.25), room)
					local rz = math.min(CELL * (0.45 + roll() * 0.25), room)
					rx = math.min(rx, cx - b.x0, b.x1 - cx) -- stay on the ground rectangle
					rz = math.min(rz, cz - b.z0, b.z1 - cz)
					-- About one tree per 18,000 square studs keeps the whole countryside near
					-- 3,500 trees (each a light Blender model, streamed).
					table.insert(forests, { x = cx, z = cz, rx = rx, rz = rz, trees = math.floor(rx * rz / 18000) })
				elseif pick < forestChance + 0.5 then
					local room = (out - CLEAR) * 1.4 -- half-diagonal stays clear of the road
					local w = math.min(CELL * (0.6 + roll() * 0.3), room)
					local d = math.min(CELL * (0.6 + roll() * 0.3), room)
					table.insert(fields, {
						x = cx,
						z = cz,
						w = w,
						d = d,
						crop = CROP_NAMES[1 + math.floor(roll() * #CROP_NAMES)],
						angle = (roll() - 0.5) * 0.3,
					})
				end
			end
		end
	end
	cache = { forests = forests, fields = fields }
	return cache
end

return Countryside
