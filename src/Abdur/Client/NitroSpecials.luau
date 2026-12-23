--!strict
-- Highway Race nitro looks (Abdur 2026-12-23: "either on the wheels, the exhaust, the car itself
-- or flowing behind the rear smoothly"). No floating balls, stars or flat bands.
--
-- A look is a stack of layers, each one tied to a real piece of the car:
--   jet      flame out of both exhausts            tracks   what the tyres leave on the road
--   tyres    fire / smoke / snow off the tyres     rims     glowing arcs that spin with the wheels
--   echoes   see-through copies of the car left behind (Wraith)
--   skin     a glowing shell over the bodywork     arcs     lightning crawling over the bodywork
--   streams  silk or vapour flowing off the tail   sides    air rushing along both flanks
--   dust     sparks, stars or snow off the body    rings    the red Overdrive pulse
-- LOOKS (bottom of the file) says which layers each nitro of Config.BoostColors uses.
-- Everything is made when a look is chosen and only moved, faded or recoloured afterwards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Abdur = ReplicatedStorage:WaitForChild("Abdur")
local Quality = require(Abdur:WaitForChild("Quality"))
local Names = require(Abdur:WaitForChild("Names"))

local NitroSpecials = {}

export type Context = {
	car: Model,
	body: BasePart,
	rear: Attachment, -- rear centre at exhaust height, in body space
	halfLength: number,
	halfWidth: number,
	height: number,
}
export type Special = {
	update: (on: boolean, dt: number, t: number) -> (),
	destroy: () -> (),
}

-- Our own drawings (white, so any colour works; Rainbow is painted).
-- A beam or trail runs its picture from top to bottom, so these are drawn standing up.
local TEX = {
	Flow = "rbxassetid://119103055985841", -- silk strands
	Flame = "rbxassetid://124940500594323",
	Bolt = "rbxassetid://135371626234326",
	Burn = "rbxassetid://140432289414532", -- glowing cracks
	Frost = "rbxassetid://89967983248998",
	Streak = "rbxassetid://108951697737982", -- soft line of light
	Rainbow = "rbxassetid://100665217751816",
	Mist = "rbxassetid://83055532547229",
}
local LICK = "rbxassetid://70934082929623" -- 4x4 flame sheet
local GLINT = "rbxassetid://108792676689115"
local DOT = "rbxassetid://100792315668204"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local V = Vector3.new
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local sin, cos, pi = math.sin, math.cos, math.pi
local WHITE = Color3.new(1, 1, 1)
local MAX_BEND = 9 -- studs the end of a stream swings out in a turn

-- Everything a layer can read about this frame. k = 0..1 how far the effect is faded in.
type Frame = { k: number, dt: number, t: number, speed: number, moving: number, bend: number, on: boolean }
type Layer = { update: (Frame) -> (), destroy: (() -> ())? }
type Wheel = {
	part: BasePart?,
	axle: Vector3,
	position: Vector3,
	radius: number,
	width: number,
	side: number,
	rear: boolean,
}
type Rig = {
	ctx: Context,
	body: BasePart,
	low: boolean,
	wheels: { Wheel },
	outlets: { Vector3 },
	tail: number,
	nose: number,
	half: number,
	ground: number,
	belt: number,
	top: number,
	shell: BasePart?,
	made: { Instance },
}
type Points = { { number } } -- { time, how visible 0..1 }

----------------------------------------------------------------------------------------
-- Tools

local folder: Folder? = nil
local function fxFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "AbdurNitroFX" -- client-only: parts made here never replicate
	made.Parent = workspace
	folder = made
	return made
end

local function visible(points: Points, k: number): NumberSequence
	local keys = {}
	for i, p in points do
		keys[i] = NumberSequenceKeypoint.new(p[1], 1 - math.clamp(p[2] * k, 0, 1))
	end
	return NumberSequence.new(keys)
end

local function spot(rig: Rig, position: Vector3, parent: BasePart?): Attachment
	local a = Instance.new("Attachment")
	a.Name = "NitroSpot"
	-- Beams curve along X, which points out of the back of the car.
	a.CFrame = CFrame.fromMatrix(position, Z, Y)
	a.Parent = parent or rig.body
	table.insert(rig.made, a)
	return a
end

type Ribbon = {
	texture: string?,
	color: ColorSequence,
	w0: number,
	w1: number,
	speed: number?, -- texture lengths per second
	length: number?, -- studs one drawing covers
	glow: number?,
	bright: number?,
	flat: boolean?, -- lies on the road instead of facing the camera
	segments: number?,
	curve: number?,
	front: number?,
}
local function ribbon(_rig: Rig, a: Attachment, b: Attachment, r: Ribbon): Beam
	local beam = Instance.new("Beam")
	beam.Name = "NitroRibbon"
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.Width0 = r.w0
	beam.Width1 = r.w1
	beam.Color = r.color
	beam.Texture = r.texture or ""
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = r.length or 10
	beam.TextureSpeed = r.speed or 1.6
	beam.LightEmission = r.glow or 0.7
	beam.Brightness = r.bright or 1.4
	beam.LightInfluence = 0
	beam.FaceCamera = not r.flat
	beam.Segments = r.segments or 16
	local curve = r.curve or (b.Position - a.Position).Magnitude / 3
	beam.CurveSize0 = curve
	beam.CurveSize1 = curve
	beam.ZOffset = r.front or 0
	beam.Transparency = NumberSequence.new(1)
	beam.Enabled = false
	beam.Parent = a
	return beam
end

type Spray = {
	texture: string,
	color: ColorSequence,
	rate: number,
	life: { number },
	size: { { number } }, -- { time, size }
	see: Points,
	speed: { number }?,
	spread: number?,
	rise: number?,
	drag: number?,
	turn: number?,
	glow: number?,
	bright: number?,
	local_: boolean?, -- rides with the car
	sheet: boolean?, -- the 4x4 flame sheet
	upright: boolean?,
	front: number?,
	inherit: number?,
}
local function spray(rig: Rig, parent: Instance, s: Spray): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "NitroSpray"
	e.Texture = s.texture
	e.Color = s.color
	e.Rate = 0
	e.Lifetime = NumberRange.new(s.life[1], s.life[2])
	local size = {}
	for i, p in s.size do
		size[i] = NumberSequenceKeypoint.new(p[1], p[2], p[2] * 0.25)
	end
	e.Size = NumberSequence.new(size)
	e.Transparency = visible(s.see, 1)
	local speed = s.speed or { 0, 0 }
	e.Speed = NumberRange.new(speed[1], speed[2])
	e.SpreadAngle = Vector2.new(s.spread or 0, s.spread or 0)
	e.Acceleration = V(0, s.rise or 0, 0)
	e.Drag = s.drag or 0
	e.EmissionDirection = Enum.NormalId.Right -- a spot's X points backwards
	if s.turn then
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-s.turn, s.turn)
	end
	e.LightEmission = s.glow or 1
	e.LightInfluence = 0
	e.Brightness = s.bright or 1.4
	e.LockedToPart = s.local_ == true
	e.VelocityInheritance = s.inherit or 0
	e.ZOffset = s.front or 0
	if s.sheet then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
		e.FlipbookFramerate = NumberRange.new(18, 26)
		e.FlipbookStartRandom = true
	end
	if s.upright then
		e.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	end
	e.Enabled = false
	e.Parent = parent
	if not parent:IsDescendantOf(fxFolder()) then
		table.insert(rig.made, e)
	end
	return e
end

local function run(e: ParticleEmitter, rate: number, f: Frame)
	local want = f.on and f.k > 0.05
	if e.Enabled ~= want then
		e.Enabled = want
	end
	if want then
		e.Rate = rate * f.k
	end
end

local function dim(c: Color3, by: number): Color3
	return c:Lerp(Color3.new(), by)
end
local function fades(...: Color3): ColorSequence
	local list = { ... }
	if #list == 1 then
		return ColorSequence.new(list[1])
	end
	local keys = {}
	for i, c in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), c)
	end
	return ColorSequence.new(keys)
end

-- A part that can ride on the car without weighing anything or being hit.
local function ghostly(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
end
local function rideAlong(rig: Rig, p: BasePart, offset: CFrame)
	ghostly(p)
	p.CFrame = rig.body.CFrame * offset
	p.Parent = fxFolder()
	local weld = Instance.new("Weld")
	weld.Part0 = rig.body
	weld.Part1 = p
	weld.C0 = offset
	weld.Parent = p
	p.Anchored = false
	table.insert(rig.made, p)
end

local function measure(ctx: Context): Rig
	local body = ctx.body
	local shell: BasePart? = nil
	local wheels: { Wheel } = {}
	for _, d in ctx.car:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		if d.Name == "Body" and (not shell or d.Size.Magnitude > (shell :: BasePart).Size.Magnitude) then
			shell = d
		elseif d.Name == "Wheels" and d.Size.Z < 6 then
			local p = body.CFrame:PointToObjectSpace(d.Position)
			local thin = math.min(d.Size.X, d.Size.Y, d.Size.Z)
			table.insert(wheels, {
				part = d,
				axle = if d.Size.X == thin then X elseif d.Size.Z == thin then Z else Y,
				position = p,
				radius = math.max(d.Size.Y, d.Size.Z) / 2,
				width = thin,
				side = if p.X < 0 then -1 else 1,
				rear = p.Z > 0,
			})
		end
	end
	local tail = ctx.rear.Position.Z
	local nose = tail - ctx.halfLength * 2
	local low = ctx.rear.Position.Y - 1.4
	if #wheels == 0 then
		for _, side in { -1, 1 } do
			for _, z in { nose * 0.62, tail * 0.6 } do
				table.insert(wheels, {
					axle = X,
					position = V(side * ctx.halfWidth * 0.8, low + 1.4, z),
					radius = 1.4,
					width = 1.1,
					side = side,
					rear = z > 0,
				})
			end
		end
	end
	local ground = math.huge
	for _, w in wheels do
		ground = math.min(ground, w.position.Y - w.radius)
	end
	local top = ctx.rear.Position.Y + ctx.height * 0.776
	if shell then
		top = body.CFrame:PointToObjectSpace(shell.Position).Y + shell.Size.Y / 2
	end
	local x = math.clamp(ctx.halfWidth * 0.61, 1.15, 2.45)
	return {
		ctx = ctx,
		body = body,
		low = Quality.Get().low,
		wheels = wheels,
		outlets = { ctx.rear.Position - X * x, ctx.rear.Position + X * x },
		tail = tail,
		nose = nose,
		half = ctx.halfWidth,
		ground = ground,
		belt = ground + (top - ground) * 0.55,
		top = top,
		shell = shell,
		made = {},
	}
end

----------------------------------------------------------------------------------------
-- Layers

local JET: Points = { { 0, 0 }, { 0.1, 1 }, { 0.25, 0.9 }, { 0.6, 0.38 }, { 1, 0 } }
local STREAM: Points = { { 0, 0 }, { 0.08, 0.75 }, { 0.5, 0.65 }, { 1, 0 } }

-- Flame out of both exhausts: rolling fire outside, a white-hot needle inside.
type Jet = { core: Color3, edge: Color3, length: number?, width: number?, shocks: boolean? }
local function jet(rig: Rig, o: Jet): Layer
	local long, wide = o.length or 5.5, o.width or 1
	local flames = {}
	for i, p in rig.outlets do
		local a, b = spot(rig, p), spot(rig, p + Z * long)
		local outer = ribbon(rig, a, b, {
			texture = TEX.Flame,
			color = fades(o.core:Lerp(o.edge, 0.8), o.edge, dim(o.edge, 0.45)),
			w0 = 1.5 * wide,
			w1 = 2.7 * wide,
			speed = 2.2 + i * 0.2,
			length = long * 1.2,
			bright = 1.1,
			glow = 0.55,
			front = 0.3,
		})
		local needle = ribbon(rig, a, b, {
			texture = TEX.Streak,
			color = fades(o.core, o.edge),
			w0 = 1.35 * wide,
			w1 = 0.5 * wide,
			speed = 3,
			bright = 1.3,
			front = 0.5,
		})
		local puff = spray(rig, a, {
			texture = LICK,
			sheet = true,
			color = fades(o.core:Lerp(o.edge, 0.6), o.edge, dim(o.edge, 0.5)),
			rate = 0,
			bright = 0.9,
			life = { 0.14, 0.24 },
			size = { { 0, 0.9 * wide }, { 0.4, 1.5 * wide }, { 1, 0.5 * wide } },
			see = { { 0, 0.5 }, { 0.5, 0.32 }, { 1, 0 } },
			speed = { 14, 24 },
			spread = 7,
			turn = 120,
			local_ = true,
		})
		table.insert(flames, { b = b, home = p, outer = outer, needle = needle, puff = puff })
	end
	-- Turbo jets show bright knots down the flame.
	local core: Points = if o.shocks
		then {
			{ 0, 0 },
			{ 0.05, 1 },
			{ 0.11, 0.35 },
			{ 0.2, 1 },
			{ 0.31, 0.25 },
			{ 0.42, 0.9 },
			{ 0.53, 0.18 },
			{ 0.64, 0.65 },
			{ 0.76, 0.1 },
			{ 0.86, 0.35 },
			{ 1, 0 },
		}
		else { { 0, 0 }, { 0.08, 1 }, { 0.4, 0.75 }, { 1, 0 } }
	return {
		update = function(f)
			for i, flame in flames do
				local reach = long * (0.75 + 0.55 * f.speed) * (0.35 + 0.65 * f.k)
				reach *= 1 + 0.07 * sin(f.t * 31 + i * 2) + 0.05 * sin(f.t * 53 + i)
				flame.b.Position = flame.home + V(f.bend * 0.12, 0.12 * sin(f.t * 9 + i), reach)
				flame.outer.Enabled = f.k > 0.02
				flame.needle.Enabled = f.k > 0.02
				flame.outer.Transparency = visible(JET, f.k)
				flame.needle.Transparency = visible(core, f.k)
				run(flame.puff, if rig.low then 14 else 30, f)
			end
		end,
	}
end

-- Silk, vapour or light flowing off the tail. The far ends sway and hang back in a turn.
type Streams = {
	texture: string,
	colors: { ColorSequence },
	count: number,
	length: number,
	w0: number,
	w1: number,
	lights: boolean?, -- from the tail lights instead of across the boot
	sway: number?,
	lift: number?,
	fan: number?,
	speed: number?,
	tile: number?,
	see: number?,
	glow: number?,
	bright: number?,
}
local function streams(rig: Rig, o: Streams): Layer
	local list = {}
	local count = if rig.low then math.max(2, math.ceil(o.count / 2)) else o.count
	for i = 1, count do
		local u = if count == 1 then 0 else (i - 1) / (count - 1) * 2 - 1
		local side = if u < 0 then -1 else 1
		local p = V(u * rig.half * 0.84, rig.belt - 0.2 - 0.5 * math.abs(u), rig.tail - 0.25)
		if o.lights then
			local row = (i - 1) % 2
			p = V(side * rig.half * (0.86 - 0.1 * row), rig.belt + 0.1 - 0.35 * row, rig.tail - 0.3)
		end
		local a = spot(rig, p)
		local home = V(p.X * (o.fan or 1.15), p.Y + (o.lift or 0.3), rig.tail + o.length * (1 - 0.14 * (i % 3)))
		local b = spot(rig, home)
		table.insert(list, {
			b = b,
			home = home,
			beam = ribbon(rig, a, b, {
				texture = o.texture,
				color = o.colors[(i - 1) % #o.colors + 1],
				w0 = o.w0,
				w1 = o.w1,
				speed = (o.speed or 1.5) * (0.85 + 0.12 * (i % 4)),
				length = o.tile or 14,
				glow = o.glow,
				bright = o.bright,
				segments = 22,
			}),
		})
	end
	local sway = o.sway or 0.6
	return {
		update = function(f)
			for i, s in list do
				local ph = i * 1.7
				local out = 0.55 + 0.45 * f.k
				s.b.Position = V(
					s.home.X + sway * sin(f.t * 1.9 + ph) + f.bend,
					s.home.Y + sway * 0.6 * sin(f.t * 2.6 + ph * 1.3),
					rig.tail + (s.home.Z - rig.tail) * out * (0.72 + 0.4 * f.speed)
				)
				s.beam.CurveSize0 = o.length * 0.34
				s.beam.CurveSize1 = o.length * (0.3 + 0.08 * sin(f.t * 1.4 + ph))
				-- The far end leans, so the ribbon rolls like cloth instead of a straight bar.
				s.b.Orientation = V(0, -90 + 16 * sin(f.t * 1.5 + ph), 12 * sin(f.t * 2.1 + ph))
				s.beam.Enabled = f.k > 0.02
				s.beam.Transparency = visible(STREAM, f.k * (o.see or 0.9))
			end
		end,
	}
end

-- What the tyres leave on the road: laid flat along the path driven, plus a short stretch
-- behind each tyre so it shows on a parked car too.
type Tracks = {
	texture: string,
	color: ColorSequence,
	all: boolean?,
	life: number?,
	width: number?,
	tile: number?,
	glow: number?,
	bright: number?,
	middle: boolean?, -- one wide road between the wheels instead of a strip per tyre
}
local function tracks(rig: Rig, o: Tracks): Layer
	local strips = {}
	local lift = 0.2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { rig.body.Parent :: Instance }
	-- The road under this spot, seen from the car (it squats, and roads slope).
	local function onRoad(at: Attachment)
		local p = at.Position
		local hit =
			workspace:Raycast(rig.body.CFrame * V(p.X, rig.ground + 1.5, p.Z), rig.body.CFrame.UpVector * -4, params)
		local y = if hit then rig.body.CFrame:PointToObjectSpace(hit.Position).Y else rig.ground
		at.Position = V(p.X, y + lift, p.Z)
	end
	local function strip(centre: Vector3, width: number, back: number)
		local a0, a1 = spot(rig, centre - X * (width / 2)), spot(rig, centre + X * (width / 2))
		local trail = Instance.new("Trail")
		trail.Name = "NitroTrack"
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Texture = o.texture
		trail.TextureMode = Enum.TextureMode.Wrap
		trail.TextureLength = o.tile or width * 3.4
		trail.Color = o.color
		trail.Lifetime = (o.life or 1.1) * (if rig.low then 0.6 else 1)
		trail.MinLength = 0.4
		trail.MaxLength = 170
		trail.LightEmission = o.glow or 1
		trail.LightInfluence = 0
		trail.Brightness = o.bright or 2.6
		trail.FaceCamera = false
		trail.Transparency = visible({ { 0, 0.95 }, { 0.5, 0.75 }, { 1, 0 } }, 1)
		trail.Enabled = false
		trail.Parent = a0
		local from, to = spot(rig, centre), spot(rig, centre + Z * back)
		-- A beam that does not face the camera is as wide as its spots' Y: sideways lies flat.
		from.CFrame = CFrame.fromMatrix(from.Position, Z, X)
		to.CFrame = CFrame.fromMatrix(to.Position, Z, X)
		local still = ribbon(rig, from, to, {
			texture = o.texture,
			color = o.color,
			w0 = width,
			w1 = width,
			speed = 0.35,
			length = o.tile or width * 3.4,
			glow = o.glow,
			bright = o.bright or 2.6,
			flat = true,
			segments = 2,
			curve = 0,
		})
		table.insert(strips, { trail = trail, still = still, driven = { a0, a1 }, parked = { from, to } })
	end
	if o.middle then
		strip(V(0, rig.ground + lift, rig.tail - 1.5), rig.half * 1.7, 15)
	else
		for _, w in rig.wheels do
			if w.rear or o.all then
				local at = V(w.position.X, rig.ground + lift, w.position.Z)
				strip(at, w.width * (o.width or 1.25), if w.rear then 11 else 7)
			end
		end
	end
	return {
		update = function(f)
			for _, s in strips do
				s.trail.Enabled = f.on and f.moving > 0.25
				local parked = f.k * (1 - f.moving)
				if f.on or parked > 0.03 then
					for _, at in if s.trail.Enabled then s.driven else s.parked do
						onRoad(at)
					end
				end
				s.still.Enabled = parked > 0.03
				if parked > 0.03 then
					s.still.Transparency = visible({ { 0, 0.95 }, { 0.5, 0.7 }, { 1, 0 } }, parked)
				end
			end
		end,
	}
end

-- Fire, smoke, slime mist or snow thrown up by the tyres.
type Tyres = { kind: string, color: ColorSequence, all: boolean?, rate: number?, size: number? }
local function tyres(rig: Rig, o: Tyres): Layer
	local list = {}
	local z = o.size or 1
	for _, w in rig.wheels do
		if not (w.rear or o.all) then
			continue
		end
		local back = w.position.Z + w.radius * 0.55
		local at = spot(rig, V(w.position.X + w.side * w.width * 0.2, rig.ground + 0.35, back))
		if o.kind == "Fire" then
			table.insert(list, {
				rate = 40,
				e = spray(rig, at, {
					texture = LICK,
					sheet = true,
					upright = true,
					color = o.color,
					rate = 0,
					life = { 0.28, 0.5 },
					size = { { 0, 1.2 * z }, { 0.35, 2.3 * z }, { 1, 0.7 * z } },
					see = { { 0, 0 }, { 0.12, 0.85 }, { 0.55, 0.5 }, { 1, 0 } },
					speed = { 3, 8 },
					spread = 14,
					rise = 13,
					bright = 1.9,
					inherit = 0.55,
				}),
			})
			table.insert(list, {
				rate = 16,
				e = spray(rig, at, {
					texture = DOT,
					color = o.color,
					rate = 0,
					life = { 0.5, 1 },
					size = { { 0, 0.22 }, { 1, 0 } },
					see = { { 0, 1 }, { 0.7, 0.9 }, { 1, 0 } },
					speed = { 6, 14 },
					spread = 35,
					rise = 9,
					drag = 1.5,
					bright = 3,
					inherit = 0.3,
				}),
			})
			continue
		end
		table.insert(list, {
			rate = 16,
			e = spray(rig, at, {
				texture = SMOKE,
				color = o.color,
				rate = 0,
				life = { 0.6, 1.1 },
				size = { { 0, 0.8 * z }, { 1, 3.8 * z } },
				see = { { 0, 0 }, { 0.12, 0.42 }, { 0.5, 0.2 }, { 1, 0 } },
				speed = { 3, 8 },
				spread = 28,
				rise = 2.5,
				drag = 1.5,
				turn = 70,
				glow = if o.kind == "Dark" then 0 else 0.45,
				bright = 1.1,
				inherit = 0.35,
			}),
		})
		if o.kind == "Snow" then
			table.insert(list, {
				rate = 26,
				e = spray(rig, at, {
					texture = GLINT,
					color = o.color,
					rate = 0,
					life = { 0.5, 0.9 },
					size = { { 0, 0.1 }, { 0.3, 0.42 }, { 1, 0 } },
					see = { { 0, 1 }, { 0.8, 0.9 }, { 1, 0 } },
					speed = { 7, 13 },
					spread = 38,
					rise = -9,
					turn = 200,
					bright = 2.2,
					inherit = 0.3,
				}),
			})
		end
	end
	local rate = (o.rate or 1) * (if rig.low then 0.45 else 1)
	return {
		update = function(f)
			for _, item in list do
				run(item.e, item.rate * rate * (0.75 + 0.6 * f.speed), f)
			end
		end,
	}
end

-- Two bright arcs round every wheel. They sit on the outside of the wheel, steer with it and
-- spin faster with speed; on a parked car they turn slowly.
type Rims = { core: Color3, edge: Color3, size: number?, width: number?, bolt: boolean? }
local function rims(rig: Rig, o: Rims): Layer
	local list = {}
	for index, w in rig.wheels do
		local pair = {}
		for j = 1, 2 do
			local a, b = spot(rig, w.position), spot(rig, w.position)
			local arc = ribbon(rig, a, b, {
				texture = if o.bolt then TEX.Bolt else TEX.Streak,
				color = fades(o.edge, o.core:Lerp(o.edge, 0.45)),
				w0 = (o.width or 0.5) * (if o.bolt then 2 else 0.6),
				w1 = (o.width or 0.5) * 2,
				speed = 1.5,
				length = 5,
				bright = 2,
				segments = 18,
				flat = not o.bolt, -- in the plane of the wheel, like a spinning disc of light
				front = 0.25,
			})
			pair[j] = { a = a, b = b, arc = arc }
		end
		table.insert(list, { wheel = w, pair = pair, phase = index * 0.8 })
	end
	local sweep = pi * 0.86
	return {
		update = function(f)
			local bodyFrame = rig.body.CFrame
			for _, item in list do
				local w = item.wheel
				local r = w.radius * (o.size or 0.98) * (if o.bolt then 1 else 0.86) -- inside the tyre's edge
				local centre, axle = w.position, X * w.side
				if w.part then
					centre = bodyFrame:PointToObjectSpace(w.part.Position)
					axle = bodyFrame:VectorToObjectSpace(w.part.CFrame:VectorToWorldSpace(w.axle))
					if axle.X * w.side < 0 then
						axle = -axle
					end
				end
				local ahead = axle:Cross(Y).Unit * -w.side
				centre += axle * (w.width / 2 + 0.07)
				local spin = item.phase - f.t * (4 + 26 * f.speed)
				for j, s in item.pair do
					local from = spin + (j - 1) * pi
					local function put(at: Attachment, angle: number)
						local out = ahead * cos(angle) + Y * sin(angle)
						at.CFrame = CFrame.fromMatrix(centre + out * r, Y * cos(angle) - ahead * sin(angle), out)
					end
					put(s.a, from)
					put(s.b, from + sweep)
					local curve = r * 4 / 3 * math.tan(sweep / 4)
					s.arc.CurveSize0 = curve
					s.arc.CurveSize1 = curve
					s.arc.Enabled = f.k > 0.02
					s.arc.Transparency = visible({ { 0, 0 }, { 0.5, 0.6 }, { 0.8, 1 }, { 1, 0 } }, f.k)
				end
			end
		end,
	}
end

-- See-through copies of the car left hanging in the air behind it.
type Echoes = {
	color: (index: number, age: number, t: number) -> Color3,
	count: number,
	every: number,
	life: number,
	see: number, -- how solid a fresh one is
	pieces: number?,
	material: Enum.Material?,
	stretch: number?, -- pulled long as it fades
	rise: number?,
	drift: number?, -- studs a second they slide back from a parked car
}
local function echoes(rig: Rig, o: Echoes): Layer
	local found: { BasePart } = {}
	for _, d in rig.ctx.car:GetDescendants() do
		if
			d:IsA("BasePart")
			and d.Archivable
			and not d:IsA("Seat")
			and not d:IsA("VehicleSeat")
			and d.Transparency < 0.5
			and d.Size.Magnitude > 1
		then
			table.insert(found, d)
		end
	end
	table.sort(found, function(a, b)
		return a.Size.X * a.Size.Y * a.Size.Z > b.Size.X * b.Size.Y * b.Size.Z
	end)
	local count = if rig.low then math.min(o.count, 2) else o.count
	local want = math.min(if rig.low then 2 else (o.pieces or 2), #found)
	local ghosts = {}
	for g = 1, count do
		local pieces = {}
		for i = 1, want do
			local copy = found[i]:Clone()
			copy:ClearAllChildren()
			ghostly(copy)
			copy.Material = o.material or Enum.Material.Neon
			copy.Reflectance = 0
			if copy:IsA("MeshPart") then
				copy.TextureID = ""
			end
			copy.Transparency = 1
			copy.Parent = fxFolder()
			table.insert(rig.made, copy)
			pieces[i] = { part = copy, offset = rig.body.CFrame:ToObjectSpace(found[i].CFrame), size = copy.Size }
		end
		ghosts[g] = { pieces = pieces, born = -math.huge, from = CFrame.identity, live = false }
	end
	local nextDrop, index = 0, 0
	return {
		update = function(f)
			if f.on and f.t >= nextDrop then
				nextDrop = f.t + o.every
				index = index % count + 1
				local ghost = ghosts[index]
				ghost.born = f.t
				ghost.from = rig.body.CFrame
			end
			for i, ghost in ghosts do
				local age = (f.t - ghost.born) / o.life
				if age >= 1 then
					if ghost.live then
						ghost.live = false
						for _, piece in ghost.pieces do
							piece.part.Transparency = 1
						end
					end
					continue
				end
				ghost.live = true
				-- Parked, the copies pile up behind the car, so each one is fainter there.
				local tint = o.color(i, age, f.t)
				local long = 1 + (o.stretch or 0) * age
				local slide = (o.drift or 16) * age * o.life * (1 - f.moving) + 0.12
				local at = ghost.from * CFrame.new(0, (o.rise or 0) * age, slide)
				-- At speed the copies stream past the camera: gone before one can fill the screen.
				local gap = (workspace.CurrentCamera.CFrame.Position - at.Position).Magnitude
				local near = math.clamp((gap - 14) / 10, 0, 1)
				local clear = 1 - o.see * near * (0.6 + 0.4 * f.moving) * (1 - age) * math.min(age * 12, 1)
				for _, piece in ghost.pieces do
					local part = piece.part
					part.Color = tint
					part.Transparency = clear
					if o.stretch then
						part.Size = V(piece.size.X, piece.size.Y, piece.size.Z * long)
						part.CFrame = at * CFrame.new(0, 0, piece.size.Z * (long - 1) / 2) * piece.offset
					else
						part.CFrame = at * piece.offset
					end
				end
			end
		end,
	}
end

-- A thin glowing shell over the bodywork: bright on the edges, clear where you look straight at it.
-- `coat` = the bodywork itself turns this colour underneath (light only adds: without it gold
-- light on blue paint comes out white).
type Skin = { a: Color3, b: Color3, see: number?, speed: number?, beat: boolean?, coat: Color3?, solid: number? }
local function skin(rig: Rig, o: Skin): Layer
	local source = rig.shell
	if not source or not source.Archivable then
		return { update = function() end }
	end
	local copy = source:Clone()
	copy:ClearAllChildren()
	copy.Name = "NitroSkin"
	copy.Material = Enum.Material.ForceField
	copy.Reflectance = 0
	copy.Transparency = 1
	copy.Size = source.Size * 1.014
	if copy:IsA("MeshPart") then
		copy.TextureID = TEX.Burn -- ForceField needs a picture to glow all over, not only on the rim
	end
	rideAlong(rig, copy, rig.body.CFrame:ToObjectSpace(source.CFrame))
	local coat: BasePart? = nil
	if o.coat then
		local paint = source:Clone()
		paint:ClearAllChildren()
		paint.Name = "NitroCoat"
		paint.Material = Enum.Material.SmoothPlastic
		paint.Reflectance = 0.12
		paint.Color = o.coat
		paint.Transparency = 1
		paint.Size = source.Size * 1.006
		if paint:IsA("MeshPart") then
			paint.TextureID = ""
		end
		rideAlong(rig, paint, rig.body.CFrame:ToObjectSpace(source.CFrame))
		coat = paint
	end
	local see, speed = o.see or 0.95, o.speed or 2.2
	return {
		update = function(f)
			local wave = 0.5 + 0.5 * sin(f.t * speed)
			copy.Color = o.a:Lerp(o.b, wave)
			local beat = if o.beat then 0.7 + 0.3 * math.max(0, sin(f.t * 7)) ^ 3 else 0.86 + 0.14 * wave
			copy.Transparency = 1 - (if coat then 1.1 else 1.5) * see * f.k * beat
			if coat then
				coat.Transparency = 1 - (o.solid or 0.85) * f.k
			end
		end,
	}
end

-- A point just off the bodywork: s = side to side -1..1, l = nose to tail 0..1.
local function onBody(rig: Rig, s: number, l: number): Vector3
	local z = rig.nose + (rig.tail - rig.nose) * l
	local cabin = math.clamp(math.min((l - 0.3) / 0.14, (0.92 - l) / 0.2), 0, 1)
	local deck = rig.belt + 0.35
	local side = math.abs(s)
	local reach = rig.half * (1 - 0.1 * (2 * l - 1) ^ 4)
	if side > 0.62 then
		-- Down the flank.
		local down = (side - 0.62) / 0.38
		return V(math.sign(s) * (reach + 0.08), deck - down * (deck - rig.ground - 0.7), z)
	end
	return V(s / 0.62 * reach * (1 - 0.3 * cabin), deck + (rig.top - deck) * cabin * (1 - side * 0.45) + 0.1, z)
end

local random = Random.new()

-- Lightning crawling over the bodywork, jumping to a new place many times a second.
type Arcs = { core: Color3, edge: Color3, count: number, size: number?, ground: boolean?, reach: number? }
local function arcs(rig: Rig, o: Arcs): Layer
	local list = {}
	local count = if rig.low then math.ceil(o.count / 2) else o.count
	local wide = 1.3 * (o.size or 1)
	for i = 1, count do
		local a, b = spot(rig, Vector3.zero), spot(rig, Vector3.zero)
		list[i] = {
			a = a,
			b = b,
			left = 0,
			life = 1,
			beam = ribbon(rig, a, b, {
				texture = TEX.Bolt,
				color = fades(o.core:Lerp(o.edge, 0.4), o.edge),
				w0 = wide,
				w1 = wide,
				speed = 0,
				length = 1,
				bright = 1.9,
				segments = 10,
				front = 0.2,
			}),
		}
		list[i].beam.TextureMode = Enum.TextureMode.Stretch -- one whole bolt from end to end
	end
	local calm = Players.LocalPlayer:GetAttribute(Names.Attributes.ScreenLights) == false
	local BOLT: Points = { { 0, 0 }, { 0.12, 1 }, { 0.88, 1 }, { 1, 0 } }
	return {
		update = function(f)
			for i, arc in list do
				arc.left -= f.dt
				if arc.left <= 0 then
					arc.life = random:NextNumber(0.07, 0.16) * (if calm then 4 else 1)
					arc.left = arc.life
					local p, q
					if o.ground and i % 2 == 0 then
						-- From the tail down to the road behind.
						p = onBody(rig, random:NextNumber(-0.6, 0.6), random:NextNumber(0.8, 1))
						local back = rig.tail + random:NextNumber(2, o.reach or 9)
						q = V(random:NextNumber(-1.4, 1.4) * rig.half, rig.ground + 0.15, back)
					else
						local s, l = random:NextNumber(-1, 1), random:NextNumber(0.02, 0.6)
						p = onBody(rig, s, l)
						local across = math.clamp(s + random:NextNumber(-0.7, 0.7), -1, 1)
						q = onBody(rig, across, l + random:NextNumber(0.28, 0.55))
					end
					arc.a.Position = p
					arc.b.Position = q
					local out = V(p.X, math.max(p.Y - rig.belt, 0.2), 0).Unit
					arc.a.Axis = ((q - p).Unit + out * 0.35).Unit
					arc.b.Axis = ((q - p).Unit - out * 0.35).Unit
					local span = (q - p).Magnitude
					arc.beam.Width0, arc.beam.Width1 = span * 0.24 * wide, span * 0.24 * wide
					local curve = span * 0.33
					arc.beam.CurveSize0 = curve
					arc.beam.CurveSize1 = curve
				end
				arc.beam.Enabled = f.k > 0.05
				arc.beam.Transparency = visible(BOLT, f.k * math.min(1, arc.left / arc.life * 1.6))
			end
		end,
	}
end

-- Air rushing along both flanks, from the front wheel to well past the tail.
type Sides = {
	color: ColorSequence,
	texture: string?,
	count: number?,
	width: number?,
	past: number?,
	speed: number?,
	see: number?,
}
local function sides(rig: Rig, o: Sides): Layer
	local list = {}
	local count = if rig.low then 1 else o.count or 2
	for _, side in { -1, 1 } do
		for i = 1, count do
			local h = rig.belt + 0.25 - (i - 1) * (rig.belt - rig.ground - 0.9) / math.max(count - 1, 1)
			local a = spot(rig, V(side * (rig.half + 0.22), h, rig.nose + (rig.tail - rig.nose) * (0.16 + 0.07 * i)))
			local home = V(side * (rig.half * 1.02 + 0.2), h + 0.25, rig.tail + (o.past or 7))
			local b = spot(rig, home)
			table.insert(list, {
				b = b,
				home = home,
				beam = ribbon(rig, a, b, {
					texture = o.texture or TEX.Flow,
					color = o.color,
					w0 = (o.width or 1) * 0.6,
					w1 = (o.width or 1) * 1.5,
					speed = (o.speed or 2.6) + 0.3 * i,
					length = 13,
					bright = 1.2,
				}),
			})
		end
	end
	return {
		update = function(f)
			for i, s in list do
				s.b.Position = s.home + V(f.bend * 0.7 + 0.25 * sin(f.t * 3 + i), 0.2 * sin(f.t * 2.3 + i * 2), 0)
				s.beam.Enabled = f.k > 0.02
				s.beam.Transparency = visible(STREAM, f.k * (o.see or 0.85))
			end
		end,
	}
end

-- Small lights, snow, stars or smoke coming off the whole body. `inward` is drawn into the car.
type Dust = {
	kind: string, -- "Glint" | "Embers" | "Smoke" | "Dark"
	color: ColorSequence,
	rate: number,
	size: number?,
	rise: number?,
	life: number?,
	inward: boolean?,
}
local function dust(rig: Rig, o: Dust): Layer
	local box = Instance.new("Part")
	box.Name = "NitroDust"
	local grow = if o.inward then 5 else 0.4
	local height = rig.belt - rig.ground
	box.Size = V(rig.half * 2 + grow, height + grow * 0.5, (rig.tail - rig.nose) * 0.92 + grow)
	box.Transparency = 1
	rideAlong(rig, box, CFrame.new(0, rig.ground + 0.5 + height / 2 + grow * 0.25, (rig.tail + rig.nose) / 2))
	local smoke = o.kind == "Smoke" or o.kind == "Dark"
	local z = o.size or 1
	local e = spray(rig, box, {
		texture = if smoke then SMOKE elseif o.kind == "Embers" then DOT else GLINT,
		color = o.color,
		rate = 0,
		life = { (o.life or 0.9) * 0.6, o.life or 0.9 },
		size = if smoke then { { 0, 1.1 * z }, { 1, 3.6 * z } } else { { 0, 0 }, { 0.25, 0.42 * z }, { 1, 0 } },
		see = if smoke then { { 0, 0 }, { 0.2, 0.34 }, { 1, 0 } } else { { 0, 1 }, { 0.7, 0.9 }, { 1, 0 } },
		speed = if o.inward then { 4, 7 } else { 0.4, 1.8 },
		rise = o.rise or 0,
		drag = if o.inward then 0 else 0.6,
		turn = if smoke then 60 else 120,
		glow = if o.kind == "Dark" then 0 elseif smoke then 0.5 else 1,
		bright = if smoke then 1.1 else 2.6,
		local_ = o.inward,
		inherit = if o.inward then 0 else 0.25,
	})
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = if o.inward then Enum.ParticleEmitterShapeInOut.Inward else Enum.ParticleEmitterShapeInOut.Outward
	local rate = o.rate * (if rig.low then 0.4 else 1)
	return {
		update = function(f)
			run(e, rate * (0.7 + 0.5 * f.speed), f)
		end,
	}
end

-- Overdrive: rings pumped out of the back that grow and fade. Kept as Abdur liked it, with
-- rounder rings.
type Rings = { core: Color3, edge: Color3, count: number?, length: number?, wide: number? }
local function rings(rig: Rig, o: Rings): Layer
	local base = rig.ctx.rear.Position
	local list = {}
	local count = o.count or 5
	for i = 1, count do
		local halves = {}
		for j = 1, 2 do
			local a, b = spot(rig, base), spot(rig, base)
			local function half(glow: number): Beam
				return ribbon(rig, a, b, {
					color = fades(o.edge),
					w0 = 0.1,
					w1 = 0.1,
					glow = glow,
					bright = 1,
					segments = 24,
				})
			end
			halves[j] = { a = a, b = b, ink = half(0.46), aura = half(0.94) }
		end
		list[i] = halves
	end
	return {
		update = function(f)
			for i, halves in list do
				local u = (f.t * 1.12 + i / count) % 1
				local r = (1.06 + u * 4.3) * (o.wide or 1)
				local back = u * (o.length or 12) * (0.8 + 0.5 * f.speed) + 0.34
				local centre = base + V(f.bend * u * 0.6, 0.45 + u * 0.65, back)
				local w = 0.22 * (1 - u) + 0.012
				local tint = fades(o.core:Lerp(o.edge, u))
				for j, h in halves do
					local s = if j == 1 then 1 else -1
					h.a.CFrame = CFrame.fromMatrix(centre - X * (r * s), Y * s, X)
					h.b.CFrame = CFrame.fromMatrix(centre + X * (r * s), -Y * s, X)
					for _, beam in { h.ink, h.aura } do
						beam.CurveSize0 = r * 0.84
						beam.CurveSize1 = r * 0.84
						beam.Enabled = f.k > 0.02
					end
					h.ink.Color = tint
					h.ink.Width0, h.ink.Width1 = w, w
					h.aura.Width0, h.aura.Width1 = w * 3.1, w * 3.1
					h.ink.Transparency = NumberSequence.new(1 - 0.915 * f.k)
					h.aura.Transparency = NumberSequence.new(1 - 0.3 * f.k)
				end
			end
		end,
	}
end

-- The soft flame cone both favourites (Overdrive, Wraith) had at the exhausts.
local function cone(rig: Rig, core: Color3, edge: Color3): Layer
	local list = {}
	for _, p in rig.outlets do
		local at = spot(rig, p)
		for _, hot in { true, false } do
			local size = if hot then 1.24 else 1.85
			table.insert(
				list,
				spray(rig, at, {
					texture = FIRE,
					color = fades(if hot then core else edge),
					rate = 0,
					life = if hot then { 0.11, 0.16 } else { 0.16, 0.225 },
					size = { { 0, size }, { 1, 0 } },
					see = { { 0, 0.95 }, { 1, 0 } },
					speed = if hot then { 17, 21 } else { 11, 14 },
					spread = 8,
					glow = if hot then 1 else 0.74,
					bright = 1,
					local_ = true,
				})
			)
		end
	end
	return {
		update = function(f)
			for _, e in list do
				run(e, 44, f)
			end
		end,
	}
end

----------------------------------------------------------------------------------------
-- The looks. c = Core, e = Edge, d = Color2 (or Edge) of the variant.

type Look = (r: Rig, c: Color3, e: Color3, d: Color3) -> { Layer }

local function plain(tint: Color3): (number, number, number) -> Color3
	return function()
		return tint
	end
end
local function between(a: Color3, b: Color3): (number, number, number) -> Color3
	return function(_i, age)
		return a:Lerp(b, age)
	end
end
local rgb255 = Color3.fromRGB
local NIGHT = rgb255(12, 6, 20)
local EMBER = rgb255(170, 20, 0)
local SHADOW = Enum.Material.SmoothPlastic

local LOOKS: { [string]: Look } = {
	Stock = function(r, c, e)
		return { jet(r, { core = c, edge = e, length = 4 }) }
	end,
	-- Tier 1 -------------------------------------------------------------------------------
	Crimson = function(r, c, e) -- long tail-light streaks
		return {
			jet(r, { core = c, edge = e, length = 4 }),
			streams(r, {
				texture = TEX.Streak,
				colors = { fades(c, e, dim(e, 0.4)) },
				count = 4,
				length = 21,
				w0 = 0.7,
				w1 = 0.28,
				lights = true,
				sway = 0.12,
				lift = 0,
				fan = 1,
				speed = 0.8,
				bright = 2,
			}),
		}
	end,
	Skyline = function(r, c, e) -- turbo jets with shock knots
		return {
			jet(r, { core = c, edge = e, length = 9, width = 1.15, shocks = true }),
			rims(r, { core = c, edge = e }),
		}
	end,
	Inferno = function(r, c, e) -- big rolling exhaust fire
		return {
			jet(r, { core = c, edge = e, length = 8, width = 1.7 }),
			dust(r, { kind = "Embers", color = fades(c, e), rate = 26, size = 0.5, rise = 7 }),
		}
	end,
	Toxic = function(r, c, e) -- glowing slime on the road, fumes off the tyres
		return {
			jet(r, { core = c, edge = e, length = 3.6 }),
			tracks(r, { texture = TEX.Burn, color = fades(c, e, dim(e, 0.4)), life = 1.3, width = 1.7 }),
			tyres(r, { kind = "Smoke", color = fades(e, dim(e, 0.35)), size = 1.15 }),
		}
	end,
	Smolder = function(r, c, e) -- red-hot cracked tyre tracks that cool down
		return {
			jet(r, { core = c, edge = e, length = 3.6 }),
			tracks(r, {
				texture = TEX.Burn,
				color = fades(rgb255(255, 226, 150), rgb255(255, 110, 20), rgb255(120, 14, 0)),
				life = 1.6,
				width = 1.5,
			}),
			dust(r, { kind = "Embers", color = fades(c, e), rate = 18, size = 0.45, rise = 5 }),
		}
	end,
	Seafoam = function(r, c, e) -- silk air along the flanks and off the tail
		return {
			jet(r, { core = c, edge = e, length = 3.6 }),
			sides(r, { color = fades(c, e), width = 1.25, past = 9 }),
			streams(r, { texture = TEX.Flow, colors = { fades(c, e) }, count = 2, length = 17, w0 = 1, w1 = 3.4 }),
		}
	end,
	Static = function(r, c, e) -- sparks round the wheels and over the body
		return {
			jet(r, { core = c, edge = e, length = 3.6 }),
			rims(r, { core = c, edge = e, bolt = true, size = 1.04 }),
			arcs(r, { core = c, edge = e, count = 5, size = 0.9 }),
		}
	end,
	Frost = function(r, c, e) -- frozen tracks, cold mist, ice glitter
		return {
			jet(r, { core = c, edge = e, length = 3.6 }),
			tracks(r, { texture = TEX.Frost, color = fades(c, e), life = 1.7, width = 2, all = true, tile = 8 }),
			tyres(r, { kind = "Snow", color = fades(c, e) }),
		}
	end,
	Bloodline = function(r, c, e) -- burning rear tyres, red
		return {
			jet(r, { core = c, edge = e, length = 5 }),
			tracks(r, { texture = TEX.Flame, color = fades(c, e, dim(e, 0.5)), life = 1.2, width = 1.6 }),
			tyres(r, { kind = "Fire", color = fades(c, e, dim(e, 0.4)) }),
		}
	end,
	Spectre = function(r, c, e) -- the Wraith's quiet little brother: two pale copies
		return {
			cone(r, c, e),
			echoes(r, { color = plain(e), count = 3, every = 0.07, life = 0.2, see = 0.2 }),
		}
	end,
	-- Tier 2 -------------------------------------------------------------------------------
	Wraith = function(r, c, e) -- Abdur's favourite: the same copies, one more of them, and a haze
		return {
			cone(r, c, e),
			echoes(r, { color = plain(e), count = 4, every = 0.06, life = 0.24, see = 0.2, pieces = 6 }),
			-- Thin wisps only: wide bright ones flooded the road and hid the copies at speed.
			streams(r, {
				texture = TEX.Flow,
				colors = { fades(c, e) },
				count = 3,
				length = 11,
				w0 = 0.5,
				w1 = 1.1,
				see = 0.4,
			}),
			skin(r, { a = e, b = c, see = 0.5 }),
		}
	end,
	Plasma = function(r, c, e, d) -- two-colour energy over the car, silk behind it
		return {
			jet(r, { core = c, edge = e, length = 6 }),
			skin(r, { a = e, b = d, speed = 5 }),
			streams(r, {
				texture = TEX.Flow,
				colors = { fades(c, e, d), fades(c, d, e) },
				count = 4,
				length = 18,
				w0 = 1,
				w1 = 3.8,
				sway = 1,
			}),
			rims(r, { core = c, edge = d }),
		}
	end,
	Thunder = function(r, c, e) -- lightning crawling over the whole car
		return {
			jet(r, { core = c, edge = e, length = 5 }),
			arcs(r, { core = c, edge = e, count = 10, size = 1.25 }),
			rims(r, { core = c, edge = e, bolt = true, size = 1.04 }),
			skin(r, { a = e, b = dim(e, 0.4), see = 0.6, speed = 9 }),
		}
	end,
	Wildfire = function(r, c, e) -- all four tyres alight, burning road
		local fire = fades(c, e, EMBER)
		return {
			jet(r, { core = c, edge = e, length = 7, width = 1.4 }),
			tracks(r, { texture = TEX.Flame, color = fire, life = 1.5, width = 1.8, all = true }),
			tyres(r, { kind = "Fire", color = fire, all = true, size = 1.25 }),
		}
	end,
	Overdrive = function(r, c, e) -- the red pulse Abdur likes, plus glowing wheels
		return {
			cone(r, c, e),
			rings(r, { core = c, edge = e }),
			rims(r, { core = c, edge = e }),
		}
	end,
	GoldRush = function(r, c, e, d) -- molten gold skin, gold dust, gold light behind
		return {
			jet(r, { core = c, edge = e, length = 6 }),
			skin(r, { a = e, b = dim(e, 0.45), speed = 1.8, coat = rgb255(205, 135, 20), solid = 0.96 }),
			dust(r, { kind = "Glint", color = fades(c, e), rate = 46, size = 1.35, life = 1.2, rise = -2 }),
			streams(r, {
				texture = TEX.Flow,
				colors = { fades(c, e, d) },
				count = 3,
				length = 19,
				w0 = 0.9,
				w1 = 3.2,
			}),
		}
	end,
	AbsoluteZero = function(r, c, e) -- the car freezes over
		return {
			jet(r, { core = c, edge = e, length = 6, shocks = true }),
			skin(
				r,
				{ a = rgb255(150, 215, 255), b = e, speed = 1.2, see = 0.6, coat = rgb255(150, 200, 235), solid = 0.92 }
			),
			tracks(r, {
				texture = TEX.Frost,
				color = fades(c, c, e),
				life = 2,
				width = 2.6,
				all = true,
				tile = 8,
				bright = 2.3,
			}),
			tyres(r, { kind = "Snow", color = fades(c, e), size = 1.3, all = true }),
			dust(r, { kind = "Glint", color = fades(c, e), rate = 34, size = 1.1, rise = -5, life = 1.1 }),
		}
	end,
	Hellfire = function(r, c, e) -- dark fire: burning copies of the car, burning rear tyres
		local deep = rgb255(190, 12, 0)
		return {
			jet(r, { core = c, edge = deep, length = 8, width = 1.6 }),
			echoes(r, { color = between(c, e), count = 3, every = 0.13, life = 0.42, see = 0.26, rise = 1.2 }),
			tracks(r, { texture = TEX.Burn, color = fades(c, deep, e), life = 1.6, width = 1.9 }),
			tyres(r, { kind = "Fire", color = fades(c, deep, e), size = 1.35 }),
			skin(r, { a = deep, b = c, speed = 6, see = 0.7, coat = rgb255(24, 6, 6), solid = 0.92 }),
		}
	end,
	-- Tier 3 -------------------------------------------------------------------------------
	Rainbow = function(r) -- a rainbow road under the car, copies in every colour
		return {
			jet(r, { core = rgb255(120, 220, 255), edge = rgb255(255, 70, 190), length = 6 }),
			tracks(r, {
				texture = TEX.Rainbow,
				color = fades(WHITE),
				life = 1.3,
				middle = true,
				tile = 24,
				bright = 1.4,
				glow = 0.5,
			}),
			echoes(r, {
				color = function(i, age, t)
					return Color3.fromHSV((t * 0.35 + i * 0.3 + age * 0.25) % 1, 0.85, 0.9)
				end,
				count = 3,
				every = 0.14,
				life = 0.46,
				see = 0.11,
			}),
			skin(
				r,
				{ a = rgb255(255, 80, 200), b = rgb255(60, 220, 255), speed = 3, see = 0.6, coat = rgb255(60, 40, 110) }
			),
		}
	end,
	Galaxy = function(r, c, e, d) -- starlit skin, star dust, nebula behind
		return {
			jet(r, { core = c, edge = d, length = 5 }),
			skin(r, { a = e, b = d, speed = 1.1, coat = rgb255(18, 8, 48) }),
			dust(r, { kind = "Glint", color = fades(WHITE, c, d), rate = 60, size = 1.3, life = 1.6 }),
			streams(r, {
				texture = TEX.Mist,
				colors = { fades(dim(d, 0.25), e, NIGHT), fades(rgb255(50, 110, 230), e, NIGHT) },
				count = 4,
				length = 23,
				w0 = 1.8,
				w1 = 6.5,
				sway = 1.1,
				speed = 0.7,
				tile = 22,
				bright = 1.4,
			}),
			streams(r, {
				texture = TEX.Flow,
				colors = { fades(c, d) },
				count = 2,
				length = 18,
				w0 = 0.7,
				w1 = 2.6,
				see = 0.7,
			}),
		}
	end,
	Phoenix = function(r, c, e) -- burning copies that rise off the car, fire at every tyre
		local fire = fades(c, e, EMBER)
		return {
			jet(r, { core = c, edge = e, length = 9, width = 1.7 }),
			echoes(r, {
				color = between(c, rgb255(255, 50, 0)),
				count = 3,
				every = 0.16,
				life = 0.5,
				see = 0.15,
				rise = 2.6,
			}),
			tyres(r, { kind = "Fire", color = fire, all = true, size = 1.4 }),
			tracks(r, { texture = TEX.Flame, color = fire, life = 1.7, width = 2, all = true }),
			dust(r, { kind = "Embers", color = fades(c, e), rate = 46, size = 0.65, rise = 10, life = 1.2 }),
			skin(r, { a = e, b = rgb255(255, 170, 30), speed = 5, see = 0.7, coat = rgb255(150, 30, 0), solid = 0.92 }),
		}
	end,
	Hyperdrive = function(r, c, e) -- light speed: stretched copies, streaks down both flanks
		return {
			jet(r, { core = c, edge = e, length = 12, width = 1.2, shocks = true }),
			echoes(
				r,
				{ color = between(e, dim(e, 0.35)), count = 3, every = 0.16, life = 0.42, see = 0.17, stretch = 1.3 }
			),
			sides(r, {
				color = fades(c, e),
				texture = TEX.Streak,
				count = 4,
				width = 0.55,
				past = 15,
				speed = 3,
				see = 1,
			}),
			rims(r, { core = c, edge = e }),
		}
	end,
	Tempest = function(r, c, e) -- a thunderstorm dragged behind the car
		return {
			jet(r, { core = c, edge = e, length = 7 }),
			arcs(r, { core = c, edge = e, count = 16, size = 1.6, ground = true, reach = 14 }),
			rims(r, { core = c, edge = e, bolt = true, size = 1.06, width = 0.65 }),
			streams(r, {
				texture = TEX.Mist,
				colors = { fades(e, dim(e, 0.5), NIGHT) },
				count = 4,
				length = 20,
				w0 = 1.8,
				w1 = 7,
				sway = 0.9,
				speed = 0.9,
				tile = 20,
				glow = 0.6,
			}),
			skin(r, { a = e, b = dim(e, 0.5), speed = 11, see = 0.7, coat = rgb255(20, 14, 40) }),
		}
	end,
	Void = function(r, _c, e) -- the car's shadow comes loose: black copies with a red edge
		return {
			jet(r, { core = rgb255(255, 120, 110), edge = e, length = 7, width = 1.4 }),
			echoes(r, {
				color = plain(rgb255(8, 0, 4)),
				count = 4,
				every = 0.12,
				life = 0.55,
				see = 0.6,
				material = SHADOW,
			}),
			skin(r, {
				a = e,
				b = rgb255(110, 0, 12),
				speed = 4,
				beat = true,
				see = 0.7,
				coat = rgb255(6, 2, 4),
				solid = 0.96,
			}),
			tracks(r, {
				texture = TEX.Burn,
				color = fades(rgb255(255, 130, 110), e, rgb255(60, 0, 8)),
				life = 2,
				width = 2.4,
				all = true,
				bright = 2.4,
			}),
			tyres(r, { kind = "Dark", color = fades(rgb255(14, 0, 4), NIGHT), size = 1.5, all = true, rate = 1.4 }),
			streams(r, {
				texture = TEX.Flow,
				colors = { fades(e, rgb255(90, 0, 10)) },
				count = 4,
				length = 20,
				w0 = 0.8,
				w1 = 3.4,
				sway = 1,
			}),
		}
	end,
	Supernova = function(r, c, e) -- white-gold: beating skin, solar wind, golden road
		local flare = rgb255(255, 90, 20)
		return {
			jet(r, { core = c, edge = e, length = 12, width = 1.7 }),
			skin(r, { a = e, b = flare, beat = true, see = 0.8, coat = rgb255(255, 190, 70), solid = 0.92 }),
			streams(r, {
				texture = TEX.Flow,
				colors = { fades(c:Lerp(e, 0.5), e, flare), fades(e, flare, dim(flare, 0.5)) },
				count = 5,
				length = 26,
				w0 = 1.3,
				w1 = 4.6,
				sway = 1.3,
				fan = 1.5,
				lift = 0.8,
				bright = 1.1,
				see = 0.75,
			}),
			echoes(r, { color = between(e, flare), count = 3, every = 0.17, life = 0.45, see = 0.16 }),
			tracks(r, {
				texture = TEX.Flow,
				color = fades(WHITE, e, flare),
				life = 1.6,
				middle = true,
				tile = 16,
				bright = 2,
			}),
			dust(r, { kind = "Glint", color = fades(WHITE, e), rate = 60, size = 1.7, life = 1 }),
		}
	end,
	EventHorizon = function(r, c, e) -- every wheel becomes a burning accretion disc
		return {
			jet(r, { core = c, edge = e, length = 9, width = 1.4 }),
			rims(r, { core = c, edge = e, size = 1.04, width = 0.7 }),
			rims(r, { core = WHITE, edge = c, size = 0.72, width = 0.35 }),
			echoes(r, {
				color = plain(rgb255(6, 3, 8)),
				count = 3,
				every = 0.14,
				life = 0.5,
				see = 0.6,
				material = SHADOW,
				stretch = 0.6,
			}),
			skin(r, { a = e, b = c, speed = 2.6, see = 0.6, coat = rgb255(8, 6, 10), solid = 0.96 }),
			dust(r, { kind = "Embers", color = fades(e, c), rate = 60, size = 0.6, life = 0.8, inward = true }),
			sides(r, { color = fades(c, e, rgb255(160, 30, 0)), count = 3, width = 1.2, past = 15 }),
		}
	end,
	Singularity = function(r, c, e, d) -- the top of the list: space itself bends round the car
		return {
			jet(r, { core = d, edge = e, length = 13, width = 1.5, shocks = true }),
			skin(r, { a = e, b = d, speed = 3, see = 0.8, coat = rgb255(8, 4, 26), solid = 0.96 }),
			echoes(r, {
				color = function(i, age, t)
					return e:Lerp(d, 0.5 + 0.5 * sin(t * 3 + i * 1.6 + age * 2))
				end,
				count = 4,
				every = 0.15,
				life = 0.55,
				see = 0.13,
				stretch = 0.7,
			}),
			rims(r, { core = WHITE, edge = d, size = 1.02, width = 0.7 }),
			rims(r, { core = d, edge = e, size = 0.66, width = 0.45 }),
			tracks(r, {
				texture = TEX.Burn,
				color = fades(WHITE, d, e, NIGHT),
				life = 2.2,
				width = 2.6,
				all = true,
				bright = 2.6,
			}),
			streams(r, {
				texture = TEX.Flow,
				colors = { fades(d, e, dim(e, 0.4)), fades(e, d, dim(d, 0.5)) },
				count = 5,
				length = 27,
				w0 = 1.1,
				w1 = 4.4,
				sway = 1.4,
				fan = 1.35,
				lift = 0.7,
				bright = 1,
				see = 0.6,
			}),
			arcs(r, { core = WHITE, edge = d, count = 6, size = 1.2, ground = true, reach = 12 }),
			dust(r, { kind = "Glint", color = fades(d, e), rate = 60, size = 1.2, life = 0.9, inward = true }),
		}
	end,
}

----------------------------------------------------------------------------------------

-- A picture that has never been drawn shows as a solid bar for some seconds, and preloading
-- does not help (see Client/Jetstream). So one hair-thin beam per drawing sits under your own
-- car from the start, all but invisible, and ribbons wait until those have had WARM seconds.
local WARM = 6
local warmFrom: number? = nil
function NitroSpecials.Warm(body: BasePart)
	if body:FindFirstChild("NitroWarm") then
		return
	end
	local a = Instance.new("Attachment")
	a.Name = "NitroWarm"
	a.Position = V(0, 0.4, 0)
	a.Parent = body
	local b = Instance.new("Attachment")
	b.Name = "NitroWarmEnd"
	b.Position = V(0, 0.4, 2)
	b.Parent = body
	for _, texture in TEX do
		local beam = Instance.new("Beam")
		beam.Attachment0 = a
		beam.Attachment1 = b
		beam.Texture = texture
		beam.Width0, beam.Width1 = 0.3, 0.3
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Transparency = NumberSequence.new(0.985)
		beam.Parent = a
	end
	warmFrom = warmFrom or os.clock()
end

function NitroSpecials.Has(id: string): boolean
	return LOOKS[id] ~= nil
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- variant = an entry of Config.BoostColors.
function NitroSpecials.Build(variant: any, ctx: Context): Special
	local look = LOOKS[variant.Id] or LOOKS.Stock
	local rig = measure(ctx)
	local core, edge = rgb(variant.Core), rgb(variant.Edge)
	local layers = look(rig, core, edge, if variant.Color2 then rgb(variant.Color2) else edge)
	local frame: Frame = { k = 0, dt = 0, t = 0, speed = 0, moving = 0, bend = 0, on = false }
	local shown = false
	return {
		update = function(on, dt, t)
			if not warmFrom then
				NitroSpecials.Warm(ctx.body)
			end
			local ready = os.clock() - (warmFrom or 0) > WARM
			frame.on = on and ready
			frame.dt = dt
			frame.t = t
			local goal = if frame.on then 1 else 0
			frame.k += (goal - frame.k) * (1 - math.exp(-(if frame.on then 9 else 5) * dt))
			if frame.k < 0.015 and goal == 0 then
				frame.k = 0
			end
			local velocity = ctx.body.AssemblyLinearVelocity.Magnitude
			local quick = 1 - math.exp(-5 * dt)
			frame.speed += (math.clamp(velocity / 190, 0, 1) - frame.speed) * quick
			frame.moving += (math.clamp((velocity - 6) / 24, 0, 1) - frame.moving) * quick
			-- Streams hang where the car has been, so in a turn their ends swing wide.
			local bend = -ctx.body.AssemblyAngularVelocity.Y / math.max(velocity, 20) * 200
			frame.bend += (math.clamp(bend, -MAX_BEND, MAX_BEND) - frame.bend) * quick
			if frame.k == 0 and not shown then
				return
			end
			shown = frame.k > 0
			for _, layer in layers do
				layer.update(frame)
			end
		end,
		destroy = function()
			for _, made in rig.made do
				made:Destroy()
			end
			table.clear(rig.made)
		end,
	}
end

return NitroSpecials
