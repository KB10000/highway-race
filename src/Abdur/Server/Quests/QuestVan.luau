--!strict
-- The vans of the Cash Runs, parked half on the kerb (Abdur 2026-12-24: "no phasing, no weird
-- glitches"). They used to be built on the player's own screen, in the outer traffic lane, so
-- traffic and police drove straight through them. Now they are real, solid and out of the lane.
--   QuestVan.Settle(spot, side)  a clear parking place near a spot, facing with the traffic
--   QuestVan.Park(place, black)  the van; QuestVan.Retire(van, player)  leaves once out of sight

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)
local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local QuestConfig = require(AbdurShared.Quests.QuestConfig)
local FadeOut = require(script.Parent.Parent.FadeOut)

local QuestVan = {}

export type Place = { at: Vector3, dir: Vector3, side: Vector3, roll: number?, stand: Vector3? }

local LENGTH = 21.5
local TRACK = 4 -- studs from the van's middle to its wheels
local FLAT = Vector3.new(1, 0, 1)

local function skipCars(): { Instance }
	local skip: { Instance } = {}
	for _, tag in { Contract.Tags.TrafficCar, Contract.Tags.PlayerCar, Names.Tags.PoliceCar } do
		for _, car in CollectionService:GetTagged(tag) do
			table.insert(skip, car)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	return skip
end

local function groundAt(at: Vector3, skip: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.IgnoreWater = true
	-- (From under the trees and signs, not from the sky.)
	local hit = workspace:Raycast(Vector3.new(at.X, 9, at.Z), Vector3.new(0, -60, 0), params)
	return if hit then hit.Position.Y else 1
end

-- `origin` = the kerb spot (ground, any height), `along` the street, `side` toward the block.
-- Second result: false when no clear place was found (the first is then the bare spot).
function QuestVan.Settle(origin: Vector3, along: Vector3, side: Vector3): (Place, boolean)
	local dir = along
	-- Parked like the traffic beside it: the kerb on the van's right.
	if dir:Cross(Vector3.yAxis):Dot(side) < 0 then
		dir = -dir
	end
	local skip = skipCars()
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = skip
	overlap.MaxParts = 1
	local function clear(at: Vector3, size: Vector3): boolean
		return #workspace:GetPartBoundsInBox(CFrame.lookAt(at, at + dir), size, overlap) == 0
	end
	local function placeAt(slide: number): Place
		local p = origin + dir * slide
		local kerb = groundAt(p + side * TRACK, skip)
		local road = groundAt(p - side * TRACK, skip)
		local at = Vector3.new(p.X, (kerb + road) / 2, p.Z)
		local stand = p - dir * QuestConfig.Route.StandBehind
		return {
			at = at,
			dir = dir,
			side = side,
			roll = math.clamp(math.atan2(kerb - road, TRACK * 2), -0.12, 0.12),
			stand = Vector3.new(stand.X, groundAt(stand, skip), stand.Z),
		}
	end
	for step = 0, 18 do
		local slide = math.ceil(step / 2) * 9 * (if step % 2 == 0 then 1 else -1)
		local place = placeAt(slide)
		if
			clear(place.at + Vector3.new(0, 6.2, 0), Vector3.new(10.6, 9.4, LENGTH + 2.5))
			and clear((place.stand :: Vector3) + Vector3.new(0, 4, 0), Vector3.new(3.5, 5, 3.5))
		then
			return place, true
		end
	end
	return placeAt(0), false
end

local function folder(): Instance
	local home = workspace:FindFirstChild("Abdur") or workspace
	local vans = home:FindFirstChild("QuestVans")
	if not vans then
		local new = Instance.new("Folder")
		new.Name = "QuestVans"
		new.Parent = home
		return new
	end
	return vans
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

function QuestVan.Park(place: Place, paint: Color3): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local abdur = assets and assets:FindFirstChild("Abdur")
	local vehicles = abdur and abdur:FindFirstChild("Vehicles")
	local template = vehicles and vehicles:FindFirstChild("SwatVan")
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
		for _, name in { "LightLeft", "LightRight", "Livery", "PushBar", "Bar" } do
			local p = model:FindFirstChild(name)
			if p then
				p:Destroy()
			end
		end
		for _, name in { "Body", "Doors" } do
			local p = model:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				p.Color = paint
				p.Material = Enum.Material.SmoothPlastic
			end
		end
		local glass = model:FindFirstChild("Glass")
		if glass and glass:IsA("BasePart") then
			glass.Color = Color3.fromRGB(8, 8, 10)
			glass.Reflectance = 0.15
		end
		local _, size = model:GetBoundingBox()
		model:ScaleTo(LENGTH / size.Z)
	else
		model = Instance.new("Model")
		part(model, "Body", Vector3.new(8, 8, 20), CFrame.new(0, 5, 0), paint)
		model.WorldPivot = CFrame.new()
	end
	model.Name = "QuestVan"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for _, tag in CollectionService:GetTags(model) do
		CollectionService:RemoveTag(model, tag)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local box, size = model:GetBoundingBox()
	local pivot = model:GetPivot()
	-- Hazard lights on the back panel, just above the tail lights.
	local tail = model:FindFirstChild("Taillights")
	for _, s in { -1, 1 } do
		local cf = pivot * CFrame.new(s * size.X * 0.42, size.Y * 0.32, size.Z * 0.5 + 0.05)
		if tail and tail:IsA("BasePart") then
			local at = pivot:PointToObjectSpace(tail.Position)
			cf = pivot
				* CFrame.new(s * (tail.Size.X / 2 - 0.35), at.Y + tail.Size.Y / 2 + 0.35, at.Z + tail.Size.Z / 2 - 0.1)
		end
		part(model, "Blinker", Vector3.new(0.6, 0.4, 0.2), cf, Color3.fromRGB(255, 150, 20)).Material =
			Enum.Material.Neon
	end
	-- One box to bump into. Barrier: cars' bodywork, police casts and people all know it.
	local solid = part(model, "Solid", size, box, paint)
	solid.Transparency = 1
	solid.CanCollide, solid.CanQuery = true, true
	solid.CollisionGroup = CollisionGroups.Barrier
	model:PivotTo(CFrame.lookAt(place.at, place.at + place.dir) * CFrame.Angles(0, 0, place.roll or 0))
	CollectionService:AddTag(model, "QuestVan") -- people walk round it (Client/CityLife)
	model.Parent = folder()
	return model
end

-- Not needed any more: it stays parked until the player has driven off, then fades.
function QuestVan.Retire(van: Model?, player: Player)
	if not van then
		return
	end
	task.spawn(function()
		local at = van:GetPivot().Position
		for _ = 1, QuestConfig.Van.LeaveAfter do
			task.wait(1)
			local car = Contract.GetPlayerCar(player)
			local root = (car and car.PrimaryPart) or (player.Character and player.Character.PrimaryPart)
			if
				not player.Parent
				or not root
				or ((root.Position - at) * FLAT).Magnitude > QuestConfig.Van.LeaveRange
			then
				break
			end
		end
		FadeOut.Model(van)
	end)
end

return QuestVan
