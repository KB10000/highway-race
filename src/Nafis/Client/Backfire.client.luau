--!strict
-- Exhaust flames.
--   Stock: when you snap off the throttle at speed, a V10, V12 or W16 car spits a few quick flame
--     pops (more often with tuned pops). Your own car only. Smaller engines have no flames until the
--     tuning shop gives them some (CarConfig.FactoryFire).
--   Flame kit (tuning shop, any car; attributes FlameColor / FlameLength / FlameSize /
--     FlameTrigger from Shared/Tuning.ApplyToCar): flames fire with that car's pops and bangs
--     (CarSounds -> Shared/NoiseEvents), standing still in neutral too, and every player sees
--     them on every car. Length = short spit to a long flame dragged out behind the car.
-- Visual only. Reads the client attributes CarController ("Throttle") and CarSounds ("EngineName") set.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarSounds = require(script.Parent:WaitForChild("CarSounds"))
local NoiseEvents = require(ReplicatedStorage.Shared.NoiseEvents)
local Tuning = require(ReplicatedStorage.Nafis.Tuning)
local Units = Contract.Units
local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))
local RigExhaust = require(script.Parent:WaitForChild("Rig"):WaitForChild("RigExhaust")) :: any

local player = Players.LocalPlayer

local MIN_SPEED = Units.MphToStudsPerSecond(45)
local LIFT_FROM = 0.7 -- throttle was at least this...
local LIFT_TO = 0.1 -- ...and dropped to at most this
local COOLDOWN = 1.2 -- seconds between bursts
local TIP_HEIGHT = 0.9 -- studs above the road
local FIRE_TEXTURE = "rbxasset://textures/particles/fire_main.dds"
local FLAME_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 170, 255)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 190, 80)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 20)),
})
local NITRO_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 200, 255)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(40, 120, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 80, 255)),
})
-- Nitro is a jet that stays ON the pipe (locked to it: at 160 mph loose particles were left behind on
-- the road and nobody saw any flame). Everything else puffs and is left behind.
local LOOSE = { speed = NumberRange.new(8, 16), life = NumberRange.new(0.06, 0.14), size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.4, 0.9), NumberSequenceKeypoint.new(1, 0.2),
}) }
local JET = { speed = NumberRange.new(30, 44), life = NumberRange.new(0.07, 0.13), size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.75, 0.1), NumberSequenceKeypoint.new(0.3, 1.05, 0.15), NumberSequenceKeypoint.new(1, 0.15),
}) }
local lastNitro = false

-- The nitro jet takes the colours of the car's nitro variant (Abdur's Config.BoostColors,
-- car attribute AbdurBoostColor; the NITRO screen's preview overrides it locally).
local AbdurConfig = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config"))
local variants: { [string]: any } = {}
for _, variant in AbdurConfig.BoostColors do
	variants[variant.Id] = variant
end
local function nitroColors(car: Model): (ColorSequence, Color3)
	local variant = variants[car:GetAttribute("AbdurBoostPreview") :: any]
		or variants[car:GetAttribute("AbdurBoostColor") :: any]
	if not variant or variant.Id == "Stock" then
		return NITRO_COLOR, Color3.fromRGB(60, 140, 255)
	end
	local core = Color3.fromRGB(variant.Core[1], variant.Core[2], variant.Core[3])
	local edge = Color3.fromRGB(variant.Edge[1], variant.Edge[2], variant.Edge[3])
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, core),
		ColorSequenceKeypoint.new(0.4, edge),
		ColorSequenceKeypoint.new(1, edge:Lerp(Color3.new(), 0.3)),
	}),
		edge
end
local lastVariant: any = nil

type Rig = { pipes: any?, car: Model, tips: { Attachment }, emitters: { ParticleEmitter }, lights: { PointLight } }

local rig: Rig? = nil
local lastThrottle = 0
local lastBurst = 0
local lastShift: any = nil
local lastCrack = 0

local function ownCar(): Model?
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if
			car:IsA("Model")
			and car:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId
			and car.PrimaryPart
		then
			return car
		end
	end
	return nil
end

-- Exhaust flames only on V10 and V12 cars (Nafis 2026-11-12). Everyone keeps the nitro jet.
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local function flamesAllowed(car: Model): boolean
	return CarConfig.FactoryFire(car:GetAttribute("VehicleId"))
end

-- Chance of a flame burst on lift-off: the car's factory crackle, raised by the tuned pops.
local function flameChance(car: Model): number
	local entry = CarConfig.StockSounds[car:GetAttribute("VehicleId") :: any]
	local stock = if entry then entry.StockPops else 0
	local tuned = math.clamp(tonumber(car:GetAttribute("SndPops")) or 0, 0, 1)
	return math.clamp(math.max(stock, 0.25) + 0.75 * tuned, 0, 1)
end

local function isBigEngine(car: Model): boolean
	local name = car:GetAttribute("EngineName")
	return typeof(name) == "string" and (string.find(name, "V8", 1, true) ~= nil or name == "V10" or name == "V12")
end

local function buildRig(car: Model): Rig
	local body = car.PrimaryPart :: BasePart
	local extents = car:GetExtentsSize()
	local rear = extents.Z / 2 - 0.1
	local y = TIP_HEIGHT - body.Size.Y / 2 - 0.05
	local xs = if isBigEngine(car) then { -1.6, 1.6 } else { 1.4 }
	-- Detailed cars name their pipes (rig.Exhaust) and have their own flames (Rig/RigExhaust).
	local detail = Rigs.Get(car)
	local anchor = detail and detail.Exhaust and car:FindFirstChild(detail.Anchor.Part)
	local spots: { Vector3 } = {}
	for _, x in xs do
		table.insert(spots, Vector3.new(x, y, rear))
	end
	if detail and anchor and anchor:IsA("BasePart") then
		spots = {}
		for _, at in detail.Exhaust.Tips do
			table.insert(spots, body.CFrame:PointToObjectSpace(anchor.CFrame:PointToWorldSpace(at - detail.Anchor.At)))
		end
	end
	local built: Rig = { car = car, tips = {}, emitters = {}, lights = {} }
	for _, spot in spots do
		local tip = Instance.new("Attachment")
		tip.Name = "ExhaustTip"
		tip.Position = spot
		tip.Parent = body

		local flame = Instance.new("ParticleEmitter")
		flame.Texture = FIRE_TEXTURE
		flame.EmissionDirection = Enum.NormalId.Back
		flame.Rate = 0
		flame.Lifetime = NumberRange.new(0.06, 0.14)
		flame.Speed = NumberRange.new(8, 16)
		flame.SpreadAngle = Vector2.new(12, 12)
		flame.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(0.4, 0.9),
			NumberSequenceKeypoint.new(1, 0.2),
		})
		flame.Color = FLAME_COLOR
		flame.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		flame.LightEmission = 1
		flame.LightInfluence = 0
		flame.Parent = tip

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 150, 60)
		light.Range = 9
		light.Brightness = 3
		light.Shadows = false
		light.Enabled = false
		light.Parent = tip

		table.insert(built.tips, tip)
		table.insert(built.emitters, flame)
		table.insert(built.lights, light)
	end
	if detail then
		built.pipes = RigExhaust.new(car, detail)
	end
	return built
end

local function destroyRig()
	if rig then
		for _, tip in rig.tips do
			tip:Destroy()
		end
		if rig.pipes then
			RigExhaust.Destroy(rig.pipes)
		end
		rig = nil
	end
end

local function pop(current: Rig, strength: number)
	if current.pipes then
		RigExhaust.Fire(current.pipes, strength)
		return
	end
	for i, emitter in current.emitters do
		if emitter.Parent then
			emitter:Emit(math.floor(4 + 6 * strength))
			current.lights[i].Enabled = true
		end
	end
	task.delay(0.06, function()
		for _, light in current.lights do
			light.Enabled = false
		end
	end)
end

local function burst(current: Rig)
	local random = Random.new()
	local pops = random:NextInteger(2, if isBigEngine(current.car) then 5 else 3)
	task.spawn(function()
		for i = 1, pops do
			if rig ~= current then
				return
			end
			pop(current, if i == 1 then 1 else random:NextNumber(0.3, 0.8))
			if i == 1 and current.tips[1] then
				CarSounds.FlameShot(current.tips[1]) -- the bang only plays with a flame
			end
			task.wait(random:NextNumber(0.07, 0.2))
		end
	end)
end

game:GetService("RunService").Heartbeat:Connect(function()
	local car = ownCar()
	if not car then
		destroyRig()
		return
	end
	if not rig or rig.car ~= car or not rig.tips[1].Parent then
		destroyRig()
		-- Wait for CarSounds to name the engine so the tip count is right.
		if car:GetAttribute("EngineName") == nil then
			return
		end
		rig = buildRig(car)
		lastNitro = false
		lastThrottle = 0
	end
	local current = rig :: Rig
	-- Nitro: a steady jet from every tip while it burns, in the nitro variant's colours.
	local nitro = car:GetAttribute("NitroActive") == true
	local variant = car:GetAttribute("AbdurBoostPreview") or car:GetAttribute("AbdurBoostColor")
	if nitro ~= lastNitro or (nitro and variant ~= lastVariant) then
		lastNitro = nitro
		lastVariant = variant
		local jet, glow = nitroColors(car)
		for i, emitter in current.emitters do
			local shape = if nitro then JET else LOOSE
			emitter.LockedToPart, emitter.Speed, emitter.Lifetime, emitter.Size = nitro, shape.speed, shape.life, shape.size
			emitter.SpreadAngle = if nitro then Vector2.new(4, 4) else Vector2.new(12, 12)
			emitter.Brightness = if nitro then 1.4 else 1
			emitter.Rate = if nitro then 130 else 0
			emitter.Color = if nitro then jet else FLAME_COLOR
			current.lights[i].Enabled = nitro
			current.lights[i].Color = if nitro then glow else Color3.fromRGB(255, 150, 60)
		end
	end
	local throttle = car:GetAttribute("Throttle")
	if typeof(throttle) ~= "number" then
		return
	end
	local now = os.clock()
	if
		lastThrottle >= LIFT_FROM
		and throttle <= LIFT_TO
		and now - lastBurst > COOLDOWN
		and not car:GetAttribute(Contract.Attributes.Wrecked)
		and (car.PrimaryPart :: BasePart).AssemblyLinearVelocity.Magnitude >= MIN_SPEED
	then
		lastBurst = now
		if car:GetAttribute("FlameColor") == nil and flamesAllowed(car) and math.random() < flameChance(car) then
			burst(current) -- a flame kit fires from NoiseEvents instead
		end
	end
	lastThrottle = throttle
	-- Detailed big engines crack on a hard upshift: the ignition cut lights what is left in the pipes.
	local shifted = car:GetAttribute("ShiftedAt")
	if current.pipes and shifted ~= lastShift then
		if lastShift ~= nil and flamesAllowed(car) and throttle > 0.6 and (tonumber(car:GetAttribute("RpmFraction")) or 0) > 0.6 and now - lastCrack > 0.5 then
			lastCrack = now
			RigExhaust.Fire(current.pipes, 0.7)
			CarSounds.FlameShot(current.tips[1])
		end
	end
	lastShift = shifted
end)

-- Flame kits: rigs for other players' cars too (built on their first flame).
local others: { [Model]: Rig } = {}
local kitColors: { [string]: Color3 } = {}
for _, c in Tuning.FlameColors do
	kitColors[c.Id] = Color3.fromRGB(c.Rgb[1], c.Rgb[2], c.Rgb[3])
end

local function rigFor(car: Model): Rig?
	if rig and rig.car == car then
		return rig
	end
	local existing = others[car]
	if existing and existing.tips[1] and existing.tips[1].Parent then
		return existing
	end
	if not car.PrimaryPart then
		return nil
	end
	local built = buildRig(car)
	others[car] = built
	car.Destroying:Once(function()
		others[car] = nil
	end)
	return built
end

-- One kit flame: length stretches the flame out behind the car (long life, fast, low drag),
-- size fattens it, the colour runs white-hot core -> kit colour -> dark tip.
local function kitFlame(current: Rig, car: Model, strength: number)
	local length = math.clamp(tonumber(car:GetAttribute("FlameLength")) or 0.4, 0, 1)
	local size = math.clamp(tonumber(car:GetAttribute("FlameSize")) or 0.5, 0, 1)
	local color = kitColors[car:GetAttribute("FlameColor") :: any] or kitColors.Classic
	local nitro = car:GetAttribute("NitroActive") == true
	if current.pipes then
		RigExhaust.Fire(current.pipes, strength, if car:GetAttribute("FlameColor") ~= nil then color else nil, size - 0.5, length - 0.4)
		return
	end
	local s = 0.5 + 1.6 * size
	for i, emitter in current.emitters do
		if emitter.Parent then
			emitter.Lifetime = NumberRange.new(0.06 + 0.45 * length, 0.12 + 0.75 * length)
			emitter.Speed = NumberRange.new(10 + 30 * length, 18 + 50 * length)
			emitter.SpreadAngle = Vector2.new(12 - 8 * length, 12 - 8 * length)
			emitter.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.5 * s),
				NumberSequenceKeypoint.new(0.35, 1.0 * s),
				NumberSequenceKeypoint.new(1, 0.25 * s),
			})
			if not nitro then
				emitter.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1):Lerp(color, 0.35)),
					ColorSequenceKeypoint.new(0.3, color),
					ColorSequenceKeypoint.new(1, color:Lerp(Color3.new(), 0.55)),
				})
			end
			emitter:Emit(math.floor((5 + 9 * strength) * (1 + 1.5 * length)))
			local light = current.lights[i]
			light.Color = color
			light.Range = 9 + 10 * size
			light.Enabled = true
		end
	end
	task.delay(0.08 + 0.15 * length, function()
		if car:GetAttribute("NitroActive") ~= true then
			for _, light in current.lights do
				light.Enabled = false
			end
		end
	end)
end

NoiseEvents.Connect(function(noise)
	local car = noise.car
	if not car or not car.Parent or car:GetAttribute(Contract.Attributes.Wrecked) then
		return
	end
	local kind = noise.kind
	local trigger = car:GetAttribute("FlameTrigger")
	local fire
	if car:GetAttribute("FlameColor") ~= nil then
		fire = if trigger == "Bangs"
			then kind == "bang"
			elseif trigger == "Wild" then kind == "pop" or kind == "bang" or kind == "limiter"
			else kind == "pop" or kind == "bang"
	else
		-- No kit: factory V10 / V12 fire with the big bangs only.
		fire = kind == "bang" and flamesAllowed(car) and math.random() < 0.6
	end
	if not fire then
		return
	end
	local current = rigFor(car)
	if current then
		kitFlame(current, car, math.clamp(noise.loudness, 0.2, 1))
	end
end)
