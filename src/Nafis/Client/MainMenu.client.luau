--!strict
-- Interactive 3D main menu. After the loading screen (ReplicatedFirst/LoadingScreen sets
-- "Loaded"), while the server keeps the player "InMenu" (Server/Menu): your avatar stands
-- beside your selected car (its real paint) in the showroom (Client/MenuShowroom), and behind the UI the
-- camera tours the map in slow cinematic shots (Client/MenuBackdrop: skyline, beltway,
-- farmland, your car, tunnel, streets, interchange). The menu's colours follow the time of day
-- (day / evening / night, Server/DayNight). PLAY dips to black and hands over to the server, which spawns
-- the car; a first-time player gets the LocalPlayer attribute "TutorialRequested" for
-- Abdur's tutorial. Esc / the MENU button during a run (outside chases) comes back here.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Garage = require(ReplicatedStorage.Shared.Garage)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local MenuBackdrop = require(script.Parent:WaitForChild("MenuBackdrop"))
local MenuShowroom = require(script.Parent:WaitForChild("MenuShowroom"))

local player = Players.LocalPlayer
local menuRemote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Menu") :: RemoteEvent

type Theme = { accent: Color3, name: string }
local THEMES: { [string]: Theme } = {
	Day = { accent = Color3.fromRGB(70, 160, 255), name = "DAY" },
	Evening = { accent = Color3.fromRGB(255, 140, 50), name = "GOLDEN HOUR" },
	Night = { accent = Color3.fromRGB(255, 60, 170), name = "NIGHT" },
}

local function themeNow(): Theme
	local clock = Lighting.ClockTime
	if Lighting:GetAttribute("IsNight") then
		return THEMES.Night
	elseif clock >= 16.5 or clock < 7.5 then
		return THEMES.Evening
	end
	return THEMES.Day
end

local showcase: Model? = nil
local gui: ScreenGui? = nil
local backdropOn = false
local closing = false

local function carCFrame(): CFrame
	return MenuShowroom.CarCFrame()
end

-- A local, anchored copy of the selected car's model, painted like the real one.
local function buildShowcase(state: any)
	if showcase then
		showcase:Destroy()
		showcase = nil
	end
	local id = state and state.Selected or CarConfig.DefaultVehicle
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Nafis")
	folder = folder and folder:FindFirstChild("Vehicles")
	local template = folder and folder:FindFirstChild(CarConfig.SkinFor(id))
	if not template or not template:IsA("Model") then
		return
	end
	local color: Color3 = CarConfig.PlayerColors[(player.UserId % #CarConfig.PlayerColors) + 1]
	if state then
		for _, car in state.Cars do
			if car.Id == id and car.Paint > 0 and state.Paints[car.Paint] then
				color = state.Paints[car.Paint]
			end
		end
	end
	local model = template:Clone()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			if part.Name == "Body" or part.Name == "Roof" or part.Name == "Mirrors" then
				part.Color = color
			elseif part.Name == "Headlights" or part.Name == "Taillights" then
				part.Material = Enum.Material.Neon
			end
		end
	end
	local box, size = model:GetBoundingBox()
	local bottom = box * CFrame.new(0, -size.Y / 2, 0)
	model:PivotTo(carCFrame() * bottom:Inverse() * model:GetPivot())
	model.Name = "MenuShowcase"
	model.Parent = workspace
	showcase = model
end

-- The avatar stands by the car's front corner facing the camera, feet on the showroom floor,
-- anchored while the menu is up.
local function placeAvatar(on: boolean)
	local character = player.Character
	-- lihfolk-ignore: findfirstchild-chain (guarded by `character and` and checked below)
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not character then
		return
	end
	if on then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		-- Root height above the feet: R6 torsos sit on 2-stud legs; R15 uses HipHeight
		-- (which already includes the avatar's scale).
		local rootHeight = if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15
			then humanoid.HipHeight + root.Size.Y / 2
			else 3
		local spot = (carCFrame() * CFrame.new(-6, 0, -2)).Position
		local feet = Vector3.new(spot.X, MenuShowroom.FloorY(spot.X, spot.Z), spot.Z)
		local position = feet + Vector3.new(0, rootHeight, 0)
		character:PivotTo(CFrame.lookAt(position, position + MenuShowroom.ViewDirection))
		root.Anchored = true
	else
		root.Anchored = false
	end
end

-- Layout follows the Figma design "Highway Race - Loading & Menu" (Main Menu / Day,
-- Night): a 1920x1080 canvas mapped onto a 16:9 frame, so px() takes Figma pixels.
local CANVAS = Vector2.new(1920, 1080)
local WHITE = Color3.new(1, 1, 1)
local PANEL = Color3.fromRGB(10, 10, 20)
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local TIER_NAMES = { "STARTER", "ENTRY", "PERFORMANCE", "SUPER", "HYPER" } -- new roster tiers 1..5

local function px(x: number, y: number): UDim2
	return UDim2.fromScale(x / CANVAS.X, y / CANVAS.Y)
end

local function font(weight: Enum.FontWeight, italic: boolean?): Font
	return Font.new(MONTSERRAT, weight, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function box(parent: Instance, x: number, y: number, w: number, h: number, alpha: number): Frame
	local f = Instance.new("Frame")
	f.Position = px(x, y)
	f.Size = px(w, h)
	f.BackgroundColor3 = PANEL
	f.BackgroundTransparency = 1 - alpha
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function label(
	parent: Instance,
	t: string,
	x: number,
	y: number,
	w: number,
	h: number,
	weight: Enum.FontWeight,
	color: Color3,
	align: Enum.TextXAlignment?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = px(x, y)
	l.Size = px(w, h)
	l.FontFace = font(weight)
	l.Text = t
	l.TextColor3 = color
	l.TextScaled = true
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

-- Accent pairs per theme: PLAY gradient, logo "RACE", stat bars.
local function accents(theme: Theme): (Color3, Color3)
	if theme == THEMES.Night then
		return Color3.fromRGB(255, 61, 110), Color3.fromRGB(255, 122, 61)
	end
	return Color3.fromRGB(255, 90, 46), Color3.fromRGB(255, 176, 61)
end

local function gradient(parent: Instance, a: Color3, b: Color3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Parent = parent
end

local closeMenu: (spawnId: string?) -> ()
local teardown: () -> ()

-- Spawn picker (Abdur 2026-11-27: "make it a option before the player gets spawned in with
-- their car"). PLAY asks Client/MapGui for a spawn with the LocalPlayer attribute "SpawnPick";
-- the map answers in "SpawnPicked" (a spawn point id, or "" for BACK) and clears "SpawnPick".
-- If the map can't open (its data hasn't arrived), PLAY goes on to the default lobby.
-- Returns the id, nil for the default, or false to stay in the menu.
local picking = false
local function chooseSpawn(): string | false | nil
	player:SetAttribute("SpawnPicked", nil)
	player:SetAttribute("SpawnPick", true)
	local deadline = os.clock() + 2
	while player:GetAttribute("SpawnPick") do
		if not player:GetAttribute("SpawnPickerOpen") and os.clock() > deadline then
			player:SetAttribute("SpawnPick", nil)
			return nil
		end
		if not player:GetAttribute("InMenu") then
			player:SetAttribute("SpawnPick", nil)
			return false
		end
		task.wait(0.05)
	end
	local picked = player:GetAttribute("SpawnPicked")
	return if type(picked) == "string" and picked ~= "" then picked else false
end

-- Abdur's Garage / Career / Settings panels open on keys G / J / P; from the menu they're
-- asked for with the LocalPlayer attribute "OpenPanel" (cleared again right after).
local function openPanel(name: string)
	player:SetAttribute("OpenPanel", name)
	task.delay(0.1, function()
		if player:GetAttribute("OpenPanel") == name then
			player:SetAttribute("OpenPanel", nil)
		end
	end)
end

local function cycleCar(state: any, step: number)
	if not state then
		return
	end
	local owned = {}
	local current = 1
	for _, car in state.Cars do
		if car.Owned then
			table.insert(owned, car.Id)
			if car.Id == state.Selected then
				current = #owned
			end
		end
	end
	if #owned > 1 then
		local nextId = owned[(current - 1 + step) % #owned + 1]
		task.spawn(Garage.Select, nextId) -- Garage.Changed rebuilds the showcase and card
	end
end

local function buildUi(state: any)
	if gui then
		gui:Destroy()
	end
	local theme = themeNow()
	local accentA, accentB = accents(theme)
	local screen = Instance.new("ScreenGui")
	screen.Name = "MainMenu"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 40

	-- 16:9 canvas centred on screen; the 3D scene shows through around it.
	local root = Instance.new("Frame")
	root.Name = "Canvas"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = screen
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = CANVAS.X / CANVAS.Y
	ratio.Parent = root

	-- Left column: logo and buttons.
	local side = Instance.new("Frame")
	side.Name = "Side"
	side.BackgroundTransparency = 1
	side.Size = UDim2.fromScale(1, 1)
	side.Parent = root
	-- Game name "Untitled Highway" (Abdur 2026-11-16).
	local logo = label(side, "UNTITLED", 70, 210, 520, 90, Enum.FontWeight.Heavy, WHITE)
	logo.FontFace = font(Enum.FontWeight.Heavy, true)
	local highway = label(side, "HIGHWAY", 70, 290, 520, 90, Enum.FontWeight.Heavy, accentA)
	highway.FontFace = font(Enum.FontWeight.Heavy, true)

	local function menuButton(t: string, hint: string?, y: number, h: number, primary: boolean): TextButton
		local b = Instance.new("TextButton")
		b.Position = px(70, y)
		b.Size = px(560, h)
		b.BackgroundColor3 = if primary then WHITE else PANEL
		b.BackgroundTransparency = if primary then 0 else 0.6
		b.AutoButtonColor = true
		b.Text = ""
		b.Parent = side
		corner(b, UDim.new(0, 16))
		if primary then
			gradient(b, accentA, accentB)
		else
			local stroke = Instance.new("UIStroke")
			stroke.Color = WHITE
			stroke.Transparency = 0.85
			stroke.Thickness = 2
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = b
		end
		local text = label(b, t, 0, 0, 0, 0, Enum.FontWeight.ExtraBold, WHITE)
		text.Position = UDim2.fromScale(0.06, 0.24)
		text.Size = UDim2.fromScale(0.6, 0.52)
		if hint then
			local small = label(b, hint, 0, 0, 0, 0, Enum.FontWeight.SemiBold, WHITE, Enum.TextXAlignment.Right)
			small.Position = UDim2.fromScale(0.5, 0.38)
			small.Size = UDim2.fromScale(0.44, 0.24)
			small.TextTransparency = 0.3
		end
		return b
	end

	-- New players start with cash and no car (CarConfig.StartingCash): PLAY sends them to
	-- the Garage to buy one first.
	local hasCar = false
	if state then
		for _, car in state.Cars do
			hasCar = hasCar or car.Owned
		end
	end
	local play = menuButton(if hasCar or not state then "PLAY" else "BUY YOUR FIRST CAR", nil, 420, 118, true)
	play.MouseButton1Click:Connect(function()
		if state and not hasCar then
			openPanel("Garage")
			return
		end
		if picking or closing then
			return
		end
		picking = true
		local spawnId = chooseSpawn()
		picking = false
		if spawnId ~= false then
			closeMenu(spawnId)
		end
	end)
	local garage = menuButton("GARAGE", "Upgrades · Paint", 560, 86, false)
	garage.MouseButton1Click:Connect(function()
		openPanel("Garage")
	end)
	local owned, total = 0, 0
	if state then
		for _, car in state.Cars do
			total += 1
			owned += if car.Owned then 1 else 0
		end
	end
	local cars = menuButton("CAREER", `{owned}/{total} cars`, 668, 86, false)
	cars.MouseButton1Click:Connect(function()
		openPanel("Career")
	end)
	local settings = menuButton("SETTINGS", nil, 776, 86, false)
	settings.MouseButton1Click:Connect(function()
		openPanel("Settings")
	end)
	-- Robux store (Client/Store).
	local storeButton = menuButton("STORE", "VIP · Cash · Keys", 884, 64, false) -- clears the shot title below
	storeButton.MouseButton1Click:Connect(function()
		openPanel("Store")
	end)

	-- Top bar: player chip and cash.
	local chip = box(root, 700, 60, 420, 70, 0.35)
	corner(chip, UDim.new(0.5, 0))
	local avatar = Instance.new("ImageLabel")
	avatar.Position = UDim2.fromScale(0.03, 0.13)
	avatar.Size = UDim2.fromScale(0.124, 0.74)
	avatar.BackgroundColor3 = accentB
	avatar.Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`
	avatar.Parent = chip
	corner(avatar, UDim.new(0.5, 0))
	local chipText = label(chip, player.DisplayName, 0, 0, 0, 0, Enum.FontWeight.Bold, WHITE)
	chipText.Position = UDim2.fromScale(0.2, 0.3)
	chipText.Size = UDim2.fromScale(0.75, 0.4)
	if state then
		local cash = box(root, 1530, 60, 320, 70, 0.45)
		corner(cash, UDim.new(0.5, 0))
		local cashText = label(cash, `$ {state.Cash}`, 0, 0, 0, 0, Enum.FontWeight.Heavy, WHITE)
		cashText.Position = UDim2.fromScale(0.1, 0.22)
		cashText.Size = UDim2.fromScale(0.8, 0.56)
		cashText.TextXAlignment = Enum.TextXAlignment.Center
		cashText.TextColor3 = Color3.fromRGB(95, 224, 138)
	end

	-- Right card: the selected car.
	local selected = nil
	local maxSpeed, maxAccel = 1, 1
	if state then
		for _, car in state.Cars do
			maxSpeed = math.max(maxSpeed, car.MaxSpeedMph)
			maxAccel = math.max(maxAccel, car.AccelMph)
			if car.Id == state.Selected then
				selected = car
			end
		end
	end
	if selected then
		local card = box(root, 1470, 200, 380, 470, 0.5)
		corner(card, UDim.new(0, 22))
		local function cardLabel(t: string, y: number, h: number, weight: Enum.FontWeight, color: Color3): TextLabel
			local l = label(card, t, 0, 0, 0, 0, weight, color)
			l.Position = UDim2.fromScale(0.08, y / 470)
			l.Size = UDim2.fromScale(0.84, h / 470)
			return l
		end
		local tier = Instance.new("TextLabel")
		tier.Position = UDim2.fromScale(0.08, 30 / 470)
		tier.Size = UDim2.fromScale(0.5, 30 / 470)
		tier.BackgroundColor3 = accentB
		tier.FontFace = font(Enum.FontWeight.ExtraBold)
		local stars = tonumber((selected :: any).Stars) or 0
		tier.Text = `TIER {selected.Tier} · {TIER_NAMES[selected.Tier] or ""}`
			.. (if stars > 0 then `  ·  {string.rep("★", stars)}{string.rep("☆", 7 - stars)}` else "")
		tier.TextColor3 = Color3.fromRGB(26, 16, 32)
		tier.TextScaled = true
		tier.Parent = card
		corner(tier, UDim.new(0, 8))
		cardLabel(selected.DisplayName, 74, 48, Enum.FontWeight.Heavy, WHITE)
		cardLabel(`{selected.Engine} · straight-piped`, 124, 24, Enum.FontWeight.Medium, WHITE).TextTransparency = 0.2
		local stats = {
			{ `Top speed  ·  {selected.MaxSpeedMph} mph`, selected.MaxSpeedMph / maxSpeed },
			{ "Acceleration", selected.AccelMph / maxAccel },
			{ "Handling", selected.Handling / 100 },
			{ "Armor", selected.Armor / 80 },
		}
		for i, stat in stats do
			local y = 170 + (i - 1) * 56
			cardLabel(stat[1] :: string, y, 22, Enum.FontWeight.Bold, WHITE)
			local track = Instance.new("Frame")
			track.Position = UDim2.fromScale(0.08, (y + 28) / 470)
			track.Size = UDim2.fromScale(0.84, 10 / 470)
			track.BackgroundColor3 = WHITE
			track.BackgroundTransparency = 0.85
			track.BorderSizePixel = 0
			track.Parent = card
			corner(track, UDim.new(0.5, 0))
			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(math.clamp(stat[2] :: number, 0.04, 1), 1)
			fill.BackgroundColor3 = WHITE
			fill.BorderSizePixel = 0
			fill.Parent = track
			corner(fill, UDim.new(0.5, 0))
			gradient(fill, accentA, accentB)
		end
		for i, step in { -1, 1 } do
			local arrow = Instance.new("TextButton")
			arrow.Position = UDim2.fromScale(0.08 + (i - 1) * 0.44, 396 / 470)
			arrow.Size = UDim2.fromScale(0.4, 58 / 470)
			arrow.BackgroundColor3 = WHITE
			arrow.BackgroundTransparency = 0.9
			arrow.FontFace = font(Enum.FontWeight.Heavy)
			arrow.Text = if step < 0 then "‹" else "›"
			arrow.TextColor3 = WHITE
			arrow.TextScaled = true
			arrow.Parent = card
			corner(arrow, UDim.new(0, 12))
			arrow.MouseButton1Click:Connect(function()
				cycleCar(state, step)
			end)
		end
	end

	-- Last run (Abdur's run summary sets the LocalPlayer attribute "LastRun").
	local lastRun = box(root, 1470, 690, 380, 92, 0.45)
	corner(lastRun, UDim.new(0, 18))
	local lastTitle = label(lastRun, "LAST RUN", 0, 0, 0, 0, Enum.FontWeight.ExtraBold, accentB)
	lastTitle.Position = UDim2.fromScale(0.08, 0.14)
	lastTitle.Size = UDim2.fromScale(0.84, 0.26)
	local lastText = label(lastRun, "", 0, 0, 0, 0, Enum.FontWeight.SemiBold, WHITE)
	lastText.Position = UDim2.fromScale(0.08, 0.48)
	lastText.Size = UDim2.fromScale(0.84, 0.32)
	local function showLastRun()
		local value = player:GetAttribute("LastRun")
		lastRun.Visible = type(value) == "string" and value ~= ""
		lastText.Text = if type(value) == "string" then value else ""
	end
	showLastRun()
	local lastConn = player:GetAttributeChangedSignal("LastRun"):Connect(showLastRun)
	screen.Destroying:Connect(function()
		lastConn:Disconnect()
	end)

	-- Bottom: time of day and orbit hint.
	local time = box(root, 700, 920, 380, 64, 0.35)
	corner(time, UDim.new(0.5, 0))
	local rain = if Lighting:GetAttribute("Rain") then " · RAIN" else ""
	local timeText = label(time, `{theme.name}{rain}`, 0, 0, 0, 0, Enum.FontWeight.Bold, WHITE)
	timeText.Position = UDim2.fromScale(0.07, 0.22)
	timeText.Size = UDim2.fromScale(0.86, 0.56)
	timeText.TextXAlignment = Enum.TextXAlignment.Center
	label(
		root,
		"G Garage · J Career · P Settings",
		1450,
		950,
		400,
		24,
		Enum.FontWeight.Medium,
		WHITE,
		Enum.TextXAlignment.Right
	).TextTransparency =
		0.3

	-- Slide the column in from the left.
	side.Position = UDim2.fromScale(-0.4, 0)
	TweenService:Create(side, TweenInfo.new(0.6, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(0, 0) }):Play()
	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
end

local function openMenu()
	local ok, state = pcall(Garage.Get)
	state = if ok then state else nil
	MenuShowroom.Build((accents(themeNow())))
	buildShowcase(state)
	buildUi(state)
	placeAvatar(true)
	if not backdropOn then
		backdropOn = true
		MenuBackdrop.Start(function(): CFrame?
			return if showcase then carCFrame() else nil
		end, (accents(themeNow())))
	end
end

closeMenu = function(spawnId: string?)
	if not player:GetAttribute("InMenu") or closing then
		return
	end
	closing = true
	-- Slide the buttons out and dip to black, then hand over. The black cover stays up
	-- until Client/LobbyFade (server "SpawnFade") takes over, so the menu spot never shows.
	local cover = Instance.new("ScreenGui")
	cover.Name = "MenuHandover"
	cover.IgnoreGuiInset = true
	cover.ResetOnSpawn = false
	cover.DisplayOrder = 60
	local black = Instance.new("Frame")
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 1
	black.BorderSizePixel = 0
	black.Parent = cover
	cover.Parent = player:WaitForChild("PlayerGui")
	local side = gui and gui:FindFirstChild("Side", true)
	if side and side:IsA("Frame") then
		TweenService:Create(side, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(-0.45, 0),
		}):Play()
	end
	TweenService:Create(black, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { BackgroundTransparency = 0 }):Play()
	task.wait(0.5)
	closing = false
	local fadeConn: RBXScriptConnection? = nil
	fadeConn = player:GetAttributeChangedSignal("SpawnFade"):Connect(function()
		if fadeConn then
			fadeConn:Disconnect()
		end
		task.wait(0.1)
		cover:Destroy()
	end)
	task.delay(4, function()
		if fadeConn then
			fadeConn:Disconnect()
		end
		if cover.Parent then
			TweenService:Create(black, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
			task.wait(0.6)
			cover:Destroy()
		end
		-- The server can drop "Play" (Server/Menu rate-limits menu changes to one a second,
		-- e.g. PLAY right after Esc -> menu). Still in the menu with no UI: bring it back, or
		-- the player would sit on an empty screen with no menu and no car.
		if player:GetAttribute("InMenu") and player:GetAttribute("Loaded") and not gui then
			openMenu()
		end
	end)
	menuRemote:FireServer("Play", spawnId)
	teardown()
	-- First time: Abdur's NPC tutorial picks this up.
	task.spawn(function()
		local settings = PlayerSettings.Get()
		if settings and not settings.SeenTutorial then
			player:SetAttribute("TutorialRequested", true)
		end
	end)
end

-- Removes the menu scene and UI (PLAY, or the server ending the menu itself).
teardown = function()
	if backdropOn then
		backdropOn = false
		MenuBackdrop.Stop()
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
	placeAvatar(false)
	if gui then
		local current = gui
		gui = nil
		current:Destroy()
	end
	if showcase then
		showcase:Destroy()
		showcase = nil
	end
	MenuShowroom.Destroy()
end

-- Garage changes while in the menu (new car, paint) refresh the showcase.
task.spawn(function()
	Garage.Changed:Connect(function(state)
		if player:GetAttribute("InMenu") and gui then
			buildShowcase(state)
			buildUi(state)
		end
	end)
end)

local function refresh()
	if not player:GetAttribute("InMenu") and gui then
		teardown()
	elseif player:GetAttribute("InMenu") and player:GetAttribute("Loaded") and not gui then
		openMenu()
	end
end
player:GetAttributeChangedSignal("InMenu"):Connect(refresh)
player:GetAttributeChangedSignal("Loaded"):Connect(refresh)
player.CharacterAdded:Connect(function(character)
	character:WaitForChild("HumanoidRootPart", 10)
	if player:GetAttribute("InMenu") and gui then
		placeAvatar(true)
	end
	refresh()
end)
-- The loading screen may have finished before this script started.
if player:GetAttribute("Loaded") == nil and not player:WaitForChild("PlayerGui"):FindFirstChild("LoadingScreen") then
	player:SetAttribute("Loaded", true)
end
refresh()
