-- Traffic signal cycle for every city intersection (Shared.CityLayout). Each junction has
-- two groups: "<id>_A" (traffic along the highway's axis) and "<id>_X" (cross streets),
-- stored as attributes on ReplicatedStorage.RoadSignals ("Green" | "Yellow" | "Red").
-- Roads.IsGreen reads them; clients colour the lamps from the same attributes.
-- Junctions are offset in time along each avenue so traffic hits a "green wave".
-- Pedestrian signals: "<id>_WalkA" / "<id>_WalkX" = "Walk" | "Flash" | "DontWalk".
-- WalkA is for people crossing alongside the A traffic (Walk while A is green, Flash for
-- the last FLASH seconds of green and through yellow); WalkX likewise for X.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)

local GREEN_A, GREEN_X, YELLOW, ALL_RED = 22, 16, 3, 1.5
local FLASH = 7 -- seconds of flashing DON'T WALK before the crossing traffic gets green
local CYCLE = GREEN_A + YELLOW + ALL_RED + GREEN_X + YELLOW + ALL_RED

local folder = ReplicatedStorage:FindFirstChild("RoadSignals")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "RoadSignals"
	folder.Parent = ReplicatedStorage
end

type Junction = { a: string, x: string, walkA: string, walkX: string, offset: number }
local junctions: { Junction } = {}
for _, side in { "E", "W" } do
	for k = 0, CityLayout.Avenues - 1 do
		for j = 0, CityLayout.Streets - 1 do
			local id = `{side}{k}_{j}`
			-- Green wave: ~35 mph northbound means 200 studs in ~3.9 s per block.
			table.insert(junctions, {
				a = `{id}_A`,
				x = `{id}_X`,
				walkA = `{id}_WalkA`,
				walkX = `{id}_WalkX`,
				offset = (j * 3.9 + k * 7) % CYCLE,
			})
		end
	end
end

local function states(t: number): (string, string)
	if t < GREEN_A then
		return "Green", "Red"
	elseif t < GREEN_A + YELLOW then
		return "Yellow", "Red"
	elseif t < GREEN_A + YELLOW + ALL_RED then
		return "Red", "Red"
	elseif t < GREEN_A + YELLOW + ALL_RED + GREEN_X then
		return "Red", "Green"
	elseif t < CYCLE - ALL_RED then
		return "Red", "Yellow"
	end
	return "Red", "Red"
end

local function walk(t: number): (string, string)
	local xStart = GREEN_A + YELLOW + ALL_RED
	local walkA = if t < GREEN_A - FLASH then "Walk" elseif t < GREEN_A + YELLOW then "Flash" else "DontWalk"
	local walkX = if t >= xStart and t < xStart + GREEN_X - FLASH
		then "Walk"
		elseif t >= xStart and t < xStart + GREEN_X + YELLOW then "Flash"
		else "DontWalk"
	return walkA, walkX
end

local function set(name: string, value: string)
	if folder:GetAttribute(name) ~= value then
		folder:SetAttribute(name, value)
	end
end

while true do
	local now = workspace:GetServerTimeNow()
	for _, jn in junctions do
		local t = (now + jn.offset) % CYCLE
		local a, x = states(t)
		local walkA, walkX = walk(t)
		set(jn.a, a)
		set(jn.x, x)
		set(jn.walkA, walkA)
		set(jn.walkX, walkX)
	end
	task.wait(0.25)
end
