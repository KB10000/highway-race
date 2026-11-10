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
		ambient = C(92, 96, 122),
		outdoor = C(118, 124, 158),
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
		ambient = C(92, 96, 122),
		outdoor = C(118, 124, 158),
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

Lighting.ClockTime = START_CLOCK
local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	Lighting.ClockTime = (Lighting.ClockTime + dt * 24 / DAY_SECONDS) % 24
	accumulator += dt
	if accumulator < 0.5 then
		return
	end
	accumulator = 0
	local key = sample(Lighting.ClockTime)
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
	end
	local clock = Lighting.ClockTime
	local night = clock >= NIGHT_START or clock < NIGHT_END
	if Lighting:GetAttribute("IsNight") ~= night then
		Lighting:SetAttribute("IsNight", night)
	end
end)
