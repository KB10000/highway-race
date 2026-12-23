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
	Color3.fromRGB(120, 120, 125), Color3.fromRGB(138, 140, 148), Color3.fromRGB(28, 28, 32),
	Color3.fromRGB(112, 30, 30), Color3.fromRGB(34, 54, 104), Color3.fromRGB(150, 142, 120),
}
local SIZES = {
	Sedan = Vector3.new(7, 2.6, 14), Hatchback = Vector3.new(6.8, 2.6, 12.5), SUV = Vector3.new(7.2, 3.4, 15.5),
	BoxTruck = Vector3.new(7.6, 4, 22), CityBus = Vector3.new(8, 5, 30),
}
World.HALF_WIDTH = { Sedan = 2.9, Hatchback = 2.8, SUV = 3, BoxTruck = 3.8, CityBus = 4 }
World.HALF_LENGTH = { Sedan = 7, Hatchback = 6.5, SUV = 7.8, BoxTruck = 11, CityBus = 15 }

export type Car = {
	kind: string, police: boolean, parked: boolean?, wall: BasePart?, model: Model, root: BasePart, rootAt: CFrame, box: BasePart?, boxAt: CFrame?,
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
	self:Skyline()
	return self
end

function World:At(s: number, x: number, y: number?): CFrame
	return self.origin * CFrame.new(x, y or 0, -s)
end

function World:Where(position: Vector3): (number, number)
	local p = self.origin:PointToObjectSpace(position)
	return -p.Z, p.X
end

-- A copy of one of the game's own models (Assets/Nafis/<folder>/<name>), made cheap: nothing
-- collides, nothing casts. nil when it isn't there.
local function kit(parent: Instance, folder: string, name: string, at: CFrame, keep: { [string]: boolean }?): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local mine = assets and assets:FindFirstChild("Nafis")
	local shelf = mine and mine:FindFirstChild(folder)
	local source = shelf and shelf:FindFirstChild(name)
	if not source or not source:IsA("Model") then
		return nil
	end
	local m = source:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if keep and not keep[d.Name] then
				d:Destroy()
			else
				d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
			end
		end
	end
	m:PivotTo(at)
	m.Parent = parent
	return m
end

local WARM, COOL = Color3.fromRGB(255, 214, 158), Color3.fromRGB(190, 214, 255)
-- name, half depth towards the road, the parts worth keeping
local NEAR = { { "Tenement", 34 }, { "BillboardTower", 33 }, { "ArtDecoTower", 38 }, { "GlassTower", 40 }, { "Tenement", 34 }, { "GlassTower", 40 } }
local TALL = { { "OfficeTower", 47 }, { "HeroTower", 52 }, { "ArtDecoTower", 38 }, { "GlassTower", 40 } }
local PARTS: { [string]: { [string]: boolean } } = {
	OfficeTower = { Frame = true, Glass = true, Slabs = true, CeilingLights = true },
	HeroTower = { Piers = true, Podium = true, Setbacks = true, Spire = true, Windows = true },
}
local STREET = -40 -- the city's ground, below the raised highway

local function building(m: Model, rng: Random, name: string, at: CFrame)
	local tower = kit(m, "City", name, at, PARTS[name])
	if not tower then
		return
	end
	local tint = if rng:NextNumber() < 0.72 then WARM else COOL
	for _, d in tower:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Windows" or d.Name == "CeilingLights" then
				d.Material, d.Color, d.Transparency = Enum.Material.Neon, tint:Lerp(Color3.new(), rng:NextNumber(0.5, 0.8)), 0
			elseif d.Name:sub(1, 6) == "Screen" and d.Name ~= "ScreenFrames" or d.Name == "Ticker" then
				d.Material, d.Color = Enum.Material.Neon, Color3.fromHSV(rng:NextNumber(), 0.5, 0.3)
			elseif d.Name == "Glass" then
				d.Material, d.Color, d.Transparency, d.Reflectance = Enum.Material.SmoothPlastic, Color3.fromRGB(34, 46, 66), 0, 0.12
			end
		end
	end
	if name == "GlassTower" then
		for _ = 1, 16 do -- offices still at work
			local face = rng:NextInteger(0, 3)
			local long = rng:NextNumber(6, 30)
			part(m, Vector3.new(long, 3.2, 0.4), at * CFrame.Angles(0, face * math.pi / 2, 0) * CFrame.new(rng:NextNumber(-1, 1) * (30 - long / 2), rng:NextInteger(3, 24) * 10 + 4, 32.7), tint:Lerp(Color3.new(), rng:NextNumber(0.3, 0.65)), Enum.Material.Neon)
		end
	end
end

-- One 256-stud piece, its start at the model's pivot.
function World:Segment(seed: number): Model
	local rng = Random.new(41 + seed)
	local m = Instance.new("Model")
	local mid = -SEGMENT / 2
	local hd = kit(m, "HighwayHD", "HwDeck", CFrame.new(0, -1, mid))
	local deck = part(m, Vector3.new(HALF * 2 + 4, 3, SEGMENT), CFrame.new(0, if hd then -1.56 else -1.5, mid), Color3.fromRGB(40, 41, 46), Enum.Material.Asphalt)
	deck.CanCollide, deck.CanQuery = true, true
	CollectionService:AddTag(deck, "Road")
	if not hd then
		for _, x in { -28.6, 28.6 } do
			part(m, Vector3.new(0.7, 0.08, SEGMENT), CFrame.new(x, 0.03, mid), Color3.fromRGB(235, 235, 235), Enum.Material.SmoothPlastic)
		end
		for _, x in { -14, 0, 14 } do
			for k = 0, 5 do
				part(m, Vector3.new(0.6, 0.08, 15), CFrame.new(x, 0.03, -(k + 0.5) * SEGMENT / 6), Color3.fromRGB(235, 235, 235), Enum.Material.SmoothPlastic)
			end
		end
	end
	part(m, Vector3.new(1900, 1, SEGMENT), CFrame.new(0, STREET - 0.5, mid), Color3.fromRGB(30, 32, 40), Enum.Material.Asphalt)
	part(m, Vector3.new(HALF * 2 + 8, 5, SEGMENT), CFrame.new(0, -5.6, mid), Color3.fromRGB(70, 72, 78), Enum.Material.Concrete) -- the viaduct
	for _, side in { -1, 1 } do
		local solid = kit(m, "HighwayHD", "HwBarrier", CFrame.new(side * HALF, 0, mid))
		local wall = part(m, Vector3.new(2, 4, SEGMENT), CFrame.new(side * HALF, 2, mid), Color3.fromRGB(120, 121, 126), Enum.Material.Concrete)
		wall.CanCollide, wall.CanTouch, wall.CollisionGroup = true, true, CollisionGroups.Barrier
		wall.Transparency = if solid then 1 else 0
		CollectionService:AddTag(wall, "Barrier")
		for k = 0, 7 do
			part(m, Vector3.new(0.12, 0.3, 0.7), CFrame.new(side * (HALF - 1.05), 2.6, -(k + 0.5) * 32), Color3.fromRGB(230, 110, 40), Enum.Material.Neon)
		end
		-- Lamp: pole, arm, warm head.
		local z = if side < 0 then -64 else -192
		part(m, Vector3.new(0.7, 30, 0.7), CFrame.new(side * (HALF + 1.5), 15, z), Color3.fromRGB(60, 62, 68), Enum.Material.Metal)
		part(m, Vector3.new(14, 0.5, 0.5), CFrame.new(side * (HALF - 5), 30, z), Color3.fromRGB(60, 62, 68), Enum.Material.Metal)
		local head = part(m, Vector3.new(4.5, 0.35, 1.6), CFrame.new(side * (HALF - 11), 29.7, z), Color3.fromRGB(255, 214, 160), Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face, light.Range, light.Angle, light.Brightness = Enum.NormalId.Bottom, 60, 140, 2.6
		light.Color, light.Shadows, light.Parent = Color3.fromRGB(255, 214, 170), false, head
		-- The city beyond the wall: a street of blocks, taller ones behind.
		for k = 0, 1 do
			local pick = NEAR[rng:NextInteger(1, #NEAR)]
			building(m, rng, pick[1], CFrame.new(side * (rng:NextNumber(64, 84) + pick[2]), STREET, -(k + 0.5) * SEGMENT / 2) * CFrame.Angles(0, -side * math.pi / 2, 0))
		end
		local pick = TALL[rng:NextInteger(1, #TALL)]
		building(m, rng, pick[1], CFrame.new(side * (rng:NextNumber(200, 330) + pick[2]), STREET, rng:NextNumber(-200, -56)) * CFrame.Angles(0, -side * math.pi / 2, 0))
		for k = 0, 3 do -- street lamps down below
			part(m, Vector3.new(2.2, 0.8, 2.2), CFrame.new(side * 56, STREET + 24, -(k + 0.5) * 64), Color3.fromRGB(255, 190, 110), Enum.Material.Neon)
		end
	end
	-- A sign bridge every fourth piece.
	if seed % 4 == 2 then
		local bridge = Instance.new("Model") -- on its own, so a film can leave one out
		bridge.Name, bridge.WorldPivot, bridge.Parent = "Signs", CFrame.new(), m
		for _, x in { -HALF - 1, HALF + 1 } do
			part(bridge, Vector3.new(1.4, 26, 1.4), CFrame.new(x, 13, -30), Color3.fromRGB(90, 92, 98), Enum.Material.Metal)
		end
		part(bridge, Vector3.new(HALF * 2 + 4, 1.6, 1.6), CFrame.new(0, 26, -30), Color3.fromRGB(90, 92, 98), Enum.Material.Metal)
		local names = { "DOWNTOWN", "HARBOR TUNNEL", "AIRPORT" }
		for i, x in { -17, 17 } do
			local sign = part(bridge, Vector3.new(24, 9, 0.4), CFrame.new(x, 24.4, -28.8), Color3.fromRGB(12, 92, 58), Enum.Material.SmoothPlastic)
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
	local signs = m:FindFirstChild("Signs")
	if signs and signs:IsA("Model") then
		signs.WorldPivot = CFrame.new()
	end
	m.WorldPivot = CFrame.new()
	return m
end

function World:Put(segment: any)
	segment.model:PivotTo(self:At(segment.index * SEGMENT, 0))
	local signs = segment.signs or segment.model:FindFirstChild("Signs")
	if signs then
		segment.signs = signs
		signs:PivotTo(self:At(segment.index * SEGMENT, 0))
		signs.Parent = if segment.index == self.bare then nil else segment.model
	end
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
					glow.Name, glow.Brightness, glow.Range, glow.Shadows = "Glow", 1.2, 22, false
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
	if car.wall then
		car.wall:Destroy()
		car.wall = nil
	end
	car.parked = nil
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

-- Puts a car exactly here (films: places are worked out from the clock, nothing is simulated).
function World:Set(car: Car, s: number, x: number, v: number, yaw: number?)
	car.s, car.x, car.wantX, car.v, car.wantV = s, x, x, v, v
	self:Pose(car, yaw or 0)
end

function World:Pose(car: Car, turn: number?)
	local yaw = turn or math.clamp((car.x - car.wantX) * 0.02, -0.12, 0.12)
	local pose = self:At(car.s, car.x) * CFrame.Angles(0, yaw, 0)
	car.root.CFrame = pose * car.rootAt
	if car.box and car.boxAt then
		car.box.CFrame = pose * car.boxAt
	end
end

function World:Step(dt: number, playerS: number)
	dt *= self.scale
	self:Road(playerS)
	self:Far(playerS)
	if dt <= 0 or self.film then
		return -- in a film the timeline places everything
	end
	self.time += dt
	for i = #self.cars, 1, -1 do
		local car = self.cars[i]
		if car.parked then
			if car.s < playerS - 260 then
				self:Remove(car)
			end
			continue
		end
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

-- A second city far behind the first: tall, hazy, barely moving, so the road goes somewhere.
function World:Skyline()
	local rng = Random.new(77)
	local m = Instance.new("Model")
	for k = 0, 33 do
		local side = if k % 2 == 0 then -1 else 1
		local near = (k // 2) / 16 -- 0 straight ahead .. 1 far out to the side
		local w, h = rng:NextNumber(90, 190), rng:NextNumber(260, 620) * (1.15 - 0.45 * near)
		local at = CFrame.new(side * (70 + near * 1500 + rng:NextNumber(0, 60)), h / 2 - 60, -2100 - rng:NextNumber(0, 500) + near * 700)
		part(m, Vector3.new(w, h, 60), at, Color3.fromRGB(26, 32, 50), Enum.Material.SmoothPlastic)
		for _ = 1, 9 do
			local lit = if rng:NextNumber() < 0.75 then Color3.fromRGB(255, 206, 140) else Color3.fromRGB(140, 190, 255)
			part(m, Vector3.new(rng:NextNumber(0.1, 0.8) * w, 2.6, 0.5), at * CFrame.new(rng:NextNumber(-0.1, 0.1) * w, rng:NextNumber(-0.3, 0.47) * h, 30.4), lit:Lerp(Color3.new(), rng:NextNumber(0.3, 0.65)), Enum.Material.Neon)
		end
		if h > 480 then
			part(m, Vector3.new(4, 4, 4), at * CFrame.new(0, h / 2 + 4, 0), Color3.fromRGB(255, 40, 30), Enum.Material.Neon)
		end
	end
	m.WorldPivot = CFrame.new()
	m.Parent = self.folder
	self.skyline, self.skylineAt = m, -1e9
end

function World:Far(s: number)
	if math.abs(s - self.skylineAt) > 40 then
		self.skylineAt = s
		self.skyline:PivotTo(self:At(s, 0))
	end
end

-- A tunnel over the road from s0 to s1: walls, a lit ceiling, a mouth at each end.
function World:Tunnel(s0: number, s1: number): Model
	local m = Instance.new("Model")
	local long, mid = s1 - s0, (s0 + s1) / 2
	local tile, dark = Color3.fromRGB(150, 146, 128), Color3.fromRGB(52, 54, 60)
	local real = false
	for k = 0, math.ceil(long / 100) - 1 do
		local bore = kit(m, "Tunnel", "TunnelSegment", self:At(s0 + 50 + k * 100, 0))
		real = real or bore ~= nil
		local lights = bore and bore:FindFirstChild("Lights", true)
		if lights and lights:IsA("BasePart") then
			lights.Material, lights.Color = Enum.Material.Neon, Color3.fromRGB(255, 220, 160)
		end
	end
	for _, side in { -1, 1 } do
		if not real then
			part(m, Vector3.new(3, 19, long), self:At(mid, side * (HALF - 3), 9.5), tile, Enum.Material.SmoothPlastic).Reflectance = 0.06
		end
		part(m, Vector3.new(320, 90, long), self:At(mid, side * (HALF + 170), 40), Color3.fromRGB(26, 28, 34), Enum.Material.Concrete)
	end
	if not real then
		part(m, Vector3.new(HALF * 2, 3, long), self:At(mid, 0, 20.5), dark, Enum.Material.Concrete)
	end
	part(m, Vector3.new(HALF * 2 + 24, 58, long), self:At(mid, 0, 57), Color3.fromRGB(26, 28, 34), Enum.Material.Concrete)
	for s = s0 + 16, s1 - 8, 32 do
		for _, x in { -15, 15 } do
			local lamp = part(m, Vector3.new(2, 0.3, 13), self:At(s, x, if real then 24 else 18.8), Color3.fromRGB(255, 226, 176), Enum.Material.Neon)
			lamp.Transparency = if real then 1 else 0
			if (s - s0) % 64 < 32 then
				local light = Instance.new("SurfaceLight")
				light.Face, light.Range, light.Angle, light.Brightness = Enum.NormalId.Bottom, 34, 150, 0.55
				light.Color, light.Shadows, light.Parent = Color3.fromRGB(255, 214, 160), false, lamp
			end
		end
	end
	for _, s in { s0, s1 } do
		part(m, Vector3.new(HALF * 2 + 24, 6, 3), self:At(s, 0, 27), Color3.fromRGB(96, 98, 104), Enum.Material.Concrete)
		part(m, Vector3.new(HALF * 2 - 6, 0.5, 0.4), self:At(s, 0, 24.6) * CFrame.new(0, 0, if s == s0 then 1.8 else -1.8), Color3.fromRGB(255, 120, 40), Enum.Material.Neon)
	end
	m.Parent = self.folder
	return m
end

-- A road crossing overhead.
function World:Overpass(s: number): Model
	local m = Instance.new("Model")
	part(m, Vector3.new(420, 5, 46), self:At(s, 0, 27), Color3.fromRGB(74, 76, 82), Enum.Material.Concrete)
	for _, z in { -23, 23 } do
		part(m, Vector3.new(420, 4, 1.4), self:At(s, 0, 31) * CFrame.new(0, 0, z), Color3.fromRGB(100, 102, 108), Enum.Material.Concrete)
	end
	for _, x in { -HALF - 6, HALF + 6 } do
		part(m, Vector3.new(6, 25, 30), self:At(s, x, 12.5), Color3.fromRGB(84, 86, 92), Enum.Material.Concrete)
	end
	m.Parent = self.folder
	return m
end

-- Air support: the police helicopter with a searchlight that follows `aim`.
function World:Helicopter(): any
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local skin = assets and assets:FindFirstChild("Abdur")
	skin = skin and skin:FindFirstChild("Vehicles")
	skin = skin and skin:FindFirstChild("PoliceHelicopter")
	if not skin or not skin:IsA("Model") then
		return nil
	end
	local model = skin:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
		end
	end
	local rotor = model:FindFirstChild("Rotor")
	local lamp = part(model, Vector3.new(1, 1, 1), model:GetPivot(), Color3.new(1, 1, 1), Enum.Material.Neon)
	lamp.Transparency = 1
	local light = Instance.new("SpotLight")
	light.Range, light.Angle, light.Brightness, light.Shadows, light.Color, light.Face = 60, 34, 4.5, false, Color3.fromRGB(226, 238, 255), Enum.NormalId.Front
	light.Parent = lamp
	-- The pool of light on the road is its own lamp: a real beam does not reach that far.
	local pool = part(model, Vector3.new(1, 1, 1), model:GetPivot(), Color3.new(1, 1, 1), Enum.Material.Neon)
	pool.Transparency = 1
	local wash = Instance.new("SpotLight")
	wash.Range, wash.Angle, wash.Brightness, wash.Shadows, wash.Color, wash.Face = 52, 62, 2.6, false, Color3.fromRGB(226, 238, 255), Enum.NormalId.Bottom
	wash.Parent = pool
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = lamp, pool
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1, beam.Width0, beam.Width1, beam.FaceCamera, beam.LightEmission = a, b, 1, 26, true, 1
	beam.Color, beam.Transparency = ColorSequence.new(Color3.fromRGB(206, 224, 255)), NumberSequence.new(0.86, 0.97)
	beam.Parent = lamp
	model.Parent = self.folder
	local base = model:GetPivot()
	local rotorAt = if rotor and rotor:IsA("BasePart") then base:ToObjectSpace(rotor.CFrame) else nil
	return {
		model = model,
		Fly = function(_: any, at: Vector3, aim: Vector3, heading: Vector3)
			local flat = Vector3.new(heading.X, 0, heading.Z)
			local pose = CFrame.lookAt(at, at + flat.Unit) * CFrame.Angles(math.rad(-9), 0, 0)
			model:PivotTo(pose)
			if rotorAt and rotor then
				(rotor :: BasePart).CFrame = pose * rotorAt * CFrame.Angles(0, os.clock() * 34, 0)
			end
			lamp.CFrame = CFrame.lookAt(pose * Vector3.new(0, -3, -4), aim)
			pool.CFrame = CFrame.new(aim + Vector3.new(0, 40, 0))
			b.Position = Vector3.new(0, -39, 0)
		end,
		Remove = function()
			model:Destroy()
		end,
	}
end

-- Parked police across the road with one lane left open; returns the cars.
function World:Block(s: number, openLane: number): { Car }
	local list = {}
	for lane, x in World.LANES do
		if lane ~= openLane then
			local car = self:Add("Police", s + (lane % 2) * 7, x, 0, "block")
			if car then
				self:Set(car, car.s, x, 0, math.rad(if lane < openLane then 62 else -62))
				car.parked = true
				if car.box == nil then
					-- Chasing police are ghosts to our bumper; a roadblock is not.
					local box = part(car.model, Vector3.new(6.4, 3.4, 15), car.root.CFrame, Color3.new(), Enum.Material.SmoothPlastic)
					box.Name, box.Transparency, box.CanCollide, box.CanTouch = "Hitbox", 1, true, true
					box.CollisionGroup = CollisionGroups.Skin
					car.wall = box
				end
				table.insert(list, car)
			end
		end
	end
	return list
end

function World:Destroy()
	self.folder:Destroy()
	table.clear(self.cars)
	table.clear(self.pool)
end

return World
