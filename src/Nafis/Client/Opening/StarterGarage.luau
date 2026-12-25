--!strict
-- The room the story really starts in: a dark garage, a door rolling up, tubes catching one after
-- another over the cars a new player can afford. Set dressing only; the real garage menu follows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local StarterGarage = {}

local CARS = { "ElantisN", "CivixR", "TLS", "MercC3" }
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig) :: any
local PAINTED = { Body = true, Roof = true, Mirrors = true } -- as CarBuilder paints them
StarterGarage.Count = #CARS
local GAP = 19
local SMALL = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled -- phones: no reflections, less clutter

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
	-- A polished floor. Roblox has no mirror for one, so the room really does continue below it: the
	-- cars and tubes stand upside down under a dark sheet of glass (a car is the same left and right,
	-- so rolling it over is its reflection).
	local slab = part(m, Vector3.new(wide, 0.2, deep), at * CFrame.new(0, -0.1, 0), Color3.fromRGB(40, 42, 48), if SMALL then Enum.Material.Concrete else Enum.Material.SmoothPlastic)
	if not SMALL then
		slab.Transparency = 0.26
		part(m, Vector3.new(wide, 1, deep), at * CFrame.new(0, -high - 3, 0), Color3.fromRGB(8, 8, 10), Enum.Material.SmoothPlastic)
		for _, side in { -1, 1 } do
			part(m, Vector3.new(1, high + 3, deep), at * CFrame.new(side * wide / 2, -(high + 3) / 2, 0), Color3.fromRGB(12, 12, 15), Enum.Material.SmoothPlastic)
			part(m, Vector3.new(wide, high + 3, 1), at * CFrame.new(0, -(high + 3) / 2, side * deep / 2), Color3.fromRGB(14, 14, 17), Enum.Material.SmoothPlastic)
		end
	end
	for i = 0, #CARS do -- bay lines
		part(m, Vector3.new(0.35, 0.04, 26), at * CFrame.new((i - #CARS / 2) * GAP, 0.03, -2), Color3.fromRGB(130, 110, 60), Enum.Material.SmoothPlastic)
	end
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
	-- The rest of a place where people work: roof steel, a lift, shelves, a hoist, a sign.
	local steel = Color3.fromRGB(44, 46, 52)
	for i = 0, 5 do
		part(m, Vector3.new(0.9, 1.4, deep), at * CFrame.new(-wide / 2 + (i + 0.5) * wide / 6, high - 1.2, 0), steel, Enum.Material.Metal)
	end
	part(m, Vector3.new(wide, 0.7, 0.7), at * CFrame.new(0, high - 2.4, -14), Color3.fromRGB(110, 52, 34), Enum.Material.Metal)
	for _, side in { -1, 1 } do
		local x = side * (wide / 2 - 7)
		for _, z in { -11, 0 } do -- a two-post lift on each side
			part(m, Vector3.new(1.4, 13, 1.8), at * CFrame.new(x, 6.5, z), Color3.fromRGB(26, 44, 72), Enum.Material.Metal)
			part(m, Vector3.new(1, 0.6, 5), at * CFrame.new(x - side * 2, 2.6, z), Color3.fromRGB(120, 100, 40), Enum.Material.Metal)
		end
		part(m, Vector3.new(1.4, 1, 12.6), at * CFrame.new(x, 13.2, -5.5), Color3.fromRGB(26, 44, 72), Enum.Material.Metal)
		for k = 0, 2 do -- shelving by the door, boxes on it
			local y = 2.4 + k * 3.4
			part(m, Vector3.new(3, 0.25, 11), at * CFrame.new(side * (wide / 2 - 2.4), y, 15), steel, Enum.Material.Metal)
			for j = 0, if SMALL then 0 else 2 do
				part(m, Vector3.new(2.2, 1.3 + ((j + k) % 3) * 0.4, 2.4), at * CFrame.new(side * (wide / 2 - 2.4), y + 0.9, 11.6 + j * 3.3), if (j + k) % 3 == 0 then Color3.fromRGB(150, 116, 74) elseif (j + k) % 3 == 1 then Color3.fromRGB(66, 70, 78) else Color3.fromRGB(140, 36, 30), Enum.Material.SmoothPlastic)
			end
		end
	end
	if not SMALL then
		local hoist = at * CFrame.new(-wide / 2 + 17, 0, -21) -- an engine crane
		part(m, Vector3.new(0.8, 9, 0.8), hoist * CFrame.new(0, 4.5, 0), Color3.fromRGB(116, 58, 26), Enum.Material.Metal)
		part(m, Vector3.new(0.7, 0.7, 8), hoist * CFrame.new(0, 9, 3), Color3.fromRGB(116, 58, 26), Enum.Material.Metal)
		part(m, Vector3.new(0.12, 3.4, 0.12), hoist * CFrame.new(0, 7.1, 6.6), steel, Enum.Material.Metal)
		part(m, Vector3.new(2.6, 2.4, 3.2), hoist * CFrame.new(0, 4.4, 6.6), Color3.fromRGB(92, 94, 102), Enum.Material.DiamondPlate)
		for i = 1, 9 do -- spanners on the wall
			part(m, Vector3.new(0.3, 1.2 + i * 0.12, 0.1), at * CFrame.new(-24 + i * 1.1, 8.9, -deep / 2 + 0.75), Color3.fromRGB(168, 170, 178), Enum.Material.Metal)
		end
	end
	local board = part(m, Vector3.new(24, 2.2, 0.3), at * CFrame.new(0, 8.8, -deep / 2 + 0.9), Color3.fromRGB(12, 12, 14), Enum.Material.SmoothPlastic)
	local face = Instance.new("SurfaceGui")
	face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	face.Face, face.LightInfluence, face.Brightness, face.PixelsPerStud, face.Enabled, face.Parent = Enum.NormalId.Back, 0, 1.6, 40, false, board
	local sign = Instance.new("TextLabel")
	sign.Size, sign.BackgroundTransparency, sign.TextScaled, sign.Text = UDim2.fromScale(1, 1), 1, true, "UNTITLED HIGHWAY"
	sign.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
	sign.TextColor3, sign.Parent = Color3.fromRGB(255, 108, 56), face
	local air = part(m, Vector3.new(wide - 8, 12, 30), at * CFrame.new(0, 9, 0), Color3.new(), Enum.Material.SmoothPlastic)
	air.Transparency = 1
	local dust = Instance.new("ParticleEmitter") -- hangs in the light
	dust.Texture, dust.Rate, dust.Lifetime, dust.Speed = "rbxasset://textures/particles/sparkles_main.dds", if SMALL then 8 else 26, NumberRange.new(5, 9), NumberRange.new(0.1, 0.5)
	dust.Size, dust.LightEmission, dust.LightInfluence = NumberSequence.new(0.07), 0.4, 0.6
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
	dust.SpreadAngle, dust.Color, dust.Parent = Vector2.new(180, 180), ColorSequence.new(Color3.fromRGB(255, 232, 200)), air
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
		-- White paint under the same light was only a white shape: a pale car gets half of it.
		local hue = CarConfig.Paints[CarConfig.StarterPaint[id]] :: Color3?
		local _, deepness, bright = (hue or Color3.new(0.5, 0.5, 0.5)):ToHSV()
		local soft = if deepness < 0.2 and bright > 0.75 then 0.42 else 1
		local skin = folder and folder:FindFirstChild(id)
		if skin and skin:IsA("Model") then
			local car = skin:Clone()
			for _, d in car:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
					if PAINTED[d.Name] then
						-- Pure colours burn out under the garage tubes: a strong one stands there a shade
						-- deeper, so it looks like the same paint as in the menu.
						local paint = CarConfig.Paints[CarConfig.StarterPaint[id]]
						local _, strong = paint:ToHSV()
						d.Color = if soft < 1 then paint:Lerp(Color3.fromRGB(60, 64, 74), 0.46) elseif strong > 0.6 then paint:Lerp(Color3.fromRGB(34, 26, 28), 0.34) else paint
						d.Reflectance = 0.1 -- wax
					end
				elseif d:IsA("Light") then
					d.Enabled = false
				end
			end
			local box, size = car:GetBoundingBox()
			local floor = at * CFrame.new(x, 0, -2) * CFrame.Angles(0, math.rad(180 + 24), 0)
			car:PivotTo(floor * (box * CFrame.new(0, -size.Y / 2, 0)):Inverse() * car:GetPivot())
			car.Parent = m
			if not SMALL then -- and the same car again, in the floor
				local under = car:Clone()
				for _, d in under:GetDescendants() do
					if d:IsA("BasePart") then
						d.CastShadow = false
					elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Sound") then
						d:Destroy()
					end
				end
				local pose = car:GetPivot()
				under:PivotTo(floor * CFrame.Angles(0, 0, math.pi) * (floor:Inverse() * pose))
				under.Name, under.Parent = "Reflection", m
			end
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
		light.Face, light.Range, light.Angle, light.Brightness, light.Shadows, light.Enabled = Enum.NormalId.Bottom, 46, 110, 3 * soft, true, false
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
		key.Face, key.Range, key.Angle, key.Brightness, key.Shadows, key.Enabled = Enum.NormalId.Front, 44, 46, 2 * soft, false, false
		key.Color, key.Parent = Color3.fromRGB(214, 226, 255), stand
		local twin: Part? = nil
		local shaft: Beam? = nil
		if not SMALL then
			twin = part(m, tube.Size, at * CFrame.new(x, 2.2 - high, 1), tube.Color, Enum.Material.SmoothPlastic)
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			b.Position, a.Parent, b.Parent = Vector3.new(0, -high + 3.4, 0), tube, tube
			local haze = Instance.new("Beam") -- the light you can see hanging under the tube
			haze.Attachment0, haze.Attachment1, haze.Width0, haze.Width1, haze.FaceCamera, haze.LightEmission, haze.Enabled = a, b, 11, 19, true, 1, false
			haze.Color, haze.Transparency, haze.Parent = ColorSequence.new(Color3.fromRGB(255, 236, 208)), NumberSequence.new(0.93, 1), tube
			shaft = haze
		end
		rows[i] = { tube = tube, twin = twin, shaft = shaft, light = light, x = x, strip = strip, glow = glow, key = key, lamps = lamps, soft = soft }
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
				if row.twin then
					row.twin.Material, row.twin.Color = row.tube.Material, row.tube.Color
				end
				if row.shaft then
					row.shaft.Enabled = on
				end
				face.Enabled = face.Enabled or on and i == #rows
			end
		end,
		X = function(_: any, i: number): number
			return rows[i].x
		end,
		-- The one being looked at stands in full light, the others wait.
		Focus = function(_: any, i: number)
			for k, row in rows do
				row.light.Brightness = (if k == i then 2.3 else 0.7) * row.soft
				row.key.Brightness = (if k == i then 0.9 else 0.1) * row.soft
				row.glow.Brightness = (if k == i then 1 else 0.3) * row.soft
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
