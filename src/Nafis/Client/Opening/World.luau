--!strict
-- The opening's own road, on this client only: a four-lane night highway through a city, traffic
-- and police. Road pieces are recycled ahead of the car, so it never ends and never grows.
-- Places are (s, x): s studs along the road from the start, x studs right of the centre line.
-- `scale` slows everything here for slow motion; 0 stops it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarBuilder = require(ReplicatedStorage.Nafis.CarBuilder)
local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)
local Units = require(ReplicatedStorage.Shared.Units)

local World = {}
World.__index = World

World.LANES = { -21, -7, 7, 21 }
local SEGMENT, SEGMENTS, BEHIND = 256, 12, 2
local HALF = 38 -- road centre to barrier
local COLORS = {
	Color3.fromRGB(120, 120, 125), Color3.fromRGB(205, 205, 210), Color3.fromRGB(28, 28, 32),
	Color3.fromRGB(112, 30, 30), Color3.fromRGB(34, 54, 104), Color3.fromRGB(150, 142, 120),
}
local SIZES = {
	Sedan = Vector3.new(7, 2.6, 14), Hatchback = Vector3.new(6.8, 2.6, 12.5), SUV = Vector3.new(7.2, 3.4, 15.5),
	BoxTruck = Vector3.new(7.6, 4, 22), CityBus = Vector3.new(8, 5, 30),
}
World.HALF_WIDTH = { Sedan = 2.9, Hatchback = 2.8, SUV = 3, BoxTruck = 3.8, CityBus = 4 }
World.HALF_LENGTH = { Sedan = 7, Hatchback = 6.5, SUV = 7.8, BoxTruck = 11, CityBus = 15 }

export type Car = {
	kind: string, police: boolean, model: Model, root: BasePart, rootAt: CFrame, box: BasePart?, boxAt: CFrame?,
	s: number, x: number, v: number, wantX: number, wantV: number, sway: number, live: boolean, passed: boolean, tag: string?,
}

local random = Random.new()

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function World.new(origin: CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "OpeningWorld"
	folder.Parent = workspace
	local self = setmetatable({
		origin = origin, folder = folder, segments = {}, cars = {} :: { Car }, pool = {} :: { Car }, scale = 1, first = -BEHIND, time = 0,
	}, World) :: any
	for i = 0, SEGMENTS - 1 do
		local model = self:Segment(i)
		model.Parent = folder
		table.insert(self.segments, { model = model, index = i - BEHIND })
		self:Put(self.segments[#self.segments])
		task.wait()
	end
	return self
end

function World:At(s: number, x: number, y: number?): CFrame
	return self.origin * CFrame.new(x, y or 0, -s)
end

function World:Where(position: Vector3): (number, number)
	local p = self.origin:PointToObjectSpace(position)
	return -p.Z, p.X
end

-- One 256-stud piece, its start at the model's pivot.
function World:Segment(seed: number): Model
	local rng = Random.new(41 + seed)
	local m = Instance.new("Model")
	local mid = -SEGMENT / 2
	local deck = part(m, Vector3.new(HALF * 2 + 4, 3, SEGMENT), CFrame.new(0, -1.5, mid), Color3.fromRGB(40, 41, 46), Enum.Material.Asphalt)
	deck.CanCollide, deck.CanQuery, deck.Reflectance = true, true, 0.04
	CollectionService:AddTag(deck, "Road")
	for _, x in { -28.6, 28.6 } do
		part(m, Vector3.new(0.7, 0.08, SEGMENT), CFrame.new(x, 0.03, mid), Color3.fromRGB(235, 235, 235), Enum.Material.SmoothPlastic)
	end
	for _, x in { -14, 0, 14 } do
		for k = 0, 5 do
			part(m, Vector3.new(0.6, 0.08, 15), CFrame.new(x, 0.03, -(k + 0.5) * SEGMENT / 6), Color3.fromRGB(235, 235, 235), Enum.Material.SmoothPlastic)
		end
	end
	for _, side in { -1, 1 } do
		local wall = part(m, Vector3.new(2, 4, SEGMENT), CFrame.new(side * HALF, 2, mid), Color3.fromRGB(120, 121, 126), Enum.Material.Concrete)
		wall.CanCollide, wall.CanTouch, wall.CollisionGroup = true, true, CollisionGroups.Barrier
		CollectionService:AddTag(wall, "Barrier")
		for k = 0, 7 do
			part(m, Vector3.new(0.12, 0.35, 0.8), CFrame.new(side * (HALF - 1.05), 2.6, -(k + 0.5) * 32), Color3.fromRGB(255, 120, 40), Enum.Material.Neon)
		end
		-- Lamp: pole, arm, warm head.
		local z = if side < 0 then -64 else -192
		part(m, Vector3.new(0.7, 30, 0.7), CFrame.new(side * (HALF + 1.5), 15, z), Color3.fromRGB(60, 62, 68), Enum.Material.Metal)
		part(m, Vector3.new(14, 0.5, 0.5), CFrame.new(side * (HALF - 5), 30, z), Color3.fromRGB(60, 62, 68), Enum.Material.Metal)
		local head = part(m, Vector3.new(4.5, 0.35, 1.6), CFrame.new(side * (HALF - 11), 29.7, z), Color3.fromRGB(255, 214, 160), Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face, light.Range, light.Angle, light.Brightness = Enum.NormalId.Bottom, 60, 130, 3.2
		light.Color, light.Shadows, light.Parent = Color3.fromRGB(255, 200, 140), false, head
		-- The city beyond the wall.
		for k = 1, 3 do
			local w, h = rng:NextNumber(46, 84), rng:NextNumber(70, 260)
			local at = CFrame.new(side * (rng:NextNumber(95, 230) + w / 2), h / 2 - 40, -(k - 0.5) * SEGMENT / 3)
			part(m, Vector3.new(w, h, w * 0.8), at, Color3.fromRGB(20, 23, 34):Lerp(Color3.fromRGB(44, 44, 58), rng:NextNumber()), Enum.Material.SmoothPlastic)
			local warm = if rng:NextNumber() < 0.7 then Color3.fromRGB(255, 204, 128) else Color3.fromRGB(150, 196, 255)
			for _ = 1, 5 do
				-- Lit floors on the face that looks at the road.
				local long = rng:NextNumber(0.2, 0.75) * w * 0.8
				part(m, Vector3.new(0.3, 1.5, long), at * CFrame.new(-side * (w / 2 + 0.1), rng:NextNumber(-0.15, 0.46) * h, rng:NextNumber(-0.1, 0.1) * w), warm:Lerp(Color3.new(), rng:NextNumber(0.35, 0.7)), Enum.Material.Neon)
			end
		end
	end
	-- A sign bridge every fourth piece.
	if seed % 4 == 2 then
		for _, x in { -HALF - 1, HALF + 1 } do
			part(m, Vector3.new(1.4, 26, 1.4), CFrame.new(x, 13, -30), Color3.fromRGB(90, 92, 98), Enum.Material.Metal)
		end
		part(m, Vector3.new(HALF * 2 + 4, 1.6, 1.6), CFrame.new(0, 26, -30), Color3.fromRGB(90, 92, 98), Enum.Material.Metal)
		local names = { "DOWNTOWN", "HARBOR TUNNEL", "AIRPORT" }
		for i, x in { -17, 17 } do
			local sign = part(m, Vector3.new(24, 9, 0.4), CFrame.new(x, 23, -28.8), Color3.fromRGB(12, 92, 58), Enum.Material.SmoothPlastic)
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.Brightness = Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 20, 0, 0.9
			gui.Parent = sign
			local text = Instance.new("TextLabel")
			text.Size, text.BackgroundTransparency, text.TextScaled = UDim2.fromScale(1, 1), 1, true
			text.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
			text.TextColor3, text.Text = Color3.new(1, 1, 1), names[(seed // 4 + i) % #names + 1] .. "\n" .. (if i == 1 then "↑      ↑" else "EXIT ONLY  ↗")
			text.Parent = gui
		end
	end
	m.WorldPivot = CFrame.new()
	return m
end

function World:Put(segment: any)
	segment.model:PivotTo(self:At(segment.index * SEGMENT, 0))
end

-- Keeps road under and ahead of `s`; at most one piece moves a frame.
function World:Road(s: number)
	local first = math.floor(s / SEGMENT) - BEHIND
	for _, segment in self.segments do
		if segment.index < first then
			segment.index += SEGMENTS
			self:Put(segment)
			return
		end
	end
end

local function rooted(model: Model, road: CFrame): (BasePart, CFrame, BasePart?, CFrame?)
	for _, d in model:GetDescendants() do
		if d:IsA("LinearVelocity") or d:IsA("AlignOrientation") then
			d:Destroy()
		end
	end
	local root = model.PrimaryPart :: BasePart
	root.Anchored = true
	local box = model:FindFirstChild("Hitbox")
	if box and box:IsA("BasePart") then
		for _, joint in box:GetChildren() do
			if joint:IsA("WeldConstraint") then
				joint:Destroy()
			end
		end
		box.Anchored = true
		return root, road:ToObjectSpace(root.CFrame), box, road:ToObjectSpace(box.CFrame)
	end
	return root, road:ToObjectSpace(root.CFrame), nil, nil
end

function World:Build(kind: string): Car?
	local road = self:At(-4000, 0)
	local model: Model
	local police = kind == "Police"
	if police then
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local skin = assets and assets:FindFirstChild("Abdur")
		skin = skin and skin:FindFirstChild("Vehicles")
		skin = skin and (skin:FindFirstChild("PoliceInterceptor") or skin:FindFirstChild("PoliceCruiser"))
		if not skin or not skin:IsA("Model") then
			return nil
		end
		model = skin:Clone()
		local box, size = model:GetBoundingBox()
		model:PivotTo(road * (box * CFrame.new(0, -size.Y / 2, 0)):Inverse() * model:GetPivot())
		local root = Instance.new("Part")
		root.Name, root.Size, root.Transparency = "Chassis", Vector3.new(6, 2, 14), 1
		root.CanCollide, root.CanTouch, root.CanQuery, root.Anchored = false, false, false, true
		root.CFrame, root.Parent = road * CFrame.new(0, 1.4, 0), model
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d ~= root then
				d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, true
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = root, d, d
				d.Anchored = false
				if d.Name == "LightLeft" or d.Name == "LightRight" then
					local glow = Instance.new("PointLight")
					glow.Name, glow.Brightness, glow.Range, glow.Shadows = "Glow", 2.2, 22, false
					glow.Parent = d
				end
			end
		end
		model.PrimaryPart = root
	else
		model = CarBuilder.BuildTrafficCar(road, SIZES[kind], COLORS[random:NextInteger(1, #COLORS)], kind)
	end
	local root, rootAt, box, boxAt = rooted(model, road)
	model:SetAttribute("Speed", 0)
	model.Parent = self.folder
	CollectionService:AddTag(model, if police then "PoliceCar" else "TrafficCar")
	return {
		kind = kind, police = police, model = model, root = root, rootAt = rootAt, box = box, boxAt = boxAt,
		s = -4000, x = 0, v = 0, wantX = 0, wantV = 0, sway = random:NextNumber(0, 6), live = false, passed = false,
	}
end

-- Builds cars ahead of time, so nothing hitches mid-chase.
function World:Warm(kinds: { [string]: number })
	for kind, count in kinds do
		for _ = 1, count do
			local car = self:Build(kind)
			if car then
				table.insert(self.pool, car)
			end
			task.wait()
		end
	end
end

function World:Add(kind: string, s: number, x: number, mph: number, tag: string?): Car?
	local car: Car? = nil
	for i, c in self.pool do
		if c.kind == kind then
			car = table.remove(self.pool, i)
			break
		end
	end
	car = car or self:Build(kind)
	if not car then
		return nil
	end
	car.s, car.x, car.wantX, car.tag = s, x, x, tag
	car.v = Units.MphToStudsPerSecond(mph)
	car.wantV, car.live, car.passed = car.v, true, false
	car.model:SetAttribute("Speed", car.v)
	car.model:SetAttribute("Braking", nil)
	table.insert(self.cars, car)
	self:Pose(car)
	return car
end

function World:Remove(car: Car)
	local i = table.find(self.cars, car)
	if i then
		table.remove(self.cars, i)
	end
	car.live, car.s, car.v = false, -4000 - 60 * #self.pool, 0
	car.model:SetAttribute("Speed", 0)
	self:Pose(car)
	table.insert(self.pool, car)
end

function World:Clear(keepPolice: boolean?)
	for i = #self.cars, 1, -1 do
		if not (keepPolice and self.cars[i].police) then
			self:Remove(self.cars[i])
		end
	end
end

function World:Pose(car: Car)
	local yaw = math.clamp((car.x - car.wantX) * 0.02, -0.12, 0.12)
	local pose = self:At(car.s, car.x) * CFrame.Angles(0, yaw, 0)
	car.root.CFrame = pose * car.rootAt
	if car.box and car.boxAt then
		car.box.CFrame = pose * car.boxAt
	end
end

function World:Step(dt: number, playerS: number)
	dt *= self.scale
	self:Road(playerS)
	if dt <= 0 then
		return
	end
	self.time += dt
	for i = #self.cars, 1, -1 do
		local car = self.cars[i]
		local before = car.v
		car.v += math.clamp(car.wantV - car.v, -70 * dt, 55 * dt)
		if math.abs(before - car.v) > 0.05 then
			car.model:SetAttribute("Speed", car.v)
			car.model:SetAttribute("Braking", car.v < before - 0.2 or nil)
		end
		car.s += car.v * dt
		car.x += (car.wantX - car.x) * math.min(dt * (if car.police then 1.7 else 1.1), 1)
		self:Pose(car)
		if not car.police and car.s < playerS - 260 then
			self:Remove(car)
		end
	end
end

function World:Destroy()
	self.folder:Destroy()
	table.clear(self.cars)
	table.clear(self.pool)
end

return World
