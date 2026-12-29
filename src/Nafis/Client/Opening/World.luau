--!strict
-- The opening's traffic and police, on this client only, on the game's real roads.
-- Places are (s, x): s studs along the route from the start, x studs right of the centre line.
-- `scale` slows everything here for slow motion; 0 stops it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarBuilder = require(ReplicatedStorage.Nafis.CarBuilder)
local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)
local Units = require(ReplicatedStorage.Shared.Units)

local World = {}
World.__index = World

World.LANES = { -21, -7, 7, 21 }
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
	kind: string, police: boolean, parked: boolean?, model: Model, root: BasePart, rootAt: CFrame, box: BasePart?, boxAt: CFrame?,
	s: number, x: number, v: number, wantX: number, wantV: number, flash: any, sway: number, live: boolean, passed: boolean, tag: string?, beam: any,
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

-- The two trucks of the film are seen from an arm's length away: running lights, reflective tape,
-- rails, mud flaps and a rear step, all inside the width the plain truck already has.
local function dressTruck(model: Model, road: CFrame)
	local body = model.PrimaryPart
	local box, size = model:GetBoundingBox()
	if not body then
		return
	end
	local mid = road * CFrame.new(0, 0, road:PointToObjectSpace(box.Position).Z)
	local function add(w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, material: Enum.Material)
		local p = part(model, Vector3.new(w, h, d), mid * CFrame.new(x, y, z), color, material)
		p.Name, p.Massless, p.Anchored = "Dress", true, false
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = body, p, p
	end
	local AMBER, RED, STEEL, DARK = Color3.fromRGB(255, 112, 14), Color3.fromRGB(255, 40, 30), Color3.fromRGB(92, 95, 102), Color3.fromRGB(18, 18, 20)
	local half, long, top = size.X / 2 - 0.55, size.Z, size.Y
	for _, side in { -1, 1 } do
		for k = 0, 4 do
			add(0.1, 0.24, 0.5, side * half, top * 0.94, -long * 0.08 + k * long * 0.135, AMBER, Enum.Material.Neon)
			add(0.1, 0.28, long * 0.062, side * half, top * 0.29, -long * 0.08 + k * long * 0.135, if k % 2 == 0 then RED else Color3.fromRGB(168, 170, 176), Enum.Material.SmoothPlastic)
		end
		add(0.16, 0.22, long * 0.6, side * half, top * 0.325, long * 0.17, STEEL, Enum.Material.Metal)
		add(0.16, 0.22, long * 0.6, side * half, top * 0.97, long * 0.17, STEEL, Enum.Material.Metal)
		add(1.7, 1.5, 0.12, side * (half - 1), 1.15, long * 0.41, DARK, Enum.Material.Rubber)
		add(0.5, 0.5, 0.12, side * (half - 0.4), top * 0.24, long / 2 + 0.02, RED, Enum.Material.Neon)
		add(0.2, top * 0.6, 0.16, side * (half - 0.25), top * 0.63, long / 2 + 0.02, STEEL, Enum.Material.Metal)
	end
	for k = -1, 1 do
		add(0.6, 0.2, 0.12, k * 1.1, top * 0.965, long / 2 + 0.02, RED, Enum.Material.Neon)
	end
	add(half * 2 - 1, 0.3, 0.7, 0, 1.5, long / 2 + 0.2, STEEL, Enum.Material.DiamondPlate)
end

-- `route`: { points = { Vector3 } every `step` studs, marks } from Server/PrologueRoute.
function World.new(route: any)
	local folder = Instance.new("Folder")
	folder.Name = "OpeningWorld"
	folder.Parent = workspace
	local points: { Vector3 } = route.points
	local dirs = table.create(#points, Vector3.zAxis)
	for i in points do
		local a, z = points[math.max(i - 1, 1)], points[math.min(i + 1, #points)]
		dirs[i] = (z - a).Unit
	end
	local self = setmetatable({
		folder = folder, cars = {} :: { Car }, pool = {} :: { Car }, flying = {} :: { any }, scale = 1, time = 0,
		points = points, dirs = dirs, step = route.step, marks = route.marks, hint = 0,
	}, World) :: any
	-- The road's edge where the real barrier has a gap (exits, junctions): solid, right beside us only.
	self.rails = {}
	for _, side in { -1, 1 } do
		local rail = part(folder, Vector3.new(1.5, 12, 150), CFrame.new(0, -500, 0), Color3.new(), Enum.Material.SmoothPlastic)
		rail.Transparency, rail.CanCollide, rail.CanTouch, rail.CollisionGroup = 1, true, true, CollisionGroups.Barrier
		CollectionService:AddTag(rail, "Barrier")
		self.rails[side] = rail
	end
	return self
end

local function place(self: any, s: number): (Vector3, Vector3)
	local n = #self.points
	local f = s / self.step + 1
	local i = math.clamp(math.floor(f), 1, n - 1)
	local k = f - i
	if k < 0 or k > 1 then -- before the start or past the end: straight on
		local e = if k < 0 then 1 else n
		return self.points[e] + self.dirs[e] * (s - (e - 1) * self.step), self.dirs[e]
	end
	return self.points[i]:Lerp(self.points[i + 1], k), self.dirs[i]:Lerp(self.dirs[i + 1], k).Unit
end

function World:At(s: number, x: number, y: number?): CFrame
	local p, d = place(self, s)
	return CFrame.lookAt(p, p + d) * CFrame.new(x, y or 0, 0)
end

-- Direction of travel.
function World:Dir(s: number): Vector3
	local _, d = place(self, s)
	return d
end

-- (s, x) of a position on the road, looked for near the last one asked about (`hint`).
function World:Where(position: Vector3): (number, number)
	local best, bestD = 1, math.huge
	local mid = math.floor(self.hint / self.step) + 1
	for i = math.max(mid - 30, 1), math.min(mid + 60, #self.points) do
		local d = self.points[i] - position
		local flat = d.X * d.X + d.Z * d.Z
		if flat < bestD then
			best, bestD = i, flat
		end
	end
	local rel = position - self.points[best]
	local dir = self.dirs[best]
	local s = (best - 1) * self.step + rel:Dot(dir)
	self.hint = s
	return s, rel:Dot(dir:Cross(Vector3.yAxis).Unit)
end

-- How far from the centre a car may drive here, and the lanes.
function World:Half(s: number): number
	local m = self.marks
	if s < m.exit then
		return 31
	elseif s < m.down then
		return 8
	elseif s < m.drift then
		return 21
	elseif s < m.avenue then
		return 9
	end
	return 15
end
local FREEWAY, AVENUE = { -20, -7, 7, 20 }, { -14, 0, 14 }
function World:Lanes(s: number): { number }
	return if s < self.marks.down then World.LANES elseif s < self.marks.avenue then FREEWAY else AVENUE
end
-- Room for traffic here? Not on the ramp or through the slide.
function World:Open(s: number): boolean
	local m = self.marks
	return s < m.exit - 350 or s > m.down + 420 and s < m.drift - 420 or s > m.avenue + 380 and s < m.plaza - 520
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
 -- One millimetre inset per edge at 0.28 m/stud. Applied once on build.
 local inset=2*.001/.28
 box.Size-=Vector3.new(inset,0,inset)
		return root, road:ToObjectSpace(root.CFrame), box, road:ToObjectSpace(box.CFrame)
	end
	return root, road:ToObjectSpace(root.CFrame), nil, nil
end

function World:Build(kind: string): Car?
	local road = self:At(-4000, 0)
	local model: Model
	local police=kind=="Police" or kind=="PoliceSUV" or kind=="PoliceInterceptor" or kind=="ArmyTruck" or kind=="SwatVan" or kind=="ArmyTank"
	if police then
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local skin = assets and assets:FindFirstChild("Abdur")
		skin = skin and skin:FindFirstChild("Vehicles")
		skin = skin and (skin:FindFirstChild(if kind=="Police" then "PoliceCruiser" else kind) or skin:FindFirstChild("PoliceCruiser"))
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
				if kind=="Police" and (d.Name == "Body" or d.Name == "DoorSkins") then -- black on black is no car at all at night
					d.Color, d.Reflectance = if d.Name == "DoorSkins" then Color3.fromRGB(104, 107, 114) else Color3.fromRGB(26, 28, 36), 0.06
				end
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = root, d, d
				d.Anchored = false
				if d.Name == "LightLeft" or d.Name == "LightRight" then
					local glow = Instance.new("PointLight")
					glow.Name, glow.Brightness, glow.Range, glow.Shadows = "Glow", 1.8, 30, false
					glow.Parent = d
				end
			end
		end
		model.PrimaryPart = root
	else
		model = CarBuilder.BuildTrafficCar(road, SIZES[kind], COLORS[random:NextInteger(1, #COLORS)], kind)
		if kind == "BoxTruck" then
			dressTruck(model, road)
		end
	end
	local flash: any = nil
	if police then
		local a, b = model:FindFirstChild("LightLeft", true), model:FindFirstChild("LightRight", true)
		flash = { a and a:FindFirstChild("Glow"), b and b:FindFirstChild("Glow") }
	end
	if police then
		-- As solid as everybody else (it was a ghost to our bumper before).
		local solid = part(model, Vector3.new(7.5, 3.4, 20.6), road * CFrame.new(0, 2.2, 0), Color3.new(), Enum.Material.SmoothPlastic)
		solid.Name, solid.Transparency = "Hitbox", 1
		solid.CustomPhysicalProperties = PhysicalProperties.new(1, 0.05, 0, 100, 1)
		solid.CollisionGroup, solid.CanQuery = CollisionGroups.Skin, true
	end
	local root, rootAt, box, boxAt = rooted(model, road)
	model:SetAttribute("Speed", 0)
	model.Parent = self.folder
	CollectionService:AddTag(model, if police then "PoliceCar" else "TrafficCar")
	return {
		kind = kind, police = police, model = model, root = root, rootAt = rootAt, box = box, boxAt = boxAt,
		flash = flash, s = -4000, x = 0, v = 0, wantX = 0, wantV = 0, sway = random:NextNumber(0, 6), live = false, passed = false,
	}
end

-- Builds cars ahead of time, so nothing hitches mid-chase.
function World:Warm(kinds: { [string]: number })
	for kind, count in kinds do
		for n = 1, count do
			local car = self:Build(kind)
			if car then
				table.insert(self.pool, car)
			end
			if n % 3 == 0 then -- (on the black: nobody sees a frame go missing)
				task.wait()
			end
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
	if car.police then
 for _,p in car.model:GetDescendants() do if p:IsA("BasePart") then p.LocalTransparencyModifier=0 end end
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
	if car.police and car.box then
		car.box.CanCollide, car.box.CanTouch = false, false
	end
	car.parked = nil
	car.live, car.s, car.v = false, -4000 - 60 * #self.pool, 0
	car.model:SetAttribute("Speed", 0)
	self:Pose(car)
	table.insert(self.pool, car)
end

-- Hit so hard that it is nobody's car any more: it burns, flies, tumbles and skids, then it is gone.
function World:Throw(car: Car, velocity: Vector3)
	local i = table.find(self.cars, car)
	if i then
		table.remove(self.cars, i)
	end
	if car.box then
		car.box.CanCollide, car.box.CanTouch = false, false
	end
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat, fire.Parent = 13, 8, car.root
	local smoke = Instance.new("Smoke")
	smoke.Color, smoke.Opacity, smoke.RiseVelocity, smoke.Size, smoke.Parent = Color3.fromRGB(26, 26, 28), 0.35, 7, 3, car.root
	car.model:SetAttribute("Braking", nil)
	table.insert(self.flying, {
		car = car, t = 0, at = car.root.CFrame * car.rootAt:Inverse(), velocity = velocity, looks = { fire, smoke },
		axis = Vector3.new(random:NextNumber(-1, -0.4), random:NextNumber(-0.7, 0.7), random:NextNumber(-0.8, 0.8)).Unit,
		spin = math.clamp(velocity.Magnitude * 0.035, 3, 9),
	})
end

function World:Fly(dt: number)
	for i = #self.flying, 1, -1 do
		local f = self.flying[i]
		f.t += dt
		if f.t > 3.4 or self.film then
			table.remove(self.flying, i)
			for _, look in f.looks do
				look:Destroy()
			end
			self:Remove(f.car)
			if f.car.box and not f.car.police then
				f.car.box.CanCollide, f.car.box.CanTouch = true, true
			end
			continue
		end
		local velocity = f.velocity - Vector3.new(0, 118 * dt, 0)
		local from = f.at.Position
		local to = from + velocity * dt
		local floor = f.floor or from.Y
		f.floor = floor
		if to.Y < floor and velocity.Y < 0 then -- the road: a heavy bounce, then it slides
			to = Vector3.new(to.X, floor, to.Z)
			velocity = Vector3.new(velocity.X * 0.72, -velocity.Y * 0.3, velocity.Z * 0.72)
			f.spin *= 0.55
			if velocity.Y < 9 then
				velocity *= Vector3.new(1, 0, 1)
			end
		end
		if to.Y <= floor + 0.05 then
			velocity *= 1 - math.min(dt * 1.5, 1)
		end
		f.velocity = velocity
		-- Round its own middle, not round its wheels.
		local middle = f.at * CFrame.new(0, 2.2, 0)
		local turned = CFrame.fromAxisAngle(f.at.RightVector * f.axis.X + Vector3.yAxis * f.axis.Y + f.at.LookVector * f.axis.Z, f.spin * dt) * middle.Rotation
		f.at = (CFrame.new(middle.Position + (to - from)) * turned) * CFrame.new(0, -2.2, 0)
		-- (the middle never sinks into the road, whichever way up the car is)
		local low = floor + 1.9 - (f.at * Vector3.new(0, 2.2, 0)).Y
		if low > 0 then
			f.at += Vector3.new(0, low, 0)
		end
		f.car.root.CFrame = f.at * f.car.rootAt
		if f.car.box and f.car.boxAt then
			f.car.box.CFrame = f.at * f.car.boxAt
		end
	end
end

function World:Clear(keepPolice: boolean?)
	for i = #self.cars, 1, -1 do
		if not (keepPolice and self.cars[i].police and not self.cars[i].parked) then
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
	self:Fly(dt)
	local m = self.marks
	local edge = if playerS < m.exit then 38.4 elseif playerS < m.turn then 60 elseif playerS < m.down then 30.5 elseif playerS < m.drift + 200 then 30.4 elseif playerS < m.avenue then 60 else 27
	for side, rail in self.rails do
		rail.CFrame = self:At(playerS + 40, side * edge, 5)
	end
	if dt <= 0 or self.film then
		return -- in a film the timeline places everything
	end
	self.time += dt
	for i = #self.cars, 1, -1 do
		local car = self.cars[i]
		if car.police and not car.parked then
			continue -- Opening/Cops drives them
		end
		if car.parked then
			if car.s < playerS - 260 then
				self:Remove(car)
			end
			continue
		end
		local before = car.v
		local want = car.wantV
		if not car.police then -- nobody drives into the car in front
			for _, c in self.cars do
				local gap = c.s - car.s
				if gap > 0 and gap < 44 and math.abs(c.x - car.x) < 6.5 and not c.police then
					want = math.min(want, c.v * (if gap < 26 then 0.9 else 1))
				end
			end
		end
		car.v += math.clamp(want - car.v, -70 * dt, 55 * dt)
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
	light.Range, light.Angle, light.Brightness, light.Shadows, light.Color, light.Face = 60, 34, 5, false, Color3.fromRGB(226, 238, 255), Enum.NormalId.Front
	light.Parent = lamp
	-- The pool of light on the road is its own lamp: a real beam does not reach that far.
	local pool = part(model, Vector3.new(1, 1, 1), model:GetPivot(), Color3.new(1, 1, 1), Enum.Material.Neon)
	pool.Transparency = 1
	local wash = Instance.new("SpotLight")
	wash.Range, wash.Angle, wash.Brightness, wash.Shadows, wash.Color, wash.Face = 56, 58, 1.7, false, Color3.fromRGB(226, 238, 255), Enum.NormalId.Bottom
	wash.Parent = pool
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = lamp, pool
	local beams: { Beam } = {}
	for i, wide in { 1, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4, 0.3, 0.2, 0.1 } do -- one inside the other: bright in the middle, soft at the edge
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1, beam.Width0, beam.Width1, beam.FaceCamera, beam.LightEmission = a, b, 1.4 * wide, 34 * wide, true, 1
		beam.Color, beam.Transparency, beam.ZOffset = ColorSequence.new(Color3.fromRGB(206, 224, 255)), NumberSequence.new(0.98, 0.996), i * 0.05
		beam.Parent = lamp
		beams[i] = beam
	end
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
		-- How hard its lamp shines: 1 as in the chase, more when it is hunting.
		Power = function(_: any, k: number)
			wash.Brightness, light.Brightness = 1.7 * k, 5 * k
			for _, beam in beams do
				beam.Enabled = k > 0
				beam.Transparency = NumberSequence.new(1 - math.min(0.022 * k, 0.09), 1 - math.min(0.005 * k * k, 0.035))
			end
		end,
		Remove = function()
			model:Destroy()
		end,
	}
end

-- Parked police across the road with one lane left open; returns the cars.
function World:Block(s: number, openLane: number): { Car }
	local list = {}
	for lane, x in self:Lanes(s) do
		if lane ~= openLane then
			local car = self:Add("Police", s + (lane % 2) * 7, x, 0, "block")
			if car then
				self:Set(car, car.s, x, 0, math.rad(if lane < openLane then 62 else -62))
				car.parked = true
				if car.box then
					car.box.CanCollide, car.box.CanTouch = true, true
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
