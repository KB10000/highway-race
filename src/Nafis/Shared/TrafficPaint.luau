-- Colours for the kit traffic vehicles (CarConfig.Traffic.Types with NeedsSkin): their
-- FBX parts arrive grey, so paint them by part name at spawn. Body / Roof / Mirrors and
-- the lights are already handled by CarBuilder.

local TrafficPaint = {}

local DARK = Color3.fromRGB(38, 38, 42)
local TYRE = Color3.fromRGB(22, 22, 24)
local CHROME = Color3.fromRGB(196, 198, 204)

-- name -> colour (nil colour = the vehicle's paint), material
local BY_NAME: { [string]: { color: Color3?, material: Enum.Material? } } = {
	Cab = { color = nil },
	Detail = { color = DARK },
	Trim = { color = CHROME, material = Enum.Material.Metal },
	Wheels = { color = TYRE },
	Rims = { color = CHROME, material = Enum.Material.Metal },
	Glow = { color = Color3.fromRGB(255, 196, 90), material = Enum.Material.Neon },
	StopArm = { color = Color3.fromRGB(200, 20, 20) },
}

function TrafficPaint.PaintKit(model: Model, paint: Color3)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local style = BY_NAME[part.Name]
			if style then
				part.Color = style.color or paint
				if style.material then
					part.Material = style.material
				end
			end
		end
	end
end

return TrafficPaint
