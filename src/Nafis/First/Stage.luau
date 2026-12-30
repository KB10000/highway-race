--!strict
-- The 3D loading scenes: real places high above the map, on this client only, with the game's own cars.
-- A scene (StageScenes) says who drives how (StageMoves), where, in what light and from which camera; this
-- file builds it and puts every part in its place for one moment: Stage:Pose(sim, speed).
-- ONE clock (sim, world seconds) for everything: wheels turn by distance / radius, axles kick over the
-- joints, the body answers, police light sweeps, effects run on the same number (StageEffects, or the
-- studio's VFX system). The camera has its own, real time (StageShow).
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Effects = require(script.Parent:WaitForChild("StageEffects")) :: any
local Driver = require(script.Parent:WaitForChild("StageDriver")) :: any
local Frame = require(script.Parent:WaitForChild("StageFrame")) :: any
local Moves = require(script.Parent:WaitForChild("StageMoves")) :: any

local M = {}
M.__index = M

local HOME = Vector3.new(0, 2600, 0) -- far above the city; close enough to the origin for steady numbers
M.HOME, M.SLOW = HOME, 0.034 -- SLOW: the world's speed while a shot is on
local RIDE = 0.115 -- a car's origin over the road surface: the tyres just touch it
local rgb, rad, sin, cos = Color3.fromRGB, math.rad, math.sin, math.cos

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

-- Building blocks (the scenes use them too: Kit) -------------------------------------------------------

local Kit = {}
M.Kit = Kit

function Kit.Part(parent: Instance, name: string, size: Vector3, colour: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = name, size, colour, material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local part = Kit.Part

function Kit.At(x: number, y: number, z: number, turn: number?): CFrame
	return CFrame.new(HOME + Vector3.new(x, y, z)) * CFrame.Angles(0, turn or 0, 0)
end

local function still(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") or d:IsA("Light") or d:IsA("BillboardGui") then
			d:Destroy()
		end
		for _, tag in d:GetTags() do
			d:RemoveTag(tag) -- no other script takes a copy for something of the game
		end
	end
end

function Kit.Copy(folder: Instance, source: Instance?, cf: CFrame, scale: number?): Model?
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

function Kit.Lamp(at: Instance, colour: Color3, range: number, bright: number, angle: number?, shadows: boolean?): Light
	local l: any = Instance.new(if angle then "SpotLight" else "PointLight")
	if angle then
		l.Angle, l.Face = angle, Enum.NormalId.Bottom
	end
	l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = colour, range, bright, shadows == true, at
	return l
end

-- A soft patch of light lying on the road.
function Kit.Glow(folder: Instance, cf: CFrame, x: number, z: number, colour: Color3, clear: number)
	local p = part(folder, "Glow", Vector3.new(x, 0.02, z), colour, Enum.Material.SmoothPlastic)
	p.Transparency, p.CastShadow, p.CFrame = 1, false, cf
	local d = Instance.new("Decal")
	d.Face, d.Texture, d.Transparency, d.Color3, d.Parent = Enum.NormalId.Top, Effects.SOFT, clear, colour, p
end

-- Lit windows: the city's towers carry their windows as one mesh of panes.
function Kit.Windows(model: Model?, colour: Color3)
	local w = model and model:FindFirstChild("CityWindows", true)
	if w and w:IsA("BasePart") then
		local skin = w:FindFirstChildOfClass("SurfaceAppearance")
		if skin then
			skin:Destroy()
		end
		w.Material, w.Color, w.CastShadow = Enum.Material.Neon, colour, false
	end
end

-- Vehicles ---------------------------------------------------------------------------------------------

type Bit = { p: BasePart, at: CFrame, loose: boolean? } -- loose: somebody sitting in it, who sways a little
type Wheel = { at: Vector3, front: boolean, roll: { Bit }, still: { Bit } }
type Car = { body: { Bit }, wheels: { Wheel }, radius: number, soft: number, shadow: BasePart?, rig: any, size: Vector3, beacon: any?, seat: Vector3?, core: BasePart?, brakes: { BasePart }? }

local function shadow(parent: Instance, x: number, z: number, strength: number, picture: string?): BasePart
	local p = part(parent, "Shadow", Vector3.new(x, 0.02, z), Color3.new(), Enum.Material.SmoothPlastic)
	p.Transparency, p.CastShadow = 1, false
	local d = Instance.new("Decal")
	d.Face, d.Texture, d.Transparency, d.Color3, d.Parent = Enum.NormalId.Top, picture or Effects.BLOB, 1 - strength, Color3.new(), p
	return p
end

-- Small inside parts nobody sees through the glass at this distance.
local SKIP = { "^Needle", "^Pedal", "^Handbrake", "^Nitro", "^Shifter", "^CentreScreen", "^HatchInner", "Reverse", "^HighBeam", "^Shadow$", "^DoorDetail", "^Screens" }

-- The light of the instruments: without it the cabin is a black hole behind the glass.
local function cabinLight(parent: Instance, wheel: Vector3, body: { Bit })
	local glow = part(parent, "CabinLight", Vector3.new(0.1, 0.1, 0.1), Color3.new(), Enum.Material.SmoothPlastic)
	glow.Transparency, glow.CastShadow = 1, false
	Kit.Lamp(glow, rgb(190, 206, 255), 5, 1.2)
	table.insert(body, { p = glow, at = CFrame.new(wheel + Vector3.new(0.2, 0.35, 0.5)) })
end

-- Whoever drives if the player's avatar is not to be had: dark jacket, gloves and a full helmet, both hands on the wheel.
local function driver(parent: Instance, hip: Vector3, headY: number, wheel: Vector3, body: { Bit })
	local function add(name: string, size: Vector3, at: CFrame, colour: Color3, shape: Enum.PartType?, material: Enum.Material?): Part
		local p = part(parent, name, size, colour, material or Enum.Material.Fabric, shape)
		p.CastShadow = false
		table.insert(body, { p = p, at = at, loose = true })
		return p
	end
	local function limb(a: Vector3, b: Vector3, thick: number, colour: Color3)
		add("Arm", Vector3.new((b - a).Magnitude + thick * 0.5, thick, thick), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, rad(90), 0), colour, Enum.PartType.Cylinder)
	end
	local head = Vector3.new(hip.X, headY, hip.Z + 0.12)
	local chest = Vector3.new(hip.X, (hip.Y + headY) / 2 - 0.1, hip.Z + 0.16)
	local jacket, glove = rgb(44, 46, 54), rgb(20, 20, 23)
	add("Chest", Vector3.new(1.35, 1.35, 0.72), CFrame.new(chest) * CFrame.Angles(rad(8), 0, 0), jacket)
	add("Helmet", Vector3.new(0.98, 0.98, 0.98), CFrame.new(head), rgb(198, 200, 206), Enum.PartType.Ball, Enum.Material.SmoothPlastic).Reflectance = 0.08
	add("Visor", Vector3.new(0.84, 0.34, 0.6), CFrame.new(head + Vector3.new(0, 0.05, -0.26)), rgb(8, 9, 12), nil, Enum.Material.SmoothPlastic).Reflectance = 0.3
	for _, side in { -1, 1 } do
		local shoulder = chest + Vector3.new(side * 0.68, 0.42, -0.05)
		local grip = wheel + Vector3.new(side * 0.66, 0.2, 0.1)
		local elbow = (shoulder + grip) / 2 + Vector3.new(side * 0.12, -0.42, 0.05)
		limb(shoulder, elbow, 0.36, jacket)
		limb(elbow, grip, 0.3, jacket)
		add("Hand", Vector3.new(0.32, 0.32, 0.32), CFrame.new(grip), glove, Enum.PartType.Ball)
	end
	cabinLight(parent, wheel, body)
end

-- A car of the game with a rig (Shared/Rigs): the rebuilt ones.
local function rigged(parent: Instance, assets: any, rigs: Instance, o: any, who: Model?): Car?
	local source = assets.Vehicles:FindFirstChild(o.name)
	local code = rigs:FindFirstChild(o.name)
	if not source or not code then
		return nil
	end
	local ok, rig = pcall(require, code :: ModuleScript)
	if not ok then
		return nil
	end
	rig = rig :: any
	local car = source:Clone()
	still(car)
	local origin: CFrame = car:GetPivot()
	local out: Car = { body = {}, wheels = {}, radius = rig.TyreRadius, soft = 1, shadow = nil, rig = rig, size = car:GetExtentsSize() }
	local wheelOf: { [string]: { any } } = {}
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
	local shell = car:FindFirstChild(rig.Paint.From) :: BasePart
	local was, paint, tone = shell.Color, o.paint or shell.Color, rig.Paint.Tone
	local skinned = {}
	for _, name in rig.Paint.To do
		skinned[name] = true
	end
	local coats = if o.name == "NissonZed" then assets:FindFirstChild("ZedCoat") else nil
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
		if skinned[p.Name] then
			p.Color = paint
			if skin then
				skin.Color = Color3.new(paint.R ^ tone, paint.G ^ tone, paint.B ^ tone)
			end
		elseif p.Name == "Roof" and o.name == "NissonZed" then
			p.Color = rig.RoofColour
		elseif not skin and p.Color == was then
			p.Color, p.Reflectance = paint, 0.2 -- bodywork of the cars without a painted texture
		elseif p.Name:find("^Rim_") then
			-- light enough to read the spokes against the arch
			if skin then
				skin.Color = o.rims or rgb(86, 88, 95)
			else
				p.Color, p.Reflectance = o.rims or rgb(112, 115, 122), 0.2
			end
		elseif p.Name:find("^Tyre_") then
			if not skin then
				p.Material, p.Color = Enum.Material.Rubber, rgb(30, 30, 33)
			end
		elseif skin and p.Name:find("^Caliper_") then
			skin.Color = rgb(255, 40, 30)
		elseif p.Name:find("^Glass") then
			p.Transparency = math.max(p.Transparency, 0.62)
		end
		local coat = coats and coats:FindFirstChild("Coat_" .. p.Name)
		if coat and coat:IsA("BasePart") then
			local c = coat:Clone()
			c.Name, c.Anchored, c.Material, c.Color, c.Reflectance, c.Transparency = "Coat", true, Enum.Material.SmoothPlastic, Color3.new(), 1, o.coat or 0.74
			c.Parent = parent
			table.insert(out.body, { p = c, at = at * CFrame.new(coat:GetAttribute("Offset") or Vector3.zero) })
		end
	end
	for _, name in o.lamps or { "DRL", "Low", "Running" } do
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
	if rig.Driver then
		out.seat = rig.Driver.Hip
		local ok2, seated = pcall(function()
			return if who then Driver.Seat(who, rig) else nil
		end)
		if ok2 and seated and who then
			who.Name, who.Parent = "Player", car
			for _, b in seated do
				table.insert(out.body, b)
			end
			cabinLight(car, rig.Pivots.SteeringWheel.At, out.body)
		else
			driver(car, rig.Driver.Hip, rig.Driver.HeadY, rig.Pivots.SteeringWheel.At, out.body)
		end
	end
	car.Name = "Hero"
	car.Parent = parent
	return out
end

-- Abdur's police cars: every wheel is a part of its own ("Wheels", "Rims", "Hubs", once per corner).
local function police(parent: Instance, o: any): Car?
	local root = ReplicatedStorage:FindFirstChild("Assets")
	local theirs = root and root:FindFirstChild("Abdur") :: any
	local source = theirs and theirs.Vehicles:FindFirstChild(o.name)
	if not source then
		return nil
	end
	local model = source:Clone()
	still(model)
	local origin: CFrame = model:GetPivot()
	local out: Car = { body = {}, wheels = {}, radius = 1.5, soft = 0.8, shadow = nil, rig = nil, size = model:GetExtentsSize(), beacon = { red = {}, blue = {}, phase = o.phase or 0 } }
	local corner: { [string]: Wheel } = {}
	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local at = origin:ToObjectSpace(p.CFrame)
		if p.Name == "Wheels" then
			local key = (if at.X < 0 then "L" else "R") .. (if at.Z < 0 then "F" else "R")
			corner[key] = { at = at.Position, front = at.Z < 0, roll = {}, still = {} }
			out.radius = p.Size.Y / 2
			table.insert(out.wheels, corner[key])
		elseif p.Name:find("Left$") then
			table.insert(out.beacon.red, p)
		elseif p.Name:find("Right$") then
			table.insert(out.beacon.blue, p)
		elseif p.Name == "Body" or p.Name == "Doors" then
			p.Reflectance = 0.14
		elseif p.Name == "Glass" then
			p.Transparency = math.max(p.Transparency, 0.35)
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local at = origin:ToObjectSpace(p.CFrame)
			local w = (p.Name == "Wheels" or p.Name == "Rims" or p.Name == "Hubs") and corner[(if at.X < 0 then "L" else "R") .. (if at.Z < 0 then "F" else "R")]
			if w then
				table.insert(w.roll, { p = p, at = CFrame.new(-w.at) * at })
			else
				table.insert(out.body, { p = p, at = at })
			end
		end
	end
	for i, colour in { rgb(255, 36, 36), rgb(46, 96, 255) } do
		local p = part(model, "Beacon", Vector3.new(0.2, 0.2, 0.2), Color3.new(), Enum.Material.SmoothPlastic)
		p.Transparency, p.CastShadow = 1, false
		out.beacon[if i == 1 then "redLight" else "blueLight"] = Kit.Lamp(p, colour, 46, 0)
		table.insert(out.body, { p = p, at = CFrame.new(if i == 1 then -1.6 else 1.6, 7.2, 0.6) })
	end
	model.Name = "Police"
	model.Parent = parent
	return out
end

local SMOOTH, NEON, METAL = Enum.Material.SmoothPlastic, Enum.Material.Neon, Enum.Material.Metal
local FINISH: { [string]: { any } } = { -- material, colour, reflectance, transparency
	Body = { SMOOTH, rgb(150, 30, 32), 0.2 }, Panel = { SMOOTH, rgb(206, 208, 214), 0.1 }, Trim = { SMOOTH, rgb(26, 27, 30), 0.04 }, Dark = { SMOOTH, rgb(9, 9, 11), 0.08 },
	Chrome = { METAL, rgb(196, 200, 208), 0.35 }, Tank = { METAL, rgb(170, 174, 184), 0.28 }, Glass = { Enum.Material.Glass, rgb(26, 32, 40), 0.12, 0.6 },
	Interior = { SMOOTH, rgb(44, 45, 50) }, Cloth = { Enum.Material.Fabric, rgb(56, 64, 86) }, Helm = { SMOOTH, rgb(196, 152, 122) },
	Light = { NEON, rgb(255, 238, 208) }, Amber = { NEON, rgb(255, 140, 30) }, Red = { NEON, rgb(255, 34, 26) }, Stripe = { SMOOTH, rgb(186, 26, 28), 0.12 },
	Lens = { Enum.Material.Glass, rgb(206, 218, 232), 0.1, 0.78 }, Brake = { SMOOTH, rgb(92, 12, 12), 0.1 },
	DriverCloth = { Enum.Material.Fabric, rgb(48, 66, 104) }, DriverSkin = { SMOOTH, rgb(190, 142, 112) }, DriverCap = { Enum.Material.Fabric, rgb(24, 25, 30) },
	Rubber = { Enum.Material.Rubber, rgb(20, 20, 22) }, Plate = { SMOOTH, rgb(222, 222, 214) },
}

-- Lorries. StageTrucks (our own detailed ones) if they are there, else the ones from the traffic. Their
-- wheels are one piece for all axles and cannot turn, so they get wheels of their own.
local function lorry(parent: Instance, assets: any, o: any, quality: number): Car?
	local fine = assets:FindFirstChild("StageTrucks")
	local tail = if quality < 1 then "Lite" else ""
	local own = fine and fine:FindFirstChild(o.name .. tail)
	local source = own or assets.Traffic:FindFirstChild(o.name)
	if not source then
		return nil
	end
	local model = source:Clone() :: Model
	still(model)
	local origin = model:GetPivot()
	local out: Car = { body = {}, wheels = {}, radius = 1.6, soft = 0.45, shadow = nil, rig = nil, size = model:GetExtentsSize(), brakes = {} }
	local function finish(p: BasePart)
		local look = FINISH[p.Name]
		if look then
			p.Material, p.Color, p.Reflectance = look[1], if p.Name == "Body" then o.cab or o.colour else look[2], look[3] or 0
			p.Transparency = look[4] or 0
			p.CastShadow = p.Name ~= "Lens" and p.Name ~= "Glass"
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Name == "Wheels" or p.Name == "Rims" then
				p:Destroy()
			else
				if own then
					finish(p)
				elseif p.Name == "Body" then
					p.Color, p.Reflectance = o.colour, 0.14
				elseif p.Name == "Glass" then
					p.Reflectance = 0.25
				end
				if p.Name == "Brake" then
					table.insert(out.brakes :: { BasePart }, p)
				end
				local at = origin:ToObjectSpace(p.CFrame)
				local driving = p.Name:find("^Driver") ~= nil
				if driving and not out.seat then
					out.seat = at.Position - Vector3.new(0, 1.2, 0)
				end
				table.insert(out.body, { p = p, at = at, loose = driving })
			end
		end
	end
	local black = rgb(11, 11, 12)
	for i, z in o.axles do
		local kind = own and fine:FindFirstChild((if i == 1 then "WheelFront" else "WheelRear") .. tail)
		for _, side in { -1, 1 } do
			local w: Wheel = { at = Vector3.new(side * 2.9, 1.6, z), front = i == 1, roll = {}, still = {} }
			table.insert(out.wheels, w)
			if kind then
				local wheel = kind:Clone() :: Model
				still(wheel)
				local middle = wheel:GetPivot()
				for _, p in wheel:GetDescendants() do
					if p:IsA("BasePart") then
						finish(p)
						-- the model's outside looks to +x
						table.insert(w.roll, { p = p, at = CFrame.Angles(0, if side > 0 then 0 else math.pi, 0) * middle:ToObjectSpace(p.CFrame) })
					end
				end
				wheel.Parent = model
				continue
			end
			local function add(name: string, size: Vector3, y: number, zz: number, c: Color3, material: Enum.Material)
				table.insert(w.roll, { p = part(model, name, size, c, material, Enum.PartType.Cylinder), at = CFrame.new(0, y, zz) })
			end
			add("Tyre", Vector3.new(1.3, 3.2, 3.2), 0, 0, rgb(26, 26, 28), Enum.Material.Rubber)
			add("Rim", Vector3.new(1.37, 1.95, 1.95), 0, 0, rgb(166, 169, 176), Enum.Material.Metal)
			add("Dish", Vector3.new(1.4, 1.5, 1.5), 0, 0, rgb(112, 114, 120), Enum.Material.Metal)
			add("Hub", Vector3.new(1.72, 0.6, 0.6), 0, 0, rgb(176, 179, 186), Enum.Material.Metal)
			for n = 0, 7 do
				local a = n * math.pi / 4
				add("Hole", Vector3.new(1.42, 0.25, 0.25), cos(a) * 0.58, sin(a) * 0.58, black, Enum.Material.SmoothPlastic)
			end
		end
	end
	model.Name = "Lorry"
	model.Parent = parent
	return out
end

-- Far traffic: only seen small, its wheels need not turn.
local function traffic(parent: Instance, assets: any, o: any): Car?
	local source = assets.Traffic:FindFirstChild(o.name)
	if not source then
		return nil
	end
	local model = source:Clone() :: Model
	still(model)
	local origin = model:GetPivot()
	local out: Car = { body = {}, wheels = {}, radius = 1.4, soft = 0.8, shadow = nil, rig = nil, size = model:GetExtentsSize() }
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Name == "Body" and o.colour then
				p.Color = o.colour
			end
			table.insert(out.body, { p = p, at = origin:ToObjectSpace(p.CFrame) })
		end
	end
	model.Parent = parent
	return out
end

-- Building a scene ----------------------------------------------------------------------------------------

-- who: the player's avatar (StageDriver.Fetch), for the hero car. It is used up.
function M.Build(assets: any, rigs: Instance, quality: number, scene: any, who: Model?): any
	local folder = Instance.new("Folder")
	folder.Name = "LoadingStage"
	local self = setmetatable({ Folder = folder, Quality = quality, Scene = scene, Cars = {}, Fx = {}, Parts = {}, Frames = {}, Where = {}, Ground = {} }, M) :: any
	for i, c in scene.Cars do
		local made: Car? = nil
		if c.kind == "rig" then
			made = rigged(folder, assets, rigs, c, if i == 1 then who else nil)
		elseif c.kind == "police" then
			made = police(folder, c)
		elseif c.kind == "lorry" then
			made = lorry(folder, assets, c, quality)
		elseif c.kind == "traffic" then
			made = traffic(folder, assets, c)
		end
		if not made then
			if i == 1 then -- nothing without its hero
				folder:Destroy()
				return nil
			end
			continue
		end
		local move = c.move
		if type(move) == "function" and c.late then
			move = move(self)
		end
		self.Cars[i] = { car = made, move = move, brake = c.brake }
		if c.kind ~= "traffic" then
			made.shadow = shadow(folder, made.size.X * 1.3, made.size.Z * 1.12, 0.9)
			made.core = shadow(folder, made.size.X * 0.98, made.size.Z * 0.97, 0.97, Effects.UNDER)
			for _, w in made.wheels do
				table.insert(w.still, { p = shadow(folder, 2.1, 3.4, 0.95), at = CFrame.new(0, -w.at.Y - 0.055, 0) })
			end
		end
	end
	self.World = scene.Set(folder, assets, quality, Kit) or {}
	-- Light thrown by the headlights of the cars that ask for it.
	self.Beams = {}
	for i, c in scene.Cars do
		if c.beams and self.Cars[i] then
			for _, side in { -1, 1 } do
				local a = part(folder, "Beam", Vector3.new(0.2, 0.2, 0.2), Color3.new(), Enum.Material.SmoothPlastic)
				a.Transparency, a.CastShadow = 1, false
				local s = Kit.Lamp(a, rgb(255, 244, 226), 60, c.beams, 70, quality >= 1 and side == 1) :: SpotLight
				s.Face = Enum.NormalId.Front
				table.insert(self.Beams, { p = a, car = i, at = CFrame.new(side * 2.45, 2.6, -self.Cars[i].car.size.Z / 2 + 0.2) * CFrame.Angles(rad(-6), 0, 0) })
			end
		end
	end
	-- Film lights: small lamps that travel with a car, like on a camera rig, so that wheels and flanks read.
	for _, k in scene.Kicks or {} do
		if self.Cars[k.car] then
			local a = part(folder, "Kick", Vector3.new(0.2, 0.2, 0.2), Color3.new(), Enum.Material.SmoothPlastic)
			a.Transparency, a.CastShadow = 1, false
			Kit.Lamp(a, k.colour, k.range, k.bright)
			table.insert(self.Beams, { p = a, car = k.car, at = CFrame.new(k.at) })
		end
	end
	for _, f in scene.Effects or {} do
		if self.Cars[f.car] then
			local setup = table.clone(f.setup)
			setup.floor = HOME.Y
			setup.wreck = function(t: number): CFrame -- where the car is at any time, for effects that throw pieces off it
				local m = self.Cars[f.car].move(t)
				return CFrame.new(HOME) * (m.air or CFrame.new(m.x, RIDE, -m.s))
			end
			table.insert(self.Fx, { fx = Effects.new(f.name, folder, setup, quality), frames = f.frames, car = f.car })
		end
	end
	return self
end

-- One moment ------------------------------------------------------------------------------------------------

function M:Pose(sim: number, speed: number)
	local parts, frames, n = self.Parts, self.Frames, 0
	local function set(p: BasePart, cf: CFrame)
		n += 1
		parts[n], frames[n] = p, cf
	end
	for i, c in self.Cars do
		local car: Car = c.car
		local m = c.move(sim)
		local ground = CFrame.new(HOME + Vector3.new(m.x, RIDE, -m.s)) * CFrame.Angles(0, m.yaw, 0)
		local body: CFrame
		local pitch = m.pitch
		if m.air then
			body = CFrame.new(HOME) * m.air * CFrame.new(0, -m.mid, 0)
			ground = body
		else
			local heave = 0
			local base = if #car.wheels > 0 then car.wheels[#car.wheels].at.Z - car.wheels[1].at.Z else 10
			for _, front in { true, false } do
				local a = Moves.Answer(m.s + (if front then base / 2 else -base / 2), m.v, car.soft)
				heave += a / 2
				pitch += (if front then a else -a) / math.max(math.abs(base), 6)
			end
			heave += math.noise(m.s * 0.07, i) * 0.03
			body = ground * CFrame.new(0, 1.2 + heave, 0) * CFrame.Angles(pitch, 0, m.roll) * CFrame.new(0, -1.2, 0)
		end
		self.Where[i], self.Ground[i] = body, ground
		-- Whoever sits inside leans after the car, a little and a little late.
		local sway = body
		if car.seat then
			sway = body * CFrame.new(car.seat) * CFrame.Angles(-pitch * 0.9 + math.noise(sim * 5, i) * 0.012, 0, m.roll * 0.7 + math.noise(sim * 4, i, 3) * 0.012) * CFrame.new(-car.seat)
		end
		for _, b in car.body do
			set(b.p, (if b.loose then sway else body) * b.at)
		end
		if car.brakes and c.brake then
			local on = sim >= c.brake
			if c.braking ~= on then
				c.braking = on
				for _, p in car.brakes do
					p.Material, p.Color = if on then NEON else SMOOTH, if on then rgb(255, 44, 32) else rgb(92, 12, 12)
				end
			end
		end
		if car.shadow then
			local flat = if m.air then CFrame.new(m.air.X, HOME.Y + 0.045, HOME.Z + m.air.Z) else ground * CFrame.new(0, -0.07, 0)
			set(car.shadow, flat)
			if car.core then
				set(car.core, flat * CFrame.new(0, 0.012, 0))
			end
		end
		for _, w in car.wheels do
			local up = if m.air then -(m.droop or 0) else Moves.Kick(m.s - w.at.Z)
			local hub = ground * CFrame.new(w.at.X, w.at.Y + up, w.at.Z) * CFrame.Angles(0, if w.front then m.steer else 0, 0)
			local turn = hub * CFrame.Angles(-(m.rolled[if w.front then 1 else 2] / car.radius) % (math.pi * 2), 0, 0)
			for _, b in w.roll do
				set(b.p, turn * b.at)
			end
			for _, b in w.still do
				set(b.p, hub * b.at)
			end
		end
		if car.beacon then
			local red, blue = Moves.Beacon(sim, car.beacon.phase)
			for _, p in car.beacon.red do
				p.Color = rgb(60, 6, 6):Lerp(rgb(255, 40, 40), red)
			end
			for _, p in car.beacon.blue do
				p.Color = rgb(6, 12, 60):Lerp(rgb(50, 104, 255), blue)
			end
			car.beacon.redLight.Brightness, car.beacon.blueLight.Brightness = red * 4.5, blue * 5.5
		end
	end
	for _, b in self.Beams do
		set(b.p, self.Where[b.car] * b.at)
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	if self.World.Pose then
		self.World.Pose(sim, speed)
	end
	-- The effects last: they get the places of this very moment.
	for _, f in self.Fx do
		if f.fx then
			local at: { [string]: CFrame } = { Road = CFrame.new(HOME), Car = self.Where[f.car], Wreck = self.Where[f.car] * CFrame.new(0, 1.9, 0) }
			for name, spot in f.frames or {} do
				at[name] = (if spot.road then self.Ground[f.car] else self.Where[f.car]) * spot.at
			end
			local ok, err = pcall(f.fx.Pose, f.fx, sim, speed, at)
			if not ok then
				warn("[Loading] effect stopped: " .. tostring(err))
				pcall(f.fx.Destroy, f.fx)
				f.fx = nil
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

-- Less work for a machine that cannot keep up.
function M:Lighter()
	for _, f in self.Fx do
		if f.fx and f.fx.much then
			f.fx.much *= 0.4
		end
	end
	local n = 0
	for _, d in self.Folder:GetDescendants() do
		if d:IsA("SpotLight") then
			n += 1
			d.Shadows = false
			d.Enabled = d.Parent ~= nil and (d.Parent.Name ~= "Lamp" or n % 2 == 0)
		end
	end
end

function M:Destroy()
	for _, f in self.Fx do
		if f.fx then
			pcall(f.fx.Destroy, f.fx)
		end
	end
	self.Folder:Destroy()
end

-- The camera ----------------------------------------------------------------------------------------------------
-- shot: { sim, length, on = car, from = { a, b }, hero = { { low corner at the start, at the end }, { high corner at the start, at the end } }, fov = { low, high }, lean }
-- `from` and the boxes are in the hero's own level frame. The camera turns by itself so that the box stays in the
-- free part of the screen (StageFrame); the field of view is settled once for the whole shot, so nothing zooms.

local function corners(a: Vector3, b: Vector3): { Vector3 }
	local list = {}
	for i = 0, 7 do
		table.insert(list, Vector3.new(if i % 2 == 0 then a.X else b.X, if i % 4 < 2 then a.Y else b.Y, if i < 4 then a.Z else b.Z))
	end
	return list
end

-- Where a car stands for the camera: level, on the road, without its lean.
function M:Base(shot: any, car: number, sim: number): Vector3
	local m = self.Cars[car].move(sim)
	if m.air then
		return HOME + Vector3.new(m.air.X, 0, m.air.Z)
	end
	return HOME + Vector3.new(if shot.steady then self.Cars[car].move(0).x else m.x, 0, -m.s)
end

-- The camera's place and the corners of what it must keep in the free part, both in the world.
-- shot.ride: the car the camera travels with (else the one it films, shot.on).
function M:Eye(shot: any, t: number, sim: number, lean: Vector2): (Vector3, { Vector3 })
	local k = smooth(t / shot.length * 0.86 + 0.07)
	local hero = shot.hero
	local film = self:Base(shot, shot.on, sim)
	local a, b = film + hero[1][1]:Lerp(hero[1][2], k), film + hero[2][1]:Lerp(hero[2][2], k)
	local middle = (a + b) / 2
	local from = (if shot.ride then self:Base(shot, shot.ride, sim) else film) + shot.from[1]:Lerp(shot.from[2], k)
	from += Vector3.new(sin(t * 0.7) * 0.05, sin(t * 0.9 + 1) * 0.035, 0) -- the operator's hand
	local turned = CFrame.Angles(0, rad(-lean.X * shot.lean.X), 0) * (from - middle)
	local side = Vector3.new(0, 1, 0):Cross(turned).Unit
	turned = CFrame.fromAxisAngle(side, rad(-lean.Y * shot.lean.Y)) * turned
	from = middle + turned + side * (lean.X * 0.3) + Vector3.new(0, lean.Y * 0.15, 0)
	return Vector3.new(from.X, math.max(from.Y, HOME.Y + 0.5), from.Z), corners(a, b)
end

function M:View(shot: any, t: number, sim: number, lean: Vector2, screen: Vector2): (CFrame, number)
	local free = Frame.Free(screen)
	-- Settled once for this screen: the widest view the shot needs anywhere, also with the head turned.
	if shot.settled ~= screen then
		local need = shot.fov[1]
		for q = 0, 4 do
			local at = shot.length * q / 4
			for _, l in { Vector2.zero, Vector2.new(1, 0.6), Vector2.new(-1, -0.6) } do
				local eye, points = self:Eye(shot, at, shot.sim + at * M.SLOW, l)
				need = math.max(need, Frame.Fov(eye, points, screen, free, shot.fov[1], shot.fov[2]))
			end
		end
		shot.settled, shot.need = screen, need
	end
	local eye, points = self:Eye(shot, t, sim, lean)
	return Frame.Look(eye, points, shot.need, screen, free), shot.need
end

-- How much of the title's place is covered by the other cars, 0 .. 1: the show darkens the picture there.
function M:Behind(view: CFrame, fov: number, screen: Vector2, sim: number): number
	local free = Frame.Free(screen)
	local tall = math.tan(rad(fov) / 2)
	local wide = tall * screen.X / screen.Y
	local high = (free.y1 - free.y0) / (Frame.Bottom - Frame.Top)
	local x0, x1, y0, y1 = 0.5 - 0.27 * high * 1920 / 1080 * screen.Y / screen.X, 0, free.y0 - 0.33 * high, free.y0 - 0.02 * high
	x1 = 1 - x0
	local covered = 0
	for i, c in self.Cars do
		local m = c.move(sim)
		if i ~= 1 and not m.air then
			local s = c.car.size
			local at = HOME + Vector3.new(m.x, 0, -m.s)
			local x, y, w, h = Frame.Box(view.Position, view - view.Position, corners(at - Vector3.new(s.X / 2, 0, s.Z / 2), at + Vector3.new(s.X / 2, s.Y, s.Z / 2)), tall, wide)
			local a, b, d, e = (x - w + 1) / 2, (x + w + 1) / 2, (1 - y - h) / 2, (1 - y + h) / 2
			local over = math.max(0, math.min(b, x1) - math.max(a, x0)) * math.max(0, math.min(e, y1) - math.max(d, y0))
			if view:PointToObjectSpace(at).Z < -2 then
				covered += over / ((x1 - x0) * (y1 - y0))
			end
		end
	end
	return math.min(covered, 1)
end

return M
