--!strict
-- Garage: the car shop and workshop. Talks only to the contract's client API,
-- ReplicatedStorage.Shared.Garage (Nafis's server validates every buy, upgrade and paint,
-- and owns cash, cars and saves).
--
-- Open/close: the GARAGE menu button or the G key.
--   Left:  every car as a card (tier, price or OWNED / DRIVING).
--   Right: the picked car - a turning 3D preview in your paint, blurb, engine, stat bars (best car = full bar), the main
--          action (BUY / DRIVE / DRIVING), four upgrades with level pips and prices,
--          and the paint palette.
--   Top:   your cash, counting up or down when it changes; server messages as a toast.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Garage = require(ReplicatedStorage.Shared.Garage)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)
local Moments = require(script.Parent.Moments)

local TOGGLE_KEY = Enum.KeyCode.G
local TOAST_SECONDS = 2.5
local CARD_HEIGHT = 72

local COLORS = {
	Panel = Color3.fromRGB(14, 14, 18),
	Pane = Color3.fromRGB(22, 22, 28),
	Row = Color3.fromRGB(32, 32, 40),
	RowPicked = Color3.fromRGB(52, 46, 20),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(165, 165, 178),
	Accent = Color3.fromRGB(255, 214, 10),
	Buy = Color3.fromRGB(40, 170, 90),
	Drive = Color3.fromRGB(40, 110, 220),
	Disabled = Color3.fromRGB(66, 66, 74),
	Bad = Color3.fromRGB(255, 80, 80),
	BarBack = Color3.fromRGB(10, 10, 14),
}
local UPGRADES = {
	{ stat = "Engine", label = "ENGINE", effect = "+3.5% top speed, +7% acceleration per level" },
	{ stat = "Grip", label = "GRIP", effect = "Sharper, quicker steering, +6% grip per level" },
	{ stat = "Armor", label = "ARMOUR", effect = "-10% crash and blast damage per level" },
	{ stat = "Nitro", label = "NITRO", effect = "+12% boost power and refill per level" },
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
	return UiKit.Text(props)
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
local MYSTERY = "mystery:" -- pickedId prefix of a mystery card (then the car id)
local function isExotic(id: string): boolean
	return table.find(ExoticConfig.Ids, id) ~= nil
end

local function statBar(parent: Instance, order: number, label: string): (Frame, TextLabel)
	local row =
		frame({ LayoutOrder = order, Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Parent = parent })
	text({
		Position = UDim2.fromScale(0, 0.08),
		Size = UDim2.fromScale(0.29, 0.84),
		TextColor3 = COLORS.Muted,
		Text = label,
		Parent = row,
	})
	local back = frame({
		Position = UDim2.fromScale(0.3, 0.3),
		Size = UDim2.fromScale(0.42, 0.4),
		BackgroundColor3 = COLORS.BarBack,
		Parent = row,
	})
	UiKit.Corner(back, 4)
	local fill = frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.Accent, Parent = back })
	UiKit.Corner(fill, 4)
	local value = text({
		Position = UDim2.fromScale(0.73, 0),
		Size = UDim2.fromScale(0.27, 1),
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
	local compact = UiKit.IsCompact()

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurGarage"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 45 -- above Nafis's main menu (40), so it opens from there too
	gui:SetAttribute("Owner", Names.Owner)

	local openButton = UiKit.MenuButton("GarageButton", "GARAGE", "G", 1)

	local panel = frame({
		Name = "Garage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(if compact then 0.96 else 0.8, if compact then 0.94 else 0.86),
		BackgroundColor3 = COLORS.Panel,
		BackgroundTransparency = 0.04,
		Visible = false,
		Parent = gui,
	})
	UiKit.Corner(panel, 16)
	UiKit.ExclusivePanel(panel) -- one big panel at a time
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(560, 300)
	limit.MaxSize = Vector2.new(1160, 740)
	limit.Parent = panel

	-- One spacing scale for the whole screen: `margin` round the edge, `gap` between panes.
	local margin = if compact then 12 else 24
	local gap = if compact then 8 else 16
	local headerHeight = if compact then 34 else 44
	local chipHeight = if compact then 30 else 36
	local filterTop = margin + headerHeight + gap
	local bodyTop = filterTop + chipHeight + gap
	local actionHeight = if compact then 42 else 54
	local LEFT = 0.36 -- share of the width the car list takes

	-- Top bar
	text({
		Position = UDim2.fromOffset(margin, margin),
		Size = UDim2.new(0.3, 0, 0, headerHeight),
		FontFace = UiKit.BoldFont,
		Name = "Title",
		Text = "GARAGE",
		Parent = panel,
	})
	-- Buttons, cash and close sit in one row, so a hidden button never leaves a hole.
	local topRow = frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -margin, 0, margin),
		Size = UDim2.new(0.68, 0, 0, headerHeight),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Padding = UDim.new(0, if compact then 8 else 12)
	topLayout.Parent = topRow
	local cashPill = frame({
		LayoutOrder = 3,
		Size = UDim2.new(0, if compact then 150 else 204, 1, 0),
		BackgroundColor3 = COLORS.Pane,
		Parent = topRow,
	})
	UiKit.Corner(cashPill, 22)
	local cashLabel = text({
		Size = UDim2.new(1, -32, 0.56, 0),
		Position = UDim2.new(0, 16, 0.22, 0),
		FontFace = UiKit.BoldFont,
		TextColor3 = COLORS.Buy,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "$0",
		Parent = cashPill,
	})
	local close = button({
		Name = "Close",
		LayoutOrder = 4,
		Size = UDim2.new(0, if compact then 40 else 48, 1, 0),
		BackgroundColor3 = COLORS.Row,
		Text = "X",
	})
	close.Parent = topRow
	-- TUNE shows only while the car is in a tuning garage (updateTune below); opening it hands over to
	-- the tuning shop, which checks the garage's tier and that the car is stopped.
	local tuneButton = button({
		Name = "TuneButton",
		LayoutOrder = 2,
		Size = UDim2.new(0, if compact then 84 else 112, 1, 0),
		BackgroundColor3 = COLORS.Buy,
		Text = "TUNE",
	})
	tuneButton.Parent = topRow
	-- NITRO: your nitro variants (preview, equip, buy) on the BOX screen's NITRO tab.
	local nitroButton = button({
		Name = "NitroButton",
		LayoutOrder = 1,
		Size = UDim2.new(0, if compact then 84 else 112, 1, 0),
		BackgroundColor3 = COLORS.Drive,
		Text = "NITRO",
	})
	nitroButton.Parent = topRow
	nitroButton.Activated:Connect(function()
		local localPlayer = Players.LocalPlayer
		localPlayer:SetAttribute("OpenPanel", "Nitro")
		task.delay(0.1, function()
			if localPlayer:GetAttribute("OpenPanel") == "Nitro" then
				localPlayer:SetAttribute("OpenPanel", nil)
			end
		end)
	end)
	local toast = text({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new((1 + LEFT) / 2, 0, 1, -(margin + actionHeight + 8)),
		Size = UDim2.new(0.5, 0, 0, 30),
		BackgroundColor3 = COLORS.Pane,
		BackgroundTransparency = 0.1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "",
		Visible = false,
		ZIndex = 5,
		Parent = panel,
	})
	UiKit.Corner(toast, 8)

	-- Left: car list
	-- Filter chips above the list: ALL, OWNED, or one tier.
	local filterRow = Instance.new("Frame")
	filterRow.BackgroundTransparency = 1
	filterRow.Position = UDim2.fromOffset(margin, filterTop)
	filterRow.Size = UDim2.new(1, -margin * 2, 0, chipHeight)
	filterRow.Parent = panel
	local filterLayout = Instance.new("UIListLayout")
	filterLayout.FillDirection = Enum.FillDirection.Horizontal
	filterLayout.SortOrder = Enum.SortOrder.LayoutOrder
	filterLayout.Padding = UDim.new(0, if compact then 6 else 10)
	filterLayout.Parent = filterRow
	-- How much of the collection you have, at the far end of the tabs.
	local ownedCount = text({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -margin, 0, filterTop + (chipHeight - 18) / 2),
		Size = UDim2.fromOffset(150, 18),
		TextColor3 = COLORS.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Visible = not compact,
		Parent = panel,
	})
	local listPane = Instance.new("ScrollingFrame")
	listPane.Position = UDim2.fromOffset(margin, bodyTop)
	listPane.Size = UDim2.new(LEFT, -margin - gap / 2, 1, -(bodyTop + margin))
	listPane.BackgroundColor3 = COLORS.Pane
	listPane.BorderSizePixel = 0
	listPane.ScrollBarThickness = 5
	listPane.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listPane.CanvasSize = UDim2.new()
	listPane.Parent = panel
	UiKit.Corner(listPane, 10)
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, if compact then 8 else 10)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = listPane
	local listPad = Instance.new("UIPadding")
	local listInset = if compact then 8 else 12
	listPad.PaddingTop = UDim.new(0, listInset)
	listPad.PaddingBottom = UDim.new(0, listInset)
	listPad.PaddingLeft = UDim.new(0, listInset)
	listPad.PaddingRight = UDim.new(0, listInset + 6)
	listPad.Parent = listPane

	-- Right: details
	-- The showroom stays pinned above the details, so a paint tried on lower down is seen.
	-- PC: showroom, details, then the big action button, top to bottom. Phone: the showroom and
	-- the button on the left, the details beside them, so nothing is squeezed into a strip.
	local right = frame({
		Position = UDim2.new(LEFT, gap / 2, 0, bodyTop),
		Size = UDim2.new(1 - LEFT, -margin - gap / 2, 1, -(bodyTop + margin)),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	local SHOWROOM = 0.52 -- share of the free height (PC) or width (phone) the showroom gets
	local detail = Instance.new("ScrollingFrame")
	if compact then
		detail.Position = UDim2.new(0.5, gap / 2, 0, 0)
		detail.Size = UDim2.new(0.5, -gap / 2, 1, 0)
	else
		local taken = actionHeight + gap * 2
		detail.Position = UDim2.new(0, 0, SHOWROOM, -taken * SHOWROOM + gap)
		detail.Size = UDim2.new(1, 0, 1 - SHOWROOM, -taken * (1 - SHOWROOM))
	end
	detail.BackgroundColor3 = COLORS.Pane
	detail.BorderSizePixel = 0
	detail.ScrollBarThickness = 5
	detail.AutomaticCanvasSize = Enum.AutomaticSize.Y
	detail.CanvasSize = UDim2.new()
	detail.Parent = right
	UiKit.Corner(detail, 10)
	local detailLayout = Instance.new("UIListLayout")
	detailLayout.Padding = UDim.new(0, if compact then 6 else 10)
	detailLayout.SortOrder = Enum.SortOrder.LayoutOrder
	detailLayout.Parent = detail
	local detailPad = Instance.new("UIPadding")
	local detailInset = if compact then 10 else 18
	detailPad.PaddingTop = UDim.new(0, detailInset - 2)
	detailPad.PaddingLeft = UDim.new(0, detailInset)
	detailPad.PaddingRight = UDim.new(0, detailInset + 6)
	detailPad.PaddingBottom = UDim.new(0, detailInset)
	detailPad.Parent = detail

	-- 3D preview, slowly orbiting while the garage is open.
	local preview = Instance.new("ViewportFrame")
	preview.Name = "Preview"
	preview.Size = if compact
		then UDim2.new(0.5, -gap / 2, 1, -(actionHeight + gap))
		else UDim2.new(1, 0, SHOWROOM, -(actionHeight + gap * 2) * SHOWROOM)
	local SHOWROOM_COLOR = Color3.fromRGB(30, 32, 42)
	preview.BackgroundColor3 = SHOWROOM_COLOR
	preview.Ambient = Color3.fromRGB(150, 150, 165)
	preview.LightColor = Color3.fromRGB(255, 248, 235)
	preview.LightDirection = Vector3.new(-1, -1.4, -0.6)
	preview.Parent = right
	UiKit.Corner(preview, 10)
	local previewGlow = Instance.new("UIGradient")
	previewGlow.Rotation = 90
	previewGlow.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 120, 140))
	previewGlow.Parent = preview
	local previewCamera = Instance.new("Camera")
	previewCamera.FieldOfView = 30
	previewCamera.Parent = preview
	preview.CurrentCamera = previewCamera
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
		Position = UDim2.fromScale(if compact then 0.5 else 0.71, 0.52), -- over the car
		Size = UDim2.fromScale(0.4, 0.5),
		FontFace = UiKit.ArcadeFont,
		TextColor3 = COLORS.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "?",
		Visible = false,
		ZIndex = 3,
		Parent = preview,
	})
	local markEdge = Instance.new("UIStroke")
	markEdge.Color = UiKit.Colors.Ink
	markEdge.Thickness = 4
	markEdge.Parent = mysteryMark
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
	local lastTouched = -math.huge
	local paintedParts: { BasePart } = {}
	local factoryColors: { [BasePart]: Color3 } = {}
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
	turntableRing.Transparency = 0.6
	turntableRing.Parent = preview
	local previewHint = text({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 18, 1, -12), -- under the name, clear of the turntable
		Size = UDim2.new(0.6, 0, 0, 15),
		TextColor3 = COLORS.Muted,
		Text = if compact then "drag to turn" else "drag to turn · scroll to zoom",
		Parent = preview,
	})
	previewHint.TextTransparency = 0.3

	preview.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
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
			previewYaw -= input.Delta.X * 0.012
			previewPitch = math.clamp(previewPitch + input.Delta.Y * 0.006, 0.05, 0.75)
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

	-- Name and rank sit on the showroom, which leaves the details for the numbers.
	local nameInset = if compact then 10 else 18
	local carName = text({
		Position = UDim2.fromOffset(nameInset, nameInset - 4),
		Size = UDim2.new(1, -nameInset * 2, 0, if compact then 22 else 32),
		FontFace = UiKit.BoldFont,
		Text = "",
		ZIndex = 4,
		Parent = preview,
	})
	local carSub = text({
		Position = UDim2.fromOffset(nameInset, nameInset + (if compact then 20 else 34)),
		Size = UDim2.new(1, -nameInset * 2, 0, if compact then 14 else 19),
		TextColor3 = COLORS.Muted,
		Text = "",
		ZIndex = 4,
		Parent = preview,
	})
	local carBlurb = text({
		LayoutOrder = 8, -- after the stat bars, which are what you compare first
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextColor3 = COLORS.Muted,
		TextWrapped = true,
		TextScaled = false,
		TextSize = if compact then 13 else 15,
		LineHeight = 1.2,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		Parent = detail,
	})
	local speedFill, speedValue = statBar(detail, 4, "TOP SPEED")
	local accelFill, accelValue = statBar(detail, 5, "ACCELERATION")
	local handlingFill, handlingValue = statBar(detail, 6, "HANDLING")
	local armorFill, armorValue = statBar(detail, 7, "ARMOUR")

	-- Pinned under the panes: BUY / DRIVE is always in view, however far the details scroll.
	local actionRow = frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(if compact then 0.5 else 1, if compact then -gap / 2 else 0, 0, actionHeight),
		BackgroundTransparency = 1,
		Parent = right,
	})
	local actionButton = button({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = COLORS.Buy,
		FontFace = UiKit.BoldFont,
		Text = "",
	})
	actionButton.Parent = actionRow

	local upgradesHeading = text({
		LayoutOrder = 9,
		Size = UDim2.new(1, 0, 0, 26),
		TextColor3 = COLORS.Accent,
		FontFace = UiKit.BoldFont,
		Text = "UPGRADES",
		Parent = detail,
	})
	type UpgradeRow = { pips: { Frame }, buy: TextButton, effect: TextLabel, row: Frame }
	local upgradeRows: { [string]: UpgradeRow } = {}
	for i, upgrade in UPGRADES do
		local row = frame({
			LayoutOrder = 9 + i,
			Size = UDim2.new(1, 0, 0, if compact then 54 else 64),
			BackgroundColor3 = COLORS.Row,
			Parent = detail,
		})
		UiKit.Corner(row, 8)
		text({
			Position = UDim2.fromOffset(if compact then 8 else 14, if compact then 7 else 10),
			Size = UDim2.new(0.25, 0, 0, if compact then 18 else 22),
			FontFace = UiKit.BoldFont,
			Text = upgrade.label,
			Parent = row,
		})
		local effect = text({
			Position = UDim2.fromOffset(if compact then 8 else 14, if compact then 31 else 38),
			Size = UDim2.new(0.6, 0, 0, if compact then 13 else 16),
			TextColor3 = COLORS.Muted,
			Text = upgrade.effect,
			Parent = row,
		})
		local pips = {}
		for p = 1, 5 do
			local pip = frame({
				Position = UDim2.new(0.31, (p - 1) * (if compact then 11 else 24), 0, if compact then 11 else 15),
				Size = UDim2.fromOffset(if compact then 8 else 18, 12),
				BackgroundColor3 = COLORS.BarBack,
				Parent = row,
			})
			UiKit.Corner(pip, 3)
			table.insert(pips, pip)
		end
		local buy = button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, if compact then -8 else -14, 0.5, 0),
			Size = UDim2.new(0.27, 0, 0, if compact then 36 else 42),
			BackgroundColor3 = COLORS.Buy,
			Text = "",
		})
		buy.Parent = row
		upgradeRows[upgrade.stat] = { pips = pips, buy = buy, effect = effect, row = row }
	end

	local paintHeading = text({
		LayoutOrder = 20,
		Size = UDim2.new(1, 0, 0, 26),
		TextColor3 = COLORS.Accent,
		FontFace = UiKit.BoldFont,
		Text = "PAINT",
		Parent = detail,
	})
	local paintRow =
		frame({ LayoutOrder = 21, Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = detail })
	local paintGrid = Instance.new("UIGridLayout")
	paintGrid.CellSize = UDim2.fromOffset(38, 38)
	paintGrid.CellPadding = UDim2.fromOffset(10, 10)
	paintGrid.SortOrder = Enum.SortOrder.LayoutOrder
	paintGrid.Parent = paintRow
	local paintButtons: { TextButton } = {}
	-- Try a colour on the showroom car first; this button buys it.
	local paintApply = button({
		LayoutOrder = 22,
		Size = UDim2.new(1, 0, 0, 40),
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
	local cards: { [string]: { card: TextButton, tag: TextLabel } } = {}
	local render: () -> ()
	local filter = "ALL" -- "ALL" | "OWNED" | "1".."5" | EXOTIC_TAB
	local CONFIRM_PRICE = 50000 -- buying a car at or above this needs a second tap
	local confirmId: string? = nil
	local filterChips: { [string]: TextButton } = {}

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
		cashLabel.TextColor3 = if cash > from then COLORS.Buy else COLORS.Bad
		local value = Instance.new("NumberValue")
		value.Value = from
		value.Changed:Connect(function(v)
			cashLabel.Text = UiKit.FormatCash(math.floor(v))
		end)
		local tween = TweenService:Create(value, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Value = cash })
		tween.Completed:Connect(function()
			cashLabel.Text = UiKit.FormatCash(cash)
			cashLabel.TextColor3 = COLORS.Buy
			value:Destroy()
		end)
		tween:Play()
	end

	local function pulse(target: GuiObject)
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
		preview.BackgroundColor3 = if dark then EXOTIC_COLOR:Lerp(COLORS.Panel, 0.35) else SHOWROOM_COLOR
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
		turntableRing.Transparency = if template then 0.6 else 1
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
		local box, size = model:GetBoundingBox()
		previewCentre = box.Position
		-- Fit the whole car (its bounding sphere) in the view, with a little room.
		local sphere = size.Magnitude / 2
		previewRadius = sphere / math.sin(math.rad(previewCamera.FieldOfView / 2)) * (if compact then 0.82 else 0.7)
		-- Turntable under the wheels.
		local floorY = box.Position.Y - size.Y / 2
		local diameter = math.max(size.X, size.Z) * 1.05
		turntable.Size = Vector3.new(0.6, diameter, diameter)
		turntable.CFrame = CFrame.new(previewCentre.X, floorY - 0.3, previewCentre.Z)
			* CFrame.Angles(0, 0, math.rad(90))
		turntableRing.Size = Vector3.new(0.4, diameter + 0.6, diameter + 0.6)
		turntableRing.CFrame = turntable.CFrame * CFrame.new(-0.2, 0, 0)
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
		local chip = Instance.new("TextButton")
		chip.LayoutOrder = i
		local width = if name == "OWNED" then 96 elseif name == "ALL" then 72 else 58
		chip.Size = UDim2.new(0, if compact then math.floor(width * 0.78) else width, 1, 0)
		chip.BackgroundColor3 = COLORS.Row
		chip.BorderSizePixel = 0
		chip.FontFace = UiKit.ArcadeFont
		chip.TextSize = if compact then 13 else 16
		chip.TextColor3 = chipColor(name)
		chip.Text = if #name > 1 then name else `T{name}`
		chip.Parent = filterRow
		UiKit.Corner(chip, 8)
		UiKit.Juice(chip)
		chip.Activated:Connect(function()
			filter = name
			render()
		end)
		filterChips[name] = chip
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
		filterChips[EXOTIC_TAB].Text = if revealed then "T6" else "? ? ?"

		-- Car cards
		for i, car in current.Cars do
			local entry = cards[car.Id]
			if not entry then
				local card = button({
					LayoutOrder = i,
					Size = UDim2.new(1, 0, 0, CARD_HEIGHT),
					BackgroundColor3 = COLORS.Row,
					Text = "",
				})
				card.Parent = listPane
				local tier = frame({
					Name = "Tier",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromScale(0, 0.5),
					Size = UDim2.new(0, 5, 0.86, 0),
					BackgroundColor3 = select(2, shownRank(car)),
					Parent = card,
				})
				UiKit.Corner(tier, 3)
				text({
					Position = UDim2.fromOffset(18, 6),
					Size = UDim2.new(1, -26, 0, 24),
					FontFace = UiKit.BoldFont,
					Text = car.DisplayName,
					Parent = card,
				})
				local tag = text({
					Position = UDim2.fromOffset(18, 35),
					Size = UDim2.new(1, -26, 0, 17),
					TextColor3 = COLORS.Muted,
					Text = "",
					Parent = card,
				})
				local id = car.Id
				card.Activated:Connect(function()
					pickedId = id
					render()
				end)
				entry = { card = card, tag = tag }
				cards[car.Id] = entry
			end
			local tierName = shownRank(car)
			entry.tag.Text = if car.Selected
				then `{tierName}  ·  DRIVING`
				elseif car.Owned then `{tierName}  ·  OWNED`
				else `{tierName}  ·  {UiKit.FormatCash(car.Price)}`
			entry.tag.TextColor3 = if car.Selected
				then COLORS.Accent
				elseif car.Owned then COLORS.Buy
				elseif current.Cash >= car.Price then COLORS.Text
				else COLORS.Muted
			entry.card.BackgroundColor3 = if car.Id == pickedId then COLORS.RowPicked else COLORS.Row
			-- Grouped by tier (cheapest first inside a tier); hidden when filtered out.
			local tab = if isExotic(car.Id) then EXOTIC_TAB else tostring(car.Tier or 1)
			entry.card.LayoutOrder = (tonumber(tab) or 1) * 100 + i
			entry.card.Visible = filter == "ALL" or (filter == "OWNED" and car.Owned) or filter == tab
		end
		-- Mystery tier: a card for each car you have not won yet. Names only show once the tier
		-- is revealed.
		for i, id in ExoticConfig.Ids do
			local key = MYSTERY .. id
			local entry = cards[key]
			if not entry then
				local card = button({
					LayoutOrder = 650 + i,
					Size = UDim2.new(1, 0, 0, CARD_HEIGHT),
					BackgroundColor3 = COLORS.Row,
					Text = "",
				})
				card.Parent = listPane
				local bar = frame({
					Name = "Tier",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromScale(0, 0.5),
					Size = UDim2.new(0, 5, 0.86, 0),
					BackgroundColor3 = EXOTIC_COLOR,
					Parent = card,
				})
				UiKit.Corner(bar, 3)
				text({
					Name = "CarName",
					Position = UDim2.fromOffset(18, 6),
					Size = UDim2.new(1, -26, 0, 24),
					FontFace = UiKit.BoldFont,
					Text = "",
					Parent = card,
				})
				local tag = text({
					Position = UDim2.fromOffset(18, 35),
					Size = UDim2.new(1, -26, 0, 17),
					TextColor3 = EXOTIC_COLOR:Lerp(COLORS.Text, 0.35),
					Text = "",
					Parent = card,
				})
				card.Activated:Connect(function()
					pickedId = key
					render()
				end)
				entry = { card = card, tag = tag }
				cards[key] = entry
			end
			local nameLabel = entry.card:FindFirstChild("CarName") :: TextLabel
			nameLabel.Text = if revealed then ExoticConfig.DisplayNames[id] or id else "? ? ?"
			entry.tag.Text = if revealed
				then `{string.upper(ExoticConfig.Rank)}  ·  NOT WON YET`
				else "MYSTERY TIER  ·  LOCKED"
			entry.card.BackgroundColor3 = if key == pickedId then COLORS.RowPicked else COLORS.Row
			entry.card.Visible = findCar(id) == nil and (filter == "ALL" or filter == EXOTIC_TAB)
		end
		for name, chip in filterChips do
			chip.BackgroundColor3 = if name == filter then COLORS.Accent else COLORS.Row
			chip.TextColor3 = if name == filter then UiKit.Colors.Ink else chipColor(name)
		end

		-- A mystery car: its shape, no numbers, and where to look for it.
		if mysteryId then
			tryPaint = nil
			carName.Text = if revealed then ExoticConfig.DisplayNames[mysteryId] or mysteryId else "? ? ?"
			carSub.Text = if revealed then `{string.upper(ExoticConfig.Rank)}  ·  NOT WON YET` else "MYSTERY TIER"
			carSub.TextColor3 = if revealed then EXOTIC_COLOR:Lerp(COLORS.Text, 0.35) else COLORS.Text
			showPreview(nil, mysteryId, not revealed)
			carBlurb.Text = if revealed
				then "Never sold. Win it from a Midnight Box, or from the rolls you earn by driving."
				else "Never sold. Win one from the Midnight Box and this tier opens up."
			carBlurb.Visible = true
			for _, fill in { speedFill, accelFill, handlingFill, armorFill } do
				setBar(fill, 0)
			end
			for _, value in { speedValue, accelValue, handlingValue, armorValue } do
				value.Text = "? ? ?"
			end
			actionButton.Text = "LOOK IN THE BOXES"
			actionButton.BackgroundColor3 = EXOTIC_COLOR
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
		carName.Text = car.DisplayName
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
		speedValue.Text = `{math.floor(car.MaxSpeedMph)} mph{delta(car.MaxSpeedMph, driving and driving.MaxSpeedMph)}`
		setBar(accelFill, car.AccelMph / maxAccel)
		accelValue.Text = `{math.floor(car.AccelMph)}{delta(car.AccelMph, driving and driving.AccelMph)}`
		setBar(handlingFill, car.Handling / maxHandling)
		handlingValue.Text = `{math.floor(car.Handling)}{delta(car.Handling, driving and driving.Handling)}`
		setBar(armorFill, (car.Armor or 0) / 80)
		armorValue.Text = `{math.floor(car.Armor or 0)}%{delta(car.Armor or 0, driving and (driving.Armor or 0))}`

		local lockedLevel = levelLock(car)
		if car.Selected then
			actionButton.Text = "DRIVING"
			actionButton.BackgroundColor3 = COLORS.Disabled
			actionButton.AutoButtonColor = false
		elseif lockedLevel then
			-- Locked by car tier: you need the level first (Config.Progress.CarLevelGates).
			actionButton.Text = `REACH LEVEL {lockedLevel} TO DRIVE  (YOU: LV {playerLevel()})`
			actionButton.BackgroundColor3 = COLORS.Disabled
			actionButton.AutoButtonColor = false
		elseif car.Owned then
			actionButton.Text = "DRIVE THIS CAR"
			actionButton.BackgroundColor3 = COLORS.Drive
			actionButton.AutoButtonColor = not busy
		else
			local affordable = current.Cash >= car.Price
			actionButton.Text = if affordable
				then `BUY  {UiKit.FormatCash(car.Price)}`
				else `NEED {UiKit.FormatCash(car.Price - current.Cash)} MORE`
			actionButton.BackgroundColor3 = if affordable then COLORS.Buy else COLORS.Disabled
			actionButton.AutoButtonColor = affordable and not busy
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
			then `PAINT  ·  {string.upper(tried.Rank or "")}  {tried.Name or ""}  ·  {tried.Finish or ""}`
			else `PAINT  ·  tap a colour to try it on  ·  {UiKit.FormatCash(current.PaintPrice or 0)} a coat`
		paintHeading.TextColor3 = if tried then rankColor(tried.Rank) else COLORS.Accent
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
		local rows =
			math.ceil((#paints + 1) / math.max(math.floor((detail.AbsoluteSize.X - detailInset * 2 - 6 + 10) / 48), 1))
		paintRow.Size = UDim2.new(1, 0, 0, rows * 48)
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

	local function setOpen(open: boolean)
		panel.Visible = open
		Players.LocalPlayer:SetAttribute("GarageMode", if open then true else nil)
		if open then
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
		-- Turns by itself unless someone dragged it in the last 2.5 s.
		if not dragging and os.clock() - lastTouched > 2.5 then
			previewYaw += dt * PREVIEW_SPIN
		end
		local distance = previewRadius * previewZoom
		local flat = math.cos(previewPitch) * distance
		local eye = previewCentre
			+ Vector3.new(math.sin(previewYaw) * flat, math.sin(previewPitch) * distance, math.cos(previewYaw) * flat)
		-- PC: the car stands right of centre, clear of its name and rank on the left.
		local aside = if compact then CFrame.identity else CFrame.new(-0.42 * distance, 0, 0)
		previewCamera.CFrame = CFrame.lookAt(eye, previewCentre) * aside
	end)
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
end

return GarageShop
