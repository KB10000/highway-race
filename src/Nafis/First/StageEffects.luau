--!strict
-- Simple stand-ins for the effects of the 3D loading scenes. The real ones come from the studio's VFX system:
-- ReplicatedStorage/Nafis/WickedVFX/Stage/<Name>, same three functions (brand/LoadingScreen/STAGE_FOR_VFX.md).
-- Effects.new(name, ...) takes the real one if it is there and works, else the one below.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BLOB, SMOKE = "rbxassetid://135146667687631", "rbxassetid://139581885575793"
local FLAME, DROP = "rbxassetid://137505138877120", "rbxassetid://135486676175478"
local rgb = Color3.fromRGB
local GRID, ONCE = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot

type Setup = { [string]: any }
type Frames = { [string]: CFrame }

local M = {}
M.BLOB = BLOB

local function seq(...: number): NumberSequence
	local v, keys = { ... }, {}
	for i = 1, #v, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(v[i], v[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function source(parent: Instance, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored = "Source", size, 1, true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = parent
	return p
end

local function emitter(parent: Instance, values: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.EmissionDirection = 0, Enum.NormalId.Front
	for k, v in values do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- Water behind the tyres --------------------------------------------------------------------
local Spray = {}
Spray.__index = Spray

function Spray.new(parent: Instance, setup: Setup, quality: number): any
	local self = setmetatable({ list = {} }, Spray) :: any
	local v = setup.speed
	for _ = 1, setup.wheels do
		local p = source(parent, Vector3.new(setup.wide or 1, 0.2, 0.4))
		local mist = emitter(p, {
			Texture = SMOKE, FlipbookLayout = GRID, FlipbookMode = ONCE, Speed = NumberRange.new(v * 0.55, v * 0.85), Drag = 5,
			SpreadAngle = Vector2.new(9, 7), Acceleration = Vector3.new(0, 16, 0), Lifetime = NumberRange.new(0.28, 0.55),
			Size = seq(0, 0.5, 0.25, 1.9, 1, 5), Transparency = seq(0, 1, 0.06, 0.8, 0.4, 0.9, 1, 1),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
			Color = ColorSequence.new(setup.tint or rgb(214, 210, 222)), LightInfluence = 0.9, LightEmission = 0.12,
		})
		local drops = emitter(p, {
			Texture = DROP, Orientation = Enum.ParticleOrientation.VelocityParallel, Speed = NumberRange.new(v * 0.6, v * 0.98), Drag = 1.6,
			SpreadAngle = Vector2.new(13, 9), Acceleration = Vector3.new(0, -90, 0), Lifetime = NumberRange.new(0.14, 0.32),
			Size = seq(0, 0.1, 1, 0.07), Squash = seq(0, 1.4, 1, 1), Transparency = seq(0, 0.25, 0.7, 0.35, 1, 1),
			Color = ColorSequence.new(rgb(255, 236, 214)), LightInfluence = 0.5, LightEmission = 0.5,
		})
		table.insert(self.list, { p = p, mist = mist, drops = drops })
	end
	self.much = quality * (setup.much or 1)
	return self
end

function Spray:Pose(_sim: number, speed: number, frames: Frames)
	for i, s in self.list do
		-- the water leaves with most of the car's own speed, so in the world it still flies forward
		s.p.CFrame = frames["Wheel" .. i] * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(17), 0, 0)
		s.mist.TimeScale, s.mist.Rate = speed, 60 * self.much
		s.drops.TimeScale, s.drops.Rate = speed, 150 * self.much
	end
end

function Spray:Destroy()
	for _, s in self.list do
		s.p:Destroy()
	end
end

-- Smoke of a spinning tyre ----------------------------------------------------------------------
local TyreSmoke = {}
TyreSmoke.__index = TyreSmoke

function TyreSmoke.new(parent: Instance, setup: Setup, quality: number): any
	local self = setmetatable({ list = {}, much = quality * (setup.slip or 0.3) }, TyreSmoke) :: any
	for _ = 1, setup.wheels do
		local p = source(parent, Vector3.new(1.1, 0.2, 0.5))
		table.insert(self.list, { p = p, e = emitter(p, {
			Texture = SMOKE, FlipbookLayout = GRID, FlipbookMode = ONCE, Speed = NumberRange.new(4, 16), Drag = 3, SpreadAngle = Vector2.new(24, 18),
			Acceleration = Vector3.new(0, 9, 0), Lifetime = NumberRange.new(0.5, 1), Size = seq(0, 0.8, 0.3, 3, 1, 7.5),
			Transparency = seq(0, 1, 0.05, 0.55, 0.5, 0.75, 1, 1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
			Color = ColorSequence.new(rgb(206, 202, 214)), LightInfluence = 1,
		}) })
	end
	return self
end

function TyreSmoke:Pose(_sim: number, speed: number, frames: Frames)
	for i, s in self.list do
		s.p.CFrame = frames["Wheel" .. i]
		s.e.TimeScale, s.e.Rate = speed, 260 * self.much
	end
end
TyreSmoke.Destroy = Spray.Destroy

-- Exhaust: a breath of vapour, and a short flame when the driver lifts ------------------------------
local Exhaust = {}
Exhaust.__index = Exhaust

function Exhaust.new(parent: Instance, setup: Setup, _quality: number): any
	local self = setmetatable({ list = {}, pops = setup.pops or {}, last = nil }, Exhaust) :: any
	for i = 1, setup.pipes do
		local p = source(parent, Vector3.new(0.2, 0.2, 0.2))
		local breath = emitter(p, {
			Texture = SMOKE, FlipbookLayout = GRID, FlipbookMode = ONCE, EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(setup.speed * 0.7, setup.speed * 0.8), Drag = 7, SpreadAngle = Vector2.new(4, 4),
			Lifetime = NumberRange.new(0.1, 0.2), Size = seq(0, 0.3, 1, 1.7), Transparency = seq(0, 0.86, 0.5, 0.93, 1, 1),
			Color = ColorSequence.new(rgb(196, 200, 214)), Rotation = NumberRange.new(0, 360), LightInfluence = 0.8,
		})
		-- small and directed, behind the tip: the pipe stays visible
		local flame = emitter(p, {
			Texture = FLAME, FlipbookLayout = GRID, FlipbookMode = ONCE, LockedToPart = true, Speed = NumberRange.new(18, 58), Drag = 5, SpreadAngle = Vector2.new(5, 5),
			Lifetime = NumberRange.new(0.04, 0.09), Size = seq(0, 0.16, 0.35, 0.62, 1, 0.3), Squash = seq(0, 1, 1, 0.4), Transparency = seq(0, 0.15, 0.6, 0.4, 1, 1),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Color = ColorSequence.new(rgb(255, 214, 150), rgb(255, 104, 30)), LightEmission = 1, LightInfluence = 0, Brightness = 1.2,
		})
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Parent = rgb(255, 150, 70), 11, 0, p
		table.insert(self.list, { p = p, breath = breath, flame = flame, light = light, late = (i - 1) * 0.011 })
	end
	return self
end

function Exhaust:Pose(sim: number, speed: number, frames: Frames)
	local last = self.last or sim
	self.last = sim
	for i, s in self.list do
		s.p.CFrame = frames["Pipe" .. i]
		s.breath.TimeScale, s.breath.Rate, s.flame.TimeScale = speed, 70, speed
		local glow = 0
		for _, pop in self.pops do
			local t = sim - pop - s.late
			if t > 0 then
				glow = math.max(glow, math.clamp(t / 0.006, 0, 1) * math.exp(-t / 0.03))
				if last - pop - s.late <= 0 and sim - last < 0.02 then
					s.flame:Emit(8)
				end
			end
		end
		s.light.Brightness = glow * 4
	end
end
Exhaust.Destroy = Spray.Destroy

-- A blast at sim 0: only light and a rough fireball until the real one is here ------------------------
local Blast = {}
Blast.__index = Blast

function Blast.new(parent: Instance, setup: Setup, quality: number): any
	local p = source(parent, Vector3.new(4, 2, 4))
	local size = setup.size or 26
	local fire = emitter(p, {
		Texture = FLAME, FlipbookLayout = GRID, FlipbookMode = ONCE, Shape = Enum.ParticleEmitterShape.Sphere, Speed = NumberRange.new(size * 1.2, size * 3.4), Drag = 5,
		SpreadAngle = Vector2.new(180, 180), Lifetime = NumberRange.new(0.25, 0.7), Size = seq(0, size * 0.12, 0.3, size * 0.34, 1, size * 0.2), Transparency = seq(0, 0, 0.6, 0.3, 1, 1),
		Rotation = NumberRange.new(0, 360), LightEmission = 0.7, LightInfluence = 0, Brightness = 1.4, Color = ColorSequence.new(rgb(255, 222, 160), rgb(214, 70, 22)),
	})
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = rgb(255, 138, 56), 60, 0, quality >= 1, p
	return setmetatable({ p = p, fire = fire, light = light, last = nil, much = quality }, Blast)
end

function Blast:Pose(sim: number, speed: number, frames: Frames)
	local last = self.last or sim
	self.last = sim
	if sim < 0 then
		self.p.CFrame = frames.Wreck
	end
	self.fire.TimeScale = speed
	if last < 0 and sim >= 0 then
		self.fire:Emit(math.floor(70 * self.much))
	end
	self.light.Brightness = if sim < 0 then 0 else 9 * math.clamp(sim / 0.02, 0, 1) * math.exp(-sim / 0.5)
end

function Blast:Destroy()
	self.p:Destroy()
end

-- The studio's own explosion (WickedVFX): the same clock, 0 = the blast.
local Signature = {}
Signature.__index = Signature

function Signature.new(setup: Setup): any
	local ours = ReplicatedStorage:FindFirstChild("Nafis")
	local code = ours and ours:FindFirstChild("WickedVFX")
	if not code or not code:IsA("ModuleScript") then
		return nil
	end
	local ok, boom = pcall(function()
		local VFX = require(code) :: any
		return VFX.Explosion({ at = setup.wreck(0).Position, floor = setup.floor, size = setup.size, seed = 7, speed = setup.speed, paint = setup.paint, wreck = setup.wreck })
	end)
	if not ok then
		warn("[Loading] explosion: " .. tostring(boom))
		return nil
	end
	return setmetatable({ boom = boom }, Signature)
end

function Signature:Pose(sim: number)
	self.boom:Pose(sim)
end

function Signature:Destroy()
	self.boom:Destroy()
end

local STAND_IN: { [string]: any } = { Spray = Spray, TyreSmoke = TyreSmoke, Exhaust = Exhaust, Blast = Blast }

function M.new(name: string, parent: Instance, setup: Setup, quality: number): any
	local ours = ReplicatedStorage:FindFirstChild("Nafis")
	local system = ours and ours:FindFirstChild("WickedVFX")
	local stage = system and system:FindFirstChild("Stage")
	local real = stage and stage:FindFirstChild(name)
	if real and real:IsA("ModuleScript") then
		local ok, made = pcall(function()
			return (require(real) :: any).new(parent, setup, quality)
		end)
		if ok and made then
			return made
		end
		warn(`[Loading] effect {name}: {made}`)
	end
	local signature = if name == "Blast" then Signature.new(setup) else nil
	if signature then
		return signature
	end
	local own = STAND_IN[name]
	return own and own.new(parent, setup, quality)
end

return M
