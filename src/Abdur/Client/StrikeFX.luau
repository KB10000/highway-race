--!strict
-- What the army's missiles and the saucer's weapons look like: reticles, the missile and its smoke,
-- laser strikes, the tractor beam and its lightning, impact afterglow. The server supplies the
-- target and deadline. Neither lifting nor damage depends on rendering.
local Players = game:GetService("Players")
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Abdur")
local Config = require(shared.Config)
local Names = require(shared.Names)
local Quality = require(shared.Quality)
local Flipbook = require(script.Parent:WaitForChild("Flipbook"))
local Lightning = require(script.Parent:WaitForChild("Lightning"))
local TankRig = require(script.Parent:WaitForChild("TankRig"))
-- The game's new explosion (Nafis; Abdur agreed 2026-12-30). Workspace attribute "SignatureBlast" = false: the old one.
local Signature = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Nafis")
		:WaitForChild("WickedVFX")
		:WaitForChild("Adapters")
		:WaitForChild("StrikeFX")
) :: any
local player = Players.LocalPlayer

local SCARLET = Color3.fromRGB(255, 24, 68)
local VIOLET = Color3.fromRGB(166, 65, 255)
local RED = Color3.fromRGB(255, 40, 24)
local GOLD = Color3.fromRGB(255, 163, 39)
local WHITE = Color3.fromRGB(246, 255, 255)
local PATH = "rbxasset://textures/particles/"
local SMOKE, SOFT = PATH .. "smoke_main.dds", PATH .. "explosion01_implosion_main.dds"
local GLINT, SHOCK = PATH .. "sparkles_main.dds", PATH .. "explosion01_shockwave_main.dds"
-- Our own drawings, white and standing up (Client/NitroSpecials).
local STREAK = "rbxassetid://108951697737982" -- a soft line of light, bright in its middle quarter
local FLOW = "rbxassetid://119103055985841" -- silk strands
local FLAME = "rbxassetid://124940500594323"
local UP = Vector3.yAxis
local rgb = Color3.fromRGB
local random = Random.new()
local ROTATE_UP = CFrame.Angles(0, 0, math.pi / 2)
local FX = {}
local started = false

local function lit(): boolean
	return not Quality.Get().low and player:GetAttribute(Names.Attributes.ScreenLights) ~= false
end

local function near(point: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - point).Magnitude < 950
end

local function part(parent: Instance, cf: CFrame, size: Vector3, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = "StrikeLight"
	p.Anchored = true
	p.CastShadow = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.Transparency = transparency
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function fade(item: Instance, duration: number, props: any)
	TweenService:Create(item, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function panel(
	root: Instance,
	x: number,
	y: number,
	width: number,
	height: number,
	color: Color3,
	degrees: number
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(width, height)
	f.Position = UDim2.new(0.5, x, 0.5, y)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Rotation = degrees
	f.Parent = root
	return f
end

-- A fixed canvas keeps outlines legible across the road, including slopes.
local function canvas(plate: Part): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sight"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(640, 640)
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = plate
	return gui
end

local function ring(root: Instance, diameter: number, color: Color3, width: number): Frame
	local circle = panel(root, 0, 0, diameter, diameter, color, 0)
	circle.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	local edge = Instance.new("UIStroke")
	edge.Color = color
	edge.Thickness = width
	edge.Parent = circle
	return circle
end

local function marker(owner: Instance, mode: "shell" | "laser" | "tractor")
	local alien, pulling = mode ~= "shell", mode == "tractor"
	local deadline = owner:GetAttribute("ImpactAt")
	if typeof(deadline) ~= "number" or deadline <= workspace:GetServerTimeNow() then
		return
	end
	local disc: BasePart? = nil
	local point: Vector3
	if owner:IsA("Model") then
		local center = owner.PrimaryPart or owner:WaitForChild("Circle", 0.4)
		if not owner.Parent then
			return
		end
		point = if center and center:IsA("BasePart") then center.Position else owner:GetPivot().Position
	elseif owner:IsA("BasePart") then
		point = owner.Position
		if alien then
			disc = owner
		end
	else
		return
	end
	if not near(point) and not (alien and owner:GetAttribute("TargetUserId") == player.UserId) then
		return
	end
	local now = workspace:GetServerTimeNow()
	local lock = owner:GetAttribute("LockAt")
	local lockAt: number = if pulling and typeof(lock) == "number" then lock else now
	local duration = if pulling
		then math.max(deadline - lockAt, 0.05)
		elseif alien then Config.Aliens.LaserTelegraph
		else Config.Police.ShellTelegraph
	-- The server disc matches its hit test. Use the actual size even if the attack
	-- varies between stages, so that crossing this one fixed edge is always enough.
	local radius = if disc then disc.Size.Y * 0.5 else Config.Police.ShellBlastRadius
	local startScale = if alien then 1 else Config.Police.ShellRingStart
	local rawNormal = owner:GetAttribute("StrikeNormal")
	local normal: Vector3 = if typeof(rawNormal) == "Vector3" then rawNormal else Vector3.yAxis
	if disc and disc.CFrame.RightVector.Y > 0.5 then
		normal = disc.CFrame.RightVector
	end
	local cf = CFrame.new(point + normal * 0.10) * CFrame.fromRotationBetweenVectors(Vector3.yAxis, normal)
	local tracking = lockAt > now
	local primary = if tracking then VIOLET elseif alien then SCARLET else RED
	local accent = if alien then VIOLET else GOLD
	local size = radius * 2 * startScale * 1.15
	local plate = part(workspace, cf, Vector3.new(size, 0.025, size), primary, 1)
	plate.Name = if pulling then "TractorLock" elseif alien then "SaucerLock" else "ShellLock"
	Debris:AddItem(plate, math.max(0, deadline - now) + 0.3)
	local gui = canvas(plate)
	local diameter = 640 * radius * 2 / size
	-- Keep the alien countdown wholly inside the danger circle. Its three
	-- rotating blades collapse to a white point when impact is imminent.
	local low = Quality.Get().low
	local solid = ring(gui, diameter, primary, if alien then 14 else 8)
	local stroke = solid:FindFirstChildWhichIsA("UIStroke") :: UIStroke
	ring(gui, diameter * (if alien then 0.20 else 0.46), accent, 4)
	local outer = ring(gui, diameter * (if alien then 0.8 else startScale), if alien then WHITE else accent, 5)
	local ticks = if low then 12 elseif alien then 20 else 28
	for i = 0, ticks - 1 do
		local a = 2 * math.pi * i / ticks
		local major = i % (ticks / 4) == 0
		local r = (diameter * 0.5) - 18
		panel(
			gui,
			math.cos(a) * r,
			math.sin(a) * r,
			if major then 24 else 12,
			if major then 9 else 5,
			if major then WHITE else primary,
			math.deg(a)
		)
	end
	local arms = if alien then 3 else 4
	for i = 0, arms - 1 do
		local a = math.pi * 2 * i / arms
		local dx, dz = math.cos(a), math.sin(a)
		panel(gui, dx * 27, dz * 27, 31, 5, WHITE, math.deg(a))
		-- Each pair of segments is anchored to the moving edge.
		for _, side in { -1, 1 } do
			local mark =
				panel(outer, dx * 16 - side * dz * 11, dz * 16 + side * dx * 11, 32, 8, WHITE, math.deg(a) + side * 46)
			mark.Position += UDim2.fromScale(dx * 0.5, dz * 0.5)
		end
	end
	local beacon = part(plate, cf * CFrame.new(0, 6, 0) * ROTATE_UP, Vector3.new(12, 0.34, 0.34), accent, 0.18)
	beacon.Shape = Enum.PartType.Cylinder
	local air = part(plate, beacon.CFrame, Vector3.new(12, 2.6, 2.6), primary, 0.87)
	air.Shape = Enum.PartType.Cylinder
	-- Perimeter masts remain visible at a low chase-camera angle. A horizontal
	-- white cap on every other mast lets drivers read the zone in daylight.
	local posts: { { stem: Part, cap: Part, offset: CFrame } } = {}
	local count = if alien and not low then 6 else arms
	local mastHeight = if alien then 4 else 3
	local cap = if alien then Vector3.new(1.5, 0.32, 0.4) else Vector3.new(0.75, 0.35, 0.75)
	local tip = CFrame.new(0, mastHeight / 2, 0)
	for i = 0, count - 1 do
		local a = math.pi * 2 * i / count
		local offset = CFrame.Angles(0, a, 0) * CFrame.new(0, mastHeight / 2, radius)
		local frame = cf * offset
		posts[i + 1] = {
			stem = part(plate, frame, Vector3.new(0.38, mastHeight, 0.36), primary, 0.22),
			cap = part(plate, frame * tip, cap, if alien and i % 2 == 0 then WHITE else accent, 0.07),
			offset = offset,
		}
	end
	local blades: { Part } = {}
	if alien and not low then
		for i = 1, 3 do
			blades[i] = part(plate, cf, Vector3.new(radius * 0.39, 0.15, 0.26), VIOLET, 0.08)
		end
	end
	local nextFrame = 0
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local clock = workspace:GetServerTimeNow()
		local left = deadline - clock
		if left <= 0 or not plate.Parent or not owner:IsDescendantOf(workspace) then
			connection:Disconnect()
			plate:Destroy()
			return
		end
		if alien and clock < nextFrame then
			return
		end
		nextFrame = clock + (if low then 1 / 25 else 1 / 45)
		local t = 1 - math.clamp(left / duration, 0, 1)
		if pulling and disc and (point ~= disc.Position or normal ~= disc.CFrame.RightVector) then
			point = disc.Position
			local axis = disc.CFrame.RightVector
			if axis.Y > 0.5 then
				normal = axis
			end
			cf = CFrame.new(point + normal * 0.10) * CFrame.fromRotationBetweenVectors(Vector3.yAxis, normal)
			plate.CFrame = cf
			for _, post in posts do
				local frame = cf * post.offset
				post.stem.CFrame = frame
				post.cap.CFrame = frame * tip
			end
		end
		if tracking and clock >= lockAt then
			tracking = false
			stroke.Color = SCARLET
			stroke.Thickness = 23
			fade(stroke, 0.26, { Thickness = 14 })
			air.Color = SCARLET
			beacon.Color = WHITE
			for _, post in posts do
				post.stem.Color = SCARLET
			end
			for _, blade in blades do
				blade.Color = SCARLET
			end
		end
		if alien then
			local sweep = 0.8 - 0.74 * t * t
			local spin = 210 * t + 90 * t * t - 128 * math.max(0, lockAt - clock)
			outer.Size = UDim2.fromOffset(diameter * sweep, diameter * sweep)
			outer.Rotation = spin
			for i, blade in blades do
				blade.CFrame = cf
					* CFrame.Angles(0, -math.rad(spin) + i * 2 * math.pi / 3, 0)
					* CFrame.new(0, 0.8 + t * 1.6, radius * (0.63 - 0.5 * t))
					* CFrame.Angles(0, 0.26, 0.42)
			end
			if t > 0.77 then
				stroke.Thickness = 14 + (t - 0.77) * 28
				beacon.Color = WHITE
				air.Transparency = 0.72
			end
		else
			local d = diameter * (1 + (startScale - 1) * (1 - t * t))
			outer.Size = UDim2.fromOffset(d, d)
			outer.Rotation = -35 * (1 - t)
		end
		local h = if alien then 6 + 10 * t * t else 12 - 10 * t
		local both = cf * CFrame.new(0, h * 0.5, 0) * ROTATE_UP
		beacon.Size = Vector3.new(h, 0.36 + t * 0.7, 0.36 + t * 0.7)
		air.Size = Vector3.new(h, 2.6 + t, 2.6 + t)
		beacon.CFrame = both
		air.CFrame = both
	end)
end

-- Spots that already have their own effect, so the Explosion that follows doesn't double it.
local struck: { { at: Vector3, time: number } } = {}
local function alreadyStruck(point: Vector3): boolean
	for i = #struck, 1, -1 do
		if os.clock() - struck[i].time > 1 then
			table.remove(struck, i)
		elseif (struck[i].at - point).Magnitude < 4 then
			return true
		end
	end
	return false
end

-- Fire and smoke. `size` is roughly how wide it gets, in studs. The drawings are flat cards, so
-- they float clear of the road: one that crosses it shows a straight cut (Abdur 2026-12-22).
local function blast(point: Vector3, size: number)
	if Signature.Blast(point, size) then
		return
	end
	local camera = workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - point).Magnitude else 0
	local turn = math.random(0, 359)
	local middle = point + Vector3.yAxis * size * 0.52
	Flipbook.Burst("Fireball", middle, { size = size * 1.3, spin = turn, front = 2 })
	-- Right on top of you one fireball already fills the screen; more is a white-out.
	if distance > 350 or distance < 45 or Quality.Get().low then
		return
	end
	-- A second, smaller burst off to one side keeps two blasts from looking the same.
	local side = Vector3.new(math.cos(turn), 0.7, math.sin(turn)) * size * 0.26
	Flipbook.Burst(
		"Fireball",
		middle + side,
		{ size = size * 0.8, spin = turn + 130, delay = 0.09, time = 1.2, front = 3 }
	)
end

-- One emitter per kind of dust, spark or glow, moved to wherever it is needed and let off there.
type Puff = {
	tex: string,
	color: { Color3 }, -- from young to old
	size: { number },
	clear: number,
	life: { number },
	speed: { number },
	spread: number,
	fall: number?,
	drag: number?,
	glow: number?,
	flat: boolean?, -- lies on the ground
}
local PUFFS: { [string]: Puff } = {
	Dust = { tex = SMOKE, color = { rgb(176, 160, 138), rgb(128, 120, 110) }, size = { 3, 13 }, clear = 0.45, life = { 0.9, 1.7 }, speed = { 24, 46 }, spread = 82, drag = 3.5, fall = 2 },
	Dirt = { tex = SMOKE, color = { rgb(52, 45, 38), rgb(40, 36, 32) }, size = { 1.1, 0.5 }, clear = 0, life = { 0.7, 1.3 }, speed = { 40, 82 }, spread = 48, fall = -120 },
	Embers = { tex = GLINT, color = { rgb(255, 236, 170), rgb(255, 96, 20) }, size = { 0.95, 0 }, clear = 0, life = { 0.7, 1.7 }, speed = { 34, 88 }, spread = 66, drag = 0.8, fall = -75, glow = 1 },
	Sparks = { tex = GLINT, color = { WHITE, SCARLET }, size = { 0.9, 0 }, clear = 0, life = { 0.35, 0.9 }, speed = { 30, 84 }, spread = 70, drag = 1.4, fall = -60, glow = 1 },
	Steam = { tex = SMOKE, color = { rgb(214, 150, 176), rgb(104, 96, 112) }, size = { 3, 11 }, clear = 0.62, life = { 0.8, 1.5 }, speed = { 8, 24 }, spread = 70, drag = 2.5, fall = 7 },
	Muzzle = { tex = SMOKE, color = { rgb(255, 214, 150), rgb(120, 116, 112) }, size = { 1.8, 9 }, clear = 0.35, life = { 0.6, 1.3 }, speed = { 18, 62 }, spread = 13, drag = 4.5, fall = 2 },
	Blaze = { tex = PATH .. "fire_main.dds", color = { rgb(255, 232, 170), rgb(255, 110, 30) }, size = { 1.5, 3.6 }, clear = 0.1, life = { 0.1, 0.2 }, speed = { 30, 105 }, spread = 7, drag = 5, glow = 0.9 },
	Flash = { tex = SOFT, color = { rgb(255, 244, 214), rgb(255, 190, 90) }, size = { 7, 12 }, clear = 0, life = { 0.11, 0.14 }, speed = { 0, 0 }, spread = 0, glow = 1 },
	Shock = { tex = SHOCK, color = { rgb(255, 230, 196), rgb(200, 180, 160) }, size = { 5, 46 }, clear = 0.35, life = { 0.4, 0.42 }, speed = { 0.01, 0.01 }, spread = 0, glow = 0.7, flat = true },
	Ripple = { tex = SHOCK, color = { WHITE, SCARLET }, size = { 3, 34 }, clear = 0.1, life = { 0.36, 0.38 }, speed = { 0.01, 0.01 }, spread = 0, glow = 1, flat = true },
	Scorch = { tex = SOFT, color = { rgb(9, 8, 8), rgb(16, 15, 15) }, size = { 22, 24 }, clear = 0.12, life = { 5, 6 }, speed = { 0.01, 0.01 }, spread = 0, flat = true },
	Heat = { tex = SOFT, color = { rgb(255, 176, 70), rgb(255, 60, 10) }, size = { 15, 9 }, clear = 0.1, life = { 1.3, 1.5 }, speed = { 0.01, 0.01 }, spread = 0, glow = 1, flat = true },
	Burn = { tex = SOFT, color = { rgb(255, 196, 206), rgb(160, 24, 110) }, size = { 16, 9 }, clear = 0, life = { 1.1, 1.3 }, speed = { 0.01, 0.01 }, spread = 0, glow = 1, flat = true },
}

local function emitter(p: Puff, parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = p.tex
	e.Color = ColorSequence.new(p.color[1], p.color[2])
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, p.size[1]),
		NumberSequenceKeypoint.new(0.35, p.size[1] + (p.size[2] - p.size[1]) * 0.6),
		NumberSequenceKeypoint.new(1, p.size[2]),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, p.clear),
		NumberSequenceKeypoint.new(0.55, p.clear + (1 - p.clear) * 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(p.life[1], p.life[2])
	e.Speed = NumberRange.new(p.speed[1], p.speed[2])
	e.SpreadAngle = Vector2.new(p.spread, p.spread)
	e.Acceleration = Vector3.new(0, p.fall or 0, 0)
	e.Drag = p.drag or 0
	e.LightEmission = p.glow or 0
	e.LightInfluence = if p.glow then 0 else 1
	e.Rotation = NumberRange.new(0, 360)
	if p.tex == SMOKE then
		e.RotSpeed = NumberRange.new(-45, 45)
	end
	if p.flat then
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	end
	e.Parent = parent
	return e
end

local loaded: { [string]: { spots: { Attachment }, next: number } } = {}
-- `way`: up from the ground for a blast, along the gun for its smoke.
local function puff(name: string, at: Vector3, way: Vector3, count: number)
	local set = loaded[name]
	if not set then
		set = { spots = {}, next = 1 }
		loaded[name] = set
	end
	local i = set.next
	set.next = i % 3 + 1 -- three of each, so shots in the same frame don't pull at one another
	local spot = set.spots[i]
	if not spot then
		spot = Instance.new("Attachment")
		spot.Name = "AbdurStrike"
		spot.Parent = workspace.Terrain
		emitter(PUFFS[name], spot)
		set.spots[i] = spot
	end
	spot.CFrame = CFrame.new(at) * CFrame.fromRotationBetweenVectors(UP, way)
	local e = spot:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	e:Emit(math.max(1, math.floor(count * (if Quality.Get().low then 0.35 else 1))))
end

local function spotAt(at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = "AbdurStrike"
	a.Position = at
	a.Parent = workspace.Terrain
	return a
end

local function lamp(parent: Attachment, color: Color3, range: number, brightness: number): PointLight?
	if not lit() then
		return nil
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, range, brightness
	light.Parent = parent
	return light
end

local function glare(at: Vector3, color: Color3, range: number, brightness: number, time: number)
	local spot = spotAt(at)
	local light = lamp(spot, color, range, brightness)
	if light then
		fade(light, time, { Brightness = 0 })
	end
	Debris:AddItem(spot, time + 0.1)
end

local function ray(a: Attachment, b: Attachment, texture: string, color: Color3, clear: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Texture = texture
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 30
	beam.TextureSpeed = 0
	beam.Color = ColorSequence.new(color)
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Transparency = NumberSequence.new(clear)
	beam.Parent = a
	return beam
end

-- The saucer's shot: a white-hot core in scarlet and violet, energy racing down it, that swells,
-- holds and thins out to nothing.
local SHAFT = { { 7, 0, 0.92 }, { 17, 0.35, 0.1 }, { 40, 0.8, 0 } } -- width, clear, share of white
local function shaft(from: Vector3, to: Vector3)
	local a, b = spotAt(from), spotAt(to)
	local beams: { { beam: Beam, wide: number } } = {}
	for i, layer in SHAFT do
		local tint = (if i == 3 then VIOLET:Lerp(SCARLET, 0.6) else SCARLET):Lerp(WHITE, layer[3])
		table.insert(beams, { beam = ray(a, b, STREAK, tint, layer[2]), wide = layer[1] })
	end
	local energy = ray(a, b, FLOW, SCARLET:Lerp(WHITE, 0.4), 0.15)
	energy.TextureSpeed = 7
	table.insert(beams, { beam = energy, wide = 6 })
	local born = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - born) / 0.5
		if t >= 1 then
			connection:Disconnect()
			a:Destroy()
			b:Destroy()
			return
		end
		local wide = if t < 0.1 then t * 12.5 elseif t < 0.4 then 1.35 - t else 0.95 * (1 - (t - 0.4) / 0.6) ^ 2
		wide *= random:NextNumber(0.88, 1.06)
		for _, layer in beams do
			layer.beam.Width0, layer.beam.Width1 = layer.wide * wide * 0.7, layer.wide * wide
		end
	end)
end

-- The saucer nearest to `from` and the lamp under its belly, where everything leaves it.
local function belly(from: Vector3, within: Instance): (Vector3, Model?)
	local best: Model?, gap = nil, 160
	for _, model in within:GetChildren() do
		if model:IsA("Model") and model.Name == "UFO" then
			local d = (model:GetPivot().Position - from).Magnitude
			if d < gap then
				best, gap = model, d
			end
		end
	end
	local glass = best and best:FindFirstChild("Emitter")
	return if glass and glass:IsA("BasePart") then glass.Position else from, best
end

local function rim(at: Vector3): Vector3
	local turn = random:NextNumber(0, 2 * math.pi)
	return at + Vector3.new(math.cos(turn) * 15, 2.2, math.sin(turn) * 15)
end

-- Before a shot: light gathers under the saucer, sparks run in from its rim, a thin line finds the spot.
local function charge(owner: Instance)
	local deadline = owner:GetAttribute("ImpactAt")
	local home = owner.Parent
	if not owner:IsA("BasePart") or not home or typeof(deadline) ~= "number" or not near(owner.Position) then
		return
	end
	local start, ufo = belly(owner.Position + UP * Config.Aliens.HoverHeight, home)
	if not ufo then
		return
	end
	local a, b = spotAt(start), spotAt(owner.Position)
	local line = ray(a, b, STREAK, SCARLET, 0.3)
	local glow = emitter({ tex = SOFT, color = { rgb(255, 224, 230), SCARLET }, size = { 1, 1 }, clear = 0.1, life = { 0.09, 0.12 }, speed = { 0, 0 }, spread = 0, glow = 1 }, a)
	glow.LockedToPart = true
	glow.Rate = 45
	glow.Enabled = true
	local light = lamp(a, SCARLET, 45, 0)
	local spark = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local left = deadline - workspace:GetServerTimeNow()
		if left <= 0 or not ufo.Parent or not owner:IsDescendantOf(workspace) then
			connection:Disconnect()
			a:Destroy()
			b:Destroy()
			return
		end
		local t = 1 - math.clamp(left / Config.Aliens.LaserTelegraph, 0, 1)
		local at = belly(a.Position, home)
		a.Position = at
		glow.Size = NumberSequence.new(2 + 13 * t * t)
		line.Width0, line.Width1 = 1 + 2 * t, 1 + 2 * t
		line.Transparency = NumberSequence.new(0.75 - 0.5 * t)
		if light then
			light.Brightness = 5 * t
		end
		if os.clock() > spark then
			spark = os.clock() + 0.16 - 0.08 * t
			Lightning.Strike(rim(at), at, { color = VIOLET, width = 0.16, time = 0.14, wild = 0.12 })
		end
	end)
end

local function impact(target: Vector3, source: Vector3?)
	table.insert(struck, { at = target, time = os.clock() })
	if not near(target) then
		return
	end
	local ground = target + UP * 0.25
	if not source then
		blast(target, Config.Police.ShellBlastRadius * 2.1)
		puff("Scorch", ground, UP, 1)
		puff("Heat", ground + UP * 0.05, UP, 1)
		puff("Shock", ground + UP * 0.5, UP, 1)
		puff("Dust", ground, UP, 18)
		puff("Dirt", ground, UP, 16)
		puff("Embers", ground + UP, UP, 28)
		glare(target + UP * 5, GOLD, 46, 7, 0.6)
		return
	end
	local low = Quality.Get().low
	local radius = Config.Aliens.LaserRadius
	local home = workspace:FindFirstChild("Abdur")
	local from = belly(source, home and home:FindFirstChild("Aliens") or workspace)
	shaft(from, target)
	Flipbook.Burst("Plasma", target + UP * radius * 0.7, { size = radius * 2.1, color = SCARLET, front = 3 })
	puff("Scorch", ground, UP, 1)
	puff("Burn", ground + UP * 0.05, UP, 1)
	puff("Ripple", ground + UP * 0.4, UP, 1)
	puff("Sparks", ground + UP * 0.5, UP, 34)
	puff("Dirt", ground, UP, 8)
	puff("Steam", ground + UP, UP, 10)
	glare(target + UP * 4, SCARLET, 42, 7, 0.6)
	for i = 1, if low then 1 else 3 do
		Lightning.Strike(from, target, { color = if i == 1 then SCARLET else VIOLET, width = 0.34, time = 0.42, wild = 0.07 })
	end
	-- It earths itself: short bolts running out over the road.
	for i = 1, if low then 2 else 6 do
		local turn = i * math.pi / 3 + random:NextNumber(-0.4, 0.4)
		local reach = radius * random:NextNumber(0.7, 1.25)
		local to = ground + Vector3.new(math.cos(turn) * reach, 0.2, math.sin(turn) * reach)
		task.delay(random:NextNumber(0, 0.22), Lightning.Strike, ground + UP * 0.4, to, { color = VIOLET, width = 0.2, time = 0.3, wild = 0.13 })
	end
end

-- The tractor beam: a soft cone of light with strands drawn up it, hoops climbing, grit lifted off the
-- road and lightning that leaps from the saucer's rim to the ground. Violet while it hunts, scarlet
-- and wilder once it is locked. The server's cylinder (+X end on the road) only says where it is.
local CONE = { { STREAK, 2.5, 0.8 }, { STREAK, 5, 0.86 }, { FLOW, 1.2, 0.76 }, { FLOW, 0.72, 0.62 } } -- texture, width, clear
local TOP, FOOT = 7, 19 -- studs wide
local function tractor(column: Instance)
	if not column:IsA("BasePart") or not near(column.Position) then
		return
	end
	local low = Quality.Get().low
	column.LocalTransparencyModifier = 1
	local lock, impactAt = column:GetAttribute("LockAt"), column:GetAttribute("ImpactAt")
	local lockAt: number = if typeof(lock) == "number" then lock else workspace:GetServerTimeNow()
	local duration = if typeof(impactAt) == "number" then math.max(impactAt - lockAt, 0.1) else 1
	local a, b = spotAt(column.Position), spotAt(column.Position)
	local beams: { Beam } = {}
	for i, layer in CONE do
		local beam = ray(a, b, layer[1], VIOLET, layer[3])
		beam.TextureLength = if i == 4 then 22 else 34
		beam.TextureSpeed = if layer[1] == FLOW then -1.1 - 0.7 * (i - 3) else 0
		beams[i] = beam
	end
	local group = Instance.new("Folder")
	group.Name = "TractorPull"
	group.Parent = column
	-- Loose grit and glowing motes rise off the road.
	local bed = part(group, column.CFrame, Vector3.new(FOOT * 0.8, 0.2, FOOT * 0.8), VIOLET, 1)
	local grit = emitter({ tex = SMOKE, color = { rgb(150, 138, 126), rgb(120, 104, 140) }, size = { 1.2, 5 }, clear = 0.6, life = { 0.8, 1.4 }, speed = { 6, 14 }, spread = 8, fall = 22 }, bed)
	local motes = emitter({ tex = GLINT, color = { WHITE, VIOLET }, size = { 0.7, 0.1 }, clear = 0, life = { 0.8, 1.5 }, speed = { 10, 26 }, spread = 6, fall = 26, glow = 1 }, bed)
	local hoops = emitter({ tex = SHOCK, color = { VIOLET, WHITE }, size = { FOOT * 1.35, TOP * 1.35 }, clear = 0.35, life = { 1.5, 1.5 }, speed = { 34, 34 }, spread = 0, glow = 1, flat = true }, b)
	hoops.Rate, hoops.Enabled = 2.4, true
	grit.Rate, motes.Rate = if low then 6 else 18, if low then 10 else 40
	grit.Enabled, motes.Enabled = true, true
	local light = lamp(b, VIOLET, 30, 2)
	local nextBolt = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if not column:IsDescendantOf(workspace) then
			connection:Disconnect()
			a:Destroy()
			b:Destroy()
			return
		end
		local elapsed = workspace:GetServerTimeNow() - lockAt
		local power = math.clamp(elapsed / duration, 0, 1)
		local axis, length = column.CFrame, column.Size.X
		local foot = (axis * CFrame.new(length / 2, 0, 0)).Position
		local head = belly((axis * CFrame.new(-length / 2, 0, 0)).Position, column.Parent :: Instance)
		a.Position, b.Position = head, foot
		bed.CFrame = CFrame.new(foot + UP * 0.3)
		local tint = if elapsed < 0 then VIOLET else SCARLET:Lerp(VIOLET, 0.35)
		local breathe = 1 + 0.05 * math.sin(elapsed * 17) + power * 0.12
		for i, beam in beams do
			local wide = CONE[i][2] * breathe
			beam.Width0, beam.Width1 = TOP * wide, FOOT * wide
			beam.Color = ColorSequence.new(tint:Lerp(WHITE, if i == 1 then 0.35 + 0.3 * power elseif i == 4 then 0.35 else 0))
			beam.Transparency = NumberSequence.new(CONE[i][3], math.min(CONE[i][3] + 0.1 - 0.12 * power, 1))
		end
		if light then
			light.Color = tint
			light.Brightness = 1.6 + 2.4 * power + random:NextNumber(-0.4, 0.4)
		end
		if os.clock() > nextBolt then
			nextBolt = os.clock() + (if low then 0.5 else random:NextNumber(0.1, 0.34) * (1 - 0.55 * power))
			local turn, reach = random:NextNumber(0, 2 * math.pi), random:NextNumber(2, FOOT / 2)
			local to = foot + Vector3.new(math.cos(turn) * reach, 0.3, math.sin(turn) * reach)
			Lightning.Strike(rim(head), to, { color = tint, width = 0.26 + 0.14 * power, time = 0.24, wild = 0.08, forks = 2 })
			puff("Sparks", to, UP, 5)
			glare(to + UP * 3, tint, 22, 4, 0.18)
		end
	end)
end

-- Every explosion in the game is a Roblox Explosion in workspace, whoever made it. Ours is
-- drawn instead of the stock one, and the plain glowing ball that comes with it is hidden.
local function onWorkspaceChild(child: Instance)
	if child:IsA("Explosion") then
		child.Visible = false
		local point, radius = child.Position, child.BlastRadius
		local size = child:GetAttribute("BlastSize") -- a vehicle: as big as it is (Shared/BlastMath)
		task.wait() -- the strike event for the same blast may arrive just after it
		if near(point) and not alreadyStruck(point) then
			blast(point, if typeof(size) == "number" then math.clamp(size, 8, 60) else math.clamp(radius * 2, 18, 34))
		end
	elseif child.Name == "Fireball" and child:IsA("BasePart") then
		child.LocalTransparencyModifier = 1 -- its light stays
	end
end

-- One tank missile: fired from the gun, flown on an arc to its target, gone when it lands.
local function missilePiece(root: BasePart, piece: BasePart, size: Vector3, at: CFrame, color: Color3): BasePart
	piece.Size, piece.Color, piece.Material = size, color, Enum.Material.Metal
	piece.CanCollide, piece.CanTouch, piece.CanQuery, piece.CastShadow = false, false, false, false
	piece.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = root, piece, at
	weld.Parent = piece
	piece.Parent = root
	return piece
end

local STEEL, PALE, TIP, SOOTY = rgb(74, 78, 66), rgb(196, 192, 176), rgb(150, 44, 30), rgb(30, 30, 32)
local function missile(shot: any)
	if typeof(shot) ~= "table" or typeof(shot.from) ~= "CFrame" or typeof(shot.to) ~= "Vector3" or typeof(shot.at) ~= "number" then
		return
	end
	local muzzle: CFrame, to: Vector3 = shot.from, shot.to
	local from, way = muzzle.Position, muzzle.LookVector
	if not near(from) and not near(to) then
		return
	end
	-- The gun goes off.
	puff("Flash", from + way * 2, way, 1)
	puff("Muzzle", from + way, way, 20)
	puff("Embers", from + way, way, 8)
	puff("Dust", from - way * 6 - UP * 5, UP, 8)
	puff("Blaze", from, way, 26)
	glare(from + way * 3, GOLD, 34, 3.5, 0.2)

	local flight = Config.Police.ShellTelegraph
	local function point(t: number): Vector3
		return from:Lerp(to, t) + UP * (math.sin(t * math.pi) * Config.Police.ShellArcHeight)
	end
	local root = part(workspace, muzzle, Vector3.one * 0.3, STEEL, 1)
	root.Name = "TankMissile"
	Debris:AddItem(root, flight + 3)
	local along = CFrame.Angles(0, math.pi / 2, 0) -- a cylinder lies along X
	local function tube(length: number, wide: number, z: number, color: Color3)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		missilePiece(root, p, Vector3.new(length, wide, wide), CFrame.new(0, 0, z) * along, color)
	end
	tube(3.6, 0.95, 0, STEEL)
	tube(0.35, 1, -1, PALE)
	tube(0.5, 0.7, 2, SOOTY)
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Sphere
	round.Parent = missilePiece(root, Instance.new("Part"), Vector3.new(0.95, 0.95, 2.4), CFrame.new(0, 0, -1.8), TIP)
	for i = 0, 3 do
		local fin = CFrame.Angles(0, 0, i * math.pi / 2) * CFrame.new(0, 0.8, 1.2)
		missilePiece(root, Instance.new("WedgePart"), Vector3.new(0.1, 0.75, 1.3), fin, PALE)
	end
	local tail, tongue = Instance.new("Attachment"), Instance.new("Attachment")
	tail.Position, tongue.Position = Vector3.new(0, 0, 2.2), Vector3.new(0, 0, 10)
	tail.Parent, tongue.Parent = root, root
	for i, beam in { ray(tail, tongue, FLAME, rgb(255, 138, 40), 0), ray(tail, tongue, STREAK, rgb(255, 236, 190), 0) } do
		beam.TextureLength, beam.TextureSpeed = 9, 4
		beam.Width0, beam.Width1 = if i == 1 then 2 else 3, if i == 1 then 3 else 0.4
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	local smoke = emitter({ tex = SMOKE, color = { GOLD, GOLD }, size = { 1.5, 7 }, clear = 0.2, life = { 1.1, 1.8 }, speed = { 0, 3 }, spread = 180, drag = 1, fall = 1.5 }, tail)
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(255, 214, 140)),
		ColorSequenceKeypoint.new(0.07, rgb(255, 128, 40)),
		ColorSequenceKeypoint.new(0.18, rgb(126, 118, 112)),
		ColorSequenceKeypoint.new(1, rgb(168, 166, 164)),
	})
	smoke.LightInfluence = 0.6
	smoke.Rate = if Quality.Get().low then 40 else 130
	smoke.Enabled = true
	lamp(tail, rgb(255, 150, 60), 24, 5)
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = 1 - (shot.at - workspace:GetServerTimeNow()) / flight
		if t >= 1 or not root.Parent then
			connection:Disconnect()
			-- Only its smoke stays, until Debris takes it.
			for _, item in root:GetDescendants() do
				if item:IsA("BasePart") then
					item.Transparency = 1
				elseif item:IsA("Beam") or item:IsA("PointLight") or item:IsA("ParticleEmitter") then
					item.Enabled = false
				end
			end
			return
		end
		t = math.max(t, 0)
		root.CFrame = CFrame.lookAt(point(t), point(t + 0.01)) * CFrame.Angles(0, 0, t * 9)
	end)
end

function FX.Start(remote: RemoteEvent)
	if started then
		return
	end
	started = true
	Flipbook.Preload({ "Fireball", "Plasma" })
	task.spawn(function() -- a picture that is still loading shows as a plain square
		local pictures = { STREAK, FLOW }
		for _, kind in PUFFS do
			table.insert(pictures, kind.tex)
		end
		game:GetService("ContentProvider"):PreloadAsync(pictures)
	end)
	Signature.Start(function(): boolean
		return Quality.Get().low
	end)
	workspace.ChildAdded:Connect(onWorkspaceChild)
	local function watch(tag: string, receive: (Instance) -> ())
		Tags:GetInstanceAddedSignal(tag):Connect(receive)
		for _, obj in Tags:GetTagged(tag) do
			task.spawn(receive, obj)
		end
	end
	watch(Names.Tags.MissileTarget, function(obj)
		marker(obj, "shell")
	end)
	watch("AbdurLaserTarget", function(obj)
		task.spawn(charge, obj)
		marker(obj, "laser")
	end)
	watch("AbdurTractorTarget", function(obj)
		marker(obj, "tractor")
	end)
	watch("AbdurTractorBeam", tractor)
	watch("AbdurArmyTank", TankRig.Attach)
	TankRig.Start()
	remote.OnClientEvent:Connect(function(kind, data)
		if kind == "MissileImpact" and typeof(data) == "Vector3" then
			impact(data, nil)
		elseif kind == "MissileLaunch" then
			missile(data)
		elseif
			kind == "LaserStrike"
			and typeof(data) == "table"
			and typeof(data.target) == "Vector3"
			and typeof(data.origin) == "Vector3"
		then
			impact(data.target, data.origin)
		end
	end)
end

return FX
