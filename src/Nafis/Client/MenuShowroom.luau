--!strict
-- The main menu's showroom (Client/MainMenu, Client/MenuBackdrop "YOUR RIDE"): a glass penthouse
-- garage high above a night city. Your selected car sits on a turntable with your avatar beside it,
-- two more cars stand by the window, and outside (Client/MenuCity) there are lit towers, a highway
-- with moving traffic and now and then fireworks. (Until 2026-12-26 it was a closed grey studio
-- with the game's name on the wall; Abdur asked for something far more exciting.)
--
-- Built locally (nothing replicates) high above the map: every map raycast starts at y 2500,
-- so nothing on the map ever hits it and it never blocks a map shot. Built when the menu opens,
-- destroyed when it closes. The accent (neon ring, baseboard, logo) follows the menu's theme.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local MenuCity = require(script.Parent:WaitForChild("MenuCity"))

local MenuShowroom = {}

-- Floor top centre. The room is round, so the camera can orbit anywhere inside it.
MenuShowroom.Origin = CFrame.new(0, 3200, 0)
-- The avatar faces this way (where Client/MenuBackdrop's hero camera is).
MenuShowroom.ViewDirection = Vector3.new(-1, 0, 0)

local ROOM_RADIUS = 60
local ROOM_HEIGHT = 36
local WALL_PANELS = 36
local TABLE_RADIUS = 15
local TABLE_HEIGHT = 0.5
local RING_SEGMENTS = 72
local CAR_HEADING = math.rad(200) -- front three-quarters to the hero camera
-- Panels whose cosine is above this are glass (about 120 degrees either side of the view).
local GLASS_ENDS = -0.52
local HEX_SIDE = 5.2 -- one side of a ceiling light hexagon
local HEX_Y = ROOM_HEIGHT - 5
local HEX_REACH = 21 -- hexagons whose middle is within this of the room's middle

local FLOOR_COLOR = Color3.fromRGB(13, 13, 17)
local TABLE_COLOR = Color3.fromRGB(26, 26, 32)
local STRIP_COLOR = Color3.fromRGB(225, 235, 255)
local LAMP_COLOR = Color3.fromRGB(255, 244, 228)
local UNLIT = Color3.fromRGB(16, 16, 20) -- a light tube that is off

-- The glossy floor: Roblox can't mirror a car (and Reflectance shows the outdoor sky), so the floor is
-- dark glass over a second, upside-down copy of whatever stands on it.
local FLOOR_GLASS = 0.45
local TABLE_GLASS = 0.6

local folder: Folder? = nil
local connections: { RBXScriptConnection } = {}
local glossy = false

-- One thing that switches on during the opening: a light tube (colour) or a lamp (brightness).
type Switch = { at: number, item: Instance, goal: { [string]: any }, time: number }
local switches: { Switch } = {}

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	-- Walls and ceiling shade the room from the sun, so it's lit by its own lamps.
	p.CastShadow = props.Material ~= Enum.Material.Neon and (props.Transparency or 0) == 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

-- Turns a light tube off now and on again `at` seconds into the opening.
local function tube(p: Part, at: number)
	table.insert(switches, { at = at, item = p, goal = { Color = p.Color }, time = 0.35 })
	p.Color = UNLIT
end

local function dimmed(light: Light, at: number, seconds: number)
	table.insert(switches, { at = at, item = light, goal = { Brightness = light.Brightness }, time = seconds })
	light.Brightness = 0
end

-- The same tube seen in the floor.
local function mirrored(p: Part): Part?
	if not glossy then
		return nil
	end
	local copy = p:Clone()
	local y = MenuShowroom.Origin.Y
	local cf = p.CFrame
	-- Tubes are plain boxes: flipping the tilt is enough, there is no left or right to swap.
	local look, up = cf.LookVector, cf.UpVector
	local position = Vector3.new(cf.X, 2 * y - cf.Y, cf.Z)
	copy.CFrame =
		CFrame.lookAt(position, position + Vector3.new(look.X, -look.Y, look.Z), Vector3.new(up.X, -up.Y, up.Z))
	copy.Name = p.Name .. "Mirror"
	copy.CanQuery = false
	copy.Parent = p.Parent
	return copy
end

local function litTube(p: Part, at: number)
	local copy = mirrored(p)
	tube(p, at)
	if copy then
		tube(copy, at)
	end
end

-- A flat disc (Roblox cylinders run along X, so stand it up).
local function disc(
	name: string,
	radius: number,
	height: number,
	centreY: number,
	props: { [string]: any },
	parent: Instance
): Part
	local p = part(props, parent)
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, radius * 2, radius * 2)
	p.CFrame = MenuShowroom.Origin * CFrame.new(0, centreY, 0) * CFrame.Angles(0, 0, math.rad(90))
	return p
end

-- A part on a circle of `radius` at angle `theta`, its front face toward the centre.
local function onRing(
	radius: number,
	theta: number,
	y: number,
	size: Vector3,
	props: { [string]: any },
	parent: Instance
): Part
	local origin = MenuShowroom.Origin.Position
	local position = origin + Vector3.new(math.cos(theta) * radius, y, math.sin(theta) * radius)
	local p = part(props, parent)
	p.Size = size
	p.CFrame = CFrame.lookAt(position, Vector3.new(origin.X, position.Y, origin.Z))
	return p
end

-- A flat ring of `segments` neon pieces that lights up round the circle, from the back to the front.
local function neonRing(
	name: string,
	radius: number,
	segments: number,
	y: number,
	height: number,
	depth: number,
	color: Color3,
	at: number,
	parent: Instance
)
	local length = 2 * math.pi * radius / segments + 0.08
	for i = 1, segments do
		local p = onRing(radius, i / segments * 2 * math.pi, y, Vector3.new(length, height, depth), {
			Name = name,
			Color = color,
			Material = Enum.Material.Neon,
		}, parent)
		local fromBack = math.min(i, segments - i) / (segments / 2) -- 0 at the logo, 1 at the camera
		tube(p, at + fromBack * 0.6)
	end
end

-- A spotlight in the ceiling with a faint shaft of light under it.
local function lamp(position: Vector3, target: Vector3, at: number, parent: Instance)
	local down = (target - position).Unit
	local housing = part({
		Name = "Lamp",
		Size = Vector3.new(2, 2, 1.2),
		Color = Color3.fromRGB(20, 20, 24),
		Material = Enum.Material.Metal,
		CastShadow = false, -- it holds its own spotlight
	}, parent)
	housing.CFrame = CFrame.lookAt(position, target, Vector3.xAxis)
	local lens = part({
		Name = "Lens",
		Size = Vector3.new(1.5, 1.5, 0.1),
		Color = LAMP_COLOR,
		Material = Enum.Material.Neon,
	}, parent)
	lens.CFrame = housing.CFrame * CFrame.new(0, 0, -0.65)
	tube(lens, at)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Angle = 55
	spot.Range = 48
	spot.Brightness = 1.3 -- brighter washed real car paint out to white (play test 2026-11-22)
	spot.Color = LAMP_COLOR
	spot.Shadows = true
	spot.Parent = housing
	dimmed(spot, at, 0.9)

	local top = Instance.new("Attachment")
	top.Parent = housing
	local foot = Instance.new("Attachment")
	foot.Parent = housing
	foot.WorldPosition = position + down * 26
	top.WorldPosition = position + down * 0.8
	local shaft = Instance.new("Beam")
	shaft.Name = "Shaft"
	shaft.Attachment0 = top
	shaft.Attachment1 = foot
	shaft.FaceCamera = true
	shaft.Width0 = 1.6
	shaft.Width1 = 15
	shaft.LightEmission = 1
	shaft.LightInfluence = 0
	shaft.Segments = 1
	shaft.Color = ColorSequence.new(LAMP_COLOR)
	shaft.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.5, 0.965),
		NumberSequenceKeypoint.new(1, 1),
	})
	shaft.Enabled = false
	shaft.Parent = housing
	table.insert(switches, { at = at + 0.2, item = shaft, goal = { Enabled = true }, time = 0 })
end

-- Honeycomb of light tubes over the car. Neighbours share a side, so each side is built once.
local function honeycomb(parent: Instance)
	local origin = MenuShowroom.Origin.Position
	local built: { [string]: boolean } = {}
	local corner = function(cx: number, cz: number, k: number): Vector3
		local a = math.rad(60 * k)
		return origin + Vector3.new(cx + math.cos(a) * HEX_SIDE, HEX_Y, cz + math.sin(a) * HEX_SIDE)
	end
	for q = -4, 4 do
		for r = -4, 4 do
			local cx = HEX_SIDE * 1.5 * q
			local cz = HEX_SIDE * math.sqrt(3) * (r + q / 2)
			local out = math.sqrt(cx * cx + cz * cz)
			if out <= HEX_REACH then
				for k = 0, 5 do
					local a, b = corner(cx, cz, k), corner(cx, cz, k + 1)
					local middle = (a + b) / 2
					local key = string.format("%d,%d", math.round(middle.X * 10), math.round(middle.Z * 10))
					if not built[key] then
						built[key] = true
						local p = part({
							Name = "HexTube",
							Size = Vector3.new(0.28, 0.22, (b - a).Magnitude - 0.3),
							Color = STRIP_COLOR,
							Material = Enum.Material.Neon,
						}, parent)
						p.CFrame = CFrame.lookAt(middle, b)
						litTube(p, 0.5 + out / HEX_REACH * 0.8)
					end
				end
			end
		end
	end
end

-- Slow dust in the light, and a thin mist over the floor.
local function haze(accent: Color3, parent: Instance)
	local origin = MenuShowroom.Origin.Position
	local dustBox = part({ Name = "Dust", Size = Vector3.new(44, 16, 44), Transparency = 1 }, parent)
	dustBox.CFrame = CFrame.new(origin + Vector3.new(0, 10, 0))
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Rate = 9
	dust.Lifetime = NumberRange.new(7, 11)
	dust.Speed = NumberRange.new(0.1, 0.45)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Size = NumberSequence.new(0.09)
	dust.LightEmission = 1
	dust.LightInfluence = 0
	dust.Color = ColorSequence.new(LAMP_COLOR)
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.55),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Parent = dustBox

	-- Two banks of mist behind the car: never between it and the hero camera.
	for _, theta in { -0.75, 0.75 } do
		local bank = part({ Name = "Mist", Size = Vector3.new(26, 0.5, 12), Transparency = 1 }, parent)
		local spot = origin + Vector3.new(math.cos(theta) * 34, 0.6, math.sin(theta) * 34)
		bank.CFrame = CFrame.lookAt(spot, Vector3.new(origin.X, spot.Y, origin.Z))
		local mist = Instance.new("ParticleEmitter")
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Rate = 2.5
		mist.Lifetime = NumberRange.new(9, 13)
		mist.Speed = NumberRange.new(0.2, 0.6)
		mist.SpreadAngle = Vector2.new(80, 80)
		mist.RotSpeed = NumberRange.new(-5, 5)
		mist.Rotation = NumberRange.new(0, 360)
		mist.Size = NumberSequence.new(7, 13)
		mist.Squash = NumberSequence.new(-0.8) -- low and wide
		mist.LightEmission = 0.4
		mist.LightInfluence = 0
		mist.Color = ColorSequence.new(accent:Lerp(Color3.fromRGB(120, 126, 145), 0.75))
		mist.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.4, 0.94),
			NumberSequenceKeypoint.new(1, 1),
		})
		mist.Parent = bank
	end
end

-- A narrow white light that glides over the paint, nose to tail and back.
local function sweep(parent: Instance)
	local base = MenuShowroom.CarCFrame()
	local slider = part({ Name = "Sweep", Size = Vector3.one, Transparency = 1 }, parent)
	local function above(z: number): CFrame
		local from = (base * CFrame.new(-7, 13, z)).Position
		return CFrame.lookAt(from, (base * CFrame.new(0, 2, z)).Position)
	end
	slider.CFrame = above(-13)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Angle = 32
	spot.Range = 22
	spot.Brightness = 1.3
	spot.Color = STRIP_COLOR
	spot.Parent = slider
	dimmed(spot, 2.2, 0.5)
	TweenService:Create(
		slider,
		TweenInfo.new(7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, 1.5),
		{ CFrame = above(13) }
	):Play()
end

-- Small cabin parts nobody can make out in a reflection; leaving them out keeps it cheap.
local UNSEEN =
	{ "Interior", "Seats", "DoorTrim", "DoorCards", "SteeringWheel", "Shifter", "Pedal", "Screens", "Ambient" }

local function seenInFloor(p: BasePart): boolean
	if p.Transparency >= 0.95 or p.Name == "PaintCoat" then
		return false
	end
	for _, name in UNSEEN do
		if string.find(p.Name, name, 1, true) == 1 then
			return false
		end
	end
	return true
end

-- The parts that carry a car's paint.
local PAINTED: { [string]: boolean } = {
	Body = true,
	Door_L = true,
	Door_R = true,
	Hatch = true,
	Mirror_L = true,
	Mirror_R = true,
	Roof = true,
}

-- A car model from the game's own collection.
local function vehicle(id: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local nafis = assets and assets:FindFirstChild("Nafis")
	local cars = nafis and nafis:FindFirstChild("Vehicles")
	local car = cars and cars:FindFirstChild(id)
	return if car and car:IsA("Model") then car else nil
end

-- A display copy: stands still, touches nothing, casts no shadow.
local function quiet(p: BasePart): BasePart
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

-- The half of the room behind the camera: warm wooden slats with a wheel collection lit on them.
local function backWall(parent: Instance)
	local wallHeight = if glossy then ROOM_HEIGHT * 2 else ROOM_HEIGHT
	local wallY = if glossy then 0 else ROOM_HEIGHT / 2
	local panelWidth = 2 * math.pi * ROOM_RADIUS / WALL_PANELS + 0.6
	for i = 1, WALL_PANELS do
		local theta = i / WALL_PANELS * 2 * math.pi
		if math.cos(theta) < GLASS_ENDS then
			onRing(ROOM_RADIUS + 1, theta, wallY, Vector3.new(panelWidth, wallHeight, 2), {
				Name = "Wall",
				Color = Color3.fromRGB(17, 15, 17),
			}, parent)
			for k = -2, 2 do
				onRing(ROOM_RADIUS - 0.4, theta + k * math.rad(2), wallY, Vector3.new(1.25, wallHeight, 0.7), {
					Name = "Slat",
					Color = Color3.fromRGB(112, 74, 48):Lerp(Color3.fromRGB(82, 52, 34), (k + 2) % 2 * 0.6),
					Material = Enum.Material.Wood,
				}, parent)
			end
			litTube(
				onRing(ROOM_RADIUS - 1, theta, ROOM_HEIGHT - 3, Vector3.new(panelWidth, 0.25, 0.5), {
					Name = "Cove",
					Color = Color3.fromRGB(255, 196, 128),
					Material = Enum.Material.Neon,
				}, parent),
				0.6
			)
		end
	end
	for index, id in { "AvdiRS3", "MercK63Coupe", "Suprema", "AvdiS5", "ElantisN" } do
		local theta = math.pi + (index - 3) * math.rad(14)
		local seat = onRing(ROOM_RADIUS - 1.4, theta, 12, Vector3.new(11, 11, 0.4), {
			Name = "WheelPlate",
			Color = Color3.fromRGB(12, 12, 15),
		}, parent)
		for _, side in { -1, 1 } do
			local edge = part({
				Name = "WheelLight",
				Size = Vector3.new(0.14, 11, 0.2),
				Color = Color3.fromRGB(255, 226, 190),
				Material = Enum.Material.Neon,
				CFrame = seat.CFrame * CFrame.new(side * 5.6, 0, -0.2),
			}, parent)
			litTube(edge, 0.8 + index * 0.12)
		end
		local car = vehicle(id)
		local rim = car and car:FindFirstChild("Rim_FL", true)
		local tyre = car and car:FindFirstChild("Tyre_FL", true)
		if rim and tyre and rim:IsA("BasePart") and tyre:IsA("BasePart") then
			local place = seat.CFrame * CFrame.new(0, 0, -1.3) * CFrame.Angles(0, -math.pi / 2, 0)
			local between = rim.CFrame:ToObjectSpace(tyre.CFrame)
			for _, piece in { { rim, place }, { tyre, place * between } } do
				local copy = quiet((piece[1] :: BasePart):Clone())
				copy.Size *= 2.9
				copy.CFrame = if piece[1] == rim
					then place
					else place * CFrame.new(between.Position * 2.9) * between.Rotation
				copy.Parent = parent
			end
		end
	end
end

-- The glass half: slim dark posts from floor to ceiling, and the city behind them.
local function windowWall(parent: Instance)
	local wallHeight = if glossy then ROOM_HEIGHT * 2 else ROOM_HEIGHT
	local wallY = if glossy then 0 else ROOM_HEIGHT / 2
	local panelWidth = 2 * math.pi * ROOM_RADIUS / WALL_PANELS + 0.2
	for i = 1, WALL_PANELS do
		local theta = i / WALL_PANELS * 2 * math.pi
		if math.cos(theta) >= GLASS_ENDS then
			if i % 2 == 0 then
				onRing(ROOM_RADIUS, theta, wallY, Vector3.new(0.45, wallHeight, 1.1), {
					Name = "Post",
					Color = Color3.fromRGB(9, 9, 12),
				}, parent)
			end
			for _, y in { 0.25, ROOM_HEIGHT - 1.2 } do
				onRing(ROOM_RADIUS, theta, y, Vector3.new(panelWidth, if y < 1 then 0.5 else 2.4, 1.3), {
					Name = "Frame",
					Color = Color3.fromRGB(9, 9, 12),
				}, parent)
			end
		end
	end
end

-- The two low podiums between the car and the window: where, which way the guest faces, its colour.
local PODIUMS = {
	{ angle = -42, facing = 196, color = Color3.fromRGB(200, 28, 34) },
	{ angle = 42, facing = 164, color = Color3.fromRGB(236, 238, 242) },
}

local function podiumBase(angle: number): Vector3
	local theta = math.rad(angle)
	return MenuShowroom.Origin.Position + Vector3.new(math.cos(theta) * 43, 0, math.sin(theta) * 43)
end

local function podiums(parent: Instance)
	for index, spot in PODIUMS do
		local base = podiumBase(spot.angle)
		local flat = CFrame.new(base + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		part({
			Name = "Podium",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.6, 24, 24),
			Color = Color3.fromRGB(20, 20, 26),
			CFrame = flat,
		}, parent)
		litTube(
			part({
				Name = "PodiumLight",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.1, 24.16, 24.16),
				Color = STRIP_COLOR,
				Material = Enum.Material.Neon,
				CFrame = flat,
			}, parent),
			1.6
		)
		lamp(base + Vector3.new(-7, HEX_Y - 3, 0), base + Vector3.new(0, 1.5, 0), 1.7 + index * 0.15, parent)
	end
end

-- Two more cars from the game on the podiums, never the one the player has picked.
local function guestCars(picked: string?, parent: Instance)
	local old = parent:FindFirstChild("Guests")
	if old then
		old:Destroy()
	end
	local guests = Instance.new("Folder")
	guests.Name = "Guests"
	local index = 1
	for _, id in { "AvdiRS3", "MercK63Coupe", "Suprema" } do
		local source = if id ~= picked then vehicle(id) else nil
		local spot = PODIUMS[index]
		if source and spot then
			index += 1
			local car = source:Clone()
			car.Name = "GuestCar"
			for _, item in car:GetDescendants() do
				if item:IsA("BasePart") then
					if not seenInFloor(item) then
						item:Destroy()
					else
						quiet(item)
						if string.find(item.Name, "Glass", 1, true) == 1 or item.Name == "RearGlass" then
							item.Transparency = 0.12 -- the cabin is left out, so nobody should look in
							item.Color = Color3.fromRGB(12, 14, 18)
						elseif PAINTED[item.Name] then
							item.Color = spot.color
							local skin = item:FindFirstChildOfClass("SurfaceAppearance")
							if skin then
								skin.Color = spot.color
							end
						end
					end
				end
			end
			local box, size = car:GetBoundingBox()
			local place = CFrame.new(podiumBase(spot.angle) + Vector3.new(0, 0.6 + size.Y / 2, 0))
				* CFrame.Angles(0, math.rad(spot.facing) + math.pi / 2, 0)
			car:PivotTo(place * box.Rotation:Inverse() * CFrame.new(-box.Position) * car:GetPivot())
			car.Parent = guests
		end
	end
	guests.Parent = parent
end

-- A few plants along the glass, so the room feels lived in.
local function plants(parent: Instance)
	local rng = Random.new(5)
	for _, degrees in { -84, -66, 66, 84, 108, -108 } do
		local theta = math.rad(degrees)
		local pot = onRing(ROOM_RADIUS - 5, theta, 1.4, Vector3.new(3, 2.8, 3), {
			Name = "Pot",
			Color = Color3.fromRGB(34, 34, 40),
		}, parent)
		for k = 1, 9 do
			part({
				Name = "Leaf",
				Size = Vector3.new(0.7, rng:NextNumber(4, 6.5), 0.12),
				Color = Color3.fromRGB(38, 92, 52):Lerp(Color3.fromRGB(70, 128, 70), rng:NextNumber()),
				CFrame = pot.CFrame * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, k / 9 * 2 * math.pi, 0) * CFrame.Angles(
					rng:NextNumber(0.25, 0.7),
					0,
					0
				) * CFrame.new(0, 2.6, 0),
			}, parent)
		end
	end
end

-- Somewhere to sit and look at the cars, and a workshop corner, either side of the wheel wall.
local function loungeCorner(parent: Instance)
	local function group(degrees: number): (Vector3, Vector3, { [string]: any }) -> Part
		local theta = math.rad(degrees)
		local at = MenuShowroom.Origin.Position + Vector3.new(math.cos(theta) * 50, 0, math.sin(theta) * 50)
		local frame = CFrame.lookAt(at, Vector3.new(0, at.Y, 0))
		return function(size: Vector3, offset: Vector3, props: { [string]: any }): Part
			local p = part(props, parent)
			p.Size = size
			p.CFrame = frame * CFrame.new(offset)
			return p
		end
	end
	local leather = { Name = "Sofa", Color = Color3.fromRGB(150, 84, 46), Material = Enum.Material.Leather }
	local dark = { Name = "Metal", Color = Color3.fromRGB(22, 22, 27), Material = Enum.Material.Metal }
	local seat = group(139)
	seat(Vector3.new(24, 0.15, 15), Vector3.new(0, 0.08, -3), {
		Name = "Rug",
		Color = Color3.fromRGB(58, 54, 66),
		Material = Enum.Material.Fabric,
	})
	seat(Vector3.new(14, 1.5, 4.4), Vector3.new(0, 1.25, 0), leather)
	seat(Vector3.new(14, 2.6, 1.1), Vector3.new(0, 3.1, 1.75), leather)
	for _, side in { -1, 1 } do
		seat(Vector3.new(1.2, 2.5, 4.4), Vector3.new(side * 7.6, 1.75, 0), leather)
		seat(Vector3.new(6.7, 0.5, 3.6), Vector3.new(side * 3.42, 2.25, -0.3), leather)
	end
	seat(Vector3.new(7, 0.3, 3.4), Vector3.new(0, 1.8, -6.5), dark)
	seat(Vector3.new(5, 1.5, 2), Vector3.new(0, 0.9, -6.5), dark)
	local shop = group(-139)
	local red = { Name = "ToolChest", Color = Color3.fromRGB(176, 22, 26), Material = Enum.Material.SmoothPlastic }
	shop(Vector3.new(10, 5.4, 3), Vector3.new(-3, 3.1, 1.5), red)
	shop(Vector3.new(10.4, 0.35, 3.4), Vector3.new(-3, 5.95, 1.5), dark)
	for row = 0, 4 do
		for _, side in { -1, 1 } do
			shop(Vector3.new(4.5, 0.12, 0.2), Vector3.new(-3 + side * 2.45, 1.5 + row, -0.06), {
				Name = "Handle",
				Color = Color3.fromRGB(200, 204, 212),
				Material = Enum.Material.Metal,
			})
		end
	end
	for k = 0, 3 do
		local tyre = shop(Vector3.new(1.05, 3.1, 3.1), Vector3.new(6, 0.6 + k * 1.1, 1), {
			Name = "SpareTyre",
			Shape = Enum.PartType.Cylinder,
			Color = Color3.fromRGB(20, 20, 23),
		})
		tyre.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
	end
end

-- The car's reflection. A car is the same on both sides, so rolling a copy half a turn about its own
-- length, under the turntable's top, gives exactly the picture a mirror would.
local function reflect(model: Model)
	local f = folder
	if not f or not glossy then
		return
	end
	local old = f:FindFirstChild("Reflection")
	if old then
		old:Destroy()
	end
	local copies = Instance.new("Folder")
	copies.Name = "Reflection"
	local plane = MenuShowroom.CarCFrame()
	local roll = plane * CFrame.Angles(0, 0, math.pi) * plane:Inverse()
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and seenInFloor(p) then
			local copy = p:Clone()
			for _, child in copy:GetDescendants() do
				if not (child:IsA("SurfaceAppearance") or child:IsA("SpecialMesh") or child:IsA("Decal")) then
					child:Destroy()
				end
			end
			copy.Anchored = true
			copy.CanCollide = false
			copy.CanQuery = false
			copy.CanTouch = false
			copy.CastShadow = false
			if copy.Transparency > 0 then
				copy.Transparency = 0 -- glass behind the glass floor would sort wrongly
			end
			copy.CFrame = roll * p.CFrame
			copy.Parent = copies
			-- The paint is put on after the model appears (Abdur/Client/PaintWithBody), so follow it.
			for _, property in { "Color", "Material" } do
				table.insert(
					connections,
					p:GetPropertyChangedSignal(property):Connect(function()
						(copy :: any)[property] = (p :: any)[property]
					end)
				)
			end
		end
	end
	copies.Parent = f
end

-- Phones and low graphics settings get a plain dark floor: the reflection draws the car twice.
local function canMirror(): boolean
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if ok and level > 0 then
		return level >= 6
	end
	return not UserInputService.TouchEnabled or UserInputService.KeyboardEnabled
end

-- Runs the opening: every light comes on at its own moment.
local function powerUp(f: Folder)
	local list = switches
	switches = {}
	table.sort(list, function(a, b)
		return a.at < b.at
	end)
	task.spawn(function()
		local clock = 0
		for _, s in list do
			if s.at > clock then
				task.wait(s.at - clock)
				clock = s.at
				if folder ~= f then
					return
				end
			end
			if s.time > 0 then
				TweenService:Create(s.item, TweenInfo.new(s.time, Enum.EasingStyle.Quad), s.goal):Play()
			else
				for key, value in s.goal do
					(s.item :: any)[key] = value
				end
			end
		end
	end)
end

-- The menu holds the avatar still in mid air as far as physics knows, so Roblox plays its falling pose
-- (arms up, leaning over) on top of the idle one. Stop it while the avatar stands in the room.
local function standCalmly(f: Folder)
	task.spawn(function()
		while folder == f do
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
			if root and animator and MenuShowroom.Contains((root :: BasePart).Position) then
				for _, track in animator:GetPlayingAnimationTracks() do
					if track.Name == "FallAnim" or track.Name == "JumpAnim" then
						track:Stop(0.2)
					end
				end
			end
			task.wait(0.25)
		end
	end)
end

-- Builds the room (replacing any old one) in the menu's accent colour.
function MenuShowroom.Build(accent: Color3)
	MenuShowroom.Destroy()
	glossy = canMirror()
	switches = {}
	local f = Instance.new("Folder")
	f.Name = "MenuShowroom"
	local origin = MenuShowroom.Origin.Position

	-- Floor, turntable and ceiling. Only the floor and turntable can be stood on (CanQuery).
	disc("Floor", ROOM_RADIUS + 2, 0.2, -0.1, {
		Color = FLOOR_COLOR,
		Transparency = if glossy then FLOOR_GLASS else 0,
		CanQuery = true,
	}, f)
	disc("Turntable", TABLE_RADIUS, TABLE_HEIGHT, TABLE_HEIGHT / 2, {
		Color = TABLE_COLOR,
		Transparency = if glossy then TABLE_GLASS else 0,
		CanQuery = true,
	}, f)
	disc("Ceiling", ROOM_RADIUS + 2, 1, ROOM_HEIGHT + 0.5, { Color = Color3.fromRGB(8, 8, 10) }, f)
	if glossy then
		-- What the glass looks down on: the room again, upside down, and black below that.
		disc("Pit", ROOM_RADIUS + 2, 1, -ROOM_HEIGHT - 0.5, { Color = Color3.fromRGB(4, 4, 6) }, f)
		local under = part({ Name = "ReflectionLight", Size = Vector3.one, Transparency = 1 }, f)
		under.CFrame = CFrame.new(origin - Vector3.new(6, 15, 0))
		local light = Instance.new("PointLight")
		light.Range = 15 -- stops at the floor, so it lights the reflection and not the real car
		light.Brightness = 2
		light.Color = LAMP_COLOR
		light.Parent = under
		dimmed(light, 0.9, 0.9)
	end

	-- Neon ring round the turntable's foot.
	neonRing(
		"TableRing",
		TABLE_RADIUS + 0.2,
		RING_SEGMENTS,
		0.06,
		0.08,
		0.12,
		STRIP_COLOR:Lerp(Color3.new(), 0.25),
		0.1,
		f
	)

	-- Half glass with the night city behind it, half warm wood behind the camera.
	windowWall(f)
	backWall(f)
	plants(f)
	loungeCorner(f)
	table.insert(connections, MenuCity.Build(origin, accent, glossy, f))

	honeycomb(f)
	haze(accent, f)

	-- Three spots on the car, a soft fill from the camera's side, two low accent lights that tint
	-- the sills, and a cool one behind that draws the car's outline.
	local aim = origin + Vector3.new(0, 1.5, 0)
	lamp(origin + Vector3.new(-9, HEX_Y - 1, 0), aim, 1.0, f)
	lamp(origin + Vector3.new(5, HEX_Y - 1, 9), aim, 1.25, f)
	lamp(origin + Vector3.new(5, HEX_Y - 1, -9), aim, 1.5, f)
	local function glow(name: string, offset: Vector3, range: number, brightness: number, color: Color3, at: number)
		local holder = part({ Name = name, Size = Vector3.one, Transparency = 1 }, f)
		holder.CFrame = CFrame.new(origin + offset)
		local light = Instance.new("PointLight")
		light.Range = range
		light.Brightness = brightness
		light.Color = color
		light.Parent = holder
		dimmed(light, at, 0.9)
	end
	glow("Fill", Vector3.new(-10, 14, 0), 60, 0.45, Color3.fromRGB(205, 220, 255), 1.4)
	glow("AccentGlow", Vector3.new(0, 1.2, TABLE_RADIUS - 2), 16, 0.6, accent, 0.5)
	glow("AccentGlow", Vector3.new(0, 1.2, 2 - TABLE_RADIUS), 16, 0.6, accent, 0.5)
	glow("RimGlow", Vector3.new(18, 9, 0), 26, 1.3, Color3.fromRGB(170, 200, 255), 1.1)
	-- Warm light up the wooden wall behind the camera.
	for _, theta in { math.pi - 0.6, math.pi, math.pi + 0.6 } do
		local wash = Vector3.new(math.cos(theta) * 51, 14, math.sin(theta) * 51)
		glow("WallWash", wash, 28, 2.8, Color3.fromRGB(255, 190, 130), 0.9)
	end
	sweep(f)

	podiums(f)

	f.Parent = workspace
	folder = f
	powerUp(f)

	-- Client/MainMenu puts the car in the workspace as "MenuShowcase", and again when it changes.
	if glossy then
		local function watch(child: Instance)
			if child.Name == "MenuShowcase" and child:IsA("Model") then
				reflect(child)
				local rig = child:GetAttribute("Rig")
				guestCars(if type(rig) == "string" then rig else nil, f)
			end
		end
		local standing = workspace:FindFirstChild("MenuShowcase")
		if standing then
			watch(standing)
		end
		table.insert(connections, workspace.ChildAdded:Connect(watch))
	end
	standCalmly(f)
end

function MenuShowroom.Destroy()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

function MenuShowroom.IsBuilt(): boolean
	return folder ~= nil and folder.Parent ~= nil
end

-- True when `position` is inside the built room (Client/Weather keeps the rain out).
function MenuShowroom.Contains(position: Vector3): boolean
	if not MenuShowroom.IsBuilt() then
		return false
	end
	local offset = position - MenuShowroom.Origin.Position
	return offset.Y > -2 and offset.Y < ROOM_HEIGHT + 2 and Vector2.new(offset.X, offset.Z).Magnitude < ROOM_RADIUS + 2
end

-- Where the menu car stands: centre of the turntable, angled to the camera.
function MenuShowroom.CarCFrame(): CFrame
	local base = MenuShowroom.Origin.Position + Vector3.new(0, TABLE_HEIGHT, 0)
	local heading = Vector3.new(math.cos(CAR_HEADING), 0, math.sin(CAR_HEADING))
	return CFrame.lookAt(base, base + heading)
end

-- Height of the showroom floor or turntable under (x, z).
function MenuShowroom.FloorY(x: number, z: number): number
	local f = folder
	if f then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { f }
		local top = MenuShowroom.Origin.Y + ROOM_HEIGHT - 2
		local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(ROOM_HEIGHT + 4), 0), params)
		if hit then
			return hit.Position.Y
		end
	end
	return MenuShowroom.Origin.Y
end

return MenuShowroom
