--!strict
-- Enterable buildings for Abdur's map. 2026-11-20 (Abdur: "about 90% of the buildings
-- accessible and interactive"): every enterable building (Shared/BuildingDoors says which) has a
-- lit door with an "Enter" prompt on its street face. A door doesn't hold an interior: on foot,
-- the prompt takes you into a shared, furnished room for that building type (corner store,
-- diner, bar, gym, garage, warehouse, chapel, home, farmhouse, barn ...), built once on first
-- use and furnished from Nafis's FloorThemes plans with his Blender InteriorKit props (simple
-- part furniture for any prop the kit lacks). Lobbies (towers, hotels, malls, apartment blocks) have a lift panel to
-- themed floors. "Exit" puts you back outside the door you came in by, so a door is never a
-- shortcut across the map. Rooms stand underground west of the beltway (y -260), out of sight;
-- the server streams a room in before moving you. Any number of players share a room.
-- Wanted players can't be on foot (PlayerCars won't let you out during a chase), and a door
-- refuses them anyway, so a door is no escape from the police; the drive-in hideouts
-- (Server/Hideouts) are the places to hide.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildingDoors = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("BuildingDoors"))
local Contract = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Contract"))
local FloorThemes = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("FloorThemes"))
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))

local eventRemote =
	ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Remotes"):WaitForChild(Names.Remotes.Event) :: RemoteEvent
local REFUSED_COOLDOWN = 4 -- seconds between "lose the cops first" banners per player
local lastRefused: { [Player]: number } = {}

local Interiors = {}

local ROOM_W, ROOM_D, ROOM_H = 76, 56, 16 -- standard room (themes may ask for a smaller one)
local SLOT = 110 -- rooms stand in a row, this far apart
local BASE = Vector3.new(-14000, -260, 0)
local DOOR_TAG = "AbdurDoor"
local DOOR_RANGE = 12 -- prompt range at street doors (roomy for phones)
local LIFT_RANGE = 5 -- lift buttons sit 3 apart: only the nearest shows
local M = Enum.Material

Interiors.DoorEverything = true -- false: DoorCityBuildings leaves the city's saved buildings shut

type Built = { spawn: CFrame, arrivals: number }
local rooms: { [string]: Built } = {} -- room key -> where to stand inside
local roomIndex = 0
local returnTo: { [Player]: CFrame } = {} -- outside the street door you came in by
local lobbyOf: { [Player]: string } = {} -- the lobby your lift goes back down to
local folder: Folder

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function prompt(parent: Instance, action: string, object: string, key: string, value: string, range: number?)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = 0.2
	pp.MaxActivationDistance = range or 10
	pp.RequiresLineOfSight = false
	pp.ClickablePrompt = true -- tap on phones
	pp:SetAttribute(key, value)
	pp.Parent = parent
	CollectionService:AddTag(pp, DOOR_TAG)
	return pp
end

local function rgb(c: { number }?, fallback: Color3): Color3
	return if c then Color3.fromRGB(c[1], c[2], c[3]) else fallback
end

local function themeOf(name: string): any
	return BuildingDoors.Themes[name] or FloorThemes.Themes[name] or FloorThemes.Themes.Lobby
end

-- Nafis's Blender furniture (Assets/Nafis/InteriorKit/<Prop>, tools/roblox/SetupInteriorAndZoneKits),
-- or nil while it isn't imported (rooms then use the part furniture below).
local function kitProp(name: string): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for _, step in { "Nafis", "InteriorKit", name } do
		node = node and node:FindFirstChild(step)
	end
	return if node and node:IsA("Model") then node else nil
end

-- Part furniture heights by prop name (the footprints come from FloorThemes.Size).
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
	Nightstand = 2.2,
	Wardrobe = 7,
	Kitchen = 3.4,
	Fridge = 6.5,
	DiningSet = 3,
	Rug = 0.1,
	FloorLamp = 6,
	Bookshelf = 7.5,
	BarCounter = 3.8,
	BarStool = 2.6,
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
	CementBags = 3,
	BeamStack = 2.5,
}

local function colourFor(prop: string): Color3
	local h = 0
	for i = 1, #prop do
		h = (h * 31 + string.byte(prop, i)) % 997
	end
	return Color3.fromHSV((h % 360) / 360, 0.35, 0.55 + (h % 30) / 100)
end

-- One furnished room for theme `themeName`, with an exit door at -z and, for lobbies, a lift
-- panel beside it (`lift`: theme names, or {"<back>"} for the button back down). Returns where
-- to stand inside (by the door, facing in).
local function buildRoom(key: string, themeName: string, label: string, lift: { string }?): CFrame
	roomIndex += 1
	local theme = themeOf(themeName)
	local w = theme.room and theme.room[1] or ROOM_W
	local d = theme.room and theme.room[2] or ROOM_D
	local origin = BASE + Vector3.new(0, 0, -roomIndex * SLOT)
	local model = Instance.new("Model")
	model.Name = `Room_{key}`
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	part(
		model,
		"Floor",
		Vector3.new(w + 2, 1, d + 2),
		CFrame.new(origin + Vector3.new(0, -0.5, 0)),
		rgb(theme.floor, Color3.fromRGB(150, 130, 110)),
		M.WoodPlanks
	)
	part(
		model,
		"Ceiling",
		Vector3.new(w + 2, 1, d + 2),
		CFrame.new(origin + Vector3.new(0, ROOM_H + 0.5, 0)),
		Color3.fromRGB(235, 232, 225),
		M.SmoothPlastic
	)
	local wall = rgb(theme.walls, Color3.fromRGB(215, 205, 190))
	for _, s in { -1, 1 } do
		part(
			model,
			"Wall",
			Vector3.new(1, ROOM_H, d + 2),
			CFrame.new(origin + Vector3.new(s * (w / 2 + 0.5), ROOM_H / 2, 0)),
			wall,
			M.Plaster
		)
		part(
			model,
			"Wall",
			Vector3.new(w + 2, ROOM_H, 1),
			CFrame.new(origin + Vector3.new(0, ROOM_H / 2, s * (d / 2 + 0.5))),
			wall,
			M.Plaster
		)
	end
	-- lights
	local c = theme.light or { 255, 236, 205 }
	for _, x in { -w / 4, w / 4 } do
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
		light.Color = Color3.fromRGB(c[1], c[2], c[3])
		light.Parent = lamp
	end
	-- furniture (entrance strip and lift panel at -z kept clear)
	local liftEnd = if lift then 8 + #lift * 3 else 6
	local keepOut = { { x0 = -6, x1 = liftEnd, z0 = -d / 2, z1 = -d / 2 + 8 } }
	local plan = FloorThemes.Plan(theme, w, d, keepOut :: any, roomIndex)
	local tint = theme.tint or {}
	for _, p in plan do
		local size = FloorThemes.Size[p.prop]
		local template = kitProp(p.prop)
		if template then
			-- Nafis's Blender prop (same footprint as FloorThemes.Size, pivot at its bottom centre)
			local raise = (FloorThemes.WallHung :: any)[p.prop] or 0
			local piece = template:Clone()
			piece:PivotTo(CFrame.new(origin + Vector3.new(p.x, raise, p.z)) * CFrame.Angles(0, p.yaw, 0))
			for _, bit in piece:GetDescendants() do
				if bit:IsA("BasePart") then
					bit.Anchored = true
					bit.CanTouch = false
				end
			end
			piece.Parent = model
		elseif size then
			local h = HEIGHT[p.prop] or 3.5
			local raise = (FloorThemes.WallHung :: any)[p.prop] or 0
			local cf = CFrame.new(origin + Vector3.new(p.x, raise + h / 2, p.z)) * CFrame.Angles(0, p.yaw, 0)
			local piece = part(
				model,
				p.prop,
				Vector3.new(size[1], h, size[2]),
				cf,
				rgb(tint[p.prop], colourFor(p.prop)),
				M.SmoothPlastic
			)
			if p.prop == "PoolBasin" then
				piece.Color = Color3.fromRGB(70, 160, 210)
				piece.Material = M.Glass
				piece.Transparency = 0.3
			elseif p.prop == "Rug" or p.prop == "DanceFloor" then
				piece.Material = if p.prop == "DanceFloor" then M.Neon else M.Fabric
			end
		end
	end
	-- exit door + sign over it
	local exitDoor = part(
		model,
		"ExitDoor",
		Vector3.new(6, 9, 0.6),
		CFrame.new(origin + Vector3.new(0, 4.5, -d / 2 + 0.2)),
		Color3.fromRGB(90, 60, 40),
		M.Wood
	)
	prompt(exitDoor, "Exit", "Street", "Exit", "1", 8)
	local sign = part(
		model,
		"Sign",
		Vector3.new(14, 2, 0.2),
		CFrame.new(origin + Vector3.new(0, 11, -d / 2 + 0.2)),
		Color3.fromRGB(20, 20, 24),
		M.SmoothPlastic
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	-- the default fixed 800x600 canvas squashed the text flat on this 14 x 2 sign
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Text = string.upper(label)
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 220, 140)
	text.Parent = gui
	gui.Parent = sign
	-- lift panel: a steel plate beside the exit, one lit button per floor
	if lift then
		part(
			model,
			"LiftPanel",
			Vector3.new(#lift * 3 + 1, 7, 0.3),
			CFrame.new(origin + Vector3.new(7.5 + #lift * 1.5, 4.5, -d / 2 + 0.15)),
			Color3.fromRGB(150, 152, 158),
			M.DiamondPlate
		)
		for i, floor in lift do
			local button = part(
				model,
				"LiftButton",
				Vector3.new(1.4, 1.4, 0.4),
				CFrame.new(origin + Vector3.new(8 + (i - 1) * 3 + 1.5, 4.5, -d / 2 + 0.4)),
				Color3.fromRGB(230, 190, 70),
				M.Neon
			)
			if floor == "<back>" then
				prompt(button, "Lift down", "Lobby", "Floor", "<back>", LIFT_RANGE)
			else
				prompt(button, `Lift: floor {i * 10}`, themeOf(floor).label or floor, "Floor", floor, LIFT_RANGE)
			end
		end
	end
	model.Parent = folder
	return CFrame.lookAt(origin + Vector3.new(0, 3, -d / 2 + 8), origin + Vector3.new(0, 3, 0))
end

-- Room `key`: a room id (BuildingDoors.Rooms) or "floor:<theme>" for a lift floor.
local function roomFor(key: string): Built?
	local built = rooms[key]
	if built then
		return built
	end
	local spawn: CFrame
	local floorTheme = string.match(key, "^floor:(.+)$")
	if floorTheme then
		spawn = buildRoom(key, floorTheme, themeOf(floorTheme).label or floorTheme, { "<back>" })
	else
		local room = BuildingDoors.Rooms[key]
		if not room then
			return nil
		end
		spawn = buildRoom(key, room.theme, room.label, room.floors)
	end
	built = { spawn = spawn, arrivals = 0 }
	rooms[key] = built
	return built
end

local function moveTo(player: Player, cf: CFrame)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root then
		return
	end
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 5)
	end)
	character:PivotTo(cf)
end

local function enter(player: Player, key: string)
	local built = roomFor(key)
	if not built then
		return
	end
	built.arrivals += 1
	moveTo(player, built.spawn * CFrame.new(BuildingDoors.ArrivalOffset(built.arrivals), 0, 0))
end

-- Adds a lit door to room `room` (a BuildingDoors room id) on `parent` at `cf`: door centre at
-- ground level, LookVector out to the street.
function Interiors.AddDoor(parent: Instance, cf: CFrame, room: string, label: string?): BasePart?
	-- a shop sign on the building says what is behind the door
	local texts = {}
	for _, d in parent:GetDescendants() do
		if d:IsA("TextLabel") and d.Text ~= "" then
			table.insert(texts, d.Text)
		end
	end
	room = BuildingDoors.RoomForSigns(texts) or room
	local spec = BuildingDoors.Rooms[room]
	if not spec then
		return nil
	end
	local door = Instance.new("Part")
	door.Name = "Door"
	door.Anchored = true
	door.Size = Vector3.new(5, 8, 0.5)
	door.CFrame = cf * CFrame.new(0, 4, -0.3)
	door.Color = Color3.fromRGB(70, 48, 32)
	door.Material = M.Wood
	door.CanCollide = false
	door.CanTouch = false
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
	frame.CanTouch = false
	frame.CastShadow = false
	frame.Parent = parent
	-- a warm lamp over the door (neon: glows at night, no light source to pay for)
	local lamp = Instance.new("Part")
	lamp.Name = "DoorLamp"
	lamp.Anchored = true
	lamp.Size = Vector3.new(3, 0.4, 0.7)
	lamp.CFrame = cf * CFrame.new(0, 9.4, -0.4)
	lamp.Color = Color3.fromRGB(255, 205, 130)
	lamp.Material = M.Neon
	lamp.CanCollide = false
	lamp.CanQuery = false
	lamp.CanTouch = false
	lamp.CastShadow = false
	lamp.Parent = parent
	prompt(door, "Enter", label or spec.label, "Room", room, DOOR_RANGE)
	return door
end

-- Door for a building whose street side is unknown (the city's saved buildings, Nafis's Skyline
-- towers): cast in from `dir` (unit, flat) at door height and put the door where it hits.
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include
local function doorFromOutside(model: Model, dir: Vector3, room: string): boolean
	local cf, size = model:GetBoundingBox()
	local ground = cf.Position.Y - size.Y / 2
	local reach = math.max(size.X, size.Z) + 10
	castParams.FilterDescendantsInstances = { model }
	local from = Vector3.new(cf.Position.X, ground + 4, cf.Position.Z) + dir * reach
	local hit = workspace:Raycast(from, -dir * reach, castParams)
	if not hit then
		return false
	end
	local pos = Vector3.new(hit.Position.X, ground, hit.Position.Z) + dir * 0.05
	return Interiors.AddDoor(model, CFrame.lookAt(pos, pos + dir), room) ~= nil
end

-- The city's saved buildings (Workspace.Nafis.City.Buildings): a door on the side facing the
-- nearest street, tower lobbies for the tall ones, apartments for the brick ones. Nafis's Skyline
-- supertalls: a tower lobby door on the side facing the middle of the beltway.
function Interiors.DoorCityBuildings(): number
	if not Interiors.DoorEverything then
		return 0
	end
	local nafis = workspace:FindFirstChild("Nafis")
	local city = nafis and nafis:FindFirstChild("City")
	local buildings = city and city:FindFirstChild("Buildings")
	local added = 0
	if buildings then
		for i, model in buildings:GetChildren() do
			if not model:IsA("Model") or model:FindFirstChild("Door", true) then
				continue
			end
			local box, size = model:GetBoundingBox()
			local centre = box.Position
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
			local kind = if size.Y > 120
				then "Tower"
				elseif string.find(model.Name, "Tenement") or string.find(model.Name, "Brownstone") then "Apartments"
				else "Shop"
			local room = BuildingDoors.RoomFor(kind, i)
			if room and doorFromOutside(model, dir, room) then
				added += 1
			end
			if i % 200 == 0 then
				task.wait()
			end
		end
	end
	local skyline = nafis and nafis:FindFirstChild("Skyline")
	if skyline then
		for _, model in skyline:GetChildren() do
			if model:IsA("Model") and not model:FindFirstChild("Door", true) then
				local p = model:GetPivot().Position
				local toMiddle = Vector3.new(6000 - p.X, 0, -15000 - p.Z)
				local dir = if math.abs(toMiddle.X) > math.abs(toMiddle.Z)
					then Vector3.new(math.sign(toMiddle.X), 0, 0)
					else Vector3.new(0, 0, math.sign(toMiddle.Z))
				if doorFromOutside(model, dir, BuildingDoors.RoomFor("Skyline") or "Tower") then
					added += 1
				end
			end
		end
	end
	return added
end

-- Office tower lifts (Nafis/Server/OfficeTower): the three floors of a pad share one spot and one
-- key, and Roblox shows only one prompt per key, so two floors could never be picked. Give each
-- its own key and row.
local LIFT_KEYS = {
	{ Enum.KeyCode.E, Enum.KeyCode.ButtonX },
	{ Enum.KeyCode.R, Enum.KeyCode.ButtonY },
	{ Enum.KeyCode.F, Enum.KeyCode.ButtonB },
}
local function sortLifts()
	local tower = workspace:WaitForChild("OfficeTower", 120)
	if not tower then
		return
	end
	task.wait(1)
	for _, pad in tower:GetChildren() do
		if string.find(pad.Name, "^ElevatorPad_") then
			local row = 0
			for _, pp in pad:GetChildren() do
				if pp:IsA("ProximityPrompt") and row < #LIFT_KEYS then
					row += 1
					pp.KeyboardKeyCode, pp.GamepadKeyCode = LIFT_KEYS[row][1], LIFT_KEYS[row][2]
					pp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
					pp.UIOffset = Vector2.new(0, (row - 2) * 84)
				end
			end
		end
	end
end

function Interiors.Start()
	task.spawn(sortLifts)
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
		local room = pp:GetAttribute("Room")
		local floor = pp:GetAttribute("Floor")
		if type(room) == "string" then
			if Contract.IsWanted(player) then
				-- no ducking out of a chase through a door; say why (Client/Events banner)
				local now = os.clock()
				if now - (lastRefused[player] or -math.huge) >= REFUSED_COOLDOWN then
					lastRefused[player] = now
					eventRemote:FireClient(player, "DoorWanted")
				end
				return
			end
			local door = pp.Parent :: BasePart
			-- step back out in front of this door later
			returnTo[player] = door.CFrame * CFrame.new(0, -1, -5)
			lobbyOf[player] = room
			enter(player, room)
		elseif floor == "<back>" then
			local lobby = lobbyOf[player]
			if lobby and BuildingDoors.Rooms[lobby] then
				enter(player, lobby)
			end
		elseif type(floor) == "string" then
			enter(player, `floor:{floor}`)
		elseif pp:GetAttribute("Exit") then
			local back = returnTo[player]
			returnTo[player] = nil
			if back then
				moveTo(player, CFrame.new(back.Position + Vector3.new(0, 2, 0)) * back.Rotation)
			else
				player:LoadCharacter() -- no door on record (rejoined inside?): respawn
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		returnTo[player] = nil
		lobbyOf[player] = nil
		lastRefused[player] = nil
	end)
end

return Interiors
