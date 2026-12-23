--!strict
-- Mystery box screen (BOX menu button or the B key): pick a box, see the odds and your
-- pity progress, open it. The server rolls (Server/MysteryBox); this only shows it:
-- a strip of car cards races past and slows onto the win (one better card teases right
-- after it), then the chest drops in, rattles with light leaking out in the won rarity's colour
-- and bursts open, then the reveal: the car turning in the light. Chest and car stand on a real
-- 3D stage with its own light and particles (Client/BoxStage); this file only draws the panels.
-- Everything scales with the rarity (dramaFor): Legendary+ rolls longer, stalls just short
-- of the win and creeps over (the near miss), charges up, then flashes, shakes, rings out
-- shock waves and crystals; CALAMITY adds a blackout and a red flash.
-- The spin runs in its own thread with a watchdog: an error, a character reset or a stall
-- jumps straight to the reveal (or closes), so the overlay can never get stuck.
-- Legendary+ pulls by anyone pop a banner for the whole server.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local BoxMath = require(AbdurShared:WaitForChild("BoxMath"))
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))
local NitroUnlocks = require(AbdurShared:WaitForChild("NitroUnlocks"))
local Contract = require(ReplicatedStorage.Shared.Contract)
local Settings = require(script.Parent.Settings)
local UiKit = require(script.Parent.UiKit)
local CrateModel = require(script.Parent.CrateModel)
local BoxStage = require(script.Parent.BoxStage)

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.B
local CARD_WIDTH = 132 -- 108 on phones (set in Start)
local CARD_HEIGHT = 170
local CARD_GAP = 10
local STRIP_Y = 0.7 -- the strip's centre: low, so the chest shows above it
-- The chest after the roll: seconds it rattles and seconds its light pours out, by rank (1-8).
local function chestTimes(tier: number): (number, number)
	return 0.75 + tier * 0.12, 0.55 + tier * 0.13
end
local PREVIEW_ATTRIBUTE = "AbdurBoostPreview" -- local car attribute read by Client/BoostFX
local PLUME = "rbxassetid://72098184491178" -- our own exhaust flame, drawn left to right

local boostById: { [string]: any } = {}
for _, boost in Config.BoostColors do
	boostById[boost.Id] = boost
end

local MysteryBox = {}

local rankInfo: { [string]: { name: string, color: Color3, index: number } } = {}
for index, rank in Config.MysteryBox.Ranks do
	rankInfo[rank.Id] = {
		name = rank.Name,
		color = Color3.fromRGB(rank.Color[1], rank.Color[2], rank.Color[3]),
		index = index,
	}
end

local function rankColor(rank: string): Color3
	local info = rankInfo[rank]
	return if info then info.color else Colors.Muted
end

local function rankIndex(rank: string): number
	local info = rankInfo[rank]
	return if info then info.index else 0
end

-- How big the show is for a rank. Each tier adds to the one below; Legendary and up are
-- clearly the biggest (longer roll, near miss, charge-up, white flash, shake).
type Drama = {
	spinTime: number, -- seconds the strip races
	tease: boolean, -- stall just short of the win, then creep over it
	creep: number, -- seconds of that creep
	pop: number, -- win card scale when it lands
	flash: string, -- "none" | "soft" (rank colour) | "white" | "blackout"
	shake: number, -- seconds
	shakeStrength: number, -- pixels at the start of the shake
	titleScale: number, -- the rank title slams in from this scale
}

local function dramaFor(rank: string): Drama
	local tier = rankIndex(rank)
	local drama: Drama = {
		spinTime = 5.2,
		tease = false,
		creep = 0,
		pop = 1.06,
		flash = "soft",
		shake = 0,
		shakeStrength = 0,
		titleScale = 2.2,
	}
	if tier >= rankIndex("Rare") then
		drama.pop = 1.08
		drama.shake = 0.18
		drama.shakeStrength = 4
	end
	if tier >= rankIndex("Epic") then
		drama.flash = "soft"
		drama.shake = 0.25
		drama.shakeStrength = 6
	end
	if tier >= rankIndex("Legendary") then
		drama.spinTime = 6.4
		drama.tease = true
		drama.creep = 1.1
		drama.pop = 1.11 -- the strip window is 190 tall: 1.117 is the most a 170 card can grow
		drama.flash = "white"
		drama.shake = 0.6
		drama.shakeStrength = 16
		drama.titleScale = 3
	end
	if tier >= rankIndex("Mythic") then
		drama.spinTime = 7
		drama.creep = 1.4
		drama.shake = 0.9
		drama.shakeStrength = 22
		drama.titleScale = 3.4
	end
	if rank == "Calamity" or rank == "Singularity" then -- SINGULARITY (EXOTIC) gets the full Calamity show and more below
		drama.spinTime = 7.6
		drama.creep = 1.8
		drama.flash = "blackout"
		drama.shake = 1.4
		drama.shakeStrength = 28
		drama.titleScale = 4
	end
	if rank == "Singularity" then
		drama.spinTime = 8.4
		drama.creep = 2.2
		drama.titleScale = 4.6
	end
	return drama
end

local function play(id: string, volume: number, pitch: number)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = pitch
	sound.SoundGroup = Settings.GetSoundGroup("Effects")
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(6, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
	return s
end

-- Constrain scaled text when short captions leave excess space.
local function limitText(label: TextLabel | TextButton, size: number)
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = size
	cap.Parent = label
end

local function wash(parent: GuiObject, first: Color3, last: Color3, angle: number)
	local tint = Instance.new("UIGradient")
	tint.Color = ColorSequence.new(first, last)
	tint.Rotation = angle
	tint.Parent = parent
end

-- Use the case itself as its icon. Static thumbnails share the opening's
-- geometry, use no RenderStepped connections and die with their shop row.
local function previewCase(button: TextButton, id: string, large: boolean)
	local accent = CrateModel.Accent(id)
	local left = frame({
		Name = "CasePreview",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		Size = UDim2.new(if large then 0.49 else 0.32, -6, 1, -12),
		BackgroundColor3 = Color3.new(1, 1, 1),
	})
	UiKit.Corner(left, 8)
	wash(left, accent:Lerp(Colors.Row, 0.69), Colors.Ink, 65)
	left.Parent = button
	local shadow = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.78),
		Size = UDim2.fromScale(0.71, 0.073),
		BackgroundColor3 = Colors.Ink,
		BackgroundTransparency = 0.24,
	})
	UiKit.Corner(shadow, 10)
	shadow.Parent = left

	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(184, 184, 209)
	view.LightDirection = Vector3.new(-0.6, -0.95, -0.45)
	view.LightColor = Color3.fromRGB(255, 249, 239)
	view.ZIndex = 2
	local cam = Instance.new("Camera")
	cam.FieldOfView = if large then 39 else 35
	cam.CFrame = CFrame.lookAt(Vector3.new(4.72, 5.12, 7.83), Vector3.new(0, 1.4, 0))
	cam.Parent = view
	view.CurrentCamera = cam
	local case = CrateModel.Build(id, true)
	case.Parent = view
	view.Parent = left
end

-- Side profile for the unpainted car cards. Avoid cloning a vehicle per
-- position in the reel, which can hold over 40 cards during a spin.
local function carGlyph(card: Frame, color: Color3)
	local icon = frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 40),
		Size = UDim2.fromOffset(88, 48),
		BackgroundTransparency = 1,
	})
	icon.Parent = card
	local function shape(
		x: number,
		y: number,
		w: number,
		h: number,
		radius: number,
		tilt: number,
		tint: Color3,
		depth: number
	)
		local piece = frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = tint,
			Rotation = tilt,
			ZIndex = depth,
		})
		UiKit.Corner(piece, radius)
		piece.Parent = icon
	end
	local top = color:Lerp(Colors.Text, 0.34)
	shape(41, 23, 44, 24, 12, 0, top, 1)
	shape(41, 24, 39, 21, 10, 0, Colors.Ink, 2)
	shape(40, 21, 3, 14, 1, 12, color, 3)
	shape(44, 29, 80, 15, 5, 0, color, 4)
	shape(72, 24, 22, 5, 2, 7, top, 5)
	shape(79, 28, 10, 3, 2, -10, Colors.Text, 5)
	shape(8, 26, 8, 4, 1, 0, Colors.Pink, 5)
	for _, x in { 21, 67 } do
		shape(x, 35, 18, 18, 9, 0, Colors.Ink, 6)
		shape(x, 35, 10, 10, 5, 0, top, 7)
		shape(x, 35, 5, 5, 3, 0, Colors.Row, 8)
	end
end

-- The won nitro burns on the reveal car: a wide flame and a hot core out of each exhaust.
local FLAME = "rbxassetid://124940500594323" -- drawn standing up: beams run a picture top to bottom
local CORE = "rbxassetid://108951697737982"
local function showroomJets(model: Model, variant: any)
	local box, size = model:GetBoundingBox()
	local width, length = math.min(size.X, size.Z), math.max(size.X, size.Z)
	local edge = Color3.fromRGB(variant.Edge[1], variant.Edge[2], variant.Edge[3])
	local core = Color3.fromRGB(variant.Core[1], variant.Core[2], variant.Core[3])
	local tail = if variant.Color2
		then Color3.fromRGB(variant.Color2[1], variant.Color2[2], variant.Color2[3])
		else edge
	-- Part of the model, so it turns with the car.
	local holder = Instance.new("Part")
	holder.Name = "DisplayJet"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = box * CFrame.new(0, -size.Y * 0.27, length * 0.48)
	local function flame(side: number, texture: string, long: number, wide: number, narrow: number, tint: ColorSequence)
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.CFrame = CFrame.fromMatrix(Vector3.new(side * width * 0.27, 0, 0), Vector3.zAxis, Vector3.yAxis)
		to.CFrame = from.CFrame + Vector3.zAxis * long
		from.Parent = holder
		to.Parent = holder
		local beam = Instance.new("Beam")
		beam.Attachment0 = from
		beam.Attachment1 = to
		beam.Texture = texture
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = long * 1.2
		beam.TextureSpeed = 2.4
		beam.Color = tint
		beam.Width0 = wide
		beam.Width1 = narrow
		beam.FaceCamera = true
		beam.LightEmission = 0.7
		beam.LightInfluence = 0
		beam.Brightness = 1.6
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.6),
			NumberSequenceKeypoint.new(0.08, 0),
			NumberSequenceKeypoint.new(0.5, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = holder
	end
	for _, side in { -1, 1 } do
		flame(side, FLAME, length * 0.6, width * 0.2, width * 0.36, ColorSequence.new(edge, tail))
		flame(side, CORE, length * 0.42, width * 0.17, width * 0.06, ColorSequence.new(core, edge))
	end
	holder.Parent = model
end

-- One car card for the spin strip.
local function newCard(info: Names.BoxCard, order: number): Frame
	local color = rankColor(info.rank)
	local card = frame({
		Name = `Card{order}`,
		-- Centre-anchored so the winning card can pulse in place.
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT),
		Position = UDim2.fromOffset((order - 1) * (CARD_WIDTH + CARD_GAP) + CARD_WIDTH / 2, CARD_HEIGHT / 2),
		BackgroundColor3 = Color3.new(1, 1, 1),
	})
	UiKit.Corner(card, 10)
	stroke(card, color, 2)
	local glow = Instance.new("UIGradient")
	glow.Rotation = 90
	glow.Color = ColorSequence.new(Colors.Ink, color:Lerp(Colors.Row, 0.63))
	glow.Parent = card
	local band = frame({
		Size = UDim2.new(1, 0, 0, 6),
		Position = UDim2.new(0, 0, 1, -6),
		BackgroundColor3 = color,
	})
	band.Parent = card
	local rank = UiKit.Text({
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 0, 18),
		Text = (rankInfo[info.rank] and rankInfo[info.rank].name or info.rank):upper(),
		TextColor3 = color,
		FontFace = UiKit.BoldFont,
	})
	limitText(rank, 14)
	rank.TextXAlignment = Enum.TextXAlignment.Center
	rank.Parent = card
	local name = UiKit.Text({
		Position = UDim2.new(0, 8, 1, -64),
		Size = UDim2.new(1, -16, 0, 48),
		Text = info.carName,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 18
	limit.Parent = name
	name.Parent = card
	if info.color then
		-- Paint card: a glossy swatch of the paint itself.
		local swatch = frame({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.2),
			Size = UDim2.fromOffset(62, 62),
			BackgroundColor3 = Color3.fromRGB(info.color[1], info.color[2], info.color[3]),
		})
		UiKit.Corner(swatch, 31)
		stroke(swatch, color, 3)
		local shine = Instance.new("UIGradient")
		shine.Rotation = 35
		shine.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.45, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
		shine.Parent = swatch
		swatch.Parent = card
		return card
	end
	carGlyph(card, color)
	return card
end

function MysteryBox.Start()
	local player = Players.LocalPlayer
	local remotes = AbdurShared:WaitForChild("Remotes")
	local carRemote = remotes:WaitForChild(Names.Remotes.MysteryBox) :: RemoteFunction
	local paintRemote = remotes:WaitForChild(Names.Remotes.PaintShop) :: RemoteFunction
	-- Tabs: car boxes, paint crates, the paints you own (put one on your car), nitro
	-- canisters and every nitro variant (buy / equip / preview; Server/NitroShop).
	local mode = "Cars" -- "Cars" | "Paints" | "Mine" | "NitroCrates" | "Boost"
	local function boxRemote(): RemoteFunction
		return if mode == "Cars" then carRemote else paintRemote
	end
	-- The nitro canisters use the paint remote's Nitro* actions.
	local function boxAction(base: string): string
		return if mode == "NitroCrates" then `Nitro{base}` else base
	end
	local function crateWord(): string
		return if mode == "Paints"
			then "Paint crates"
			elseif mode == "NitroCrates" then "Nitro canisters"
			else "Mystery boxes"
	end
	local announceRemote = remotes:WaitForChild(Names.Remotes.BoxAnnounce) :: RemoteEvent
	local compact = UiKit.IsCompact()
	if compact then
		CARD_WIDTH = 108
		STRIP_Y = 0.6
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurMysteryBox"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 46
	gui:SetAttribute("Owner", Names.Owner)

	-- Main panel ------------------------------------------------------------------------
	local panel = frame({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = if compact then UDim2.fromScale(0.94, 0.88) else UDim2.fromOffset(1040, 660),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.04,
		Visible = false,
	})
	UiKit.Corner(panel, 14)
	stroke(panel, Color3.fromRGB(60, 60, 72), 1.5)
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(1040, 660)
	sizeLimit.Parent = panel
	-- Scale the desktop canvas as a unit. The odds table and the streaks
	-- have fixed-height rows and used to overlap in a shorter Studio viewport.
	if not compact then
		local fit = Instance.new("UIScale")
		fit.Name = "Fit"
		fit.Parent = panel
		local function resize()
			local space = gui.AbsoluteSize
			fit.Scale = math.clamp(math.min((space.X - 32) / 1040, (space.Y - 32) / 660), 0.1, 1)
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
		resize()
	end
	panel.Parent = gui
	UiKit.ExclusivePanel(panel)

	local tabRow = frame({
		Position = UDim2.fromOffset(18, 16),
		Size = UDim2.new(1, -258, 0, 40),
		BackgroundTransparency = 1,
	})
	tabRow.Parent = panel
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 10)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabRow
	local tabButtons: { [string]: TextButton } = {}
	for order, tab in
		{
			{ "Cars", "CAR BOXES" },
			{ "Paints", "PAINT CRATES" },
			{ "Mine", "MY PAINTS" },
			{ "NitroCrates", "NITRO CANS" },
			{ "Boost", "NITRO" },
		}
	do
		local tabButton = UiKit.Button({
			Name = tab[1],
			LayoutOrder = order,
			Size = UDim2.new(1 / 5, -8, 1, 0),
			BackgroundColor3 = Colors.Row,
			Text = tab[2],
		})
		local textLimit = Instance.new("UITextSizeConstraint")
		textLimit.MaxTextSize = 16
		textLimit.Parent = tabButton
		tabButton.Parent = tabRow
		tabButtons[tab[1]] = tabButton
	end
	local cashLabel = UiKit.Text({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -78, 0, 24),
		Size = UDim2.fromOffset(146, 24),
		Text = "",
		TextColor3 = Colors.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	cashLabel.Parent = panel
	local close = UiKit.Button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 16),
		Size = UDim2.fromOffset(46, 40),
		BackgroundColor3 = Colors.Row,
		Text = "X",
	})
	close.Parent = panel

	local boxList = frame({
		Name = "Cases",
		Position = UDim2.fromOffset(18, 126),
		Size = UDim2.new(0.48, -26, 1, -180),
		BackgroundTransparency = 1,
	})
	boxList.Parent = panel
	local boxLayout = Instance.new("UIListLayout")
	boxLayout.Padding = UDim.new(0, 12)
	boxLayout.SortOrder = Enum.SortOrder.LayoutOrder
	boxLayout.Parent = boxList

	local oddsPanel = frame({
		Position = UDim2.new(0.48, 8, 0, 72),
		Size = UDim2.new(0.52, -26, 1, -126),
		BackgroundColor3 = Colors.Row,
	})
	UiKit.Corner(oddsPanel, 10)
	wash(oddsPanel, Colors.Text, Color3.fromRGB(182, 184, 219), 90)
	stroke(oddsPanel, Colors.Muted, 1).Transparency = 0.76
	oddsPanel.Parent = panel
	local oddsTitle = UiKit.Text({
		Position = UDim2.fromOffset(16, 15),
		Size = UDim2.new(1, -32, 0, 22),
		Text = "ODDS",
		TextColor3 = Colors.Text,
		FontFace = UiKit.BoldFont,
	})
	limitText(oddsTitle, 18)
	oddsTitle.Parent = oddsPanel
	local oddsRows = frame({
		Position = UDim2.fromOffset(16, 54),
		Size = UDim2.new(1, -32, 1, -226),
		BackgroundTransparency = 1,
	})
	oddsRows.Parent = oddsPanel
	local oddsLayout = Instance.new("UIListLayout")
	oddsLayout.Padding = UDim.new(0, 4)
	oddsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	oddsLayout.Parent = oddsRows
	-- Pity bars: one per pity rank ("Epic+ 9/15 ... 6 more to guarantee"), filling with each
	-- spin and emptying when that rank (or better) comes out. Same spot on every crate tab.
	-- Play-test 2026-12-18 (Abdur): the bars were too small to read, so they get the bottom
	-- 150 px of the odds panel with a heading, big counts and thick bars.
	local PITY_HEIGHT = 150
	local pityTitle = UiKit.Text({
		Name = "PityTitle",
		Position = UDim2.new(0, 14, 1, -(PITY_HEIGHT + 10)),
		Size = UDim2.new(1, -28, 0, 20),
		Text = "GUARANTEED DROPS",
		TextColor3 = Colors.Muted,
		FontFace = UiKit.ArcadeFont,
	})
	pityTitle.Parent = oddsPanel
	local pityBars = frame({
		Name = "PityBars",
		Position = UDim2.new(0, 14, 1, -(PITY_HEIGHT - 16)),
		Size = UDim2.new(1, -28, 0, PITY_HEIGHT - 26),
		BackgroundTransparency = 1,
	})
	pityBars.Parent = oddsPanel
	local pityLayout = Instance.new("UIListLayout")
	pityLayout.Padding = UDim.new(0, 6)
	pityLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pityLayout.Parent = pityBars

	local status = UiKit.Text({
		Position = UDim2.new(0, 18, 1, -43),
		Size = UDim2.new(1, -36, 0, 26),
		Text = "",
		TextColor3 = Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	limitText(status, 16)
	status.Parent = panel

	-- My paints: every paint you own; tap one to put it on the car you're driving.
	local minePanel = Instance.new("ScrollingFrame")
	minePanel.Position = UDim2.fromOffset(18, 72)
	minePanel.Size = UDim2.new(1, -36, 1, -132)
	minePanel.BackgroundColor3 = Colors.Row
	minePanel.BorderSizePixel = 0
	minePanel.ScrollBarThickness = 5
	minePanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	minePanel.CanvasSize = UDim2.new()
	minePanel.Visible = false
	UiKit.Corner(minePanel, 10)
	minePanel.Parent = panel
	local mineGrid = Instance.new("UIGridLayout")
	mineGrid.CellSize = UDim2.fromOffset(if compact then 96 else 126, if compact then 96 else 120)
	mineGrid.CellPadding = if compact then UDim2.fromOffset(10, 10) else UDim2.fromOffset(14, 14)
	mineGrid.SortOrder = Enum.SortOrder.LayoutOrder
	mineGrid.Parent = minePanel
	local minePad = Instance.new("UIPadding")
	minePad.PaddingTop = UDim.new(0, if compact then 10 else 14)
	minePad.PaddingBottom = UDim.new(0, if compact then 10 else 14)
	minePad.PaddingLeft = UDim.new(0, if compact then 10 else 14)
	minePad.Parent = minePanel

	-- NITRO: the three tiers (Config.NitroTiers), above the cards.
	local TIER_HEIGHT = if compact then 38 else 48
	local nitroTiers = frame({
		Name = "NitroTiers",
		Position = UDim2.fromOffset(18, 72),
		Size = UDim2.new(1, -36, 0, TIER_HEIGHT),
		BackgroundTransparency = 1,
		Visible = false,
	})
	nitroTiers.Parent = panel
	local nitroTier = 1
	local drawBoost: () -> ()
	local tierButtons: { TextButton } = {}
	for tier, info in Config.NitroTiers do
		local count = #Config.NitroTiers
		local button = UiKit.Button({
			Name = `Tier{tier}`,
			Position = UDim2.new((tier - 1) / count, if tier == 1 then 0 else 6, 0, 0),
			Size = UDim2.new(1 / count, if tier == 1 or tier == count then -6 else -12, 1, 0),
			Text = "",
		})
		local title = UiKit.Text({
			Name = "Title",
			Position = UDim2.new(0, 14, 0.5, -11),
			Size = UDim2.new(0.3, 0, 0, 20),
			Text = info.Name,
			FontFace = UiKit.ArcadeFont,
		})
		title.Parent = button
		local words = {}
		for _, rank in info.Ranks do
			table.insert(words, string.upper(rankInfo[rank].name))
		end
		local line = UiKit.Text({
			Name = "Ranks",
			Position = UDim2.new(0.34, 0, 0.5, -8),
			Size = UDim2.new(0.66, -14, 0, 14),
			Text = table.concat(words, "  ·  "),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		line.Parent = button
		button.Activated:Connect(function()
			if nitroTier ~= tier then
				nitroTier = tier
				minePanel.CanvasPosition = Vector2.zero
				drawBoost()
			end
		end)
		button.Parent = nitroTiers
		tierButtons[tier] = button
	end

	-- Spin overlay ----------------------------------------------------------------------
	local overlay = frame({
		Name = "Spin",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.75,
		Visible = false,
		ZIndex = 10,
	})
	wash(overlay, Color3.fromRGB(10, 9, 25), Color3.fromRGB(49, 36, 86), 90)
	overlay.BackgroundColor3 = Colors.Text
	overlay.Parent = gui
	local window = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, STRIP_Y),
		Size = UDim2.new(1, 0, 0, 190),
		BackgroundColor3 = Color3.fromRGB(10, 10, 14),
		BackgroundTransparency = 0.2,
		ClipsDescendants = true,
		ZIndex = 10,
	})
	window.Parent = overlay
	local strip = frame({
		Size = UDim2.fromOffset(0, CARD_HEIGHT),
		Position = UDim2.new(0.5, 0, 0, 10),
		BackgroundTransparency = 1,
		ZIndex = 11,
	})
	strip.Parent = window
	local marker = frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0, 4, 1, 0),
		BackgroundColor3 = Colors.Accent,
		ZIndex = 20,
	})
	marker.Parent = window
	-- Arrow tips above and below the strip (window is 190 tall, centred at 45%); they
	-- take the colour of the card under them.
	local pointers: { TextLabel } = {}
	for _, tip in { { "▼", -95 - 28 }, { "▲", 95 + 2 } } do
		local arrow = UiKit.Text({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, STRIP_Y, tip[2] :: number),
			Size = UDim2.fromOffset(40, 26),
			Text = tip[1] :: string,
			TextColor3 = Colors.Accent,
			FontFace = UiKit.BoldFont,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 20,
		})
		arrow.Parent = overlay
		table.insert(pointers, arrow)
	end
	local skipHint = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, STRIP_Y, 128),
		Size = UDim2.fromOffset(298, 42),
		Text = "", -- set per spin: skip prompt for pass owners, an offer for everyone else
		TextColor3 = Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 20,
	})
	skipHint.Visible = false
	skipHint.TextColor3 = Colors.Text
	skipHint.BackgroundColor3 = Colors.Row
	skipHint.BackgroundTransparency = 0.15
	limitText(skipHint, 17)
	UiKit.Corner(skipHint, 10)
	stroke(skipHint, Colors.Accent, 1).Transparency = 0.55
	skipHint.Parent = overlay
	local skipButton = Instance.new("TextButton")
	skipButton.Name = "Skip"
	skipButton.Size = UDim2.fromScale(1, 1)
	skipButton.BackgroundTransparency = 1
	skipButton.Text = ""
	skipButton.ZIndex = 25
	skipButton.Parent = skipHint
	local edgeFade = Instance.new("UIGradient")
	edgeFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.2, 0),
		NumberSequenceKeypoint.new(0.8, 0),
		NumberSequenceKeypoint.new(1, 0.9),
	})
	edgeFade.Parent = window
	-- Rarity glow along the strip's edges, lit when the strip lands (Epic and up).
	local windowGlow = stroke(window, Colors.Accent, 3)
	windowGlow.Transparency = 1
	-- Failsafe close: only shows if a spin runs well past its expected length.
	local spinClose = UiKit.Button({
		Name = "SpinClose",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = Colors.Row,
		Text = "X",
		Visible = false,
		ZIndex = 26,
	})
	spinClose.Parent = overlay

	-- The chest on the 3D stage: there from the start of the roll, opened after it.
	local stage: any = nil -- the running BoxStage
	local function closeStage()
		if stage then
			stage:Destroy()
			stage = nil
		end
	end
	local function openStage(boxId: string, rank: string)
		closeStage()
		local model, lid = CrateModel.Build(boxId, false, rankColor(rank))
		stage = BoxStage.Open(gui, model, lid)
	end
	-- Rattles the chest while light leaks out, then blows the lid open. The colour and the size of
	-- the show follow the won rank.
	local function openCrate(rank: string)
		local color = rankColor(rank)
		local tier = rankIndex(rank)
		local power = math.clamp((tier - 1) / 7, 0, 1)
		local rattle, pour = chestTimes(tier)
		window.Visible = false
		for _, arrow in pointers do
			arrow.Visible = false
		end
		TweenService:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		stage.Charge(color, power)
		UiKit.PlaySound("WindUp", 1.1 - power * 0.35, 1 + power * 0.5)
		local started = os.clock()
		local lastJolt = -1
		while true do
			local u = (os.clock() - started) / rattle
			if u >= 1 then
				break
			end
			local jolt = math.floor(u * 5 + 0.6) -- one thump per start light
			if jolt ~= lastJolt then
				lastJolt = jolt
				play("rbxasset://sounds/bass.wav", 0.3 + 0.3 * u, 1.1 + u * 0.7)
				UiKit.PlaySound("Toggle", 0.8 + u * 0.5, 1.3)
			end
			stage.Rattle(0.2 + 0.8 * u, 0.17 + (0.05 + 0.08 * u) * math.abs(math.sin(u * 26)))
			RunService.Heartbeat:Wait()
		end
		stage.Burst()
		UiKit.PlaySound("Unlock", 1, 1.2)
		UiKit.PlaySound("Whoosh", 0.9, 1.3)
		UiKit.PlaySound("Flash", 1.1 - power * 0.3, 0.8 + power * 0.8)
		play("rbxasset://sounds/bass.wav", 0.45 + 0.4 * power, 1 - 0.45 * power)
		started = os.clock()
		while true do
			local age = os.clock() - started
			if age >= pour then
				break
			end
			local u = math.min(1, age / 0.34)
			stage.Lid(0.24 + 0.76 * (1 - (1 - u) ^ 3))
			RunService.Heartbeat:Wait()
		end
	end

	-- Reveal ------------------------------------------------------------------------------
	local reveal = frame({
		Name = "Reveal",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1, -- the 3D stage is the background
		Visible = false,
		ZIndex = 30,
	})
	reveal.BackgroundColor3 = Colors.Text
	reveal.Parent = gui
	local revealRank = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.08),
		Size = UDim2.fromScale(0.8, 0.12),
		Text = "",
		FontFace = UiKit.ArcadeFont,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 32,
	})
	stroke(revealRank, Color3.new(0, 0, 0), 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	revealRank.Parent = reveal
	local revealScale = Instance.new("UIScale")
	revealScale.Parent = revealRank
	-- The reveal card: a rarity-framed plate under the car with the name and notes on it.
	local revealCard = frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.625),
		Size = UDim2.fromScale(if compact then 0.9 else 0.54, 0.16),
		BackgroundColor3 = Colors.Text,
		BackgroundTransparency = 0.1,
		ZIndex = 31,
	})
	UiKit.Corner(revealCard, 14)
	local revealCardStroke = stroke(revealCard, Colors.Accent, 3)
	local revealCardGradient = Instance.new("UIGradient")
	revealCardGradient.Rotation = 90
	revealCardGradient.Parent = revealCard
	local revealCardScale = Instance.new("UIScale")
	revealCardScale.Parent = revealCard
	-- The won paint's swatch on the card's left (paint crates only).
	local revealSwatch = frame({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromScale(0.6, 0.6),
		Visible = false,
		ZIndex = 32,
	})
	local swatchAspect = Instance.new("UIAspectRatioConstraint")
	swatchAspect.AspectRatio = 1
	swatchAspect.Parent = revealSwatch
	local swatchRound = Instance.new("UICorner")
	swatchRound.CornerRadius = UDim.new(0.5, 0)
	swatchRound.Parent = revealSwatch
	local revealSwatchStroke = stroke(revealSwatch, Colors.Accent, 3)
	revealSwatch.Parent = revealCard
	revealCard.Parent = reveal
	local revealName = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.1),
		Size = UDim2.fromScale(0.9, 0.48),
		FontFace = UiKit.BoldFont,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 32,
	})
	limitText(revealName, 38)
	revealName.Parent = revealCard
	local revealNote = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.72),
		Size = UDim2.fromScale(0.8, 0.04),
		Text = "",
		TextColor3 = Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 32,
	})
	limitText(revealNote, 18)
	revealNote.Parent = revealCard
	local collect = UiKit.Button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(0.5, -6, 0.8, 0),
		Size = UDim2.fromOffset(if compact then 150 else 200, 48),
		BackgroundColor3 = Colors.Good,
		Text = "COLLECT",
		ZIndex = 33,
	})
	collect.Parent = reveal
	-- Same box again without going back to the menu (shows the price).
	local again = UiKit.Button({
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0.5, 6, 0.8, 0),
		Size = UDim2.fromOffset(if compact then 150 else 200, 48),
		BackgroundColor3 = Colors.Accent,
		TextColor3 = Color3.new(0, 0, 0),
		Text = "OPEN AGAIN",
		ZIndex = 33,
	})
	local againLimit = Instance.new("UITextSizeConstraint")
	againLimit.MaxTextSize = 18
	againLimit.Parent = again
	again.Parent = reveal
	local revealHint = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.8, 54),
		Size = UDim2.fromScale(0.8, 0.03),
		Text = if UserInputService.TouchEnabled then "" else "Enter: collect   R: open again",
		TextColor3 = Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 32,
	})
	revealHint.Parent = reveal
	local flash = frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 40,
	})
	flash.Parent = gui

	-- Server-wide banner ------------------------------------------------------------------
	local banner = frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -80),
		Size = UDim2.fromOffset(if compact then 330 else 520, 52),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.1,
		ZIndex = 50,
	})
	UiKit.Corner(banner, 10)
	local bannerStroke = stroke(banner, Colors.Accent, 2)
	local bannerText = UiKit.Text({
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.new(1, -24, 1, -16),
		Text = "",
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 51,
	})
	bannerText.Parent = banner
	banner.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")

	-- State + drawing ---------------------------------------------------------------------
	local state: any = nil -- Names.BoxState (+ owned / equipped / vehicleId for paints)
	local selected = "Standard"
	local spinning = false
	local boxButtons: { [string]: TextButton } = {}

	-- Pity bars for the current tab. Rows are kept per rank so a spin tweens the fill (up a
	-- notch, or back to empty when the guarantee pays out); a tab switch rebuilds them.
	type PityRow = { row: Frame, fill: Frame, label: TextLabel, left: TextLabel, glow: UIStroke }
	local pityRows: { [string]: PityRow } = {}
	local pityMode = ""
	local function pityRow(rank: string, order: number): PityRow
		local color = rankColor(rank)
		local row = frame({
			Name = `Pity{rank}`,
			LayoutOrder = order,
			BackgroundTransparency = 1,
		})
		local label = UiKit.Text({
			Name = "Count",
			Size = UDim2.new(0.5, 0, 1, -19),
			Text = "",
			TextColor3 = color,
			FontFace = UiKit.ArcadeFont,
		})
		local labelLimit = Instance.new("UITextSizeConstraint")
		labelLimit.MaxTextSize = 19
		labelLimit.Parent = label
		label.Parent = row
		local left = UiKit.Text({
			Name = "Left",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.5, 0, 1, -19),
			Text = "",
			TextColor3 = Colors.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local leftLimit = Instance.new("UITextSizeConstraint")
		leftLimit.MaxTextSize = 16
		leftLimit.Parent = left
		left.Parent = row
		local track = frame({
			Name = "Track",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 14),
			BackgroundColor3 = Color3.fromRGB(12, 12, 16),
		})
		UiKit.Corner(track, 7)
		local glow = stroke(track, color, 2)
		glow.Transparency = 0.7
		track.Parent = row
		local fill = frame({
			Name = "Fill",
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = color,
		})
		UiKit.Corner(fill, 7)
		-- Top-lit fill so the bar reads as a glowing tube.
		local sheen = Instance.new("UIGradient")
		sheen.Rotation = 90
		sheen.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(235, 235, 235)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 150)),
		})
		sheen.Parent = fill
		fill.Parent = track
		row.Parent = pityBars
		return { row = row, fill = fill, label = label, left = left, glow = glow }
	end
	local function drawPity()
		local rules: { { rank: string, spins: number } } = {}
		for _, rule in (state and state.pityRules or {}) do
			if not rule.box or rule.box == selected then
				table.insert(rules, rule)
			end
		end
		if pityMode ~= mode or #rules == 0 then
			for _, entry in pityRows do
				entry.row:Destroy()
			end
			table.clear(pityRows)
			pityMode = mode
		end
		local rowHeight =
			math.min(44, math.floor(((PITY_HEIGHT - 26) - 6 * math.max(#rules - 1, 0)) / math.max(#rules, 1)))
		local wanted: { [string]: boolean } = {}
		for order, rule in rules do
			wanted[rule.rank] = true
			local done = if state.pity then state.pity[rule.rank] else nil
			local progress = BoxMath.pityProgress(rule.spins, done)
			local entry = pityRows[rule.rank]
			local fresh = entry == nil
			if not entry then
				entry = pityRow(rule.rank, order)
				pityRows[rule.rank] = entry
			end
			local e = entry :: PityRow
			local color = rankColor(rule.rank)
			local name = if rankInfo[rule.rank] then rankInfo[rule.rank].name else rule.rank
			e.row.Size = UDim2.new(1, 0, 0, rowHeight)
			e.label.Text = `{name}+  {progress.count}/{progress.total}`
			e.left.Text = if progress.due then "NEXT spin guaranteed!" else `{progress.left} more to guarantee`
			e.left.TextColor3 = if progress.due then color else Colors.Muted
			e.glow.Transparency = if progress.due then 0 else 0.7
			-- A sliver shows at 0 so an empty bar still reads as a bar.
			local target = UDim2.fromScale(math.max(progress.fill, 0.02), 1)
			if fresh then
				e.fill.Size = target
			elseif e.fill.Size ~= target then
				TweenService:Create(e.fill, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = target,
				}):Play()
			end
		end
		for rank, entry in pityRows do
			if not wanted[rank] then
				entry.row:Destroy()
				pityRows[rank] = nil
			end
		end
	end

	-- The server sends the actual next draw, including pity and exhausted items.
	local tiers = require(AbdurShared:WaitForChild("BoxTiers"))
	local premium = false
	local drawBoxes: () -> ()
	local refresh: () -> ()
	local review: (string) -> ()
	local function entryFor(data: any, id: string): any
		for _, box in (data and data.boxes or {}) do
			if box.id == id then
				return box
			end
		end
		return nil
	end
	local function clearCards()
		for _, b in boxButtons do
			b:Destroy()
		end
		table.clear(boxButtons)
	end
	local function action(name: string, title: string, parent: Instance, x: number): TextButton
		local button = UiKit.Button({
			Name = name,
			Text = title,
			Position = UDim2.new(x, 5, 0, 0),
			Size = UDim2.new(0.5, -10, 1, 0),
			BackgroundColor3 = Colors.Row,
			TextColor3 = Colors.Text,
		})
		limitText(button, 16)
		button.Parent = parent
		return button
	end
	local tierBar = frame({
		Name = "Tiers",
		Position = UDim2.fromOffset(13, 72),
		Size = UDim2.new(0.48, -16, 0, 42),
		BackgroundTransparency = 1,
	})
	tierBar.Parent = panel
	local cashTab = action("Cash", "CASH", tierBar, 0)
	local robuxTab = action("Premium", "ROBUX   /   LEGENDARY+", tierBar, 0.5)
	local info = UiKit.Button({
		Name = "Details",
		Text = "ITEM ODDS",
		Position = UDim2.new(0.69, 0, 0, 10),
		Size = UDim2.new(0.31, -14, 0, 32),
		BackgroundColor3 = Color3.fromRGB(63, 64, 100),
	})
	limitText(info, 13)
	info.Parent = oddsPanel
	oddsTitle.Size = UDim2.new(0.68, -14, 0, 22)
	local feature = frame({
		Name = "Guarantee",
		Position = UDim2.new(0, 14, 1, -154),
		Size = UDim2.new(1, -28, 0, 142),
		Visible = false,
		BackgroundColor3 = Color3.new(1, 1, 1),
	})
	UiKit.Corner(feature, 9)
	feature.Parent = oddsPanel
	local trim = stroke(feature, Colors.Accent, 1.4)
	local head = UiKit.Text({
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -28, 0, 29),
		Text = "LEGENDARY OR HIGHER",
		FontFace = UiKit.BoldFont,
		TextColor3 = Colors.Accent,
	})
	limitText(head, 20)
	head.Parent = feature
	local explanation = UiKit.Text({
		Position = UDim2.fromOffset(14, 44),
		Size = UDim2.new(1, -28, 1, -55),
		Text = "",
		TextWrapped = true,
		TextScaled = true,
		TextColor3 = Colors.Text,
	})
	limitText(explanation, 16)
	explanation.Parent = feature
	local function paintTier()
		local gold = Color3.fromRGB(255, 201, 75)
		local ink = Color3.fromRGB(24, 19, 34)
		cashTab.BackgroundColor3 = if premium then Colors.Row else Colors.Accent
		robuxTab.BackgroundColor3 = if premium then gold else Colors.Row
		cashTab.TextColor3 = if premium then Colors.Text else ink
		robuxTab.TextColor3 = if premium then ink else gold
		robuxTab.Text = if mode == "NitroCrates" then "ROBUX   /   TIER KEYS" else "ROBUX   /   LEGENDARY+"
		local box = entryFor(state, selected)
		local available = box ~= nil and state.restricted ~= true
		feature.Visible = premium and available
		info.Visible = available and not box.soldOut
		pityTitle.Visible = not premium and available
		pityBars.Visible = not premium and available
		if not available then
			oddsTitle.Text = if state and state.restricted then "BOXES UNAVAILABLE" else "LOADING"
			return
		end
		if feature.Visible then
			local accent = CrateModel.Accent(selected)
			feature.BackgroundColor3 = Colors.Row:Lerp(accent, 0.12)
			trim.Color = accent
			head.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.27)
			head.Text = if box.soldOut then "COLLECTION COMPLETE" else string.upper(box.line or "Legendary or higher")
			explanation.Text = if box.soldOut
				then "No eligible unowned items remain. A saved key stays in your inventory."
				else "One key unlocks one random item you do not own. The odds above reflect your collection. Higher tiers have better starting odds for rarer items."
		end
	end
	-- Require a separate item-by-item review before spending. Prompt completion
	-- only triggers a refresh. A saved receipt is the sole authority for keys.
	local sheet = frame({
		Name = "ItemOdds",
		Visible = false,
		ZIndex = 50,
		Size = UDim2.fromScale(1, 1),
		Active = true,
		BackgroundColor3 = Colors.Panel,
	})
	UiKit.Corner(sheet, 14)
	sheet.Parent = panel
	local title = UiKit.Text({
		Position = UDim2.fromOffset(24, 14),
		Size = UDim2.new(1, -112, 0, 34),
		Text = "",
		TextColor3 = Colors.Text,
		FontFace = UiKit.BoldFont,
	})
	limitText(title, 24)
	title.Parent = sheet
	local note = UiKit.Text({
		Position = UDim2.fromOffset(24, 50),
		Size = UDim2.new(1, -48, 0, 46),
		TextWrapped = true,
		TextScaled = true,
		Text = "",
		TextColor3 = Colors.Muted,
	})
	limitText(note, 16)
	note.Parent = sheet
	local list = Instance.new("ScrollingFrame")
	list.Name = "Probabilities"
	list.Position = UDim2.fromOffset(22, 102)
	list.Size = UDim2.new(1, -44, 1, -181)
	list.BorderSizePixel = 0
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = sheet
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = list
	local buttons =
		frame({ Position = UDim2.new(0, 18, 1, -61), Size = UDim2.new(1, -36, 0, 44), BackgroundTransparency = 1 })
	buttons.Parent = sheet
	local back = action("Back", "BACK", buttons, 0)
	local confirm = action("Confirm", "", buttons, 0.5)
	confirm.BackgroundColor3 = Colors.Accent
	confirm.TextColor3 = Colors.Ink
	local reviewing: any = nil
	local waiting = false
	local promptId = 0
	-- Both paid tiers draw from the same collection. Spend an existing key
	-- before buying another, even if the last eligible reward is still available.
	-- A key the player already holds that could give the same items as box `id`: use it first.
	local function heldKey(data: any, id: string): string?
		local wanted = {}
		local target = entryFor(data, id)
		for _, item in (target and target.items or {}) do
			wanted[item.id] = true
		end
		for _, box in (data and data.boxes or {}) do
			if tiers.Products[box.id] and (box.keys or 0) > 0 then
				for _, item in box.items do
					if box.id == id or wanted[item.id] then
						return box.name
					end
				end
			end
		end
		return nil
	end
	local function hideSheet()
		sheet.Visible = false
		reviewing = nil
		waiting = false
	end
	back.Activated:Connect(hideSheet)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible then
			hideSheet()
		end
	end)
	local function signature(box: any): string
		local fields =
			{ box.id, tostring(box.productId), tostring(box.price), tostring(box.keys), tostring(box.soldOut) }
		for _, item in box.items do
			table.insert(
				fields,
				tostring(item.id)
					.. "/"
					.. tostring(item.name)
					.. "/"
					.. tostring(item.rank)
					.. "/"
					.. tostring(item.text)
			)
		end
		return table.concat(fields, "|")
	end
	review = function(id: string)
		local box = entryFor(state, id)
		if not box or state.restricted or box.soldOut or spinning or promptId ~= 0 then
			return
		end
		local paid = box.productId ~= nil
		local hasKey = (box.keys or 0) > 0
		local stamp =
			{ id = id, mode = mode, details = signature(box), buy = paid and not hasKey, product = box.productId }
		reviewing = stamp
		waiting = false
		sheet.Visible = true
		list.CanvasPosition = Vector2.zero
		title.Text = string.upper(box.name) .. "    /    INDIVIDUAL ODDS"
		title.TextColor3 = CrateModel.Accent(id):Lerp(Colors.Text, 0.24)
		note.Text = if paid
			then "Guaranteed " .. (box.line or "Legendary or higher") .. ". One key opens one random unowned item. Odds update when your collection changes."
			else "One random reward. These odds include current guarantees. Cash amounts in brackets are refunds for duplicates."
		for _, v in list:GetChildren() do
			if v:IsA("GuiObject") then
				v:Destroy()
			end
		end
		local sum = 0
		for index, item in box.items do
			sum += item.percent
			local color = rankColor(item.rank)
			local row = frame({
				LayoutOrder = index,
				Size = UDim2.new(1, -10, 0, 36),
				BackgroundColor3 = Colors.Row:Lerp(color, 0.12),
			})
			UiKit.Corner(row, 6)
			local function cell(s: string, x: number, w: number, col: Color3)
				local label = UiKit.Text({
					Position = UDim2.new(x, 10, 0, 4),
					Size = UDim2.new(w, -20, 1, -8),
					Text = s,
					TextColor3 = col,
					FontFace = UiKit.BoldFont,
					TextScaled = true,
				})
				limitText(label, 16)
				label.Parent = row
			end
			cell(item.rank, 0, 0.22, color:Lerp(Colors.Text, 0.34))
			cell(item.name, 0.22, 0.56, Colors.Text)
			cell(item.text, 0.78, 0.22, Colors.Text)
			row.Parent = list
		end
		confirm.Visible = math.abs(sum - 100) < 0.00001 and (state.open or state.preview)
		confirm.Text = if hasKey
			then "USE 1 KEY"
			elseif paid then "CHECKING PRICE"
			elseif state.preview then "TEST OPEN"
			else "OPEN   " .. UiKit.FormatCash(box.price)
		if stamp.buy then
			confirm.Visible = false
			local held = heldKey(state, id)
			if held then
				note.Text = "Use your " .. held .. " key first. It can give the same rewards."
				return
			end
			if not stamp.product or stamp.product <= 0 then
				note.Text = "This product is unavailable."
				return
			end
			task.spawn(function()
				local ok, product = pcall(function()
					return MarketplaceService:GetProductInfoAsync(stamp.product, Enum.InfoType.Product)
				end)
				if reviewing ~= stamp then
					return
				end
				if
					not ok
					or not product
					or not product.IsForSale
					or not product.PriceInRobux
					or math.abs(sum - 100) > 0.00001
					or not state.open
				then
					note.Text = "This key is currently unavailable."
					return
				end
				confirm.Text = "BUY ONE KEY    " .. tostring(product.PriceInRobux) .. " ROBUX"
				confirm.Visible = true
			end)
		end
	end
	info.Activated:Connect(function()
		review(selected)
	end)

	local function drawOdds()
		paintTier()
		for _, child in oddsRows:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if not state then
			drawPity()
			return
		end
		for _, box in state.boxes do
			if box.id == selected then
				oddsTitle.Text = string.upper(box.name) .. "   /   ODDS"
				for order, entry in box.odds do
					local row = frame({
						LayoutOrder = order,
						Size = UDim2.new(1, 0, 1 / math.max(1, #box.odds), -4),
						BackgroundColor3 = rankColor(entry.rank),
						BackgroundTransparency = 0.91,
					})
					UiKit.Corner(row, 5)
					local dot = frame({
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(0, 7, 0.5, 0),
						Size = UDim2.new(0, 4, 0.6, 0),
						BackgroundColor3 = rankColor(entry.rank),
					})
					UiKit.Corner(dot, 2)
					dot.Parent = row
					local name = UiKit.Text({
						Position = UDim2.fromOffset(20, 3),
						Size = UDim2.new(0.6, -20, 1, -6),
						Text = rankInfo[entry.rank] and rankInfo[entry.rank].name or entry.rank,
						TextColor3 = rankColor(entry.rank):Lerp(Colors.Text, 0.31),
						FontFace = UiKit.BoldFont,
					})
					limitText(name, 17)
					name.Parent = row
					local odds = UiKit.Text({
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, -9, 0, 3),
						Size = UDim2.new(0.4, -9, 1, -6),
						Text = entry.text,
						TextXAlignment = Enum.TextXAlignment.Right,
					})
					limitText(odds, 17)
					odds.Parent = row
					row.Parent = oddsRows
				end
			end
		end
		drawPity()
	end

	drawBoxes = function()
		if not state then
			return
		end
		cashLabel.Text = if state.cash then UiKit.FormatCash(state.cash) else ""
		local displayed = {}
		for _, box in state.boxes do
			if (box.productId ~= nil) == premium then
				table.insert(displayed, box)
			end
		end
		if state.restricted or #displayed == 0 then
			clearCards()
			tierBar.Visible = false
			status.Text = "Random purchases are unavailable. You can still equip items you own."
			return
		end
		tierBar.Visible = true
		if not table.find(displayed, entryFor(state, selected)) then
			selected = displayed[1].id
		end
		for order, box in displayed do
			local button = boxButtons[box.id]
			if not button then
				local large = #displayed < 3
				local b = UiKit.Button({
					Name = box.id,
					LayoutOrder = order,
					Size = UDim2.new(1, 0, 1 / #displayed, -12 * (#displayed - 1) / #displayed),
					BackgroundColor3 = Colors.Row,
					Text = "",
				})
				if not compact then
					previewCase(b, box.id, large)
				end
				local start = if compact then 0 elseif large then 0.49 else 0.32
				local tall = large and not compact
				local name = UiKit.Text({
					Name = "BoxName",
					Position = UDim2.new(start, 12, if tall then 0.17 else 0.08, 0),
					Size = UDim2.new(1 - start, -24, if tall then 0.21 else 0.37, 0),
					Text = box.name,
					FontFace = UiKit.BoldFont,
					TextWrapped = true,
					TextScaled = true,
				})
				limitText(name, if tall then 25 else 22)
				name.Parent = b
				local price = UiKit.Text({
					Name = "Price",
					Position = UDim2.new(start, 12, if tall then 0.39 else 0.47, 0),
					Size = UDim2.new(if tall then 1 - start else 0.58 - start, -12, if tall then 0.14 else 0.35, 0),
					Text = if box.productId
						then tostring(tiers.Prices[box.id]) .. " ROBUX"
						else UiKit.FormatCash(box.price),
					TextColor3 = Colors.Accent,
					FontFace = UiKit.BoldFont,
				})
				limitText(price, if tall then 21 else 18)
				price.Parent = b
				local openButton = UiKit.Button({
					Name = "Open",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -12, if tall then 0.72 else 0.65, 0),
					Size = UDim2.new(if tall then 1 - start else 0.4, -24, if tall then 0.21 else 0.38, 0),
					BackgroundColor3 = Colors.Good,
					Text = "OPEN",
				})
				limitText(openButton, if tall then 21 else 17)
				openButton.Parent = b
				b.Activated:Connect(function()
					selected = box.id
					drawBoxes()
					drawOdds()
				end)
				openButton.Activated:Connect(function()
					selected = box.id
					drawBoxes()
					drawOdds()
					review(box.id)
				end)
				b.Parent = boxList
				boxButtons[box.id] = b
				button = b
			end
			local isSelected = box.id == selected
			button.BackgroundColor3 = if isSelected
				then Colors.Row:Lerp(CrateModel.Accent(box.id), 0.13)
				else Colors.Row
			local outline = (button :: TextButton):FindFirstChild("Selected") :: UIStroke?
			if not outline then
				local made = stroke(button :: TextButton, Colors.Accent, 2)
				made.Name = "Selected"
				outline = made
			end
			(outline :: UIStroke).Enabled = isSelected
			local openButton = (button :: TextButton):FindFirstChild("Open") :: TextButton
			local keyCount = box.keys or 0
			openButton.Text = if box.soldOut
				then "COMPLETE"
				elseif keyCount > 0 then "USE KEY (" .. keyCount .. ")"
				elseif box.productId then "VIEW ODDS"
				elseif state.open or state.preview then "REVIEW"
				else "SOON"
			openButton.BackgroundColor3 = if box.soldOut
				then Colors.Row
				elseif premium then CrateModel.Accent(box.id)
				else Colors.Good
			openButton.TextColor3 = if premium and not box.soldOut then Colors.Ink else Colors.Text
			if premium then
				local priceLabel = button:FindFirstChild("Price") :: TextLabel
				priceLabel.TextColor3 = CrateModel.Accent(box.id):Lerp(Colors.Text, 0.35)
			end
		end
		if state.preview then
			status.Text = if mode == "Paints" or mode == "NitroCrates"
				then "Studio preview: free spins (what you win is added so you can try it)"
				else "Studio preview: free spins, nothing is granted"
		elseif not state.open then
			status.Text = `{crateWord()} open soon`
		else
			status.Text = if premium
				then "Keys are saved to your account. Review all eligible rewards before buying."
				else "Select a case to inspect the odds for your next roll."
		end
	end

	-- MY PAINTS: owned paints as swatch tiles; tap = on the car you're driving (again =
	-- off). The equipped one has a gold ring.
	local function drawMine()
		for _, child in minePanel:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if not state or not state.owned then
			return
		end
		local vehicleId = state.vehicleId
		local equipped = if vehicleId and state.equipped then state.equipped[vehicleId] else nil
		local count = 0
		for order, paint in Config.Paints do
			if not state.owned[paint.Id] then
				continue
			end
			count += 1
			local tile = UiKit.Button({
				Name = paint.Id,
				LayoutOrder = order,
				BackgroundColor3 = Colors.Panel,
				Text = "",
			})
			local swatch = frame({
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 6),
				Size = UDim2.fromOffset(52, 52),
				BackgroundColor3 = Color3.fromRGB(paint.Color[1], paint.Color[2], paint.Color[3]),
			})
			UiKit.Corner(swatch, 26)
			stroke(swatch, rankColor(paint.Rank), if equipped == paint.Id then 4 else 2)
			swatch.Parent = tile
			local name = UiKit.Text({
				Position = UDim2.new(0, 4, 1, -40),
				Size = UDim2.new(1, -8, 0, 20),
				Text = paint.Name,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			name.Parent = tile
			local rankText = UiKit.Text({
				Position = UDim2.new(0, 4, 1, -20),
				Size = UDim2.new(1, -8, 0, 16),
				Text = if equipped == paint.Id
					then "ON YOUR CAR"
					else string.upper(rankInfo[paint.Rank] and rankInfo[paint.Rank].name or paint.Rank),
				TextColor3 = if equipped == paint.Id then Colors.Accent else rankColor(paint.Rank),
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			rankText.Parent = tile
			tile.Activated:Connect(function()
				if not vehicleId then
					status.Text = "Get in a car first"
					return
				end
				local target = if equipped == paint.Id then nil else paint.Id
				task.spawn(function()
					local ok, result = pcall(function()
						return paintRemote:InvokeServer("Equip", vehicleId, target)
					end)
					if ok and typeof(result) == "table" then
						status.Text = result.message or ""
						if result.state then
							state = result.state
							drawMine()
						end
					end
				end)
			end)
			tile.Parent = minePanel
		end
		if count == 0 then
			status.Text = "No paints yet: open a paint crate"
		elseif not vehicleId then
			status.Text = "Get in a car to put a paint on it"
		else
			status.Text = "Tap a paint to put it on your car (tap again to take it off)"
		end
	end

	-- NITRO: every nitro variant. Tap one to preview it on your own car (only you see the
	-- preview; Client/BoostFX), tap it again to equip it (owned) or buy it (shop ones).
	-- Locked ones say how to get them. SEE ON CAR hides this screen for a moment.
	local previewId: string? = nil
	local function setPreview(id: string?)
		previewId = id
		local car = Contract.GetPlayerCar(player)
		if car then
			car:SetAttribute(PREVIEW_ATTRIBUTE, id) -- local only: never replicates
		end
	end
	local previewButton = UiKit.Button({
		Name = "SeeOnCar",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -10),
		Size = UDim2.fromOffset(if compact then 110 else 160, if compact then 34 else 40),
		BackgroundColor3 = Colors.Accent,
		TextColor3 = Color3.new(0, 0, 0),
		Text = "SEE ON CAR",
		Visible = false,
	})
	limitText(previewButton, 18)
	previewButton.Parent = panel
	local peeking = false
	-- The preview ends when this screen goes away (closed, or another panel opened).
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible and not peeking and previewId then
			setPreview(nil)
		end
	end)
	previewButton.Activated:Connect(function()
		if peeking or not previewId then
			status.Text = "Tap a nitro first"
			return
		end
		if not Contract.GetPlayerCar(player) then
			status.Text = "Get in a car to see it"
			return
		end
		peeking = true
		panel.Visible = false
		-- The camera swings to a side view (Nafis's CarCamera) and the HUD stays away
		-- (UiKit.HideWhenBusy), so the effect is in clear view.
		player:SetAttribute("CarShowcase", true)
		task.delay(4, function()
			peeking = false
			player:SetAttribute("CarShowcase", nil)
			if mode == "Boost" and not spinning then
				panel.Visible = true
			end
		end)
	end)

	local confirmId: string? = nil -- a dear one asks once more before it takes your cash
	drawBoost = function()
		for _, child in minePanel:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if not state or not state.owned then
			return
		end
		cashLabel.Text = if state.cash then UiKit.FormatCash(state.cash) else ""
		for tier, button in tierButtons do
			local on = tier == nitroTier
			button.BackgroundColor3 = if on then Colors.Accent else Colors.Row
			for _, label in button:GetChildren() do
				if label:IsA("TextLabel") then
					label.TextColor3 = if on
						then Color3.new(0, 0, 0)
						elseif label.Name == "Title" then Colors.Text
						else Colors.Muted
				end
			end
		end
		local ownedCount = 0
		for order, boost in Config.BoostColors :: { any } do
			local owned = state.owned[boost.Id] == true or boost.Price == 0
			if owned then
				ownedCount += 1
			end
			if boost.Tier ~= nitroTier then
				continue
			end
			local equipped = state.equipped == boost.Id
			local picked = previewId == boost.Id
			local tile = UiKit.Button({
				Name = boost.Id,
				LayoutOrder = order,
				BackgroundColor3 = if picked then Colors.Row else Colors.Panel,
				Text = "",
			})
			if picked or equipped then
				stroke(tile, if picked then Colors.Accent else Colors.Good, 2)
			end
			-- The nitro's own flame, in its colours.
			local art = frame({
				Position = UDim2.fromOffset(8, 8),
				Size = UDim2.new(1, -16, 0, if compact then 36 else 50),
				BackgroundColor3 = Colors.Ink,
				ClipsDescendants = true,
			})
			UiKit.Corner(art, 8)
			local rank = rankColor(boost.Rank)
			stroke(art, rank, 1.5)
			local function flame(color: { number }, wide: number, tall: number): ImageLabel
				local image = Instance.new("ImageLabel")
				image.BackgroundTransparency = 1
				image.AnchorPoint = Vector2.new(0, 0.5)
				image.Position = UDim2.new(0, 6, 0.5, 0)
				image.Size = UDim2.new(wide, -12, tall, 0)
				image.Image = PLUME
				image.ImageColor3 = Color3.fromRGB(color[1], color[2], color[3])
				image.Parent = art
				return image
			end
			local outer = flame(boost.Edge, 1, 1.5)
			if boost.Id == "Rainbow" or boost.Color2 then
				outer.ImageColor3 = Color3.new(1, 1, 1)
				local gradient = Instance.new("UIGradient")
				gradient.Color = if boost.Id == "Rainbow"
					then ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 40, 40)),
						ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 220, 0)),
						ColorSequenceKeypoint.new(0.55, Color3.fromRGB(0, 255, 90)),
						ColorSequenceKeypoint.new(0.8, Color3.fromRGB(0, 140, 255)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 200)),
					})
					else ColorSequence.new(
						Color3.fromRGB(boost.Edge[1], boost.Edge[2], boost.Edge[3]),
						Color3.fromRGB(boost.Color2[1], boost.Color2[2], boost.Color2[3])
					)
				gradient.Parent = outer
			end
			flame(boost.Core, 0.55, 0.7)
			art.Parent = tile
			local top = if compact then 48 else 66
			local name = UiKit.Text({
				Position = UDim2.fromOffset(12, top),
				Size = UDim2.new(1, -24, 0, if compact then 16 else 20),
				Text = boost.Name,
				FontFace = UiKit.BoldFont,
			})
			name.Parent = tile
			local look = UiKit.Text({
				Position = UDim2.fromOffset(12, top + 23),
				Size = UDim2.new(1, -24, 0, 28),
				Text = boost.Look,
				Visible = not compact, -- no room on a phone: SEE ON CAR shows it
				TextColor3 = Colors.Muted,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
			})
			limitText(look, 13)
			look.Parent = tile
			local rankText = UiKit.Text({
				Position = UDim2.new(0, 12, 1, if compact then -42 else -38),
				Size = UDim2.new(0.5, -16, 0, 14),
				Text = if boost.Price == 0 then "STANDARD" else string.upper(rankInfo[boost.Rank].name),
				TextColor3 = if boost.Price == 0 then Colors.Muted else rank,
			})
			rankText.Parent = tile
			local priceText = UiKit.Text({
				Position = UDim2.new(0.5, 0, 1, if compact then -44 else -40),
				Size = UDim2.new(0.5, -12, 0, 18),
				Text = if equipped then "EQUIPPED" elseif owned then "OWNED" else UiKit.FormatCash(boost.Price),
				TextColor3 = if equipped then Colors.Accent elseif owned then Colors.Good else Colors.Text,
				FontFace = UiKit.BoldFont,
				TextXAlignment = Enum.TextXAlignment.Right,
			})
			priceText.Parent = tile
			tile.Activated:Connect(function()
				local price = UiKit.FormatCash(boost.Price)
				if previewId ~= boost.Id then
					-- First tap: preview it and say how to get it.
					confirmId = nil
					setPreview(boost.Id)
					drawBoost()
					local ways = NitroUnlocks.howToGet(boost)
					status.Text = if equipped
						then `{boost.Name}: on your car`
						elseif owned then `{boost.Name}: tap again to equip`
						elseif #ways > 0 then `{boost.Name}: tap again to buy for {price}. Also: {table.concat(
							ways,
							" / "
						)}`
						else `{boost.Name}: tap again to buy for {price}. Only sold here.`
					return
				end
				if equipped then
					return
				end
				if not owned then
					if state.cash and state.cash < boost.Price then
						status.Text = `{boost.Name}: you need {UiKit.FormatCash(boost.Price - state.cash)} more`
						return
					elseif boost.Tier > 1 and confirmId ~= boost.Id then
						confirmId = boost.Id
						status.Text = `Buy {boost.Name} for {price}? Tap it once more.`
						return
					end
				end
				confirmId = nil
				task.spawn(function()
					local ok, result = pcall(function()
						return paintRemote:InvokeServer(if owned then "BoostEquip" else "BoostBuy", boost.Id)
					end)
					if ok and typeof(result) == "table" then
						status.Text = result.message or ""
						if result.state and mode == "Boost" then
							state = result.state
							drawBoost()
						end
					end
				end)
			end)
			tile.Parent = minePanel
		end
		if previewId then
			return -- keep the picked variant's text
		end
		local tierInfo = Config.NitroTiers[nitroTier]
		status.Text = if state.preview
			then `{tierInfo.Line}. {ownedCount}/{#Config.BoostColors} owned. Studio: the shop is free here.`
			else `{tierInfo.Line}. {ownedCount}/{#Config.BoostColors} owned. Tap one to see it on your car.`
	end

	local refreshId = 0
	refresh = function()
		refreshId += 1
		local seq = refreshId
		task.spawn(function()
			local asked = mode
			local ok, result = pcall(function()
				return boxRemote():InvokeServer(if mode == "Boost" then "BoostGet" else boxAction("Get"))
			end)
			if ok and typeof(result) == "table" and asked == mode and seq == refreshId and not spinning then
				state = result
				if promptId ~= 0 then
					for _, item in (result.boxes or {}) do
						if tiers.Products[item.id] == promptId and (item.keys or 0) > 0 then
							promptId = 0
							break
						end
					end
				end
				if mode == "Boost" then
					drawBoost()
				elseif mode == "Mine" then
					drawMine()
				else
					drawBoxes()
					drawOdds()
				end
			end
		end)
	end

	local function switchTier(value: boolean)
		if spinning or sheet.Visible or premium == value or not state or state.restricted then
			return
		end
		premium = value
		clearCards()
		drawBoxes()
		drawOdds()
	end
	cashTab.Activated:Connect(function()
		switchTier(false)
	end)
	robuxTab.Activated:Connect(function()
		switchTier(true)
	end)

	local function storeRefresh()
		if panel.Visible and not spinning then
			refresh()
		end
	end
	local storeRemotes = ReplicatedStorage.Nafis:FindFirstChild("Remotes")
	local changed = storeRemotes and storeRemotes:FindFirstChild("StoreChanged")
	if changed and changed:IsA("RemoteEvent") then
		changed.OnClientEvent:Connect(function(key)
			if key and tiers.Products[key] then
				if promptId == tiers.Products[key] then
					promptId = 0
				end
				hideSheet()
				storeRefresh()
			end
		end)
	end
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, id, bought)
		if userId ~= player.UserId or id ~= promptId then
			return
		end
		if not bought then
			promptId = 0
		end
		status.Text = if bought then "Waiting for a saved key..." else "Purchase canceled."
		task.delay(0.5, storeRefresh)
		if bought then
			task.delay(3, storeRefresh)
		end
	end)
	confirm.Activated:Connect(function()
		local stamp = reviewing
		if waiting or spinning or not stamp or not sheet.Visible or not confirm.Visible or promptId ~= 0 then
			return
		end
		waiting = true
		confirm.Visible = false
		local ok, data = pcall(function()
			return boxRemote():InvokeServer(boxAction("Get"))
		end)
		if stamp ~= reviewing or mode ~= stamp.mode then
			return
		end
		hideSheet()
		if not ok or type(data) ~= "table" then
			status.Text = "Could not verify the odds. Please try again."
			return
		end
		state = data
		drawBoxes()
		drawOdds()
		local fresh = entryFor(data, stamp.id)
		if data.restricted or not fresh or fresh.soldOut or signature(fresh) ~= stamp.details then
			status.Text = "Availability changed. Review the current odds before continuing."
			return
		end
		if stamp.buy then
			if heldKey(data, stamp.id) then
				status.Text = "Use the key you already have before purchasing another."
				return
			end
			if not data.open or stamp.product ~= tiers.Products[stamp.id] or stamp.product <= 0 then
				return
			end
			promptId = stamp.product
			local prompted = pcall(function()
				MarketplaceService:PromptProductPurchase(player, stamp.product)
			end)
			if not prompted then
				promptId = 0
				status.Text = "Purchase unavailable."
			end
		else
			refreshId += 1
			MysteryBox._open(stamp.id)
		end
	end)
	-- Switching tabs: fresh state from the right shop; the box cards are rebuilt.
	local function setMode(newMode: string)
		hideSheet()
		premium = false
		tierBar.Visible = false
		mode = newMode
		state = nil
		for _, button in boxButtons do
			button:Destroy()
		end
		table.clear(boxButtons)
		selected = if newMode == "Paints"
			then "SprayCrate"
			elseif newMode == "NitroCrates" then "NitroCan"
			else "Standard"
		boxList.Visible = newMode ~= "Mine" and newMode ~= "Boost"
		oddsPanel.Visible = newMode ~= "Mine" and newMode ~= "Boost"
		minePanel.Visible = newMode == "Mine" or newMode == "Boost"
		nitroTiers.Visible = newMode == "Boost"
		local top = if newMode == "Boost" then 72 + TIER_HEIGHT + 12 else 72
		minePanel.Position = UDim2.fromOffset(18, top)
		minePanel.Size = UDim2.new(1, -36, 1, -(top + 60))
		previewButton.Visible = newMode == "Boost"
		status.Size = UDim2.new(1, if newMode == "Boost" then -200 else -36, 0, 28) -- clear of SEE ON CAR
		mineGrid.CellSize = if newMode == "Boost"
			then UDim2.fromOffset(if compact then 174 else 230, if compact then 118 else 192)
			else UDim2.fromOffset(if compact then 96 else 126, if compact then 96 else 120)
		setPreview(nil)
		status.Text = ""
		for name, button in tabButtons do
			button.BackgroundColor3 = if name == newMode then Colors.Accent else Colors.Row
			button.TextColor3 = if name == newMode then Color3.new(0, 0, 0) else Colors.Text
		end
		refresh()
	end
	for name, button in tabButtons do
		button.Activated:Connect(function()
			if not spinning then
				setMode(name)
			end
		end)
	end
	setMode("Cars")

	-- Spin ----------------------------------------------------------------------------------
	local spinModel: Model? = nil

	-- The won car, painted in its rarity colour (templates are unpainted until the game
	-- builds them), glass and lights finished like Nafis's CarBuilder does.
	local PAINTED = { Body = true, Roof = true, Mirrors = true }
	local LIGHTS = { Headlights = true, Taillights = true }
	local function showCar(carId: string, color: Color3)
		if spinModel then
			spinModel:Destroy()
			spinModel = nil
		end
		local template = UiKit.VehicleTemplate(carId)
		if not template then
			return
		end
		local model = template:Clone()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				if d.Transparency >= 0.99 then
					d:Destroy() -- hitboxes would spoil the framing
				elseif PAINTED[d.Name] then
					d.Color = color
					d.Material = Enum.Material.SmoothPlastic
					d.Reflectance = 0.08
				elseif d.Name == "Glass" then
					d.Color = Color3.fromRGB(20, 24, 32)
					d.Transparency = 0.2
					d.Reflectance = 0.15
				elseif LIGHTS[d.Name] then
					d.Material = Enum.Material.Neon
				end
			elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
				d:Destroy()
			end
		end
		spinModel = model
	end

	local shakeUntil = 0
	local shakeLength = 1
	local shakeStrength = 0
	-- Skipping the spin is a Robux game pass (Config.SkipSpinPassId; 0 = off for all).
	-- Cosmetic only, so a client-side ownership check is enough.
	local passId: number = Config.SkipSpinPassId or 0
	local ownsSkip = false
	if passId > 0 then
		task.spawn(function()
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
			end)
			ownsSkip = ok and owns == true
		end)
		MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, id, bought)
			if who == player and id == passId and bought then
				ownsSkip = true
				skipHint.Text = "Skip unlocked! Click to skip"
			end
		end)
	end
	local function skipText(): string
		if ownsSkip then
			return if UserInputService.TouchEnabled then "Tap to skip" else "Click or press Space to skip"
		elseif passId > 0 then
			return "View Skip Pass  ·  Robux"
		end
		return ""
	end

	local skipSpin: (() -> ())? = nil -- set while the strip is racing
	local function trySkip()
		if not skipSpin then
			return
		end
		if ownsSkip then
			skipSpin()
		elseif passId > 0 then
			MarketplaceService:PromptGamePassPurchase(player, passId)
		end
	end
	skipButton.Activated:Connect(trySkip)
	-- quick = the failsafe path (error, reset, stall): no pauses, straight to the result.
	local function showReveal(result: Names.BoxResult, quick: boolean?)
		local win = result.card :: Names.BoxCard
		local color = rankColor(win.rank)
		local drama = dramaFor(win.rank)
		local tier = rankIndex(win.rank)
		local nitroWin = mode == "NitroCrates"
		revealRank.Text = (rankInfo[win.rank] and rankInfo[win.rank].name or win.rank):upper()
			.. (if nitroWin then " NITRO" elseif win.color then " PAINT" else "")
		revealRank.TextColor3 = color
		revealName.Text = win.carName
		local notes = {}
		if result.duplicate then
			table.insert(notes, `Already owned: +{UiKit.FormatCash(result.refund or 0)}`)
		end
		if result.forced then
			table.insert(notes, "Guaranteed by your spin streak")
		end
		if result.preview then
			table.insert(notes, "Studio preview: not added to your garage")
		end
		revealNote.Text = table.concat(notes, "  |  ")
		local labelX = if win.color then 0.57 else 0.5
		revealName.Position = UDim2.fromScale(labelX, if #notes > 0 then 0.1 else 0.26)
		revealNote.Position = UDim2.fromScale(labelX, 0.61)
		revealName.Size = UDim2.fromScale(if win.color then 0.73 else 0.92, 0.48)
		revealNote.Size = UDim2.fromScale(revealName.Size.X.Scale, 0.27)
		revealCardStroke.Color = color
		revealCardGradient.Color = ColorSequence.new(Colors.Row, color:Lerp(Colors.Row, 0.6))
		if win.color then
			revealSwatch.Visible = true
			revealSwatch.BackgroundColor3 = Color3.fromRGB(win.color[1], win.color[2], win.color[3])
			revealSwatchStroke.Color = color
		else
			revealSwatch.Visible = false
		end
		local ok, err = pcall(function()
			if nitroWin then
				-- A nitro: a dark showroom car with a glowing jet in the variant's colours.
				local active = Contract.GetPlayerCar(player)
				local id = active and active:GetAttribute("VehicleId")
				showCar(if typeof(id) == "string" then id else "ElantisN", Color3.fromRGB(26, 26, 32))
			elseif win.color then
				-- A paint: show it on the car you drive (or a showroom car if you are not in one).
				local carId = if state and state.vehicleId then state.vehicleId else "ElantisN"
				showCar(carId, Color3.fromRGB(win.color[1], win.color[2], win.color[3]))
			else
				showCar(win.carId, color:Lerp(Color3.new(0, 0, 0), 0.3))
			end
		end)
		if not ok then
			-- The 3D car is a garnish: never let it block the reveal.
			warn(`[MysteryBox] reveal car failed: {err}`)
		end

		if drama.flash == "blackout" then
			-- Blackout, then a red flash.
			flash.BackgroundColor3 = Color3.new(0, 0, 0)
			flash.BackgroundTransparency = 0
			play("rbxasset://sounds/bass.wav", 0.8, 0.45)
			if not quick then
				task.wait(0.9)
			end
			flash.BackgroundColor3 = color
			flash.BackgroundTransparency = 0.05
			TweenService:Create(flash, TweenInfo.new(1.4, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
		elseif drama.flash == "white" then
			-- Legendary / Mythic: a white-hot flash fading into the rank colour.
			flash.BackgroundColor3 = Color3.new(1, 1, 1)
			flash.BackgroundTransparency = 0
			TweenService
				:Create(flash, TweenInfo.new(if tier >= rankIndex("Mythic") then 1.1 else 0.8, Enum.EasingStyle.Quad), {
					BackgroundTransparency = 1,
					BackgroundColor3 = color,
				})
				:Play()
		elseif drama.flash == "soft" then
			-- Epic and below: a quick wash of the rank colour, out of the chest's light.
			flash.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.4)
			flash.BackgroundTransparency = 0.15
			TweenService:Create(flash, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
		else
			flash.BackgroundTransparency = 1
		end
		shakeLength = math.max(drama.shake, 0.01)
		shakeStrength = drama.shakeStrength
		shakeUntil = os.clock() + drama.shake
		local price = nil
		for _, box in (state and state.boxes or {}) :: { any } do
			if box.id == selected then
				price = box.price
			end
		end
		again.Text = if premium
			then "REVIEW ODDS"
			elseif result.preview or not price then "OPEN AGAIN"
			else `OPEN AGAIN  {UiKit.FormatCash(price)}`
		reveal.Visible = true
		overlay.Visible = false
		if not stage then
			openStage(selected, win.rank) -- the roll was cut short before (or while) the stage stood
		end
		stage.Prize(spinModel, color, math.clamp((tier - 1) / 7, 0, 1), nitroWin)
		local nitro = nitroWin and boostById[win.carId]
		if spinModel and nitro then
			showroomJets(spinModel, nitro) -- after the stage has measured the car
		end
		revealScale.Scale = drama.titleScale
		TweenService:Create(revealScale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		revealCardScale.Scale = 0.4
		TweenService:Create(revealCardScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
		-- A win sting that grows with the rank, then a run of chimes climbing as the sparkles land.
		UiKit.PlaySound("Reveal", 1, 1.2)
		UiKit.PlaySound(if tier >= rankIndex("Epic") then "Win" else "WinSmall", 1, 1 + tier * 0.06)
		for note = 1, 2 + tier do
			task.delay(0.12 + note * 0.09, function()
				if reveal.Visible then
					UiKit.PlaySound("Coin", 0.8 + note * 0.11, 0.8)
				end
			end)
		end
		if tier >= rankIndex("Legendary") then
			play("rbxasset://sounds/bass.wav", 0.6, 0.8)
		end
	end

	-- Spin lifecycle: the whole show runs in spinThread. abortSpin (error, reset, watchdog,
	-- failsafe X) cancels it and jumps to the reveal of the result the server already gave.
	local spinToken = 0
	local spinThread: thread? = nil
	local pendingOutcome: Names.BoxResult? = nil
	local setOpen: (boolean) -> ()

	local spinJunk: { any } = {} -- connections / instances the running spin made
	local function clearSpinJunk()
		for _, item in spinJunk do
			if typeof(item) == "RBXScriptConnection" then
				item:Disconnect()
			else -- an instance
				item:Destroy()
			end
		end
		table.clear(spinJunk)
	end

	local function resetSpinScreen()
		clearSpinJunk()
		skipSpin = nil
		skipHint.Visible = false
		spinClose.Visible = false
		window.Visible = true
		window.Position = UDim2.fromScale(0.5, STRIP_Y)
		windowGlow.Transparency = 1
		windowGlow.Thickness = 3
		for _, arrow in pointers do
			arrow.Visible = true
		end
		overlay.Visible = false
		overlay.BackgroundTransparency = 0.75
		flash.BackgroundTransparency = 1
	end

	local function abortSpin(why: string)
		spinToken += 1
		local thread = spinThread
		spinThread = nil
		if thread and thread ~= coroutine.running() and coroutine.status(thread) ~= "dead" then
			pcall(task.cancel, thread)
		end
		resetSpinScreen()
		local outcome = pendingOutcome
		pendingOutcome = nil
		if outcome and not reveal.Visible then
			warn(`[MysteryBox] spin cut short ({why}): showing the result`)
			local ok, err = pcall(showReveal, outcome, true)
			if ok then
				return
			end
			warn(`[MysteryBox] reveal failed: {err}`)
			reveal.Visible = false
			status.Text = `You got {outcome.card and outcome.card.carName or "your prize"}!`
		end
		if not reveal.Visible then
			closeStage()
			spinning = false
			setOpen(true)
		end
	end
	spinClose.Activated:Connect(function()
		abortSpin("closed")
	end)

	-- The show for one result: crate lid, the strip (with a near miss for Legendary+),
	-- the landing, the charge-up, the reveal. Runs inside spinThread.
	local function runSpin(outcome: Names.BoxResult, boxId: string, token: number)
		local win = outcome.card :: Names.BoxCard
		local drama = dramaFor(win.rank)
		local winColor = rankColor(win.rank)

		-- Build the strip and race it to the win.
		for _, child in strip:GetChildren() do
			child:Destroy()
		end
		local reel = outcome.reel :: { Names.BoxCard }
		for index, info in reel do
			newCard(info, index).Parent = strip
		end
		local stop = outcome.stop or #reel
		local step = CARD_WIDTH + CARD_GAP
		-- Don't always stop dead centre (less wobble on a near miss: it lands cleanly).
		local jitter = (math.random() - 0.5) * CARD_WIDTH * (if drama.tease then 0.3 else 0.6)
		local finalX = -((stop - 1) * step + CARD_WIDTH / 2 + jitter)
		-- Near miss: the strip stalls with the marker just short of the win card...
		local stallX = -((stop - 1) * step - CARD_GAP / 2 - 3)
		strip.Position = UDim2.new(0.5, 0, 0, 10)
		overlay.BackgroundTransparency = 0.75
		windowGlow.Transparency = 1
		windowGlow.Thickness = 3
		overlay.Visible = true
		panel.Visible = false
		window.Visible = true
		openStage(boxId, win.rank)
		skipHint.Text = skipText()
		skipHint.Visible = skipHint.Text ~= ""

		local function markUnder(x: number)
			-- The marker and arrows take the colour of the card they're over.
			local card = reel[math.floor(-x / step) + 1]
			local color = if card then rankColor(card.rank) else Colors.Accent
			marker.BackgroundColor3 = color
			if stage then
				stage.Pulse(color)
			end
			for _, arrow in pointers do
				arrow.TextColor3 = color
			end
		end
		markUnder(0)

		local position = Instance.new("NumberValue")
		position.Value = 0
		table.insert(spinJunk, position)
		local lastCard = 0
		table.insert(
			spinJunk,
			position.Changed:Connect(function(x: number)
				strip.Position = UDim2.new(0.5, x, 0, 10)
				local under = math.floor(-x / step)
				if under ~= lastCard then
					lastCard = under
					markUnder(x)
					-- Ticks climb in pitch as the strip slows: the tension builds.
					local done = math.clamp(x / finalX, 0, 1)
					UiKit.PlaySound("Tick", 0.85 + done * 0.7)
				end
			end)
		)
		local skipped = false
		local current: Tween? = nil
		skipSpin = function()
			skipped = true
			if current then
				current:Cancel()
			end
		end
		local function glide(target: number, seconds: number, style: Enum.EasingStyle)
			if skipped then
				return
			end
			local tween = TweenService:Create(position, TweenInfo.new(seconds, style, Enum.EasingDirection.Out), {
				Value = target,
			})
			current = tween
			tween:Play()
			tween.Completed:Wait()
			current = nil
		end
		if drama.tease then
			glide(stallX, drama.spinTime, Enum.EasingStyle.Quint)
			if not skipped then
				-- ...hangs there, the win card glowing next door...
				local nextCard = strip:FindFirstChild(`Card{stop}`)
				local edge = nextCard and nextCard:FindFirstChildOfClass("UIStroke")
				if edge then
					TweenService
						:Create(edge, TweenInfo.new(0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 1, true), {
							Thickness = 6,
						})
						:Play()
				end
				play("rbxasset://sounds/electronicpingshort.wav", 0.3, 0.6)
				task.wait(0.45)
			end
			-- ...then creeps over onto it.
			glide(finalX, drama.creep, Enum.EasingStyle.Sine)
		else
			glide(finalX, drama.spinTime, Enum.EasingStyle.Quint)
		end
		skipSpin = nil
		clearSpinJunk()
		strip.Position = UDim2.new(0.5, finalX, 0, 10) -- a skip lands here too
		markUnder(finalX)
		skipHint.Visible = false

		-- The winning card pops (bigger for better ranks) and the strip lights up.
		local winCard = strip:FindFirstChild(`Card{stop}`)
		if winCard then
			local pop = Instance.new("UIScale")
			pop.Parent = winCard
			TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = drama.pop,
			}):Play()
			local edge = winCard:FindFirstChildOfClass("UIStroke")
			if edge then
				TweenService:Create(edge, TweenInfo.new(0.25), { Thickness = 5 }):Play()
			end
		end
		if drama.flash ~= "none" then
			windowGlow.Color = winColor
			windowGlow.Transparency = 0
		end
		play("rbxasset://sounds/electronicpingshort.wav", 0.35, 0.9)
		if drama.shake > 0 then
			-- A jolt of the strip on landing.
			local started = os.clock()
			table.insert(
				spinJunk,
				RunService.RenderStepped:Connect(function()
					local left = 1 - (os.clock() - started) / 0.35
					if left <= 0 then
						window.Position = UDim2.fromScale(0.5, STRIP_Y)
						return
					end
					local s = drama.shakeStrength * 0.6 * left
					window.Position = UDim2.new(0.5, (math.random() - 0.5) * s, STRIP_Y, (math.random() - 0.5) * s)
				end)
			)
		end
		task.wait(0.55)
		clearSpinJunk()
		windowGlow.Transparency = 1
		openCrate(win.rank)
		clearSpinJunk()
		window.Position = UDim2.fromScale(0.5, STRIP_Y)
		windowGlow.Transparency = 1
		if spinToken ~= token then
			return
		end
		pendingOutcome = nil
		spinThread = nil
		showReveal(outcome)
	end

	function MysteryBox._open(boxId: string)
		if spinning then
			return
		end
		if state and state.restricted then
			return
		end
		local chosen = entryFor(state, boxId)
		if not chosen or chosen.soldOut or (chosen.productId and (chosen.keys or 0) < 1) then
			return
		end
		if state and not state.open and not state.preview then
			status.Text = `{crateWord()} open soon`
			return
		end
		spinning = true
		status.Text = "Opening..."
		local ok, result = pcall(function()
			return boxRemote():InvokeServer(boxAction("Open"), boxId)
		end)
		if not ok or typeof(result) ~= "table" then
			status.Text = "Couldn't reach the server"
			spinning = false
			return
		end
		local outcome = result :: Names.BoxResult
		if outcome.state then
			state = outcome.state
			drawBoxes()
			drawOdds()
		end
		if not outcome.ok or not outcome.reel or not outcome.card then
			status.Text = outcome.message
			spinning = false
			return
		end
		status.Text = ""

		spinToken += 1
		local token = spinToken
		pendingOutcome = outcome
		local drama = dramaFor((outcome.card :: Names.BoxCard).rank)
		-- Longest honest run: roll + stall + creep + landing + chest + blackout.
		local rattle, pour = chestTimes(rankIndex((outcome.card :: Names.BoxCard).rank))
		local expected = drama.spinTime + 0.45 + drama.creep + 0.55 + 0.4 + rattle + pour + 1
		-- Watchdog: a spin that runs well past that gets an X, then is finished for you.
		task.delay(expected + 2, function()
			if spinToken == token and spinning and not reveal.Visible then
				spinClose.Visible = true
			end
		end)
		task.delay(expected + 5, function()
			if spinToken == token and spinning and not reveal.Visible then
				abortSpin("watchdog")
			end
		end)
		local thread = task.spawn(function()
			local done, err = xpcall(runSpin, debug.traceback, outcome, boxId, token)
			if not done then
				warn(`[MysteryBox] spin failed: {err}`)
				if spinToken == token then
					abortSpin("error")
				end
			end
		end)
		if spinToken == token and coroutine.status(thread) ~= "dead" then
			spinThread = thread
		end
	end

	setOpen = function(open: boolean)
		if open then
			refresh()
		end
		panel.Visible = open
	end

	local function closeReveal()
		reveal.Visible = false
		closeStage()
		shakeUntil = 0
		flash.BackgroundTransparency = 1
		spinning = false
		-- Back to the menu; a re-open hides it again once the strip starts (and if the
		-- server says no, e.g. not enough cash, the reason shows there).
		setOpen(true)
	end
	collect.Activated:Connect(closeReveal)
	-- A character reset mid-spin skips to the result (the GUI itself survives: ResetOnSpawn
	-- is off), so nothing is left half-shown over the respawned player.
	player.CharacterAdded:Connect(function()
		if spinning and not reveal.Visible then
			abortSpin("respawn")
		end
	end)
	again.Activated:Connect(function()
		closeReveal()
		review(selected)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if skipSpin and ownsSkip and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return) then
			trySkip()
		elseif reveal.Visible and input.KeyCode == Enum.KeyCode.Return then
			closeReveal()
		elseif reveal.Visible and input.KeyCode == Enum.KeyCode.R then
			closeReveal()
			review(selected)
		end
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)

	local openButton = UiKit.MenuButton("BoxButton", "BOX", "B", 6)
	openButton.Activated:Connect(function()
		if not spinning then
			setOpen(not panel.Visible)
		end
	end)
	UiKit.OnOpenPanel("MysteryBox", function()
		setOpen(true)
	end)
	-- The garage's NITRO button opens straight on the NITRO tab.
	UiKit.OnOpenPanel("Nitro", function()
		if not spinning then
			setMode("Boost")
			setOpen(true)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or spinning or input.KeyCode ~= TOGGLE_KEY then
			return
		end
		setOpen(not panel.Visible)
	end)

	-- Everyone sees the big pulls.
	local bannerToken = 0
	announceRemote.OnClientEvent:Connect(function(name: any, rank: any, carName: any)
		if typeof(name) ~= "string" or typeof(rank) ~= "string" or typeof(carName) ~= "string" then
			return
		end
		-- The server sends a win before the opening animation has finished.
		-- The opener sees the full reveal. Other players still see the banner.
		if spinning and name == player.DisplayName then
			return
		end
		bannerToken += 1
		local token = bannerToken
		local color = rankColor(rank)
		local hex = color:ToHex()
		local rankName = (rankInfo[rank] and rankInfo[rank].name or rank):upper()
		bannerText.Text = `{name} pulled a <font color="#{hex}"><b>{rankName}</b></font> {carName}!`
		bannerStroke.Color = color
		TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Back), {
			Position = UDim2.new(0.5, 0, 0, 56),
		}):Play()
		task.delay(4.5, function()
			if token == bannerToken then
				TweenService:Create(banner, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -80) }):Play()
			end
		end)
	end)

	-- Per-frame: shake the panels.
	RunService.RenderStepped:Connect(function()
		if not reveal.Visible then
			return
		end
		if os.clock() < shakeUntil then
			-- The whole reveal shakes, fading out over the rank's shake time.
			local strength = shakeStrength * (shakeUntil - os.clock()) / shakeLength
			local dx, dy = (math.random() - 0.5) * strength, (math.random() - 0.5) * strength
			revealRank.Position = UDim2.new(0.5, dx, 0.08, dy)
			revealCard.Position = UDim2.new(0.5, dx * 0.4, 0.625, dy * 0.4)
		else
			revealRank.Position = UDim2.fromScale(0.5, 0.08)
			revealCard.Position = UDim2.fromScale(0.5, 0.625)
		end
	end)
end

return MysteryBox
