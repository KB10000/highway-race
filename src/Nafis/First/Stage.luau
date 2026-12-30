--!strict
-- The 3D loading scene: a real place high above the map, on this client only. The game's own Zed drives
-- between two lorries on the game's own highway, and the world runs at a few per cent of its real speed.
-- ONE clock (sim, in world seconds) places everything: Stage:Pose(sim). Wheels turn by distance / radius,
-- axles kick over the joints in the deck, the body answers, spray and flames run on the same slowed clock.
-- The camera lives on its own (real) time and leans with the mouse, a finger or the right stick.
local Workspace = game:GetService("Workspace")

local M = {}
M.__index = M

local HOME = Vector3.new(0, 2600, 0) -- far above the city; close enough to the origin for steady numbers
local SLOW = 0.034 -- the world's speed while a shot is on
local RUN_UP = 0.45 -- world seconds at full speed behind the dark, so that spray and smoke are in the air
local BLOB, SMOKE = "rbxassetid://135146667687631", "rbxassetid://139581885575793"
local FLAME, DROP = "rbxassetid://137505138877120", "rbxassetid://135486676175478"
local GOLD, ROOF = Color3.fromRGB(206, 160, 48), Color3.fromRGB(14, 14, 16)
local JOINT = 64 -- studs between the joints of the deck
local rgb, rad, sin, cos, exp, clamp = Color3.fromRGB, math.rad, math.sin, math.cos, math.exp, math.clamp

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function part(parent: Instance, name: string, size: Vector3, colour: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = name, size, colour, material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function still(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") or d:IsA("Light") then
			d:Destroy()
		end
	end
end

-- Vehicles ------------------------------------------------------------------------------
-- pieces: { part, offset in the body's frame }. wheels: { at, front, radius, roll = {..}, still = {..} }.

type Bit = { p: BasePart, at: CFrame }
type Wheel = { at: Vector3, front: boolean, roll: { Bit }, still: { Bit } }
type Car = { body: { Bit }, wheels: { Wheel }, radius: number, base: number, soft: number, shadow: BasePart? }

local function shadow(parent: Instance, x: number, z: number, strength: number): BasePart
	local p = part(parent, "Shadow", Vector3.new(x, 0.02, z), Color3.new(), Enum.Material.SmoothPlastic)
	p.Transparency, p.CastShadow = 1, false
	local d = Instance.new("Decal")
	d.Face, d.Texture, d.Transparency, d.Color3 = Enum.NormalId.Top, BLOB, 1 - strength, Color3.new()
	d.Parent = p
	return p
end

local SKIP = { "^Needle", "^Pedal", "^Handbrake", "^Nitro", "^Shifter", "^CentreScreen", "^HatchInner", "^ReverseLights", "^HighBeam" }

-- The seated driver: dark jacket, gloves and a full helmet, both hands on the wheel.
local function driver(parent: Instance, rig: any, body: { Bit })
	local d = rig.Driver
	local wheel = rig.Pivots.SteeringWheel.At
	local function add(name: string, size: Vector3, at: CFrame, colour: Color3, shape: Enum.PartType?, material: Enum.Material?)
		local p = part(parent, name, size, colour, material or Enum.Material.Fabric, shape)
		p.CastShadow = false
		table.insert(body, { p = p, at = at })
		return p
	end
	local function limb(a: Vector3, b: Vector3, thick: number, colour: Color3)
		add("Arm", Vector3.new((b - a).Magnitude + thick * 0.5, thick, thick), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, rad(90), 0), colour, Enum.PartType.Cylinder)
	end
	local head = Vector3.new(d.Hip.X, d.HeadY, d.Hip.Z + 0.12)
	local chest = Vector3.new(d.Hip.X, (d.Hip.Y + d.HeadY) / 2 - 0.1, d.Hip.Z + 0.16)
	local jacket, glove = rgb(24, 25, 30), rgb(12, 12, 14)
	add("Chest", Vector3.new(1.35, 1.35, 0.72), CFrame.new(chest) * CFrame.Angles(rad(8), 0, 0), jacket)
	local helmet = add("Helmet", Vector3.new(0.98, 0.98, 0.98), CFrame.new(head), rgb(30, 31, 36), Enum.PartType.Ball, Enum.Material.SmoothPlastic)
	helmet.Reflectance = 0.12
	local visor = add("Visor", Vector3.new(0.84, 0.34, 0.6), CFrame.new(head + Vector3.new(0, 0.05, -0.26)), rgb(8, 9, 12), nil, Enum.Material.Glass)
	visor.Reflectance = 0.35
	for _, side in { -1, 1 } do
		local shoulder = chest + Vector3.new(side * 0.68, 0.42, -0.05)
		local grip = wheel + Vector3.new(side * 0.66, 0.2, 0.1)
		local elbow = (shoulder + grip) / 2 + Vector3.new(side * 0.12, -0.42, 0.05)
		limb(shoulder, elbow, 0.36, jacket)
		limb(elbow, grip, 0.3, jacket)
		add("Hand", Vector3.new(0.32, 0.32, 0.32), CFrame.new(grip), glove, Enum.PartType.Ball)
	end
end

local function hero(parent: Instance, assets: Instance, rigs: Instance): (Car?, any)
	local source = assets:FindFirstChild("Vehicles") and (assets :: any).Vehicles:FindFirstChild("NissonZed")
	local ok, rig = pcall(function()
		return require(rigs:WaitForChild("NissonZed", 5) :: ModuleScript) :: any
	end)
	if not source or not ok then
		return nil, nil
	end
	local car = source:Clone()
	still(car)
	for _, d in car:GetDescendants() do
		for _, tag in d:GetTags() do
			d:RemoveTag(tag) -- no other script takes this one for a car of the game
		end
	end
	local origin: CFrame = car:GetPivot()
	local wheelOf: { [string]: { any } } = {}
	local out: Car = { body = {}, wheels = {}, radius = rig.TyreRadius, base = rig.WheelBase, soft = 1, shadow = nil }
	for key, w in rig.Wheels do
		local wheel: Wheel = { at = rig.Pivots["Wheel_" .. key].At, front = key:sub(1, 1) == "F", roll = {}, still = {} }
		table.insert(out.wheels, wheel)
		for _, name in w.Roll do
			wheelOf[name] = { wheel, wheel.roll }
		end
		for _, name in w.Still do
			wheelOf[name] = { wheel, wheel.still }
		end
	end
	local k = rig.Paint.Tone
	local coats = assets:FindFirstChild("ZedCoat")
	for _, p in car:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local drop = false
		for _, pattern in SKIP do
			drop = drop or p.Name:find(pattern) ~= nil
		end
		if drop then
			p:Destroy()
			continue
		end
		local at = origin:ToObjectSpace(p.CFrame)
		local on = wheelOf[p.Name]
		if on then
			table.insert(on[2], { p = p, at = CFrame.new(-on[1].at) * at })
		else
			table.insert(out.body, { p = p, at = at })
		end
		local skin = p:FindFirstChildOfClass("SurfaceAppearance")
		if table.find(rig.Paint.To, p.Name) then
			p.Color = GOLD
			if skin then
				skin.Color = Color3.new(GOLD.R ^ k, GOLD.G ^ k, GOLD.B ^ k)
			end
		elseif p.Name == "Roof" then
			p.Color = ROOF
		elseif skin and p.Name:find("^Rim_") then
			skin.Color = rgb(38, 39, 43)
		elseif skin and p.Name:find("^Caliper_") then
			skin.Color = rgb(255, 40, 30)
		end
		local coat = coats and coats:FindFirstChild("Coat_" .. p.Name)
		if coat and coat:IsA("BasePart") then
			local c = coat:Clone()
			c.Name = "Coat"
			c.Anchored, c.Material, c.Color, c.Reflectance, c.Transparency = true, Enum.Material.SmoothPlastic, Color3.new(), 1, 0.74
			c.Parent = parent
			table.insert(out.body, { p = c, at = at * CFrame.new(coat:GetAttribute("Offset") or Vector3.zero) })
		end
	end
	for _, name in { "DRL", "Low", "Running" } do
		local lamp = rig.Lamps[name]
		for _, partName in lamp.Parts do
			local p = car:FindFirstChild(partName)
			if p and p:IsA("BasePart") then
				local skin = p:FindFirstChildOfClass("SurfaceAppearance")
				if skin then
					skin:Destroy()
				end
				p.Material, p.Color = Enum.Material.Neon, lamp.Colour
			end
		end
	end
	driver(car, rig, out.body)
	car.Name = "Zed"
	car.Parent = parent
	return out, rig
end

local function lorry(parent: Instance, source: Instance, axles: { number }, colour: Color3): Car
	local model = source:Clone() :: Model
	still(model)
	local origin = model:GetPivot()
	local out: Car = { body = {}, wheels = {}, radius = 1.6, base = 14, soft = 0.5, shadow = nil }
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			if p.Name == "Wheels" or p.Name == "Rims" then
				p:Destroy() -- one piece for all axles: it cannot turn. Our own wheels below can.
			else
				if p.Name == "Body" then
					p.Color, p.Reflectance = colour, 0.12
				end
				table.insert(out.body, { p = p, at = origin:ToObjectSpace(p.CFrame) })
			end
		end
	end
	for i, z in axles do
		for _, side in { -1, 1 } do
			local w: Wheel = { at = Vector3.new(side * 2.9, 1.6, z), front = i == 1, roll = {}, still = {} }
			local function add(name: string, size: Vector3, at: CFrame, c: Color3, material: Enum.Material)
				local p = part(model, name, size, c, material, Enum.PartType.Cylinder)
				table.insert(w.roll, { p = p, at = at })
			end
			add("Tyre", Vector3.new(1.3, 3.2, 3.2), CFrame.new(), rgb(21, 21, 23), Enum.Material.Rubber)
			add("Tread", Vector3.new(0.9, 3.26, 3.26), CFrame.new(), rgb(15, 15, 16), Enum.Material.Rubber)
			add("Rim", Vector3.new(1.34, 1.95, 1.95), CFrame.new(), rgb(150, 153, 160), Enum.Material.Metal)
			add("Dish", Vector3.new(1.37, 1.55, 1.55), CFrame.new(), rgb(96, 98, 104), Enum.Material.Metal)
			add("Hub", Vector3.new(1.62, 0.62, 0.62), CFrame.new(), rgb(170, 173, 180), Enum.Material.Metal)
			for n = 0, 4 do
				local a = n * math.pi * 2 / 5
				add("Hole", Vector3.new(1.4, 0.36, 0.36), CFrame.new(0, cos(a) * 0.54, sin(a) * 0.54), rgb(10, 10, 11), Enum.Material.SmoothPlastic)
			end
			table.insert(out.wheels, w)
		end
	end
	model.Parent = parent
	return out
end

-- Effects -------------------------------------------------------------------------------

local function seq(...: number): NumberSequence
	local v, keys = { ... }, {}
	for i = 1, #v, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(v[i], v[i + 1]))
	end
	return NumberSequence.new(keys)
end

type Source = { p: BasePart, at: CFrame, car: number, e: { ParticleEmitter }, rate: { number } }

-- Water thrown up behind a tyre. The drops leave with most of the car's speed and the air takes it from
-- them; the finer they are, the sooner.
local function spray(parent: Instance, speed: number, wide: number, amount: number): (BasePart, { ParticleEmitter }, { number })
	local p = part(parent, "Spray", Vector3.new(wide, 0.2, 0.4), Color3.new(), Enum.Material.SmoothPlastic)
	p.Transparency, p.CastShadow = 1, false
	local mist = Instance.new("ParticleEmitter")
	mist.Texture, mist.FlipbookLayout = SMOKE, Enum.ParticleFlipbookLayout.Grid4x4
	mist.FlipbookMode, mist.FlipbookStartRandom = Enum.ParticleFlipbookMode.OneShot, false
	mist.EmissionDirection = Enum.NormalId.Front
	mist.Speed, mist.Drag, mist.SpreadAngle = NumberRange.new(speed * 0.55, speed * 0.85), 5, Vector2.new(9, 7)
	mist.Acceleration = Vector3.new(0, 16, 0)
	mist.Lifetime = NumberRange.new(0.28, 0.55)
	mist.Size, mist.Transparency = seq(0, 0.5, 0.25, 1.9, 1, 5), seq(0, 1, 0.06, 0.8, 0.4, 0.9, 1, 1)
	mist.Rotation, mist.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
	mist.Color, mist.LightInfluence, mist.LightEmission = ColorSequence.new(rgb(214, 210, 222)), 0.9, 0.12
	local drops = Instance.new("ParticleEmitter")
	drops.Texture, drops.Orientation = DROP, Enum.ParticleOrientation.VelocityParallel
	drops.EmissionDirection = Enum.NormalId.Front
	drops.Speed, drops.Drag, drops.SpreadAngle = NumberRange.new(speed * 0.6, speed * 0.98), 1.6, Vector2.new(13, 9)
	drops.Acceleration = Vector3.new(0, -90, 0)
	drops.Lifetime = NumberRange.new(0.14, 0.32)
	drops.Size, drops.Squash = seq(0, 0.10, 1, 0.07), seq(0, 1.4, 1, 1)
	drops.Transparency = seq(0, 0.25, 0.7, 0.35, 1, 1)
	drops.Color, drops.LightInfluence, drops.LightEmission = ColorSequence.new(rgb(255, 236, 214)), 0.5, 0.5
	for _, e in { mist, drops } do
		e.Rate, e.Parent = 0, p
	end
	return p, { mist, drops }, { 60 * amount, 150 * amount }
end

function M:Effects(rig: any)
	local fx = self.Folder
	self.Sources = {} :: { Source }
	local function put(car: number, at: Vector3, speed: number, wide: number, amount: number)
		local p, e, rate = spray(fx, speed, wide, amount * self.Quality)
		table.insert(self.Sources, { p = p, at = CFrame.new(at) * CFrame.Angles(rad(17), 0, 0), car = car, e = e, rate = rate })
	end
	for _, side in { -1, 1 } do
		put(1, Vector3.new(side * 3.1, 0.45, 6.5), self.Cars[1].speed, 1, 0.8)
		put(2, Vector3.new(side * 2.9, 0.5, 11.2), self.Cars[2].speed, 1.2, 1.1)
		put(3, Vector3.new(side * 2.9, 0.5, 8.4), self.Cars[3].speed, 1.2, 1)
	end
	put(2, Vector3.new(-2.9, 0.5, -8.2), self.Cars[2].speed, 1, 0.7)
	put(3, Vector3.new(2.9, 0.5, -6), self.Cars[3].speed, 1, 0.7)
	-- Exhaust: a breath of vapour all the time; flames when the driver lifts (self.Pops, world seconds).
	self.Pipes = {}
	for i, tip in rig.Exhaust.Tips do
		local p = part(fx, "Pipe", Vector3.new(0.2, 0.2, 0.2), Color3.new(), Enum.Material.SmoothPlastic)
		p.Transparency, p.CastShadow = 1, false
		local breath = Instance.new("ParticleEmitter")
		breath.Texture, breath.FlipbookLayout, breath.FlipbookMode = SMOKE, Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		breath.EmissionDirection = Enum.NormalId.Front
		breath.Speed, breath.Drag, breath.SpreadAngle = NumberRange.new(self.Cars[1].speed * 0.7, self.Cars[1].speed * 0.8), 7, Vector2.new(4, 4)
		breath.Lifetime, breath.Size = NumberRange.new(0.1, 0.2), seq(0, 0.3, 1, 1.7)
		breath.Transparency, breath.Color = seq(0, 0.86, 0.5, 0.93, 1, 1), ColorSequence.new(rgb(196, 200, 214))
		breath.Rotation, breath.LightInfluence, breath.Rate, breath.Parent = NumberRange.new(0, 360), 0.8, 0, p
		local flames = {}
		for n = 1, 2 do -- the white-hot core, and the orange that tears off it
			local f = Instance.new("ParticleEmitter")
			f.Texture, f.FlipbookLayout, f.FlipbookMode = FLAME, Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
			f.EmissionDirection = Enum.NormalId.Back
			f.LockedToPart = true
			f.Speed, f.Drag, f.SpreadAngle = if n == 1 then NumberRange.new(4, 10) else NumberRange.new(24, 62), 6, if n == 1 then Vector2.new(3, 3) else Vector2.new(9, 9)
			f.Lifetime = if n == 1 then NumberRange.new(0.045, 0.06) else NumberRange.new(0.06, 0.115)
			f.Size = if n == 1 then seq(0, 0.3, 0.3, 0.75, 1, 0.25) else seq(0, 0.4, 0.4, 1.35, 1, 1)
			f.Transparency = seq(0, 0.05, 0.6, 0.25, 1, 1)
			f.Color = if n == 1 then ColorSequence.new(rgb(255, 248, 226)) else ColorSequence.new(rgb(255, 208, 150), rgb(255, 118, 48))
			f.Rotation, f.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-200, 200)
			f.LightEmission, f.LightInfluence, f.Brightness, f.Rate, f.Parent = 1, 0, if n == 1 then 2.2 else 1.3, 0, p
			table.insert(flames, f)
		end
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Parent = rgb(255, 150, 70), 13, 0, p
		self.Pipes[i] = { p = p, at = CFrame.new(tip), breath = breath, flames = flames, light = light, late = (i - 1) * 0.011 }
	end
	-- Dust in the air between the camera and the cars.
	local air = part(fx, "Air", Vector3.new(26, 9, 60), Color3.new(), Enum.Material.SmoothPlastic)
	air.Transparency, air.CastShadow = 1, false
	local dust = Instance.new("ParticleEmitter")
	dust.Texture, dust.Rate, dust.Shape = BLOB, 0, Enum.ParticleEmitterShape.Box
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	dust.Lifetime, dust.Speed, dust.Size = NumberRange.new(6, 9), NumberRange.new(0.05, 0.25), seq(0, 0.05, 1, 0.05)
	dust.Transparency, dust.LightEmission, dust.Color = seq(0, 1, 0.2, 0.45, 0.8, 0.45, 1, 1), 1, ColorSequence.new(rgb(255, 214, 160))
	dust.SpreadAngle, dust.Parent = Vector2.new(180, 180), air
	self.Air, self.Dust = air, dust
end

-- The place ------------------------------------------------------------------------------

local function world(folder: Instance, assets: any, quality: number): { any }
	local lamps = {}
	local function at(x: number, y: number, z: number, turn: number?): CFrame
		return CFrame.new(HOME + Vector3.new(x, y, z)) * CFrame.Angles(0, turn or 0, 0)
	end
	local function copy(source: Instance?, cf: CFrame, scale: number?): Model?
		if not source or not source:IsA("Model") then
			return nil
		end
		local m = source:Clone()
		still(m)
		if scale then
			m:ScaleTo(scale)
		end
		m:PivotTo(cf)
		m.Parent = folder
		return m
	end
	for i = -2, 1 do
		copy(assets.HighwayHD:FindFirstChild("HwDeck"), at(0, -1, i * 256))
		for _, side in { -1, 1 } do
			copy(assets.HighwayHD:FindFirstChild("HwBarrier"), at(side * 36.6, 0, i * 256))
		end
	end
	-- A damp road: a clear film that only gives back the light.
	for i = -2, 1 do
		local film = part(folder, "Film", Vector3.new(72, 0.02, 256), rgb(10, 10, 13), Enum.Material.SmoothPlastic)
		film.Reflectance, film.Transparency, film.CastShadow, film.CFrame = 1, 0.86, false, at(0, 0.02, i * 256)
	end
	for i = -7, 5 do
		for _, side in { -1, 1 } do
			local z = i * 52 + (if side > 0 then 26 else 0)
			local pole = copy(assets.Highway:FindFirstChild("LightPole"), at(side * 38, 0, z, if side > 0 then 0 else math.pi))
			local lamp = pole and pole:FindFirstChild("Lamp", true)
			if lamp and lamp:IsA("BasePart") then
				lamp.Material, lamp.Color = Enum.Material.Neon, rgb(255, 196, 128)
				local s = Instance.new("SpotLight")
				s.Face, s.Angle, s.Range, s.Brightness, s.Color = Enum.NormalId.Bottom, 118, 58, 2.6, rgb(255, 178, 104)
				s.Shadows = false
				s.Parent = lamp
				table.insert(lamps, s)
			end
		end
	end
	-- Ground, so that nobody looks down on the city below, and a skyline in the haze.
	local ground = part(folder, "Ground", Vector3.new(2040, 4, 2040), rgb(22, 20, 28), Enum.Material.SmoothPlastic)
	ground.CFrame, ground.CastShadow = at(0, -26, 0), false
	local r = Random.new(5)
	local names = { "Slab", "Twist", "Drum", "Spire", "Needle", "Obelisk" }
	for i = 1, if quality < 1 then 14 else 26 do
		local side = if i % 2 == 0 then 1 else -1
		local z = -960 + (i / 26) * 1900
		copy(assets.Skyline:FindFirstChild(names[r:NextInteger(1, #names)]), at(side * r:NextNumber(250, 720), -26, z, r:NextNumber(0, 6)), r:NextNumber(0.13, 0.3))
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Position.Y > HOME.Y + 40 then
			d.CastShadow = false
		end
	end
	return lamps
end

-- Building it all. `quality`: 1 on a computer, less on a phone.
function M.Build(assets: any, rigs: Instance, quality: number): any
	local folder = Instance.new("Folder")
	folder.Name = "LoadingStage"
	local self = setmetatable({ Folder = folder, Quality = quality }, M) :: any
	local zed, rig = hero(folder, assets, rigs)
	if not zed then
		folder:Destroy()
		return nil
	end
	-- speed: studs a second (4 studs = 1 metre); at: where on the road at sim 0; x: across the road.
	self.Cars = {
		{ car = zed, speed = 197, pull = 26, at = 0, x = 0, seed = 1 },
		{ car = lorry(folder, assets.Traffic.OilTanker, { -9.6, 5.9, 9.6 }, rgb(196, 200, 208)), speed = 108, pull = 0, at = 21, x = 10.5, seed = 2 },
		{ car = lorry(folder, assets.Traffic.BoxTruck, { -7.4, 6.8 }, rgb(214, 216, 220)), speed = 116, pull = 0, at = -3, x = -10.6, seed = 3 },
	}
	for _, c in self.Cars do
		local long = if c.seed == 1 then 18.5 else 25
		c.car.shadow = shadow(folder, if c.seed == 1 then 9.6 else 10.5, long, 0.9)
		for _, w in c.car.wheels do
			local s = shadow(folder, 2.1, 3.4, 0.95)
			table.insert(w.still, { p = s, at = CFrame.new(0, -w.at.Y - 0.055, 0) })
		end
	end
	self.Lamps = world(folder, assets, quality)
	self.Pops = { 0.155, 0.171, 0.262 }
	self:Effects(rig)
	-- Headlights
	self.Beams = {}
	for _, side in { -1, 1 } do
		local a = part(folder, "Beam", Vector3.new(0.2, 0.2, 0.2), Color3.new(), Enum.Material.SmoothPlastic)
		a.Transparency, a.CastShadow = 1, false
		local s = Instance.new("SpotLight")
		s.Face, s.Angle, s.Range, s.Brightness, s.Color, s.Shadows, s.Parent = Enum.NormalId.Front, 70, 60, 3, rgb(255, 244, 226), quality >= 1, a
		table.insert(self.Beams, { p = a, at = CFrame.new(side * 2.45, 2.6, -8.6) * CFrame.Angles(rad(-6), 0, 0) })
	end
	self.Parts, self.Frames = {}, {}
	return self
end

-- One moment. ---------------------------------------------------------------------------

-- How high a wheel stands over the joint at `s` studs along the road.
local function kick(s: number): number
	local d = (s + JOINT / 2) % JOINT - JOINT / 2
	return 0.075 * exp(-(d / 1.7) ^ 2)
end

-- What the body makes of a kick `t` world seconds ago.
local function answer(t: number, soft: number): number
	return if t <= 0 then 0 else exp(-t * 5) * sin(t * 13 * (0.6 + 0.4 * soft))
end

function M:Along(i: number, sim: number): number
	local c = self.Cars[i]
	return c.at + c.speed * sim + 0.5 * c.pull * sim * sim
end

function M:Pose(sim: number)
	local parts, frames, n = self.Parts, self.Frames, 0
	local function set(p: BasePart, cf: CFrame)
		n += 1
		parts[n], frames[n] = p, cf
	end
	self.Where = {}
	for i, c in self.Cars do
		local car: Car = c.car
		local s = self:Along(i, sim)
		local v = c.speed + c.pull * sim
		-- The Zed is on its way through a small correction; the lorries hold their lanes.
		local sway = if i == 1 then sin(sim * 9 + 0.4) else sin(sim * 3 + c.seed) * 0.25
		local x = c.x + sway * (if i == 1 then 0.42 else 0.3)
		local yaw = if i == 1 then -cos(sim * 9 + 0.4) * 0.42 * 9 / v else 0
		local steer = if i == 1 then sin(sim * 9 + 0.4) * rad(3.2) else 0 -- against the way it is swinging
		local roll = if i == 1 then sin(sim * 9 - 0.2) * rad(1.5) else sway * rad(1.1)
		local heave, pitch = 0, if i == 1 then rad(0.75) else 0 -- pulling: the nose stands a little high
		for _, front in { true, false } do
			local axle = s + (if front then car.base / 2 else -car.base / 2)
			local ago = (axle % JOINT) / v
			local a = answer(ago, car.soft) * 0.09
			heave += a / 2
			pitch += (if front then a else -a) / car.base
		end
		heave += math.noise(s * 0.07, c.seed) * 0.03
		local ground = CFrame.new(HOME + Vector3.new(x, 0.115, -s)) * CFrame.Angles(0, yaw, 0)
		local body = ground * CFrame.new(0, 1.2 + heave, 0) * CFrame.Angles(pitch, 0, roll) * CFrame.new(0, -1.2, 0)
		self.Where[i] = body
		for _, b in car.body do
			set(b.p, body * b.at)
		end
		if car.shadow then
			set(car.shadow, ground * CFrame.new(0, -0.07, 0))
		end
		for _, w in car.wheels do
			local up = kick(s - w.at.Z)
			local hub = ground * CFrame.new(w.at.X, w.at.Y + up, w.at.Z) * CFrame.Angles(0, if w.front then steer else 0, 0)
			local turn = hub * CFrame.Angles(-(s / car.radius) % (math.pi * 2), 0, 0)
			for _, b in w.roll do
				set(b.p, turn * b.at)
			end
			for _, b in w.still do
				set(b.p, hub * b.at)
			end
		end
	end
	for _, src in self.Sources do
		set(src.p, self.Where[src.car] * src.at)
	end
	for _, pipe in self.Pipes do
		set(pipe.p, self.Where[1] * pipe.at)
		local glow = 0
		for _, pop in self.Pops do
			local t = sim - pop - pipe.late
			if t > 0 then
				glow = math.max(glow, clamp(t / 0.006, 0, 1) * exp(-t / 0.03))
			end
		end
		pipe.light.Brightness = glow * 5
	end
	for _, b in self.Beams do
		set(b.p, self.Where[1] * b.at)
	end
	set(self.Air, CFrame.new(HOME + Vector3.new(-3, 4, -self:Along(1, sim) - 8)))
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The effects run on the same clock: `speed` is the world's speed right now.
function M:Effect(speed: number, before: number, now: number)
	for _, src in self.Sources do
		for i, e in src.e do
			e.TimeScale, e.Rate = speed, src.rate[i]
		end
	end
	for _, pipe in self.Pipes do
		pipe.breath.TimeScale, pipe.breath.Rate = speed, 70
		for n, f in pipe.flames do
			f.TimeScale = speed
			for _, pop in self.Pops do
				local t = pop + pipe.late
				if before < t and now >= t and now - before < 0.02 then
					f:Emit(if n == 1 then 5 else 9)
				end
			end
		end
	end
end

function M:Clear()
	for _, d in self.Folder:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d:Clear()
		end
	end
end

function M:Destroy()
	self.Folder:Destroy()
end

-- The camera ------------------------------------------------------------------------------
-- Every shot: from sim `sim`, camera and target in the Zed's own frame (level: it does not roll with it).
type Shot = { sim: number, length: number, from: { Vector3 }, look: { Vector3 }, fov: { number }, lean: Vector2, up: number }
M.Shots = {
	-- low in front of the nose, the tanker towering beside it
	{ sim = 0, length = 9, from = { Vector3.new(-7.6, 1.5, -14.5), Vector3.new(-5.2, 2.3, -17.5) }, look = { Vector3.new(0.6, 2.2, -2.5), Vector3.new(1, 2.4, -3) }, fov = { 46, 42 }, lean = Vector2.new(5.5, 3), up = 7.5 },
	-- beside the front wheel, in the gap
	{ sim = 0.05, length = 8, from = { Vector3.new(-8.2, 1.7, -8.8), Vector3.new(-8, 1.25, -5.6) }, look = { Vector3.new(-2.6, 1.7, -3.4), Vector3.new(-2.4, 1.9, 0.4) }, fov = { 50, 47 }, lean = Vector2.new(4.5, 2.5), up = 8 },
	-- behind it: spray, breath, and the flames when the driver lifts
	{ sim = 0.1, length = 9, from = { Vector3.new(6.4, 1.6, 19), Vector3.new(3.2, 2.6, 16.5) }, look = { Vector3.new(0, 2, 5), Vector3.new(0, 2.2, 4) }, fov = { 46, 43 }, lean = Vector2.new(5, 2.8), up = 7.5 },
} :: { Shot }

function M:View(shot: Shot, t: number, sim: number, lean: Vector2): (CFrame, number)
	local k = smooth(t / shot.length * 0.86 + 0.07)
	local base = CFrame.new(HOME + Vector3.new(0, 0, -self:Along(1, sim)))
	local from, look = shot.from[1]:Lerp(shot.from[2], k), shot.look[1]:Lerp(shot.look[2], k)
	-- a breath of the operator's hand, then the player's own look round the moment
	from += Vector3.new(sin(t * 0.7) * 0.05, sin(t * 0.9 + 1) * 0.035, 0)
	local away = from - look
	local turned = CFrame.Angles(0, rad(-lean.X * shot.lean.X), 0) * away
	local side = Vector3.new(0, 1, 0):Cross(turned).Unit
	turned = CFrame.fromAxisAngle(side, rad(-lean.Y * shot.lean.Y)) * turned
	from = look + turned + side * (lean.X * 0.3) + Vector3.new(0, lean.Y * 0.15, 0)
	from = Vector3.new(from.X, math.max(from.Y, 0.55), from.Z)
	-- tilted up a little: the cars stand below the title, the sky behind it
	return CFrame.lookAt((base * CFrame.new(from)).Position, (base * CFrame.new(look)).Position) * CFrame.Angles(rad(shot.up), 0, 0), mix(shot.fov[1], shot.fov[2], k)
end

-- The light of the hour (StageShow borrows it from the server's day and gives it back). -----------------

M.LOOK = {
	ClockTime = 17.62, GeographicLatitude = -10, Brightness = 2.6, ExposureCompensation = 0.12, ShadowSoftness = 0.2,
	Ambient = rgb(52, 46, 66), OutdoorAmbient = rgb(92, 78, 104), EnvironmentDiffuseScale = 0.7, EnvironmentSpecularScale = 1,
	ColorShift_Top = rgb(255, 176, 104), ColorShift_Bottom = rgb(0, 0, 0), GlobalShadows = true, FogEnd = 100000,
} :: { [string]: any }
M.AIR = { Density = 0.36, Offset = 0.1, Color = rgb(226, 160, 128), Decay = rgb(96, 58, 92), Glare = 0.4, Haze = 2.6 } :: { [string]: any }

-- Less work for a machine that cannot keep up.
function M:Lighter()
	for _, src in self.Sources do
		for i, rate in src.rate do
			src.rate[i] = rate * 0.4
		end
	end
	for _, d in self.Folder:GetDescendants() do
		if d:IsA("SpotLight") then
			d.Shadows = false
		end
	end
	for i, s in self.Lamps do
		s.Enabled = i % 2 == 0
	end
end

M.SLOW, M.RUN_UP = SLOW, RUN_UP

return M
