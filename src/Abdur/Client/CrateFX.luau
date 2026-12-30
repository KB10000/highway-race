--!strict
-- How a supply crate looks alive (Abdur 2026-12-30: "the color and effects depends on the rarity").
-- Every client draws it from two attributes of the model (Server/Crates): Rank and State. The rarer,
-- the more there is: dust; cold mist; arcs; gold sparks; crystal shards; embers and smoke. A soft
-- column of light in the rank's colour shows it from far off. Low graphics: fewer and simpler.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config")) :: any
local Quality = require(AbdurShared:WaitForChild("Quality"))
local ChestFlow = require(script.Parent.ChestFlow)

local PATH = "rbxasset://textures/particles/"
local SOFT, GLINT, SMOKE = PATH .. "explosion01_implosion_main.dds", PATH .. "sparkles_main.dds", PATH .. "smoke_main.dds"
local FIRE, RING = PATH .. "fire_main.dds", PATH .. "explosion01_shockwave_main.dds"
local NEAR = 500 -- studs from the camera: beyond this only the column shows
local up = Vector3.yAxis
local rgb = Color3.fromRGB

type Look = {
	dust: { any }, -- emitters: see `emitter`
	light: number,
	column: number, -- studs high
	arcs: number?,
	shards: number?,
	flicker: boolean?,
}

local LOOKS: { [string]: Look } = {
	Common = {
		light = 0.25,
		column = 90,
		dust = { { tex = SMOKE, color = rgb(190, 170, 140), size = { 1.2, 4 }, life = { 2, 3 }, rate = 3, speed = { 0.4, 1.4 }, clear = 0.75 } },
	},
	Rare = {
		light = 0.35,
		column = 120,
		dust = {
			{ tex = SMOKE, color = rgb(170, 215, 255), size = { 2, 7 }, life = { 2, 3.2 }, rate = 9, speed = { 1.5, 3 }, clear = 0.7, glow = 0.35, fall = -0.8 },
			{ tex = GLINT, color = rgb(190, 230, 255), size = { 0.35, 0 }, life = { 0.8, 1.4 }, rate = 6, speed = { 0.5, 2 }, clear = 0, glow = 1 },
		},
	},
	Epic = {
		light = 0.45,
		column = 140,
		arcs = 3,
		dust = {
			{ tex = SOFT, color = rgb(170, 85, 255), size = { 2.5, 0.5 }, life = { 0.7, 1.2 }, rate = 9, speed = { 0.5, 2 }, clear = 0.55, glow = 1 },
			{ tex = GLINT, color = rgb(226, 190, 255), size = { 0.5, 0 }, life = { 0.4, 0.8 }, rate = 14, speed = { 4, 9 }, clear = 0, glow = 1 },
		},
	},
	Legendary = {
		light = 0.45,
		column = 180,
		dust = {
			{ tex = GLINT, color = rgb(255, 214, 110), size = { 0.75, 0 }, life = { 1.4, 2.4 }, rate = 26, speed = { 1, 4 }, clear = 0, glow = 1, fall = 3.2 },
			{ tex = SOFT, color = rgb(255, 180, 50), size = { 5, 7 }, life = { 1.2, 1.8 }, rate = 4, speed = { 0, 0.4 }, clear = 0.82, glow = 1 },
		},
	},
	Mythic = {
		light = 0.55,
		column = 210,
		shards = 7,
		dust = {
			{ tex = GLINT, color = rgb(255, 150, 200), size = { 0.8, 0 }, life = { 1, 1.8 }, rate = 24, speed = { 2, 6 }, clear = 0, glow = 1, fall = 1.5 },
			{ tex = SOFT, color = rgb(255, 60, 130), size = { 4, 8 }, life = { 1.2, 2 }, rate = 5, speed = { 0, 0.6 }, clear = 0.8, glow = 1 },
		},
	},
	Calamity = {
		light = 0.6,
		column = 260,
		arcs = 2,
		flicker = true,
		dust = {
			{ tex = SMOKE, color = rgb(60, 10, 14), size = { 3, 11 }, life = { 2.4, 3.6 }, rate = 9, speed = { 1, 3 }, clear = 0.62, fall = 3 },
			{ tex = FIRE, color = rgb(255, 60, 30), size = { 1.6, 0.2 }, life = { 0.7, 1.3 }, rate = 16, speed = { 1, 4 }, clear = 0.25, glow = 0.9, fall = 5 },
			{ tex = GLINT, color = rgb(255, 120, 60), size = { 0.4, 0 }, life = { 1.4, 2.6 }, rate = 22, speed = { 2, 7 }, clear = 0, glow = 1, fall = 4 },
		},
	},
}

type Shown = {
	model: Model,
	box: BasePart,
	stuff: { Instance }, -- goes when the state changes
	light: PointLight?,
	bright: number,
	arcs: { { beam: Beam, a: Attachment, b: Attachment } },
	shards: { BasePart },
	small: number,
}

local CrateFX = {}
local shown: { [Model]: Shown } = {}
local folder: Folder

function CrateFX.Color(rank: string): Color3
	for _, r in Config.MysteryBox.Ranks do
		if r.Id == rank then
			return Color3.fromRGB(r.Color[1], r.Color[2], r.Color[3])
		end
	end
	return Color3.new(1, 1, 1)
end

local function ramp(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function emitter(spec: any, scale: number, parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = spec.tex
	e.Color = ColorSequence.new(spec.color)
	e.Size = ramp(spec.size[1] * scale, spec.size[2] * scale)
	e.Lifetime = NumberRange.new(spec.life[1], spec.life[2])
	e.Speed = NumberRange.new(spec.speed[1] * scale, spec.speed[2] * scale)
	e.Rate = spec.rate * (if Quality.Get().low then 0.4 else 1)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, spec.clear),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightEmission = spec.glow or 0
	e.LightInfluence = if spec.glow then 0 else 1
	e.Acceleration = Vector3.new(0, spec.fall or 0, 0)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-25, 25)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Parent = parent
	return e
end

-- One burst: the landing, a pick-up, a loss, the opening.
function CrateFX.Burst(position: Vector3, color: Color3, strength: number)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.new(4, 1, 4)
	p.Position = position + up
	p.Parent = folder
	local many = if Quality.Get().low then 0.4 else 1
	local function once(spec: any, count: number)
		local e = emitter(spec, 1, p)
		e.Rate = 0
		e.Drag = 3
		e:Emit(math.ceil(count * many))
	end
	once({ tex = SMOKE, color = rgb(190, 175, 150), size = { 2, 12 }, life = { 0.9, 1.7 }, speed = { 12, 26 }, rate = 0, clear = 0.5 }, 18)
	once({ tex = GLINT, color = color, size = { 1.1, 0 }, life = { 0.6, 1.3 }, speed = { 18, 46 }, rate = 0, clear = 0, glow = 1, fall = -20 }, 26 * strength)
	local ring = emitter({ tex = RING, color = color, size = { 2, 26 * strength }, life = { 0.45, 0.55 }, speed = { 0, 0 }, rate = 0, clear = 0.15, glow = 1 }, 1, p)
	ring.Rate = 0
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.Speed = NumberRange.new(0.01)
	ring.SpreadAngle = Vector2.zero
	ring:Emit(2)
	local flash = Instance.new("PointLight")
	flash.Color, flash.Range, flash.Brightness = color, 34, 5 * strength
	flash.Parent = p
	task.spawn(function()
		for _ = 1, 12 do
			task.wait(0.04)
			flash.Brightness *= 0.75
		end
		flash:Destroy()
		task.wait(2)
		p:Destroy()
	end)
end

local function clear(s: Shown)
	for _, thing in s.stuff do
		thing:Destroy()
	end
	table.clear(s.stuff)
	table.clear(s.arcs)
	table.clear(s.shards)
	s.light = nil
end

local function dress(s: Shown)
	clear(s)
	local rank, state = s.model:GetAttribute("Rank"), s.model:GetAttribute("State")
	local look = LOOKS[rank]
	if not look or state == "Open" then
		return
	end
	local color = CrateFX.Color(rank)
	local low = Quality.Get().low
	local carried = state == "Carried"
	s.small = if carried then 0.5 else 1
	local function keep(thing: Instance): any
		table.insert(s.stuff, thing)
		return thing
	end
	for i, spec in look.dust do
		if not low or i == #look.dust then
			keep(emitter(spec, s.small, s.box))
		end
	end
	local light = keep(Instance.new("PointLight")) :: PointLight
	light.Color, light.Range, light.Brightness = color, if carried then 16 else 26, look.light
	light.Parent = s.box
	s.light, s.bright = light, look.light
	-- The column, seen from far off.
	local a, b = keep(Instance.new("Attachment")) :: Attachment, keep(Instance.new("Attachment")) :: Attachment
	a.Parent, b.Parent = s.box, s.box
	a.WorldPosition = s.box.Position + up * 2 * s.small
	b.WorldPosition = a.WorldPosition + up * look.column * (if carried then 0.45 else 1)
	for i, width in { 2.4, 0.5 } do
		local beam = keep(Instance.new("Beam")) :: Beam
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = true
		beam.Width0, beam.Width1 = width * s.small, width * 1.7 * s.small
		beam.Color = ColorSequence.new(if i == 1 then color else color:Lerp(Color3.new(1, 1, 1), 0.55))
		beam.LightEmission, beam.LightInfluence = 0.6, 0
		local thin = (if i == 1 then 0.84 else 0.7) + (if rank == "Common" then 0.1 else 0)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), -- grows out of the crate
			NumberSequenceKeypoint.new(0.06, thin),
			NumberSequenceKeypoint.new(0.5, thin + (1 - thin) * 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = s.box
	end
	if low then
		return
	end
	for _ = 1, look.arcs or 0 do
		local from, to = keep(Instance.new("Attachment")) :: Attachment, keep(Instance.new("Attachment")) :: Attachment
		from.Parent, to.Parent = s.box, s.box
		local beam = keep(Instance.new("Beam")) :: Beam
		beam.Attachment0, beam.Attachment1 = from, to
		beam.FaceCamera = true
		beam.Width0, beam.Width1 = 0.22 * s.small, 0.08 * s.small
		beam.Segments = 7
		beam.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.5))
		beam.LightEmission, beam.LightInfluence = 1, 0
		beam.Parent = s.box
		table.insert(s.arcs, { beam = beam, a = from, b = to })
	end
	for i = 1, look.shards or 0 do
		local shard = keep(Instance.new("WedgePart")) :: WedgePart
		shard.Anchored, shard.CanCollide, shard.CanQuery, shard.CanTouch, shard.CastShadow = true, false, false, false, false
		shard.Size = Vector3.new(0.35, 1.1 + 0.12 * (i % 4), 0.6) * s.small
		shard.Material, shard.Color = Enum.Material.Neon, color:Lerp(Color3.new(1, 1, 1), 0.15 * (i % 3))
		shard.Parent = folder
		table.insert(s.shards, shard)
	end
end

local random = Random.new()
local function animate(s: Shown, now: number)
	local look = LOOKS[s.model:GetAttribute("Rank")]
	if not look then
		return
	end
	if look.flicker and s.light then
		s.light.Brightness = s.bright * (0.75 + 0.25 * math.noise(now * 6, 0.5))
	end
	for i, arc in s.arcs do
		-- A new bolt every so often, gone most of the time.
		local beat = (now * 1.7 + i * 0.37) % 1
		arc.beam.Enabled = beat < 0.35
		if arc.beam.Enabled then
			local half = s.box.Size / 2
			local function edge(): Vector3
				local side = if random:NextNumber() < 0.5 then -1 else 1
				return Vector3.new(half.X * side, random:NextNumber(-half.Y, half.Y), random:NextNumber(-half.Z, half.Z))
			end
			if beat < 0.03 or arc.a.Position == Vector3.zero then
				arc.a.Position, arc.b.Position = edge(), edge()
			end
			arc.beam.CurveSize0 = random:NextNumber(-3, 3) * s.small
			arc.beam.CurveSize1 = random:NextNumber(-3, 3) * s.small
		end
	end
	local middle = s.box.Position
	for i, shard in s.shards do
		local turn = now * 0.7 + i / #s.shards * math.pi * 2
		local out = (5.4 + 0.5 * math.sin(now * 1.3 + i)) * s.small
		local at = middle + Vector3.new(math.cos(turn) * out, (math.sin(now * 1.1 + i * 2) * 1.4 + 1.2) * s.small, math.sin(turn) * out)
		shard.CFrame = CFrame.new(at) * CFrame.Angles(now * 0.9 + i, turn, 0.5)
	end
end

local function add(model: Instance)
	if not model:IsA("Model") or shown[model] then
		return
	end
	while model.Parent and not (model.PrimaryPart and model:GetAttribute("Rank")) do
		task.wait(0.1) -- still streaming in
	end
	local box = model.PrimaryPart
	if not model.Parent or not box or shown[model] then
		return
	end
	local s: Shown = { model = model, box = box, stuff = {}, light = nil, bright = 1, arcs = {}, shards = {}, small = 1 }
	shown[model] = s
	dress(s)
	model:GetAttributeChangedSignal("State"):Connect(function()
		dress(s)
		CrateFX.Burst(box.Position, CrateFX.Color(model:GetAttribute("Rank")), if model:GetAttribute("State") == "Open" then 1.5 else 1)
	end)
end

-- The key you won, turning over your car.
function CrateFX.ShowKey(id: string, rank: string, body: BasePart)
	local place, parts = ChestFlow.Key(id, 1.5, folder)
	for _, p in parts do
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = CrateFX.Color(rank), 18, 2.5
	light.Parent = parts[1]
	local started = os.clock()
	local running: RBXScriptConnection
	running = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t > 4 or not body.Parent then
			running:Disconnect()
			local model = parts[1]:FindFirstAncestorOfClass("Model")
			for _, p in parts do
				p:Destroy()
			end
			if model then
				model:Destroy()
			end
			return
		end
		local rise = 1 - (1 - math.min(t / 0.7, 1)) ^ 3
		local leave = math.max(t - 3.6, 0) / 0.4
		place(CFrame.new(body.Position + up * (3 + 4 * rise + 6 * leave * leave)) * CFrame.Angles(0, t * 2.4, 0))
		if leave > 0 then
			for _, p in parts do
				p.Transparency = math.max(p.Transparency, leave)
			end
		end
	end)
end

function CrateFX.Start(parent: Folder)
	folder = parent
	CollectionService:GetInstanceAddedSignal("SupplyCrate"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("SupplyCrate"):Connect(function(model)
		local s = shown[model :: Model]
		if s then
			clear(s)
			shown[model :: Model] = nil
		end
	end)
	for _, model in CollectionService:GetTagged("SupplyCrate") do
		task.spawn(add, model)
	end
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		local now = os.clock()
		for _, s in shown do
			if (s.box.Position - camera.CFrame.Position).Magnitude < NEAR then
				animate(s, now)
			end
		end
	end)
end

return CrateFX
