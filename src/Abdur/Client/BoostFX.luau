--!strict
-- Nitro boost effects in your nitro variant (Config.BoostColors, Server/NitroShop).
--   On every boosting car (car attribute AbdurBoosting, set by the server so everyone sees
--   it; the variant is the car attribute AbdurBoostColor, also set by the server): a
--   two-tone flame cone out of the back, light trails off the rear corners, a coloured glow
--   and the variant's own effect particles (embers, sparks, frost, toxic smoke, star dust
--   ...). Rainbow cycles colours, Plasma and Galaxy blend to a second colour, Lightning
--   flickers, Void burns black.
--   Preview: the NITRO screen sets the LOCAL car attribute AbdurBoostPreview (this client
--   only) to show a variant on your own car while you look at it, boosting or not.
--   On your own screen while you boost: streaks of light rushing out from the centre in
--   your colour and a small camera hum (Nafis's controller does the FOV kick).
-- The two outlets share a particle budget. Detailed ribbons are local and distance-limited.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))
local NitroSpecials = require(script.Parent:WaitForChild("NitroSpecials"))
local Jetstream = require(script.Parent:WaitForChild("Jetstream"))

local LINES = 34
local SHAKE = 0.06
local PREVIEW_ATTRIBUTE = "AbdurBoostPreview"

local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local EMBERS = "rbxasset://textures/particles/fire_sparks_main.dds"

-- The effect emitter per Effect. Color: which colours it takes ("core", "edge", "both").
type Extra = {
	texture: string,
	rate: number,
	life: { number },
	speed: { number },
	size: { number },
	spread: number,
	accel: Vector3?,
	drag: number?,
	rotSpeed: number?,
	light: number,
	transparency: number,
	color: string,
	world: boolean, -- false: the particles ride with the car
}
local EXTRAS: { [string]: Extra } = {
	Flame = {
		texture = SPARKLES,
		rate = 24,
		life = { 0.25, 0.5 },
		speed = { 9, 17 },
		size = { 0.34, 0 },
		spread = 16,
		accel = Vector3.new(0, 4, 0),
		light = 1,
		transparency = 0,
		color = "both",
		world = true,
	},
	Fire = {
		texture = EMBERS,
		rate = 28,
		life = { 0.45, 0.8 },
		speed = { 6, 12 },
		size = { 0.35, 0 },
		spread = 25,
		accel = Vector3.new(0, 7, 0),
		light = 1,
		transparency = 0,
		color = "both",
		world = true,
	},
	Lightning = {
		texture = SPARKLES,
		rate = 40,
		life = { 0.06, 0.14 },
		speed = { 22, 34 },
		size = { 0.9, 0.2 },
		spread = 40,
		rotSpeed = 600,
		light = 1,
		transparency = 0,
		color = "core",
		world = false,
	},
	Ice = {
		texture = SPARKLES,
		rate = 22,
		life = { 0.6, 1 },
		speed = { 3, 6 },
		size = { 0.4, 0.1 },
		spread = 45,
		accel = Vector3.new(0, -10, 0),
		drag = 2,
		rotSpeed = 90,
		light = 0.6,
		transparency = 0,
		color = "both",
		world = true,
	},
	Toxic = {
		texture = SMOKE,
		rate = 22,
		life = { 0.7, 1.2 },
		speed = { 3, 7 },
		size = { 0.9, 3.4 },
		rotSpeed = 70,
		spread = 30,
		accel = Vector3.new(0, 4, 0),
		light = 0.35,
		transparency = 0.45,
		color = "edge",
		world = true,
	},
	Plasma = {
		texture = SPARKLES,
		rate = 16,
		life = { 0.2, 0.35 },
		speed = { 10, 16 },
		size = { 0.6, 0 },
		spread = 20,
		light = 1,
		transparency = 0,
		color = "both",
		world = false,
	},
	Galaxy = {
		texture = SPARKLES,
		rate = 30,
		life = { 1, 1.6 },
		speed = { 1, 3 },
		size = { 0.3, 0 },
		spread = 70,
		drag = 3,
		rotSpeed = 45,
		light = 1,
		transparency = 0,
		color = "both",
		world = true,
	},
	Rainbow = {
		texture = SPARKLES,
		rate = 18,
		life = { 0.5, 0.8 },
		speed = { 4, 8 },
		size = { 0.4, 0 },
		spread = 40,
		drag = 1,
		light = 1,
		transparency = 0,
		color = "both",
		world = true,
	},
	-- Showpiece effects (Client/NitroSpecials) get a matching emitter on top.
	Storm = {
		texture = SPARKLES,
		rate = 30,
		life = { 0.06, 0.12 },
		speed = { 26, 38 },
		size = { 0.7, 0.1 },
		spread = 50,
		rotSpeed = 600,
		light = 1,
		transparency = 0,
		color = "core",
		world = false,
	},
	Phoenix = {
		texture = EMBERS,
		rate = 34,
		life = { 0.5, 0.9 },
		speed = { 5, 10 },
		size = { 0.45, 0 },
		spread = 35,
		accel = Vector3.new(0, 9, 0),
		light = 1,
		transparency = 0,
		color = "both",
		world = true,
	},
	Comet = {
		texture = SPARKLES,
		rate = 24,
		life = { 0.8, 1.3 },
		speed = { 1, 3 },
		size = { 0.35, 0 },
		spread = 60,
		drag = 2,
		light = 1,
		transparency = 0,
		color = "core",
		world = true,
	},
	Spirit = {
		texture = SMOKE,
		rate = 10,
		life = { 0.9, 1.4 },
		speed = { 1, 3 },
		size = { 1.5, 3.5 },
		spread = 40,
		accel = Vector3.new(0, 3, 0),
		rotSpeed = 60,
		light = 0.8,
		transparency = 0.55,
		color = "edge",
		world = true,
	},
	Supernova = {
		texture = SPARKLES,
		rate = 14,
		life = { 0.4, 0.7 },
		speed = { 6, 12 },
		size = { 0.5, 0 },
		spread = 70,
		drag = 2,
		light = 1,
		transparency = 0,
		color = "both",
		world = true,
	},
	Void = {
		texture = SMOKE,
		rate = 14,
		life = { 0.7, 1.1 },
		speed = { 2, 5 },
		size = { 1.2, 3.2 },
		spread = 30,
		accel = Vector3.new(0, 2, 0),
		light = 0,
		transparency = 0.3,
		color = "core",
		world = true,
	},
}

type CarFX = {
	car: Model,
	flameCore: ParticleEmitter,
	flameEdge: ParticleEmitter,
	core2: ParticleEmitter,
	edge2: ParticleEmitter,
	extra: ParticleEmitter,
	trails: { Trail },
	light: PointLight,
	on: boolean,
	effect: string?,
	ctx: NitroSpecials.Context,
	special: NitroSpecials.Special?,
	stream: Jetstream.Jetstream,
	offAt: number, -- when the boost stopped (specials fade out for SETTLE seconds)
}

-- Showpiece effects (Client/NitroSpecials) only on cars this close to the camera.
local SPECIAL_RANGE = 235
local SETTLE = 1.6

local BoostFX = {}

local boostById: { [string]: any } = {}
for _, boost in Config.BoostColors do
	boostById[boost.Id] = boost
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- The variant shown on a car: this client's preview (own car only), else the equipped one.
local function variantOf(car: Model): any
	return boostById[car:GetAttribute(PREVIEW_ATTRIBUTE) :: any]
		or boostById[car:GetAttribute("AbdurBoostColor") :: any]
		or boostById.Stock
end

-- Core and edge colours at time t (animated effects move them), and the effect name.
local function colorsFor(car: Model, t: number): (Color3, Color3, string)
	local boost = variantOf(car)
	local effect = boost.Effect or "Flame"
	local core, edge = rgb(boost.Core), rgb(boost.Edge)
	if effect == "Rainbow" then
		local hue = t * 0.6 % 1
		return Color3.fromHSV(hue, 0.25, 1), Color3.fromHSV(hue, 0.95, 1), effect
	elseif boost.Color2 and (effect == "Plasma" or effect == "Galaxy") then
		-- Plasma throbs fast between its colours, Galaxy drifts slowly.
		local speed = if effect == "Plasma" then 5 else 0.8
		local blend = 0.5 + 0.5 * math.sin(t * speed)
		return core, edge:Lerp(rgb(boost.Color2), blend), effect
	end
	return core, edge, effect
end

local function makeFX(car: Model): CarFX?
	local body = car.PrimaryPart
	if not body then
		return nil
	end
	local pivot, size = car:GetBoundingBox()
	local centre = body.CFrame:PointToObjectSpace(pivot.Position)
	local halfLength = math.max(size.X, size.Z) / 2
	local halfWidth = math.min(size.X, size.Z) / 2
	-- Rear centre (front = -Z in the car's space) and both rear corners.
	local rear = Instance.new("Attachment")
	rear.Name = "AbdurBoostRear"
	rear.Position = Vector3.new(0, centre.Y - size.Y * 0.276, centre.Z + halfLength - 0.12)
	rear.Orientation = Vector3.new(0, 0, 0)
	rear.Parent = body
	local function outlet(side: number): Attachment
		local a = Instance.new("Attachment")
		a.Name = "NitroOutlet"
		a.Position = rear.Position + Vector3.new(side * math.clamp(halfWidth * 0.61, 1.15, 2.45), 0, 0)
		a.Parent = body
		return a
	end
	local left, right = outlet(-1), outlet(1)
	local function emitter(
		port: Attachment,
		sizeStart: number,
		speed: number,
		life: number,
		light: number
	): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/fire_main.dds"
		e.EmissionDirection = Enum.NormalId.Back
		e.LightEmission = light
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, sizeStart), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(life * 0.7, life)
		e.Speed = NumberRange.new(speed * 0.8, speed)
		e.SpreadAngle = Vector2.new(8, 8)
		e.Rate = 44
		e.LockedToPart = true
		e.Enabled = false
		e.Parent = port
		return e
	end
	local extra = Instance.new("ParticleEmitter")
	extra.Name = "AbdurBoostEffect"
	extra.EmissionDirection = Enum.NormalId.Back
	extra.LightInfluence = 0
	extra.Enabled = false
	extra.Parent = rear
	local trails = {}
	for _, side in { -1, 1 } do
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(side * halfWidth * 0.8, rear.Position.Y + 0.81, rear.Position.Z - 0.33)
		a0.Parent = body
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(side * halfWidth * 0.8, rear.Position.Y + 0.54, rear.Position.Z - 0.33)
		a1.Parent = body
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = 0.204
		trail.MaxLength = 26
		trail.MinLength = 0.08
		trail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.86),
			NumberSequenceKeypoint.new(0.12, 1),
			NumberSequenceKeypoint.new(0.7, 0.29),
			NumberSequenceKeypoint.new(1, 0.01),
		})
		trail.LightEmission = 1
		trail.FaceCamera = true
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.27),
			NumberSequenceKeypoint.new(0.22, 0.41),
			NumberSequenceKeypoint.new(0.76, 0.87),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.Enabled = false
		trail.Parent = body
		table.insert(trails, trail)
	end
	local light = Instance.new("PointLight")
	light.Range = 10
	light.Brightness = 3
	light.Enabled = false
	local wash = Instance.new("Attachment")
	wash.Name = "NitroRoadLight"
	wash.Position = rear.Position + Vector3.new(0, 0.36, 2.7)
	wash.Parent = body
	light.Parent = wash
	local ctx = {
		car = car,
		body = body,
		rear = rear,
		halfLength = halfLength,
		halfWidth = halfWidth,
		height = size.Y,
	}
	return {
		car = car,
		ctx = ctx,
		stream = Jetstream.Build(ctx),
		special = nil,
		offAt = -math.huge,
		flameCore = emitter(left, 1.24, 21, 0.16, 1),
		flameEdge = emitter(left, 1.85, 14, 0.225, 0.74),
		core2 = emitter(right, 1.24, 21, 0.16, 1),
		edge2 = emitter(right, 1.85, 14, 0.225, 0.74),
		extra = extra,
		trails = trails,
		light = light,
		on = false,
		effect = nil,
	}
end

-- Sets the effect emitter up for a new effect (only when the effect changes).
local function setEffect(fx: CarFX, effect: string)
	fx.effect = effect
	fx.flameCore.LightEmission = if effect == "Void" or effect == "BlackHole" then 0 else 1 -- a black core reads dark
	if fx.special then
		fx.special.destroy()
		fx.special = nil
	end
	fx.flameEdge.Texture = if effect == "Toxic" or effect == "Ice" then SMOKE else "rbxasset://textures/particles/fire_main.dds"
	fx.edge2.Texture = fx.flameEdge.Texture
	fx.core2.LightEmission = fx.flameCore.LightEmission
	for _, em in { fx.flameCore, fx.flameEdge, fx.core2, fx.edge2, fx.extra } do
		em:Clear()
	end
	for _, trail in fx.trails do
		trail:Clear()
	end
	local extra = EXTRAS[effect]
	if not extra then
		fx.extra.Rate = 0
		fx.extra.Enabled = false
		return
	end
	local e = fx.extra
	e.Texture = extra.texture
	e.Rate = extra.rate
	e.Lifetime = NumberRange.new(extra.life[1], extra.life[2])
	e.Speed = NumberRange.new(extra.speed[1], extra.speed[2])
	e.Size = NumberSequence.new(extra.size[1], extra.size[2])
	e.SpreadAngle = Vector2.new(extra.spread, extra.spread)
	e.Acceleration = extra.accel or Vector3.zero
	e.Drag = extra.drag or 0
	e.RotSpeed = if extra.rotSpeed then NumberRange.new(-extra.rotSpeed, extra.rotSpeed) else NumberRange.new(0)
	e.Rotation = NumberRange.new(0, 360)
	e.LightEmission = extra.light
	e.Transparency = NumberSequence.new(extra.transparency, 1)
	e.LockedToPart = not extra.world
end

local function setFX(fx: CarFX, on: boolean, t: number, dt: number)
	local core, edge, effect = colorsFor(fx.car, t)
	if fx.effect ~= effect then
		setEffect(fx, effect)
	end
	-- The showpiece, built the first time this car boosts near us with that effect.
	local camera = workspace.CurrentCamera
	local near = camera ~= nil and (fx.ctx.body.Position - camera.CFrame.Position).Magnitude < SPECIAL_RANGE
	if on and near and not fx.special and NitroSpecials.Has(effect) then
		fx.special = NitroSpecials.Build(effect, fx.ctx)
	end
	if fx.special then
		fx.special.update(on and near, dt, t, core, edge)
	end
	local mph = Contract.Units.StudsPerSecondToMph(fx.ctx.body.AssemblyLinearVelocity.Magnitude)
	fx.stream.update(on and near, mph, edge, dt)
	fx.flameCore.Color = ColorSequence.new(core)
	fx.flameEdge.Color = ColorSequence.new(edge)
	fx.core2.Color = fx.flameCore.Color
	fx.edge2.Color = fx.flameEdge.Color
	local extra = EXTRAS[effect]
	if extra then
		fx.extra.Color = if extra.color == "core"
			then ColorSequence.new(core)
			elseif extra.color == "edge" then ColorSequence.new(edge)
			else ColorSequence.new(core, edge)
	end
	-- Lightning flickers the glow and the trails like an arc.
	local flicker = effect == "Lightning"
		and on
		and Players.LocalPlayer:GetAttribute(Names.Attributes.ScreenLights) ~= false
	local ribbon = ColorSequence.new({
		ColorSequenceKeypoint.new(0, core:Lerp(edge, 0.42)),
		ColorSequenceKeypoint.new(0.34, edge),
		ColorSequenceKeypoint.new(1, edge:Lerp(core, 0.23)),
	})
	for _, trail in fx.trails do
		trail.Color = ribbon
		trail.Enabled = on and (not flicker or math.random() > 0.35)
	end
	fx.light.Color = edge
	fx.light.Brightness = if flicker then 1.28 + math.sin(t * 21) * 0.46 else 1.28 + 0.14 * math.sin(t * 8)
	if fx.on ~= on then
		fx.on = on
		if not on then
			fx.offAt = t
		end
		fx.flameCore.Enabled = on
		fx.flameEdge.Enabled = on
		fx.core2.Enabled = on
		fx.edge2.Enabled = on
		if on then
			fx.core2:Emit(5)
			fx.flameCore:Emit(5)
		end
		fx.light.Enabled = on
	end
	fx.extra.Enabled = on and extra ~= nil
end

function BoostFX.Start()
	local player = Players.LocalPlayer

	-- World effects on every car.
	local effects: { [Model]: CarFX } = {}
	local function watch(car: Instance)
		if not car:IsA("Model") then
			return
		end
		car.Destroying:Once(function()
			local fx = effects[car]
			if fx and fx.special then
				fx.special.destroy() -- its parts live outside the car
			end
			effects[car] = nil
		end)
	end
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		watch(car)
	end
	CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(watch)

	-- Screen streaks for your own boost.
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurBoostFX"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2 -- under the HUD
	gui:SetAttribute("Owner", Names.Owner)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	type Streak = { frame: Frame, angle: number, progress: number, speed: number }
	local streaks: { Streak } = {}
	local random = Random.new()
	for _ = 1, LINES do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BorderSizePixel = 0
		frame.BackgroundTransparency = 1
		local taper = Instance.new("UIGradient")
		taper.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.75, 0.18),
			NumberSequenceKeypoint.new(0.96, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		taper.Parent = frame
		frame.Parent = holder
		table.insert(streaks, {
			frame = frame,
			angle = random:NextNumber(0, math.pi * 2),
			progress = random:NextNumber(),
			speed = random:NextNumber(1.6, 2.6),
		})
	end
	-- Vignette: the screen edges glow in your nitro colour and darken towards the corners,
	-- so the middle of the screen feels like it rushes at you. Four edge bands, each a
	-- gradient fading towards the centre.
	local vignette: { { frame: Frame, gradient: UIGradient } } = {}
	for _, edge in
		{
			{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.32), 90 },
			{ UDim2.fromScale(0, 0.68), UDim2.fromScale(1, 0.32), -90 },
			{ UDim2.fromScale(0, 0), UDim2.fromScale(0.26, 1), 0 },
			{ UDim2.fromScale(0.74, 0), UDim2.fromScale(0.26, 1), 180 },
		}
	do
		local band = Instance.new("Frame")
		band.Position = edge[1]
		band.Size = edge[2]
		band.BorderSizePixel = 0
		band.BackgroundColor3 = Color3.new(1, 1, 1)
		band.BackgroundTransparency = 1
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = edge[3]
		gradient.Parent = band
		band.Parent = holder
		table.insert(vignette, { frame = band, gradient = gradient })
	end
	-- A quick flash in your colour the moment the boost kicks in.
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BorderSizePixel = 0
	flash.BackgroundTransparency = 1
	flash.Parent = gui
	local flashLeft = 0
	local wasOn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local strength = 0
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		local own = Contract.GetPlayerCar(player)
		for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
			if not car:IsA("Model") then
				continue
			end
			local boosting = car:GetAttribute("AbdurBoosting") == true or car:GetAttribute(PREVIEW_ATTRIBUTE) ~= nil
			local fx = effects[car]
			-- (Your own car's is made before the first boost: the jetstream has to warm up.)
			if (boosting or car == own) and not fx then
				fx = makeFX(car)
				if fx then
					effects[car] = fx
				end
			end
			-- Idle cars: nothing to recolour every frame (the jetstream and a showpiece get SETTLE s to fade out).
			if fx and (boosting or fx.on or t - fx.offAt < SETTLE) then
				setFX(fx, boosting, t, dt)
			end
		end

		local car = own
		local body = car and car.PrimaryPart
		local on = car ~= nil
			and (car:GetAttribute("NitroActive") == true or car:GetAttribute("AbdurBoosting") == true)
			and player:GetAttribute(Names.Attributes.ScreenLights) ~= false
		local mph = if body then Contract.Units.StudsPerSecondToMph(body.AssemblyLinearVelocity.Magnitude) else 0
		local target = if on then math.clamp(mph / 160, 0.35, 1) else 0
		strength += (target - strength) * math.clamp(dt * 6, 0, 1)
		if on and not wasOn and car then
			flashLeft = 0.22
			local _, flashEdge = colorsFor(car, t)
			flash.BackgroundColor3 = flashEdge:Lerp(Color3.new(1, 1, 1), 0.5)
		end
		wasOn = on
		flashLeft = math.max(flashLeft - dt, 0)
		flash.BackgroundTransparency = 1 - (flashLeft / 0.22) * 0.16
		holder.Visible = strength > 0.02
		if not holder.Visible or not car then
			return
		end
		local core, edge = colorsFor(car, t)
		for _, band in vignette do
			band.frame.BackgroundColor3 = edge:Lerp(Color3.new(0, 0, 0), 0.35)
			-- Solid-ish at the screen edge, clear by the inner side of the band.
			band.gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1 - 0.44 * strength),
				NumberSequenceKeypoint.new(0.45, 1 - 0.125 * strength),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		local size = holder.AbsoluteSize

		for i, streak in streaks do
			streak.progress += dt * streak.speed * (0.6 + strength)
			if streak.progress > 1 then
				streak.progress -= 1
				streak.angle = random:NextNumber(0, math.pi * 2)
			end
			local radius = math.min(
				size.X / math.max(0.001, math.abs(math.cos(streak.angle))),
				size.Y / math.max(0.001, math.abs(math.sin(streak.angle)))
			) * 0.5
			local distance = radius * (0.59 + streak.progress * 0.62)
			local length = radius * (0.085 + streak.progress * 0.36 * strength)
			streak.frame.Position = UDim2.fromOffset(
				size.X / 2 + math.cos(streak.angle) * distance,
				size.Y / 2 + math.sin(streak.angle) * distance
			)
			streak.frame.Size = UDim2.fromOffset(length, if i % 4 == 1 then 3 else 1.6)
			streak.frame.Rotation = math.deg(streak.angle)
			streak.frame.BackgroundColor3 = if i % 3 == 0 then core else edge
			streak.frame.BackgroundTransparency = 1 - strength * 0.78 * math.sin(streak.progress * math.pi)
		end
		local camera = workspace.CurrentCamera
		if camera then
			camera.CFrame = camera.CFrame
				* CFrame.Angles(
					math.sin(t * 37) * SHAKE * strength * 0.02,
					math.sin(t * 29) * SHAKE * strength * 0.02,
					0
				)
		end
	end)
end

return BoostFX
