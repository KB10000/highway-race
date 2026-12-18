--!strict
-- Mystery box screen (BOX menu button or the B key): pick a box, see the odds and your
-- pity progress, open it. The server rolls (Server/MysteryBox); this only shows it:
-- a strip of car cards races past and slows onto the win (one better card teases right
-- after it), then the reveal: the car turning in 3D under a beam in its rarity colour.
-- Everything scales with the rarity (dramaFor): Legendary+ rolls longer, stalls just short
-- of the win and creeps over (the near miss), charges up, then flashes, shakes, rings out
-- shockwaves and confetti; CALAMITY adds a blackout and a red flash.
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

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.B
local CARD_WIDTH = 132 -- 108 on phones (set in Start)
local CARD_HEIGHT = 170
local CARD_GAP = 10
local CRATE_TIME = 1.45 -- the lid beat before the roll (openCrate)
local PREVIEW_ATTRIBUTE = "AbdurBoostPreview" -- local car attribute read by Client/BoostFX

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
	rings: number, -- shockwave rings at the reveal
	confetti: number,
	shake: number, -- seconds
	shakeStrength: number, -- pixels at the start of the shake
	charge: number, -- seconds the screen dims and the card pulses before the reveal
	titleScale: number, -- the rank title slams in from this scale
	beamSpeed: number, -- degrees per second
}

local function dramaFor(rank: string): Drama
	local tier = rankIndex(rank)
	local drama: Drama = {
		spinTime = 5.2,
		tease = false,
		creep = 0,
		pop = 1.06,
		flash = "none",
		rings = 0,
		confetti = 0,
		shake = 0,
		shakeStrength = 0,
		charge = 0,
		titleScale = 2.2,
		beamSpeed = 25,
	}
	if tier >= rankIndex("Rare") then
		drama.pop = 1.08
		drama.rings = 1
		drama.beamSpeed = 35
	end
	if tier >= rankIndex("Epic") then
		drama.flash = "soft"
		drama.confetti = 50
		drama.rings = 2
		drama.shake = 0.25
		drama.shakeStrength = 6
		drama.beamSpeed = 45
	end
	if tier >= rankIndex("Legendary") then
		drama.spinTime = 6.4
		drama.tease = true
		drama.creep = 1.1
		drama.pop = 1.11 -- the strip window is 190 tall: 1.117 is the most a 170 card can grow
		drama.flash = "white"
		drama.rings = 3
		drama.confetti = 100
		drama.shake = 0.6
		drama.shakeStrength = 16
		drama.charge = 0.7
		drama.titleScale = 3
		drama.beamSpeed = 70
	end
	if tier >= rankIndex("Mythic") then
		drama.spinTime = 7
		drama.creep = 1.4
		drama.rings = 4
		drama.confetti = 140
		drama.shake = 0.9
		drama.shakeStrength = 22
		drama.charge = 0.9
		drama.titleScale = 3.4
		drama.beamSpeed = 95
	end
	if rank == "Calamity" or rank == "Singularity" then -- SINGULARITY (EXOTIC) gets the full Calamity show and more below
		drama.spinTime = 7.6
		drama.creep = 1.8
		drama.flash = "blackout"
		drama.rings = 5
		drama.confetti = 170
		drama.shake = 1.4
		drama.shakeStrength = 28
		drama.charge = 1
		drama.titleScale = 4
		drama.beamSpeed = 120
	end
	if rank == "Singularity" then
		drama.spinTime = 8.4
		drama.creep = 2.2
		drama.rings = 7
		drama.confetti = 220
		drama.titleScale = 4.6
		drama.beamSpeed = 150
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

-- One car card for the spin strip.
local function newCard(info: Names.BoxCard, order: number): Frame
	local color = rankColor(info.rank)
	local card = frame({
		Name = `Card{order}`,
		-- Centre-anchored so the winning card can pulse in place.
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT),
		Position = UDim2.fromOffset((order - 1) * (CARD_WIDTH + CARD_GAP) + CARD_WIDTH / 2, CARD_HEIGHT / 2),
		BackgroundColor3 = Colors.Row,
	})
	UiKit.Corner(card, 10)
	stroke(card, color, 2)
	local glow = Instance.new("UIGradient")
	glow.Rotation = 90
	glow.Color = ColorSequence.new(Colors.Row, color:Lerp(Colors.Row, 0.55))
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
	local icon = UiKit.Text({
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 56),
		Text = "?",
		TextColor3 = color,
		FontFace = UiKit.BoldFont,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTransparency = 0.35,
	})
	icon.Parent = card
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
		Size = if compact then UDim2.fromScale(0.94, 0.88) else UDim2.fromScale(0.62, 0.72),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.04,
		Visible = false,
	})
	UiKit.Corner(panel, 14)
	stroke(panel, Color3.fromRGB(60, 60, 72), 1.5)
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(920, 600)
	sizeLimit.Parent = panel
	panel.Parent = gui
	UiKit.ExclusivePanel(panel)

	local tabRow = frame({
		Position = UDim2.fromOffset(14, 12),
		Size = UDim2.new(1, -230, 0, 34),
		BackgroundTransparency = 1,
	})
	tabRow.Parent = panel
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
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
			Size = UDim2.new(1 / 5, -5, 1, 0),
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
		Position = UDim2.new(1, -64, 0, 16),
		Size = UDim2.new(0.3, 0, 0, 24),
		Text = "",
		TextColor3 = Colors.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	cashLabel.Parent = panel
	local close = UiKit.Button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(40, 32),
		BackgroundColor3 = Colors.Row,
		Text = "X",
	})
	close.Parent = panel

	local boxList = frame({
		Position = UDim2.fromOffset(18, 58),
		Size = UDim2.new(0.48, -24, 1, -110),
		BackgroundTransparency = 1,
	})
	boxList.Parent = panel
	local boxLayout = Instance.new("UIListLayout")
	boxLayout.Padding = UDim.new(0, 12)
	boxLayout.SortOrder = Enum.SortOrder.LayoutOrder
	boxLayout.Parent = boxList

	local oddsPanel = frame({
		Position = UDim2.new(0.48, 6, 0, 58),
		Size = UDim2.new(0.52, -24, 1, -110),
		BackgroundColor3 = Colors.Row,
	})
	UiKit.Corner(oddsPanel, 10)
	oddsPanel.Parent = panel
	local oddsTitle = UiKit.Text({
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -28, 0, 22),
		Text = "ODDS",
		TextColor3 = Colors.Muted,
	})
	oddsTitle.Parent = oddsPanel
	local oddsRows = frame({
		Position = UDim2.fromOffset(14, 40),
		Size = UDim2.new(1, -28, 1, -206),
		BackgroundTransparency = 1,
	})
	oddsRows.Parent = oddsPanel
	local oddsLayout = Instance.new("UIListLayout")
	oddsLayout.Padding = UDim.new(0, 2)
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
		Position = UDim2.new(0, 18, 1, -44),
		Size = UDim2.new(1, -36, 0, 28),
		Text = "",
		TextColor3 = Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	status.Parent = panel

	-- My paints: every paint you own; tap one to put it on the car you're driving.
	local minePanel = Instance.new("ScrollingFrame")
	minePanel.Position = UDim2.fromOffset(18, 58)
	minePanel.Size = UDim2.new(1, -36, 1, -110)
	minePanel.BackgroundColor3 = Colors.Row
	minePanel.BorderSizePixel = 0
	minePanel.ScrollBarThickness = 5
	minePanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	minePanel.CanvasSize = UDim2.new()
	minePanel.Visible = false
	UiKit.Corner(minePanel, 10)
	minePanel.Parent = panel
	local mineGrid = Instance.new("UIGridLayout")
	mineGrid.CellSize = UDim2.fromOffset(if compact then 96 else 118, if compact then 96 else 112)
	mineGrid.CellPadding = UDim2.fromOffset(10, 10)
	mineGrid.SortOrder = Enum.SortOrder.LayoutOrder
	mineGrid.Parent = minePanel
	local minePad = Instance.new("UIPadding")
	minePad.PaddingTop = UDim.new(0, 10)
	minePad.PaddingLeft = UDim.new(0, 10)
	minePad.Parent = minePanel

	-- Spin overlay ----------------------------------------------------------------------
	local overlay = frame({
		Name = "Spin",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.25,
		Visible = false,
		ZIndex = 10,
	})
	overlay.Parent = gui
	local window = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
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
			Position = UDim2.new(0.5, 0, 0.45, tip[2] :: number),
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
		Position = UDim2.fromScale(0.5, 0.72),
		Size = UDim2.fromScale(0.8, 0.04),
		Text = "", -- set per spin: skip prompt for pass owners, an offer for everyone else
		TextColor3 = Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 20,
	})
	skipHint.Parent = overlay
	local skipButton = Instance.new("TextButton")
	skipButton.Name = "Skip"
	skipButton.Size = UDim2.fromScale(1, 1)
	skipButton.BackgroundTransparency = 1
	skipButton.Text = ""
	skipButton.ZIndex = 25
	skipButton.Parent = overlay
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

	-- The crate: a 3D model in the window's spot that opens (lid lifts, camera orbits) before
	-- the roll. Skip is not offered here, so the lid always gets its beat.
	local crateView = Instance.new("ViewportFrame")
	crateView.Name = "Crate"
	crateView.AnchorPoint = Vector2.new(0.5, 0.5)
	crateView.Position = UDim2.fromScale(0.5, 0.45)
	crateView.Size = UDim2.new(1, 0, 0, 190)
	crateView.BackgroundTransparency = 1
	crateView.Visible = false
	crateView.ZIndex = 11
	local crateCamera = Instance.new("Camera")
	crateCamera.FieldOfView = 40
	crateCamera.Parent = crateView
	crateView.CurrentCamera = crateCamera
	crateView.Parent = overlay
	local crateModel: Model? = nil

	-- Shows the crate for boxId: the lid lifts with an ease, the camera swings round to it.
	local function openCrate(boxId: string)
		if crateModel then
			crateModel:Destroy()
		end
		local model, setOpen = CrateModel.Build(boxId)
		model.Parent = crateView
		-- A fresh light per crate. (One shared light used to be destroyed along with the
		-- previous crate, so the second open of a session threw "Parent property of
		-- PointLight is locked" here and left the spin overlay frozen on screen.)
		local crateLight = Instance.new("PointLight")
		crateLight.Brightness = 2
		crateLight.Range = 24
		crateLight.Parent = model.PrimaryPart
		crateModel = model
		window.Visible = false
		for _, arrow in pointers do
			arrow.Visible = false
		end
		crateView.Visible = true
		local lift = Instance.new("NumberValue")
		lift.Value = 0
		local function aim(value: number)
			setOpen(value)
			local angle = value * 0.9
			local eye = Vector3.new(math.sin(angle) * 11, 4.5, math.cos(angle) * 11)
			crateCamera.CFrame = CFrame.lookAt(eye, Vector3.new(0, 2, 0))
		end
		aim(0)
		local changed = lift.Changed:Connect(aim)
		local tween = TweenService:Create(lift, TweenInfo.new(1.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Value = 1,
		})
		tween:Play()
		play("rbxasset://sounds/electronicpingshort.wav", 0.25, 0.7)
		tween.Completed:Wait()
		task.wait(0.35)
		changed:Disconnect()
		lift:Destroy()
		crateView.Visible = false
		window.Visible = true
		for _, arrow in pointers do
			arrow.Visible = true
		end
	end

	-- Reveal ------------------------------------------------------------------------------
	local reveal = frame({
		Name = "Reveal",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.15,
		Visible = false,
		ZIndex = 30,
	})
	reveal.Parent = gui
	local beam = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(1.6, 1.6),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.55,
		ZIndex = 30,
	})
	local beamGradient = Instance.new("UIGradient")
	beamGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.45, 1),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(0.55, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	beamGradient.Parent = beam
	local beamAspect = Instance.new("UIAspectRatioConstraint")
	beamAspect.AspectRatio = 1
	beamAspect.Parent = beam
	beam.Parent = reveal
	-- A soft glow in the rarity colour behind the car: three stacked discs, pulsing.
	local halo = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 30,
	})
	local haloAspect = Instance.new("UIAspectRatioConstraint")
	haloAspect.AspectRatio = 1
	haloAspect.Parent = halo
	local haloDiscs: { Frame } = {}
	for index, scale in { 1, 0.72, 0.46 } do
		local disc = frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(scale, scale),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			ZIndex = 30,
		})
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = disc
		disc.Parent = halo
		haloDiscs[index] = disc
	end
	halo.Parent = reveal
	-- Shockwave rings and the reveal card's pieces live here so a close clears them.
	local ringLayer = frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 33,
	})
	ringLayer.Parent = reveal
	local viewport = Instance.new("ViewportFrame")
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.Position = UDim2.fromScale(0.5, 0.4)
	viewport.Size = UDim2.fromScale(0.7, 0.42)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(150, 150, 160)
	viewport.LightColor = Color3.new(1, 1, 1)
	viewport.ZIndex = 31
	viewport.Parent = reveal
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local revealRank = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.08),
		Size = UDim2.fromScale(0.8, 0.09),
		Text = "",
		FontFace = UiKit.BoldFont,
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
		Size = UDim2.fromScale(if compact then 0.9 else 0.5, 0.16),
		BackgroundColor3 = Colors.Row,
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
		Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromScale(0.8, 0.07),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 32,
	})
	revealName.Parent = reveal
	local revealNote = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.72),
		Size = UDim2.fromScale(0.8, 0.04),
		Text = "",
		TextColor3 = Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 32,
	})
	revealNote.Parent = reveal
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
		local rules: { { rank: string, spins: number } } = if state and state.pityRules then state.pityRules else {}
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

	local function drawOdds()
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
				for order, entry in box.odds do
					local row = frame({
						LayoutOrder = order,
						Size = UDim2.new(1, 0, 0, 24),
						BackgroundTransparency = 1,
					})
					local dot = frame({
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromScale(0, 0.5),
						Size = UDim2.fromOffset(12, 12),
						BackgroundColor3 = rankColor(entry.rank),
					})
					UiKit.Corner(dot, 6)
					dot.Parent = row
					local name = UiKit.Text({
						Position = UDim2.fromOffset(20, 3),
						Size = UDim2.new(0.6, -20, 1, -6),
						Text = rankInfo[entry.rank] and rankInfo[entry.rank].name or entry.rank,
						TextColor3 = rankColor(entry.rank),
					})
					name.Parent = row
					local odds = UiKit.Text({
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, 0, 0, 3),
						Size = UDim2.new(0.4, 0, 1, -6),
						Text = entry.text,
						TextXAlignment = Enum.TextXAlignment.Right,
					})
					odds.Parent = row
					row.Parent = oddsRows
				end
			end
		end
		drawPity()
	end

	local function drawBoxes()
		if not state then
			return
		end
		cashLabel.Text = if state.cash then UiKit.FormatCash(state.cash) else ""
		for order, box in state.boxes do
			local button = boxButtons[box.id]
			if not button then
				local b = UiKit.Button({
					Name = box.id,
					LayoutOrder = order,
					Size = UDim2.new(1, 0, 0, if compact then 66 else 88), -- 4 paint crates fit
					BackgroundColor3 = Colors.Row,
					Text = "",
				})
				local name = UiKit.Text({
					Name = "BoxName",
					Position = UDim2.fromOffset(10, 4),
					Size = UDim2.new(1, -20, 0.45, 0),
					Text = box.name,
					FontFace = UiKit.BoldFont,
				})
				name.Parent = b
				local price = UiKit.Text({
					Name = "Price",
					Position = UDim2.new(0, 10, 0.5, 0),
					Size = UDim2.fromScale(0.5, 0.38),
					Text = UiKit.FormatCash(box.price),
					TextColor3 = Colors.Accent,
				})
				price.Parent = b
				local openButton = UiKit.Button({
					Name = "Open",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -6, 0.65, 0),
					Size = UDim2.fromScale(0.38, 0.5),
					BackgroundColor3 = Colors.Good,
					Text = "OPEN",
				})
				openButton.Parent = b
				b.Activated:Connect(function()
					selected = box.id
					drawBoxes()
					drawOdds()
				end)
				openButton.Activated:Connect(function()
					selected = box.id
					MysteryBox._open(box.id)
				end)
				b.Parent = boxList
				boxButtons[box.id] = b
				button = b
			end
			local isSelected = box.id == selected
			local outline = (button :: TextButton):FindFirstChild("Selected") :: UIStroke?
			if not outline then
				local made = stroke(button :: TextButton, Colors.Accent, 2)
				made.Name = "Selected"
				outline = made
			end
			(outline :: UIStroke).Enabled = isSelected
			local openButton = (button :: TextButton):FindFirstChild("Open") :: TextButton
			openButton.Text = if state.preview then "OPEN (TEST)" elseif state.open then "OPEN" else "SOON"
			openButton.BackgroundColor3 = if state.open or state.preview then Colors.Good else Colors.Row
		end
		if state.preview then
			status.Text = if mode == "Paints" or mode == "NitroCrates"
				then "Studio preview: free spins (what you win is added so you can try it)"
				else "Studio preview: free spins, nothing is granted"
		elseif not state.open then
			status.Text = `{crateWord()} open soon`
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
		Position = UDim2.new(1, -18, 1, -12),
		Size = UDim2.fromOffset(if compact then 110 else 140, 30),
		BackgroundColor3 = Colors.Accent,
		TextColor3 = Color3.new(0, 0, 0),
		Text = "SEE ON CAR",
		Visible = false,
	})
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

	local function drawBoost()
		for _, child in minePanel:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if not state or not state.owned then
			return
		end
		cashLabel.Text = if state.cash then UiKit.FormatCash(state.cash) else ""
		local ownedCount = 0
		for order, boost in Config.BoostColors do
			local owned = state.owned[boost.Id] == true or boost.Price == 0
			if owned then
				ownedCount += 1
			end
			local equipped = state.equipped == boost.Id
			local picked = previewId == boost.Id
			local tile = UiKit.Button({
				Name = boost.Id,
				LayoutOrder = order,
				BackgroundColor3 = if picked then Colors.Row else Colors.Panel,
				Text = "",
			})
			if picked then
				stroke(tile, Colors.Accent, 2)
			end
			-- A flame-shaped swatch: edge colour outside, core colour inside.
			local edgeColor = Color3.fromRGB(boost.Edge[1], boost.Edge[2], boost.Edge[3])
			local outer = frame({
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 6),
				Size = UDim2.fromOffset(46, 46),
				BackgroundColor3 = edgeColor,
				BackgroundTransparency = if owned then 0 else 0.55,
			})
			UiKit.Corner(outer, 23)
			stroke(outer, if equipped then Colors.Accent else rankColor(boost.Rank), if equipped then 4 else 2)
			local inner = frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.55),
				Size = UDim2.fromScale(0.45, 0.45),
				BackgroundColor3 = Color3.fromRGB(boost.Core[1], boost.Core[2], boost.Core[3]),
				BackgroundTransparency = if owned then 0 else 0.55,
			})
			UiKit.Corner(inner, 12)
			inner.Parent = outer
			if boost.Effect == "Rainbow" or boost.Color2 then
				local gradient = Instance.new("UIGradient")
				gradient.Color = if boost.Effect == "Rainbow"
					then ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
						ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
						ColorSequenceKeypoint.new(0.66, Color3.fromRGB(0, 120, 255)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 200)),
					})
					else ColorSequence.new(
						Color3.new(1, 1, 1),
						Color3.fromRGB(boost.Color2[1], boost.Color2[2], boost.Color2[3])
					)
				gradient.Rotation = 45
				gradient.Parent = outer
			end
			if not owned then
				local lock = UiKit.Text({
					Size = UDim2.fromScale(1, 1),
					Text = "LOCKED",
					TextColor3 = Color3.new(1, 1, 1),
					FontFace = UiKit.BoldFont,
					TextXAlignment = Enum.TextXAlignment.Center,
				})
				local lockLimit = Instance.new("UITextSizeConstraint")
				lockLimit.MaxTextSize = 11
				lockLimit.Parent = lock
				lock.Parent = outer
			end
			outer.Parent = tile
			local name = UiKit.Text({
				Position = UDim2.new(0, 4, 1, -58),
				Size = UDim2.new(1, -8, 0, 18),
				Text = boost.Name,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			name.Parent = tile
			local rankText = UiKit.Text({
				Position = UDim2.new(0, 4, 1, -40),
				Size = UDim2.new(1, -8, 0, 14),
				Text = string.upper(rankInfo[boost.Rank] and rankInfo[boost.Rank].name or boost.Rank)
					.. ` · {string.upper(boost.Effect or "Flame")}`,
				TextColor3 = rankColor(boost.Rank),
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			rankText.Parent = tile
			local how = NitroUnlocks.howToGet(boost)
			local priceText = UiKit.Text({
				Position = UDim2.new(0, 4, 1, -22),
				Size = UDim2.new(1, -8, 0, 16),
				Text = if equipped
					then "EQUIPPED"
					elseif owned then "OWNED"
					elseif boost.Price then UiKit.FormatCash(boost.Price)
					else how[1] or "",
				TextColor3 = if equipped then Colors.Accent elseif owned then Colors.Good else Colors.Muted,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			priceText.Parent = tile
			tile.Activated:Connect(function()
				if previewId ~= boost.Id then
					-- First tap: preview it and say how to get it.
					setPreview(boost.Id)
					drawBoost()
					local ways = table.clone(how)
					if boost.Price and boost.Price > 0 and not owned then
						table.insert(ways, 1, `Buy for {UiKit.FormatCash(boost.Price)}`)
					end
					status.Text = if equipped
						then `{boost.Name}: on your car`
						elseif owned then `{boost.Name}: tap again to equip`
						elseif boost.Price and boost.Price > 0 then `{boost.Name}: tap again to buy ({table.concat(
							ways,
							" / "
						)})`
						else `{boost.Name}: ` .. table.concat(ways, " / ")
					return
				end
				if equipped or (not owned and not (boost.Price and boost.Price > 0)) then
					return
				end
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
		if state.preview then
			status.Text =
				`{ownedCount}/{#Config.BoostColors} owned. Studio: the shop is free here. Tap one to preview it.`
		else
			status.Text = `{ownedCount}/{#Config.BoostColors} owned. Tap one to preview it, again to equip or buy.`
		end
	end

	local function refresh()
		task.spawn(function()
			local asked = mode
			local ok, result = pcall(function()
				return boxRemote():InvokeServer(if mode == "Boost" then "BoostGet" else boxAction("Get"))
			end)
			if ok and typeof(result) == "table" and asked == mode then
				state = result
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

	-- Switching tabs: fresh state from the right shop; the box cards are rebuilt.
	local function setMode(newMode: string)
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
		previewButton.Visible = newMode == "Boost"
		status.Size = UDim2.new(1, if newMode == "Boost" then -200 else -36, 0, 28) -- clear of SEE ON CAR
		mineGrid.CellSize = if newMode == "Boost"
			then UDim2.fromOffset(if compact then 100 else 118, if compact then 122 else 124)
			else UDim2.fromOffset(if compact then 96 else 118, if compact then 96 else 112)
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
	local spinCentre = Vector3.zero
	local spinRadius = 20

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
		local box, size = model:GetBoundingBox()
		spinCentre = box.Position
		-- Fit the whole car (bounding sphere) in the view.
		spinRadius = size.Magnitude / 2 / math.sin(math.rad(camera.FieldOfView / 2)) * 0.85
		model.Parent = viewport
		spinModel = model
	end

	local confetti: { { piece: Frame, velocity: Vector2, spin: number } } = {}
	local function burstConfetti(color: Color3, count: number)
		for _ = 1, count do
			local piece = frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.38),
				Size = UDim2.fromOffset(math.random(6, 11), math.random(10, 16)),
				BackgroundColor3 = if math.random() < 0.6 then color else Color3.fromHSV(math.random(), 0.7, 1),
				ZIndex = 34,
			})
			piece.Parent = reveal
			local angle = math.random() * math.pi * 2
			local speed = math.random(350, 900)
			table.insert(confetti, {
				piece = piece,
				velocity = Vector2.new(math.cos(angle) * speed, math.sin(angle) * speed - 500),
				spin = math.random(-400, 400),
			})
		end
	end

	-- Shockwave rings from the middle of the screen, one every 0.14 s.
	local function burstRings(color: Color3, count: number)
		for index = 1, count do
			task.delay((index - 1) * 0.14, function()
				if not reveal.Visible then
					return
				end
				local ring = frame({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.4),
					Size = UDim2.fromScale(0.05, 0.05),
					BackgroundTransparency = 1,
					ZIndex = 33,
				})
				local aspect = Instance.new("UIAspectRatioConstraint")
				aspect.AspectRatio = 1
				aspect.Parent = ring
				local round = Instance.new("UICorner")
				round.CornerRadius = UDim.new(0.5, 0)
				round.Parent = ring
				local edge = stroke(ring, if index % 2 == 0 then Color3.new(1, 1, 1) else color, 6)
				ring.Parent = ringLayer
				local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				TweenService:Create(ring, info, { Size = UDim2.fromScale(1.4, 1.4) }):Play()
				TweenService:Create(edge, info, { Transparency = 1, Thickness = 1 }):Play()
				task.delay(1, function()
					ring:Destroy()
				end)
			end)
		end
	end

	local shakeUntil = 0
	local shakeLength = 1
	local shakeStrength = 0
	local haloStrength = 0 -- 0 (none) .. 1 (Calamity): how bright the glow behind the car pulses
	local beamSpeed = 25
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
				skipHint.Text = "Skip unlocked! Click or press Space to skip"
			end
		end)
	end
	local function skipText(): string
		if ownsSkip then
			return if UserInputService.TouchEnabled then "Tap to skip" else "Click or press Space to skip"
		elseif passId > 0 then
			return "Want to skip spins? Click for the SKIP pass (Robux)"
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
		beam.BackgroundColor3 = color
		beamSpeed = drama.beamSpeed
		haloStrength = math.clamp((tier - 2) / 5, 0, 1)
		for _, disc in haloDiscs do
			disc.BackgroundColor3 = color
		end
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
				showCar(if state and state.vehicleId then state.vehicleId else "ElantisN", Color3.fromRGB(26, 26, 32))
				local variant = boostById[win.carId]
				if spinModel and variant then
					local box, size = spinModel:GetBoundingBox()
					local length = math.max(size.X, size.Z)
					local rear = box * CFrame.new(0, -size.Y * 0.15, length / 2)
					for _, layer in { { variant.Edge, 1.6, 0.35 }, { variant.Core, 0.8, 0 } } do
						local jet = Instance.new("Part")
						jet.Shape = Enum.PartType.Cylinder
						jet.Anchored = true
						jet.Material = Enum.Material.Neon
						jet.Color = Color3.fromRGB(layer[1][1], layer[1][2], layer[1][3])
						jet.Transparency = layer[3]
						jet.Size = Vector3.new(length * 0.45, layer[2], layer[2])
						jet.CFrame = rear * CFrame.new(0, 0, length * 0.22) * CFrame.Angles(0, math.rad(90), 0)
						jet.Parent = spinModel
					end
				end
			elseif win.color then
				-- A paint: show it on the car you drive (or a showroom car if you are not in one).
				local carId = if state and state.vehicleId then state.vehicleId else "ElantisN"
				showCar(carId, Color3.fromRGB(win.color[1], win.color[2], win.color[3]))
			else
				showCar(win.carId, color)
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
			-- Epic: a quick wash of the rank colour.
			flash.BackgroundColor3 = color
			flash.BackgroundTransparency = 0.45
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
		again.Text = if result.preview or not price then "OPEN AGAIN" else `OPEN AGAIN  {UiKit.FormatCash(price)}`
		reveal.Visible = true
		overlay.Visible = false
		revealScale.Scale = drama.titleScale
		TweenService:Create(revealScale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		revealCardScale.Scale = 0.4
		TweenService:Create(revealCardScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
		play(
			"rbxasset://sounds/victory.wav",
			if drama.confetti > 0 then 0.5 else 0.3,
			if win.rank == "Calamity" then 0.7 else 1 + tier * 0.03
		)
		if tier >= rankIndex("Legendary") then
			play("rbxasset://sounds/bass.wav", 0.6, 0.8)
		end
		burstRings(color, drama.rings)
		if drama.confetti > 0 then
			burstConfetti(color, drama.confetti)
		end
	end

	-- Spin lifecycle: the whole show runs in spinThread. abortSpin (error, reset, watchdog,
	-- failsafe X) cancels it and jumps to the reveal of the result the server already gave.
	local spinToken = 0
	local spinThread: thread? = nil
	local pendingOutcome: Names.BoxResult? = nil
	local spinJunk: { any } = {} -- connections / instances the running spin made
	local setOpen: (boolean) -> ()

	local function clearSpinJunk()
		for _, item in spinJunk do
			if typeof(item) == "RBXScriptConnection" then
				item:Disconnect()
			elseif typeof(item) == "Instance" then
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
		crateView.Visible = false
		window.Visible = true
		window.Position = UDim2.fromScale(0.5, 0.45)
		windowGlow.Transparency = 1
		windowGlow.Thickness = 3
		for _, arrow in pointers do
			arrow.Visible = true
		end
		overlay.Visible = false
		overlay.BackgroundTransparency = 0.25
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
		overlay.BackgroundTransparency = 0.25
		windowGlow.Transparency = 1
		windowGlow.Thickness = 3
		overlay.Visible = true
		panel.Visible = false
		openCrate(boxId)
		if spinToken ~= token then
			return
		end
		skipHint.Text = skipText()
		skipHint.Visible = true

		local function markUnder(x: number)
			-- The marker and arrows take the colour of the card they're over.
			local card = reel[math.floor(-x / step) + 1]
			local color = if card then rankColor(card.rank) else Colors.Accent
			marker.BackgroundColor3 = color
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
					play("rbxasset://sounds/electronicpingshort.wav", 0.18, 1.25 + done * 0.45 + math.random() * 0.05)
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
						window.Position = UDim2.fromScale(0.5, 0.45)
						return
					end
					local s = drama.shakeStrength * 0.6 * left
					window.Position = UDim2.new(0.5, (math.random() - 0.5) * s, 0.45, (math.random() - 0.5) * s)
				end)
			)
		end
		task.wait(0.55)
		if drama.charge > 0 then
			-- Charge-up: the world behind the strip goes dark, the card's frame and the strip's
			-- glow throb, a low hum climbs.
			TweenService:Create(overlay, TweenInfo.new(drama.charge, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				BackgroundTransparency = 0.02,
			}):Play()
			local throb = TweenInfo.new(drama.charge / 4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 1, true)
			local edge = winCard and winCard:FindFirstChildOfClass("UIStroke")
			if edge then
				TweenService:Create(edge, throb, { Thickness = 9 }):Play()
			end
			TweenService:Create(windowGlow, throb, { Thickness = 7 }):Play()
			play("rbxasset://sounds/bass.wav", 0.5, 0.6)
			task.wait(drama.charge)
		end
		clearSpinJunk()
		window.Position = UDim2.fromScale(0.5, 0.45)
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
		-- Longest honest run: lid + roll + stall + creep + landing + charge + blackout.
		local expected = CRATE_TIME + drama.spinTime + 0.45 + drama.creep + 0.55 + drama.charge + 1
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
		for _, bit in confetti do
			bit.piece:Destroy()
		end
		table.clear(confetti)
		for _, child in ringLayer:GetChildren() do
			child:Destroy()
		end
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
		task.spawn(MysteryBox._open, selected)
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
			task.spawn(MysteryBox._open, selected)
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

	-- Per-frame: turn the car, sweep the beam, fall the confetti, shake.
	local angle = 0
	RunService.RenderStepped:Connect(function(dt)
		if not reveal.Visible then
			return
		end
		angle += dt * 0.6
		camera.CFrame = CFrame.lookAt(
			spinCentre + Vector3.new(math.sin(angle) * spinRadius, spinRadius * 0.3, math.cos(angle) * spinRadius),
			spinCentre
		)
		beam.Rotation = (beam.Rotation + dt * beamSpeed) % 360
		-- The glow behind the car breathes; brighter and faster for better ranks.
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * (2 + haloStrength * 3))
		for index, disc in haloDiscs do
			disc.BackgroundTransparency = if haloStrength <= 0
				then 1
				else 1 - haloStrength * (0.12 + 0.1 * index) * (0.7 + 0.3 * pulse)
		end
		for i = #confetti, 1, -1 do
			local bit = confetti[i]
			bit.velocity += Vector2.new(0, 1100 * dt)
			bit.piece.Position += UDim2.fromOffset(bit.velocity.X * dt, bit.velocity.Y * dt)
			bit.piece.Rotation += bit.spin * dt
			if bit.piece.AbsolutePosition.Y > reveal.AbsoluteSize.Y + 40 then
				bit.piece:Destroy()
				table.remove(confetti, i)
			end
		end
		if os.clock() < shakeUntil then
			-- The whole reveal shakes, fading out over the rank's shake time.
			local strength = shakeStrength * (shakeUntil - os.clock()) / shakeLength
			local dx, dy = (math.random() - 0.5) * strength, (math.random() - 0.5) * strength
			revealRank.Position = UDim2.new(0.5, dx, 0.08, dy)
			viewport.Position = UDim2.new(0.5, dx * 0.6, 0.4, dy * 0.6)
			revealCard.Position = UDim2.new(0.5, dx * 0.4, 0.625, dy * 0.4)
		else
			revealRank.Position = UDim2.fromScale(0.5, 0.08)
			viewport.Position = UDim2.fromScale(0.5, 0.4)
			revealCard.Position = UDim2.fromScale(0.5, 0.625)
		end
	end)
end

return MysteryBox
