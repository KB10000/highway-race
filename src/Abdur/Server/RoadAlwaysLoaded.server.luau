--!strict
-- The beltway is always there (Abdur 2026-12-30: "why on earth is there grass instead of the highway
-- lanes"). Its tiles are streamed, so when loading fell behind a fast car, or the player had just been
-- moved, the road under them was missing and only the ground below showed. Asphalt, lane paint, the
-- surface cars drive on and the barriers now go into a Persistent model per tile: every player gets
-- them when they join and they are never streamed out. Trees, lamps and the rest still stream.
-- "Barrier" models move whole: FuelStations finds them by that name to open its entrances.
local KEEP = { Asphalt = true, Paint = true, RoadCollider = true, Median = true }

local nafis = workspace:WaitForChild("Nafis")
local map = nafis:WaitForChild("Map")

local function keep(tile: Instance)
	if tile:FindFirstChild("AlwaysThere") then
		return
	end
	local model: Model? = nil
	for _, part in tile:GetDescendants() do
		local wall = part:IsA("Model") and part.Name == "Barrier"
		if (wall or (part:IsA("BasePart") and KEEP[part.Name])) and not part:FindFirstAncestor("Barrier") then
			if not model then
				local new = Instance.new("Model")
				new.Name = "AlwaysThere"
				new.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
				new.Parent = tile
				model = new
			end
			part.Parent = model
		end
	end
end

for i, tile in map:GetChildren() do
	keep(tile)
	if i % 60 == 0 then
		task.wait()
	end
end
map.ChildAdded:Connect(function(tile)
	task.defer(keep, tile)
end)
