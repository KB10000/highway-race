--!strict
-- Career menu (CAREER menu button or the J key). Full screen, the sibling of the garage, boxes
-- and settings: your level and XP across the top, today's three missions on the left, trophies
-- and lifetime records on the right. The menu button itself keeps a thin XP bar.
-- Data: Abdur_Progress from Server/Progression (sent on join and on every change). The trophy
-- list comes in the order of Config.Progress.Achievements, which says what each one is about.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Contract = require(ReplicatedStorage:WaitForChild("Shared").Contract)
local Names = require(AbdurShared:WaitForChild("Names"))
local ProgressConfig = require(AbdurShared:WaitForChild("Config")).Progress
local SpeedCams = require(AbdurShared:WaitForChild("SpeedCams"))
local PoliceMath = require(AbdurShared:WaitForChild("PoliceMath"))
local ArcadeKit = require(script.Parent.ArcadeKit)
local UiKit = require(script.Parent.UiKit)
local ArcadeLook = require(script.Parent.ArcadeLook)

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.J

local LOOK = {
	Panel = Color3.fromRGB(13, 11, 26),
	Pane = Color3.fromRGB(20, 18, 38),
	Row = Color3.fromRGB(28, 25, 50),
	Line = Color3.fromRGB(46, 42, 77),
	Groove = Color3.fromRGB(5, 4, 12),
	Muted = Color3.fromRGB(181, 175, 210),
	Dim = Color3.fromRGB(112, 104, 168), -- a trophy still to win
	Scroll = Color3.fromRGB(106, 99, 160),
	Accent = Color3.fromRGB(255, 214, 10), -- the career's own colour
	Won = Color3.fromRGB(51, 43, 12),
	Cash = Color3.fromRGB(124, 255, 79),
	Done = Color3.fromRGB(29, 51, 32),
	Cyan = Color3.fromRGB(46, 230, 255),
	Red = Color3.fromRGB(255, 69, 69),
	Orange = Color3.fromRGB(255, 140, 26),
}

-- What each stat is about: its drawing, and how to win a trophy for it ({n} = the goal).
local ABOUT: { [string]: { icon: string, how: string, one: string? } } = {
	Escapes = { icon = "Badge", how = "Escape the police {n} times", one = "Escape the police once" },
	EscapeStars = { icon = "Badge", how = "Escape a {n}-star chase" },
	ReachStars = { icon = "Badge", how = "Reach {n} wanted stars" },
	Takedowns = { icon = "Smash", how = "Take down {n} police cars", one = "Take down a police car" },
	TakedownChain = { icon = "Smash", how = "Take down {n} police cars in a row" },
	NearMiss = { icon = "Gap", how = "Near-miss {n} cars" },
	TopSpeed = { icon = "Gauge", how = "Hit {n} mph" },
	ComboSize = { icon = "Combo", how = "Chain a x{n} combo" },
	DriftPoints = { icon = "Wheel", how = "Score {n} drift points" },
	Smashes = { icon = "Smash", how = "Smash {n} street props" },
	BestAir = { icon = "Air", how = "Stay in the air for {n} seconds" },
	ChaseTime = { icon = "Clock", how = "Stay wanted for {n} in one chase" },
	CarTier = { icon = "Car", how = "Own a tier {n} car" },
}

local RECORDS = {
	{ key = "TopSpeed", label = "Top speed", icon = "Gauge" },
	{ key = "CashBanked", label = "Cash banked", icon = "Cash" },
	{ key = "Escapes", label = "Escapes", icon = "Badge" },
	{ key = "EscapeStars", label = "Best escape", icon = "Badge" },
	{ key = "ReachStars", label = "Most wanted", icon = "Badge" },
	{ key = "ChaseTime", label = "Longest chase", icon = "Clock" },
	{ key = "Takedowns", label = "Police takedowns", icon = "Smash" },
	{ key = "NearMiss", label = "Near misses", icon = "Gap" },
	{ key = "ComboSize", label = "Biggest combo", icon = "Combo" },
	{ key = "DriftPoints", label = "Drift points", icon = "Wheel" },
	{ key = "Smashes", label = "Props smashed", icon = "Smash" },
	{ key = "Jumps", label = "Big jumps", icon = "Air" },
	{ key = "BestAir", label = "Longest air", icon = "Air" },
}

local Career = {}

local function frame(props: { [string]: any }): Frame
	props.BorderSizePixel = 0
	return ArcadeKit.Frame(props)
end

local function words(props: { [string]: any }): TextLabel
	props.TextScaled = false
	props.Text = props.Text or ""
	return ArcadeLook.Raise(UiKit.Text(props), props.FontFace == UiKit.ArcadeFont)
end

local function duration(seconds: number): string
	local hours = math.floor(seconds / 3600)
	local minutes = math.floor(seconds % 3600 / 60)
	return if hours > 0 then `{hours}h {minutes}m` else `{minutes}m`
end

-- Whole numbers with commas; one decimal for things like air time.
local function amount(value: number): string
	return if value % 1 ~= 0 then string.format("%.1f", value) else UiKit.FormatNumber(value)
end

local function amountOf(stat: string, value: number): string
	return if stat == "ChaseTime" then PoliceMath.formatClock(value) else amount(value)
end

local function recordFormat(key: string): (number) -> string
	return function(value: number): string
		local whole = UiKit.FormatNumber(math.floor(value))
		return if key == "CashBanked"
			then UiKit.FormatCash(math.floor(value))
			elseif key == "BestAir" then string.format("%.1f s", value)
			elseif key == "ChaseTime" then PoliceMath.formatClock(value)
			elseif key == "TopSpeed" then `{whole} mph`
			elseif key == "EscapeStars" or key == "ReachStars" then (if value == 1
				then "1 star"
				else `{whole} stars`)
			elseif key == "ComboSize" then `x{whole}`
			else whole
	end
end

-- One of our rendered icons; the returned function tints its metal.
local function drawing(kind: string, parent: Instance, size: number): (Color3) -> ()
	local _, paint = ArcadeLook.Icon(if kind == "Camera" then "Gauge" else kind, parent, size)
	return paint
end

local GROW = TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local function meter(parent: Instance, position: UDim2, size: UDim2): Frame
	local groove =
		frame({ Position = position, Size = size, BackgroundColor3 = LOOK.Groove, ZIndex = 3, Parent = parent })
	local fill = frame({ Name = "Fill", Size = UDim2.fromScale(0, 1), ZIndex = 4, Parent = groove })
	local tall = size.Y.Offset
	if tall >= 6 then -- the hairline on the menu button stays plain
		ArcadeLook.Tube(groove, tall)
		ArcadeLook.Fill(fill, tall)
	end
	return fill
end

local function grow(fill: Frame, fraction: number, animate: boolean)
	local target = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	if animate then
		TweenService:Create(fill, GROW, { Size = target }):Play()
	else
		fill.Size = target
	end
end

-- Hover lifts the tile and lights its edge, a press squashes it.
local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function tappable(tile: Frame, accent: Color3, clicked: () -> ())
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = tile
	local edge = ArcadeKit.Edge(tile, 2, accent, 1)
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.Size = UDim2.fromScale(1, 1)
	tap.BackgroundTransparency = 1
	tap.AutoButtonColor = false
	tap.Text = ""
	tap.ZIndex = 8
	tap.Parent = tile
	tap.MouseEnter:Connect(function()
		UiKit.PlaySound("Hover")
		TweenService:Create(pop, QUICK, { Scale = 1.02 }):Play()
		TweenService:Create(edge, QUICK, { Transparency = 0.1 }):Play()
	end)
	tap.MouseLeave:Connect(function()
		TweenService:Create(pop, QUICK, { Scale = 1 }):Play()
		TweenService:Create(edge, QUICK, { Transparency = 1 }):Play()
	end)
	tap.MouseButton1Down:Connect(function()
		UiKit.PlaySound("Press")
		TweenService:Create(pop, QUICK, { Scale = 0.97 }):Play()
	end)
	tap.Activated:Connect(function()
		TweenService:Create(pop, QUICK, { Scale = 1 }):Play()
		clicked()
	end)
end

function Career.Start()
	local player = Players.LocalPlayer
	-- Studio tests: workspace attribute DevCompact shows the phone layout on a PC.
	local compact = UiKit.IsCompact() or (RunService:IsStudio() and workspace:GetAttribute("DevCompact") == true)

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurCareer"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 45 -- above Nafis's main menu (40), so it opens from there too
	gui:SetAttribute("Owner", Names.Owner)

	-- Menu button: the level and a thin XP bar along its bottom.
	local openButton = UiKit.MenuButton("CareerButton", "CAREER", "J", 2)
	local buttonXp = meter(openButton, UDim2.new(0, 6, 1, -5), UDim2.new(1, -12, 0, 3))
	buttonXp.BackgroundColor3 = Colors.Accent

	-- Laid out in design units; `root` is scaled to fit every screen.
	local panel = frame({
		Name = "Career",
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
	ArcadeLook.Scene(
		panel,
		{ Color3.fromRGB(255, 176, 30), Color3.fromRGB(255, 70, 120), Color3.fromRGB(120, 80, 255) },
		0.6
	)
	local DESIGN = if compact then Vector2.new(900, 430) else Vector2.new(1360, 860)
	local root = frame({ Name = "Root", BackgroundTransparency = 1, Parent = panel })
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root
	local function fitRoot()
		local top = GuiService:GetGuiInset().Y -- clear of Roblox's own top bar
		local size = gui.AbsoluteSize - Vector2.new(0, top)
		if size.X < 10 or size.Y < 10 then
			return
		end
		local scale = math.min(size.X / DESIGN.X, size.Y / DESIGN.Y)
		rootScale.Scale = scale
		root.Position = UDim2.fromOffset(0, top)
		root.Size = UDim2.fromOffset(size.X / scale, size.Y / scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRoot)

	local HEAD = if compact then 52 else 84
	local PAD = if compact then 14 else 28
	local EDGE = if compact then 14 else 48
	local BAND = if compact then 76 else 176 -- the level strip
	local BODY = HEAD + 2 + BAND + (if compact then 8 else 26) -- where missions and trophies start
	local TITLE = if compact then 32 else 52 -- the line of headings above them
	local LEFT = if compact then 318 else 480
	local GAP = if compact then 18 else 44
	local FOOT = if compact then 10 else 32
	local SPACE = if compact then 7 else 14
	local small = if compact then 15 else 20
	local body = if compact then 16 else 23

	-- Header -----------------------------------------------------------------------------------
	ArcadeLook.Pane(frame({ Size = UDim2.new(1, 0, 0, HEAD), Parent = root }))
	frame({
		Position = UDim2.fromOffset(0, HEAD),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = LOOK.Line,
		ZIndex = 2,
		Parent = root,
	})
	ArcadeLook.Heading(root, PAD, HEAD, "CAREER", LOOK.Accent)
	local close = UiKit.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -PAD, 0, HEAD / 2),
		Size = UDim2.fromOffset(if compact then 44 else 54, if compact then 40 else 54),
		BackgroundColor3 = Colors.Bad,
		TextScaled = false,
		TextSize = if compact then 20 else 26,
		Text = "X",
		ZIndex = 3,
	})
	close.Parent = root
	local cashLabel = words({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -PAD - (if compact then 58 else 76), 0, 0),
		Size = UDim2.fromOffset(if compact then 200 else 300, HEAD),
		FontFace = UiKit.BoldFont,
		TextColor3 = LOOK.Cash,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = if compact then 20 else 30,
		ZIndex = 3,
		Parent = root,
	})
	task.spawn(function()
		local stats = player:WaitForChild("leaderstats", 60)
		local cash = stats and stats:WaitForChild("Cash", 60) :: any
		if cash then
			local function show()
				cashLabel.Text = UiKit.FormatCash(cash.Value)
			end
			cash.Changed:Connect(show)
			show()
		end
	end)

	-- Level strip ------------------------------------------------------------------------------
	local band = frame({
		Name = "Level",
		Position = UDim2.fromOffset(0, HEAD + 2),
		Size = UDim2.new(1, 0, 0, BAND),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.42,
		Parent = root,
	})
	local warm = Instance.new("UIGradient") -- a warm glow behind the number
	warm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(54, 44, 9)),
		ColorSequenceKeypoint.new(0.5, LOOK.Pane),
		ColorSequenceKeypoint.new(1, LOOK.Pane),
	})
	warm.Rotation = 10
	warm.Parent = band
	local NUMBER = if compact then 56 else 118
	local levelNumber = ArcadeLook.Word(
		{
			Name = "LevelNumber",
			Position = UDim2.fromOffset(EDGE, if compact then 2 else 8),
			Size = UDim2.fromOffset(if compact then 92 else 190, NUMBER),
			ZIndex = 3,
		},
		if compact then 50 else 104,
		{
			depth = if compact then 5 else 9,
			edge = if compact then 3 else 5,
			side = Color3.fromRGB(150, 78, 0),
			align = Enum.TextXAlignment.Left,
			face = ColorSequence.new(Color3.new(1, 1, 1), LOOK.Accent),
		},
		band
	)
	local levelBlock = levelNumber.Parent :: Frame
	words({
		Position = UDim2.fromOffset(EDGE + 2, if compact then 54 else 124),
		Size = UDim2.fromOffset(120, if compact then 16 else 24),
		FontFace = UiKit.ArcadeFont,
		TextColor3 = LOOK.Muted,
		TextSize = if compact then 13 else 18,
		Text = "LEVEL",
		ZIndex = 3,
		Parent = band,
	})
	local XP_X = if compact then 124 else 256
	local xpLine = words({
		Name = "ToNextLevel",
		Position = UDim2.fromOffset(XP_X, if compact then 6 else 24),
		Size = UDim2.new(0.6, 0, 0, if compact then 22 else 36),
		FontFace = UiKit.ArcadeFont,
		TextSize = if compact then 18 else 28,
		ZIndex = 3,
		Parent = band,
	})
	local xpCount = words({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -EDGE, 0, if compact then 6 else 24),
		Size = UDim2.new(0.3, 0, 0, if compact then 22 else 36),
		TextColor3 = LOOK.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = small,
		ZIndex = 3,
		Parent = band,
	})
	local XP_H = if compact then 20 else 40
	local groove = frame({
		Position = UDim2.fromOffset(XP_X, if compact then 31 else 66),
		Size = UDim2.new(1, -XP_X - EDGE, 0, XP_H),
		BackgroundColor3 = LOOK.Groove,
		ZIndex = 2,
		Parent = band,
	})
	ArcadeLook.Tube(groove, XP_H)
	local xpFill = frame({
		Name = "Fill",
		Size = UDim2.new(0, XP_H, 0, XP_H),
		BackgroundColor3 = LOOK.Accent,
		ZIndex = 3,
		Parent = groove,
	})
	local xpLight = ArcadeLook.Fill(xpFill, XP_H)
	-- A soft light keeps running along the bar while the menu is open.
	local glint = Instance.new("UIGradient")
	glint.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, LOOK.Accent),
		ColorSequenceKeypoint.new(0.4, LOOK.Accent),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 246, 180)),
		ColorSequenceKeypoint.new(0.6, LOOK.Accent),
		ColorSequenceKeypoint.new(1, LOOK.Accent),
	})
	glint.Rotation = 14
	glint.Offset = Vector2.new(-0.7, 0)
	xpLight.ImageColor3 = Color3.new(1, 1, 1) -- the gradient brings the colour
	glint.Parent = xpLight
	ArcadeKit.WhileShown(panel, {
		TweenService:Create(
			glint,
			TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 0.8),
			{ Offset = Vector2.new(0.7, 0) }
		),
	})
	local nextPay = words({ -- what the next level pays, or the warning that nothing is saved
		Position = UDim2.fromOffset(XP_X, if compact then 54 else 118),
		Size = UDim2.new(1, -XP_X - EDGE, 0, if compact then 18 else 28),
		TextColor3 = LOOK.Muted,
		TextSize = small,
		RichText = true,
		ZIndex = 3,
		Parent = band,
	})

	-- Today ------------------------------------------------------------------------------------
	local today = frame({
		Name = "Today",
		Position = UDim2.fromOffset(EDGE, BODY),
		Size = UDim2.new(0, LEFT, 1, -BODY - FOOT),
		BackgroundTransparency = 1,
		Parent = root,
	})
	words({
		Size = UDim2.new(0.5, 0, 0, TITLE - (if compact then 4 else 10)),
		FontFace = UiKit.ArcadeFont,
		TextSize = if compact then 19 else 28,
		Text = "TODAY",
		Parent = today,
	})
	local resetLabel = words({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.6, 0, 0, TITLE - (if compact then 4 else 10)),
		TextColor3 = LOOK.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = small,
		Parent = today,
	})
	local missionHolder = frame({
		Position = UDim2.fromOffset(0, TITLE),
		Size = UDim2.new(1, 0, 1, -TITLE),
		BackgroundTransparency = 1,
		Parent = today,
	})
	type MissionRow = {
		tile: Frame,
		rim: ImageLabel,
		text: TextLabel,
		count: TextLabel,
		pay: TextLabel,
		fill: Frame,
		fraction: number,
	}
	local missionRows: { MissionRow } = {}
	local INSET = if compact then 16 else 28
	for i = 1, 3 do
		local tile = frame({
			Name = `Mission{i}`,
			Position = UDim2.new(0, 0, (i - 1) / 3, (i - 1) * SPACE / 3),
			Size = UDim2.new(1, 0, 1 / 3, -SPACE * 2 / 3),
			BackgroundColor3 = LOOK.Row,
			Visible = false,
			Parent = missionHolder,
		})
		local rim = ArcadeLook.Tile(tile, if compact then 10 else 15)
		-- Text, bar and pay sit around the middle, so they keep their spacing on any height.
		local text = words({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, INSET, 0.5, if compact then -1 else -10),
			Size = UDim2.new(1, -INSET * 2 - (if compact then 74 else 104), 0, if compact then 34 else 52),
			FontFace = UiKit.BoldFont,
			TextSize = body,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			ZIndex = 3,
			Parent = tile,
		})
		local count = words({
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -INSET + 4, 0.5, if compact then -1 else -10),
			Size = UDim2.fromOffset(150, if compact then 20 else 28),
			FontFace = UiKit.BoldFont,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			TextSize = body,
			ZIndex = 3,
			Parent = tile,
		})
		local fill = meter(
			tile,
			UDim2.new(0, INSET, 0.5, if compact then 4 else 0),
			UDim2.new(1, -INSET * 2 + 4, 0, if compact then 9 else 15)
		)
		local pay = words({
			Position = UDim2.new(0, INSET, 0.5, if compact then 15 else 22),
			Size = UDim2.new(1, -INSET * 2, 0, if compact then 18 else 26),
			FontFace = UiKit.BoldFont,
			TextSize = small,
			RichText = true,
			ZIndex = 3,
			Parent = tile,
		})
		table.insert(
			missionRows,
			{ tile = tile, rim = rim, text = text, count = count, pay = pay, fill = fill, fraction = 0 }
		)
	end

	-- Trophies and records ---------------------------------------------------------------------
	local right = frame({
		Name = "Trophies",
		Position = UDim2.fromOffset(EDGE + LEFT + GAP, BODY),
		Size = UDim2.new(1, -EDGE * 2 - LEFT - GAP, 1, -BODY - FOOT + (if compact then 10 else 32)),
		BackgroundTransparency = 1,
		Parent = root,
	})
	local trophyCount = words({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.5, 0, 0, TITLE - (if compact then 4 else 10)),
		FontFace = UiKit.BoldFont,
		TextColor3 = LOOK.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = if compact then 18 else 24,
		Parent = right,
	})
	local function scroller(name: string, tileHeight: number): ScrollingFrame
		local pane = Instance.new("ScrollingFrame")
		pane.Name = name
		-- A little wider than its tiles, so a lifted tile and its lit edge are never cut.
		pane.Position = UDim2.fromOffset(-4, TITLE - 4)
		pane.Size = UDim2.new(1, 4 + (if compact then 8 else 20), 1, -TITLE + 4)
		pane.BackgroundTransparency = 1
		pane.BorderSizePixel = 0
		pane.ScrollBarThickness = if compact then 4 else 6
		pane.ScrollBarImageColor3 = LOOK.Scroll
		pane.ScrollingDirection = Enum.ScrollingDirection.Y
		pane.CanvasSize = UDim2.new()
		local room = Instance.new("UIPadding")
		room.PaddingLeft, room.PaddingTop = UDim.new(0, 4), UDim.new(0, 4)
		room.PaddingRight = UDim.new(0, if compact then 8 else 20)
		room.Parent = pane
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(1 / 3, -math.ceil(SPACE * 2 / 3), 0, tileHeight)
		grid.CellPadding = UDim2.fromOffset(SPACE, SPACE)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = pane
		-- Set by hand: automatic canvases come out wrong under a UIScale.
		grid:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			pane.CanvasSize =
				UDim2.fromOffset(0, grid.AbsoluteContentSize.Y / rootScale.Scale + (if compact then 14 else 36))
		end)
		pane.Parent = right
		return pane
	end
	local TILE = if compact then 74 else 118
	local ICON = if compact then 34 else 56
	local ICON_X = if compact then 9 else 18
	local TEXT_X = ICON_X + ICON + (if compact then 9 else 18)
	local panes = {
		Trophies = scroller("TrophyGrid", TILE),
		Records = scroller("RecordGrid", if compact then 62 else 96),
		Cameras = scroller("CameraGrid", TILE),
	}

	-- One tile with its drawing on the left.
	local function newTile(parent: Instance, icon: string): (Frame, (Color3) -> (), ImageLabel)
		local tile = frame({ BackgroundColor3 = LOOK.Row, Parent = parent })
		local rim = ArcadeLook.Tile(tile, if compact then 10 else 15)
		local holder = frame({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, ICON_X, 0.5, 0),
			Size = UDim2.fromOffset(ICON, ICON),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Parent = tile,
		})
		return tile, drawing(icon, holder, ICON), rim
	end

	type TrophyRow = {
		tile: Frame,
		paint: (Color3) -> (),
		name: TextLabel,
		pay: TextLabel,
		count: TextLabel,
		fill: Frame,
		rim: ImageLabel,
		how: string,
		title: string,
		won: boolean,
		showsHow: boolean,
		fraction: number,
	}
	local trophyRows: { TrophyRow } = {}
	local function faceOf(row: TrophyRow)
		row.name.Text = if row.showsHow then row.how else row.title
		row.name.TextColor3 = if row.showsHow then LOOK.Muted elseif row.won then LOOK.Accent else Colors.Text
	end
	local function newTrophy(i: number): TrophyRow
		local rule = ProgressConfig.Achievements[i]
		local about = rule and ABOUT[rule.Stat]
		local tile, paint, rim = newTile(panes.Trophies, if about then about.icon else "Smash")
		tile.Name = if rule then rule.Id else `Trophy{i}`
		local how = ""
		if rule and about then
			local goal = if rule.Stat == "ChaseTime" then `{rule.Goal // 60} minutes` else amount(rule.Goal)
			how = if rule.Goal == 1 and about.one then about.one else (about.how:gsub("{n}", goal))
		end
		local row: TrophyRow = {
			tile = tile,
			paint = paint,
			name = words({
				Position = UDim2.fromOffset(TEXT_X, if compact then 6 else 13),
				Size = UDim2.new(1, -TEXT_X - (if compact then 5 else 12), 0, if compact then 32 else 48),
				FontFace = UiKit.BoldFont,
				TextSize = if compact then 15 else 21,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Center,
				ZIndex = 3,
				Parent = tile,
			}),
			pay = words({
				Position = UDim2.fromOffset(TEXT_X, if compact then 40 else 65),
				Size = UDim2.new(0.5, 0, 0, if compact then 16 else 22),
				FontFace = UiKit.BoldFont,
				TextColor3 = LOOK.Cash,
				TextSize = if compact then 14 else 20,
				ZIndex = 3,
				Parent = tile,
			}),
			count = words({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, if compact then -7 else -16, 0, if compact then 40 else 65),
				Size = UDim2.new(0.6, 0, 0, if compact then 16 else 22),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextSize = if compact then 13 else 18,
				ZIndex = 3,
				Parent = tile,
			}),
			fill = meter(
				tile,
				UDim2.fromOffset(TEXT_X, if compact then 59 else 92),
				UDim2.new(1, -TEXT_X - (if compact then 7 else 16), 0, if compact then 6 else 10)
			),
			rim = rim,
			how = how,
			title = "",
			won = false,
			showsHow = false,
			fraction = 0,
		}
		row.fill.BackgroundColor3 = Color3.new(1, 1, 1)
		-- A tap turns the tile over: how to win it, and back.
		tappable(tile, LOOK.Accent, function()
			if row.how == "" then
				return
			end
			row.showsHow = not row.showsHow
			UiKit.PlaySound("Confirm", if row.showsHow then 1.1 else 0.9)
			faceOf(row)
			ArcadeKit.Flash(tile)
		end)
		return row
	end

	local recordRows: { [string]: TextLabel } = {}
	local recordValues: { [string]: number } = {}
	for order, entry in RECORDS do
		local tile, paint = newTile(panes.Records, entry.icon)
		tile.Name = entry.key
		tile.LayoutOrder = order
		paint(LOOK.Accent)
		words({
			Position = UDim2.new(0, TEXT_X, 0.5, if compact then -22 else -34),
			Size = UDim2.new(1, -TEXT_X - 6, 0, if compact then 18 else 24),
			TextColor3 = LOOK.Muted,
			TextSize = if compact then 14 else 19,
			Text = entry.label,
			ZIndex = 3,
			Parent = tile,
		})
		recordRows[entry.key] = words({
			Position = UDim2.new(0, TEXT_X, 0.5, if compact then -4 else -8),
			Size = UDim2.new(1, -TEXT_X - 6, 0, if compact then 24 else 38),
			FontFace = UiKit.BoldFont,
			TextSize = if compact then 20 else 30,
			ZIndex = 3,
			Parent = tile,
		})
	end

	-- Speed cameras: the best speed at each, and how far away it is.
	local camCount = trophyCount:Clone()
	camCount.Parent = right
	local camBests: { [string]: number } = {}
	local camRows: { [string]: { value: TextLabel, away: TextLabel, paint: (Color3) -> () } } = {}
	for order, spot in SpeedCams.Spots do
		local tile, paint = newTile(panes.Cameras, "Camera")
		tile.Name = spot.id
		tile.LayoutOrder = order
		local function row(y: number, height: number, size: number): TextLabel
			return words({
				Position = UDim2.new(0, TEXT_X, 0.5, y),
				Size = UDim2.new(1, -TEXT_X - 6, 0, height),
				TextColor3 = LOOK.Muted,
				TextSize = size,
				ZIndex = 3,
				Parent = tile,
			})
		end
		local name = if compact then row(-31, 18, 14) else row(-48, 26, 19)
		name.Text = spot.name
		local value = if compact then row(-13, 24, 20) else row(-21, 38, 30)
		value.FontFace = UiKit.BoldFont
		camRows[spot.id] = { value = value, away = if compact then row(11, 18, 13) else row(19, 26, 18), paint = paint }
	end
	local function fillCameras()
		local car = Contract.GetPlayerCar(player)
		local here = car and car:GetPivot().Position
		local passed = 0
		for _, spot in SpeedCams.Spots do
			local row, best = camRows[spot.id], camBests[spot.id]
			passed += if best then 1 else 0
			row.value.Text = if best then `{best} mph` else "Not clocked"
			row.value.TextColor3 = if best then Colors.Text else LOOK.Dim
			row.paint(if best then LOOK.Accent else LOOK.Dim)
			local miles = here
				and Vector2.new(here.X - spot.x, here.Z + spot.a).Magnitude
					* Contract.Units.METERS_PER_STUD
					/ 1609.34
			row.away.Text = if not miles
				then ""
				elseif miles < 0.1 then "Nearby"
				else string.format("%.1f mi away", miles)
		end
		camCount.Text = `{passed}/{#SpeedCams.Spots}`
	end

	-- Tiles rise in one after another.
	local function dealIn(pane: ScrollingFrame)
		local tiles: { GuiObject } = {}
		for _, child in pane:GetChildren() do
			if child:IsA("Frame") then
				table.insert(tiles, child)
			end
		end
		table.sort(tiles, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		for i, tile in tiles do
			local pop = tile:FindFirstChild("Pop") :: UIScale?
			if not pop then
				local made = Instance.new("UIScale")
				made.Name = "Pop"
				made.Parent = tile
				pop = made
			end
			local scale = pop :: UIScale
			scale.Scale = if i <= 15 then 0.8 else 1
			if i <= 15 then
				TweenService:Create(
					scale,
					TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, i * 0.02),
					{ Scale = 1 }
				):Play()
			end
		end
	end
	local function countRecords()
		for key, label in recordRows do
			UiKit.CountTo(label, 0, recordFormat(key), 0)
			UiKit.CountTo(label, recordValues[key] or 0, recordFormat(key), 0.8)
		end
	end
	local function fillTrophies()
		for _, row in trophyRows do
			row.fill.Size = UDim2.fromScale(0, 1)
			grow(row.fill, row.fraction, true)
		end
	end

	local shown = "Trophies"
	local tabs: { [string]: { box: Frame, label: TextLabel } } = {}
	local function showTab(id: string)
		shown = id
		for name, pane in panes do
			pane.Visible = name == id
		end
		for name, tab in tabs do
			tab.box.BackgroundColor3 = if name == id then Color3.fromRGB(255, 150, 20) else Color3.fromRGB(58, 48, 112)
			tab.label.TextColor3 = if name == id then Colors.Text else LOOK.Muted
		end
		trophyCount.Visible = id == "Trophies"
		camCount.Visible = id == "Cameras"
		dealIn(panes[id])
		if id == "Records" then
			countRecords()
		elseif id == "Cameras" then
			fillCameras()
		else
			fillTrophies()
		end
	end
	local TAB_W, TAB_H = if compact then 104 else 156, if compact then 26 else 40
	for order, id in { "Trophies", "Records", "Cameras" } do
		local hit = Instance.new("TextButton")
		hit.Name = id
		hit.Position = UDim2.fromOffset((order - 1) * (TAB_W + 8), 0)
		hit.Size = UDim2.fromOffset(TAB_W, TAB_H)
		hit.BackgroundTransparency = 1
		hit.AutoButtonColor = false
		hit.Text = ""
		hit.Parent = right
		local box = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = LOOK.Row, Parent = hit })
		ArcadeLook.Face(box, TAB_H)
		local label = words({
			Size = UDim2.fromScale(1, 1),
			FontFace = UiKit.ArcadeFont,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = if compact then 14 else 20,
			Text = id:upper(),
			ZIndex = 5,
			Parent = hit,
		})
		UiKit.Juice(hit)
		hit.Activated:Connect(function()
			if shown ~= id then
				showTab(id)
			end
		end)
		tabs[id] = { box = box, label = label }
	end

	-- State ------------------------------------------------------------------------------------
	local xpFraction = 0
	local lastLevel = 0
	local function fillXp(animate: boolean)
		-- Never shorter than its two slanted ends.
		local target = UDim2.new(xpFraction, math.floor(XP_H * (1 - xpFraction)), 0, XP_H)
		xpFill.Visible = xpFraction > 0
		if animate then
			TweenService:Create(xpFill, GROW, { Size = target }):Play()
		else
			xpFill.Size = target
		end
	end
	local function showReset()
		resetLabel.Text = `New in {duration(86400 - os.time() % 86400)}`
	end

	-- Each open: bars run up from empty and the tiles come in.
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible then
			return
		end
		showReset()
		xpFill.Size = UDim2.fromOffset(XP_H, XP_H)
		fillXp(true)
		ArcadeKit.Slam(levelBlock, 1.35, 0.3)
		for i, row in missionRows do
			ArcadeKit.SlideIn(row.tile, -40 - i * 26, 0.24 + i * 0.05)
			row.fill.Size = UDim2.fromScale(0, 1)
			grow(row.fill, row.fraction, true)
		end
		for _, row in trophyRows do
			if row.showsHow then
				row.showsHow = false
				faceOf(row)
			end
		end
		showTab(shown)
	end)

	local function missionColor(text: string): Color3
		local t = text:lower()
		return if t:find("police")
				or t:find("chase")
				or t:find("wanted")
			then LOOK.Red
			elseif t:find("smash") or t:find("bank") then LOOK.Orange
			else LOOK.Cyan
	end

	local function apply(state: Names.ProgressState)
		local animate = panel.Visible
		openButton.Text = if UiKit.IsCompact() then `CAREER  LV{state.level}` else `LV{state.level} CAREER` -- as long as the others, so one line (J opens it too)
		local maxed = state.levelNeed <= 0
		xpFraction = if maxed then 1 else math.clamp(state.levelXp / state.levelNeed, 0, 1)
		grow(buttonXp, xpFraction, lastLevel == state.level)
		fillXp(animate)
		levelNumber.Text = tostring(state.level)
		if animate and state.level > lastLevel then
			ArcadeKit.Slam(levelBlock, 1.6, 0.35)
		end
		lastLevel = state.level
		xpLine.Text = if maxed
			then "TOP LEVEL REACHED"
			else `{UiKit.FormatNumber(state.levelNeed - state.levelXp)} XP TO LEVEL {state.level + 1}`
		xpCount.Text = if maxed
			then `{UiKit.FormatNumber(state.xp)} XP`
			else `{UiKit.FormatNumber(state.levelXp)} / {UiKit.FormatNumber(state.levelNeed)}`
		if not state.saved then
			nextPay.TextColor3 = Colors.Bad
			nextPay.Text = "Your save is still loading. New progress is kept for this session."
		else
			nextPay.TextColor3 = LOOK.Muted
			nextPay.Text = if maxed
				then ""
				else `Level {state.level + 1} pays <font color="#7CFF4F">{UiKit.FormatCash(
					(state.level + 1) * ProgressConfig.LevelUpCashPerLevel
				)}</font>`
		end

		showReset()
		for i, row in missionRows do
			local mission = state.missions[i]
			row.tile.Visible = mission ~= nil
			if mission then
				local color = if mission.Done then LOOK.Cash else missionColor(mission.Text)
				row.text.Text = mission.Text
				row.rim.ImageColor3 = color
				row.fill.BackgroundColor3 = color
				row.tile.BackgroundColor3 = if mission.Done then LOOK.Done else LOOK.Row
				row.count.Text = if mission.Done
					then "DONE"
					else `{UiKit.FormatNumber(math.floor(mission.Progress))}/{UiKit.FormatNumber(mission.Goal)}`
				row.count.FontFace = if mission.Done then UiKit.ArcadeFont else UiKit.BoldFont
				row.count.TextColor3 = if mission.Done then LOOK.Cash else Colors.Text
				row.pay.Text = `<font color="#7CFF4F">{UiKit.FormatCash(mission.Cash)}</font>   {UiKit.FormatNumber(
					mission.Xp
				)} XP`
				row.fraction = if mission.Done then 1 else mission.Progress / math.max(mission.Goal, 1)
				grow(row.fill, row.fraction, animate)
			end
		end

		-- Won ones first, then the closest to done.
		local wonCount = 0
		local ranked: { TrophyRow } = {}
		for i, trophy in state.achievements do
			local row = trophyRows[i]
			if not row then
				row = newTrophy(i)
				trophyRows[i] = row
			end
			local rule = ProgressConfig.Achievements[i]
			local stat = if rule then rule.Stat else ""
			local goal, progress = trophy.goal or 0, trophy.progress or 0
			local newlyWon = animate and trophy.unlocked and not row.won
			row.won = trophy.unlocked
			row.title = trophy.name
			row.fraction = if goal > 0 then math.clamp(progress / goal, 0, 1) else 0
			row.pay.Text = UiKit.FormatCash(trophy.cash)
			local track = row.fill.Parent :: Frame
			track.Visible = not row.won and goal > 0
			row.count.Visible = track.Visible
			row.count.Text = `{amountOf(stat, progress)}/{amountOf(stat, goal)}`
			grow(row.fill, row.fraction, animate)
			local ground = if row.won then LOOK.Won else LOOK.Row
			row.tile.BackgroundColor3 = ground
			row.rim.ImageColor3 = if row.won then LOOK.Accent else Color3.fromRGB(112, 98, 176)
			row.paint(if row.won then LOOK.Accent else LOOK.Dim)
			faceOf(row)
			if row.won then
				wonCount += 1
			end
			if newlyWon then
				ArcadeKit.Flash(row.tile)
			end
			table.insert(ranked, row)
		end
		local place: { [TrophyRow]: number } = {}
		for i, row in trophyRows do
			place[row] = i
		end
		table.sort(ranked, function(a, b)
			if a.won ~= b.won then
				return a.won
			end
			if not a.won and a.fraction ~= b.fraction then
				return a.fraction > b.fraction
			end
			return place[a] < place[b]
		end)
		for order, row in ranked do
			row.tile.LayoutOrder = order
		end
		trophyCount.Text = `{wonCount}/{#state.achievements}`

		for key, label in recordRows do
			recordValues[key] = state.records[key] or 0
			UiKit.CountTo(label, recordValues[key], recordFormat(key))
		end
	end

	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Progress) :: RemoteEvent
	remote.OnClientEvent:Connect(function(state: any)
		if typeof(state) == "table" then
			apply(state)
		end
	end)

	-- (a thread of its own: the server makes this remote as it starts)
	task.spawn(function()
		local cams = AbdurShared:WaitForChild("Remotes"):WaitForChild(SpeedCams.Remote) :: RemoteEvent
		cams.OnClientEvent:Connect(function(kind: string, what: any, mph: any)
			if kind == "State" then
				camBests = what
			elseif kind == "Hit" then
				camBests[what] = math.max(camBests[what] or 0, mph)
			end
			if shown == "Cameras" and panel.Visible then
				fillCameras()
			end
		end)
		cams:FireServer()
	end)

	local function setOpen(open: boolean)
		panel.Visible = open
	end
	UiKit.PanelTab("Career", 1, "CAREER", "J", panel, setOpen)
	UiKit.OnOpenPanel("Career", function()
		setOpen(true)
	end)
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

	gui.Parent = player:WaitForChild("PlayerGui")
	fitRoot()
	showTab("Trophies")
end

return Career
