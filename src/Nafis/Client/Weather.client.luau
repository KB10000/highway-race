--!strict
-- Rain (Server/DayNight sets the Lighting attribute "Rain", 0..1):
--   * streaks fall from a local emitter that follows the camera, a little ahead of it
--     so driving fast doesn't outrun the shower,
--   * roads (tagged "Road") get a wet sheen.
-- The sky, haze and grade darkening is done on the server with the day/night blend.
-- Local only.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local EMITTER_SIZE = 170 -- studs square
local EMITTER_HEIGHT = 45 -- above the camera
local LEAD = 0.45 -- seconds of camera motion to lead the emitter by
local MAX_RATE = 2600
local WET_REFLECTANCE = 0.14
local WET_STEP = 0.1 -- re-wet the roads when rain moves this much

local emitterPart = Instance.new("Part")
emitterPart.Name = "RainEmitter"
emitterPart.Anchored = true
emitterPart.CanCollide = false
emitterPart.CanQuery = false
emitterPart.CanTouch = false
emitterPart.CastShadow = false
emitterPart.Transparency = 1
emitterPart.Size = Vector3.new(EMITTER_SIZE, 1, EMITTER_SIZE)
emitterPart.Parent = workspace

local rainDrops = Instance.new("ParticleEmitter")
rainDrops.Name = "Rain"
rainDrops.EmissionDirection = Enum.NormalId.Bottom
rainDrops.Shape = Enum.ParticleEmitterShape.Box
rainDrops.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
rainDrops.Orientation = Enum.ParticleOrientation.VelocityParallel
rainDrops.Rate = 0
rainDrops.Lifetime = NumberRange.new(0.6, 0.8)
rainDrops.Speed = NumberRange.new(105, 125)
rainDrops.SpreadAngle = Vector2.new(3, 3)
rainDrops.Size = NumberSequence.new(0.09)
rainDrops.Squash = NumberSequence.new(-2.6) -- thin vertical streaks
rainDrops.Color = ColorSequence.new(Color3.fromRGB(200, 210, 225))
rainDrops.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.55),
	NumberSequenceKeypoint.new(0.8, 0.6),
	NumberSequenceKeypoint.new(1, 1),
})
rainDrops.LightInfluence = 0.6
rainDrops.Parent = emitterPart

local roads: { [BasePart]: number } = {} -- original Reflectance
local appliedWet = 0

local function setWet(amount: number)
	appliedWet = amount
	for part, original in roads do
		if part.Parent then
			part.Reflectance = original + (WET_REFLECTANCE * amount)
		else
			roads[part] = nil
		end
	end
end

local function addRoad(instance: Instance)
	if instance:IsA("BasePart") and roads[instance] == nil then
		roads[instance] = instance.Reflectance
		if appliedWet > 0 then
			instance.Reflectance = instance.Reflectance + WET_REFLECTANCE * appliedWet
		end
	end
end
for _, part in CollectionService:GetTagged("Road") do
	addRoad(part)
end
CollectionService:GetInstanceAddedSignal("Road"):Connect(addRoad)

local function rainAmount(): number
	local value = Lighting:GetAttribute("Rain")
	return if typeof(value) == "number" then math.clamp(value, 0, 1) else 0
end

local function onRainChanged()
	local rain = rainAmount()
	rainDrops.Rate = MAX_RATE * rain
	if math.abs(rain - appliedWet) >= WET_STEP or (rain == 0 and appliedWet ~= 0) then
		setWet(rain)
	end
end
Lighting:GetAttributeChangedSignal("Rain"):Connect(onRainChanged)
onRainChanged()

local lastCam: Vector3? = nil
RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if not camera or rainDrops.Rate <= 0 then
		lastCam = nil
		return
	end
	local position = camera.CFrame.Position
	local velocity = if lastCam and dt > 0 then (position - lastCam) / dt else Vector3.zero
	lastCam = position
	local lead = Vector3.new(velocity.X, 0, velocity.Z) * LEAD
	emitterPart.CFrame = CFrame.new(position + lead + Vector3.new(0, EMITTER_HEIGHT, 0))
end)
