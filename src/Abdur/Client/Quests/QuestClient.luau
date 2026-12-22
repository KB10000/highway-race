--!strict
-- Quest Board, the client side (Server/Quests/QuestServer decides everything):
--   * The board: five cards (Cash Runs and the locked Phase 2 ones), streak, refresh timer.
--     Opens from a Quest Board prompt, the QUESTS menu button / K, or the clipboard on phones.
--   * The tracker beside the minimap: objective, arrow, distance, bags at risk, timers.
--   * The scene, local to this player: the seller by the van, the drop-off van, the zone.
--   * The summary card at the end.
-- Icons are drawn from frames. Style: UiKit (docs/ui-arcade-rules.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local HudDock = require(AbdurShared:WaitForChild("HudDock"))
local Names = require(AbdurShared:WaitForChild("Names"))
local QuestConfig = require(AbdurShared:WaitForChild("Quests"):WaitForChild("QuestConfig"))
local Scenarios = require(AbdurShared.Quests:WaitForChild("Scenarios"))
local Client = script.Parent.Parent
local JobBoard = require(Client.JobBoard)
local UiKit = require(Client.UiKit)

local QuestClient = {}

local player = Players.LocalPlayer
local Colors = UiKit.Colors
local STUDS_TO_KM = 0.25 / 1000 -- 4 studs = 1 metre
local IDLE_ANIM = "rbxassetid://507766388" -- Roblox stock R15 idle
local BUSTED_DELAY = 2.7 -- the BUSTED card plays first

type Place = { at: Vector3, dir: Vector3, side: Vector3 }
type View = { [string]: any }

local mission: View? = nil
local board: { [string]: any } = { cards = {}, streak = 0, refreshIn = 0, cooldown = 0 }
local boardAt = 0
local request: RemoteEvent

local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function distance(studs: number): string
	local metres = studs * STUDS_TO_KM * 1000
	return if metres >= 1000 then string.format("%.1f km", metres / 1000) else `{math.floor(metres / 10 + 0.5) * 10} m`
end

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

------------------------------------------------------------------------------------------------
-- Drawn icons (rects and rings on a square, all in scale)

local function shape(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, round: number?): Frame
	local f = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(w, h),
		BackgroundColor3 = color,
		Parent = parent,
	})
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(round, 0)
		c.Parent = f
	end
	return f
end

local ICON_COLOR: { [string]: Color3 } = {
	Moon = Color3.fromRGB(38, 52, 110),
	Siren = Color3.fromRGB(150, 28, 44),
	Signal = Color3.fromRGB(150, 74, 12),
	Race = Color3.fromRGB(52, 52, 70),
	Delivery = Color3.fromRGB(52, 52, 70),
}

local function drawIcon(kind: string, size: number): Frame
	local tile = frame({
		Name = "Icon",
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = ICON_COLOR[kind] or Colors.Row,
	})
	UiKit.Corner(tile, math.floor(size * 0.24))
	local white = Color3.new(1, 1, 1)
	if kind == "Moon" then
		shape(tile, 0.47, 0.5, 0.56, 0.56, Color3.fromRGB(255, 236, 160), 0.5)
		shape(tile, 0.6, 0.42, 0.46, 0.46, tile.BackgroundColor3, 0.5)
		shape(tile, 0.76, 0.3, 0.07, 0.07, white, 0.5)
		shape(tile, 0.82, 0.62, 0.05, 0.05, white, 0.5)
	elseif kind == "Siren" then
		shape(tile, 0.5, 0.52, 0.4, 0.44, Color3.fromRGB(255, 92, 92), 0.45)
		shape(tile, 0.5, 0.64, 0.4, 0.2, Color3.fromRGB(255, 92, 92))
		shape(tile, 0.5, 0.77, 0.58, 0.1, white, 0.3)
		for i = -1, 1 do
			shape(tile, 0.5 + i * 0.27, if i == 0 then 0.17 else 0.25, 0.06, 0.15, white, 0.5).Rotation = i * 42
		end
	elseif kind == "Signal" then
		shape(tile, 0.5, 0.5, 0.16, 0.16, white, 0.5)
		for i = 1, 2 do
			local ring = shape(tile, 0.5, 0.5, 0.12 + i * 0.27, 0.12 + i * 0.27, white, 0.5)
			ring.BackgroundTransparency = 1
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(255, 196, 90)
			stroke.Thickness = math.max(2, size / 18)
			stroke.Transparency = (i - 1) * 0.35
			stroke.Parent = ring
		end
	elseif kind == "Race" then
		shape(tile, 0.24, 0.52, 0.06, 0.68, white, 0.5)
		for cx = 0, 3 do
			for cy = 0, 2 do
				local dark = (cx + cy) % 2 == 1
				shape(tile, 0.34 + cx * 0.13, 0.27 + cy * 0.13, 0.13, 0.13, if dark then Colors.Ink else white)
			end
		end
	elseif kind == "Delivery" then
		shape(tile, 0.5, 0.54, 0.6, 0.5, Color3.fromRGB(196, 146, 88), 0.08)
		shape(tile, 0.5, 0.54, 0.14, 0.5, Color3.fromRGB(236, 212, 150))
		shape(tile, 0.5, 0.33, 0.6, 0.08, Color3.fromRGB(160, 114, 64), 0.2)
	else -- the board itself: a clipboard with ticks
		tile.BackgroundTransparency = 1
		shape(tile, 0.5, 0.54, 0.64, 0.8, Color3.fromRGB(255, 244, 214), 0.12)
		shape(tile, 0.5, 0.16, 0.32, 0.15, Colors.Accent, 0.3)
		for i = 0, 2 do
			shape(tile, 0.32, 0.38 + i * 0.18, 0.1, 0.1, if i == 0 then Colors.Good else Colors.Bad, 0.3)
			shape(tile, 0.58, 0.38 + i * 0.18, 0.32, 0.06, Colors.Ink, 0.5)
		end
	end
	return tile
end

------------------------------------------------------------------------------------------------
-- The scene: seller + van at the pickup, van at the drop-off, a zone disc on the road

local scene: Folder? = nil
local sceneKey = ""
local prompt: ProximityPrompt? = nil
local promptSpot: Attachment? = nil
local promptHome = Vector3.zero
local promptHeld = false

local function seller(place: Place, giver: number, parent: Instance)
	local source = player.PlayerGui:FindFirstChild("NafisPedestrians")
	local people = if source then source:GetChildren() else {}
	if #people == 0 then
		return
	end
	table.sort(people, function(a, b)
		return a.Name < b.Name
	end)
	local model = people[1 + (giver * 7) % #people]:Clone() :: Model
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		model:Destroy()
		return
	end
	local out = QuestConfig.Route.StandLateral - QuestConfig.Route.CurbLateral
	local spot = place.at + place.side * out
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { parent, player.Character :: Instance }
	local hit = workspace:Raycast(spot + Vector3.new(0, 12, 0), Vector3.new(0, -24, 0), params)
	local y = (if hit then hit.Position.Y else spot.Y) + humanoid.HipHeight + root.Size.Y / 2
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		end
	end
	root.Anchored = true
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model.Name = "QuestSeller"
	model:PivotTo(CFrame.lookAt(Vector3.new(spot.X, y, spot.Z), Vector3.new(spot.X, y, spot.Z) - place.side))
	model.Parent = parent
	local plate = Instance.new("BillboardGui")
	plate.Size = UDim2.fromOffset(150, 26)
	plate.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	plate.MaxDistance = 140
	plate.LightInfluence = 0
	UiKit.Text({
		Size = UDim2.fromScale(1, 1),
		Text = QuestConfig.Givers[giver].name,
		FontFace = UiKit.ArcadeFont,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Colors.Accent,
		TextStrokeTransparency = 0.3,
		Parent = plate,
	})
	plate.Parent = root
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local idle = Instance.new("Animation")
	idle.AnimationId = IDLE_ANIM
	local track = (animator :: Animator):LoadAnimation(idle)
	track.Looped = true
	track:Play()
end

-- (The light column over it is Nafis/Client/MapGui's, on the GPS target.)
local function marker(at: Vector3, radius: number, color: Color3, parent: Instance)
	local disc = Instance.new("Part")
	disc.Name = "Zone"
	disc.Shape = Enum.PartType.Cylinder
	disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch, disc.CastShadow = true, false, false, false, false
	disc.Size = Vector3.new(0.15, radius * 2, radius * 2)
	disc.CFrame = CFrame.new(at + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
	disc.Color = color
	disc.Material = Enum.Material.Neon
	disc.Transparency = 0.93
	disc.Parent = parent
end

local function dropScene()
	if scene then
		scene:Destroy()
	end
	scene, prompt, promptSpot, promptHeld, sceneKey = nil, nil, nil, false, ""
end

-- Parked beside the van, the van itself is off screen: the prompt sits over the player's car then.
local function movePrompt(position: Vector3)
	if promptSpot then
		local near = ((position - promptHome) * Vector3.new(1, 0, 1)).Magnitude < QuestConfig.Pickup.Range
		promptSpot.WorldPosition = if near then position + Vector3.new(0, 4, 0) else promptHome
	end
end

local function buildScene(view: View)
	local pickup = view.phase == "Accepted" or view.phase == "Pickup"
	local key = if pickup then "Pickup" elseif view.drop then "Drop" else "None"
	key = `{view.id}/{key}`
	if key == sceneKey then
		return
	end
	dropScene()
	sceneKey = key
	local folder = Instance.new("Folder")
	folder.Name = "QuestScene"
	scene = folder
	if pickup or view.drop then
		local place: Place = if pickup then view.pickup else view.drop
		local van = JobBoard.BuildVan(
			if pickup then "PICKUP" else "DROP-OFF",
			if pickup then Color3.fromRGB(196, 190, 176) else nil
		)
		van.Name = "QuestVan"
		van:PivotTo(CFrame.lookAt(place.at, place.at + place.dir))
		van.Parent = folder
		marker(
			place.at,
			if pickup then QuestConfig.Pickup.Range else QuestConfig.Dropoff.Range,
			if pickup then Colors.Cyan else Colors.Lime,
			folder
		)
		if pickup then
			seller(place, view.giver, folder)
			local base = van.PrimaryPart or van:FindFirstChildWhichIsA("BasePart", true)
			local spot = Instance.new("Attachment")
			spot.Parent = base
			promptHome = place.at + Vector3.new(0, 5, 0)
			spot.WorldPosition = promptHome
			promptSpot = spot
			local p = Instance.new("ProximityPrompt")
			p.ActionText = "Load the bags"
			p.ObjectText = QuestConfig.Givers[view.giver].name
			p.KeyboardKeyCode = Enum.KeyCode.E
			p.GamepadKeyCode = Enum.KeyCode.ButtonX
			p.MaxActivationDistance = QuestConfig.Pickup.Range
			p.RequiresLineOfSight = false
			p.HoldDuration = view.holdSeconds
			p.PromptButtonHoldBegan:Connect(function()
				promptHeld = true
				request:FireServer("Load", view.id, true)
			end)
			p.PromptButtonHoldEnded:Connect(function()
				promptHeld = false
				request:FireServer("Load", view.id, false)
			end)
			p.Parent = spot
			prompt = p
		end
	end
	folder.Parent = workspace
end

------------------------------------------------------------------------------------------------

local function buttonSound(button: GuiButton, cue: string)
	button:SetAttribute("UiSound", cue)
end

function QuestClient.Start()
	local remotes = AbdurShared:WaitForChild("Remotes")
	request = remotes:WaitForChild(Names.Remotes.QuestRequest) :: RemoteEvent
	local update = remotes:WaitForChild(Names.Remotes.QuestUpdate) :: RemoteEvent
	local completed = remotes:WaitForChild(Names.Remotes.QuestComplete) :: RemoteEvent
	local compact = UiKit.IsCompact()
	local playerGui = player:WaitForChild("PlayerGui")

	local function screen(name: string, order: number): ScreenGui
		local gui = Instance.new("ScreenGui")
		gui.Name = name
		gui.ResetOnSpawn = false
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.DisplayOrder = order
		gui:SetAttribute("Owner", "Abdur")
		gui.Parent = playerGui
		return gui
	end

	---------------------------------------------------------------------------- Board panel
	local boardGui = screen("AbdurQuestBoard", 13)
	local panel = frame({
		Name = "QuestBoard",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.96, 0.94),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.03,
		Visible = false,
		Parent = boardGui,
	})
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(1120, 470)
	limit.Parent = panel
	UiKit.Corner(panel, 14)
	local body = frame({
		Name = "Body",
		Position = UDim2.fromOffset(16, if compact then 8 else 14),
		Size = UDim2.new(1, -32, 1, if compact then -16 else -28),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = panel,
	})
	UiKit.Text({
		Name = "Title",
		Size = UDim2.new(0.5, 0, 0, if compact then 26 else 34),
		Text = "QUEST BOARD",
		Parent = body,
	})
	local statusText = UiKit.Text({
		Name = "Status",
		Position = UDim2.fromOffset(0, if compact then 27 else 37),
		Size = UDim2.new(1, -60, 0, if compact then 15 else 18),
		Text = "",
		TextColor3 = Colors.Muted,
		Parent = body,
	})
	local close = UiKit.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = Colors.Bad,
		Text = "X",
		Parent = body,
	})
	local top = if compact then 48 else 66
	local list = Instance.new("ScrollingFrame")
	list.Name = "Cards"
	list.Position = UDim2.fromOffset(0, top)
	list.Size = UDim2.new(1, 0, 1, -top)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollingDirection = Enum.ScrollingDirection.X
	list.AutomaticCanvasSize = Enum.AutomaticSize.X
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 5
	list.Parent = body
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.Padding = UDim.new(0, 10)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Parent = list

	local listPad = Instance.new("UIPadding")
	listPad.PaddingLeft, listPad.PaddingTop = UDim.new(0, 3), UDim.new(0, 3)
	listPad.PaddingBottom, listPad.PaddingRight = UDim.new(0, 10), UDim.new(0, 3)
	listPad.Parent = list

	close.Activated:Connect(function()
		panel.Visible = false
	end)
	UiKit.ExclusivePanel(panel)

	-- Five cards made once and refilled (pooled).
	type CardUi = {
		root: Frame,
		icon: Frame?,
		set: { [string]: TextLabel },
		button: TextButton,
		id: string,
		state: string,
	}
	local cardUis: { CardUi } = {}
	local cardW = if compact then 196 else 208
	for i = 1, QuestConfig.Board.Cards do
		local root = frame({
			Name = `Card{i}`,
			LayoutOrder = i,
			Size = UDim2.new(0, cardW, 1, 0),
			BackgroundColor3 = Colors.Row,
			Parent = list,
		})
		UiKit.Corner(root, 12)
		local stroke = Instance.new("UIStroke")
		stroke.Color = Colors.Ink
		stroke.Thickness = 2
		stroke.Parent = root
		local set: { [string]: TextLabel } = {}
		local icon = if compact then 38 else 56
		-- name, y, height, colour, bold; the first two sit beside the icon
		local rows = if compact
			then { { 6, 20 }, { 27, 14 }, { 50, 14 }, { 66, 14 }, { 82, 14 }, { 98, 14 }, { 114, 16 }, { 131, 22 } }
			else {
				{ 14, 24 },
				{ 40, 18 },
				{ 80, 16 },
				{ 102, 17 },
				{ 121, 17 },
				{ 146, 17 },
				{ 172, 22 },
				{ 200, 30 },
			}
		for k, name in { "title", "scenario", "giver", "from", "to", "meta", "risk", "pay" } do
			local x = if k <= 2 then icon + 18 else 10
			set[name] = UiKit.Text({
				Name = name,
				Position = UDim2.fromOffset(x, rows[k][1]),
				Size = UDim2.new(1, -x - 8, 0, rows[k][2]),
				Text = "",
				Parent = root,
			})
		end
		set.title.FontFace = UiKit.ArcadeFont
		set.scenario.TextColor3 = Colors.Cyan
		set.scenario.FontFace = UiKit.BoldFont
		set.giver.TextColor3 = Colors.Muted
		set.meta.TextColor3 = Colors.Muted
		set.risk.TextColor3 = Colors.Bad
		set.risk.RichText = true
		set.pay.TextColor3 = Colors.Lime
		set.pay.FontFace = UiKit.ArcadeFont
		if not compact then
			set.hint = UiKit.Text({
				Name = "hint",
				Position = UDim2.fromOffset(10, 236),
				Size = UDim2.new(1, -20, 1, -300),
				Text = "",
				TextScaled = false,
				TextSize = 14,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextColor3 = Colors.Muted,
				Parent = root,
			})
		end
		local button = UiKit.Button({
			Name = "Take",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			Size = UDim2.new(1, -16, 0, 44),
			BackgroundColor3 = Colors.Accent,
			Text = "",
			Parent = root,
		})
		local ui: CardUi = { root = root, icon = nil, set = set, button = button, id = "", state = "" }
		cardUis[i] = ui
		button.Activated:Connect(function()
			if ui.state == "Open" then
				request:FireServer("Accept", ui.id)
			elseif ui.state == "Active" then
				request:FireServer("Abandon", ui.id)
			end
		end)
	end

	local STATE: { [string]: { any } } = {
		Open = { "ACCEPT", Colors.Good, "Confirm" },
		Active = { "ABANDON", Colors.Bad, "Back" },
		Done = { "DONE", Colors.Row, "Denied" },
		Failed = { "FAILED", Colors.Row, "Denied" },
		Abandoned = { "DROPPED", Colors.Row, "Denied" },
		Soon = { "COMING SOON", Colors.Row, "Denied" },
	}
	local function fillBoard()
		for i, ui in cardUis do
			local card = board.cards[i]
			ui.root.Visible = card ~= nil
			if not card then
				continue
			end
			ui.id, ui.state = card.id, card.state
			local scenario = Scenarios.Get(card.scenario)
			if ui.icon then
				ui.icon:Destroy()
			end
			local icon = drawIcon(if scenario then scenario.icon else card.kind, if compact then 38 else 56)
			icon.Position = UDim2.fromOffset(10, if compact then 6 else 12)
			icon.Parent = ui.root
			ui.icon = icon
			local set = ui.set
			set.title.Text = card.title
			if scenario then
				set.scenario.Text = scenario.name
				set.giver.Text = `{if card.kind == "Wildcard" then "WILDCARD  ·  " else ""}from {card.giver}`
				set.from.Text = `Pickup: {card.from}`
				set.to.Text = `Drop-off: {card.to}`
				set.meta.Text = `{distance(card.length)}  ·  {clock(card.time)} limit`
				set.risk.Text = string.rep("★", card.risk)
					.. `<font color="#4A4470">{string.rep("★", 5 - card.risk)}</font>`
				set.pay.Text = `{UiKit.FormatCash(card.low)} - {UiKit.FormatCash(card.high)}`
			else
				set.scenario.Text = if card.kind == "Race" then "STREET RACE" else "GETAWAY"
				for _, name in { "giver", "from", "to", "meta", "risk", "pay" } do
					set[name].Text = ""
				end
			end
			if set.hint then
				set.hint.Text = if scenario
					then scenario.hint
					elseif card.kind == "Race" then "Beat a rival through the checkpoints. Opens in a later update."
					else "Timed runs across town. Opens in a later update."
			end
			local look = STATE[card.state] or { `LEVEL {card.level}`, Colors.Row, "Denied" }
			ui.button.Text = look[1]
			ui.button.BackgroundColor3 = look[2]
			buttonSound(ui.button, look[3])
			local on = card.state == "Open" or card.state == "Active"
			ui.button.TextTransparency = if on then 0 else 0.45
			ui.root.BackgroundTransparency = if on then 0 else 0.45
		end
	end
	local function fillStatus()
		local since = os.clock() - boardAt
		local next = "3 in a row pays +10%"
		for _, step in QuestConfig.Pay.Streak do
			if board.streak + 1 >= step.at then
				next = `next one pays +{math.floor(step.bonus * 100 + 0.5)}%`
			end
		end
		local wait = board.cooldown - since
		statusText.Text = `Streak {board.streak}  ·  {next}  ·  `
			.. (if wait > 0 then `next mission in {clock(wait)}` else `new board in {clock(board.refreshIn - since)}`)
	end
	local function openBoard()
		if panel.Visible then
			panel.Visible = false
		else
			request:FireServer("Board")
		end
	end

	---------------------------------------------------------------------------- Ways in
	if compact then
		-- Its own 48 px button: the phone's MENU list is one tap further away.
		local quick = screen("AbdurQuestButton", 4)
		UiKit.HideWhenBusy(quick)
		local open = UiKit.Button({
			Name = "QuestButton",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -108, 0, 4),
			Size = UDim2.fromOffset(48, 46),
			BackgroundColor3 = Colors.Panel,
			BackgroundTransparency = 0.2,
			Text = "",
			Parent = quick,
		})
		local icon = drawIcon("Board", 30)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.45)
		icon.Parent = open
		open.Activated:Connect(openBoard)
	else
		UiKit.MenuButton("QuestButton", "QUESTS", "K", 8).Activated:Connect(openBoard)
	end
	UserInputService.InputBegan:Connect(function(input, typing)
		if not typing and input.KeyCode == Enum.KeyCode.K and player:GetAttribute("InMenu") ~= true then
			openBoard()
		end
	end)

	---------------------------------------------------------------------------- Tracker
	local hud = screen("AbdurQuestHud", 5)
	UiKit.HideWhenBusy(hud)
	local track = frame({
		Name = "Tracker",
		Size = if compact then UDim2.fromOffset(216, 56) else UDim2.fromOffset(300, 78),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.18,
		Visible = false,
		Parent = hud,
	})
	UiKit.Corner(track, 12)
	local edge = Instance.new("UIStroke")
	edge.Color = Colors.Ink
	edge.Thickness = 2
	edge.Parent = track
	local dial = if compact then 40 else 54
	local arrow = frame({
		Name = "Arrow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, dial / 2 + 8, 0.5, 0),
		Size = UDim2.fromOffset(dial, dial),
		BackgroundTransparency = 1,
		Parent = track,
	})
	local blades = {
		shape(arrow, 0.34, 0.5, 0.2, 0.72, Colors.Cyan, 0.5),
		shape(arrow, 0.66, 0.5, 0.2, 0.72, Colors.Cyan, 0.5),
	}
	blades[1].Rotation, blades[2].Rotation = 32, -32
	local textX = dial + 18
	local function line(y: number, h: number): TextLabel
		return UiKit.Text({
			Position = UDim2.new(0, textX, y, 0),
			Size = UDim2.new(1, -textX - 10, h, 0),
			Text = "",
			Parent = track,
		})
	end
	local goal = line(0.08, 0.34)
	goal.FontFace = UiKit.ArcadeFont
	local where = line(0.42, 0.24)
	local cargo = line(0.67, 0.24)
	cargo.TextColor3 = Colors.Accent
	local barBack = frame({
		Name = "Bar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -2),
		Size = UDim2.new(1, -20, 0, 4),
		BackgroundColor3 = Colors.Ink,
		Visible = false,
		Parent = track,
	})
	UiKit.Corner(barBack, 2)
	local bar = frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Colors.Lime, Parent = barBack })
	UiKit.Corner(bar, 2)

	local function place()
		local size = hud.AbsoluteSize
		local dock = HudDock.Layout(size.X, size.Y, compact)
		if compact then
			local under = if size.X < 500
				then dock.chips.y + (dock.chips.h + dock.chipGap) * dock.maxChips
				else dock.map.y + dock.map.h + 26
			track.AnchorPoint = Vector2.zero
			track.Position = UDim2.fromOffset(dock.map.x, under)
		else
			track.AnchorPoint = Vector2.new(0, 1)
			track.Position = UDim2.fromOffset(dock.map.x, dock.map.y - 34)
		end
	end
	place()
	hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

	-- One short line for notes and the dispatch call (small on purpose).
	local toastGui = screen("AbdurQuestToast", 14)
	local toast = UiKit.Text({
		Name = "Note",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.25),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 28),
		TextScaled = false,
		TextSize = if compact then 14 else 17,
		FontFace = UiKit.BoldFont,
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.2,
		Visible = false,
		Parent = toastGui,
	})
	UiKit.Corner(toast, 9)
	local toastPad = Instance.new("UIPadding")
	toastPad.PaddingLeft, toastPad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	toastPad.Parent = toast
	local toastTurn = 0
	local function say(text: string, tone: string?)
		toastTurn += 1
		local turn = toastTurn
		toast.Text = text
		toast.TextColor3 = if tone == "Bad"
			then Colors.Bad
			elseif tone == "Good" then Colors.Lime
			elseif tone == "Radio" then Color3.fromRGB(150, 190, 255)
			else Colors.Text
		toast.Visible = true
		if tone == "Bad" then
			UiKit.PlaySound("Denied")
		elseif tone == "Good" then
			UiKit.PlaySound("Unlock")
		elseif tone == "Radio" then
			-- A short siren sting, once.
			local sting = Instance.new("Sound")
			sting.SoundId = Config.Audio.SirenSoundId
			sting.Volume = 0.3
			local audio = SoundService:FindFirstChild("HighwayAudio")
			local group = audio and audio:FindFirstChild("Effects")
			if group and group:IsA("SoundGroup") then
				sting.SoundGroup = group
			end
			sting.Parent = SoundService
			sting:Play()
			TweenService
				:Create(sting, TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 1.4), {
					Volume = 0,
				})
				:Play()
			task.delay(2.6, function()
				sting:Destroy()
			end)
		end
		task.delay(3.4, function()
			if turn == toastTurn then
				toast.Visible = false
			end
		end)
	end

	local function goalText(v: View): (string, Color3)
		if v.phase == "Accepted" then
			return `MEET {string.upper(QuestConfig.Givers[v.giver].name)}`, Colors.Cyan
		elseif v.phase == "Pickup" then
			return if v.scenario == "Tipped" then "COPS COMING: HOLD OR GO" else "LOADING BAGS...", Colors.Accent
		elseif v.phase == "Chase" then
			return if v.tracker then "JAM IT IN A HIDEOUT" else "LOSE THE COPS",
				if v.tracker then Colors.Pink else Colors.Bad
		elseif v.phase == "Dropoff" then
			return "STOP: HANDING OVER", Colors.Lime
		end
		return if v.watched then "COP WATCHING: WAIT" else "GO TO THE DROP-OFF",
			if v.watched then Colors.Bad else Colors.Lime
	end

	local function drawTracker(v: View)
		local now = workspace:GetServerTimeNow()
		local text, color = goalText(v)
		goal.Text, goal.TextColor3 = text, color
		blades[1].BackgroundColor3, blades[2].BackgroundColor3 = color, color
		local camera = workspace.CurrentCamera
		local root = player.Character and player.Character.PrimaryPart
		arrow.Visible = v.target ~= nil
		if root then
			movePrompt(root.Position)
		end
		if v.target and camera and root then
			local to = v.target - root.Position
			local look = camera.CFrame.LookVector
			arrow.Rotation = math.deg(math.atan2(to.X, -to.Z) - math.atan2(look.X, -look.Z))
			where.Text = `{distance((to * Vector3.new(1, 0, 1)).Magnitude)}  ·  {v.area}`
		else
			where.Text = "Drop-off hidden until you're clean"
		end
		local time = if v.ends then clock(v.ends - now) else ""
		if v.phase == "Accepted" then
			cargo.Text = `Stop beside the van, hold to load`
		else
			local quiet = v.quietEnds and v.quietEnds > now
			cargo.Text = `BAGS: {v.bags} - {UiKit.FormatCash(v.atRisk)}{if quiet then "" else " at risk"}`
				.. (
					if v.late
						then "  ·  LATE"
						elseif quiet then `  ·  cops off {clock(v.quietEnds - now)}`
						elseif v.bonusEnds and v.bonusEnds > now then `  ·  bonus {clock(v.bonusEnds - now)}`
						elseif time ~= "" then `  ·  {time}`
						else ""
				)
		end
		local progress = math.max(v.loading or 0, v.handing or 0, v.jamming or 0)
		barBack.Visible = progress > 0
		bar.Size = UDim2.fromScale(progress, 1)
		bar.BackgroundColor3 = color
	end

	---------------------------------------------------------------------------- Summary
	local endGui = screen("AbdurQuestSummary", 45)
	UiKit.HideInMenu(endGui)
	local ending: Frame? = nil
	local function showSummary(s: { [string]: any })
		if ending then
			ending:Destroy()
		end
		local lines = s.rows or {}
		local h = if compact then 19 else 24
		local height = 100 + #lines * h + (if s.ok then h + 14 else 28) + 34 + 44
		local card = frame({
			Name = "Summary",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(if compact then 310 else 370, height),
			BackgroundColor3 = Colors.Panel,
			BackgroundTransparency = 0.05,
			Parent = endGui,
		})
		ending = card
		UiKit.Corner(card, 14)
		UiKit.Polish(card, 14)
		local fit = Instance.new("UIScale")
		fit.Scale = math.min(1, (endGui.AbsoluteSize.Y - 12) / height)
		fit.Parent = card
		local content = frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = card })
		local function text(y: number, height2: number, value: string, color: Color3?, right: boolean?): TextLabel
			return UiKit.Text({
				Position = UDim2.fromOffset(16, y),
				Size = UDim2.new(1, -32, 0, height2),
				Text = value,
				TextColor3 = color or Colors.Text,
				TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
				Parent = content,
			})
		end
		local title =
			text(12, 30, if s.ok then "DELIVERED" else "MISSION FAILED", if s.ok then Colors.Lime else Colors.Bad)
		title.FontFace = UiKit.ArcadeFont
		text(44, 18, `{s.title}  ·  {QuestConfig.Givers[s.giver].name}`, Colors.Muted)
		local y = 68
		if s.ok then
			for _, r in lines do
				text(y, h - 4, r.label, Colors.Text)
				text(
					y,
					h - 4,
					`{if r.amount < 0 then "-" else "+"}{UiKit.FormatCash(math.abs(r.amount))}`,
					if r.amount < 0 then Colors.Bad else Colors.Lime,
					true
				)
				y += h
			end
			local label = text(y + 4, h + 4, "TOTAL", Colors.Accent)
			label.FontFace = UiKit.ArcadeFont
			local total = text(y + 4, h + 4, "$0", Colors.Accent, true)
			total.FontFace = UiKit.ArcadeFont
			UiKit.CountTo(total, s.total, UiKit.FormatCash)
			y += h + 14
		else
			text(y, 20, s.text, Colors.Text)
			y += 28
		end
		text(
			y,
			15,
			`Time {clock(s.seconds)}  ·  Top {s.topMph} mph  ·  {s.nearMisses} near miss{if s.nearMisses == 1
				then ""
				else "es"}`,
			Colors.Muted
		)
		text(
			y + 17,
			15,
			`Wanted peak {s.wanted}  ·  Streak {s.streak}{if s.xp then `  ·  +{s.xp} XP` else ""}`,
			Colors.Muted
		)
		local ok = UiKit.Button({
			Name = "Ok",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			Size = UDim2.fromOffset(150, 44),
			BackgroundColor3 = if s.ok then Colors.Good else Colors.Row,
			Text = "OK",
			Parent = content,
		})
		local function shut()
			if ending == card then
				ending = nil
			end
			card:Destroy()
		end
		ok.Activated:Connect(shut)
		UiKit.PlaySound(if s.ok then "Unlock" else "Denied")
		task.delay(10, shut)
	end

	---------------------------------------------------------------------------- Server messages
	update.OnClientEvent:Connect(function(kind: any, a: any, b: any)
		if kind == "Board" and typeof(a) == "table" then
			board = a
			boardAt = os.clock()
			fillBoard()
			fillStatus()
			if b == true then
				panel.Visible = true
			end
		elseif kind == "Mission" then
			local fresh = typeof(a) == "table" and (mission == nil or mission.id ~= a.id)
			mission = if typeof(a) == "table" then a else nil
			if not mission then
				dropScene()
				track.Visible = false
				return
			end
			buildScene(mission)
			track.Visible = true
			if prompt and not promptHeld then
				prompt.HoldDuration = mission.holdSeconds
			end
			if fresh then
				panel.Visible = false
			end
		elseif kind == "Note" and typeof(a) == "string" then
			say(a, b)
		end
	end)
	completed.OnClientEvent:Connect(function(s: any)
		if typeof(s) ~= "table" or s.reason == "Abandoned" then
			return
		end
		task.delay(if s.reason == "Busted" then BUSTED_DELAY else 0, showSummary, s)
	end)

	RunService.RenderStepped:Connect(function()
		local v = mission
		if v and hud.Enabled then
			drawTracker(v)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if panel.Visible then
				fillStatus()
			end
		end
	end)
end

return QuestClient
