--!strict
-- Building footprints for the GTA-style map (Client/MapGui). Phones stream the world in, so
-- the client can't see every building; once the server has built the map (Abdur's MapRebuild
-- sets Workspace.Abdur "MapReady", the districts follow), this collects one rotated rectangle
-- per building from Workspace.Abdur.Districts and Workspace.Nafis.City.Buildings and publishes
-- them as JSON in ReplicatedStorage.Nafis.MapFootprints:
--   { { x, z, w, d, rotDeg, kind }, ... }   (world studs; kind 1 = district, 2 = city)
-- Parks and props are left out (the map draws parks from Abdur's MapPlan).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MIN_SIZE = 12 -- smaller boxes are props (benches, bins), not buildings
local MAX_SIZE = 900 -- bigger ones are lots / plazas

local function add(out: { { number } }, model: Model, kind: number)
	local ok, cf, size = pcall(model.GetBoundingBox, model)
	if not ok then
		return
	end
	if size.X < MIN_SIZE or size.Z < MIN_SIZE or size.X > MAX_SIZE or size.Z > MAX_SIZE then
		return
	end
	local look = cf.LookVector
	local rot = math.deg(math.atan2(-look.X, -look.Z))
	table.insert(out, {
		math.floor(cf.Position.X + 0.5),
		math.floor(cf.Position.Z + 0.5),
		math.floor(size.X + 0.5),
		math.floor(size.Z + 0.5),
		math.floor(rot + 0.5),
		kind,
	})
end

task.spawn(function()
	local abdur = workspace:WaitForChild("Abdur", 120)
	local started = os.clock()
	while abdur and not abdur:GetAttribute("MapReady") and os.clock() - started < 180 do
		task.wait(2)
	end
	task.wait(8) -- districts and the city's dressing finish after MapReady
	local out: { { number } } = {}
	local districts = abdur and abdur:FindFirstChild("Districts")
	if districts then
		for _, zone in districts:GetChildren() do
			if zone.Name ~= "Parks" then
				for _, model in zone:GetChildren() do
					if model:IsA("Model") then
						add(out, model, 1)
					end
				end
			end
		end
	end
	local nafis = workspace:FindFirstChild("Nafis")
	local city = nafis and nafis:FindFirstChild("City")
	local buildings = city and city:FindFirstChild("Buildings")
	if buildings then
		for _, model in buildings:GetChildren() do
			if model:IsA("Model") then
				add(out, model, 2)
			end
		end
	end
	local holder = Instance.new("StringValue")
	holder.Name = "MapFootprints"
	holder.Value = HttpService:JSONEncode(out)
	holder.Parent = ReplicatedStorage:WaitForChild("Nafis")
	print(`[MapFootprints] {#out} building footprints, {#holder.Value} bytes`)
end)
