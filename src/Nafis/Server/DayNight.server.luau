-- Day / night cycle. Lighting.ClockTime runs a full day in DAY_SECONDS, and the sky,
-- ambient light, atmosphere haze and colour grade are blended between keyframes so dawn,
-- noon, golden hour and night each look right. Lighting replicates, so clients (street
-- lamps, windows, headlights: Client/NightLights) and the police helicopter read
-- Lighting.ClockTime / the "IsNight" attribute on Lighting.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local DAY_SECONDS = 20 * 60 -- one full day
local START_CLOCK = 16.5 -- servers start in the late afternoon
local NIGHT_START, NIGHT_END = 18.4, 6.3

type Key = {
	t: number, -- clock hour
	brightness: number,
	exposure: number,
	ambient: Color3,
	outdoor: Color3,
	shiftTop: Color3,
	haze: number,
	density: number,
	atmoColor: Color3,
	atmoDecay: Color3,
	tint: Color3,
}

local C = Color3.fromRGB
-- Keyframes over a day (wrapping at 24).
local KEYS: { Key } = {
	-- Night (2026-11-10, after a play-test found the highway almost black): moonlit
	-- blue-grey ambient and a warm-purple city glow in the haze, so the road, walls and
	-- skyline stay readable at speed while lamps and headlights still stand out.
	{
		t = 0,
		brightness = 1.4,
		exposure = 0.35,
		ambient = C(80, 84, 112),
		outdoor = C(102, 108, 146),
		shiftTop = C(110, 125, 170),
		haze = 1.3,
		density = 0.3,
		atmoColor = C(78, 72, 96),
		atmoDecay = C(46, 44, 70),
		tint = C(220, 225, 255),
	},
	{
		t = 5.5,
		brightness = 1.3,
		exposure = 0.2,
		ambient = C(88, 87, 110),
		outdoor = C(108, 106, 140),
		shiftTop = C(120, 110, 160),
		haze = 1.8,
		density = 0.34,
		atmoColor = C(90, 80, 110),
		atmoDecay = C(60, 50, 80),
		tint = C(230, 220, 245),
	},
	{
		t = 7,
		brightness = 2.2,
		exposure = 0.1,
		ambient = C(100, 85, 85),
		outdoor = C(160, 130, 120),
		shiftTop = C(255, 180, 130),
		haze = 1.4,
		density = 0.3,
		atmoColor = C(240, 180, 150),
		atmoDecay = C(130, 90, 110),
		tint = C(255, 240, 230),
	},
	{
		t = 12,
		brightness = 3.2,
		exposure = 0.1,
		ambient = C(110, 110, 115),
		outdoor = C(150, 150, 155),
		shiftTop = C(255, 245, 230),
		haze = 0.6,
		density = 0.24,
		atmoColor = C(200, 215, 235),
		atmoDecay = C(110, 130, 160),
		tint = C(255, 252, 248),
	},
	{
		t = 17,
		brightness = 3,
		exposure = 0.2,
		ambient = C(95, 85, 90),
		outdoor = C(150, 130, 130),
		shiftTop = C(255, 190, 140),
		haze = 1.2,
		density = 0.27,
		atmoColor = C(230, 170, 140),
		atmoDecay = C(120, 80, 110),
		tint = C(255, 244, 235),
	},
	{
		t = 19,
		brightness = 1.2,
		exposure = 0,
		ambient = C(70, 55, 75),
		outdoor = C(100, 75, 100),
		shiftTop = C(200, 110, 120),
		haze = 1.6,
		density = 0.32,
		atmoColor = C(150, 90, 110),
		atmoDecay = C(70, 40, 70),
		tint = C(245, 225, 240),
	},
	{
		t = 20.5,
		brightness = 1.4,
		exposure = 0.35,
		ambient = C(80, 84, 112),
		outdoor = C(102, 108, 146),
		shiftTop = C(110, 125, 170),
		haze = 1.3,
		density = 0.3,
		atmoColor = C(78, 72, 96),
		atmoDecay = C(46, 44, 70),
		tint = C(220, 225, 255),
	},
}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function sample(clock: number): Key
	for i = 1, #KEYS do
		local a = KEYS[i]
		local b = KEYS[i + 1] or KEYS[1]
		local bt = if i == #KEYS then b.t + 24 else b.t
		local c = if clock < a.t and i == #KEYS then clock + 24 else clock
		if c >= a.t and c <= bt then
			local f = (c - a.t) / (bt - a.t)
			f = f * f * (3 - 2 * f)
			return {
				t = clock,
				brightness = lerp(a.brightness, b.brightness, f),
				exposure = lerp(a.exposure, b.exposure, f),
				ambient = a.ambient:Lerp(b.ambient, f),
				outdoor = a.outdoor:Lerp(b.outdoor, f),
				shiftTop = a.shiftTop:Lerp(b.shiftTop, f),
				haze = lerp(a.haze, b.haze, f),
				density = lerp(a.density, b.density, f),
				atmoColor = a.atmoColor:Lerp(b.atmoColor, f),
				atmoDecay = a.atmoDecay:Lerp(b.atmoDecay, f),
				tint = a.tint:Lerp(b.tint, f),
			}
		end
	end
	return KEYS[1]
end

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
local bloom = Lighting:FindFirstChildOfClass("BloomEffect")

-- Night-city grade (2026-11-19): after dark, stronger bloom on neon / lamps / headlights and
-- a punchier, more saturated grade; by day the SetupLighting values.
local DAY_BLOOM = { intensity = 0.9, size = 28, threshold = 1.6, contrast = 0.12, saturation = 0.08 }
-- Toned down 2026-11-24 (Nafis + Abdur: "too bright ... tweaking out"): 1.5 / 40 / 1.05 blew
-- neon signs, headlights and bus windows out to white and smeared them together.
local NIGHT_BLOOM = { intensity = 0.75, size = 24, threshold = 1.75, contrast = 0.16, saturation = 0.15 }

local function nightness(clock: number): number
	if clock >= 20 or clock < 5 then
		return 1
	elseif clock >= 18 then
		return (clock - 18) / 2
	elseif clock < 7 then
		return 1 - (clock - 5) / 2
	end
	return 0
end

-- Weather: dry spells with passing showers. Lighting attribute "Rain" (0..1) eases
-- in and out over RAIN_RAMP seconds; Client/Weather draws the rain and wet roads.
-- Set the Lighting attribute "WeatherForce" (0..1) to pin it while testing.
local DRY_MIN, DRY_MAX = 6 * 60, 12 * 60
local WET_MIN, WET_MAX = 2.5 * 60, 5 * 60
local RAIN_RAMP = 25
local weatherRandom = Random.new()
local raining = false
local nextWeather = os.clock() + weatherRandom:NextNumber(DRY_MIN / 2, DRY_MAX / 2)
local rain = 0

local function updateWeather(dt: number)
	local now = os.clock()
	if now >= nextWeather then
		raining = not raining
		nextWeather = now
			+ if raining then weatherRandom:NextNumber(WET_MIN, WET_MAX) else weatherRandom:NextNumber(DRY_MIN, DRY_MAX)
	end
	local forced = Lighting:GetAttribute("WeatherForce")
	local target = if typeof(forced) == "number" then math.clamp(forced, 0, 1) elseif raining then 1 else 0
	rain += math.clamp(target - rain, -dt / RAIN_RAMP, dt / RAIN_RAMP)
	local rounded = math.floor(rain * 100 + 0.5) / 100
	if Lighting:GetAttribute("Rain") ~= rounded then
		Lighting:SetAttribute("Rain", rounded)
	end
end

-- Overcast: dimmer, hazier, greyer, cooler.
local function applyRain(key: Key, night: boolean): Key
	if rain <= 0 then
		return key
	end
	local grey = if night then C(58, 62, 74) else C(150, 156, 166)
	return {
		t = key.t,
		brightness = key.brightness * (1 - 0.45 * rain),
		exposure = key.exposure,
		ambient = key.ambient:Lerp(C(100, 104, 112), 0.4 * rain),
		outdoor = key.outdoor:Lerp(C(120, 124, 134), 0.5 * rain),
		shiftTop = key.shiftTop:Lerp(C(160, 165, 175), 0.7 * rain),
		haze = key.haze + 1.6 * rain,
		density = key.density + 0.1 * rain,
		atmoColor = key.atmoColor:Lerp(grey, 0.6 * rain),
		atmoDecay = key.atmoDecay:Lerp(grey, 0.5 * rain),
		tint = key.tint:Lerp(C(215, 222, 235), 0.6 * rain),
	}
end

-- Morning fog: about half the in-game days a fog bank rolls in from 05:00, thickest
-- around 06:30, burnt off by 09:00. Lighting attribute "Fog" (0..1) mirrors it; set
-- "FogForce" (0..1) to pin it while testing.
local FOG_CHANCE = 0.5
local foggyToday = weatherRandom:NextNumber() < FOG_CHANCE
local lastClock = START_CLOCK

local function fogAmount(clock: number): number
	local forced = Lighting:GetAttribute("FogForce")
	if typeof(forced) == "number" then
		return math.clamp(forced, 0, 1)
	end
	if not foggyToday or clock < 5 or clock >= 9 then
		return 0
	end
	return if clock < 6.5 then (clock - 5) / 1.5 else 1 - (clock - 6.5) / 2.5
end

local function applyFog(key: Key, fog: number): Key
	if fog <= 0 then
		return key
	end
	local mist = C(196, 202, 210)
	return {
		t = key.t,
		brightness = key.brightness * (1 - 0.2 * fog),
		exposure = key.exposure,
		ambient = key.ambient:Lerp(mist, 0.25 * fog),
		outdoor = key.outdoor:Lerp(mist, 0.3 * fog),
		shiftTop = key.shiftTop,
		haze = key.haze + 2.5 * fog,
		density = key.density + 0.22 * fog,
		atmoColor = key.atmoColor:Lerp(mist, 0.8 * fog),
		atmoDecay = key.atmoDecay:Lerp(mist, 0.7 * fog),
		tint = key.tint,
	}
end

Lighting.ClockTime = START_CLOCK
local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	Lighting.ClockTime = (Lighting.ClockTime + dt * 24 / DAY_SECONDS) % 24
	accumulator += dt
	if accumulator < 0.5 then
		return
	end
	updateWeather(accumulator)
	accumulator = 0
	local clockNow = Lighting.ClockTime
	if lastClock < 4 and clockNow >= 4 then
		foggyToday = weatherRandom:NextNumber() < FOG_CHANCE -- a new day
	end
	lastClock = clockNow
	local fog = fogAmount(clockNow)
	local fogRounded = math.floor(fog * 100 + 0.5) / 100
	if Lighting:GetAttribute("Fog") ~= fogRounded then
		Lighting:SetAttribute("Fog", fogRounded)
	end
	local key = applyFog(applyRain(sample(clockNow), clockNow >= NIGHT_START or clockNow < NIGHT_END), fog)
	Lighting.Brightness = key.brightness
	Lighting.ExposureCompensation = key.exposure
	Lighting.Ambient = key.ambient
	Lighting.OutdoorAmbient = key.outdoor
	Lighting.ColorShift_Top = key.shiftTop
	if atmosphere then
		atmosphere.Haze = key.haze
		atmosphere.Density = key.density
		atmosphere.Color = key.atmoColor
		atmosphere.Decay = key.atmoDecay
	end
	if grade then
		grade.TintColor = key.tint
		local n = nightness(clockNow)
		grade.Contrast = lerp(DAY_BLOOM.contrast, NIGHT_BLOOM.contrast, n)
		grade.Saturation = lerp(DAY_BLOOM.saturation, NIGHT_BLOOM.saturation, n)
		if bloom then
			bloom.Intensity = lerp(DAY_BLOOM.intensity, NIGHT_BLOOM.intensity, n)
			bloom.Size = lerp(DAY_BLOOM.size, NIGHT_BLOOM.size, n)
			bloom.Threshold = lerp(DAY_BLOOM.threshold, NIGHT_BLOOM.threshold, n)
		end
	end
	local clock = Lighting.ClockTime
	local night = clock >= NIGHT_START or clock < NIGHT_END
	if Lighting:GetAttribute("IsNight") ~= night then
		Lighting:SetAttribute("IsNight", night)
	end
end)
