--!strict
-- City dressing for city life: places Nafis's street-life models (Assets/Nafis/City:
-- Cafe, Club, Bench, BusShelter, FoodCart) along the avenues, and marks where people
-- go with attachments that Client/CityLife reads:
--   "Seat"   - sit here (benches, cafe chairs)          attribute Spot = "Bench" | "Cafe"
--   "Queue"  - stand in line here (club rope, food cart) attribute Spot = "Club" | "Cart"
--   "Wait"   - stand and wait here (bus shelter)
--   "Door"   - a doorway people walk in and out of (club, cafe)
--   "Bouncer"- the club's doorman spot
-- The layout is the same on every server (seeded). Spots are checked at runtime against
-- Nafis's buildings: a cafe / club only goes where the building stands far enough back
-- from the sidewalk for its front and interior; furniture only where the sidewalk is clear.
-- Everything goes in Workspace.Abdur.CityLife (anchored, Owner = Abdur).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Highway = require(ReplicatedStorage.Shared.Highway)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))

local CityDressing = {}

local SEED = 2026_11_11
local BUILDING_LINE = 40 -- studs from an avenue's centre line to the back of the sidewalk
local FRONT_DEPTH = 16 -- a cafe / club needs this much clear space behind the building line
local SLOT_OFFSETS = { 55, 85, 115, 145 } -- along a block, from the cross street (clear of crosswalks)
local CAFES, CLUBS, BENCHES, SHELTERS, CARTS = 14, 7, 70, 22, 16

local function template(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local nafis = assets and assets:FindFirstChild("Nafis")
	local city = nafis and nafis:FindFirstChild("City")
	local model = city and city:FindFirstChild(name)
	return if model and model:IsA("Model") then model else nil
end

local function attach(model: Model, name: string, cframe: CFrame, spot: string?): Attachment
	local base = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true) :: BasePart
	local a = Instance.new("Attachment")
	a.Name = name
	if spot then
		a:SetAttribute("Spot", spot)
	end
	a.Parent = base -- parent first: WorldCFrame is only relative to a parent part
	a.WorldCFrame = cframe
	return a
end

-- Clear distance from the sidewalk (lateral 30 off the avenue) outwards to the first
-- building, sampled at three points across `width` studs along.
local function clearance(x: number, outward: number, along: number, width: number, ignore: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local best = math.huge
	for _, d in { -width / 2, 0, width / 2 } do
		local from = CityLayout.Point(x + outward * 30, along + d) + Vector3.new(0, 5, 0)
		local hit = workspace:Raycast(from, Highway.GetRight() * outward * 80, params)
		local hitX = if hit then (CityLayout.ToLocal(hit.Position)) else 0
		local distance = if hit then math.abs(hitX - x) else math.huge
		best = math.min(best, distance)
	end
	return best
end

-- Pivot for a model whose street side is its local -Z, standing at lateral `offset` from
-- avenue `x` on the `outward` side, facing the street.
local function frontFrame(x: number, outward: number, offset: number, along: number): CFrame
	local p = CityLayout.Point(x + outward * offset, along)
	local position = Vector3.new(p.X, Highway.Origin.Y + 0.6, p.Z)
	local towardStreet = Highway.GetRight() * -outward
	return CFrame.lookAt(position, position + towardStreet)
end

local function place(name: string, cframe: CFrame, parent: Instance): Model?
	local source = template(name)
	if not source then
		return nil
	end
	local model = source:Clone()
	model:PivotTo(cframe)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model:SetAttribute("Owner", Names.Owner)
	model:SetAttribute("CityLife", name)
	model.Parent = parent
	return model
end

-- Spot helpers in the model's own frame (street side = -Z, x across, y up).
local function local_(model: Model, x: number, y: number, z: number, faceZ: number?): CFrame
	local pivot = model:GetPivot()
	local position = pivot:PointToWorldSpace(Vector3.new(x, y, z))
	local face = pivot:VectorToWorldSpace(Vector3.new(0, 0, faceZ or -1))
	return CFrame.lookAt(position, position + face * Vector3.new(1, 0, 1))
end

local function dressCafe(model: Model)
	-- Terrace: 4 tables 9 studs in front, chairs at table x +- 1.8 facing each other.
	for i = 0, 3 do
		local tx = -9 + i * 6
		local seatA = attach(model, "Seat", local_(model, tx - 1.8, 1.6, -9), "Cafe")
		local seatB = attach(model, "Seat", local_(model, tx + 1.8, 1.6, -9), "Cafe")
		-- Face the table.
		seatA.WorldCFrame =
			CFrame.lookAt(seatA.WorldPosition, model:GetPivot():PointToWorldSpace(Vector3.new(tx, 1.6, -9)))
		seatB.WorldCFrame =
			CFrame.lookAt(seatB.WorldPosition, model:GetPivot():PointToWorldSpace(Vector3.new(tx, 1.6, -9)))
	end
	attach(model, "Door", local_(model, 0, 0, 1, 1), "Cafe")
end

local function dressClub(model: Model)
	-- Queue along the rope posts, facing the door (x ~ 0). The import can mirror X, so read
	-- the rope's real span from its part instead of trusting the Blender numbers.
	local x0, x1, ropeZ = -12.5, -0.8, -7.5
	local posts = model:FindFirstChild("RopePosts", true)
	if posts and posts:IsA("BasePart") then
		local localCF = model:GetPivot():ToObjectSpace(posts.CFrame)
		local half = posts.Size.X / 2
		x0, x1 = localCF.Position.X - half, localCF.Position.X + half
		ropeZ = localCF.Position.Z + 1.5 -- just street-side of the rope
		if math.abs(x0) < math.abs(x1) then
			x0, x1 = x1, x0 -- start at the far end, finish next to the door
		end
	end
	for i = 0, 9 do
		local qx = x0 + (x1 - x0) * i / 9
		local spot = local_(model, qx, 0, ropeZ)
		local door = model:GetPivot():PointToWorldSpace(Vector3.new(0, 0, 0))
		attach(model, "Queue", CFrame.lookAt(spot.Position, Vector3.new(door.X, spot.Position.Y, door.Z)), "Club")
	end
	-- The doorman stands on the other side of the door from the queue.
	local bouncerX = if x1 + x0 < 0 then 3.4 else -3.4
	attach(model, "Bouncer", local_(model, bouncerX, 0, -2.2, -1), "Club")
	attach(model, "Door", local_(model, 0, 0, 1, 1), "Club")
end

local function dressBench(model: Model)
	for _, x in { -1.6, 1.6 } do
		attach(model, "Seat", local_(model, x, 1.6, 0.2), "Bench")
	end
end

local function dressShelter(model: Model)
	for _, x in { -3.6, -1.2, 1.2, 3.6 } do
		attach(model, "Wait", local_(model, x, 0, 0.4), "Shelter")
	end
end

local function dressCart(model: Model)
	for i = 1, 3 do
		attach(model, "Queue", local_(model, 0, 0, -2.6 - (i - 1) * 2.2, 1), "Cart")
	end
end

function CityDressing.Start()
	task.spawn(function()
		-- Nafis builds the city at runtime; wait for its buildings.
		local nafis = workspace:WaitForChild("Nafis", 60)
		local city = nafis and nafis:WaitForChild("City", 60)
		if not city or not city:WaitForChild("Buildings", 60) then
			warn("[CityDressing] no city buildings found; skipping")
			return
		end
		task.wait(2)
		if not template("Bench") then
			warn("[CityDressing] street-life models not imported (Assets/Nafis/City); skipping")
			return
		end
		local root = workspace:FindFirstChild("Abdur") or Instance.new("Folder")
		root.Name = "Abdur"
		root.Parent = workspace
		local folder = Instance.new("Folder")
		folder.Name = "CityLife"
		folder:SetAttribute("Owner", Names.Owner)
		folder.Parent = root

		-- Every candidate slot: avenues 1..4 both sides of each, every block, 4 slots.
		local slots = {}
		for _, side in { "E", "W" } do
			for k = 1, CityLayout.Avenues - 1 do
				local x = CityLayout.AvenueX(side :: any, k)
				for j = 0, CityLayout.Streets - 2 do
					local streetAlong = CityLayout.StreetAlong(j)
					if not CityLayout.IsRiver(streetAlong + 100) then
						for _, outward in { -1, 1 } do
							for _, offset in SLOT_OFFSETS do
								table.insert(slots, { x = x, outward = outward, along = streetAlong + offset })
							end
						end
					end
				end
			end
		end
		local random = Random.new(SEED)
		for i = #slots, 2, -1 do
			local j = random:NextInteger(1, i)
			slots[i], slots[j] = slots[j], slots[i]
		end

		local used: { [string]: boolean } = {}
		local function key(slot: any): string
			return `{slot.x}:{slot.outward}:{math.floor(slot.along / 30)}`
		end
		local counts = { Cafe = 0, Club = 0, Bench = 0, BusShelter = 0, FoodCart = 0 }
		local wanted = { Cafe = CAFES, Club = CLUBS, Bench = BENCHES, BusShelter = SHELTERS, FoodCart = CARTS }
		local order = { "Club", "Cafe", "BusShelter", "FoodCart", "Bench" }
		for index, slot in slots do
			if index % 40 == 0 then
				task.wait() -- spread the raycasts over frames
			end
			if used[key(slot)] then
				continue
			end
			for _, kind in order do
				if counts[kind] >= wanted[kind] then
					continue
				end
				local big = kind == "Cafe" or kind == "Club"
				local room = clearance(slot.x, slot.outward, slot.along, if big then 28 else 8, { folder })
				if big and room < BUILDING_LINE + FRONT_DEPTH then
					continue
				end
				if not big and room < BUILDING_LINE then
					continue
				end
				local offset = if big then BUILDING_LINE elseif kind == "BusShelter" then 37 else 37.5
				local model = place(kind, frontFrame(slot.x, slot.outward, offset, slot.along), folder)
				if not model then
					continue
				end
				if kind == "Cafe" then
					dressCafe(model)
				elseif kind == "Club" then
					dressClub(model)
				elseif kind == "Bench" then
					dressBench(model)
				elseif kind == "BusShelter" then
					dressShelter(model)
				else
					dressCart(model)
				end
				counts[kind] += 1
				model:SetAttribute("Index", counts[kind]) -- stable per server (seeded): club music alternates by it
				used[key(slot)] = true
				-- Neighbouring slots stay free next to big fronts.
				if big then
					used[key({ x = slot.x, outward = slot.outward, along = slot.along + 30 })] = true
					used[key({ x = slot.x, outward = slot.outward, along = slot.along - 30 })] = true
				end
				break
			end
		end
		folder:SetAttribute("Ready", true)
		print(
			`[CityDressing] placed {counts.Cafe} cafes, {counts.Club} clubs, {counts.Bench} benches, {counts.BusShelter} bus shelters, {counts.FoodCart} food carts`
		)
	end)
end

return CityDressing
