-- Traffic signal cycle for every city intersection (Shared.CityLayout). Each junction has
-- two groups: "<id>_A" (traffic along the highway's axis) and "<id>_X" (cross streets),
-- kept in Shared.SignalBoard ("Green" | "Yellow" | "Red"; one small folder per junction).
-- Roads.IsGreen reads them; clients colour the lamps from the same states.
-- Junctions are offset in time along each avenue so traffic hits a "green wave".
-- Pedestrian signals: "<id>_WalkA" / "<id>_WalkX" = "Walk" | "Flash" | "DontWalk".
-- WalkA is for people crossing alongside the A traffic (Walk while A is green, Flash for
-- the last FLASH seconds of green and through yellow); WalkX likewise for X.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local SignalBoard = require(ReplicatedStorage.Shared.SignalBoard)

local GREEN_A, GREEN_X, YELLOW, ALL_RED = 22, 16, 3, 1.5
local FLASH = 7 -- seconds of flashing DON'T WALK before the crossing traffic gets green
local CYCLE = GREEN_A + YELLOW + ALL_RED + GREEN_X + YELLOW + ALL_RED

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

local set = SignalBoard.Set

-- TEMPORARY bridge: Shared/CityTraffic still reads walk states as attributes on the
-- RoadSignals folder itself. Keep those (only the 620 walk states, so cheap) until it reads
-- SignalBoard; then delete this and the two setWalk calls below.
SignalBoard.Get("") -- makes sure ReplicatedStorage.RoadSignals exists
-- lihfolk-ignore: findfirstchild-chain (SignalBoard.Get above creates it on the server)
local walkFolder = ReplicatedStorage:FindFirstChild("RoadSignals") :: Instance
-- The saved place still carries old flat car states ("E3_14_A"): drop them, they now live in
-- SignalBoard, and every attribute left here makes each SetAttribute slower.
for name in walkFolder:GetAttributes() do
	if not string.find(name, "_Walk", 1, true) then
		walkFolder:SetAttribute(name, nil)
	end
end
local function setWalk(name: string, value: string)
	set(name, value)
	if walkFolder:GetAttribute(name) ~= value then
		walkFolder:SetAttribute(name, value)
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
		setWalk(jn.walkA, walkA)
		setWalk(jn.walkX, walkX)
	end
	task.wait(0.25)
end
