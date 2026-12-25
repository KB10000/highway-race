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
local SoundService = game:GetService("SoundService")

local MenuShowroom = require(script.Parent:WaitForChild("MenuShowroom"))

local EMITTER_SIZE = 100 -- studs square (wider spreads the same drops too thin to see)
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
rainDrops.Size = NumberSequence.new(0.55)
rainDrops.Squash = NumberSequence.new(-3) -- thin vertical streaks
rainDrops.Brightness = 1.6
rainDrops.Color = ColorSequence.new(Color3.fromRGB(200, 210, 225))
rainDrops.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.4),
	NumberSequenceKeypoint.new(0.8, 0.5),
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

-- Roads soak up as fast as the rain comes but dry slowly afterwards (DRY_SECONDS from
-- soaked to dry), so the sheen lingers after a shower passes.
local DRY_SECONDS = 90
local wetness = 0

-- Night city look (2026-11-19): roads keep a faint damp sheen after dark, rain or not.
local NIGHT_DAMP = 0.45

local function updateWet()
	local sheen = math.max(wetness, if Lighting:GetAttribute("IsNight") == true then NIGHT_DAMP else 0)
	if math.abs(sheen - appliedWet) >= WET_STEP or (sheen == 0 and appliedWet ~= 0) then
		setWet(sheen)
	end
end
Lighting:GetAttributeChangedSignal("IsNight"):Connect(updateWet)

local function onRainChanged()
	local rain = rainAmount()
	rainDrops.Rate = MAX_RATE * rain
	wetness = math.max(wetness, rain)
	updateWet()
end
Lighting:GetAttributeChangedSignal("Rain"):Connect(onRainChanged)
onRainChanged()
task.spawn(function()
	while true do
		task.wait(1)
		local rain = rainAmount()
		if wetness > rain then
			wetness = math.max(rain, wetness - 1 / DRY_SECONDS)
			if wetness < 0.02 then
				wetness = rain
			end
			updateWet()
		end
	end
end)

-- Road spray: a mist kicked up behind cars on wet roads, near the camera only.
local SPRAY_RADIUS = 220
local SPRAY_FULL_SPEED = 90 -- studs/s for full spray
local SPRAY_MAX_RATE = 45
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local sprays: { [Model]: ParticleEmitter } = {}

local function makeSpray(car: Model): ParticleEmitter?
	local body = car.PrimaryPart
	if not body then
		return nil
	end
	local extents = car:GetExtentsSize()
	local attachment = Instance.new("Attachment")
	attachment.Name = "RoadSpray"
	attachment.Position = Vector3.new(0, 0.6 - body.Size.Y / 2, extents.Z / 2)
	attachment.Parent = body
	local spray = Instance.new("ParticleEmitter")
	spray.Texture = SMOKE_TEXTURE
	spray.EmissionDirection = Enum.NormalId.Back
	spray.Rate = 0
	spray.Lifetime = NumberRange.new(0.5, 0.9)
	spray.Speed = NumberRange.new(4, 9)
	spray.SpreadAngle = Vector2.new(25, 10)
	spray.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, extents.X * 0.3),
		NumberSequenceKeypoint.new(1, extents.X * 0.7),
	})
	spray.Color = ColorSequence.new(Color3.fromRGB(205, 210, 218))
	spray.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	spray.Drag = 3
	spray.LightInfluence = 0.8
	spray.Parent = attachment
	return spray
end

task.spawn(function()
	while true do
		task.wait(0.4)
		local rain = rainAmount()
		local camera = workspace.CurrentCamera
		local camPos = if camera then camera.CFrame.Position else Vector3.zero
		for car, spray in sprays do
			if not car.Parent or not spray.Parent then
				sprays[car] = nil
			end
		end
		if rain <= 0 then
			for _, spray in sprays do
				spray.Rate = 0
			end
			continue
		end
		for _, tag in { "TrafficCar", "PlayerCar", "PoliceCar" } do
			for _, car in CollectionService:GetTagged(tag) do
				local body = car:IsA("Model") and car.PrimaryPart
				if not body then
					continue
				end
				local near = (body.Position - camPos).Magnitude < SPRAY_RADIUS
				local spray = sprays[car]
				if near and not spray then
					spray = makeSpray(car)
					if spray then
						sprays[car] = spray
					end
				end
				if spray then
					local speed = body.AssemblyLinearVelocity.Magnitude
					spray.Rate = if near then SPRAY_MAX_RATE * rain * math.clamp(speed / SPRAY_FULL_SPEED, 0, 1) else 0
				end
			end
		end
	end
end)

-- Lightning: in a heavy shower, now and then the whole sky flickers white. A local
-- colour-correction effect, so it never fights the server's lighting blend.
-- Weather audio generated for this game (ElevenLabs, audio-raw/elevenlabs/drive);
-- empty = silent until uploaded.
local RAIN_SOUND = "rbxassetid://98286447290201"
local RAIN_VOLUME = 0.45
local THUNDER: { string } = { "rbxassetid://107677090835729", "rbxassetid://87190119155237" }

local function weatherSound(id: string, volume: number, looped: boolean): Sound
	-- Settings > Environment slider (weather and background), created here if the menu hasn't yet.
	local root = SoundService:FindFirstChild("HighwayAudio")
	if not root then
		root = Instance.new("SoundGroup")
		root.Name = "HighwayAudio"
		root.Parent = SoundService
	end
	local group = root:FindFirstChild("Environment")
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = "Environment"
		group.Parent = root
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.Looped = looped
	if group and group:IsA("SoundGroup") then
		sound.SoundGroup = group
	end
	sound.Parent = SoundService
	return sound
end

local LIGHTNING_MIN_RAIN = 0.85
local LIGHTNING_GAP_MIN, LIGHTNING_GAP_MAX = 18, 50
local flash = Instance.new("ColorCorrectionEffect")
flash.Name = "LightningFlash"
flash.Enabled = false
flash.Parent = Lighting

task.spawn(function()
	local random = Random.new()
	while true do
		task.wait(random:NextNumber(LIGHTNING_GAP_MIN, LIGHTNING_GAP_MAX))
		if rainAmount() < LIGHTNING_MIN_RAIN then
			continue
		end
		flash.Enabled = true
		for _ = 1, random:NextInteger(1, 3) do
			flash.Brightness = random:NextNumber(0.25, 0.45)
			flash.TintColor = Color3.fromRGB(225, 232, 255)
			task.wait(random:NextNumber(0.05, 0.1))
			flash.Brightness = 0.05
			task.wait(random:NextNumber(0.05, 0.15))
		end
		flash.Brightness = 0
		flash.TintColor = Color3.new(1, 1, 1)
		flash.Enabled = false
		-- Thunder follows the flash, later the further away the strike was.
		if #THUNDER > 0 then
			task.delay(random:NextNumber(0.6, 3), function()
				local sound = weatherSound(THUNDER[random:NextInteger(1, #THUNDER)], random:NextNumber(0.6, 1), false)
				sound.PlaybackSpeed = random:NextNumber(0.9, 1.05)
				sound.Ended:Once(function()
					sound:Destroy()
				end)
				sound:Play()
			end)
		end
	end
end)

-- Rain on the road and the car: a 2D loop that swells with the shower.
if RAIN_SOUND ~= "" then
	local rainLoop = weatherSound(RAIN_SOUND, 0, true)
	rainLoop:Play()
	RunService.Heartbeat:Connect(function(dt)
		local target = RAIN_VOLUME * rainAmount()
		rainLoop.Volume += (target - rainLoop.Volume) * math.clamp(dt * 1.5, 0, 1)
	end)
end

local lastCam: Vector3? = nil
RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if not camera or rainDrops.Rate <= 0 then
		lastCam = nil
		return
	end
	local position = camera.CFrame.Position
	-- The menu showroom (Client/MenuShowroom) is a room under open sky: no rain indoors.
	rainDrops.Enabled = not MenuShowroom.Contains(position)
	local velocity = if lastCam and dt > 0 then (position - lastCam) / dt else Vector3.zero
	lastCam = position
	local lead = Vector3.new(velocity.X, 0, velocity.Z) * LEAD
	emitterPart.CFrame = CFrame.new(position + lead + Vector3.new(0, EMITTER_HEIGHT, 0))
end)
