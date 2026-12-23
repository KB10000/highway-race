--!strict
-- The room the story really starts in: a dark garage, a door rolling up, tubes catching one after
-- another over the cars a new player can afford. Set dressing only; the real garage menu follows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StarterGarage = {}

local CARS = { "ElantisN", "CivixR", "TLS", "MercC3" }
local PAINT = { Color3.fromRGB(52, 104, 176), Color3.fromRGB(168, 34, 34), Color3.fromRGB(98, 104, 114), Color3.fromRGB(30, 32, 38) }
local PAINTED = { Body = true, Roof = true, Mirrors = true } -- as CarBuilder paints them
StarterGarage.Count = #CARS
local GAP = 19

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material, p.Parent = size, cf, color, material, parent
	return p
end

-- `at`: middle of the floor, cars face +Z. Returns { at, Light(i), Door(0..1), Destroy() }.
function StarterGarage.Build(at: CFrame): any
	local m = Instance.new("Model")
	m.Name = "StarterGarage"
	local wide, deep, high = GAP * #CARS + 26, 62, 21
	local concrete = Color3.fromRGB(58, 59, 64)
	part(m, Vector3.new(wide, 1, deep), at * CFrame.new(0, -0.5, 0), Color3.fromRGB(38, 39, 43), Enum.Material.Concrete).Reflectance = 0.12
	part(m, Vector3.new(wide, 1, deep), at * CFrame.new(0, high, 0), Color3.fromRGB(26, 27, 30), Enum.Material.Concrete)
	part(m, Vector3.new(wide, high, 1), at * CFrame.new(0, high / 2, -deep / 2), concrete, Enum.Material.Brick)
	for _, side in { -1, 1 } do
		part(m, Vector3.new(1, high, deep), at * CFrame.new(side * wide / 2, high / 2, 0), concrete, Enum.Material.Brick)
	end
	part(m, Vector3.new(wide, 1.2, 0.3), at * CFrame.new(0, 7, -deep / 2 + 0.7), Color3.fromRGB(120, 44, 24), Enum.Material.SmoothPlastic)
	-- Benches, tool chests and tyres along the back wall.
	for i = 0, 7 do
		local x = -wide / 2 + 9 + i * (wide - 18) / 7
		if i % 3 == 0 then
			part(m, Vector3.new(7, 5.4, 3), at * CFrame.new(x, 2.7, -deep / 2 + 2.6), Color3.fromRGB(150, 30, 28), Enum.Material.Metal)
			part(m, Vector3.new(6.4, 0.14, 0.1), at * CFrame.new(x, 3.6, -deep / 2 + 4.12), Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
		elseif i % 3 == 1 then
			for k = 0, 2 do
				local tyre = part(m, Vector3.new(1.2, 3.4, 3.4), at * CFrame.new(x, 0.6 + k * 1.2, -deep / 2 + 3) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(20, 20, 22), Enum.Material.Rubber)
				tyre.Shape = Enum.PartType.Cylinder
			end
		else
			part(m, Vector3.new(9, 0.6, 3.4), at * CFrame.new(x, 4.2, -deep / 2 + 2.6), Color3.fromRGB(96, 74, 52), Enum.Material.Wood)
		end
	end
	local door = part(m, Vector3.new(wide, high, 0.8), at * CFrame.new(0, high / 2, deep / 2), Color3.fromRGB(70, 72, 78), Enum.Material.CorrodedMetal)
	door.Material = Enum.Material.DiamondPlate
	local dawn = part(m, Vector3.new(wide * 2, high * 2, 1), at * CFrame.new(0, high / 2, deep / 2 + 30), Color3.fromRGB(86, 104, 150), Enum.Material.Neon)
	dawn.Transparency = 0.35

	local rows: { any } = {}
	local folder = ReplicatedStorage:FindFirstChild("Assets")
	folder = folder and folder:FindFirstChild("Nafis")
	folder = folder and folder:FindFirstChild("Vehicles")
	for i, id in CARS do
		local x = (i - (#CARS + 1) / 2) * GAP
		local lamps: { BasePart } = {}
		local skin = folder and folder:FindFirstChild(id)
		if skin and skin:IsA("Model") then
			local car = skin:Clone()
			for _, d in car:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
					if PAINTED[d.Name] then
						d.Color = PAINT[i]
					end
				elseif d:IsA("Light") then
					d.Enabled = false
				end
			end
			local box, size = car:GetBoundingBox()
			local floor = at * CFrame.new(x, 0, -2) * CFrame.Angles(0, math.rad(180 + 24), 0)
			car:PivotTo(floor * (box * CFrame.new(0, -size.Y / 2, 0)):Inverse() * car:GetPivot())
			car.Parent = m
			-- Its own headlights, for the moment somebody picks it.
			for _, sx in { -0.36, 0.36 } do
				local lamp = part(m, Vector3.new(0.2, 0.2, 0.2), floor * CFrame.new(size.X * sx, size.Y * 0.42, -size.Z / 2 - 0.3), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
				lamp.Transparency = 1
				local beam = Instance.new("SpotLight")
				beam.Face, beam.Range, beam.Angle, beam.Brightness, beam.Shadows, beam.Enabled, beam.Parent = Enum.NormalId.Front, 40, 60, 2.2, false, false, lamp
				table.insert(lamps, lamp)
			end
		end
		local tube = part(m, Vector3.new(12, 0.35, 0.7), at * CFrame.new(x, high - 2.2, 1), Color3.fromRGB(34, 36, 40), Enum.Material.SmoothPlastic)
		local light = Instance.new("SpotLight")
		light.Face, light.Range, light.Angle, light.Brightness, light.Shadows, light.Enabled = Enum.NormalId.Bottom, 46, 110, 3, true, false
		light.Color, light.Parent = Color3.fromRGB(255, 238, 214), tube
		-- A strip along the wall behind each car: its outline reads against the dark.
		local strip = part(m, Vector3.new(GAP - 5, 0.3, 0.3), at * CFrame.new(x, 11, -deep / 2 + 0.8), Color3.fromRGB(34, 36, 40), Enum.Material.SmoothPlastic)
		local glow = Instance.new("SurfaceLight")
		glow.Face, glow.Range, glow.Angle, glow.Brightness, glow.Shadows, glow.Enabled = Enum.NormalId.Back, 24, 140, 0.8, false, false
		glow.Color, glow.Parent = Color3.fromRGB(255, 176, 130), strip
		-- And a soft key from the camera's side, so the paint has a shape.
		local stand = part(m, Vector3.new(6, 0.2, 0.2), at * CFrame.lookAt(Vector3.new(x + 10, 12, 20), Vector3.new(x, 2, -2)), Color3.new(), Enum.Material.SmoothPlastic)
		stand.Transparency = 1
		local key = Instance.new("SpotLight")
		key.Face, key.Range, key.Angle, key.Brightness, key.Shadows, key.Enabled = Enum.NormalId.Front, 44, 46, 2, false, false
		key.Color, key.Parent = Color3.fromRGB(214, 226, 255), stand
		rows[i] = { tube = tube, light = light, x = x, strip = strip, glow = glow, key = key, lamps = lamps }
	end
	m.Parent = workspace
	return {
		at = at, model = m, spacing = GAP, wide = wide, deep = deep, ids = CARS,
		Light = function(_: any, i: number, on: boolean)
			local row = rows[i]
			if row then
				row.light.Enabled, row.glow.Enabled, row.key.Enabled = on, on, on
				row.strip.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				row.strip.Color = if on then Color3.fromRGB(255, 150, 96) else Color3.fromRGB(34, 36, 40)
				row.tube.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				row.tube.Color = if on then Color3.fromRGB(255, 244, 226) else Color3.fromRGB(34, 36, 40)
			end
		end,
		X = function(_: any, i: number): number
			return rows[i].x
		end,
		-- The one being looked at stands in full light, the others wait.
		Focus = function(_: any, i: number)
			for k, row in rows do
				row.light.Brightness = if k == i then 3.4 else 0.7
				row.key.Brightness = if k == i then 1.5 else 0.1
				row.glow.Brightness = if k == i then 1 else 0.3
			end
		end,
		Wake = function(_: any, i: number)
			for _, lamp in rows[i].lamps do
				local beam = lamp:FindFirstChildOfClass("SpotLight")
				if beam then
					beam.Enabled = true
				end
			end
		end,
		Door = function(_: any, open: number)
			door.CFrame = at * CFrame.new(0, high / 2 + high * open, deep / 2)
		end,
		Destroy = function()
			m:Destroy()
		end,
	}
end

return StarterGarage
