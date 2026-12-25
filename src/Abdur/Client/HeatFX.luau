--!strict
-- Heat you can see on a car (Abdur 2026-12-25), drawn on this client only:
--   * brake discs glow after a hard stop and cool down again. The glow is the car's own disc parts
--     changing colour behind the wheels, so nothing is added that could stick out,
--   * hot air wavers behind the exhausts of a car that has been driven hard, clearest when it is slow.
-- Client/DriveFX owns the car list and calls Follow / Step / Drop; the speeds come from the car
-- itself, so there are no remotes. Cars without disc parts only get the hot air.
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local STOP = 190 -- studs/s: braking from this speed to a halt heats the discs fully
local BRAKE_MIN, BRAKE_MAX = 30, 420 -- studs/s lost per second: lifting off is less, a crash is more
local GLOW_FROM = 0.25 -- heat where the discs start to show it
local COOL, COOL_WIND = 0.13, 0.1 -- share lost per second standing, and extra at full speed
local WARM_TIME, COOL_TIME = 5, 14 -- seconds of hard driving until the exhaust is hot, and to cool
local AIR_RATE = 15
local AIR_NEAR = 110 -- studs from the camera

local DARK, RED, ORANGE = Color3.fromRGB(30, 8, 4), Color3.fromRGB(140, 40, 10), Color3.fromRGB(214, 104, 30)

type Disc = { part: BasePart, color: Color3, material: Enum.Material }
export type Heat = {
	model: Model,
	discs: { Disc },
	air: { ParticleEmitter },
	brake: number, -- 0..1
	exhaust: number, -- 0..1
	speed: number,
	shown: number, -- heat the discs were last painted for
	rate: number,
}

local HeatFX = {}

local function isDisc(part: Instance): boolean
	return part:IsA("BasePart") and (part.Name == "Brakes" or string.match(part.Name, "^Brake_[FR][LR]$") ~= nil)
end

local function hotAir(at: Attachment): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "HotAir"
	e.Texture = SMOKE
	e.Color = ColorSequence.new(Color3.fromRGB(255, 236, 214), Color3.fromRGB(214, 214, 224))
	e.LightInfluence = 0.8
	e.LightEmission = 0.15
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 2.1),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.9),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(2.5, 5)
	e.SpreadAngle = Vector2.new(14, 14)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-120, 120)
	e.Acceleration = Vector3.new(0, 5, 0)
	e.Drag = 1.5
	e.EmissionDirection = Enum.NormalId.Back
	e.Rate = 0
	e.Parent = at
	return e
end

function HeatFX.Follow(model: Model, body: BasePart): Heat
	local discs = {}
	for _, part in model:GetDescendants() do
		if isDisc(part) then
			local disc = part :: BasePart
			table.insert(discs, { part = disc, color = disc.Color, material = disc.Material })
		end
	end
	local pivot, size = model:GetBoundingBox()
	local centre = body.CFrame:PointToObjectSpace(pivot.Position)
	local air = {}
	for _, side in { -1, 1 } do
		local at = Instance.new("Attachment")
		at.Name = "HotExhaust"
		at.Position = Vector3.new(
			side * math.min(size.X, size.Z) * 0.27,
			centre.Y - size.Y * 0.3,
			centre.Z + math.max(size.X, size.Z) / 2 + 0.15
		)
		at.Parent = body
		table.insert(air, hotAir(at))
	end
	return {
		model = model,
		discs = discs,
		air = air,
		brake = 0,
		exhaust = 0,
		speed = body.AssemblyLinearVelocity.Magnitude,
		shown = 0,
		rate = 0,
	}
end

local function paint(heat: Heat, amount: number)
	if math.abs(amount - heat.shown) < 0.02 and (amount > 0 or heat.shown == 0) then
		return
	end
	heat.shown = amount
	local color = if amount < 0.5 then DARK:Lerp(RED, amount * 2) else RED:Lerp(ORANGE, amount * 2 - 1)
	for _, disc in heat.discs do
		if amount > 0 then
			disc.part.Material = Enum.Material.Neon
			disc.part.Color = color
		else
			disc.part.Material = disc.material
			disc.part.Color = disc.color
		end
	end
end

-- `mine`: the driver of this screen (their pedals are known). `share`: 0.5 on low graphics.
function HeatFX.Step(heat: Heat, body: BasePart, dt: number, mine: boolean, share: number, far: number)
	local speed = body.AssemblyLinearVelocity.Magnitude
	local before = heat.speed
	heat.speed = speed
	local lost = (before - speed) / math.max(dt, 1e-3)
	local model = heat.model
	if lost > BRAKE_MIN and lost < BRAKE_MAX and (not mine or model:GetAttribute("Braking") == true) then
		heat.brake = math.min(heat.brake + (before * before - speed * speed) / (STOP * STOP), 1)
	end
	heat.brake *= math.exp(-(COOL + COOL_WIND * math.min(speed / STOP, 1)) * dt)
	paint(heat, math.clamp((heat.brake - GLOW_FROM) / (1 - GLOW_FROM), 0, 1))

	local working = if mine then (tonumber(model:GetAttribute("Throttle")) or 0) > 0.6 else speed > 90
	heat.exhaust = math.clamp(heat.exhaust + (if working then dt / WARM_TIME else -dt / COOL_TIME), 0, 1)
	local slow = 1 - 0.75 * math.clamp((speed - 20) / 120, 0, 1)
	local rate = if far < AIR_NEAR and heat.exhaust > 0.3 then AIR_RATE * heat.exhaust * slow * share else 0
	if math.abs(rate - heat.rate) > 0.7 or (rate == 0 and heat.rate ~= 0) then
		heat.rate = rate
		for _, e in heat.air do
			e.Rate = rate
		end
	end
end

function HeatFX.Drop(heat: Heat)
	paint(heat, 0)
	for _, e in heat.air do
		local at = e.Parent
		if at then
			at:Destroy()
		end
	end
end

return HeatFX
