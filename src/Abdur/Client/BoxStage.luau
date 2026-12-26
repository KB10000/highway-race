--!strict
-- The box show's own 3D stage, high above the map and only on this client (Client/MysteryBox).
-- A closed chest waits on a round platform while the cards race by; its rev counter and start
-- lights climb while it rattles, the lid blows open, and the won car stands in the light.
-- Everything is real scene: lights, beams, particles and thrown crystals, no pictures on a screen
-- and no ready-made effect sheets. `power` runs 0 (Common) to 1 (Singularity).
--   local stage = BoxStage.Open(gui, chestModel, setLid)
--   stage.Pulse(color)            a card passes the marker
--   stage.Charge(color, power)    the chest starts to rattle;  stage.Rattle(0..1)
--   stage.Burst()                 the lid flies open
--   stage.Prize(model)            the car (nil = keep what is there)
--   stage:Destroy()
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Quality = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur").Quality)
local ChestFlow = require(script.Parent.ChestFlow)
local CrateModel = require(script.Parent.CrateModel)

local SOFT = "rbxasset://textures/particles/explosion01_implosion_main.dds" -- plain soft dot
local GLINT = "rbxasset://textures/particles/sparkles_main.dds" -- plain twinkle
local STEP = "AbdurBoxStage"
local HOME = Vector3.new(6000, 6000, -15000) -- far above the streets
local TICKS = 48
local WHITE = Color3.new(1, 1, 1)
local TAU = math.pi * 2
local rgb = Color3.fromRGB
local seq = NumberSequence.new
local key = NumberSequenceKeypoint.new

-- Each rank's second colour and the night behind it (1 Common .. 8 Singularity). The rank's own
-- colour leads; the pair is what keeps a scene from being one flat tint.
local PALETTES = {
	{ rgb(64, 214, 255), rgb(9, 17, 34) },
	{ rgb(196, 255, 84), rgb(4, 26, 30) },
	{ rgb(46, 240, 255), rgb(6, 14, 46) },
	{ rgb(255, 84, 196), rgb(20, 8, 48) },
	{ rgb(255, 84, 30), rgb(5, 24, 42), rgb(255, 150, 22) }, -- deeper gold over teal: neon turns the rank's own lemon
	{ rgb(142, 92, 255), rgb(34, 6, 38) },
	{ rgb(255, 150, 48), rgb(34, 4, 8) },
	{ rgb(96, 244, 255), rgb(8, 5, 30) },
}

local BoxStage = {}

local function fade(points: { { number } }): NumberSequence
	local keys = {}
	for i, p in points do
		keys[i] = key(p[1], p[2])
	end
	return seq(keys)
end

function BoxStage.Open(ownGui: ScreenGui, chest: Model, setLid: (number) -> ())
	local low = Quality.Get().low
	local many = if low then 0.4 else 1
	local root = Instance.new("Folder")
	root.Name = "AbdurBoxStage"
	local color, power = rgb(120, 130, 160), 0
	local hot = color:Lerp(WHITE, 0.6)
	local second, deep = PALETTES[1][1], PALETTES[1][2]
	local floor = CFrame.new(HOME)
	-- Pale metal, ice and white paint take a deeper tone under these lamps, or the whole chest glares.
	for _, p in chest:GetDescendants() do
		if p:IsA("BasePart") then
			local h, s, value = p.Color:ToHSV()
			if value > 0.7 and s < 0.6 then
				local pale = 1 - s / 0.6
				if p.Material == Enum.Material.Neon then
					p.Color = Color3.fromHSV(h, if s < 0.06 then s else math.min(1, s + 0.35 * pale), value * (1 - 0.15 * pale))
				else
					p.Color = Color3.fromHSV(h, if s < 0.04 then s else math.min(1, s * 1.5), value * (1 - 0.4 * pale))
				end
			end
		end
	end

	local function part(name: string, size: Vector3, cf: CFrame, tint: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Size = size
		p.CFrame = floor * cf
		p.Color = tint
		p.Material = material
		p.Parent = root
		return p
	end
	local lying = CFrame.Angles(0, 0, math.pi / 2)

	-- The room: an even dark backdrop (neon shows no corners), a glossy floor, the platform.
	local walls = {}
	for _, w in
		{
			{ Vector3.new(2, 160, 220), CFrame.new(-110, 60, 0) },
			{ Vector3.new(2, 160, 220), CFrame.new(110, 60, 0) },
			{ Vector3.new(220, 160, 2), CFrame.new(0, 60, -110) },
			{ Vector3.new(220, 160, 2), CFrame.new(0, 60, 110) },
			{ Vector3.new(220, 2, 220), CFrame.new(0, 120, 0) },
			{ Vector3.new(220, 2, 220), CFrame.new(0, -6, 0) },
		} :: { { any } }
	do
		table.insert(walls, part("Backdrop", w[1], w[2], rgb(7, 6, 15), Enum.Material.Neon))
	end
	local disc = part("Floor", Vector3.new(0.4, 74, 74), CFrame.new(0, -1.0, 0) * lying, rgb(20, 19, 30), Enum.Material.SmoothPlastic)
	disc.Shape = Enum.PartType.Cylinder
	disc.Reflectance = 0.06
	local plate = part("Platform", Vector3.new(0.8, 1, 1), CFrame.new(0, -0.4, 0) * lying, rgb(30, 31, 42), Enum.Material.Metal)
	plate.Shape = Enum.PartType.Cylinder
	local rim = part("Rim", Vector3.new(0.12, 1, 1), CFrame.new(0, -0.72, 0) * lying, color, Enum.Material.Neon)
	rim.Shape = Enum.PartType.Cylinder

	-- Depth: a night skyline in two rows behind the platform, over a light grid that rolls towards
	-- the viewer. Bands of windows twinkle, and light runs outwards across them when the lid goes.
	type Tower = { body: Part, bands: { Part }, far: number, seed: number, row: number }
	local towers: { Tower } = {}
	for row = 1, 2 do
		local count = math.floor((if row == 1 then 19 else 27) * (if low then 0.6 else 1))
		for i = 1, count do
			local a = ((i - 0.5) / count * 2 - 1) * 1.75
			local far = if row == 1 then 58 + (i % 3) * 3 else 84 + (i % 4) * 3
			local tall = (if row == 1 then 9 else 20) + ((i * 7 + row * 5) % 11) * (if row == 1 then 1.5 else 2.6)
			local wide = (if row == 1 then 6 else 9) + (i * 5 % 4)
			local at = CFrame.Angles(0, -a, 0) * CFrame.new(0, -5 + tall / 2, -far)
			local tower: Tower =
				{ body = part("Tower", Vector3.new(wide, tall, 5), at, WHITE, Enum.Material.Neon), bands = {}, far = far, seed = i * 1.7 + row, row = row }
			for k = 1, if low then 1 else 3 do
				local up = tall * (0.5 - k * 0.2) + (i % 3) * 0.6
				tower.bands[k] = part("Windows", Vector3.new(wide * (0.35 + (i + k) % 3 * 0.2), 0.45, 0.3), at * CFrame.new(0, up, 2.6), WHITE, Enum.Material.Neon)
			end
			table.insert(towers, tower)
		end
	end
	local gridAcross: { Part } = {}
	local gridAlong: { Part } = {}
	for i = 1, 9 do
		gridAcross[i] = part("Grid", Vector3.new(200, 0.06, 0.28), CFrame.new(0, -4.9, -30 - i * 8), WHITE, Enum.Material.Neon)
	end
	for i = 1, if low then 0 else 17 do
		gridAlong[i] = part("Grid", Vector3.new(0.28, 0.06, 74), CFrame.new((i - 9) * 11, -4.88, -67), WHITE, Enum.Material.Neon)
	end

	-- Rev counter: a ring of ticks round the platform that fills as the power builds.
	local ticks: { Part } = {}
	for i = 1, TICKS do
		ticks[i] = part("Tick", Vector3.new(0.1, 0.1, 0.1), CFrame.new(), rgb(40, 40, 52), Enum.Material.Neon)
	end
	local radius, wantRadius = 5.4, 5.4
	local function shapeRing()
		plate.Size = Vector3.new(0.8, radius * 2, radius * 2)
		rim.Size = Vector3.new(0.07, radius * 2.015, radius * 2.015)
		for i, p in ticks do
			local a = i / TICKS * TAU
			local long = if i % 6 == 0 then 0.17 else 0.09
			p.Size = Vector3.new(radius * 0.022, 0.12, radius * long)
			p.CFrame = floor * CFrame.Angles(0, -a, 0) * CFrame.new(0, -0.7, radius * (1.08 + long / 2))
		end
	end
	shapeRing()

	-- Start lights on a gantry behind the platform, one per fifth of the build-up.
	local lamps: { Part } = {}
	local gantry: { Part } = {}
	table.insert(gantry, part("Gantry", Vector3.new(17, 0.4, 0.4), CFrame.new(0, 8.5, -14), rgb(30, 31, 40), Enum.Material.Metal))
	for _, s in { -1, 1 } do
		table.insert(gantry, part("Post", Vector3.new(0.5, 10, 0.5), CFrame.new(s * 8.6, 3.6, -14), rgb(30, 31, 40), Enum.Material.Metal))
	end
	for i = 1, 5 do
		table.insert(
			gantry,
			part("Pod", Vector3.new(2, 3, 0.7), CFrame.new((i - 3) * 3, 7, -14), rgb(16, 16, 22), Enum.Material.SmoothPlastic)
		)
		for row = 0, 1 do
			local lamp = part(
				"Lamp",
				Vector3.new(0.2, 1.1, 1.1),
				CFrame.new((i - 3) * 3, 7.65 - row * 1.3, -13.6) * CFrame.Angles(0, math.pi / 2, 0),
				rgb(50, 12, 14),
				Enum.Material.Neon
			)
			lamp.Shape = Enum.PartType.Cylinder
			table.insert(lamps, lamp)
		end
	end

	-- One unseen part holds the attachments of all beams, emitters and lamps.
	local hub = part("Hub", Vector3.new(1, 1, 1), CFrame.new(), WHITE, Enum.Material.SmoothPlastic)
	hub.Transparency = 1
	local function spot(at: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Position = at
		a.Parent = hub
		return a
	end

	type Ray = { beam: Beam, a: Attachment, b: Attachment, seed: number, base: number }
	local function ray(wide: number, base: number): Ray
		local r = { beam = Instance.new("Beam"), a = spot(Vector3.zero), b = spot(Vector3.zero), seed = math.random() * TAU, base = base }
		local beam = r.beam
		beam.Attachment0, beam.Attachment1 = r.a, r.b
		beam.Texture = SOFT -- stretched, so a ray is soft at its sides and dies away at its ends
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = 1
		beam.Width0, beam.Width1 = wide, wide
		beam.Transparency = seq(1)
		beam.Parent = hub
		return r
	end
	local function aim(r: Ray, pivot: Vector3, way: Vector3, see: number)
		r.a.Position, r.b.Position = pivot - way, pivot + way
		r.beam.Transparency = seq(1 - math.clamp(see, 0, 1))
	end

	local mouth = Vector3.new(0, 2.3, 0) -- the chest's opening
	local shafts: { Ray } = {}
	for i = 1, math.floor(18 * (if low then 0.5 else 1)) do
		shafts[i] = ray(0.9, (i - 0.5) / (18 * (if low then 0.5 else 1)) * 2 - 1)
	end
	local spokes: { Ray } = {}
	local spokeCount = if low then 7 else 15
	for i = 1, spokeCount * 2 do
		spokes[i] = ray(if i > spokeCount then 3.4 else 1.2, (i % spokeCount) / spokeCount * math.pi + math.random() * 0.12)
	end
	local sweeps: { Ray } = {}
	for i = 1, 6 do
		sweeps[i] = ray(3.2, i)
	end

	-- The blast's pillar: a wide soft one round a thin hot one.
	local pillar = { ray(5, 0), ray(1.4, 0) }

	-- Light breaking through the floor round the chest while it charges: crooked cracks that run
	-- outwards from it.
	type Crack = { part: Part, from: number }
	local cracks: { Crack } = {}
	local crackCount = if low then 5 else 11
	for i = 1, crackCount do
		local a = (i + math.random() * 0.6) / crackCount * TAU
		local p = Vector3.new(math.cos(a), 0, math.sin(a)) * 2.9
		for k = 1, 5 do
			local bend = a + (math.random() - 0.5) * 1.3
			local to = p + Vector3.new(math.cos(bend), 0, math.sin(bend)) * (0.35 + math.random() * 0.4)
			if to.Magnitude > 5.1 then
				break
			end
			local mid = (p + to) / 2 + Vector3.new(0, 0.03, 0)
			local line = part(
				"Crack",
				Vector3.new(0.13 - k * 0.018, 0.04, (to - p).Magnitude + 0.03),
				CFrame.lookAt(mid, to + Vector3.new(0, 0.03, 0)),
				WHITE,
				Enum.Material.Neon
			)
			line.Transparency = 1
			table.insert(cracks, { part = line, from = (k - 1) / 5 })
			p = to
		end
	end

	-- A thin bright hoop (two curved beams make a circle) for the shock waves.
	type Hoop = { parts: { Beam }, ends: { Attachment }, start: number, reach: number, flat: boolean, y: number }
	local hoops: { Hoop } = {}
	for i = 1, 8 do
		local a, b, c, d = spot(Vector3.zero), spot(Vector3.zero), spot(Vector3.zero), spot(Vector3.zero)
		local list = {}
		for half = 1, 2 do
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = if half == 1 then a else c, if half == 1 then b else d
			beam.FaceCamera = true
			beam.Segments = if low then 20 else 40
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Transparency = seq(1)
			beam.Parent = hub
			list[half] = beam
		end
		hoops[i] = { parts = list, ends = { a, b, c, d }, start = -10, reach = 0, flat = i % 2 == 1, y = 0 }
	end
	local nextHoop = 1
	local clock = 0
	local function wave(delay: number, reach: number, y: number, flat: boolean?)
		local h = hoops[nextHoop]
		h.flat = if flat ~= nil then flat else nextHoop % 2 == 1
		nextHoop = nextHoop % #hoops + 1
		h.start, h.reach, h.y = clock + delay, reach, y
	end
	local function drawHoop(h: Hoop)
		local u = (clock - h.start) / 0.9
		if u <= 0 or u >= 1 then
			for _, beam in h.parts do
				beam.Enabled = false
			end
			return
		end
		local r = h.reach * (1 - (1 - u) ^ 3) + 0.05
		local up = if h.flat then Vector3.zAxis else Vector3.yAxis
		local centre = Vector3.new(0, h.y, if h.flat then 0 else -3)
		for half = 1, 2 do
			local s = if half == 1 then 1 else -1
			local a, b, beam = h.ends[half * 2 - 1], h.ends[half * 2], h.parts[half]
			local back = Vector3.xAxis:Cross(up)
			a.CFrame = CFrame.fromMatrix(centre - Vector3.xAxis * r, up * s, back)
			b.CFrame = CFrame.fromMatrix(centre + Vector3.xAxis * r, -up * s, back)
			beam.CurveSize0, beam.CurveSize1 = r * 4 / 3, r * 4 / 3
			local wide = (1 - u) * (0.5 + 0.7 * power) + 0.03
			beam.Width0, beam.Width1 = wide, wide
			beam.Color = ColorSequence.new(hot)
			beam.Transparency = seq(u ^ 2)
			beam.Enabled = true
		end
	end

	local emitters: { ParticleEmitter } = {}
	local function emitter(at: Attachment | Part, props: { [string]: any }): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Texture = GLINT
		for name, value in props do
			(e :: any)[name] = value
		end
		e.Parent = at
		table.insert(emitters, e)
		return e
	end
	local well = spot(mouth)
	local heart = spot(Vector3.new(0, 3, -4))
	-- Sparks shot out like a grinder: thin streaks that lie along their own flight.
	local streaks = emitter(well, {
		Texture = SOFT,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = seq(-2.4),
		Size = fade({ { 0, 0.32 }, { 1, 0.04 } }),
		Lifetime = NumberRange.new(0.5, 1.4),
		Speed = NumberRange.new(14, 34),
		SpreadAngle = Vector2.new(48, 48),
		Acceleration = Vector3.new(0, -26, 0),
		Drag = 0.6,
		Brightness = 2,
		Rate = 60 * many,
	})
	local fountain = emitter(well, {
		Size = fade({ { 0, 0.05 }, { 0.2, 0.36 }, { 0.5, 0.14 }, { 0.7, 0.3 }, { 1, 0 } }),
		Lifetime = NumberRange.new(0.8, 2),
		Speed = NumberRange.new(5, 14),
		SpreadAngle = Vector2.new(30, 30),
		Acceleration = Vector3.new(0, -5, 0),
		RotSpeed = NumberRange.new(-160, 160),
		Rotation = NumberRange.new(0, 360),
		Brightness = 1.4,
		Rate = 40 * many,
	})
	local haze = emitter(well, {
		Texture = SOFT,
		Size = fade({ { 0, 2 }, { 1, 7 } }),
		Transparency = fade({ { 0, 1 }, { 0.25, 0.9 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(1, 5),
		SpreadAngle = Vector2.new(25, 25),
		Rate = 8,
	})
	local aura = emitter(heart, {
		Texture = SOFT,
		Size = fade({ { 0, 26 }, { 1, 34 } }),
		Transparency = fade({ { 0, 1 }, { 0.5, 0.86 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.6),
		Speed = NumberRange.new(0),
		Rate = 4,
		ZOffset = -8,
	})
	-- Energy drawn into the chest while it charges: streaks falling in from all round.
	local shellPart = part("Intake", Vector3.new(13, 13, 13), CFrame.new(0, 2.6, 0), WHITE, Enum.Material.SmoothPlastic)
	shellPart.Transparency = 1
	local intake = emitter(shellPart, {
		Texture = SOFT,
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = seq(-2),
		Size = fade({ { 0, 0.05 }, { 0.6, 0.34 }, { 1, 0.05 } }),
		Transparency = fade({ { 0, 1 }, { 0.4, 0.2 }, { 1, 0 } }),
		Lifetime = NumberRange.new(0.42, 0.6),
		Speed = NumberRange.new(8, 11),
		Brightness = 2.4,
		Rate = 0,
	})
	-- Dust kicked off the platform each time the chest lands.
	local puff = emitter(spot(Vector3.new(0, 0.1, 0)), {
		Texture = SOFT,
		Size = fade({ { 0, 0.5 }, { 1, 2.6 } }),
		Transparency = fade({ { 0, 0.72 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.35, 0.7),
		Speed = NumberRange.new(5, 9),
		SpreadAngle = Vector2.new(88, 180),
		Drag = 4,
	})
	local dust = part("DustBox", Vector3.new(46, 1, 34), CFrame.new(0, -0.6, 0), WHITE, Enum.Material.SmoothPlastic)
	dust.Transparency = 1
	local rising = emitter(dust, {
		Size = fade({ { 0, 0 }, { 0.2, 0.34 }, { 0.5, 0.12 }, { 0.75, 0.36 }, { 1, 0 } }),
		Lifetime = NumberRange.new(3, 6),
		Speed = NumberRange.new(1.5, 4.5),
		SpreadAngle = Vector2.new(14, 14),
		RotSpeed = NumberRange.new(-60, 60),
		Rate = 34 * many,
		Brightness = 1.6,
		Enabled = true,
	})
	local near = emitter(dust, { -- big soft lights close to the lens, for depth
		Texture = SOFT,
		Size = fade({ { 0, 0.6 }, { 1, 1.5 } }),
		Transparency = fade({ { 0, 1 }, { 0.4, 0.82 }, { 1, 1 } }),
		Lifetime = NumberRange.new(4, 7),
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(20, 20),
		Rate = if low then 0 else 9,
		Enabled = true,
	})
	-- Small soft glints that wink on the bodywork, all the way round. Each has its own point on the
	-- car and rides along while it turns.
	type Glint = { at: Attachment, e: ParticleEmitter, point: Vector3?, ends: number }
	local glints: { Glint } = {}
	for i = 1, if low then 3 else 7 do
		local at = spot(Vector3.zero)
		glints[i] = {
			at = at,
			e = emitter(at, {
				Size = fade({ { 0, 0 }, { 0.45, 0.62 }, { 1, 0 } }),
				Transparency = fade({ { 0, 0.6 }, { 0.45, 0.2 }, { 1, 0.8 } }),
				Lifetime = NumberRange.new(0.5, 0.8),
				Speed = NumberRange.new(0),
				Rotation = NumberRange.new(-20, 20),
				RotSpeed = NumberRange.new(20, 50),
				LockedToPart = true,
				Rate = 0,
				ZOffset = 0.4,
				Brightness = 1.2,
			}),
			point = nil,
			ends = 0,
		}
	end
	type Spot = { p: Vector3, n: Vector3 }
	local shinePoints: { Spot } = {} -- on the car, in its own space
	local nextGlint = 0

	-- Light.
	local function lamp(at: Vector3, target: Vector3, angle: number, tint: Color3): SpotLight
		local a = spot(at)
		a.CFrame = CFrame.lookAt(at, target)
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Front
		l.Angle = angle
		l.Range = 60
		l.Color = tint
		l.Brightness = 0
		l.Parent = a
		return l
	end
	local keyLight = lamp(Vector3.new(9, 20, 22), Vector3.new(0, 1, 0), 60, rgb(255, 246, 232))
	local fillLight = lamp(Vector3.new(-16, 9, 18), Vector3.new(0, 1, 0), 70, rgb(190, 205, 255))
	local rimLeft = lamp(Vector3.new(-17, 10, -14), Vector3.new(0, 1, 0), 70, WHITE)
	local rimRight = lamp(Vector3.new(17, 10, -14), Vector3.new(0, 1, 0), 70, WHITE)
	local inner = Instance.new("PointLight")
	inner.Range = 26
	inner.Brightness = 0
	inner.Parent = well

	-- Comets that race round the won car, each drawing a ribbon of light.
	type Comet = { head: Part, trail: Trail }
	local comets: { Comet } = {}
	for i = 1, 3 do
		local head = part("Comet", Vector3.new(0.24, 0.24, 0.24), CFrame.new(0, -4, 0), WHITE, Enum.Material.Neon)
		head.Shape = Enum.PartType.Ball
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, 0.14, 0), Vector3.new(0, -0.14, 0)
		a.Parent, b.Parent = head, head
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a, b
		t.FaceCamera = true
		t.LightEmission = 1
		t.LightInfluence = 0
		t.Lifetime = 1
		t.WidthScale = fade({ { 0, 1 }, { 1, 0 } })
		t.Transparency = fade({ { 0, 0.1 }, { 1, 1 } })
		t.Enabled = false
		t.Parent = head
		comets[i] = { head = head, trail = t }
	end
	-- Fireworks over the skyline for the better cars.
	local sky = spot(Vector3.new(0, 12, -34))
	local firework = emitter(sky, {
		Size = fade({ { 0, 0.9 }, { 0.6, 0.6 }, { 1, 0 } }),
		Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(13, 17),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -7, 0),
		Drag = 1.6,
		RotSpeed = NumberRange.new(-120, 120),
		Brightness = 2.5,
	})
	local nextShot = 0

	-- Crystals thrown out of the chest: real tumbling pieces, the last ones with light trails.
	type Shard = { part: BasePart, v: Vector3, p: Vector3, spin: Vector3, rot: CFrame, live: boolean, trail: Trail? }
	local shards: { Shard } = {}
	local away = floor * CFrame.new(0, -4, 0)
	for i = 1, math.floor(64 * many) do
		local p = (if i % 3 == 0 then Instance.new("Part") else Instance.new("WedgePart")) :: BasePart
		p.Name = "Shard"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = away
		p.Size = Vector3.new(0.12 + math.random() * 0.16, 0.3 + math.random() * 0.5, 0.12 + math.random() * 0.2)
		p.Material = if i % 2 == 0 then Enum.Material.Neon else Enum.Material.Glass
		p.Transparency = if i % 2 == 0 then 0 else 0.25
		p.Parent = root
		local trail: Trail? = nil
		if i % 4 == 0 then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Position, b.Position = Vector3.new(0, 0.18, 0), Vector3.new(0, -0.18, 0)
			a.Parent, b.Parent = p, p
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = a, b
			t.FaceCamera = true
			t.LightEmission = 1
			t.LightInfluence = 0
			t.Lifetime = 0.45
			t.WidthScale = fade({ { 0, 1 }, { 1, 0 } })
			t.Transparency = fade({ { 0, 0.2 }, { 1, 1 } })
			t.Enabled = false
			t.Parent = p
			trail = t
		end
		shards[i] = {
			part = p,
			v = Vector3.zero,
			p = Vector3.zero,
			spin = Vector3.zero,
			rot = CFrame.new(),
			live = false,
			trail = trail,
		}
	end
	local function throwShards(count: number, from: Vector3, speed: number)
		for i, s in shards do
			if i > count then
				break
			end
			local a = math.random() * TAU
			local out = 0.25 + math.random() * 0.75
			s.p = from
			s.v = Vector3.new(math.cos(a) * out * 0.7, 0.75 + math.random() * 0.7, math.sin(a) * out * 0.7) * speed
			s.spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 22
			s.live = true
			s.part.Color = if i % 3 == 0 then second else color:Lerp(WHITE, (i % 4) * 0.2)
			if s.trail then
				s.trail.Color = ColorSequence.new(hot, second)
				s.trail.Enabled = false
			end
		end
	end

	local phase = "Wait" -- "Wait" (cards racing) | "Rattle" | "Burst" | "Prize"
	local leak = 0
	-- The void swirl: spiral arms that turn under the charging chest, then stand up as a portal
	-- behind the car. The arms are drawn once; only the part that holds them turns.
	local swirl = part("Swirl", Vector3.new(1, 1, 1), CFrame.new(), WHITE, Enum.Material.SmoothPlastic)
	swirl.Transparency = 1
	type Arm = { points: { Attachment }, beams: { Beam } }
	local arms: { Arm } = {}
	local ARM = if low then 5 else 7 -- pieces per arm
	for i = 1, if low then 4 else 7 do
		local arm: Arm = { points = {}, beams = {} }
		for k = 0, ARM do
			local a = Instance.new("Attachment")
			a.Parent = swirl
			arm.points[k + 1] = a
		end
		for k = 1, ARM do
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = arm.points[k], arm.points[k + 1]
			beam.FaceCamera = false
			beam.Segments = if low then 4 else 8
			beam.LightEmission = 0.35 -- mostly solid colour: pure glow turns pale over a tinted floor
			beam.LightInfluence = 0
			beam.Brightness = 1.3
			beam.Parent = swirl
			arm.beams[k] = beam
		end
		arms[i] = arm
	end
	local swirlSize = 0
	local function shapeSwirl(size: number)
		swirlSize = size
		local function at(i: number, u: number): Vector3
			local a = i / #arms * TAU + 4.4 * u ^ 0.75
			local r = size * (0.1 + 0.9 * u) * (if i % 2 == 0 then 0.82 else 1)
			return Vector3.new(math.cos(a) * r, math.sin(a) * r, 0)
		end
		for i, arm in arms do
			for k, point in arm.points do
				local u = (k - 1) / ARM
				local p = at(i, u)
				local along = (at(i, math.min(1, u + 0.01)) - at(i, math.max(0, u - 0.01))).Unit
				point.CFrame = CFrame.fromMatrix(p, along, Vector3.zAxis:Cross(along), Vector3.zAxis)
			end
			for k, beam in arm.beams do
				local long = (arm.points[k + 1].Position - arm.points[k].Position).Magnitude
				beam.CurveSize0, beam.CurveSize1 = long / 3, long / 3
				local function wide(u: number): number
					return size * (0.015 + 0.13 * math.sin(math.pi * u ^ 0.8) * (if i % 2 == 0 then 0.55 else 1))
				end
				beam.Width0, beam.Width1 = wide((k - 1) / ARM), wide(k / ARM)
			end
		end
	end
	shapeSwirl(5)
	local function lightSwirl(see: number)
		for _, arm in arms do
			for k, beam in arm.beams do
				beam.Enabled = see > 0.01
				local function clear(u: number): number
					return 1 - math.clamp(see * math.min(1, u * 4) * (1 - u) ^ 0.6, 0, 1)
				end
				beam.Transparency = seq(clear((k - 1) / ARM), clear(k / ARM))
			end
		end
	end

	-- Crystals that break out of the floor round the chest, and again, larger, behind the car.
	-- Epic and up; more of them for the better ranks. Lightning jumps between their tips.
	type Crystal = { parts: { BasePart }, shape: { CFrame }, sizes: { Vector3 }, turn: number, out: number, lean: number, tall: number, side: number, late: number, tip: Vector3 }
	local crystals: { Crystal } = {}
	local crystalScale, crystalRing, crystalUp, wantUp = 1.15, 7.7, 0, 0
	local function buildCrystals()
		if #crystals > 0 or power < 0.3 then
			return
		end
		local clusters = math.min(6, math.floor(power * 6 + 0.6))
		for c = 1, clusters do
			local turn = math.rad(({ 28, 152, 50, 130, 8, 172 })[c])
			for k = 1, if low then 2 else 4 do
				local wide = ({ 0.95, 0.6, 0.5, 0.36 })[k]
				local tall = ({ 4.2, 2.6, 2, 1.3 })[k] * (0.85 + 0.3 * math.random())
				local cap = wide * 1.5
				local own: Crystal = {
					parts = {},
					shape = {},
					sizes = {},
					turn = turn + ({ 0, 0.15, -0.15, 0.27 })[k],
					out = ({ 0, 0.55, 0.35, -0.2 })[k],
					lean = ({ 0.2, 0.5, 0.42, 0.62 })[k],
					tall = tall + cap,
					side = if c % 2 == 0 then -1 else 1,
					late = 0.09 * c + 0.05 * k,
					tip = Vector3.zero,
				}
				-- Four quarters, each its own shade, so light seems to break on every face. Each is a
				-- dark foot, a bright shaft and a quarter of the point.
				for q = 0, 3 do
					local corner4 = CFrame.Angles(0, q * math.pi / 2, 0) * CFrame.new(-wide / 4, 0, wide / 4)
					for h, bit in { { 0, 0.38 }, { 0.38, 0.62 } } do
						local n = #own.parts + 1
						own.parts[n] = part(if h == 1 then "CrystalFoot" else "CrystalShaft", Vector3.one, CFrame.new(0, -4, 0), WHITE, Enum.Material.Neon)
						own.sizes[n] = Vector3.new(wide / 2, tall * bit[2], wide / 2)
						own.shape[n] = CFrame.new(0, tall * (bit[1] + bit[2] / 2), 0) * corner4
					end
					local corner = Instance.new("CornerWedgePart")
					corner.Name = "CrystalTip"
					corner.Anchored, corner.CanCollide, corner.CanQuery, corner.CanTouch, corner.CastShadow = true, false, false, false, false
					corner.TopSurface, corner.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
					corner.Material = Enum.Material.Neon
					corner.Parent = root
					local n = #own.parts + 1
					own.parts[n], own.sizes[n] = corner, Vector3.new(wide / 2, cap, wide / 2)
					own.shape[n] = CFrame.new(0, tall + cap / 2, 0) * CFrame.Angles(0, q * math.pi / 2, 0) * CFrame.new(-wide / 4, 0, wide / 4)
				end
				table.insert(crystals, own)
			end
		end
	end
	local function sizeCrystals()
		for _, c in crystals do
			for n, p in c.parts do
				p.Size = c.sizes[n] * crystalScale
			end
		end
	end
	local function placeCrystals()
		for i, c in crystals do
			local up = math.clamp((crystalUp * 1.9 - c.late) / 0.9, 0, 1)
			up = 1 - (1 - up) ^ 3
			local s = crystalScale
			local foot = floor
				* CFrame.Angles(0, c.turn, 0)
				* CFrame.new(crystalRing + c.out * s, -1, 0)
				* CFrame.Angles(0, 0, -c.lean)
				* CFrame.new(0, (up - 1) * (c.tall + 0.9) * s - 0.3 * s, 0)
				* CFrame.Angles(0, i * 1.3, 0)
			for n, p in c.parts do
				local at = c.shape[n]
				p.CFrame = foot * (CFrame.new(at.Position * s) * at.Rotation)
			end
			c.tip = floor:PointToObjectSpace((foot * CFrame.new(0, c.tall * s, 0)).Position)
		end
	end
	local function glowCrystals(level: number)
		for i, c in crystals do
			local breath = 0.5 + 0.5 * math.sin(clock * 2.2 + i * 1.7)
			local tint = if i % 4 == 0 then second else color
			for n, p in c.parts do
				local shade = ({ 0.62, 1, 0.8, 0.46 })[math.ceil(n / 3)]
				local h = (n - 1) % 3 -- 0 foot, 1 shaft, 2 point
				local lit = (if h == 0 then 0.16 elseif h == 1 then 0.42 else 0.74) * shade + 0.07 * breath + 0.16 * level
				p.Color = deep:Lerp(tint, math.min(1, lit))
			end
		end
	end

	-- Low mist in the second colour, kept clear of the floor so no puff is cut by it.
	local mistBox = part("MistBox", Vector3.new(15, 0.4, 15), CFrame.new(0, 2.1, 0), WHITE, Enum.Material.SmoothPlastic)
	mistBox.Transparency = 1
	local mist = emitter(mistBox, {
		Texture = SOFT,
		Size = fade({ { 0, 2.4 }, { 1, 4.4 } }),
		Transparency = fade({ { 0, 1 }, { 0.3, 0.84 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.2, 2.2),
		Speed = NumberRange.new(0.2, 0.9),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-25, 25),
		Rate = 0,
	})

	-- Arcs from tip to tip, a new crooked path every few frames.
	type Bolt = { points: { Attachment }, beams: { Beam }, side: number }
	local bolts: { Bolt } = {}
	local boltAt = 0
	local BENDS = 7
	local function buildBolts()
		if #bolts > 0 or #crystals == 0 then
			return
		end
		for i = 1, math.max(1, math.floor((1 + power * 5) * (if low then 0.5 else 1))) do
			local bolt: Bolt = { points = {}, beams = {}, side = if i % 2 == 0 then -1 else 1 }
			for k = 1, BENDS + 1 do
				bolt.points[k] = spot(Vector3.zero)
			end
			for k = 1, BENDS do
				local beam = Instance.new("Beam")
				beam.Attachment0, beam.Attachment1 = bolt.points[k], bolt.points[k + 1]
				beam.FaceCamera = true
				beam.Segments = 1
				beam.LightEmission = 1
				beam.LightInfluence = 0
				beam.Brightness = 3
				beam.Color = ColorSequence.new(hot)
				beam.Parent = hub
				bolt.beams[k] = beam
			end
			bolts[i] = bolt
		end
	end
	local function crackle()
		local open = phase == "Prize"
		for _, bolt in bolts do
			local on = math.random() < (if open then 0.4 else 0.25 + 0.5 * leak) and crystalUp > 0.75
			-- Only between crystals on one side: an arc must never cross the chest or the car.
			local tips = {}
			for _, c in crystals do
				if c.side == bolt.side then
					table.insert(tips, c.tip)
				end
			end
			on = on and #tips > 1
			local from, to = Vector3.zero, Vector3.zero
			if on then
				local pick = math.random(#tips)
				from, to = tips[pick], tips[(pick + math.random(#tips - 1) - 1) % #tips + 1]
			end
			local wide = (0.1 + math.random() * 0.08) * crystalScale
			local loose = (to - from).Magnitude * 0.3
			for k, a in bolt.points do
				local u = (k - 1) / BENDS
				local arch = math.sin(u * math.pi)
				a.Position = from:Lerp(to, u) + Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * loose * arch
			end
			for k, beam in bolt.beams do
				beam.Enabled = on
				beam.Width0 = wide * (1 - 0.6 * math.abs((k - 1) / BENDS * 2 - 1))
				beam.Width1 = wide * (1 - 0.6 * math.abs(k / BENDS * 2 - 1))
			end
		end
	end

	local function recolour()
		hot = color:Lerp(WHITE, 0.55)
		local pair = PALETTES[math.clamp(math.floor(power * 7 + 1.5), 1, #PALETTES)]
		second, deep = pair[1], pair[2]
		color = pair[3] or color
		hot = color:Lerp(WHITE, 0.55)
		local other = ColorSequence.new(second)
		local plain, bright = ColorSequence.new(color), ColorSequence.new(color, hot)
		for _, e in emitters do
			e.Color = if e == near or e == intake or e == mist
				then other
				elseif e == haze or e == aura then plain
				elseif e == rising or e == firework or e == fountain then ColorSequence.new(second, hot)
				else bright
		end
		for i, r in shafts do
			r.beam.Color = if i % 3 == 0 then ColorSequence.new(hot) elseif i % 3 == 1 then other else plain
		end
		for i, r in spokes do
			r.beam.Color = if i > spokeCount then other elseif i % 2 == 0 then plain else ColorSequence.new(hot)
		end
		for i, r in sweeps do
			r.beam.Color = if i % 2 == 0 then other else plain
		end
		pillar[1].beam.Color, pillar[2].beam.Color = plain, ColorSequence.new(hot)
		for i, arm in arms do
			for k, beam in arm.beams do -- white-hot at the heart, the rank's two colours outside
				local tint = if i % 2 == 0 then second else color
				beam.Color = ColorSequence.new(hot:Lerp(tint, math.min(1, (k - 1) / ARM * 1.8)), hot:Lerp(tint, math.min(1, k / ARM * 1.8)))
			end
		end
		for _, bolt in bolts do
			for _, beam in bolt.beams do
				beam.Color = ColorSequence.new(hot)
			end
		end
		for _, g in glints do
			g.e.Color = ColorSequence.new(WHITE, hot)
		end
		rim.Color = color:Lerp(rgb(0, 0, 0), 0.45)
		inner.Color = color
		rimLeft.Color, rimRight.Color = color:Lerp(WHITE, 0.15), second
		for _, wall in walls do
			wall.Color = deep:Lerp(rgb(0, 0, 0), 0.4)
		end
		disc.Color = deep:Lerp(rgb(40, 42, 56), 0.35)
	end
	recolour()

	-- The chest is built round the origin; carry whatever setLid just moved up to the stage.
	-- `jig` throws the whole chest about (hops, tilts) without touching the lid's own motion.
	local jig = CFrame.new()
	local pieces: { BasePart } = {}
	local rest: { [BasePart]: CFrame } = {}
	for _, d in chest:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(pieces, d)
			rest[d] = d.CFrame
		end
	end
	local function carry()
		for _, d in pieces do
			if d.CFrame.Y < HOME.Y / 2 then
				rest[d] = d.CFrame
			end
			d.CFrame = floor * jig * rest[d]
		end
	end
	setLid(0)
	carry()
	chest.Parent = root
	-- What pours out of this very box (its own colours; the rank's colour is the stage's).
	local flow = ChestFlow.World(root, floor, chest.Name, low)
	local lockGlint = emitter(spot(CrateModel.KeyHole + Vector3.new(0, 0, 0.3)), {
		Size = fade({ { 0, 0.1 }, { 0.3, 0.7 }, { 1, 0 } }),
		Lifetime = NumberRange.new(0.25, 0.6),
		Speed = NumberRange.new(3, 9),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		Brightness = 2,
	})

	-- Screen: hide every other gui, take the camera, keep both to give back.
	local hidden: { ScreenGui } = {}
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	-- Every frame, because several HUD parts switch themselves back on. OnStage: part of the show (the reroll sheet).
	local function hideOthers()
		for _, g in if playerGui then playerGui:GetChildren() else {} do
			if g:IsA("ScreenGui") and g ~= ownGui and g.Enabled and not g:GetAttribute("OnStage") then
				g.Enabled = false
				if not table.find(hidden, g) then
					table.insert(hidden, g)
				end
			end
		end
	end
	hideOthers()
	local camera = workspace.CurrentCamera
	local oldCFrame, oldFov = camera.CFrame, camera.FieldOfView
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "BoxStageGrade"
	grade.Contrast = 0.06
	grade.Saturation = 0.16
	grade.Parent = camera
	-- The lens: the skyline melts away behind whatever is being filmed.
	local lens: DepthOfFieldEffect? = nil
	if not low then
		local d = Instance.new("DepthOfFieldEffect")
		d.Name = "BoxStageLens"
		d.NearIntensity = 0
		d.FarIntensity = 0.3
		d.InFocusRadius = 16
		d.Parent = camera
		lens = d
	end
	-- Film bars that close in for the opening and slide off for the result.
	local bars: { Frame } = {}
	for i = 0, 1 do
		local bar = Instance.new("Frame")
		bar.Name = "FilmBar"
		bar.AnchorPoint = Vector2.new(0, i)
		bar.Position = UDim2.fromScale(0, i)
		bar.Size = UDim2.new(1, 0, 0, 0)
		bar.BackgroundColor3 = rgb(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.ZIndex = 29
		bar.Parent = ownGui
		bars[i + 1] = bar
	end
	local barsIn = 0

	-- The stage's own daylight, whatever the clock outside. The spot lights only add to it: the
	-- engine drops them on weak devices. The day/night values keep arriving from the server
	-- meanwhile, so the newest ones are remembered and given back.
	local ownLight: { [string]: any } = {
		Ambient = rgb(168, 168, 188),
		OutdoorAmbient = rgb(168, 168, 188),
		Brightness = 0.6,
		ExposureCompensation = 0,
	}
	local worldLight: { [string]: any } = {}
	local setLight: { [string]: any } = {} -- as the engine stored it (rounded)
	local function holdLight()
		for name, value in ownLight do
			local now = (Lighting :: any)[name]
			if now ~= setLight[name] then
				worldLight[name] = now;
				(Lighting :: any)[name] = value
				setLight[name] = (Lighting :: any)[name]
			end
		end
	end
	holdLight()
	-- The street's brown evening haze and colour grade would muddy every rank's colours up here, so
	-- they rest while the stage is up. Same rule: remember the newest value, give it back.
	type Held = { object: any, name: string, value: any, was: any, kept: any? }
	local held: { Held } = {}
	for _, e in Lighting:GetChildren() do
		if e:IsA("Atmosphere") then
			table.insert(held, { object = e, name = "Density", value = 0, was = e.Density })
			table.insert(held, { object = e, name = "Haze", value = 0, was = e.Haze })
		elseif e:IsA("BloomEffect") then -- the street's night bloom would turn a pale chest into a white blob
			table.insert(held, { object = e, name = "Intensity", value = 0.42, was = e.Intensity })
			table.insert(held, { object = e, name = "Threshold", value = 1.8, was = e.Threshold })
		elseif e:IsA("ColorCorrectionEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect") then
			table.insert(held, { object = e, name = "Enabled", value = false, was = e.Enabled })
		end
	end
	local function holdWorld()
		for _, h in held do
			local now = h.object[h.name]
			if now ~= h.kept then
				h.was = now
				h.object[h.name] = h.value
				h.kept = h.object[h.name] -- as the engine rounded it
			end
		end
	end
	holdWorld()

	local since = 0 -- clock when the phase began
	local revs, beat = 0, 0
	local swirlSpin, glowAt = 0, 0
	local prize: Model? = nil
	local prizeRest = CFrame.new()
	local prizeSize = 10
	local prizeHeart = 2 -- half the car's height
	local lastEye = Vector3.new(0, 4, 25)
	local turned = CFrame.new() -- the car's turn this frame
	local introFor = 0 -- seconds of close shots before the whole car is shown
	local tailOn = false -- a nitro: keep the exhausts in view instead of turning all the way
	local shell: Highlight? = nil
	local function enter(name: string)
		phase, since = name, clock
	end

	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value, function(dt: number)
		dt = math.min(dt, 0.05)
		clock += dt
		hideOthers()
		holdLight()
		holdWorld()
		local age = clock - since
		beat = math.max(0, beat - dt * 5)
		local open = phase == "Burst" or phase == "Prize"
		local kick = if open then math.exp(-age * 2.4) else 0

		if math.abs(radius - wantRadius) > 0.02 then
			radius += (wantRadius - radius) * math.min(1, dt * 7)
			shapeRing()
		end

		-- Rev counter: idles with the cards, climbs with the rattle, bounces off its limit after.
		local target = if phase == "Wait" or phase == "Key"
			then 0.12 + 0.2 * beat
			elseif phase == "Rattle" then 0.15 + leak * (0.35 + 0.5 * power)
			else 0.55 + 0.45 * power + 0.05 * math.sin(clock * 9)
		revs += (target - revs) * math.min(1, dt * 12)
		for i, p in ticks do
			local lit = i / TICKS <= revs
			if lit then
				p.Color = if i / TICKS > 0.84 then rgb(255, 60, 60) else color:Lerp(rgb(0, 0, 0), 0.35 * (1 - kick))
			else
				p.Color = rgb(36, 36, 48)
			end
		end
		for i, p in lamps do
			local pod = math.ceil(i / 2)
			local on = phase == "Rattle" and leak * 5 >= pod - 0.6
			p.Color = if on
				then rgb(255, 40, 36)
				elseif open then rgb(20, 60, 34):Lerp(rgb(90, 255, 140), math.max(kick, 0.35))
				else rgb(44, 11, 13)
		end

		-- Light out of the chest.
		local level = if phase == "Rattle"
			then leak * (0.45 + 0.2 * math.sin(clock * 37))
			elseif phase == "Burst" then math.min(1, age / 0.12)
			else 0
		local tall = (2 + level * (11 + 13 * power)) * (1 + kick * 0.5)
		for i, r in shafts do
			if phase == "Prize" then
				r.beam.Enabled = false
				continue
			end
			local lean = r.base * 0.95 + math.sin(clock * 0.8 + r.seed) * 0.07
			local way = Vector3.new(math.sin(lean), math.cos(lean), 0.25 * math.sin(r.seed)) * tall * (0.75 + 0.35 * math.sin(r.seed * 3))
			r.beam.Width0 = 0.5 + level * (1.5 + 1.3 * power)
			r.beam.Width1 = r.beam.Width0
			aim(r, mouth, way, level * (0.4 + 0.15 * power) * (0.65 + 0.35 * math.sin(clock * 6 + i)))
		end
		local shoot = if phase == "Burst" then math.min(1, age / 0.16) else 0
		for i, r in pillar do
			r.beam.Enabled = shoot > 0
			if shoot > 0 then
				r.beam.Width0 = if i == 1 then 2.6 + 4.4 * power else 0.8 + 1.2 * power
				r.beam.Width1 = r.beam.Width0 * 1.5
				aim(
					r,
					mouth,
					Vector3.new(0, (12 + 22 * power) * shoot, 0),
					shoot * math.exp(-age * 0.8) * (if i == 1 then 0.3 else 0.34)
				)
			end
		end
		local grown = if phase == "Rattle" then (leak - 0.2) / 0.8 * 1.15 elseif phase == "Burst" then 2 else 0
		for i, c in cracks do
			local lit = math.clamp((grown - c.from) * 5, 0, 1)
			c.part.Transparency = 1 - lit
			c.part.Color = (if i % 2 == 0 then second else color):Lerp(WHITE, 0.25 + 0.4 * math.max(kick, math.abs(math.sin(clock * 11 + i)) * 0.5))
		end
		intake.Enabled = phase == "Rattle"
		intake.Rate = (40 + 200 * leak) * (0.5 + power) * many
		inner.Brightness = level * (0.8 + 1.1 * power) + beat * 0.8
		streaks.Enabled = phase == "Burst"
		fountain.Enabled = phase == "Burst" or (phase == "Rattle" and leak > 0.35)
		haze.Enabled = phase == "Burst" or (phase == "Rattle" and leak > 0.15)
		flow.Step(dt, phase, leak, power)

		-- The city behind.
		local lift = if phase == "Rattle" then leak * 0.5 elseif open then 0.75 else 0.25 + 0.25 * beat
		for _, t in towers do
			local front = if open then math.exp(-((age * 75 - t.far + 30) / 9) ^ 2) else 0 -- the light running out
			local haze = if t.row == 1 then 0.07 else 0.17 -- further away is paler, like real air
			t.body.Color = deep:Lerp(if t.row == 1 then color else second, haze * (0.45 + 0.45 * math.min(1, lift)) + front * 0.06)
			for k, band in t.bands do
				local blink = math.max(0, math.sin(clock * (0.5 + k * 0.23) + t.seed * (k + 2))) ^ 2
				band.Color = deep:Lerp(if k == 2 then hot elseif k == 3 then second else color, math.min(1, 0.06 + blink * lift * 0.8 + front))
			end
		end
		for i, p in gridAcross do
			local u = (i - 1 + clock * (0.35 + lift)) % 9
			p.CFrame = floor * CFrame.new(0, -4.9, -103 + u * 8)
			p.Color = deep:Lerp(second, (0.08 + 0.4 * lift) * u / 9)
		end
		for _, p in gridAlong do
			p.Color = deep:Lerp(second, 0.06 + 0.18 * lift)
		end
		-- Comets: they wind round the charging chest, shoot up with the blast, then race the car.
		local racing = phase == "Prize" and prize ~= nil and age > math.max(0.35, introFor)
		local winding = phase == "Rattle" or (phase == "Burst" and age < 0.5)
		for i, c in comets do
			if (racing or (winding and power > 0.1)) and i <= 1 + math.floor(power * 2.6) then
				local a = clock * (if winding then 7 else 2.3 + 0.35 * i) + i * TAU / 3
				local r = radius * (0.98 + 0.05 * i)
				local y = 1.6 + 1.3 * math.sin(a * 0.7 + i * 2)
				if winding then
					r = 5 - 1.4 * leak
					y = 1.9 + 1.5 * math.sin(clock * 3 + i * 2) + (if phase == "Burst" then age * 46 else 0)
				end
				c.head.Color = hot
				c.head.CFrame = floor * CFrame.new(math.cos(a) * r, y, math.sin(a) * r)
				c.trail.Color = ColorSequence.new(if i % 2 == 0 then color else second)
				c.trail.Enabled = true
			else
				c.trail.Enabled = false
				c.head.CFrame = away
			end
		end
		if phase == "Prize" and power > 0.35 and clock > nextShot then
			nextShot = clock + (1.5 - 0.9 * power) * (0.7 + math.random() * 0.6)
			sky.Position = Vector3.new((math.random() - 0.5) * 62, 8 + math.random() * 12, -34 - math.random() * 12)
			firework:Emit(math.floor((26 + 40 * power) * many))
		end

		-- Behind the car: a slow wheel of light, a breathing glow, search beams.
		local show = if phase == "Prize" then math.min(1, age / 0.25) else 0
		aura.Enabled = show > 0
		for i, r in spokes do
			if show <= 0 then
				r.beam.Enabled = false
				continue
			end
			r.beam.Enabled = true
			local turn = r.base + clock * (if i > spokeCount then -0.09 else 0.13) * (1 + power)
			local shimmer = 0.35 + 0.65 * math.sin(clock * 1.3 + r.seed) ^ 2
			-- Exactly behind the middle of the car as the camera sees it, square to the view.
			local view = CFrame.lookAt(Vector3.new(0, prizeHeart, 0), lastEye)
			aim(
				r,
				view * Vector3.new(0, 0, 12),
				view:VectorToWorldSpace(Vector3.new(math.cos(turn), math.sin(turn), 0)) * (26 + 16 * power + 14 * kick),
				shimmer * (0.2 + 0.26 * power) + kick * 0.45
			)
		end
		for i, r in sweeps do
			local used = i <= (if power > 0.35 then 6 elseif power > 0.2 then 4 else 2)
			local side = if i % 2 == 0 then 1 else -1
			local at = Vector3.new(side * (7 + i * 2.6), 25, -12 - i)
			local lean = -side * (0.3 + 0.32 * math.sin(clock * (0.6 + i * 0.09) + i * 1.7))
			aim(r, at, Vector3.new(math.sin(lean), -math.cos(lean), 0) * 25, if used then 0.1 + show * (0.22 + 0.2 * power) else 0)
		end
		for _, h in hoops do
			drawHoop(h)
		end
		-- The swirl turns faster as the chest charges, then opens as a portal behind the car.
		local swirlSee, swirlWant, swirlAt = 0, swirlSize, CFrame.new()
		if phase == "Prize" then
			local grow = 1 - math.exp(-age * 4)
			swirlWant = prizeSize * 0.64 * grow
			swirlSee = if power < 0.2 then 0 else (0.35 + 0.4 * power) * math.min(1, age * 3) + kick * 0.3 -- Rare and up
			-- Always straight behind the car as the camera sees it, and facing the camera.
			swirlAt = CFrame.Angles(0, math.atan2(lastEye.X, lastEye.Z), 0) * CFrame.new(0, prizeSize * 0.64 - 0.3, -prizeSize - 1.5)
			swirlSpin += dt * (1.1 + 5 * kick)
		else
			swirlWant = if phase == "Burst" then 5.2 + 1.2 * math.min(1, age * 4) else 4.7 + 0.5 * leak
			swirlSee = if phase == "Wait" then 0.16 + 0.12 * beat elseif phase == "Burst" then 0.9 else 0.25 + 0.65 * leak
			swirlAt = CFrame.new(0, 0.07, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
			swirlSpin += dt * (if phase == "Wait" then 0.7 elseif phase == "Burst" then 9 else 1.5 + 6 * leak)
		end
		if math.abs(swirlWant - swirlSize) > 0.04 then
			shapeSwirl(math.max(swirlWant, 0.1))
		end
		lightSwirl(swirlSee)
		swirl.CFrame = floor * swirlAt * CFrame.Angles(0, 0, -swirlSpin)
		mist.Enabled = phase ~= "Wait" and phase ~= "Prize"
		mist.Rate = (10 + 26 * leak) * many

		if #crystals > 0 and (clock > glowAt or math.abs(wantUp - crystalUp) > 0.003) then
			wantUp = if phase == "Rattle" then math.clamp((leak - 0.15) * 1.7, 0, 1) elseif phase == "Prize" then 1 else crystalUp
			if math.abs(wantUp - crystalUp) > 0.003 then
				crystalUp += (wantUp - crystalUp) * math.min(1, dt * (if phase == "Prize" then 4.5 else 9))
				placeCrystals()
			end
			glowAt = clock + 0.05
			glowCrystals(math.max(kick, if phase == "Rattle" then leak * 0.6 else 0))
		end
		if #bolts > 0 and clock > boltAt then
			boltAt = clock + 0.08
			crackle()
		end

		for _, s in shards do
			if not s.live then
				continue
			end
			s.v += Vector3.new(0, -30 * dt, 0)
			s.p += s.v * dt
			if s.p.Y < -0.5 and s.v.Y < 0 then
				if s.v.Magnitude < 6 then
					s.live = false -- lies where it fell
					if s.trail then
						s.trail.Enabled = false
					end
				end
				s.p = Vector3.new(s.p.X, -0.5, s.p.Z)
				s.v = Vector3.new(s.v.X * 0.55, -s.v.Y * 0.4, s.v.Z * 0.55)
				s.spin *= 0.6
			elseif s.trail and s.live then
				s.trail.Enabled = true
			end
			s.rot *= CFrame.Angles(s.spin.X * dt, s.spin.Y * dt, s.spin.Z * dt)
			s.part.CFrame = floor * CFrame.new(s.p) * s.rot
		end

		local calm = phase == "Wait" or phase == "Key"
		keyLight.Brightness = if phase == "Prize" then 1.1 elseif calm then 1.5 - 0.5 * barsIn else 0.9
		fillLight.Brightness = if phase == "Prize" then 0.5 elseif calm then 1.1 - 0.4 * barsIn else 0.6
		rimLeft.Brightness = 1 + show * (0.5 + 0.8 * power) + kick * (if phase == "Burst" then 0.6 else 3)
		rimRight.Brightness = rimLeft.Brightness
		grade.Brightness = kick * (0.1 + 0.12 * power)

		-- Camera. It cranes down onto the chest, cuts in close as the chest charges (more cuts for
		-- the better ranks), is thrown back and looks up the pillar of light, films the car in one
		-- or two close passes, then pulls out and drifts round it.
		local eye, look, fov
		local jitter, roll = 0, 0
		local heroAge = age - introFor
		if phase == "Prize" and heroAge < 0 then
			local u = age / introFor
			local r = prizeSize
			if introFor < 1.5 or u < 0.5 then
				local v = if introFor < 1.5 then u else u * 2
				local a = -1.05 + 0.55 * v -- low, sliding across the nose
				eye = Vector3.new(math.sin(a) * r * 1.8, prizeHeart * (0.7 + 0.35 * v), math.cos(a) * r * 1.8)
				look = Vector3.new(-0.38 * r * 0.35, prizeHeart * 0.95, 0.92 * r * 0.35)
				fov = 38
				roll = -0.05
			else
				local v = u * 2 - 1
				local a = 1.2 - 0.6 * v -- high over the roof
				eye = Vector3.new(math.sin(a) * r * 1.65, prizeHeart * (4.4 - 1.1 * v), math.cos(a) * r * 1.65)
				look = Vector3.new(0, prizeHeart * 0.9, 0)
				fov = 42
				roll = 0.06
			end
			jitter = kick * (0.02 + 0.12 * power)
		elseif phase == "Prize" then
			local far = prizeSize / math.tan(math.rad(20)) * (1.02 + (if introFor > 0 then -0.32 else 0.55) * math.exp(-heroAge * 2.2))
			local size = camera.ViewportSize
			far *= math.max(1, 1.45 / math.max(size.X / math.max(size.Y, 1), 0.5))
			local a = 0.28 * math.sin(clock * 0.27)
			eye = Vector3.new(math.sin(a) * far, far * 0.17 + 1.2, math.cos(a) * far)
			look = Vector3.new(0, 0.9 - far * 0.045, 0)
			fov = 40 + 14 * kick
			jitter = kick * (0.05 + 0.5 * power)
		elseif phase == "Burst" then
			local back = 1 - math.exp(-age * 5)
			local far = 10 + back * (8 + 4 * power)
			local a = 0.2 + 0.1 * age
			eye = Vector3.new(math.sin(a) * far, 2.2 + back * 1.2, math.cos(a) * far)
			look = Vector3.new(0, 2.6 + (1 - math.exp(-age * 3)) * (1.6 + 1.6 * power), 0)
			fov = 44 + kick * 18
			jitter = kick * (0.1 + 0.5 * power)
		elseif phase == "Rattle" then
			local u = math.clamp((leak - 0.2) / 0.8, 0, 1)
			local shot = if power > 0.5 then (if u < 0.36 then 1 elseif u < 0.7 then 2 else 3) elseif power > 0.2 and u > 0.52 then 2 else 1
			if shot == 1 then
				local far = 14.6 - 5 * u
				local a = 0.5 - 0.35 * u
				eye, look, fov = Vector3.new(math.sin(a) * far, 5.4 - 2 * u, math.cos(a) * far), Vector3.new(0, 1.9, 0), 42
				roll = 0.04 * u
			elseif shot == 2 then -- a low corner, looking along the front
				eye, look, fov = Vector3.new(-5.4 + 1.6 * u, 0.9 + 0.5 * u, 6.8 - u), Vector3.new(0.3, 1.75, 0.4), 40
				roll = -0.09
			else -- over the lid, the cracks running out below
				eye, look, fov = Vector3.new(2.6 - 2 * u, 12.5 - 3.4 * u, 7.6 - 1.4 * u), Vector3.new(0, 1.2, 0), 46
				roll = 0.12 * u
			end
			jitter = u * u * (0.03 + 0.1 * power)
		elseif phase == "Key" then -- close on the lock, from the side the key comes in on
			local u = math.min(1, age / 0.85)
			eye, look, fov = Vector3.new(7.4 - 0.7 * u, 3.6 - 0.5 * u, 8.6 - 1.5 * u), Vector3.new(0.2, 1.45, 2.1 - 0.3 * u), 36
			roll = 0.05 * u
		else
			local down = math.exp(-clock * 2.6)
			local far = 13.6 + 15 * down
			local a = 0.55 + 0.12 * math.sin(clock * 0.5) + 1.2 * down
			eye = Vector3.new(math.sin(a) * far, 5.6 + 11 * down, math.cos(a) * far)
			look = Vector3.new(0, -0.4, 0)
			fov = 46 - 1.2 * beat
		end
		-- A steady hand never quite holds still; shakes come from smooth noise, not from jumps.
		local nudge = Vector3.new(math.noise(clock * 24, 1.5), math.noise(clock * 24, 9.5), 0) * 2 * jitter
			+ Vector3.new(math.noise(clock * 0.5, 3.5), math.noise(clock * 0.5, 6.5), 0) * 0.35
		camera.CFrame = floor * CFrame.lookAt(eye + nudge, look + nudge * 0.6) * CFrame.Angles(0, 0, roll)
		camera.FieldOfView = fov
		lastEye = eye
		if lens then
			lens.FocusDistance = (eye - look).Magnitude
			lens.InFocusRadius = if phase == "Prize" then prizeSize * 1.5 else 11
		end
		local wantBars = if phase == "Key" or phase == "Rattle" or phase == "Burst" or (phase == "Prize" and heroAge < 0) then 1 else 0
		barsIn += (wantBars - barsIn) * math.min(1, dt * 9)
		for _, bar in bars do
			bar.Size = UDim2.fromScale(1, 0.095 * barsIn)
		end

		local model = prize
		if model then
			turned = if tailOn
				then CFrame.Angles(0, -0.75 + 0.35 * math.sin(age * 0.6) - 1.6 * math.exp(-age * 1.8), 0)
				else CFrame.Angles(0, 0.75 + (if heroAge < 0 then age * 0.1 else introFor * 0.1 + heroAge * 0.38) + (if introFor > 0 then 2 else (1 - math.exp(-age * 1.8)) * 2), 0)
			model:PivotTo(floor * turned * prizeRest)
			-- One glint at a time, on a point that faces the viewer.
			if clock > nextGlint and age > 0.6 and #shinePoints > 0 then
				nextGlint = clock + (0.3 - 0.14 * power) * (0.6 + math.random() * 0.8) * (if low then 2 else 1)
				for _, g in glints do
					if clock > g.ends then
						for _ = 1, 8 do
							local pick = shinePoints[math.random(#shinePoints)]
							local p, n = turned * pick.p, turned:VectorToWorldSpace(pick.n)
							if n:Dot((eye - p).Unit) > 0.2 then
								g.point, g.ends = pick.p + pick.n * 0.06, clock + 0.85
								g.at.Position = p + n * 0.06
								g.e:Emit(1)
								break
							end
						end
						break
					end
				end
			end
			for _, g in glints do
				if g.point then
					g.at.Position = turned * g.point
				end
			end
			if shell then
				shell.FillTransparency = math.min(1, age / 0.6)
				if age > 0.6 then
					shell:Destroy()
					shell = nil
				end
			end
		end
	end)
	root.Parent = workspace

	local stage = {}
	-- Stands a copy of the prize under the floor, out of sight, so its meshes are really drawn (and
	-- so really loaded) by the time the lid opens. Preloading alone let a car turn up seconds late.
	local warmed: Model? = nil
	function stage.Warm(template: Model)
		local copy = template:Clone()
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
			elseif not (d:IsA("Model") or d:IsA("Folder") or d:IsA("SurfaceAppearance")) then
				d:Destroy()
			end
		end
		local box, size = copy:GetBoundingBox()
		local rest = CFrame.new(box.Position):Inverse() * copy:GetPivot()
		copy:PivotTo(floor * CFrame.new(0, -3 - size.Y / 2, 0) * rest)
		copy.Parent = root
		warmed = copy
	end
	function stage.Pulse(tint: Color3)
		if phase == "Wait" then
			color = tint
			beat = 1
			rim.Color = tint:Lerp(rgb(0, 0, 0), 0.45)
			inner.Color = tint
		end
	end
	-- The box's own key: 0 = out of sight, flies in, goes home at 0.62 and has turned at 1.
	local placeKey: ((CFrame) -> ())? = nil
	local keyParts: { BasePart } = {}
	local homeYet = false
	function stage.Key(u: number)
		if not placeKey then
			placeKey, keyParts = ChestFlow.Key(chest.Name, 0.72, chest)
			enter("Key")
		end
		local fly = 1 - (1 - math.clamp(u / 0.42, 0, 1)) ^ 3
		local push = math.clamp((u - 0.42) / 0.2, 0, 1) ^ 2
		local twist = math.clamp((u - 0.7) / 0.3, 0, 1)
		twist = twist * twist * (3 - 2 * twist)
		local hole = CrateModel.KeyHole
		local from, front = Vector3.new(3.6, 4.6, 7), Vector3.new(hole.X, hole.Y, hole.Z + 0.9)
		local tip = from:Lerp(front, fly):Lerp(Vector3.new(hole.X, hole.Y, hole.Z - 0.95), push)
		-- The key is built standing; lay it down so its shaft points into the box.
		local pose = CFrame.new(tip)
			* CFrame.Angles(0, 0.9 * (1 - fly), -math.pi / 2 * twist + 3 * (1 - fly))
			* CFrame.Angles(math.pi / 2, 0, 0)
		;(placeKey :: any)(floor * pose)
		if push >= 1 and not homeYet then
			homeYet = true
			lockGlint.Color = ColorSequence.new((CrateModel.Colors(chest.Name)))
			lockGlint:Emit(if low then 6 else 16)
		end
		if u >= 1 then -- from here it is part of the chest
			for _, d in keyParts do
				if not rest[d] then
					table.insert(pieces, d)
					rest[d] = floor:ToObjectSpace(d.CFrame)
				end
			end
			lockGlint:Emit(if low then 8 else 24)
		end
	end
	function stage.Charge(tint: Color3, strength: number)
		color, power = tint, math.clamp(strength, 0, 1)
		recolour()
		buildCrystals()
		buildBolts()
		sizeCrystals()
		placeCrystals()
		enter("Rattle")
	end
	-- The chest hops five times on the way up and lands on the caller's thumps.
	local landed = 0
	function stage.Rattle(amount: number, lid: number)
		leak = amount
		local u = math.clamp((amount - 0.2) / 0.8, 0, 1)
		local jolt = u * 5 + 0.6
		local up = math.sin(math.pi * math.clamp((jolt % 1) * 2 - 1, 0, 1))
		local side = if math.floor(jolt) % 2 == 0 then 1 else -1
		jig = CFrame.new(0, up * (0.22 + 0.4 * u) * (0.7 + 0.5 * power), 0) * CFrame.Angles(0.02 * up, 0, 0.05 * up * side)
		if math.floor(jolt) > landed then
			landed = math.floor(jolt)
			puff:Emit(math.floor((8 + 14 * u) * many))
			wave(0, 4.5 + 5 * u, 0.12, true)
		end
		setLid(lid)
		carry()
	end
	function stage.Lid(amount: number)
		local age = clock - since
		local tilt = 0.1 * math.exp(-age * 4) * math.cos(age * 14) -- rocked back by the blast
		jig = CFrame.new(0, math.abs(tilt) * 1.6, 0) * CFrame.Angles(-tilt, 0, 0)
		setLid(amount)
		carry()
	end
	function stage.Burst()
		enter("Burst")
		flow.Burst(power)
		streaks:Emit(math.floor((60 + 160 * power) * many))
		fountain:Emit(math.floor((20 + 60 * power) * many))
		throwShards(math.floor((14 + 50 * power) * many), mouth, 13 + 8 * power)
		puff:Emit(math.floor(34 * many))
		wave(0, 16 + 10 * power, 0.12, true)
		for i = 0, 1 + math.floor(power * 3) do
			wave(i * 0.12, 13 + 12 * power + i * 3, if i % 2 == 0 then -0.5 else 2.6)
		end
	end
	-- Returns the seconds of close shots before the whole car is in view (`quick` = none).
	function stage.Prize(model: Model?, tint: Color3, strength: number, showTail: boolean?, quick: boolean?): number
		tailOn = showTail == true
		introFor = if quick or tailOn or not model or strength < 0.2 then 0 elseif strength < 0.5 then 1.2 else 2.3
		color, power = tint, math.clamp(strength, 0, 1)
		recolour()
		chest.Parent = nil
		for _, p in gantry do -- it would stand behind the title
			p:Destroy()
		end
		for _, p in lamps do
			p:Destroy()
		end
		table.clear(lamps)
		enter("Prize")
		if model then
			local box, size = model:GetBoundingBox()
			prizeRest = (CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))):Inverse() * model:GetPivot()
			local reach = math.max(size.X, size.Z)
			prizeSize = math.max(reach * 0.62, 6)
			wantRadius = reach * 0.6
			prizeHeart = size.Y * 0.5
			model.Parent = root
			-- Feel for the bodywork from every side.
			model:PivotTo(floor * prizeRest)
			local ray3 = RaycastParams.new()
			ray3.FilterType = Enum.RaycastFilterType.Include
			ray3.FilterDescendantsInstances = { model }
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanQuery = true
				end
			end
			for i = 1, 72 do
				local a = i * 2.39996 -- golden angle: even all round
				local high = size.Y * (0.28 + 0.66 * ((i * 0.618) % 1))
				local from = Vector3.new(math.cos(a) * reach, high + size.Y * 0.25, math.sin(a) * reach)
				local to = Vector3.new(0, high * 0.8, math.sin(a) * size.Z * 0.3)
				local hit = workspace:Raycast(floor * from, floor:VectorToWorldSpace((to - from) * 1.2), ray3)
				if hit then
					table.insert(shinePoints, { p = floor:PointToObjectSpace(hit.Position), n = floor:VectorToObjectSpace(hit.Normal) })
				end
			end
			prize = model
			if warmed then
				warmed:Destroy()
				warmed = nil
			end
			local h = Instance.new("Highlight")
			h.FillColor = hot
			h.FillTransparency = 0
			h.OutlineTransparency = 1
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Adornee = model
			h.Parent = root
			shell = h
		end
		if model then -- the crystals come up again, larger and further out, round the back
			buildCrystals()
			buildBolts()
			crystalScale, crystalRing, crystalUp = 1.35 + 0.4 * power, prizeSize * 1.5, 0
			sizeCrystals()
			placeCrystals()
		end
		rising.Rate = (30 + 60 * power) * many
		rising:Emit(math.floor((30 + 60 * power) * many))
		streaks:Emit(math.floor((30 + 120 * power) * many))
		throwShards(math.floor((16 + 48 * power) * many), Vector3.new(0, 1.5, 0), 15 + 9 * power)
		for i = 0, 1 + math.floor(power * 3) do
			-- flat ones only while the camera is close: an upright ring would cut across the car
			wave(i * 0.14, 20 + 12 * power, if introFor > 0 or i % 2 == 0 then -0.4 else 3, if introFor > 0 then true else nil)
		end
		return introFor
	end
	local closed = false
	function stage.Destroy(_self: any)
		if closed then
			return
		end
		closed = true
		RunService:UnbindFromRenderStep(STEP)
		grade:Destroy()
		if lens then
			lens:Destroy()
		end
		for _, bar in bars do
			bar:Destroy()
		end
		for _, h in held do
			h.object[h.name] = h.was
		end
		root:Destroy()
		chest:Destroy()
		camera.CFrame, camera.FieldOfView = oldCFrame, oldFov
		for name, value in worldLight do
			(Lighting :: any)[name] = value
		end
		for _, g in hidden do
			g.Enabled = true
		end
	end
	return stage
end

return BoxStage
