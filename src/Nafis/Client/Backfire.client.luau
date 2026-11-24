--!strict
-- Exhaust backfire: when you snap off the throttle at speed, a V10 / V12 car spits a few
-- quick flame pops from its exhaust (more often with tuned pops). Other cars get no
-- exhaust flames, only the nitro jet. Visual only, local car only. Reads the client attributes CarController
-- ("Throttle") and CarSounds ("EngineName") set.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarSounds = require(script.Parent:WaitForChild("CarSounds"))
local Units = Contract.Units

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
	ColorSequenceKeypoint.new(0, Color3.fromRGB(235, 245, 255)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(110, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 80, 255)),
})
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
		return NITRO_COLOR, Color3.fromRGB(140, 180, 255)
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

type Rig = { car: Model, tips: { Attachment }, emitters: { ParticleEmitter }, lights: { PointLight } }

local rig: Rig? = nil
local lastThrottle = 0
local lastBurst = 0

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
	local engine = CarConfig.GetVehicle(car:GetAttribute("VehicleId")).Engine
	return engine == "V10" or engine == "V12"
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
	local built: Rig = { car = car, tips = {}, emitters = {}, lights = {} }
	for _, x in xs do
		local tip = Instance.new("Attachment")
		tip.Name = "ExhaustTip"
		tip.Position = Vector3.new(x, y, rear)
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
	return built
end

local function destroyRig()
	if rig then
		for _, tip in rig.tips do
			tip:Destroy()
		end
		rig = nil
	end
end

local function pop(current: Rig, strength: number)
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
			emitter.Rate = if nitro then 90 else 0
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
		if flamesAllowed(car) and math.random() < flameChance(car) then
			burst(current)
		end
	end
	lastThrottle = throttle
end)
