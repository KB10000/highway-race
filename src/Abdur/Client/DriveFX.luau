--!strict
-- What driving looks like, drawn on this client only:
--   * tyre smoke that thickens with the slide, on every player and police car nearby (the local
--     car already has Nafis's SkidMarks smoke, so it only gets the lingering haze on top),
--   * hits: spark streaks, glass chips, dust and a short flash, sized by how much speed the car
--     lost in that moment and placed on the side that took it,
--   * heat (Client/HeatFX): brake discs that glow after a hard stop, hot air at the exhausts,
--   * rain: drops bursting on the ground round the camera.
-- Everything is read from the cars' own velocity, so no remotes and no server work. Emitters are
-- made once per car, the hit kits are a small pool, and the Low budget gets about half.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage:WaitForChild("Shared").Contract)
local Quality = require(ReplicatedStorage:WaitForChild("Abdur").Quality)
local HeatFX = require(script.Parent.HeatFX)
local HitShield = require(script.Parent.HitShield)

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local NEAR = 260 -- studs from the camera
local SLIP_MIN, SLIP_FULL = 14, 60 -- sideways studs/s: first smoke, thickest smoke
local HAZE_RATE = 16 -- per rear wheel at full slip
local HIT_MIN, HIT_FULL = 24, 170 -- speed lost in one step (studs/s): first sparks, the full show
local HIT_REST = 0.18 -- seconds before the same car can throw another one
local KITS, KITS_LOW = 8, 3
local SPLASH_RATE, SPLASH_SIZE = 1300, 80

local DriveFX = {}

local function seq(...: number): NumberSequence
	local keys, args = {}, { ... }
	for i = 1, #args, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(args[i], args[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function emitter(parent: Instance, name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Rate = 0
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

local function ghost(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	return p
end

------------------------------------------------------------------------------------------------
-- Hits

type Kit = { part: Part, sparks: ParticleEmitter, glass: ParticleEmitter, dust: ParticleEmitter, flash: PointLight }
local kits: { Kit } = {}
local nextKit = 1

local function newKit(): Kit
	local part = ghost("HitKit", Vector3.new(1.5, 1.5, 1.5))
	part.Parent = workspace
	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 196, 120)
	flash.Range = 16
	flash.Brightness = 0
	flash.Parent = part
	return {
		part = part,
		flash = flash,
		-- The part's front (-Z) faces away from what was hit; streaks fan out of it.
		sparks = emitter(part, "Streaks", {
			Texture = SPARK,
			Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 112, 26)),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 2.5,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = seq(0, -1.8, 1, -1.8), -- below zero is long in the direction it flies
			Size = seq(0, 0.55, 0.6, 0.4, 1, 0),
			Lifetime = NumberRange.new(0.25, 0.8),
			SpreadAngle = Vector2.new(65, 40),
			Acceleration = Vector3.new(0, -75, 0),
			Drag = 1.5,
			EmissionDirection = Enum.NormalId.Front,
		}),
		glass = emitter(part, "Glass", {
			Texture = SPARK,
			Color = ColorSequence.new(Color3.fromRGB(214, 236, 246)),
			LightEmission = 0.6,
			LightInfluence = 0.6,
			Squash = seq(0, 1.4, 1, 1.4), -- slivers, not beads
			Size = seq(0, 0.32, 0.8, 0.24, 1, 0),
			Transparency = seq(0, 0.1, 0.8, 0.3, 1, 1),
			Lifetime = NumberRange.new(0.6, 1.1),
			Speed = NumberRange.new(3, 42),
			SpreadAngle = Vector2.new(100, 70),
			Drag = 1,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-500, 500),
			Acceleration = Vector3.new(0, -60, 0),
			EmissionDirection = Enum.NormalId.Front,
		}),
		dust = emitter(part, "Dust", {
			Texture = SMOKE,
			Color = ColorSequence.new(Color3.fromRGB(186, 178, 166)),
			LightInfluence = 1,
			Size = seq(0, 1.5, 1, 7),
			Transparency = seq(0, 0.6, 0.3, 0.72, 1, 1),
			Lifetime = NumberRange.new(0.7, 1.5),
			Speed = NumberRange.new(3, 10),
			SpreadAngle = Vector2.new(70, 35),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30),
			Drag = 2.5,
			Acceleration = Vector3.new(0, 1.5, 0),
			EmissionDirection = Enum.NormalId.Front,
		}),
	}
end

local function hit(body: BasePart, car: Model, change: Vector3)
	local low = Quality.Get().low
	local count = if low then KITS_LOW else KITS
	local kit = kits[nextKit]
	if not kit then
		kit = newKit()
		kits[nextKit] = kit
	end
	nextKit = nextKit % count + 1

	local flat = Vector3.new(change.X, 0, change.Z)
	local away = flat.Unit -- the way the car was pushed: what it hit is on the other side
	local shell = car:FindFirstChild("Hitbox")
	local size = if shell and shell:IsA("BasePart") then shell.Size else body.Size
	local toward = body.CFrame:VectorToObjectSpace(-away)
	-- Where that direction leaves the car's outline.
	local reach =
		math.min(size.X / 2 / math.max(math.abs(toward.X), 1e-3), size.Z / 2 / math.max(math.abs(toward.Z), 1e-3))
	local at = body.Position - away * reach + Vector3.new(0, 0.6, 0)
	kit.part.CFrame = CFrame.lookAt(at, at + away + Vector3.new(0, 0.35, 0))

	local power = math.clamp((flat.Magnitude - HIT_MIN) / (HIT_FULL - HIT_MIN), 0, 1)
	HitShield.Hit(car, at, power) -- only shows on a car with armour plates left
	local share = if low then 0.5 else 1
	kit.sparks.Speed = NumberRange.new(14 + 20 * power, 34 + 60 * power)
	kit.sparks:Emit(math.floor((10 + 70 * power) * share))
	if power > 0.15 then
		kit.dust:Emit(math.floor((3 + 12 * power) * share))
	end
	if power > 0.3 then
		kit.glass:Emit(math.floor(50 * power * share))
	end
	if not low then
		kit.flash.Brightness = 1.5 + 2.5 * power
		task.delay(0.07, function()
			kit.flash.Brightness = 0
		end)
	end
end

------------------------------------------------------------------------------------------------
-- Cars

type Track = {
	model: Model,
	body: BasePart,
	mine: boolean,
	haze: { ParticleEmitter },
	velocity: Vector3,
	position: Vector3,
	lastHit: number,
	heat: HeatFX.Heat,
}
local tracks: { [Model]: Track } = {}

local function follow(model: Model, body: BasePart): Track
	local mine = model:GetAttribute(Contract.Attributes.OwnerUserId) == Players.LocalPlayer.UserId
	local half = body.Size / 2
	local haze = {}
	for _, side in { -1, 1 } do
		local a = Instance.new("Attachment")
		a.Name = "HazeWheel"
		a.Position = Vector3.new(side * half.X * 0.78, 0.4 - half.Y, half.Z * 0.62) -- rear wheels: +Z
		a.Parent = body
		table.insert(
			haze,
			emitter(a, "TyreHaze", {
				Texture = SMOKE,
				Color = ColorSequence.new(Color3.fromRGB(228, 228, 232), Color3.fromRGB(188, 188, 194)),
				LightInfluence = 1,
				Size = seq(0, 1.4, 0.35, 5, 1, 11),
				Transparency = seq(0, 0.72, 0.25, 0.8, 1, 1),
				Lifetime = NumberRange.new(1.6, 2.8),
				Speed = NumberRange.new(1, 5),
				SpreadAngle = Vector2.new(50, 50),
				Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-25, 25),
				Drag = 1.2,
				Acceleration = Vector3.new(0, 1.6, 0),
			})
		)
	end
	return {
		model = model,
		body = body,
		mine = mine,
		haze = haze,
		velocity = body.AssemblyLinearVelocity,
		position = body.Position,
		lastHit = 0,
		heat = HeatFX.Follow(model, body),
	}
end

local function forget(model: Model, track: Track)
	HeatFX.Drop(track.heat)
	for _, e in track.haze do
		local holder = e.Parent
		if holder then
			holder:Destroy()
		end
	end
	tracks[model] = nil
end

-- Which cars are close enough to bother with (twice a second).
local function refresh()
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for model, track in tracks do
		if not model.Parent or not track.body.Parent or (track.body.Position - eye).Magnitude > NEAR * 1.2 then
			forget(model, track)
		end
	end
	for _, tag in { Contract.Tags.PlayerCar, "PoliceCar" } do
		for _, model in CollectionService:GetTagged(tag) do
			if not tracks[model] and model:IsA("Model") and model:IsDescendantOf(workspace) then
				local body = model.PrimaryPart
				if body and (body.Position - eye).Magnitude < NEAR then
					tracks[model] = follow(model, body)
				end
			end
		end
	end
end

local function stepCar(track: Track, dt: number, now: number, share: number, eye: Vector3)
	local body = track.body
	local velocity, position = body.AssemblyLinearVelocity, body.Position
	local before = track.velocity
	local jumped = (position - track.position).Magnitude > before.Magnitude * dt * 3 + 12
	track.velocity, track.position = velocity, position

	local change = (velocity - before) * Vector3.new(1, 0, 1)
	if
		not jumped
		and now - track.lastHit > HIT_REST
		and change.Magnitude > HIT_MIN
		and change:Dot(before) < 0 -- it lost speed (a boost or a shove from behind is no crash)
	then
		track.lastHit = now
		hit(body, track.model, change)
	end

	HeatFX.Step(track.heat, body, dt, track.mine, share, (position - eye).Magnitude)

	local slip = math.abs(velocity:Dot(body.CFrame.RightVector))
	local amount = math.clamp((slip - SLIP_MIN) / (SLIP_FULL - SLIP_MIN), 0, 1)
	if track.mine and track.model:GetAttribute("Burnout") == true then
		amount = 1
	end
	if body.CFrame.UpVector.Y < 0.7 or math.abs(velocity.Y) > 14 then
		amount = 0 -- rolled over or in the air: no tyre is on the road
	end
	-- (Rain keeps rubber cool: wet slides spray, they hardly smoke.)
	local rain = tonumber(Lighting:GetAttribute("Rain")) or 0
	local rate = HAZE_RATE * amount * share * (1 - 0.7 * math.clamp(rain, 0, 1))
	for _, e in track.haze do
		if math.abs(e.Rate - rate) > 0.5 or rate == 0 and e.Rate ~= 0 then
			e.Rate = rate
		end
	end
end

------------------------------------------------------------------------------------------------
-- Rain on the ground

local splashPart: Part? = nil
local splashes: ParticleEmitter? = nil
local splashRay = RaycastParams.new()
splashRay.FilterType = Enum.RaycastFilterType.Exclude

local function stepRain(share: number)
	local rain = math.clamp(tonumber(Lighting:GetAttribute("Rain")) or 0, 0, 1)
	if rain <= 0 then
		if splashes then
			splashes.Rate = 0
		end
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if not splashPart or not splashes then
		local part = ghost("RainSplashes", Vector3.new(SPLASH_SIZE, 0.1, SPLASH_SIZE))
		part.Parent = workspace
		splashPart = part
		splashes = emitter(part, "Splash", {
			Texture = SPARK,
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			EmissionDirection = Enum.NormalId.Top,
			Color = ColorSequence.new(Color3.fromRGB(206, 218, 234)),
			LightInfluence = 0.7,
			LightEmission = 0.3,
			Brightness = 1.6,
			Size = seq(0, 0.2, 0.3, 0.55, 1, 0.8),
			Squash = seq(0, 0.8, 0.35, -0.8, 1, -1.8), -- a drop that stands up, then flattens out
			Transparency = seq(0, 0.2, 0.5, 0.5, 1, 1),
			Lifetime = NumberRange.new(0.2, 0.36),
			Speed = NumberRange.new(1, 3),
			SpreadAngle = Vector2.new(20, 20),
			Acceleration = Vector3.new(0, -10, 0),
		})
	end
	-- On the ground in front of the camera; under a roof there is no rain to land.
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	local ahead = if look.Magnitude > 0.1 then look.Unit * SPLASH_SIZE * 0.35 else Vector3.zero
	local character = Players.LocalPlayer.Character
	splashRay.FilterDescendantsInstances = if character then { character } else {}
	local ground = workspace:Raycast(camera.CFrame.Position + ahead, Vector3.new(0, -80, 0), splashRay)
	local covered = workspace:Raycast(camera.CFrame.Position, Vector3.new(0, 60, 0), splashRay) ~= nil
	if ground then
		(splashPart :: Part).Position = ground.Position + Vector3.new(0, 0.12, 0)
	end
	(splashes :: ParticleEmitter).Rate = if ground and not covered then SPLASH_RATE * rain * share else 0
end

function DriveFX.Start()
	local sinceRefresh, sinceRain = 1, 1
	RunService.Heartbeat:Connect(function(dt)
		sinceRefresh += dt
		sinceRain += dt
		local share = if Quality.Get().low then 0.5 else 1
		if sinceRefresh > 0.5 then
			sinceRefresh = 0
			refresh()
		end
		if sinceRain > 0.15 then
			sinceRain = 0
			stepRain(share)
		end
		local now = os.clock()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		for _, track in tracks do
			stepCar(track, dt, now, share, eye)
		end
	end)
end

return DriveFX
