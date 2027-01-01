--!strict
-- Garage: the car shop and workshop. Talks only to the contract's client API,
-- ReplicatedStorage.Shared.Garage (Nafis's server validates every buy, upgrade and paint,
-- and owns cash, cars and saves).
--
-- Open/close: the GARAGE menu button or the G key.
--   Stage: the picked car, turning, in your paint; name, rank, top speed and stat bars.
--   Side:  four upgrades with level pips and prices, the paint palette, specs, TUNE and NITRO.
--   Strip: every car as a picture card (price, or yours) and one big button (BUY / DRIVE).
--   Top:   tier tabs and your cash, counting up or down; server messages as a toast.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Garage = require(ReplicatedStorage.Shared.Garage)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))
local ArcadeKit = require(script.Parent.ArcadeKit)
local UiKit = require(script.Parent.UiKit)
local ArcadeLook = require(script.Parent:WaitForChild("ArcadeLook"))
local SpinArt = require(script.Parent:WaitForChild("SpinArt"))
local Moments = require(script.Parent.Moments)

local TOGGLE_KEY = Enum.KeyCode.G
local TOAST_SECONDS = 2.5

local COLORS = {
	Panel = Color3.fromRGB(13, 11, 26),
	Pane = Color3.fromRGB(20, 18, 38),
	Stage = Color3.fromRGB(46, 45, 78),
	Row = Color3.fromRGB(30, 27, 54),
	RowPicked = Color3.fromRGB(48, 43, 90),
	Line = Color3.fromRGB(46, 42, 77),
	Scroll = Color3.fromRGB(106, 99, 160),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(181, 175, 210),
	Accent = Color3.fromRGB(46, 230, 255), -- the garage's own colour
	Hero = Color3.fromRGB(255, 214, 10), -- the one big button
	Cash = Color3.fromRGB(124, 255, 79),
	Buy = Color3.fromRGB(74, 66, 138),
	Disabled = Color3.fromRGB(52, 50, 68),
	Bad = Color3.fromRGB(255, 80, 80),
	BarBack = Color3.fromRGB(7, 6, 15),
}
local UPGRADES = {
	{ stat = "Engine", label = "ENGINE", effect = "+3.5% top speed, +7% acceleration" },
	{ stat = "Grip", label = "GRIP", effect = "Quicker steering, +6% grip" },
	{ stat = "Armor", label = "ARMOUR", effect = "-10% crash and blast damage" },
	{ stat = "Nitro", label = "NITRO", effect = "+12% boost power and refill" },
}

-- Live 3D preview of the picked car (Nafis's Blender models at
-- ReplicatedStorage/Assets/Nafis/Vehicles/<Skin or Id>), in the player's paint.
local PAINTED_PARTS = { Body = true, Roof = true, Mirrors = true } -- same as Nafis's CarBuilder
local PREVIEW_SPIN = 0.35 -- radians per second

local vehicleTemplate = UiKit.VehicleTemplate

-- Rarity colours shared with the mystery box (Config.MysteryBox.Ranks).
local Config = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config"))
local ProgressMath = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("ProgressMath"))
local RANK_COLORS: { [string]: Color3 } = {}
for _, rank in Config.MysteryBox.Ranks do
	RANK_COLORS[rank.Id] = Color3.fromRGB(rank.Color[1], rank.Color[2], rank.Color[3])
end
local function rankColor(rank: string?): Color3
	return if rank and RANK_COLORS[rank] then RANK_COLORS[rank] else Color3.fromRGB(255, 214, 10)
end

-- The rarity a car shows: the very same one the boxes use.
local ExoticConfig = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("ExoticConfig"))
local function shownRank(car: any): (string, Color3)
	local id = car.Rarity
	if table.find(ExoticConfig.Ids, car.Id) then
		id = ExoticConfig.Rank
	elseif typeof(id) ~= "string" then
		local tiers = Config.MysteryBox.TierRarity
		id = tiers[math.clamp(car.Tier or 1, 1, #tiers)]
	end
	for _, rank in Config.MysteryBox.Ranks do
		if rank.Id == id then
			return string.upper(rank.Name), rankColor(id)
		end
	end
	return string.upper(id), rankColor(id)
end

-- Level lock (play-test 2026-11-15: "you need at least level 10 to drive legendary and
-- above cars"). Rarity from CarConfig (Nafis) or the tier stand-in; level from the
-- player attribute AbdurLevel (Server/Progression). Returns the level needed, or nil.
local function playerLevel(): number
	local level = Players.LocalPlayer:GetAttribute("AbdurLevel")
	return if typeof(level) == "number" then level else 1
end
local function carRarity(car: any): string
	if typeof(car.Rarity) == "string" then
		return car.Rarity
	end
	return Config.MysteryBox.TierRarity[math.clamp(car.Tier or 1, 1, #Config.MysteryBox.TierRarity)]
end
-- Car tiers by level (Config.Progress.CarLevelGates): the level a car needs, or nil if open.
local function levelLock(car: any): number?
	local ranks = {}
	for _, rank in Config.MysteryBox.Ranks do
		table.insert(ranks, rank.Id)
	end
	local need = ProgressMath.carLevelNeed(Config.Progress.CarLevelGates, ranks, carRarity(car))
	if need and playerLevel() < need then
		return need
	end
	return nil
end

-- Price of palette paint `index`: its own price when the server sends ranked PaintInfo,
-- else the flat PaintPrice; the factory colour (0) is free.
local function paintPrice(state: Garage.State, index: number): number
	if index == 0 then
		return 0
	end
	local info = (state :: any).PaintInfo
	local entry = if typeof(info) == "table" then info[index] else nil
	if entry and typeof(entry.Price) == "number" then
		return entry.Price
	end
	return state.PaintPrice or 0
end
local GarageShop = {}

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function text(props: { [string]: any }): TextLabel
	return ArcadeLook.Raise(UiKit.Text(props), props.FontFace == UiKit.ArcadeFont)
end

local function button(props: { [string]: any }): TextButton
	local b = UiKit.Button(props)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 20
	limit.Parent = b
	return b
end

local EXOTIC_COLOR = rankColor(ExoticConfig.Rank)
local EXOTIC_TAB = "6" -- filter name of the mystery tier's tab
-- What the mystery tier gives away: scrambled, so only bits can be read at a time.
local HINTS: { [string]: string } = {
	AetherX01 = "IT HAS NO NEED OF ROADS",
	HavocX02 = "IT ANSWERS SIRENS WITH FIRE",
	NullX03 = "WALLS DO NOT STOP IT",
	ChronosX04 = "IT HAS SEEN THIS RACE BEFORE",
}
local GLYPHS = { "#", "%", "&", "$", "@", "0", "4", "7", "X", "/" }
local function encrypt(words: string, clock: number): string
	local function swapLetter(at: any, letter: string): string
		local dice = Random.new(at * 131 + math.floor(clock * 1.6 + at * 0.37) * 7)
		return if dice:NextNumber() < 0.45 then GLYPHS[dice:NextInteger(1, #GLYPHS)] else letter
	end
	return (words:gsub("()(%a)", swapLetter :: any))
end
local MYSTERY = "mystery:" -- pickedId prefix of a mystery card (then the car id)
local function isExotic(id: string): boolean
	return table.find(ExoticConfig.Ids, id) ~= nil
end

local function statBar(parent: Instance, order: number, label: string): (Frame, TextLabel)
	local row =
		frame({ LayoutOrder = order, Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Parent = parent })
	text({
		Position = UDim2.fromScale(0, 0.08),
		Size = UDim2.fromScale(0.36, 0.84),
		TextColor3 = COLORS.Muted,
		Text = label,
		Parent = row,
	})
	local back = frame({
		Position = UDim2.fromScale(0.39, 0.25),
		Size = UDim2.fromScale(0.38, 0.5),
		BackgroundColor3 = COLORS.BarBack,
		Parent = row,
	})
	ArcadeLook.Tube(back, 11)
	local fill = frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.Accent, Parent = back })
	ArcadeLook.Fill(fill, 11)
	local value = text({
		Position = UDim2.fromScale(0.78, 0),
		Size = UDim2.fromScale(0.22, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		RichText = true, -- room for a compare delta vs the car you drive
		TextScaled = false,
		TextSize = if UiKit.IsCompact() then 13 else 17,
		Text = "",
		Parent = row,
	})
	return fill, value
end

function GarageShop.Start()
	local player = Players.LocalPlayer
	-- Studio tests: workspace attribute DevCompact shows the phone layout on a PC.
	local compact = UiKit.IsCompact() or (RunService:IsStudio() and workspace:GetAttribute("DevCompact") == true)

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurGarage"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 45 -- above Nafis's main menu (40), so it opens from there too
	gui:SetAttribute("Owner", Names.Owner)

	local openButton = UiKit.MenuButton("GarageButton", "GARAGE", "G", 1)

	-- Full screen (2026-12-24 redesign): header, the car on its stage, upgrades and paint beside
	-- it, your cars along the bottom with one big button. Laid out in design units; `root` is
	-- scaled so the same layout fits every screen.
	local panel = frame({
		Name = "Garage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Active = true,
		Visible = false,
		Parent = gui,
	})
	panel:SetAttribute("AbdurPolished", true) -- edge to edge, so no rim or rounded corners
	UiKit.ExclusivePanel(panel) -- one big panel at a time
	-- Runs past the screen edges, under the top bar and round a phone's notch.
	local scene = ArcadeLook.Scene(
		panel,
		{ Color3.fromRGB(40, 210, 255), Color3.fromRGB(255, 60, 170), Color3.fromRGB(120, 90, 255) },
		0.42
	)
	scene.Size = UDim2.new(1, 260, 1, 260) -- past the edges: this screen starts under Roblox's top bar
	local DESIGN = if compact then Vector2.new(900, 430) else Vector2.new(1360, 860)
	local root = frame({
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root
	local function fitRoot()
		local size = gui.AbsoluteSize
		if size.X < 10 or size.Y < 10 then
			return
		end
		local scale = math.min(size.X / DESIGN.X, size.Y / DESIGN.Y)
		rootScale.Scale = scale
		root.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRoot)

	local HEAD = if compact then 52 else 84
	local STRIP = if compact then 124 else 226
	local SIDE = if compact then 350 else 460
	local PAD = if compact then 14 else 28

	-- Header
	ArcadeLook.Pane(frame({ Size = UDim2.new(1, 0, 0, HEAD), Parent = root }))
	frame({
		Position = UDim2.fromOffset(0, HEAD),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = COLORS.Line,
		Parent = root,
	})
	ArcadeLook.Heading(root, PAD, HEAD, "GARAGE", COLORS.Accent)
	local close = button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -PAD, 0, HEAD / 2),
		Size = UDim2.fromOffset(if compact then 44 else 54, if compact then 40 else 54),
		BackgroundColor3 = COLORS.Bad,
		Text = "X",
		ZIndex = 3,
	})
	close.Parent = root
	local cashLabel = text({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -PAD - (if compact then 58 else 76), 0, 0),
		Size = UDim2.fromOffset(if compact then 170 else 270, HEAD),
		FontFace = UiKit.BoldFont,
		TextColor3 = COLORS.Cash,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextScaled = false,
		TextSize = if compact then 20 else 30,
		Text = "$0",
		ZIndex = 3,
		Parent = root,
	})
	-- Tabs: ALL, OWNED, or one tier.
	local filterRow = frame({
		Position = UDim2.fromOffset(if compact then 206 else 330, if compact then 7 else 17),
		Size = UDim2.fromOffset(700, HEAD - (if compact then 14 else 34)),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = root,
	})
	local filterLayout = Instance.new("UIListLayout")
	filterLayout.FillDirection = Enum.FillDirection.Horizontal
	filterLayout.SortOrder = Enum.SortOrder.LayoutOrder
	filterLayout.Padding = UDim.new(0, 8)
	filterLayout.Parent = filterRow

	-- Side: upgrades, paint and specs scroll; TUNE and NITRO stay pinned under them.
	local side = frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, HEAD + 2),
		Size = UDim2.new(0, SIDE, 1, -(HEAD + 2 + STRIP)),
		Parent = root,
	})
	ArcadeLook.Pane(side)
	frame({ Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = COLORS.Line, Parent = side })
	local SIDE_BUTTON = if compact then 38 else 50
	local INNER = SIDE - PAD * 2
	local detail = Instance.new("ScrollingFrame")
	detail.Name = "Details"
	detail.Position = UDim2.fromOffset(PAD - 4, 0) -- 4 px in hand, so outlines aren't cut off
	detail.Size = UDim2.new(1, 4 - PAD, 1, -(SIDE_BUTTON + PAD + 8))
	detail.BackgroundTransparency = 1
	detail.BorderSizePixel = 0
	detail.ScrollBarThickness = 5
	detail.ScrollBarImageColor3 = COLORS.Scroll
	detail.ScrollingDirection = Enum.ScrollingDirection.Y
	detail.CanvasSize = UDim2.new()
	detail.Parent = side
	local detailLayout = Instance.new("UIListLayout")
	detailLayout.Padding = UDim.new(0, if compact then 6 else 10)
	detailLayout.SortOrder = Enum.SortOrder.LayoutOrder
	detailLayout.Parent = detail
	local detailPad = Instance.new("UIPadding")
	detailPad.PaddingTop = UDim.new(0, if compact then 10 else 20)
	detailPad.PaddingLeft = UDim.new(0, 4)
	detailPad.Parent = detail
	-- Set by hand: automatic canvases come out wrong under a UIScale.
	local function fitDetail()
		local height = detailLayout.AbsoluteContentSize.Y / rootScale.Scale
		detail.CanvasSize = UDim2.fromOffset(0, height + (if compact then 18 else 32))
	end
	detailLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitDetail)

	local sideButtons = frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, PAD, 1, -PAD + (if compact then 4 else 6)),
		Size = UDim2.fromOffset(INNER, SIDE_BUTTON),
		BackgroundTransparency = 1,
		Parent = side,
	})
	local sideLayout = Instance.new("UIListLayout")
	sideLayout.FillDirection = Enum.FillDirection.Horizontal
	sideLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sideLayout.Padding = UDim.new(0, 14)
	sideLayout.Parent = sideButtons
	-- TUNE shows only while the car is in a tuning garage (updateTune below); opening it hands over to
	-- the tuning shop, which checks the garage's tier and that the car is stopped.
	local tuneButton = button({
		Name = "TuneButton",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(120, SIDE_BUTTON),
		BackgroundColor3 = COLORS.Buy,
		Text = "TUNE",
	})
	tuneButton.Parent = sideButtons
	-- NITRO: your nitro variants (preview, equip, buy) on the BOX screen's NITRO tab.
	local nitroButton = button({
		Name = "NitroButton",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(120, SIDE_BUTTON),
		BackgroundColor3 = COLORS.Buy,
		Text = "NITRO",
	})
	nitroButton.Parent = sideButtons
	nitroButton.Activated:Connect(function()
		local localPlayer = Players.LocalPlayer
		localPlayer:SetAttribute("OpenPanel", "Nitro")
		task.delay(0.1, function()
			if localPlayer:GetAttribute("OpenPanel") == "Nitro" then
				localPlayer:SetAttribute("OpenPanel", nil)
			end
		end)
	end)

	-- Strip: your cars, sideways, and the one big button.
	local strip = frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, STRIP),
		Parent = root,
	})
	ArcadeLook.Pane(strip)
	frame({ Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = COLORS.Line, Parent = strip })
	local CARD = if compact then Vector2.new(144, 98) else Vector2.new(206, 168)
	local listPane = Instance.new("ScrollingFrame")
	listPane.Name = "Cars"
	listPane.Position = UDim2.fromOffset(PAD, if compact then 10 else 24)
	listPane.Size = UDim2.new(1, -(SIDE + PAD), 0, CARD.Y + (if compact then 12 else 20))
	listPane.BackgroundTransparency = 1
	listPane.BorderSizePixel = 0
	listPane.ScrollBarThickness = if compact then 4 else 6
	listPane.ScrollBarImageColor3 = COLORS.Scroll
	listPane.ScrollingDirection = Enum.ScrollingDirection.X
	listPane.CanvasSize = UDim2.new()
	listPane.Parent = strip
	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Horizontal
	listLayout.Padding = UDim.new(0, if compact then 8 else 14)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = listPane
	local listPad = Instance.new("UIPadding") -- room for the picked card's outline
	listPad.PaddingTop = UDim.new(0, 4)
	listPad.PaddingLeft = UDim.new(0, 4)
	listPad.Parent = listPane
	listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		listPane.CanvasSize = UDim2.fromOffset(listLayout.AbsoluteContentSize.X / rootScale.Scale + 24, 0)
	end)

	-- Stage: the car on its turntable in the neon road, a pool of light behind it.
	local stage = frame({
		Position = UDim2.fromOffset(0, HEAD + 2),
		Size = UDim2.new(1, -SIDE, 1, -(HEAD + 2 + STRIP)),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = root,
	})
	local backlight = SpinArt.Image("Glow", {
		Position = UDim2.fromScale(if compact then 0.56 else 0.6, 0.55),
		Size = UDim2.fromScale(1.5, 1.5),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		ImageTransparency = 0.45,
		ZIndex = 0,
	}, stage)
	-- 3D preview, slowly orbiting while the garage is open.
	local preview = Instance.new("ViewportFrame")
	preview.Name = "Preview"
	preview.Size = UDim2.fromScale(1, 1)
	preview.BackgroundTransparency = 1
	preview.Active = true
	preview.Ambient = Color3.fromRGB(150, 150, 165)
	preview.LightColor = Color3.fromRGB(255, 248, 235)
	preview.LightDirection = Vector3.new(-1, -1.4, -0.6)
	preview.Parent = stage
	local previewCamera = Instance.new("Camera")
	previewCamera.FieldOfView = 30
	previewCamera.Parent = preview
	preview.CurrentCamera = previewCamera
	local toast = text({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if compact then -8 else -20),
		Size = UDim2.new(0.6, 0, 0, if compact then 28 else 40),
		BackgroundColor3 = COLORS.Panel,
		BackgroundTransparency = 0.08,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextScaled = false,
		TextSize = if compact then 15 else 20,
		Text = "",
		Visible = false,
		ZIndex = 9,
		Parent = stage,
	})
	UiKit.Corner(toast, 10)
	local ownedCount = text({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -PAD, 0, if compact then 22 else 44),
		Size = UDim2.fromOffset(200, 18),
		TextColor3 = COLORS.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextScaled = false,
		TextSize = if compact then 15 else 17,
		Text = "",
		ZIndex = 4,
		Parent = stage,
	})
	local previewNote = text({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.2),
		TextColor3 = COLORS.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "Preview coming soon",
		Visible = false,
		Parent = preview,
	})
	-- The mystery tier: a big question mark over a blacked-out car.
	local mysteryMark = text({
		Name = "MysteryMark",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(if compact then 0.56 else 0.6, 0.52), -- over the car
		Size = UDim2.fromScale(0.4, 0.5),
		FontFace = UiKit.ArcadeFont,
		TextColor3 = COLORS.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "?",
		Visible = false,
		ZIndex = 3,
		Parent = preview,
	})
	local previewModel: Model? = nil
	local previewKey = ""
	local previewRadius = 20
	local previewCentre = Vector3.zero
	-- Showroom controls (play-test 2026-11-15: "see your car and customise before buying"):
	-- drag to turn the car, scroll / pinch to zoom; it turns by itself when left alone.
	local previewYaw = 0.6
	local previewPitch = 0.28
	local previewZoom = 1
	local dragging = false
	local dragFrom = Vector3.zero
	local lastTouched = -math.huge
	local paintedParts: { BasePart } = {}
	local factoryColors: { [BasePart]: Color3 } = {}
	local secret: string? = nil -- the mystery car whose scrambled hint is on show
	local tryPaint: number? = nil -- palette index being tried on (not bought yet)
	local turntable = Instance.new("Part")
	turntable.Shape = Enum.PartType.Cylinder
	turntable.Anchored = true
	turntable.Color = Color3.fromRGB(38, 40, 50)
	turntable.Material = Enum.Material.SmoothPlastic
	turntable.Parent = preview
	local turntableRing = Instance.new("Part")
	turntableRing.Shape = Enum.PartType.Cylinder
	turntableRing.Anchored = true
	turntableRing.Color = COLORS.Accent
	turntableRing.Material = Enum.Material.Neon
	turntableRing.Parent = preview
	local turntableCopies = { turntable:Clone(), turntable:Clone(), turntableRing:Clone(), turntableRing:Clone() }
	for _, copy in turntableCopies do
		copy.Parent = preview
	end
	local previewHint = text({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -PAD, 1, if compact then -6 else -20),
		Size = UDim2.fromOffset(260, 18),
		TextColor3 = COLORS.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextScaled = false,
		TextSize = if compact then 14 else 15,
		Text = if compact then "drag to turn" else "drag to turn · scroll to zoom",
		Parent = preview,
	})
	previewHint.TextTransparency = 0.3

	preview.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
			dragFrom = input.Position
			lastTouched = os.clock()
		elseif kind == Enum.UserInputType.MouseWheel then
			previewZoom = math.clamp(previewZoom - input.Position.Z * 0.08, 0.65, 1.6)
			lastTouched = os.clock()
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch then
			-- input.Delta is always zero while the mouse is free, so the move is measured here.
			local move = input.Position - dragFrom
			dragFrom = input.Position
			previewYaw -= move.X * 0.012
			previewPitch = math.clamp(previewPitch + move.Y * 0.006, 0.05, 0.75)
			lastTouched = os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	-- Pinch to zoom on phones.
	local pinchStartZoom = 1
	UserInputService.TouchPinch:Connect(function(_positions, scale, _velocity, inputState)
		if not panel.Visible then
			return
		end
		if inputState == Enum.UserInputState.Begin then
			pinchStartZoom = previewZoom
		elseif inputState == Enum.UserInputState.Change and scale > 0 then
			previewZoom = math.clamp(pinchStartZoom / scale, 0.65, 1.6) -- scale is since the pinch began
			lastTouched = os.clock()
		end
	end)

	-- Rank, then the name in big letters, top left of the stage.
	local carSub = text({
		Position = UDim2.fromOffset(PAD, if compact then 20 else 42),
		Size = UDim2.new(0.75, 0, 0, if compact then 16 else 22),
		FontFace = UiKit.BoldFont,
		TextColor3 = COLORS.Muted,
		TextScaled = false,
		TextSize = if compact then 13 else 18,
		Text = "",
		ZIndex = 4,
		Parent = stage,
	})
	local carName = text({
		Position = UDim2.fromOffset(PAD, if compact then 38 else 68),
		Size = UDim2.fromOffset(if compact then 260 else 460, if compact then 60 else 104),
		FontFace = UiKit.ArcadeFont,
		TextScaled = false,
		TextSize = if compact then 24 else 44,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 0.96,
		Text = "",
		ZIndex = 4,
		Parent = stage,
	})
	-- Numbers: top speed big, the rest as bars. A phone has no room beside the car, so the
	-- bars go in the side column there.
	local BARS = if compact then 0 else 4 * 26
	local speedValue = text({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, PAD, 1, -(if compact then 6 else 24 + BARS)),
		Size = UDim2.fromOffset(330, if compact then 36 else 66),
		FontFace = UiKit.BoldFont,
		RichText = true,
		TextScaled = false,
		TextSize = if compact then 32 else 60,
		Text = "",
		ZIndex = 4,
		Parent = stage,
	})
	local barHost: Instance = detail
	if not compact then
		local host = frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, PAD, 1, -20),
			Size = UDim2.fromOffset(330, BARS),
			BackgroundTransparency = 1,
			ZIndex = 4,
			Parent = stage,
		})
		local rows = Instance.new("UIListLayout")
		rows.Padding = UDim.new(0, 4)
		rows.SortOrder = Enum.SortOrder.LayoutOrder
		rows.Parent = host
		barHost = host
	end
	local speedFill = statBar(barHost, 30, "TOP SPEED")
	local accelFill, accelValue = statBar(barHost, 31, "ACCELERATION")
	local handlingFill, handlingValue = statBar(barHost, 32, "HANDLING")
	local armorFill, armorValue = statBar(barHost, 33, "ARMOUR")
	local carBlurb = text({
		LayoutOrder = 40, -- the reading matter goes last
		Size = UDim2.fromOffset(INNER, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextColor3 = COLORS.Muted,
		TextWrapped = true,
		TextScaled = false,
		TextSize = if compact then 13 else 16,
		LineHeight = 1.2,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		Parent = detail,
	})

	-- The one big button: always in view.
	local actionButton = button({
		Name = "Action",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -PAD, 0.5, 0),
		Size = UDim2.fromOffset(INNER, if compact then 72 else 104),
		BackgroundColor3 = COLORS.Hero,
		Text = "",
	})
	local actionLimit = actionButton:FindFirstChildOfClass("UITextSizeConstraint")
	if actionLimit then
		actionLimit.MaxTextSize = if compact then 24 else 36
	end
	actionButton.Parent = strip
	-- Yellow with dark letters when it does something, flat grey when it can't.
	local function setAction(label: string, live: boolean, color: Color3?)
		actionButton.Text = label
		actionButton.BackgroundColor3 = if live then color or COLORS.Hero else COLORS.Disabled
		actionButton.TextColor3 = if live and not color then UiKit.Colors.Ink else COLORS.Text
	end

	local function heading(order: number, label: string): TextLabel
		return text({
			LayoutOrder = order,
			Size = UDim2.fromOffset(INNER, if compact then 20 else 26),
			FontFace = UiKit.ArcadeFont,
			TextScaled = false,
			TextSize = if compact then 15 else 20,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = label,
			Parent = detail,
		})
	end
	local upgradesHeading = heading(9, "UPGRADES")
	type UpgradeRow = { pips: { Frame }, buy: TextButton, effect: TextLabel, row: Frame }
	local upgradeRows: { [string]: UpgradeRow } = {}
	for i, upgrade in UPGRADES do
		local height = if compact then 46 else 60
		local row = frame({
			LayoutOrder = 9 + i,
			Size = UDim2.fromOffset(INNER, height),
			BackgroundColor3 = COLORS.Row,
			Parent = detail,
		})
		ArcadeLook.Tile(row, if compact then 9 else 12)
		local inset = if compact then 8 else 12
		local buyWidth = if compact then 84 else 110
		text({
			Position = UDim2.fromOffset(inset, if compact then 6 else 8),
			Size = UDim2.fromOffset(100, if compact then 16 else 22),
			FontFace = UiKit.ArcadeFont,
			TextScaled = false,
			TextSize = if compact then 15 else 17,
			Text = upgrade.label,
			Parent = row,
		})
		local effect = text({
			Position = UDim2.fromOffset(inset, if compact then 23 else 33),
			Size = UDim2.new(1, -(buyWidth + inset * 3), 0, if compact then 18 else 17),
			TextColor3 = COLORS.Muted,
			TextScaled = false,
			TextSize = 15,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = upgrade.effect,
			Parent = row,
		})
		local pips = {}
		for p = 1, 5 do
			local pip = frame({
				Position = UDim2.fromOffset(
					(if compact then 92 else 122) + (p - 1) * (if compact then 21 else 30),
					if compact then 9 else 13
				),
				Size = UDim2.fromOffset(if compact then 17 else 25, if compact then 9 else 12),
				BackgroundColor3 = COLORS.BarBack,
				Parent = row,
			})
			ArcadeLook.Fill(pip, if compact then 9 else 12)
			table.insert(pips, pip)
		end
		local buy = button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -inset, 0.5, 0),
			Size = UDim2.fromOffset(buyWidth, if compact then 34 else 42),
			BackgroundColor3 = COLORS.Buy,
			Text = "",
		})
		buy.Parent = row
		upgradeRows[upgrade.stat] = { pips = pips, buy = buy, effect = effect, row = row }
	end

	local paintHeading = heading(20, "PAINT")
	local PAINT_CELL = if compact then 40 else 48
	local PAINT_GAP = if compact then 8 else 10
	local paintRow = frame({
		LayoutOrder = 21,
		Size = UDim2.fromOffset(INNER, PAINT_CELL),
		BackgroundTransparency = 1,
		Parent = detail,
	})
	local paintGrid = Instance.new("UIGridLayout")
	paintGrid.CellSize = UDim2.fromOffset(PAINT_CELL, PAINT_CELL)
	paintGrid.CellPadding = UDim2.fromOffset(PAINT_GAP, PAINT_GAP)
	paintGrid.SortOrder = Enum.SortOrder.LayoutOrder
	paintGrid.Parent = paintRow
	local paintButtons: { TextButton } = {}
	-- Try a colour on the showroom car first; this button buys it.
	local paintApply = button({
		LayoutOrder = 22,
		Size = UDim2.fromOffset(INNER, if compact then 38 else 46),
		BackgroundColor3 = COLORS.Buy,
		Text = "",
		Visible = false,
	})
	paintApply.Parent = detail
	local tryFor: string? = nil -- car the tried-on paint belongs to

	-- State
	local state: Garage.State? = nil
	local pickedId: string? = nil
	local busy = false
	local toastToken = 0
	local shownCash = 0
	local cards: { [string]: any } = {}
	local render: () -> ()
	local filter = "ALL" -- "ALL" | "OWNED" | "1".."5" | EXOTIC_TAB
	local CONFIRM_PRICE = 50000 -- buying a car at or above this needs a second tap
	local confirmId: string? = nil
	local filterChips: { [string]: { box: Frame, label: TextLabel } } = {}

	local function showToast(message: string, ok: boolean)
		toastToken += 1
		local token = toastToken
		toast.Text = message
		toast.TextColor3 = if ok then COLORS.Text else COLORS.Bad
		toast.Visible = true
		task.delay(TOAST_SECONDS, function()
			if toastToken == token then
				toast.Visible = false
			end
		end)
	end

	local function setCash(cash: number)
		local from = shownCash
		shownCash = cash
		if from == cash then
			cashLabel.Text = UiKit.FormatCash(cash)
			return
		end
		-- Count to the new amount; flash green on a gain, red on a spend.
		cashLabel.TextColor3 = if cash > from then COLORS.Cash else COLORS.Bad
		local value = Instance.new("NumberValue")
		value.Value = from
		value.Changed:Connect(function(v)
			cashLabel.Text = UiKit.FormatCash(math.floor(v))
		end)
		local tween = TweenService:Create(value, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Value = cash })
		tween.Completed:Connect(function()
			cashLabel.Text = UiKit.FormatCash(cash)
			cashLabel.TextColor3 = COLORS.Cash
			value:Destroy()
		end)
		tween:Play()
	end

	local function pulse(target: GuiObject)
		if target:GetAttribute("GlassFace") then -- its own fill stays clear
			ArcadeKit.Flash(target)
			return
		end
		local grow = TweenService:Create(target, TweenInfo.new(0.08), { BackgroundTransparency = 0.5 })
		grow.Completed:Connect(function()
			TweenService:Create(target, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()
		end)
		grow:Play()
	end

	local function applyState(newState: Garage.State)
		state = newState
		setCash(newState.Cash)
		render()
	end

	-- Runs a server action; on success the state comes back with it (and via Changed).
	local function act(label: string, call: () -> Garage.Result, flash: GuiObject?)
		if busy then
			return
		end
		busy = true
		render()
		task.spawn(function()
			local ok, result = pcall(call)
			busy = false
			if not ok or typeof(result) ~= "table" then
				showToast("The garage didn't answer. Try again.", false)
				render()
				return
			end
			showToast(result.Message or label, result.Ok)
			if result.Ok and flash then
				pulse(flash)
			end
			if result.State then
				applyState(result.State)
			else
				render()
			end
		end)
	end

	local function maxima(): (number, number, number)
		local speed, accel, handling = 1, 1, 1
		if state then
			for _, car in state.Cars do
				speed = math.max(speed, car.MaxSpeedMph)
				accel = math.max(accel, car.AccelMph)
				handling = math.max(handling, car.Handling)
			end
		end
		return speed, accel, handling
	end

	-- Swap the preview model when the picked car or its paint changes.
	-- Colours the preview car: the paint being tried on, else the car's own paint, else the
	-- factory colour. Only the showroom copy changes; nothing is bought.
	local function paintPreview(car: Garage.CarInfo)
		local paints = state and (state :: any).Paints
		local index = tryPaint or car.Paint or 0
		local paint = if index > 0 and typeof(paints) == "table" then paints[index] else nil
		for _, part in paintedParts do
			part.Color = paint or factoryColors[part] or part.Color
		end
	end

	-- Swap the showroom car when the picked car changes; repaint it when the paint does.
	-- With no `car` it shows the mystery car `id` instead, blacked out while `dark`.
	local function showPreview(car: Garage.CarInfo?, id: string, dark: boolean)
		mysteryMark.Visible = dark
		turntableRing.Color = if car then COLORS.Accent else EXOTIC_COLOR
		-- Backlit in the tier's colour, so a blacked-out car reads as a shape.
		backlight.ImageColor3 = if dark then EXOTIC_COLOR else COLORS.Accent
		backlight.ImageTransparency = if dark then 0 else 0.45
		local key = if dark then MYSTERY .. id else id
		if key == previewKey then
			if car then
				paintPreview(car)
			end
			return
		end
		previewKey = key
		if previewModel then
			previewModel:Destroy()
			previewModel = nil
		end
		table.clear(paintedParts)
		table.clear(factoryColors)
		local template = vehicleTemplate(id)
		previewNote.Visible = template == nil and not dark
		turntable.Transparency = if template then 0 else 1
		turntableRing.Transparency = if template then 0 else 1
		if not template then
			return
		end
		local model = template:Clone()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				if d.Transparency >= 0.99 then
					d:Destroy() -- hitboxes / physics boxes would spoil the framing
				elseif dark then
					d.Color = Color3.fromRGB(4, 3, 8)
					d.Material = Enum.Material.SmoothPlastic
					d.Reflectance = 0
					d.Transparency = 0
					if d:IsA("MeshPart") then
						d.TextureID = ""
					end
				elseif PAINTED_PARTS[d.Name] then
					table.insert(paintedParts, d)
					factoryColors[d] = d.Color
				end
			elseif
				d:IsA("Script")
				or d:IsA("LocalScript")
				or d:IsA("Sound")
				-- Nothing may give the mystery car away.
				or (dark and (d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("SurfaceGui")))
			then
				d:Destroy()
			end
		end
		UiKit.PreviewGlass(model)
		local box, size = model:GetBoundingBox()
		previewCentre = box.Position
		-- Fit the whole car (its bounding sphere) in the view, with a little room.
		local sphere = size.Magnitude / 2
		previewRadius = sphere / math.sin(math.rad(previewCamera.FieldOfView / 2)) * (if compact then 0.76 else 0.68)
		-- Turntable under the wheels.
		local floorY = box.Position.Y - size.Y / 2
		local diameter = math.max(size.X, size.Z) * 1.05
		turntable.Size = Vector3.new(0.6, diameter, diameter)
		turntable.CFrame = CFrame.new(previewCentre.X, floorY - 0.3, previewCentre.Z)
			* CFrame.Angles(0, 0, math.rad(90))
		turntableRing.Size = Vector3.new(0.24, diameter + 0.4, diameter + 0.4)
		turntableRing.CFrame = turntable.CFrame * CFrame.new(-0.2, 0, 0)
		-- Cylinders have flat sides in this view: two turned copies of each read as round.
		for i, copy in turntableCopies do
			local of = if i <= 2 then turntable else turntableRing
			copy.Size = of.Size
			copy.CFrame = of.CFrame * CFrame.Angles(math.rad(if i % 2 == 0 then 10 else 5), 0, 0)
			copy.Color = of.Color
			copy.Transparency = of.Transparency
		end
		previewCentre -= Vector3.new(0, size.Y * 0.2, 0) -- aim a little low so the turntable fits too
		model.Parent = preview
		previewModel = model
		if car then
			paintPreview(car)
		end
	end

	-- Top-speed records per car (Nafis Server/TopSpeedBoard, remote Nafis_TopSpeed), cached 30 s.
	local boards: { [string]: { at: number, rows: { any }? } } = {}
	local function boardText(id: string): string?
		local entry = boards[id]
		if not entry or os.clock() - entry.at > 30 then
			boards[id] = { at = os.clock(), rows = entry and entry.rows }
			task.spawn(function()
				local remotes = ReplicatedStorage:FindFirstChild("Nafis")
					and ReplicatedStorage.Nafis:FindFirstChild("Remotes")
				local remote = remotes and remotes:FindFirstChild("Nafis_TopSpeed")
				if not remote then
					return
				end
				local ok, rows = pcall(function()
					return (remote :: RemoteFunction):InvokeServer(id)
				end)
				if ok and type(rows) == "table" then
					boards[id] = { at = os.clock(), rows = rows }
					if pickedId == id then
						render()
					end
				end
			end)
		end
		local rows = entry and entry.rows
		if not rows or #rows == 0 then
			return nil
		end
		local parts = {}
		for i = 1, math.min(3, #rows) do
			table.insert(parts, `{i}. {rows[i].Name} {math.floor(rows[i].Mph)}`)
		end
		return "TOP SPEED: " .. table.concat(parts, "  ·  ") .. " mph"
	end

	local function findCar(id: string?): Garage.CarInfo?
		if not state or not id then
			return nil
		end
		for _, car in state.Cars do
			if car.Id == id then
				return car
			end
		end
		return nil
	end

	local function setBar(fill: Frame, fraction: number)
		TweenService:Create(
			fill,
			TweenInfo.new(0.3, Enum.EasingStyle.Quad),
			{ Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1) }
		):Play()
	end

	local CHIPS = { "ALL", "OWNED", "1", "2", "3", "4", "5", EXOTIC_TAB }
	local function chipColor(name: string): Color3
		if #name > 1 then
			return COLORS.Text
		end
		return if name == EXOTIC_TAB then EXOTIC_COLOR else rankColor(Config.MysteryBox.TierRarity[tonumber(name) or 1])
	end
	for i, name in CHIPS do
		local wide = if name == "OWNED" then 118 elseif name == "ALL" then 84 elseif name == EXOTIC_TAB then 88 else 60
		local height = HEAD - (if compact then 14 else 34)
		local chip = Instance.new("TextButton")
		chip.Name = name
		chip.LayoutOrder = i
		chip.Size = UDim2.fromOffset(if compact then math.floor(wide * 0.68) else wide, height)
		chip.BackgroundTransparency = 1
		chip.AutoButtonColor = false
		chip.Text = ""
		chip.Parent = filterRow
		local box = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.Row, Parent = chip })
		ArcadeLook.Face(box, height)
		local label = text({
			Size = UDim2.fromScale(1, 1),
			FontFace = UiKit.ArcadeFont,
			TextColor3 = chipColor(name),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextScaled = false,
			TextSize = if compact then 13 else 18,
			Text = if #name > 1 then name else `T{name}`,
			ZIndex = 5,
			Parent = chip,
		})
		UiKit.Juice(chip)
		chip.Activated:Connect(function()
			filter = name
			listPane.CanvasPosition = Vector2.zero
			render()
		end)
		filterChips[name] = { box = box, label = label }
	end

	-- One card: a still picture of the car, its name, and what it costs or that it is yours.
	-- Pictures are made one a frame, and only for cards that have been on show.
	type Card = {
		card: TextButton,
		tag: TextLabel,
		name: TextLabel,
		pick: UIStroke,
		rim: ImageLabel,
		thumb: ViewportFrame,
		parts: { [BasePart]: Color3 }?,
	}
	local thumbQueue: { () -> () } = {}
	local thumbsRunning = false
	local function runThumbs()
		if thumbsRunning then
			return
		end
		thumbsRunning = true
		task.spawn(function()
			while #thumbQueue > 0 do
				if panel.Visible then
					table.remove(thumbQueue, 1)()
				end
				RunService.Heartbeat:Wait()
			end
			thumbsRunning = false
		end)
	end
	local function makeCard(key: string, tint: Color3): Card
		local card = button({
			Size = UDim2.fromOffset(CARD.X, CARD.Y),
			BackgroundColor3 = COLORS.Row,
			BackgroundTransparency = 1, -- a tile, not a button's glass
			Text = "",
		})
		local padding = card:FindFirstChildOfClass("UIPadding")
		if padding then
			padding:Destroy()
		end
		card.BackgroundTransparency = 0
		local rim = ArcadeLook.Tile(card, if compact then 10 else 14, tint)
		local pick = Instance.new("UIStroke")
		pick.Name = "Pick"
		pick.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pick.Color = COLORS.Accent
		pick.Thickness = if compact then 3 else 4
		pick.Enabled = false
		pick.Parent = card
		local thumb = Instance.new("ViewportFrame")
		thumb.Name = "Picture"
		thumb.Position = UDim2.fromOffset(4, 2)
		thumb.Size = UDim2.new(1, -8, 0, if compact then 54 else 104)
		thumb.BackgroundTransparency = 1
		thumb.Ambient = Color3.fromRGB(150, 150, 165)
		thumb.LightColor = Color3.fromRGB(255, 248, 235)
		thumb.LightDirection = Vector3.new(-1, -1.4, -0.6)
		thumb.Parent = card
		local inset = if compact then 9 else 14
		local name = text({
			Name = "CarName",
			Position = UDim2.fromOffset(inset, if compact then 55 else 106),
			Size = UDim2.new(1, -inset * 2, 0, if compact then 18 else 24),
			FontFace = UiKit.BoldFont,
			TextScaled = false,
			TextSize = if compact then 14 else 18,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = "",
			Parent = card,
		})
		local tag = text({
			Position = UDim2.fromOffset(inset, if compact then 73 else 132),
			Size = UDim2.new(1, -inset * 2, 0, if compact then 16 else 20),
			TextColor3 = COLORS.Muted,
			TextScaled = false,
			TextSize = if compact then 15 else 16,
			Text = "",
			Parent = card,
		})
		card.Parent = listPane
		card.Activated:Connect(function()
			pickedId = key
			render()
		end)
		return { card = card, tag = tag, name = name, pick = pick, rim = rim, thumb = thumb }
	end
	local function paintThumb(entry: Card, paint: Color3?)
		for part, factory in entry.parts or {} do
			part.Color = paint or factory
		end
	end
	local function wantThumb(entry: Card, id: string, paint: Color3?)
		if entry.thumb:GetAttribute("Asked") then
			paintThumb(entry, paint)
			return
		end
		entry.thumb:SetAttribute("Asked", true)
		table.insert(thumbQueue, function()
			local template = vehicleTemplate(id)
			if not template then
				entry.thumb:SetAttribute("Asked", nil)
				return
			end
			local parts: { [BasePart]: Color3 } = {}
			local model = template:Clone()
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					if d.Transparency >= 0.99 then
						d:Destroy()
					else
						d.Anchored = true
						if PAINTED_PARTS[d.Name] then
							parts[d] = d.Color
						end
					end
				elseif d:IsA("LuaSourceContainer") or d:IsA("Sound") then
					d:Destroy()
				end
			end
			UiKit.PreviewGlass(model)
			local box, size = model:GetBoundingBox()
			local camera = Instance.new("Camera")
			camera.FieldOfView = 20
			local far = math.max(size.Z, size.X) * (if compact then 2 else 1.85)
			camera.CFrame = CFrame.lookAt(
				box.Position
					+ box.LookVector * far * 0.75
					+ box.RightVector * far * 0.62
					+ Vector3.new(0, far * 0.16, 0),
				box.Position
			)
			camera.Parent = entry.thumb
			entry.thumb.CurrentCamera = camera
			model.Parent = entry.thumb
			entry.parts = parts
			paintThumb(entry, paint)
		end)
		runThumbs()
	end

	render = function()
		local current = state
		if not current then
			return
		end
		-- A mystery card whose car you have since won becomes that car.
		local mysteryId = if pickedId and pickedId:sub(1, #MYSTERY) == MYSTERY then pickedId:sub(#MYSTERY + 1) else nil
		if mysteryId and findCar(mysteryId) then
			pickedId = mysteryId
			mysteryId = nil
		end
		if not mysteryId and not findCar(pickedId) then
			pickedId = current.Selected
		end
		local owned, exoticsOwned = 0, 0
		for _, car in current.Cars do
			if car.Owned then
				owned += 1
				if isExotic(car.Id) then
					exoticsOwned += 1
				end
			end
		end
		-- The last tier stays a mystery until you win your first car from it.
		local revealed = exoticsOwned > 0
		ownedCount.Text = `{owned} / {#current.Cars} OWNED`
		filterChips[EXOTIC_TAB].label.Text = if revealed then "T6" else "? ? ?"

		-- Car cards
		for i, car in current.Cars do
			local entry = cards[car.Id]
			if not entry then
				entry = makeCard(car.Id, select(2, shownRank(car)))
				entry.name.Text = car.DisplayName
				cards[car.Id] = entry
			end
			entry.tag.Text = if car.Selected
				then "DRIVING"
				elseif car.Owned then `{math.floor(car.MaxSpeedMph)} mph`
				else UiKit.FormatCash(car.Price)
			entry.tag.TextColor3 = if car.Selected
				then COLORS.Accent
				elseif car.Owned then COLORS.Muted
				elseif current.Cash >= car.Price then COLORS.Cash
				else COLORS.Bad
			entry.card.BackgroundColor3 = if car.Id == pickedId then COLORS.RowPicked else COLORS.Row
			entry.pick.Enabled = car.Id == pickedId
			-- Grouped by tier (cheapest first inside a tier); hidden when filtered out.
			local tab = if isExotic(car.Id) then EXOTIC_TAB else tostring(car.Tier or 1)
			entry.card.LayoutOrder = (tonumber(tab) or 1) * 100 + i
			entry.card.Visible = filter == "ALL" or (filter == "OWNED" and car.Owned) or filter == tab
			if entry.card.Visible then
				local palette = (current :: any).Paints
				local paint = if (car.Paint or 0) > 0 and typeof(palette) == "table" then palette[car.Paint] else nil
				wantThumb(entry, car.Id, paint)
			end
		end
		-- Mystery tier: a card for each car you have not won yet. Names only show once the tier
		-- is revealed.
		for i, id in ExoticConfig.Ids do
			local key = MYSTERY .. id
			local entry = cards[key]
			if not entry then
				entry = makeCard(key, EXOTIC_COLOR)
				entry.card.LayoutOrder = 650 + i
				text({
					Name = "Mark",
					Position = entry.thumb.Position,
					Size = entry.thumb.Size,
					FontFace = UiKit.ArcadeFont,
					TextColor3 = EXOTIC_COLOR,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextScaled = false,
					TextSize = if compact then 38 else 68,
					Text = "?",
					Parent = entry.card,
				})
				entry.tag.TextColor3 = EXOTIC_COLOR:Lerp(COLORS.Text, 0.35)
				cards[key] = entry
			end
			entry.name.Text = if revealed then ExoticConfig.DisplayNames[id] or id else "? ? ?"
			entry.tag.Text = if revealed then "NOT WON YET" else "LOCKED"
			entry.card.BackgroundColor3 = if key == pickedId then COLORS.RowPicked else COLORS.Row
			entry.pick.Enabled = key == pickedId
			entry.card.Visible = findCar(id) == nil and (filter == "ALL" or filter == EXOTIC_TAB)
		end
		for name, chip in filterChips do
			chip.box.BackgroundColor3 = if name ~= filter
				then Color3.fromRGB(46, 40, 92)
				elseif #name > 1 then Color3.fromRGB(0, 150, 215)
				else chipColor(name):Lerp(UiKit.Colors.Ink, 0.15)
			chip.label.TextColor3 = if name == filter then COLORS.Text else chipColor(name)
		end

		-- A mystery car: its shape, no numbers, and where to look for it.
		if mysteryId then
			tryPaint = nil
			secret = if revealed then nil else mysteryId
			carBlurb.TextSize = if compact then 17 else 23
			carBlurb.TextColor3 = EXOTIC_COLOR:Lerp(COLORS.Text, 0.45)
			carName.Text = if revealed then ExoticConfig.DisplayNames[mysteryId] or mysteryId else "? ? ?"
			carSub.Text = if revealed then `{string.upper(ExoticConfig.Rank)}  ·  NOT WON YET` else "ENCRYPTED"
			carSub.TextColor3 = if revealed then EXOTIC_COLOR:Lerp(COLORS.Text, 0.35) else COLORS.Text
			showPreview(nil, mysteryId, not revealed)
			carBlurb.Text = if revealed
				then "Never sold. Win it from a Midnight Box, or from the rolls you earn by driving."
				else "UNLOCK WITH  ? ? ?" -- the hint under it is written in RenderStepped
			carBlurb.Visible = true
			for _, fill in { speedFill, accelFill, handlingFill, armorFill } do
				setBar(fill, 0)
			end
			for _, value in { accelValue, handlingValue, armorValue } do
				value.Text = "? ? ?"
			end
			speedValue.Text = "? ? ?"
			setAction("OPEN BOXES", true, EXOTIC_COLOR)
			upgradesHeading.Visible = false
			for _, row in upgradeRows do
				row.row.Visible = false
			end
			paintHeading.Visible = false
			paintRow.Visible = false
			paintApply.Visible = false
			return
		end

		-- Details of the picked car
		local car = findCar(pickedId)
		if not car then
			return
		end
		local maxSpeed, maxAccel, maxHandling = maxima()
		secret = nil
		carBlurb.TextSize = if compact then 13 else 16
		carBlurb.TextColor3 = COLORS.Muted
		carName.Text = string.upper(car.DisplayName)
		if tryFor ~= car.Id then
			tryPaint = nil -- a tried-on colour belongs to the car it was tried on
			tryFor = car.Id
		end
		showPreview(car, car.Id, false)
		local rankText, rankTint = shownRank(car)
		-- Stars out of 7 and the real car's stock specs (Garage.Get: Stars, Real).
		local stars = tonumber((car :: any).Stars) or 0
		local starText = if stars > 0 then `  ·  {string.rep("★", stars)}{string.rep("☆", 7 - stars)}` else ""
		local real = (car :: any).Real
		local engineText = if real and real.EngineName then real.EngineName else (car.Engine or "")
		carSub.Text = `{rankText}  ·  {engineText}{starText}`
		carSub.TextColor3 = rankTint
		local specs = if real
			then `{real.Hp} hp  ·  {real.Torque} lb-ft  ·  0-60 {real.ZeroTo60}s  ·  {real.TopMph} mph  ·  {real.Drive}`
			else nil
		carBlurb.Text = if specs and car.Blurb then `{specs}\n{car.Blurb}` else (specs or car.Blurb or "")
		local tuned = (car :: any).TuneSummary
		if car.Owned and tuned then
			carBlurb.Text ..= `\nTUNED: {tuned}  (tune it in a tuning garage: G on the map)`
		end
		local records = boardText(car.Id)
		if records then
			carBlurb.Text ..= `\n{records}`
		end
		carBlurb.Visible = carBlurb.Text ~= ""
		-- Compare with the car you drive: green / red difference after each value.
		local driving = findCar(current.Selected)
		local function delta(mine: number, other: number?): string
			if not driving or driving.Id == car.Id or other == nil then
				return ""
			end
			local d = math.floor(mine) - math.floor(other)
			if d == 0 then
				return ""
			end
			local color = if d > 0 then "#5BE37D" else "#FF6B6B"
			return ` <font size="13" color="{color}">{if d > 0 then "+" else ""}{d}</font>`
		end
		setBar(speedFill, car.MaxSpeedMph / maxSpeed)
		speedValue.Text = `{math.floor(car.MaxSpeedMph)}<font size="{if compact then 14 else 20}"> MPH </font>{delta(
			car.MaxSpeedMph,
			driving and driving.MaxSpeedMph
		)}`
		setBar(accelFill, car.AccelMph / maxAccel)
		accelValue.Text = `{math.floor(car.AccelMph)}{delta(car.AccelMph, driving and driving.AccelMph)}`
		setBar(handlingFill, car.Handling / maxHandling)
		handlingValue.Text = `{math.floor(car.Handling)}{delta(car.Handling, driving and driving.Handling)}`
		setBar(armorFill, (car.Armor or 0) / 80)
		armorValue.Text = `{math.floor(car.Armor or 0)}%{delta(car.Armor or 0, driving and (driving.Armor or 0))}`

		local lockedLevel = levelLock(car)
		if car.Selected then
			setAction("DRIVING", false)
		elseif lockedLevel then
			-- Locked by car tier: you need the level first (Config.Progress.CarLevelGates).
			setAction(`NEEDS LEVEL {lockedLevel}`, false)
		elseif car.Owned then
			setAction("DRIVE", not busy)
		elseif current.Cash >= car.Price then
			setAction(`BUY  {UiKit.FormatCash(car.Price)}`, not busy)
		else
			setAction(`NEED {UiKit.FormatCash(car.Price - current.Cash)} MORE`, false)
		end

		-- Upgrades and paint only for owned cars.
		upgradesHeading.Visible = car.Owned
		-- Paint shows for every car: try colours on in the showroom before buying.
		paintHeading.Visible = true
		paintRow.Visible = true
		for _, upgrade in UPGRADES do
			local row = upgradeRows[upgrade.stat]
			row.row.Visible = car.Owned
			local level = if car.Upgrades then (car.Upgrades :: any)[upgrade.stat] or 0 else 0
			for p, pip in row.pips do
				pip.BackgroundColor3 = if p <= level then COLORS.Accent else COLORS.BarBack
			end
			local price = if car.UpgradePrices then (car.UpgradePrices :: any)[upgrade.stat] else nil
			if price == nil then
				row.buy.Text = "MAX"
				row.buy.BackgroundColor3 = COLORS.Disabled
				row.buy.AutoButtonColor = false
			else
				local affordable = current.Cash >= price
				row.buy.Text = UiKit.FormatCash(price)
				row.buy.BackgroundColor3 = if affordable then COLORS.Buy else COLORS.Disabled
				row.buy.AutoButtonColor = affordable and not busy
			end
		end

		-- Paint swatches: factory (0) + the palette.
		local paints = current.Paints or {}
		-- Ranked paints (Nafis's PaintInfo, once the server sends it): name, rank, price each.
		local info = (current :: any).PaintInfo
		local tried = if tryPaint and tryPaint > 0 and typeof(info) == "table" then info[tryPaint] else nil
		paintHeading.Text = if tried
			then `PAINT  ·  {string.upper(tried.Name or "")}  ·  {string.upper(tried.Rank or "")}`
			else "PAINT"
		paintHeading.TextColor3 = if tried then rankColor(tried.Rank) else COLORS.Text
		local trying = tryPaint ~= nil and tryPaint ~= car.Paint
		paintApply.Visible = trying
		if trying then
			local price = paintPrice(current, tryPaint :: number)
			if car.Owned then
				local affordable = current.Cash >= price
				paintApply.Text = if price == 0
					then "BACK TO FACTORY COLOUR (FREE)"
					else `APPLY THIS PAINT  ·  {UiKit.FormatCash(price)}`
				paintApply.BackgroundColor3 = if affordable then COLORS.Buy else COLORS.Disabled
				paintApply.AutoButtonColor = affordable and not busy
			else
				paintApply.Text = "BUY THE CAR TO KEEP THIS PAINT"
				paintApply.BackgroundColor3 = COLORS.Disabled
				paintApply.AutoButtonColor = false
			end
		end
		for index = 0, #paints do
			local swatch = paintButtons[index + 1]
			if not swatch then
				swatch = button({
					LayoutOrder = index,
					BackgroundColor3 = if index == 0 then COLORS.Row else paints[index],
					Text = if index == 0 then "F" else "",
				})
				swatch.Parent = paintRow
				local rank = if index > 0 and typeof(info) == "table" and info[index] then info[index].Rank else nil
				if rank and rank ~= "Common" then
					-- A rank-coloured bar along the bottom of rarer paints.
					local bar = Instance.new("Frame")
					bar.Name = "Rank"
					bar.AnchorPoint = Vector2.new(0.5, 1)
					bar.Position = UDim2.new(0.5, 0, 1, -2)
					bar.Size = UDim2.new(0.8, 0, 0, 4)
					bar.BorderSizePixel = 0
					bar.BackgroundColor3 = rankColor(rank)
					bar.Parent = swatch
				end
				local stroke = Instance.new("UIStroke")
				stroke.Name = "Picked"
				stroke.Thickness = 3
				stroke.Color = COLORS.Accent
				stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				stroke.Parent = swatch
				local paintIndex = index
				swatch.Activated:Connect(function()
					-- Try it on (the showroom car repaints); APPLY buys it.
					tryPaint = paintIndex
					render()
				end)
				paintButtons[index + 1] = swatch
			end
			local stroke = swatch:FindFirstChild("Picked") :: UIStroke
			-- Picked (tried on) = gold, isCurrent paint while trying another = white, others a
			-- thin grey outline so dark colours (black) still read on the dark panel.
			local shown = if tryPaint ~= nil then tryPaint else car.Paint
			local isCurrent = tryPaint ~= nil and tryPaint ~= car.Paint and car.Paint == index
			stroke.Enabled = true
			stroke.Thickness = if shown == index or isCurrent then 3 else 1
			stroke.Color = if shown == index
				then COLORS.Accent
				elseif isCurrent then COLORS.Text
				else Color3.fromRGB(80, 82, 96)
		end
		local perRow = math.max(math.floor((INNER + PAINT_GAP) / (PAINT_CELL + PAINT_GAP)), 1)
		local rows = math.ceil((#paints + 1) / perRow)
		paintRow.Size = UDim2.fromOffset(INNER, rows * (PAINT_CELL + PAINT_GAP) - PAINT_GAP)
	end

	paintApply.Activated:Connect(function()
		local current = state
		local car = findCar(pickedId)
		local index = tryPaint
		if not current or not car or busy or index == nil or not car.Owned or index == car.Paint then
			return
		end
		local price = paintPrice(current, index)
		if current.Cash < price then
			showToast("Not enough cash for this paint", false)
			return
		end
		local id = car.Id
		act("Painted", function()
			local result = Garage.Paint(id, index)
			if typeof(result) == "table" and result.Ok then
				tryPaint = nil
			end
			return result
		end, paintApply)
	end)

	actionButton.Activated:Connect(function()
		if pickedId and pickedId:sub(1, #MYSTERY) == MYSTERY then
			local localPlayer = Players.LocalPlayer
			localPlayer:SetAttribute("OpenPanel", "MysteryBox")
			task.delay(0.1, function()
				if localPlayer:GetAttribute("OpenPanel") == "MysteryBox" then
					localPlayer:SetAttribute("OpenPanel", nil)
				end
			end)
			return
		end
		local current = state
		local car = findCar(pickedId)
		if not current or not car or busy or car.Selected then
			return
		end
		local lockedLevel = levelLock(car)
		if lockedLevel then
			showToast(`This car unlocks at level {lockedLevel}`, false)
			return
		end
		local id = car.Id
		if car.Owned then
			act("Selected", function()
				return Garage.Select(id)
			end, actionButton)
		elseif current.Cash >= car.Price then
			-- Expensive cars need a second tap within 3 seconds.
			if car.Price >= CONFIRM_PRICE and confirmId ~= id then
				confirmId = id
				actionButton.Text = `TAP AGAIN TO BUY  {UiKit.FormatCash(car.Price)}`
				task.delay(3, function()
					if confirmId == id then
						confirmId = nil
						render()
					end
				end)
				return
			end
			confirmId = nil
			act("Bought", function()
				local result = Garage.Buy(id)
				if typeof(result) == "table" and result.Ok then
					Moments.NewCar(preview)
				end
				return result
			end, actionButton)
		else
			showToast(`Not enough cash: {UiKit.FormatCash(car.Price - current.Cash)} more`, false)
		end
	end)
	for _, upgrade in UPGRADES do
		local row = upgradeRows[upgrade.stat]
		local stat = upgrade.stat
		row.buy.Activated:Connect(function()
			local car = findCar(pickedId)
			local current = state
			if not car or not current or busy then
				return
			end
			local price = if car.UpgradePrices then (car.UpgradePrices :: any)[stat] else nil
			if price == nil then
				return
			end
			if current.Cash < price then
				showToast(`Not enough cash: {UiKit.FormatCash(price - current.Cash)} more`, false)
				return
			end
			local id = car.Id
			act("Upgraded", function()
				return Garage.Upgrade(id, stat)
			end, row.row)
		end)
	end

	local function refresh()
		task.spawn(function()
			local ok, result = pcall(Garage.Get)
			if ok and typeof(result) == "table" then
				applyState(result)
			end
		end)
	end

	-- Brings the picked car's card into view.
	local function showPicked()
		local entry = pickedId and cards[pickedId]
		if entry and entry.card.Visible then
			local left = (entry.card.AbsolutePosition.X - listPane.AbsolutePosition.X) / rootScale.Scale
			local width = listPane.AbsoluteSize.X / rootScale.Scale
			if left < 0 or left + CARD.X > width then
				listPane.CanvasPosition += Vector2.new((left - (width - CARD.X) / 2) * rootScale.Scale, 0)
			end
		end
	end
	local function setOpen(open: boolean)
		if open and not panel.Visible then
			task.delay(0.35, showPicked) -- once the panel has popped open and the cards are laid out
		end
		panel.Visible = open
		Players.LocalPlayer:SetAttribute("GarageMode", if open then true else nil)
		if open then
			fitRoot()
			refresh()
		end
	end

	-- TUNE: only while the car is in a tuning garage (Server/TuneGarages sets GarageTier; the
	-- highway warehouse sets TuningShop). Asks the tuning shop to open (it checks the garage's
	-- tier and that the car is stopped); the garage closes only if the shop actually opened.
	local function updateTune()
		local localPlayer = Players.LocalPlayer
		tuneButton.Visible = localPlayer:GetAttribute("GarageTier") ~= nil
			or localPlayer:GetAttribute("TuningShop") == true
	end
	updateTune()
	Players.LocalPlayer:GetAttributeChangedSignal("GarageTier"):Connect(updateTune)
	Players.LocalPlayer:GetAttributeChangedSignal("TuningShop"):Connect(updateTune)
	tuneButton.Activated:Connect(function()
		local localPlayer = Players.LocalPlayer
		localPlayer:SetAttribute("OpenTuning", os.clock())
		if localPlayer:GetAttribute("InTuning") then
			setOpen(false)
		end
	end)

	-- Orbit the preview camera while the garage is open.
	RunService.RenderStepped:Connect(function(dt)
		if not panel.Visible or not previewModel then
			return
		end
		if secret then
			local hint = "FOUND AFTER MIDNIGHT\n" .. (HINTS[secret] or "")
			carBlurb.Text = "UNLOCK WITH  ? ? ?\n" .. encrypt(hint, os.clock())
		end
		-- Turns by itself unless someone dragged it in the last 2.5 s.
		if not dragging and os.clock() - lastTouched > 2.5 then
			previewYaw += dt * PREVIEW_SPIN
		end
		local distance = previewRadius * previewZoom
		local flat = math.cos(previewPitch) * distance
		local eye = previewCentre
			+ Vector3.new(math.sin(previewYaw) * flat, math.sin(previewPitch) * distance, math.cos(previewYaw) * flat)
		-- The car stands right of centre, clear of its name and numbers on the left.
		local aside = CFrame.new((if compact then -0.14 else -0.12) * distance, 0, 0)
		previewCamera.CFrame = CFrame.lookAt(eye, previewCentre) * aside
	end)
	UiKit.PanelTab("Garage", 1, "GARAGE", "G", panel, setOpen)
	UiKit.OnOpenPanel("Garage", function()
		setOpen(true)
	end)
	-- Studio tests: player attribute DevGaragePick = car id picks that car (chip/card clicks can't be simulated).
	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("DevGaragePick"):Connect(function()
			local id = player:GetAttribute("DevGaragePick")
			if type(id) == "string" then
				pickedId = id
				render()
			end
		end)
		player:GetAttributeChangedSignal("DevGarageFilter"):Connect(function()
			local name = player:GetAttribute("DevGarageFilter")
			if type(name) == "string" and filterChips[name] then
				filter = name
				render()
			end
		end)
	end
	openButton.Activated:Connect(function()
		setOpen(not panel.Visible)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == TOGGLE_KEY then
			setOpen(not panel.Visible)
		end
	end)

	task.spawn(function()
		Garage.Changed:Connect(function(newState: Garage.State)
			applyState(newState)
		end)
	end)
	refresh()

	gui.Parent = player:WaitForChild("PlayerGui")
	fitRoot()
end

return GarageShop
