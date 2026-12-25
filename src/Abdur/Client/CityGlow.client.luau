--!strict
-- City lights (Abdur 2026-12-24: "when it's night time there is city lightning"). Lights the V3
-- buildings of Workspace.Nafis.City.Buildings on this player's screen, following ClockTime:
--   * windows ("CityWindows") come on building by building through dusk, warm in homes and cooler in
--     offices; some homes go dark after 1 am. The mesh's vertex colours make every pane different,
--   * shop windows ("Shopfront") are calm by day and warm at night, and the nearest few spill light
--     on the sidewalk; the nearest big screens tint the street,
--   * about a third of the art deco towers get a lit crown,
--   * small wall detail (Trim, Details, Mullions) is only drawn near the camera, day and night.
-- Only a colour or material change per building, made once when its state flips, so it is cheap.
-- The few real lights follow the Shared/Quality budget and are off on low graphics.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))
Quality.Start()

local rgb = Color3.fromRGB
-- Mid tones on purpose: Neon this bright still glows, anything lighter blows out to white.
-- (A fifth darker since 2026-12-25: the big panes by the street still read as white slabs.)
local HOME = { rgb(128, 103, 71), rgb(126, 108, 82), rgb(128, 97, 61), rgb(126, 113, 93) }
local OFFICE = { rgb(92, 105, 128), rgb(130, 105, 72), rgb(80, 98, 125), rgb(123, 110, 89) }
local CROWN = { rgb(176, 104, 36), rgb(40, 132, 136), rgb(148, 48, 112), rgb(170, 122, 58), rgb(66, 90, 170) }
local SCREEN = { rgb(255, 90, 170), rgb(90, 190, 255), rgb(255, 170, 80) }
local SHOP_DAY, SHOP_NIGHT = rgb(112, 98, 78), rgb(125, 103, 71)
local SHOP_LIGHT = rgb(255, 196, 120)
local SHOP_REACH, SCREEN_REACH = 140, 220
local DETAIL = { Trim = true, Details = true, Mullions = true }
local DETAIL_REACH, DETAIL_REACH_LOW = 420, 240

type Glow = {
	day: Color3,
	material: Enum.Material,
	night: Color3,
	on: number, -- hours after noon
	off: number,
	lit: boolean,
}
local glows: { [BasePart]: Glow } = {}
local spills: { [BasePart]: { color: Color3, reach: number, range: number, power: number } } = {}
local lights: { [BasePart]: SurfaceLight } = {}
local details: { [BasePart]: boolean } = {} -- true while hidden

-- 0..1, the same for every player and every visit
local function roll(p: Vector3, salt: number): number
	return (math.abs(math.floor(p.X * 7.13 + p.Z * 3.71 + salt * 37)) % 101) / 101
end
local function pick(list: { Color3 }, r: number): Color3
	return list[math.floor(r * #list) + 1]
end

local function hoursAfterNoon(): number
	return (Lighting.ClockTime - 12) % 24
end

local function apply(part: BasePart, glow: Glow, lit: boolean)
	glow.lit = lit
	part.Material = if lit then Enum.Material.Neon else glow.material
	part.Color = if lit then glow.night else glow.day
end

local function wanted(glow: Glow, hour: number): boolean
	return hour >= glow.on and hour < glow.off
end

local function add(part: Instance)
	if not part:IsA("BasePart") or glows[part] then
		return
	end
	if DETAIL[part.Name] then
		details[part] = part.LocalTransparencyModifier > 0.5
		return
	end
	local model = part.Parent
	if not model then
		return
	end
	local p = part.Position
	local a, b = roll(p, 1), roll(p, 2)
	local glow: Glow? = nil
	if part.Name == "CityWindows" then
		local office = model.Name == "GlassTower" or model.Name == "BillboardTower"
		glow = {
			day = part.Color,
			material = part.Material,
			night = pick(if office then OFFICE else HOME, b),
			on = 5.2 + a * 1.5,
			off = if not office and b < 0.3 then 13 + a else 18.1 + a * 0.6,
			lit = false,
		}
	elseif part.Name == "Shopfront" then
		glow = { day = SHOP_DAY, material = Enum.Material.Neon, night = SHOP_NIGHT, on = 5, off = 18.6, lit = false }
		spills[part] = { color = SHOP_LIGHT, reach = SHOP_REACH, range = 22, power = 1.1 }
	elseif part.Name == "Crown" and a < 0.34 then
		glow = {
			day = part.Color,
			material = part.Material,
			night = pick(CROWN, b),
			on = 5.8 + b * 0.5,
			off = 17.5,
			lit = false,
		}
	elseif part.Name == "ScreenFront" then
		spills[part] = { color = pick(SCREEN, b), reach = SCREEN_REACH, range = 60, power = 3 }
	end
	if glow then
		glows[part] = glow
		apply(part, glow, wanted(glow, hoursAfterNoon()))
	end
end

local function remove(part: Instance)
	if part:IsA("BasePart") then
		local glow = glows[part]
		if glow and glow.lit then
			apply(part, glow, false) -- so a part that streams back in starts from its day look
		end
		glows[part] = nil
		spills[part] = nil
		details[part] = nil
		lights[part] = nil -- goes with its part
	end
end

local function updateDetails()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local at = camera.CFrame.Position
	local reach = if Quality.Get().low then DETAIL_REACH_LOW else DETAIL_REACH
	for part, hidden in details do
		local far = (part.Position - at).Magnitude > reach
		if far ~= hidden then
			details[part] = far
			part.LocalTransparencyModifier = if far then 1 else 0
		end
	end
end

-- The nearest shop fronts and screens cast light; everything else only looks lit.
local near: { { part: BasePart, d: number } } = {}
local function updateSpills(night: boolean)
	local budget = Quality.Get()
	local camera = workspace.CurrentCamera
	table.clear(near)
	if night and camera and budget.effects then
		local at = camera.CFrame.Position
		for part, spill in spills do
			local d = (part.Position - at).Magnitude
			if d < spill.reach then
				table.insert(near, { part = part, d = d })
			end
		end
		table.sort(near, function(x, y)
			return x.d < y.d
		end)
	end
	local keep: { [BasePart]: boolean } = {}
	for i = 1, math.min(budget.signs, 6, #near) do
		local part = near[i].part
		keep[part] = true
		if not lights[part] then
			local spill = spills[part]
			local light = Instance.new("SurfaceLight")
			light.Name = "CitySpill"
			light.Face = Enum.NormalId.Front
			light.Angle = 130
			light.Range = spill.range
			light.Brightness = spill.power
			light.Color = spill.color
			light.Shadows = false
			light.Parent = part
			lights[part] = light
		end
	end
	for part, light in lights do
		if not keep[part] then
			light:Destroy()
			lights[part] = nil
		end
	end
end

local nafis = workspace:WaitForChild("Nafis")
local buildings = nafis:WaitForChild("City"):WaitForChild("Buildings")
buildings.DescendantAdded:Connect(add)
buildings.DescendantRemoving:Connect(remove)
for i, d in buildings:GetDescendants() do
	add(d)
	if i % 500 == 0 then
		task.wait()
	end
end

while true do
	local hour = hoursAfterNoon()
	for part, glow in glows do
		local lit = wanted(glow, hour)
		if lit ~= glow.lit then
			apply(part, glow, lit)
		end
	end
	updateDetails()
	updateSpills(hour > 5.4 and hour < 18.4)
	task.wait(0.75)
end
