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
-- The rarity of each tier, from the one list the boxes and the garage use.
local TIER_NAMES: { string } = {}
for tier, rank in
	require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur"):WaitForChild("Config")).MysteryBox.TierRarity
do
	TIER_NAMES[tier] = string.upper(rank)
end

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

-- Arcade look (shared with Abdur's UI kit): Fredoka, ink outlines, a shine on PLAY.
local ARCADE = Font.new("rbxasset://fonts/families/FredokaOne.json")
local INK = Color3.fromRGB(20, 14, 32)

-- Text labels get their letters outlined, unless `border` asks for the box edge (badges).
local function outline(parent: GuiObject, color: Color3, thickness: number, border: boolean?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = if parent:IsA("TextLabel") and not border
		then Enum.ApplyStrokeMode.Contextual
		else Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

-- A bright band sweeps across `button` every few seconds (until the menu closes).
local function shine(button: GuiObject)
	local sheen = Instance.new("Frame")
	sheen.Name = "Shine"
	sheen.Size = UDim2.fromScale(1, 1)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BorderSizePixel = 0
	sheen.Parent = button
	corner(sheen, UDim.new(0, 18))
	local band = Instance.new("UIGradient")
	band.Rotation = 20
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	band.Offset = Vector2.new(-1, 0)
	band.Parent = sheen
	task.spawn(function()
		while sheen.Parent do
			band.Offset = Vector2.new(-1, 0)
			TweenService:Create(band, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Offset = Vector2.new(1, 0) }):Play()
			task.wait(2.8)
		end
	end)
end

-- Our own flat icons, drawn from shapes (no emoji): each is a set of pieces placed in
-- scale coordinates inside `parent`, so they stay crisp at any size.
local function piece(
	parent: GuiObject,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	round: number?,
	rotation: number?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.Rotation = rotation or 0
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	if round then
		corner(f, UDim.new(round, 0))
	end
	return f
end

local function drawIcon(kind: string, parent: GuiObject, ink: Color3, cutout: Color3)
	if kind == "wrench" then
		-- Open-end wrench: a round head with a jaw notch, and a handle running down-right.
		piece(parent, 0.6, 0.6, 0.2, 0.66, ink, 0.5, -45)
		piece(parent, 0.33, 0.33, 0.46, 0.46, ink, 0.5)
		piece(parent, 0.24, 0.24, 0.2, 0.2, cutout, 0.15, 45)
	elseif kind == "trophy" then
		-- Cup with two handles, stem and base.
		for _, x in { 0.2, 0.8 } do
			piece(parent, x, 0.36, 0.24, 0.24, ink, 0.5)
			piece(parent, x, 0.36, 0.11, 0.11, cutout, 0.5)
		end
		piece(parent, 0.5, 0.38, 0.52, 0.42, ink, 0.4)
		piece(parent, 0.5, 0.2, 0.6, 0.08, ink, 0.4)
		piece(parent, 0.5, 0.64, 0.12, 0.16, ink)
		piece(parent, 0.5, 0.8, 0.46, 0.11, ink, 0.3)
		piece(parent, 0.42, 0.34, 0.07, 0.18, cutout, 0.5) -- shine slot on the cup
	elseif kind == "gear" then
		for k = 0, 7 do
			local a = k * math.pi / 4
			piece(parent, 0.5 + math.cos(a) * 0.34, 0.5 + math.sin(a) * 0.34, 0.17, 0.17, ink, 0.2, math.deg(a))
		end
		piece(parent, 0.5, 0.5, 0.66, 0.66, ink, 0.5)
		piece(parent, 0.5, 0.5, 0.24, 0.24, cutout, 0.5)
	elseif kind == "cart" then
		piece(parent, 0.13, 0.24, 0.16, 0.08, ink, 0.4)
		piece(parent, 0.22, 0.34, 0.08, 0.26, ink, 0.4, -18)
		piece(parent, 0.56, 0.46, 0.6, 0.32, ink, 0.2)
		for _, x in { 0.42, 0.56, 0.7 } do
			piece(parent, x, 0.46, 0.04, 0.2, cutout) -- basket slats
		end
		piece(parent, 0.38, 0.76, 0.15, 0.15, ink, 0.5)
		piece(parent, 0.72, 0.76, 0.15, 0.15, ink, 0.5)
	elseif kind == "sun" then
		for k = 0, 7 do
			local a = k * math.pi / 4
			piece(parent, 0.5 + math.cos(a) * 0.38, 0.5 + math.sin(a) * 0.38, 0.08, 0.2, ink, 0.5, math.deg(a) + 90)
		end
		piece(parent, 0.5, 0.5, 0.46, 0.46, ink, 0.5)
	elseif kind == "moon" then
		-- A moon phase: the disc is lit on its right side only.
		local disc = piece(parent, 0.5, 0.5, 0.72, 0.72, ink, 0.5)
		local phase = Instance.new("UIGradient")
		phase.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.82),
			NumberSequenceKeypoint.new(0.44, 0.82),
			NumberSequenceKeypoint.new(0.46, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		phase.Rotation = 20
		phase.Parent = disc
	else -- sunset: a half sun sitting on the horizon
		local clip = piece(parent, 0.5, 0.36, 1, 0.56, Color3.new(), nil)
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		piece(clip, 0.5, 1, 0.64, 1.14, ink, 0.5)
		piece(parent, 0.5, 0.72, 0.96, 0.08, ink, 0.5)
		piece(parent, 0.5, 0.86, 0.6, 0.07, ink, 0.5)
	end
end

local function money(n: number): string
	local whole = tostring(math.floor(n))
	local grouped = whole:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. grouped:gsub("^,", "")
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

	-- Arcade redesign (Abdur 2026-12-18, "redesign the menu"): chunky outlined buttons with
	-- icon badges, a shining PLAY with a pulsing glow, outlined glass cards, a counting cash
	-- pill, and an entrance where every piece slides or drops into place. Same buttons and
	-- behaviour as before; only the looks and motion changed.

	-- Left column: logo and buttons.
	local side = Instance.new("Frame")
	side.Name = "Side"
	side.BackgroundTransparency = 1
	side.Size = UDim2.fromScale(1, 1)
	side.Parent = root
	-- Game name "Untitled Highway" (Abdur 2026-11-16): tilted, ink-outlined, breathing.
	local logoHolder = Instance.new("Frame")
	logoHolder.Name = "Logo"
	logoHolder.BackgroundTransparency = 1
	logoHolder.Position = px(60, 150)
	logoHolder.Size = px(600, 250)
	logoHolder.Rotation = -3
	logoHolder.Parent = side
	local logoBreath = Instance.new("UIScale")
	logoBreath.Parent = logoHolder
	TweenService:Create(
		logoBreath,
		TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Scale = 1.03 }
	):Play()
	local logo = label(logoHolder, "UNTITLED", 10, 0, 580, 100, Enum.FontWeight.Heavy, WHITE)
	logo.FontFace = font(Enum.FontWeight.Heavy, true)
	logo.Position = UDim2.fromScale(0.02, 0)
	logo.Size = UDim2.fromScale(0.96, 0.4)
	outline(logo, INK, 4)
	local highway = label(logoHolder, "HIGHWAY", 10, 0, 580, 100, Enum.FontWeight.Heavy, WHITE)
	highway.FontFace = font(Enum.FontWeight.Heavy, true)
	highway.Position = UDim2.fromScale(0.02, 0.36)
	highway.Size = UDim2.fromScale(0.96, 0.44)
	gradient(highway, accentA, accentB)
	outline(highway, INK, 4)
	local tagline =
		label(logoHolder, "STREET RACES  ·  POLICE CHASES  ·  NO LIMITS", 0, 0, 0, 0, Enum.FontWeight.Bold, WHITE)
	tagline.Position = UDim2.fromScale(0.03, 0.82)
	tagline.Size = UDim2.fromScale(0.9, 0.12)
	tagline.TextTransparency = 0.15
	outline(tagline, INK, 2)

	-- Buttons arrive one after another; each remembers where it belongs.
	local arrivals: { { item: GuiObject, home: UDim2 } } = {}
	local function arrive(item: GuiObject)
		table.insert(arrivals, { item = item, home = item.Position })
	end

	local function menuButton(
		t: string,
		hint: string?,
		y: number,
		h: number,
		primary: boolean,
		icon: string?,
		badge: Color3?
	): TextButton
		-- A hard ink shadow under each button gives it weight (a sibling, so it stays put
		-- while the button squashes on press).
		local shadow = Instance.new("Frame")
		shadow.Name = "Shadow"
		shadow.Position = px(70, y + 7)
		shadow.Size = px(560, h)
		shadow.BackgroundColor3 = INK
		shadow.BackgroundTransparency = 0.35
		shadow.BorderSizePixel = 0
		shadow.Parent = side
		corner(shadow, UDim.new(0, 18))
		local b = Instance.new("TextButton")
		b.Position = px(70, y)
		b.Size = px(560, h)
		b.BackgroundColor3 = if primary then WHITE else PANEL
		b.BackgroundTransparency = if primary then 0 else 0.2
		b.AutoButtonColor = false
		b.Text = ""
		b.Parent = side
		corner(b, UDim.new(0, 18))
		outline(b, if primary then INK else Color3.fromRGB(70, 64, 100), if primary then 4 else 2.5)
		if primary then
			gradient(b, accentA, accentB)
			shine(b)
		else
			local edge = Instance.new("Frame")
			edge.Name = "Edge"
			edge.Position = UDim2.fromScale(0, 0.18)
			edge.Size = UDim2.new(0, 5, 0.64, 0)
			edge.BackgroundColor3 = badge or accentB
			edge.BorderSizePixel = 0
			edge.Parent = b
			corner(edge, UDim.new(0, 3))
		end
		local textLeft = 0.06
		if icon then
			local square = Instance.new("Frame")
			square.Name = "Badge"
			square.AnchorPoint = Vector2.new(0, 0.5)
			square.Position = UDim2.fromScale(0.04, 0.5)
			square.Size = UDim2.fromScale(0.68, 0.68)
			square.SizeConstraint = Enum.SizeConstraint.RelativeYY
			square.BackgroundColor3 = badge or accentB
			square.Parent = b
			corner(square, UDim.new(0, 12))
			outline(square, INK, 2.5)
			local glyph = Instance.new("Frame")
			glyph.Name = "Icon"
			glyph.AnchorPoint = Vector2.new(0.5, 0.5)
			glyph.Position = UDim2.fromScale(0.5, 0.5)
			glyph.Size = UDim2.fromScale(0.64, 0.64)
			glyph.BackgroundTransparency = 1
			glyph.Parent = square
			drawIcon(icon, glyph, INK, badge or accentB)
			textLeft = 0.2
		end
		local text = label(b, t, 0, 0, 0, 0, Enum.FontWeight.ExtraBold, if primary then INK else WHITE)
		text.FontFace = ARCADE
		text.Position = UDim2.fromScale(textLeft, if primary then 0.2 else 0.22)
		text.Size = UDim2.fromScale(0.6, if primary then 0.6 else 0.56)
		if primary then
			text.TextColor3 = WHITE
			outline(text, INK, 4)
		end
		if hint then
			local small = label(b, hint, 0, 0, 0, 0, Enum.FontWeight.SemiBold, WHITE, Enum.TextXAlignment.Right)
			small.Position = UDim2.fromScale(0.5, 0.36)
			small.Size = UDim2.fromScale(0.45, 0.28)
			small.TextTransparency = 0.35
		end
		-- The shadow follows the button in and out of the entrance slide.
		b:GetPropertyChangedSignal("Position"):Connect(function()
			shadow.Position = b.Position + px(0, 7)
		end)
		arrive(b)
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
	-- PLAY glows: a soft halo behind it breathes in the accent colour.
	local halo = Instance.new("Frame")
	halo.Name = "PlayGlow"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = px(350, 420 + 59)
	halo.Size = px(600, 150)
	halo.BackgroundColor3 = accentB
	halo.BackgroundTransparency = 0.75
	halo.BorderSizePixel = 0
	halo.Parent = side
	corner(halo, UDim.new(0, 30))
	TweenService:Create(
		halo,
		TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ BackgroundTransparency = 0.93, Size = px(630, 172) }
	):Play()
	local play = menuButton(if hasCar or not state then "▶  PLAY" else "BUY YOUR FIRST CAR", nil, 420, 118, true)
	play:GetPropertyChangedSignal("Position"):Connect(function()
		halo.Position = play.Position + px(280, 59)
	end)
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
	local garage = menuButton("GARAGE", "Upgrades · Paint", 568, 84, false, "wrench", Color3.fromRGB(64, 200, 255))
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
	local cars = menuButton("CAREER", `{owned}/{total} cars`, 672, 84, false, "trophy", Color3.fromRGB(255, 200, 40))
	cars.MouseButton1Click:Connect(function()
		openPanel("Career")
	end)
	local settings = menuButton("SETTINGS", nil, 776, 84, false, "gear", Color3.fromRGB(150, 140, 190))
	settings.MouseButton1Click:Connect(function()
		openPanel("Settings")
	end)
	-- Robux store (Client/Store).
	local storeButton = menuButton("STORE", "VIP · Cash · Keys", 880, 70, false, "cart", Color3.fromRGB(95, 224, 138)) -- clears the shot title below
	storeButton.MouseButton1Click:Connect(function()
		openPanel("Store")
	end)

	-- Top bar: player chip and cash, dropping in from above.
	local top = Instance.new("Frame")
	top.Name = "Top"
	top.BackgroundTransparency = 1
	top.Size = UDim2.fromScale(1, 1)
	top.Parent = root
	local chip = box(top, 700, 56, 420, 74, 0.8)
	corner(chip, UDim.new(0.5, 0))
	outline(chip, INK, 3)
	local avatar = Instance.new("ImageLabel")
	avatar.Position = UDim2.fromScale(0.025, 0.12)
	avatar.Size = UDim2.fromScale(0.76, 0.76)
	avatar.SizeConstraint = Enum.SizeConstraint.RelativeYY
	avatar.BackgroundColor3 = accentB
	avatar.Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`
	avatar.Parent = chip
	corner(avatar, UDim.new(0.5, 0))
	outline(avatar, WHITE, 2)
	local chipText = label(chip, player.DisplayName, 0, 0, 0, 0, Enum.FontWeight.Bold, WHITE)
	chipText.FontFace = ARCADE
	chipText.Position = UDim2.fromScale(0.2, 0.26)
	chipText.Size = UDim2.fromScale(0.75, 0.48)
	if state then
		local cash = box(top, 1500, 56, 350, 74, 0.8)
		corner(cash, UDim.new(0.5, 0))
		outline(cash, INK, 3)
		local coin = Instance.new("TextLabel")
		coin.Position = UDim2.fromScale(0.025, 0.12)
		coin.Size = UDim2.fromScale(0.76, 0.76)
		coin.SizeConstraint = Enum.SizeConstraint.RelativeYY
		coin.BackgroundColor3 = Color3.fromRGB(95, 224, 138)
		coin.FontFace = ARCADE
		coin.Text = "$"
		coin.TextColor3 = INK
		coin.TextScaled = true
		coin.Parent = cash
		corner(coin, UDim.new(0.5, 0))
		outline(coin, INK, 2.5, true)
		local cashText = label(cash, "$0", 0, 0, 0, 0, Enum.FontWeight.Heavy, WHITE)
		cashText.FontFace = ARCADE
		cashText.Position = UDim2.fromScale(0.22, 0.2)
		cashText.Size = UDim2.fromScale(0.72, 0.6)
		cashText.TextXAlignment = Enum.TextXAlignment.Center
		cashText.TextColor3 = Color3.fromRGB(95, 224, 138)
		outline(cashText, INK, 2)
		-- Counts up from zero as the menu opens.
		local counter = Instance.new("NumberValue")
		counter.Changed:Connect(function(v)
			cashText.Text = money(v)
		end)
		counter.Parent = cashText
		TweenService:Create(counter, TweenInfo.new(1.1, Enum.EasingStyle.Quart), { Value = tonumber(state.Cash) or 0 })
			:Play()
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
	local cardHolder = Instance.new("Frame")
	cardHolder.Name = "Right"
	cardHolder.BackgroundTransparency = 1
	cardHolder.Size = UDim2.fromScale(1, 1)
	cardHolder.Parent = root
	if selected then
		local card = box(cardHolder, 1470, 190, 380, 480, 0.8)
		corner(card, UDim.new(0, 22))
		outline(card, INK, 3)
		local stripe = Instance.new("Frame")
		stripe.Size = UDim2.new(1, 0, 0, 8)
		stripe.BackgroundColor3 = WHITE
		stripe.BorderSizePixel = 0
		stripe.Parent = card
		corner(stripe, UDim.new(0, 4))
		gradient(stripe, accentA, accentB)
		local function cardLabel(t: string, y: number, h: number, weight: Enum.FontWeight, color: Color3): TextLabel
			local l = label(card, t, 0, 0, 0, 0, weight, color)
			l.Position = UDim2.fromScale(0.08, y / 480)
			l.Size = UDim2.fromScale(0.84, h / 480)
			return l
		end
		local tier = Instance.new("TextLabel")
		tier.Position = UDim2.fromScale(0.08, 30 / 480)
		tier.Size = UDim2.fromScale(0.84, 34 / 480)
		tier.BackgroundColor3 = accentB
		tier.FontFace = font(Enum.FontWeight.ExtraBold)
		local stars = tonumber((selected :: any).Stars) or 0
		tier.Text = `TIER {selected.Tier} · {TIER_NAMES[selected.Tier] or ""}`
			.. (if stars > 0 then `  ·  {string.rep("★", stars)}{string.rep("☆", 7 - stars)}` else "")
		tier.TextColor3 = INK
		tier.TextScaled = true
		-- Air round the words, so they never touch the pill's edge.
		local tierPad = Instance.new("UIPadding")
		tierPad.PaddingLeft, tierPad.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
		tierPad.PaddingTop, tierPad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
		tierPad.Parent = tier
		tier.Parent = card
		corner(tier, UDim.new(0, 8))
		outline(tier, INK, 2, true)
		local name = cardLabel(selected.DisplayName, 74, 50, Enum.FontWeight.Heavy, WHITE)
		name.FontFace = ARCADE
		outline(name, INK, 3)
		cardLabel(`{selected.Engine} · straight-piped`, 126, 24, Enum.FontWeight.Medium, WHITE).TextTransparency = 0.25
		local stats = {
			{ "TOP SPEED", `{selected.MaxSpeedMph} mph`, selected.MaxSpeedMph / maxSpeed },
			{ "ACCELERATION", nil, selected.AccelMph / maxAccel },
			{ "HANDLING", nil, selected.Handling / 100 },
			{ "ARMOR", nil, selected.Armor / 80 },
		}
		for i, stat in stats do
			local y = 170 + (i - 1) * 56
			cardLabel(stat[1] :: string, y, 22, Enum.FontWeight.ExtraBold, WHITE).TextTransparency = 0.1
			if stat[2] then
				local value = cardLabel(stat[2] :: string, y, 22, Enum.FontWeight.ExtraBold, accentB)
				value.TextXAlignment = Enum.TextXAlignment.Right
			end
			local track = Instance.new("Frame")
			track.Position = UDim2.fromScale(0.08, (y + 27) / 480)
			track.Size = UDim2.fromScale(0.84, 14 / 480)
			track.BackgroundColor3 = Color3.fromRGB(6, 6, 14)
			track.BorderSizePixel = 0
			track.Parent = card
			corner(track, UDim.new(0.5, 0))
			outline(track, INK, 1.5)
			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(0, 1)
			fill.BackgroundColor3 = WHITE
			fill.BorderSizePixel = 0
			fill.Parent = track
			corner(fill, UDim.new(0.5, 0))
			gradient(fill, accentA, accentB)
			-- Bars fill one after another once the card has slid in.
			TweenService:Create(
				fill,
				TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0, false, 0.45 + i * 0.08),
				{ Size = UDim2.fromScale(math.clamp(stat[3] :: number, 0.04, 1), 1) }
			):Play()
		end
		for i, step in { -1, 1 } do
			local arrow = Instance.new("TextButton")
			arrow.Position = UDim2.fromScale(0.08 + (i - 1) * 0.44, 404 / 480)
			arrow.Size = UDim2.fromScale(0.4, 56 / 480)
			arrow.BackgroundColor3 = Color3.fromRGB(40, 36, 64)
			arrow.AutoButtonColor = false
			arrow.FontFace = ARCADE
			arrow.Text = if step < 0 then "‹  PREV" else "NEXT  ›"
			arrow.TextColor3 = WHITE
			arrow.TextScaled = true
			arrow.Parent = card
			corner(arrow, UDim.new(0, 12))
			outline(arrow, INK, 2.5)
			local pad = Instance.new("UIPadding")
			pad.PaddingTop = UDim.new(0.22, 0)
			pad.PaddingBottom = UDim.new(0.22, 0)
			pad.Parent = arrow
			arrow.MouseButton1Click:Connect(function()
				cycleCar(state, step)
			end)
		end
	end

	-- Last run (Abdur's run summary sets the LocalPlayer attribute "LastRun").
	local lastRun = box(cardHolder, 1470, 694, 380, 92, 0.8)
	corner(lastRun, UDim.new(0, 18))
	outline(lastRun, INK, 3)
	local lastTitle = label(lastRun, "LAST RUN", 0, 0, 0, 0, Enum.FontWeight.ExtraBold, accentB)
	lastTitle.FontFace = ARCADE
	lastTitle.Position = UDim2.fromScale(0.08, 0.14)
	lastTitle.Size = UDim2.fromScale(0.84, 0.28)
	local lastText = label(lastRun, "", 0, 0, 0, 0, Enum.FontWeight.SemiBold, WHITE)
	lastText.Position = UDim2.fromScale(0.08, 0.5)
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
	local time = box(top, 700, 920, 420, 64, 0.8)
	corner(time, UDim.new(0.5, 0))
	outline(time, INK, 3)
	local rain = if Lighting:GetAttribute("Rain") then " · RAIN" else ""
	local sky = Instance.new("Frame")
	sky.Name = "SkyIcon"
	sky.AnchorPoint = Vector2.new(0, 0.5)
	sky.Position = UDim2.fromScale(0.05, 0.5)
	sky.Size = UDim2.fromScale(0.56, 0.56)
	sky.SizeConstraint = Enum.SizeConstraint.RelativeYY
	sky.BackgroundTransparency = 1
	sky.Parent = time
	drawIcon(
		if theme == THEMES.Night then "moon" elseif theme == THEMES.Day then "sun" else "sunset",
		sky,
		Color3.fromRGB(255, 200, 60),
		INK
	)
	local timeText = label(time, `{theme.name}{rain}`, 0, 0, 0, 0, Enum.FontWeight.Bold, WHITE)
	timeText.FontFace = ARCADE
	timeText.Position = UDim2.fromScale(0.16, 0.22)
	timeText.Size = UDim2.fromScale(0.78, 0.56)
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

	-- The opening film and its lessons again, any time (Client/Prologue does the rest).
	local again = Instance.new("TextButton")
	again.Name, again.Text, again.AutoButtonColor = "ReplayIntro", "▶  REPLAY INTRO", true
	again.Position, again.Size = px(1590, 868), px(260, 56)
	again.BackgroundColor3, again.BackgroundTransparency, again.BorderSizePixel = INK, 0.25, 0
	again.FontFace, again.TextColor3, again.TextScaled = ARCADE, WHITE, true
	local inner = Instance.new("UIPadding")
	inner.PaddingTop, inner.PaddingBottom = UDim.new(0.27, 0), UDim.new(0.27, 0)
	inner.PaddingLeft, inner.PaddingRight, inner.Parent = UDim.new(0.06, 0), UDim.new(0.06, 0), again
	corner(again, UDim.new(0.3, 0))
	outline(again, Color3.fromRGB(70, 66, 100), 2, true)
	again.Parent = root
	again.Activated:Connect(function()
		player:SetAttribute("PlayPrologue", true)
	end)

	-- Entrance: the logo column slides in from the left, buttons follow one by one, the top
	-- bar drops from above and the car card slides in from the right.
	local QUINT = TweenInfo.new(0.6, Enum.EasingStyle.Quint)
	side.Position = UDim2.fromScale(-0.4, 0)
	TweenService:Create(side, QUINT, { Position = UDim2.fromScale(0, 0) }):Play()
	for i, entry in arrivals do
		entry.item.Position = entry.home - UDim2.fromScale(0.25, 0)
		TweenService:Create(
			entry.item,
			TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.1 + i * 0.06),
			{ Position = entry.home }
		):Play()
	end
	top.Position = UDim2.fromScale(0, -0.15)
	TweenService:Create(top, QUINT, { Position = UDim2.fromScale(0, 0) }):Play()
	cardHolder.Position = UDim2.fromScale(0.3, 0)
	TweenService:Create(cardHolder, TweenInfo.new(0.7, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(0, 0) })
		:Play()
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
	-- Brand new: the opening plays first (Client/Prologue), the menu comes after it.
	-- (PrologueTravel: on their way to it, or back.)
	if player:GetAttribute("PrologueOffer") or player:GetAttribute("Prologue") or player:GetAttribute("PrologueTravel") then
		if gui then
			teardown()
		end
		return
	end
	if not player:GetAttribute("InMenu") and gui then
		teardown()
	elseif player:GetAttribute("InMenu") and player:GetAttribute("Loaded") and not gui then
		openMenu()
	end
end
player:GetAttributeChangedSignal("InMenu"):Connect(refresh)
player:GetAttributeChangedSignal("Loaded"):Connect(refresh)
player:GetAttributeChangedSignal("PrologueOffer"):Connect(refresh)
player:GetAttributeChangedSignal("PrologueTravel"):Connect(refresh)
player:GetAttributeChangedSignal("Prologue"):Connect(refresh)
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
