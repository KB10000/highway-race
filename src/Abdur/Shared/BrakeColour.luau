-- The colour of a car's tail and brake lights. Stock is red and free; other colours are bought in the
-- tuning shop (Tuning.Cosmetics "BrakeLights"). The server writes CosBrakeLights on the car, the shop's
-- live preview writes PreviewBrakeLights on this client only. Every script that lights the rear asks here.
local BrakeColour = {}

BrakeColour.Stock = Color3.fromRGB(255, 28, 20)

local LENSES = { "TailLens", "HatchLens" }

-- nil = stock: the caller keeps its own red.
function BrakeColour.Of(car: Instance): Color3?
	local colour = car:GetAttribute("PreviewBrakeLights") or car:GetAttribute("CosBrakeLights")
	return if typeof(colour) == "Color3" then colour else nil
end

-- While you look at a colour in the shop the brakes stay lit.
function BrakeColour.Previewing(car: Instance): boolean
	return car:GetAttribute("PreviewBrakeLights") ~= nil
end

function BrakeColour.Changed(car: Instance, act: () -> ()): { RBXScriptConnection }
	return {
		car:GetAttributeChangedSignal("CosBrakeLights"):Connect(act),
		car:GetAttributeChangedSignal("PreviewBrakeLights"):Connect(act),
	}
end

-- Red glass over a blue lamp would look purple, so the glass follows the colour.
function BrakeColour.TintLens(car: Instance)
	local own = BrakeColour.Of(car)
	for _, name in LENSES do
		local lens = car:FindFirstChild(name)
		if lens and lens:IsA("BasePart") and (own or lens:GetAttribute("LensStock")) then
			local stock = lens:GetAttribute("LensStock") or lens.Color
			lens:SetAttribute("LensStock", stock)
			if stock.R > stock.G * 2 then -- clear glass stays clear
				lens.Color = if own then own:Lerp(Color3.new(), 0.6) else stock
			end
		end
	end
end

return BrakeColour
