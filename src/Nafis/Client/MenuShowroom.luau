--!strict
-- The main menu's showroom (Client/MainMenu, Client/MenuBackdrop "YOUR RIDE"): a closed, lit
-- studio where your selected car sits on a turntable and your avatar stands beside it. It used
-- to be a spot on the beltway shoulder, but rebuilding the road put the car inside a barrier and
-- left the avatar hanging in the air (play test 2026-11-22), so it now has a room of its own.
--
-- Built locally (nothing replicates) high above the map: every map raycast starts at y 2500,
-- so nothing on the map ever hits it and it never blocks a map shot. Built when the menu opens,
-- destroyed when it closes. The accent (neon ring, baseboard, logo) follows the menu's theme.

local MenuShowroom = {}

-- Floor top centre. The room is round, so the camera can orbit anywhere inside it.
MenuShowroom.Origin = CFrame.new(0, 3200, 0)
-- The avatar faces this way (where Client/MenuBackdrop's orbit camera is).
MenuShowroom.ViewDirection = Vector3.new(-1, 0, 0)

local ROOM_RADIUS = 60
local ROOM_HEIGHT = 36
local WALL_PANELS = 36
local TABLE_RADIUS = 15
local TABLE_HEIGHT = 0.5
local RING_SEGMENTS = 48
local CAR_HEADING = math.rad(200) -- front three-quarters to the orbit camera
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"

local FLOOR_COLOR = Color3.fromRGB(22, 22, 27)
local WALL_COLOR = Color3.fromRGB(44, 44, 54)
local TABLE_COLOR = Color3.fromRGB(40, 40, 48)
local STRIP_COLOR = Color3.fromRGB(225, 235, 255)
local LAMP_COLOR = Color3.fromRGB(255, 244, 228)

local folder: Folder? = nil

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	-- Walls and ceiling shade the room from the sun, so it's lit by its own lamps.
	p.CastShadow = props.Material ~= Enum.Material.Neon and props.Transparency ~= 1
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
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

local function lamp(position: Vector3, parent: Instance)
	local housing = part({
		Name = "Lamp",
		Size = Vector3.new(2.4, 0.8, 2.4),
		Color = Color3.fromRGB(20, 20, 24),
		Material = Enum.Material.Metal,
		CastShadow = false, -- it holds its own spotlight
	}, parent)
	housing.CFrame = CFrame.new(position)
	local lens = part({
		Name = "Lens",
		Size = Vector3.new(1.8, 0.1, 1.8),
		Color = LAMP_COLOR,
		Material = Enum.Material.Neon,
	}, parent)
	lens.CFrame = CFrame.new(position - Vector3.new(0, 0.45, 0))
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 55
	spot.Range = 48
	spot.Brightness = 1.4 -- brighter washed real car paint out to white (play test 2026-11-22)
	spot.Color = LAMP_COLOR
	spot.Shadows = true
	spot.Parent = housing
end

-- The game's name as the menu shows it (Client/MainMenu: UNTITLED in white, HIGHWAY in accent).
local function logo(accent: Color3, parent: Instance)
	-- Flat sign on a curved wall: far enough in that its ends clear the wall panels. Low enough to
	-- sit just above the car in the menu shot (higher, it hid behind the top bar).
	local board = onRing(ROOM_RADIUS - 3.8, 0, 11.5, Vector3.new(32, 8, 0.4), {
		Name = "LogoBoard",
		Color = Color3.fromRGB(12, 12, 16),
	}, parent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.PixelsPerStud = 40
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.Parent = board
	-- Two scaled words, not one rich-text line: on a SurfaceGui scaled rich text overflowed the
	-- board. Both boxes are short enough that height sets the size, so the words match.
	for i, word in { "UNTITLED", "HIGHWAY" } do
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromScale(if i == 1 then 0.03 else 0.52, 0.2)
		title.Size = UDim2.fromScale(0.45, 0.34)
		title.FontFace = Font.new(MONTSERRAT, Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
		title.Text = word
		title.TextColor3 = if i == 1 then Color3.new(1, 1, 1) else accent
		title.TextScaled = true
		title.TextXAlignment = if i == 1 then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
		title.Parent = gui
	end
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0.05, 0.7)
	sub.Size = UDim2.fromScale(0.9, 0.18)
	sub.FontFace = Font.new(MONTSERRAT, Enum.FontWeight.SemiBold)
	sub.Text = "S H O W R O O M"
	sub.TextColor3 = Color3.fromRGB(170, 176, 190)
	sub.TextScaled = true
	sub.Parent = gui
	-- Accent underline below the board.
	onRing(ROOM_RADIUS - 3.7, 0, 6.9, Vector3.new(30, 0.3, 0.3), {
		Name = "LogoUnderline",
		Color = accent,
		Material = Enum.Material.Neon,
	}, parent)
end

-- Builds the room (replacing any old one) in the menu's accent colour.
function MenuShowroom.Build(accent: Color3)
	MenuShowroom.Destroy()
	local f = Instance.new("Folder")
	f.Name = "MenuShowroom"

	-- Floor, turntable and ceiling. Only the floor and turntable can be stood on (CanQuery).
	-- No Reflectance anywhere: Roblox reflects the outdoor sky, which put clouds on the floor.
	disc("Floor", ROOM_RADIUS + 2, 1, -0.5, {
		Color = FLOOR_COLOR,
		CanQuery = true,
	}, f)
	disc("Turntable", TABLE_RADIUS, TABLE_HEIGHT, TABLE_HEIGHT / 2, {
		Color = TABLE_COLOR,
		Material = Enum.Material.Metal,
		CanQuery = true,
	}, f)
	disc("Ceiling", ROOM_RADIUS + 2, 1, ROOM_HEIGHT + 0.5, {
		Color = Color3.fromRGB(12, 12, 15),
		CanQuery = false,
	}, f)

	-- Neon ring round the turntable's foot, in the accent colour.
	local ringLength = 2 * math.pi * (TABLE_RADIUS + 0.2) / RING_SEGMENTS + 0.08
	for i = 1, RING_SEGMENTS do
		onRing(TABLE_RADIUS + 0.2, i / RING_SEGMENTS * 2 * math.pi, 0.15, Vector3.new(ringLength, 0.3, 0.35), {
			Name = "TableRing",
			Color = accent,
			Material = Enum.Material.Neon,
			CanQuery = false,
		}, f)
	end

	-- Round wall of panels, an accent baseboard, and a cool white LED column on every third seam.
	local panelWidth = 2 * math.pi * ROOM_RADIUS / WALL_PANELS + 0.6
	for i = 1, WALL_PANELS do
		local theta = i / WALL_PANELS * 2 * math.pi
		onRing(ROOM_RADIUS, theta, ROOM_HEIGHT / 2, Vector3.new(panelWidth, ROOM_HEIGHT, 2), {
			Name = "Wall",
			Color = WALL_COLOR,
			CanQuery = false,
		}, f)
		onRing(ROOM_RADIUS - 1.1, theta, 0.6, Vector3.new(panelWidth, 0.35, 0.25), {
			Name = "Baseboard",
			Color = accent,
			Material = Enum.Material.Neon,
			CanQuery = false,
		}, f)
		if i % 3 == 0 and i ~= WALL_PANELS then -- (the last column would sit behind the logo)
			onRing(
				ROOM_RADIUS - 1.15,
				theta + math.pi / WALL_PANELS,
				ROOM_HEIGHT / 2 + 1,
				Vector3.new(0.45, ROOM_HEIGHT - 8, 0.25),
				{
					Name = "LedColumn",
					Color = STRIP_COLOR,
					Material = Enum.Material.Neon,
					CanQuery = false,
				},
				f
			)
		end
	end

	-- Light ring in the ceiling over the turntable, three spots on the car, a soft fill and two
	-- low accent lights that tint the car's sills.
	local haloSegments = 32
	local haloLength = 2 * math.pi * 20 / haloSegments + 0.1
	for i = 1, haloSegments do
		onRing(20, i / haloSegments * 2 * math.pi, ROOM_HEIGHT - 1.5, Vector3.new(haloLength, 0.35, 0.6), {
			Name = "Halo",
			Color = STRIP_COLOR,
			Material = Enum.Material.Neon,
			CanQuery = false,
		}, f)
	end
	local origin = MenuShowroom.Origin.Position
	for _, offset in { Vector3.new(-7, 0, 0), Vector3.new(5, 0, 6), Vector3.new(5, 0, -6) } do
		lamp(origin + offset + Vector3.new(0, ROOM_HEIGHT - 0.6, 0), f)
	end
	local fill = part({ Name = "Fill", Size = Vector3.one, Transparency = 1, CanQuery = false }, f)
	fill.CFrame = CFrame.new(origin + Vector3.new(-10, 14, 0))
	local fillLight = Instance.new("PointLight")
	fillLight.Range = 60
	fillLight.Brightness = 0.6
	fillLight.Color = Color3.fromRGB(205, 220, 255)
	fillLight.Parent = fill
	for _, side in { -1, 1 } do
		local glow = part({ Name = "AccentGlow", Size = Vector3.one, Transparency = 1, CanQuery = false }, f)
		glow.CFrame = CFrame.new(origin + Vector3.new(0, 1.2, side * (TABLE_RADIUS - 2)))
		local light = Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1.6
		light.Color = accent
		light.Parent = glow
	end

	logo(accent, f)

	f.Parent = workspace
	folder = f
end

function MenuShowroom.Destroy()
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
