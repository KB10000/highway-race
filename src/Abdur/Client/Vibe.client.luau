--!strict
-- Colour vibe (play-test 2026-12-18: "improve the game's atmosphere and colour vibe").
-- A second, local-only colour grade stacked on Nafis's day/night "Grade": it never touches
-- his Lighting values, it only adds a little punch on this player's screen:
--   * day: cleaner, a touch more colour,
--   * golden hour: warmer and richer,
--   * dusk: lifted shadows, so streets stay readable while the city lights come on,
--   * night: soft violet sky glow; lower colour push, so towers stay glass instead of pure blue.
-- It follows Lighting.ClockTime with smooth blends, and turns off on the low graphics
-- budget (Shared/Quality) like the other screen effects.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))

type Look = { t: number, saturation: number, contrast: number, brightness: number, tint: Color3 }

-- Keyframes by clock hour (wrapping at 24); values are added on top of the place's grade.
local LOOKS: { Look } = {
	{ t = 0, saturation = 0.05, contrast = 0.01, brightness = 0.025, tint = Color3.fromRGB(246, 236, 252) },
	{ t = 5.5, saturation = 0.08, contrast = 0.01, brightness = 0.025, tint = Color3.fromRGB(252, 238, 248) },
	{ t = 7.5, saturation = 0.14, contrast = 0.04, brightness = 0, tint = Color3.fromRGB(255, 246, 238) },
	{ t = 12, saturation = 0.12, contrast = 0.04, brightness = 0, tint = Color3.fromRGB(255, 253, 248) },
	{ t = 16.5, saturation = 0.16, contrast = 0.02, brightness = 0.01, tint = Color3.fromRGB(255, 241, 225) },
	{ t = 18.6, saturation = 0.12, contrast = -0.05, brightness = 0.06, tint = Color3.fromRGB(255, 232, 226) },
	{ t = 20.5, saturation = 0.05, contrast = 0.01, brightness = 0.025, tint = Color3.fromRGB(246, 236, 252) },
}

local function lookAt(clock: number): Look
	local count = #LOOKS
	for i = 1, count do
		local a = LOOKS[i]
		local b = LOOKS[i % count + 1]
		local bt = if i == count then b.t + 24 else b.t
		local c = if clock < a.t then clock + 24 else clock
		if c >= a.t and c <= bt then
			local f = (c - a.t) / math.max(bt - a.t, 0.001)
			f = f * f * (3 - 2 * f) -- smoothstep
			return {
				t = clock,
				saturation = a.saturation + (b.saturation - a.saturation) * f,
				contrast = a.contrast + (b.contrast - a.contrast) * f,
				brightness = a.brightness + (b.brightness - a.brightness) * f,
				tint = a.tint:Lerp(b.tint, f),
			}
		end
	end
	return LOOKS[1]
end

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "AbdurVibe"
grade.Parent = Lighting

local STEP = TweenInfo.new(1, Enum.EasingStyle.Linear)
local function apply(instant: boolean)
	local look = lookAt(Lighting.ClockTime)
	local goal = {
		Saturation = look.saturation,
		Contrast = look.contrast,
		Brightness = look.brightness,
		TintColor = look.tint,
	}
	if instant then
		for key, value in goal do
			(grade :: any)[key] = value
		end
	else
		TweenService:Create(grade, STEP, goal):Play()
	end
end

Quality.Start()
local function budget()
	grade.Enabled = Quality.Get().effects
end
budget()
Quality.Changed:Connect(budget)

apply(true)
task.spawn(function()
	while grade.Parent do
		task.wait(1)
		apply(false)
	end
end)
