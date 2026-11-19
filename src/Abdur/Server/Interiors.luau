--!strict
-- Enterable rooms for Abdur's map. 2026-11-19 (Abdur: "make only a few accessible, like places
-- where players can run from the police"): ordinary buildings no longer get doors; the few
-- enterable places are the drive-in hideouts (Server/Hideouts), and DoorCityBuildings does
-- nothing. Interiors.AddDoor still works for anything that wants a door. On foot, the
-- prompt takes you into a shared, furnished room for that kind of building (one room per theme,
-- furnished from Nafis's FloorThemes plans with simple part furniture, since the InteriorKit
-- props aren't imported); "Exit" brings you back out of the door you came in by. Towers open on
-- a lobby with a lift panel to themed floors (offices, club, gym, restaurant, pool & spa, ...).
-- Rooms stand underground west of the beltway (y -260), out of sight; the server streams the
-- room in before moving you.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FloorThemes = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("FloorThemes"))

local Interiors = {}

local ROOM_W, ROOM_D, ROOM_H = 76, 56, 16
local BASE = Vector3.new(-14000, -260, 0)
local DOOR_TAG = "AbdurDoor"
local M = Enum.Material

-- Theme rooms by building kind (DistrictBuilder kinds + the city's building types).
local KIND_THEMES: { [string]: { string } } = {
	Tower = { "Tower" },
	Apartments = { "Apartments" },
	Shop = { "Arcade", "Restaurant", "Gallery" },
	Mall = { "Restaurant", "Arcade", "Gym" },
	Warehouse = { "Construction", "TechLab" },
	House = { "Apartments", "Library" },
	Club = { "Club" },
	Farm = { "Construction", "Apartments" },
}
Interiors.KindThemes = KIND_THEMES
Interiors.DoorEverything = false -- true: DoorCityBuildings doors the city's saved buildings again
local TOWER_FLOORS = { "Offices", "MeetingRooms", "Club", "Gym", "Restaurant", "TechLab", "PoolSpa" }

local rooms: { [string]: CFrame } = {} -- theme -> spawn CFrame inside the room
local roomIndex = 0
local returnTo: { [Player]: CFrame } = {}
local folder: Folder

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function prompt(parent: Instance, action: string, object: string, key: string, value: string)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = 0.25
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp:SetAttribute(key, value)
	pp.Parent = parent
	CollectionService:AddTag(pp, DOOR_TAG)
	return pp
end

-- Furniture heights by prop name (the kit's footprints come from FloorThemes.Size).
local HEIGHT: { [string]: number } = {
	OfficeDesk = 3,
	MeetingTable = 3,
	FileCabinet = 4.5,
	Whiteboard = 4,
	Plant = 5,
	WaterCooler = 4,
	Copier = 4,
	Sofa = 3,
	CoffeeTable = 1.6,
	TVStand = 2.5,
	Bed = 2.2,
	Wardrobe = 7,
	Kitchen = 3.4,
	Fridge = 6.5,
	DiningSet = 3,
	Rug = 0.1,
	FloorLamp = 6,
	Bookshelf = 7.5,
	BarCounter = 3.8,
	DJBooth = 4,
	LoungeBooth = 3.5,
	DanceFloor = 0.3,
	WeightRack = 4,
	ServerRack = 7,
	Workbench = 3.2,
	ArcadeCabinet = 6,
	PoolTable = 3,
	VendingMachine = 6.5,
	ReceptionDesk = 3.6,
	ElevatorDoors = 9,
	Planter = 2.5,
	IndoorTree = 12,
	Fountain = 3,
	PoolBasin = 0.4,
	Pedestal = 3.5,
	Painting = 4,
	Scaffold = 9,
	BeamStack = 2.5,
}

local function colourFor(prop: string): Color3
	local h = 0
	for i = 1, #prop do
		h = (h * 31 + string.byte(prop, i)) % 997
	end
	return Color3.fromHSV((h % 360) / 360, 0.35, 0.55 + (h % 30) / 100)
end

-- One furnished room for `themeName`; returns where to stand inside (by the door, facing in).
local function buildRoom(themeName: string, label: string): CFrame
	roomIndex += 1
	local origin = BASE + Vector3.new(0, 0, -roomIndex * (ROOM_D + 40))
	local model = Instance.new("Model")
	model.Name = `Room_{label}`
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local theme = FloorThemes.Themes[themeName] or FloorThemes.Themes.Lobby
	local floorColour = Color3.fromRGB(150, 130, 110)
	part(
		model,
		"Floor",
		Vector3.new(ROOM_W + 2, 1, ROOM_D + 2),
		CFrame.new(origin + Vector3.new(0, -0.5, 0)),
		floorColour,
		M.WoodPlanks
	)
	part(
		model,
		"Ceiling",
		Vector3.new(ROOM_W + 2, 1, ROOM_D + 2),
		CFrame.new(origin + Vector3.new(0, ROOM_H + 0.5, 0)),
		Color3.fromRGB(235, 232, 225),
		M.SmoothPlastic
	)
	local wall = Color3.fromRGB(215, 205, 190)
	for _, s in { -1, 1 } do
		part(
			model,
			"Wall",
			Vector3.new(1, ROOM_H, ROOM_D + 2),
			CFrame.new(origin + Vector3.new(s * (ROOM_W / 2 + 0.5), ROOM_H / 2, 0)),
			wall,
			M.Plaster
		)
		part(
			model,
			"Wall",
			Vector3.new(ROOM_W + 2, ROOM_H, 1),
			CFrame.new(origin + Vector3.new(0, ROOM_H / 2, s * (ROOM_D / 2 + 0.5))),
			wall,
			M.Plaster
		)
	end
	-- lights
	for _, x in { -ROOM_W / 4, ROOM_W / 4 } do
		local lamp = part(
			model,
			"CeilingLight",
			Vector3.new(6, 0.3, 6),
			CFrame.new(origin + Vector3.new(x, ROOM_H - 0.2, 0)),
			Color3.fromRGB(255, 245, 220),
			M.Neon
		)
		local light = Instance.new("PointLight")
		light.Range = 40
		light.Brightness = theme.brightness or 1.5
		local c = theme.light or { 255, 236, 205 }
		light.Color = Color3.fromRGB(c[1], c[2], c[3])
		light.Parent = lamp
	end
	-- furniture (entrance strip at -z kept clear)
	local plan = FloorThemes.Plan(
		theme,
		ROOM_W,
		ROOM_D,
		{ { x0 = -6, x1 = 6, z0 = -ROOM_D / 2, z1 = -ROOM_D / 2 + 8 } },
		roomIndex
	)
	for _, p in plan do
		local size = FloorThemes.Size[p.prop]
		if size then
			local h = HEIGHT[p.prop] or 3.5
			local lift = (FloorThemes.WallHung :: any)[p.prop] or 0
			local cf = CFrame.new(origin + Vector3.new(p.x, lift + h / 2, p.z)) * CFrame.Angles(0, p.yaw, 0)
			local piece = part(model, p.prop, Vector3.new(size[1], h, size[2]), cf, colourFor(p.prop), M.SmoothPlastic)
			if p.prop == "PoolBasin" then
				piece.Color = Color3.fromRGB(70, 160, 210)
				piece.Material = M.Glass
				piece.Transparency = 0.3
			elseif p.prop == "Rug" or p.prop == "DanceFloor" then
				piece.Material = if p.prop == "DanceFloor" then M.Neon else M.Fabric
			end
		end
	end
	-- sign over the way out + exit door
	local exitDoor = part(
		model,
		"ExitDoor",
		Vector3.new(6, 9, 0.6),
		CFrame.new(origin + Vector3.new(0, 4.5, -ROOM_D / 2 + 0.2)),
		Color3.fromRGB(90, 60, 40),
		M.Wood
	)
	prompt(exitDoor, "Exit", label, "Exit", "1")
	local sign = part(
		model,
		"Sign",
		Vector3.new(14, 2, 0.2),
		CFrame.new(origin + Vector3.new(0, 11, -ROOM_D / 2 + 0.2)),
		Color3.fromRGB(20, 20, 24),
		M.SmoothPlastic
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Text = string.upper(theme.label or label)
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 220, 140)
	text.Parent = gui
	gui.Parent = sign
	model.Parent = folder
	return CFrame.lookAt(origin + Vector3.new(0, 3, -ROOM_D / 2 + 8), origin + Vector3.new(0, 3, 0))
end

local function roomFor(themeName: string): CFrame
	local cf = rooms[themeName]
	if cf then
		return cf
	end
	if themeName == "Tower" then
		cf = buildRoom("Lobby", "Tower lobby")
		-- lift panel: one button per floor
		local lobby = folder:FindFirstChild("Room_Tower lobby") :: Model
		local origin = cf.Position - Vector3.new(0, 3, -ROOM_D / 2 + 8)
		for i, floor in TOWER_FLOORS do
			local button = part(
				lobby,
				"LiftButton",
				Vector3.new(1.4, 1.4, 0.4),
				CFrame.new(origin + Vector3.new(-ROOM_W / 2 + 6 + (i - 1) * 3, 5, ROOM_D / 2 - 0.4)),
				Color3.fromRGB(200, 170, 60),
				M.Neon
			)
			prompt(
				button,
				`Floor {i * 10}`,
				FloorThemes.Themes[floor] and FloorThemes.Themes[floor].label or floor,
				"Floor",
				floor
			)
		end
	else
		cf = buildRoom(themeName, themeName)
		if table.find(TOWER_FLOORS, themeName) then
			-- floors in a tower: a lift back down too
			local model = folder:FindFirstChild(`Room_{themeName}`) :: Model
			local button = part(
				model,
				"LiftButton",
				Vector3.new(1.4, 1.4, 0.4),
				cf * CFrame.new(-8, 2, -1),
				Color3.fromRGB(200, 170, 60),
				M.Neon
			)
			prompt(button, "Lobby", "Lift", "Floor", "Tower")
		end
	end
	rooms[themeName] = cf
	return cf
end

local function moveTo(player: Player, cf: CFrame)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 5)
	end)
	character:PivotTo(cf)
end

-- Adds a door on `parent` at `cf` (door centre at ground level, LookVector out to the street).
function Interiors.AddDoor(parent: Instance, cf: CFrame, kind: string, label: string?, seed: number?)
	local themes = KIND_THEMES[kind] or KIND_THEMES.Shop
	local theme = themes[1 + ((seed or 0) % #themes)]
	local door = Instance.new("Part")
	door.Name = "Door"
	door.Anchored = true
	door.Size = Vector3.new(5, 8, 0.5)
	door.CFrame = cf * CFrame.new(0, 4, -0.3)
	door.Color = Color3.fromRGB(70, 48, 32)
	door.Material = M.Wood
	door.CanCollide = false
	door.CastShadow = false
	door.Parent = parent
	local frame = Instance.new("Part")
	frame.Name = "DoorFrame"
	frame.Anchored = true
	frame.Size = Vector3.new(6.2, 9, 0.3)
	frame.CFrame = cf * CFrame.new(0, 4.5, -0.05)
	frame.Color = Color3.fromRGB(40, 40, 44)
	frame.Material = M.Metal
	frame.CanCollide = false
	frame.CanQuery = false
	frame.CastShadow = false
	frame.Parent = parent
	prompt(door, "Enter", label or theme, "Theme", theme)
	return door
end

-- The city's saved buildings (Workspace.Nafis.City.Buildings): a door on the side facing the
-- nearest street, tower lobbies for the tall ones, apartments for the brick ones.
function Interiors.DoorCityBuildings(): number
	if not Interiors.DoorEverything then
		return 0 -- only the hideouts are enterable now (2026-11-19)
	end
	local nafis = workspace:FindFirstChild("Nafis")
	local city = nafis and nafis:FindFirstChild("City")
	local buildings = city and city:FindFirstChild("Buildings")
	if not buildings then
		return 0
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local added = 0
	for i, model in buildings:GetChildren() do
		if
			not model:IsA("Model")
			or model:FindFirstChild("Door", true)
				and model:FindFirstChild("Door", true):FindFirstChildOfClass("ProximityPrompt")
		then
			continue
		end
		local cf, size = model:GetBoundingBox()
		local centre = cf.Position
		-- facing: the nearest of the four sides to a street (city avenues run along z,
		-- cross streets along x every 200 from a 12000)
		local x, a = centre.X, -centre.Z
		local best, dir = math.huge, Vector3.new(1, 0, 0)
		local avenues = { 6155, 6415, 6675, 6935, 7195, 5845, 5585, 5325, 5065, 4805 }
		for _, ax in avenues do
			local d = math.abs(ax - x)
			if d < best then
				best, dir = d, Vector3.new(math.sign(ax - x), 0, 0)
			end
		end
		local j = math.floor((a - 12000) / 200 + 0.5)
		local sa = 12000 + j * 200
		if math.abs(sa - a) < best then
			dir = Vector3.new(0, 0, -math.sign(sa - a))
		end
		if dir.Magnitude < 0.5 then
			dir = Vector3.new(1, 0, 0)
		end
		params.FilterDescendantsInstances = { model }
		local from = centre + dir * (math.max(size.X, size.Z) + 10)
		from = Vector3.new(from.X, 4, from.Z)
		local hit = workspace:Raycast(from, -dir * (math.max(size.X, size.Z) + 10), params)
		if hit then
			local pos = Vector3.new(hit.Position.X, 1.1, hit.Position.Z) + dir * 0.4
			local kind = if size.Y > 120
				then "Tower"
				elseif string.find(model.Name, "Tenement") or string.find(model.Name, "Brownstone") then "Apartments"
				else "Shop"
			Interiors.AddDoor(model, CFrame.lookAt(pos, pos + dir), kind, nil, i)
			added += 1
		end
		if i % 200 == 0 then
			task.wait()
		end
	end
	return added
end

function Interiors.Start()
	folder = Instance.new("Folder")
	folder.Name = "Interiors"
	folder:SetAttribute("Owner", "Abdur")
	folder.Parent = workspace:FindFirstChild("Abdur")
		or (function()
			local f = Instance.new("Folder")
			f.Name = "Abdur"
			f.Parent = workspace
			return f
		end)()
	ProximityPromptService.PromptTriggered:Connect(function(pp: ProximityPrompt, player: Player)
		if not CollectionService:HasTag(pp, DOOR_TAG) then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.SeatPart or humanoid.Health <= 0 then
			return -- on foot only
		end
		local theme = pp:GetAttribute("Theme")
		local floor = pp:GetAttribute("Floor")
		if type(theme) == "string" then
			local door = pp.Parent :: BasePart
			-- step back out in front of this door later
			returnTo[player] = door.CFrame * CFrame.new(0, -1, -5)
			moveTo(player, roomFor(theme))
		elseif type(floor) == "string" then
			moveTo(player, roomFor(floor))
		elseif pp:GetAttribute("Exit") then
			local back = returnTo[player]
			if back then
				moveTo(player, CFrame.new(back.Position + Vector3.new(0, 2, 0)) * back.Rotation)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		returnTo[player] = nil
	end)
end

return Interiors
