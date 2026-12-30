--!strict
-- Rigid seated pilots ride with the existing dome. All pieces are cosmetic.
local ServerStorage = game:GetService("ServerStorage")
local Crew = {}

function Crew.Seat(ufo: Model)
	local kits = ServerStorage:FindFirstChild("HighwayCrew")
	local dome = ufo:FindFirstChild("Dome", true)
	if not kits or not dome or not dome:IsA("BasePart") then
		return
	end
	local factor = math.min(dome.Size.X / 13.8, dome.Size.Y / 5.25)
	local deck = Instance.new("Folder")
	deck.Name = "FlightDeck"
	local function mount(p: BasePart, at: CFrame)
		p.Anchored, p.Massless = false, true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.CFrame = dome.CFrame * at
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = dome, p, at
		weld.Parent = p
		p.Parent = deck
	end
	for i, name in { "Captain", "Navigator" } do
		local kit = kits:FindFirstChild(name)
		if not kit then
			deck:Destroy()
			return
		end
		local side = if i == 1 then 1 else -1
		local root = CFrame.new(Vector3.new(side * 1.78, -2.14, -0.97) * factor)
			* CFrame.Angles(0, math.rad(side * 9), 0)
		for _, piece in kit:GetChildren() do
			local seat = piece:GetAttribute("Seat")
			if piece:IsA("MeshPart") and typeof(seat) == "CFrame" then
				local p = piece:Clone()
				p.Name = name .. piece.Name
				p.Size *= factor
				mount(p, root * CFrame.new(seat.Position * factor) * seat.Rotation)
			end
		end
		local rail = Instance.new("Part")
		rail.Name = name .. "Console"
		rail.Size = Vector3.new(2.95, 0.36, 0.78) * factor
		rail.Color = Color3.fromRGB(29, 29, 52)
		rail.Material = Enum.Material.Metal
		mount(rail, root * CFrame.new(Vector3.new(0, 0.69, -1.58) * factor))
		local strip = Instance.new("Part")
		strip.Name = name .. "Controls"
		strip.Size = Vector3.new(2.45, 0.07, 0.12) * factor
		strip.Color = if i == 1 then Color3.fromRGB(255, 47, 61) else Color3.fromRGB(243, 50, 187)
		strip.Material = Enum.Material.Neon
		mount(strip, root * CFrame.new(Vector3.new(0, 0.88, -1.9) * factor))
	end
	dome.Transparency = math.max(0.66, dome.Transparency)
	deck.Parent = ufo
end
return Crew