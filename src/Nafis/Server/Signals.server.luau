-- Traffic signal cycle for every city intersection (Shared.CityLayout). Each junction has
-- two groups: "<id>_A" (traffic along the highway's axis) and "<id>_X" (cross streets),
-- stored as attributes on ReplicatedStorage.RoadSignals ("Green" | "Yellow" | "Red").
-- Roads.IsGreen reads them; clients colour the lamps from the same attributes.
-- Junctions are offset in time along each avenue so traffic hits a "green wave".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)

local GREEN_A, GREEN_X, YELLOW, ALL_RED = 22, 16, 3, 1.5
local CYCLE = GREEN_A + YELLOW + ALL_RED + GREEN_X + YELLOW + ALL_RED

local folder = ReplicatedStorage:FindFirstChild("RoadSignals")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "RoadSignals"
	folder.Parent = ReplicatedStorage
end

type Junction = { a: string, x: string, offset: number }
local junctions: { Junction } = {}
for _, side in { "E", "W" } do
	for k = 0, CityLayout.Avenues - 1 do
		for j = 0, CityLayout.Streets - 1 do
			local id = `{side}{k}_{j}`
			-- Green wave: ~35 mph northbound means 200 studs in ~3.9 s per block.
			table.insert(junctions, { a = `{id}_A`, x = `{id}_X`, offset = (j * 3.9 + k * 7) % CYCLE })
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

while true do
	local now = workspace:GetServerTimeNow()
	for _, jn in junctions do
		local a, x = states((now + jn.offset) % CYCLE)
		if folder:GetAttribute(jn.a) ~= a then
			folder:SetAttribute(jn.a, a)
		end
		if folder:GetAttribute(jn.x) ~= x then
			folder:SetAttribute(jn.x, x)
		end
	end
	task.wait(0.25)
end
