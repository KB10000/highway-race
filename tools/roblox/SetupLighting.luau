-- Edit-time lighting setup: late-afternoon sun with a pink horizon haze, so speed reads well,
-- distant traffic fades into the atmosphere, and lights / police light bars glow.
-- Run its contents in Studio's Edit DataModel (Studio MCP or command bar). Lighting
-- isn't synced by Rojo; this script is the source of truth for it.

local Lighting = game:GetService("Lighting")

local function ensure(className: string, name: string): Instance
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created
end

Lighting.ClockTime = 16.9 -- late afternoon: warm low sun, still bright enough to drive
Lighting.GeographicLatitude = 35
Lighting.Brightness = 3
Lighting.Ambient = Color3.fromRGB(95, 85, 90)
Lighting.OutdoorAmbient = Color3.fromRGB(150, 130, 130)
Lighting.ColorShift_Top = Color3.fromRGB(255, 190, 140)
Lighting.ColorShift_Bottom = Color3.fromRGB(40, 30, 50)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.8
Lighting.ExposureCompensation = 0.2
Lighting.GlobalShadows = true

local atmosphere = ensure("Atmosphere", "Atmosphere") :: Atmosphere
atmosphere.Density = 0.27
atmosphere.Offset = 0.1
atmosphere.Color = Color3.fromRGB(230, 170, 140)
atmosphere.Decay = Color3.fromRGB(120, 80, 110)
atmosphere.Glare = 0.5
atmosphere.Haze = 1.2

local bloom = ensure("BloomEffect", "Bloom") :: BloomEffect
bloom.Intensity = 0.9
bloom.Size = 28
bloom.Threshold = 1.6

local sunRays = ensure("SunRaysEffect", "SunRays") :: SunRaysEffect
sunRays.Intensity = 0.06
sunRays.Spread = 0.8

local grade = ensure("ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
grade.Brightness = 0.02
grade.Contrast = 0.12
grade.Saturation = 0.08
grade.TintColor = Color3.fromRGB(255, 244, 235)

-- The default depth of field blurs distant traffic you need to read; turn it off.
local depthOfField = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
if depthOfField then
	depthOfField.Enabled = false
end

for _, child in Lighting:GetChildren() do
	child:SetAttribute("Owner", "Nafis")
end

return "Lighting set: golden-hour sunset"
