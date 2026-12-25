--!strict
-- A replay's car is the player's own, but not tagged a player car on the server, so Abdur's paint and
-- nitro shops (Server/PaintShop, NitroShop) never dress it. Their remote tells every player what they
-- have on: this puts the same on the car, on this client only. The finishes are PaintShop's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OwnLook = {}

local FINISHES: { [string]: { material: Enum.Material, reflectance: number } } = {
	Gloss = { material = Enum.Material.SmoothPlastic, reflectance = 0.1 },
	Matte = { material = Enum.Material.SmoothPlastic, reflectance = 0 },
	Metallic = { material = Enum.Material.SmoothPlastic, reflectance = 0.28 },
	Pearl = { material = Enum.Material.Glass, reflectance = 0.22 },
	Candy = { material = Enum.Material.SmoothPlastic, reflectance = 0.2 },
	Chrome = { material = Enum.Material.SmoothPlastic, reflectance = 0.65 },
}
local PAINTED = { Body = true, Roof = true, Mirrors = true }

function OwnLook.Wear(car: Model)
	local abdur = ReplicatedStorage:FindFirstChild("Abdur")
	local remotes = abdur and abdur:FindFirstChild("Remotes")
	local remote = remotes and remotes:FindFirstChild("Abdur_PaintShop")
	local settings = abdur and abdur:FindFirstChild("Config")
	if not remote or not remote:IsA("RemoteFunction") or not settings then
		return
	end
	local id = car:GetAttribute("VehicleId")
	local state = remote:InvokeServer("Get")
	local wears = if typeof(state) == "table" and typeof(state.equipped) == "table" then state.equipped[id] else nil
	if wears then
		for _, paint in (require :: any)(settings).Paints do
			if paint.Id == wears then
				local finish = FINISHES[paint.Finish] or FINISHES.Gloss
				for _, part in car:GetDescendants() do
					if part:IsA("BasePart") and PAINTED[part.Name] then
						part.Color = Color3.fromRGB(paint.Color[1], paint.Color[2], paint.Color[3])
						part.Material, part.Reflectance = finish.material, finish.reflectance
					end
				end
				car:SetAttribute("AbdurPaint", paint.Id) -- (the animated ones: Abdur/Client/PaintFX)
				break
			end
		end
	end
	local nitro = remote:InvokeServer("NitroGet")
	if typeof(nitro) == "table" and typeof(nitro.equipped) == "string" then
		car:SetAttribute("AbdurBoostColor", nitro.equipped)
	end
end

return OwnLook
