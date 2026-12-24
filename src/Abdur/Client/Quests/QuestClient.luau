--!strict
-- Quest Board, the client side (Server/Quests/QuestServer decides everything):
--   * The board: five cards (Cash Runs and the locked Phase 2 ones), streak, refresh timer.
--     Opens from a Quest Board prompt, the QUESTS menu button / K, or the clipboard on phones.
--   * The tracker beside the minimap: objective, arrow, distance, bags at risk, timers.
--   * The scene, local to this player: the seller by the van, the signs, the zone. The vans are
--     the server's (Server/Quests/QuestVan).
--   * The summary card at the end.
-- Style: Client/ArcadeKit (2026-12-22): a racer's select screen, a slanted tracker with
-- digital numbers, and a results screen with a rank.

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
local Contract = require(ReplicatedStorage.Shared.Contract)
local ArcadeKit = require(Client:WaitForChild("ArcadeKit"))
local UiKit = require(Client.UiKit)

local QuestClient = {}

local player = Players.LocalPlayer
local Colors = UiKit.Colors
local STUDS_TO_KM = 0.25 / 1000 -- 4 studs = 1 metre
local IDLE_ANIM = "rbxassetid://507766388" -- Roblox stock R15 idle
-- the arrest scene (Client/Aftermath) and the fade-in play first
local BUSTED_DELAY = (require(AbdurShared:WaitForChild("Config")) :: any).Police.BustScene + 1.8

type Place = { at: Vector3, dir: Vector3, side: Vector3, stand: Vector3? }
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

local HOT: { [string]: Color3 } = {
	Moon = ArcadeKit.Violet,
	Siren = ArcadeKit.Red,
	Signal = ArcadeKit.Orange,
	Race = ArcadeKit.Cyan,
	Delivery = ArcadeKit.Lime,
}

local function round(target: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = target
end

local function drawIcon(kind: string, size: number): Frame
	local hot = HOT[kind]
	local tile = frame({
		Name = "Icon",
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = if hot then ArcadeKit.Night:Lerp(hot, 0.2) else Colors.Row,
	})
	round(tile, 0.5)
	if hot then
		ArcadeKit.Edge(tile, math.max(2, size / 26), hot)
	end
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
-- The scene: seller and sign at the pickup, sign at the drop-off, a zone ring on the road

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
	-- By the back doors, facing the cars that come up the street.
	local spot = place.stand or place.at - place.dir * QuestConfig.Route.StandBehind
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { parent, player.Character :: Instance }
	local hit = workspace:Raycast(spot + Vector3.new(0, 6, 0), Vector3.new(0, -24, 0), params)
	local y = (if hit then hit.Position.Y else spot.Y) + humanoid.HipHeight + root.Size.Y / 2
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		end
	end
	root.Anchored = true
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model.Name = "QuestSeller"
	local stand = Vector3.new(spot.X, y, spot.Z)
	model:PivotTo(CFrame.lookAt(stand, stand - place.dir - place.side * 0.8))
	model.Parent = parent
	local plate = Instance.new("BillboardGui")
	plate.Size = UDim2.fromOffset(150, 26)
	plate.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	plate.MaxDistance = 140
	plate.LightInfluence = 0
	plate.AlwaysOnTop = true -- (it was washed out against lit windows and the white van)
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
	-- A clean painted ring (a see-through disc showed its corners).
	local disc = Instance.new("Part")
	disc.Name = "Zone"
	disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch, disc.CastShadow = true, false, false, false, false
	disc.Size = Vector3.new(radius * 2, 0.05, radius * 2)
	disc.CFrame = CFrame.new(at + Vector3.new(0, 0.4, 0))
	disc.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 14
	gui.LightInfluence = 0
	gui.MaxDistance = 700
	for _, ring in { { 0.96, 9, 0.15 }, { 0.86, 3, 0.55 } } do
		local circle = frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(ring[1], ring[1]),
			BackgroundColor3 = color,
			BackgroundTransparency = if ring[1] > 0.9 then 0.93 else 1,
			Parent = gui,
		})
		round(circle, 0.5)
		local line = Instance.new("UIStroke")
		line.Color, line.Thickness, line.Transparency = color, ring[2], ring[3]
		line.Parent = circle
	end
	gui.Parent = disc
	disc.Parent = parent
end

-- `keep`: the seller stays where they are until the player has driven off (they used to blink out
-- beside the car the moment the last bag was in).
local function dropScene(keep: boolean?)
	local old = scene
	scene, prompt, promptSpot, promptHeld, sceneKey = nil, nil, nil, false, ""
	if not old then
		return
	end
	local person = old:FindFirstChild("QuestSeller")
	if not keep or not person or not person:IsA("Model") then
		old:Destroy()
		return
	end
	for _, child in old:GetChildren() do
		if child ~= person then
			child:Destroy()
		end
	end
	task.spawn(function()
		local at = person:GetPivot().Position
		for _ = 1, QuestConfig.Van.LeaveAfter do
			task.wait(1)
			local car = Contract.GetPlayerCar(player)
			local root = (car and car.PrimaryPart) or (player.Character and player.Character.PrimaryPart)
			if not root or (root.Position - at).Magnitude > QuestConfig.Van.LeaveRange then
				break
			end
		end
		old:Destroy()
	end)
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
	dropScene(true)
	sceneKey = key
	local folder = Instance.new("Folder")
	folder.Name = "QuestScene"
	scene = folder
	if pickup or view.drop then
		local place: Place = if pickup then view.pickup else view.drop
		local base = JobBoard.VanSign(place.at, if pickup then "PICKUP" else "DROP-OFF")
		base.Parent = folder
		marker(
			place.at,
			if pickup then QuestConfig.Pickup.Range else QuestConfig.Dropoff.Range,
			if pickup then Colors.Cyan else Colors.Lime,
			folder
		)
		if pickup then
			seller(place, view.giver, folder)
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
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.95, 0.92),
		BackgroundColor3 = ArcadeKit.Night,
		Visible = false,
		Parent = boardGui,
	})
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(1150, 560)
	limit.Parent = panel
	UiKit.Corner(panel, 10)
	local moving: { Tween } = {}
	-- Slow light bars behind everything.
	local back = frame({
		Name = "Back",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	local glide = ArcadeKit.Frame({
		Name = "Glide",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = ArcadeKit.Violet,
		Parent = back,
	})
	UiKit.Corner(glide, 8)
	local beam = Instance.new("UIGradient")
	beam.Rotation = 24
	beam.Offset = Vector2.new(-0.6, 0)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 0.94),
		NumberSequenceKeypoint.new(0.5, 0.72),
		NumberSequenceKeypoint.new(0.6, 0.94),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = glide
	table.insert(
		moving,
		TweenService:Create(beam, TweenInfo.new(5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Offset = Vector2.new(0.6, 0),
		})
	)
	local body = frame({
		Name = "Body",
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -32, 1, if compact then -8 else -12),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = panel,
	})
	local slash = frame({
		Name = "Slash",
		Position = UDim2.fromOffset(0, if compact then 9 else 18),
		Size = UDim2.fromOffset(if compact then 22 else 34, if compact then 30 else 44),
		BackgroundColor3 = ArcadeKit.Yellow,
		Parent = body,
	})
	ArcadeKit.Slant(slash, 18, true, true)
	ArcadeKit.Label({
		Name = "Heading",
		Position = UDim2.fromOffset(if compact then 24 else 38, if compact then 6 else 14),
		Size = UDim2.fromOffset(if compact then 170 else 320, if compact then 24 else 36),
		Text = "QUEST BOARD",
		Parent = body,
	})
	local prompt2 = ArcadeKit.Label({
		Name = "Pick",
		Position = UDim2.fromOffset(if compact then 25 else 40, if compact then 32 else 53),
		Size = UDim2.fromOffset(if compact then 120 else 200, if compact then 8 else 11),
		FontFace = ArcadeKit.Pixel,
		TextScaled = false,
		TextSize = if compact then 12 else 17,
		TextColor3 = ArcadeKit.Pink,
		Text = "SELECT A JOB",
		Parent = body,
	})
	table.insert(
		moving,
		TweenService:Create(
			prompt2,
			TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.In, -1, true),
			{ TextTransparency = 0.75 }
		)
	)
	local headX = if compact then 206 else 384
	ArcadeKit.Label({
		Name = "StreakCaption",
		Position = UDim2.fromOffset(headX, if compact then 9 else 20),
		Size = UDim2.fromOffset(80, if compact then 8 else 10),
		FontFace = ArcadeKit.Pixel,
		TextColor3 = ArcadeKit.Dim,
		TextScaled = false,
		TextSize = if compact then 11 else 14,
		Text = "STREAK",
		Parent = body,
	})
	local streakText = ArcadeKit.Label({
		Name = "Streak",
		Position = UDim2.fromOffset(headX, if compact then 19 else 33),
		Size = UDim2.fromOffset(80, if compact then 22 else 30),
		FontFace = ArcadeKit.Digits,
		TextColor3 = ArcadeKit.Yellow,
		Text = "",
		Parent = body,
	})
	local statusX = headX + (if compact then 66 else 104)
	local statusText = ArcadeKit.Label({
		Name = "Status",
		Position = UDim2.fromOffset(statusX, if compact then 22 else 38),
		Size = UDim2.new(1, -statusX - 60, 0, if compact then 15 else 19),
		FontFace = ArcadeKit.Body,
		TextColor3 = ArcadeKit.Dim,
		Text = "",
		Parent = body,
	})
	local close = UiKit.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, if compact then 3 else 14),
		Size = UDim2.fromOffset(if compact then 44 else 50, if compact then 42 else 48),
		BackgroundColor3 = ArcadeKit.Red,
		Text = "X",
		Parent = body,
	})
	local top = if compact then 48 else 76
	local list = Instance.new("ScrollingFrame")
	list.Name = "Cards"
	list.Position = UDim2.fromOffset(0, top)
	list.Size = UDim2.new(1, 0, 1, -top)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollingDirection = Enum.ScrollingDirection.X
	list.AutomaticCanvasSize = Enum.AutomaticSize.X
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = ArcadeKit.Yellow
	list.Parent = body
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = if compact then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
	row.Padding = UDim.new(0, 12)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Parent = list
	local listPad = Instance.new("UIPadding")
	listPad.PaddingLeft, listPad.PaddingTop = UDim.new(0, 5), UDim.new(0, 6)
	listPad.PaddingBottom, listPad.PaddingRight = UDim.new(0, 12), UDim.new(0, 5)
	listPad.Parent = list

	close.Activated:Connect(function()
		panel.Visible = false
	end)
	UiKit.ExclusivePanel(panel)

	-- Five cards made once and refilled (pooled), each in a fixed slot so sliding or lifting
	-- one never moves the others.
	type CardUi = {
		root: Frame,
		art: Frame,
		edge: UIStroke,
		icon: Frame?,
		wild: Frame,
		lamps: { Frame },
		set: { [string]: TextLabel },
		button: TextButton,
		id: string,
		state: string,
	}
	local cardUis: { CardUi } = {}
	local artH = if compact then 58 else 124
	for i = 1, QuestConfig.Board.Cards do
		local slot = frame({
			Name = `Slot{i}`,
			LayoutOrder = i,
			Size = UDim2.new(0, if compact then 196 else 209, 1, 0),
			BackgroundTransparency = 1,
			Parent = list,
		})
		local root = frame({
			Name = `Card{i}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = ArcadeKit.Slab,
			Parent = slot,
		})
		UiKit.Corner(root, 6)
		local edge = ArcadeKit.Edge(root, 2, ArcadeKit.Line)
		local art = frame({
			Name = "Art",
			Position = UDim2.fromOffset(1, 1),
			Size = UDim2.new(1, -2, 0, artH),
			BackgroundColor3 = ArcadeKit.Cyan,
			Parent = root,
		})
		UiKit.Corner(art, 5)
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Color = ColorSequence.new(Color3.fromRGB(225, 225, 235), Color3.fromRGB(70, 64, 96))
		fade.Parent = art
		table.insert(moving, ArcadeKit.Stripes(art, 0.13, 3.4 + i * 0.3))
		local set: { [string]: TextLabel } = {}
		local function text(name: string, x: number, y: number, h: number, props: { [string]: any }?)
			local all: { [string]: any } = {
				Name = name,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.new(1, -x - 10, 0, h),
				FontFace = ArcadeKit.Body,
				Text = "",
				ZIndex = 4,
				Parent = root,
			}
			for key, value in props or {} do
				all[key] = value
			end
			set[name] = ArcadeKit.Label(all)
		end
		local pixel = { FontFace = ArcadeKit.Pixel, TextScaled = false, TextSize = 14, TextColor3 = ArcadeKit.Dim }
		if compact then
			text("scenario", 60, 18, 22, { FontFace = ArcadeKit.Title })
			text("from", 26, 65, 15)
			text("to", 26, 82, 15)
			text("meta", 10, 100, 14, { TextColor3 = ArcadeKit.Dim })
		else
			text("scenario", 10, artH - 32, 26, { FontFace = ArcadeKit.Title })
			text("title", 12, artH + 9, 19, {})
			text("giver", 12, artH + 29, 15, { TextColor3 = ArcadeKit.Dim })
			text("from", 30, artH + 54, 17)
			text("to", 30, artH + 75, 17)
			text("meta", 12, artH + 98, 15, { TextColor3 = ArcadeKit.Dim })
			text("risk", 12, artH + 125, 9, pixel)
			text("pays", 12, artH + 146, 9, pixel)
			text("hint", 12, artH + 192, 46, {
				TextScaled = false,
				TextSize = 15,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextColor3 = ArcadeKit.Dim,
			})
		end
		text("pay", 10, if compact then 134 else artH + 158, if compact then 24 else 27, {
			FontFace = ArcadeKit.Digits,
			TextColor3 = ArcadeKit.Yellow,
		})
		-- Route: a dot for the pickup, a dot for the drop-off, a line between.
		local fromY, toY = set.from.Position.Y.Offset, set.to.Position.Y.Offset
		local dotX = if compact then 10 else 13
		frame({
			Name = "Dot",
			Position = UDim2.fromOffset(dotX + 4, fromY + 8),
			Size = UDim2.fromOffset(2, toY - fromY),
			BackgroundColor3 = ArcadeKit.Line,
			ZIndex = 3,
			Parent = root,
		})
		for k, y in { fromY, toY } do
			local dot = frame({
				Name = "Dot",
				Position = UDim2.fromOffset(dotX, y + 3),
				Size = UDim2.fromOffset(10, 10),
				BackgroundColor3 = if k == 1 then ArcadeKit.Cyan else ArcadeKit.Lime,
				ZIndex = 4,
				Parent = root,
			})
			round(dot, 0.5)
		end
		-- Risk: five slanted cells.
		local lamps = {}
		for k = 1, 5 do
			local w = if compact then 22 else 24
			local lamp = frame({
				Name = "Lamp",
				Position = UDim2.fromOffset((if compact then 10 else 62) + (k - 1) * w, if compact then 119 else artH + 122),
				Size = UDim2.fromOffset(w, if compact then 9 else 14),
				ZIndex = 4,
				Parent = root,
			})
			ArcadeKit.Slant(lamp, 22, true, true)
			lamps[k] = lamp
		end
		local wild = frame({
			Name = "Wild",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -1, 0, 1),
			Size = UDim2.fromOffset(if compact then 84 else 104, if compact then 16 else 24),
			BackgroundColor3 = ArcadeKit.Yellow,
			Visible = false,
			ZIndex = 6,
			Parent = root,
		})
		ArcadeKit.Slant(wild, 18, true, false)
		ArcadeKit.Label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.53, 0.52),
			Size = UDim2.new(1, -24, 0.62, 0),
			Text = "WILDCARD",
			TextColor3 = Colors.Ink,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = wild,
		})
		local button = UiKit.Button({
			Name = "Take",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, if compact then -7 else -10),
			Size = UDim2.new(1, -20, 0, if compact then 44 else 46),
			BackgroundColor3 = Colors.Accent,
			Text = "",
			ZIndex = 5,
			Parent = root,
		})
		local ui: CardUi = {
			root = root,
			art = art,
			edge = edge,
			icon = nil,
			wild = wild,
			lamps = lamps,
			set = set,
			button = button,
			id = "",
			state = "",
		}
		cardUis[i] = ui
		button.Activated:Connect(function()
			if ui.state == "Open" then
				request:FireServer("Accept", ui.id)
			elseif ui.state == "Active" then
				request:FireServer("Abandon", ui.id)
			end
		end)
		-- Under the mouse a card lifts and lights up.
		local lift = Instance.new("UIScale")
		lift.Parent = root
		local function hover(on: boolean)
			local live = ui.state == "Open" or ui.state == "Active"
			TweenService:Create(lift, TweenInfo.new(0.14, Enum.EasingStyle.Quint), {
				Scale = if on and live then 1.025 else 1,
			}):Play()
			edge.Thickness = if on and live then 3 else 2
			edge.Transparency = if on and live then 0 else 0.35
		end
		root.MouseEnter:Connect(function()
			hover(true)
		end)
		root.MouseLeave:Connect(function()
			hover(false)
		end)
		edge.Transparency = 0.35
	end
	ArcadeKit.WhileShown(panel, moving)
	-- Opening the board deals the cards in from the right, one after the other.
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			for i, ui in cardUis do
				ui.root.Position = UDim2.new(0.5, 90 + i * 40, 0.5, 0)
				TweenService:Create(
					ui.root,
					TweenInfo.new(0.22 + i * 0.05, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
					{ Position = UDim2.fromScale(0.5, 0.5) }
				):Play()
			end
		end
	end)

	local OFF = Color3.fromRGB(44, 40, 74)
	local STATE: { [string]: { any } } = {
		Open = { "ACCEPT", Colors.Good, "Confirm" },
		Active = { "ABANDON", Colors.Bad, "Back" },
		Done = { "DONE", OFF, "Denied" },
		Failed = { "FAILED", OFF, "Denied" },
		Abandoned = { "DROPPED", OFF, "Denied" },
		Soon = { "SOON", OFF, "Denied" },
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
			local kind = if scenario then scenario.icon else card.kind
			local on = card.state == "Open" or card.state == "Active"
			local hot = HOT[kind] or ArcadeKit.Cyan
			local icon = drawIcon(kind, if compact then 42 else 72)
			if compact then
				icon.Position = UDim2.fromOffset(9, 9)
			else
				icon.Position = UDim2.fromOffset(12, 11)
			end
			icon.ZIndex = 4
			icon.Parent = ui.root
			ui.icon = icon
			ui.art.BackgroundColor3 = if on then hot else hot:Lerp(Color3.fromRGB(60, 56, 84), 0.75)
			ui.edge.Color = if on then hot else ArcadeKit.Line
			ui.wild.Visible = card.kind == "Wildcard"
			local set = ui.set
			for k, lamp in ui.lamps do
				lamp.Visible = scenario ~= nil
				lamp.BackgroundColor3 = if k > (card.risk or 0)
					then Color3.fromRGB(52, 47, 88)
					elseif card.risk >= 4 then ArcadeKit.Red
					elseif card.risk >= 3 then ArcadeKit.Orange
					else ArcadeKit.Yellow
			end
			for _, dot in ui.root:GetChildren() do
				if dot.Name == "Dot" then
					(dot :: Frame).Visible = scenario ~= nil
				end
			end
			if set.title then
				set.title.Text = card.title
				set.giver.Text = if scenario then `from {card.giver}` else ""
				set.risk.Text = if scenario then "RISK" else ""
				set.pays.Text = if scenario then "PAYS" else ""
				local hintY = if scenario then artH + 192 else artH + 38
				set.hint.Position = UDim2.fromOffset(12, hintY)
				set.hint.Size = UDim2.new(1, -24, 1, -hintY - 58)
				set.hint.Text = if scenario
					then scenario.hint
					elseif card.kind == "Race" then "Beat a rival through the checkpoints. Coming in an update."
					else "Timed runs across town. Coming in an update."
			end
			if scenario then
				set.scenario.Text = scenario.name
				set.from.Text = card.from
				set.to.Text = card.to
				set.meta.Text = `{distance(card.length)}  ·  {clock(card.time)} limit`
				set.pay.Text = `{UiKit.FormatCash(card.low)} - {UiKit.FormatCash(card.high)}`
			else
				set.scenario.Text = if card.kind == "Race" then "STREET RACE" else "GETAWAY"
				for _, name in { "from", "to", "meta", "pay" } do
					set[name].Text = ""
				end
			end
			local look = STATE[card.state] or { `LEVEL {card.level}`, OFF, "Denied" }
			ui.button.Text = look[1]
			ui.button.BackgroundColor3 = look[2]
			buttonSound(ui.button, look[3])
			ui.button.TextTransparency = if on then 0 else 0.45
			for _, label in set do
				label.TextTransparency = if on then 0 else 0.4
			end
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
		streakText.Text = `x{board.streak}`
		statusText.Text = `{next}  ·  `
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
	-- A slanted slab with a hot block for the arrow: the block, the line under it and the
	-- distance take the colour of the job. What you carry and the clock ride on top.
	local signH = if compact then 46 else 66
	local plateH = if compact then 22 else 30
	local track = frame({
		Name = "Tracker",
		Size = if compact then UDim2.fromOffset(222, 71) else UDim2.fromOffset(350, 100),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = hud,
	})
	local function plate(name: string, x: number, w: number, color: Color3): (Frame, TextLabel)
		local p = frame({
			Name = name,
			Position = UDim2.fromScale(x, 0),
			Size = UDim2.new(w, 0, 0, plateH),
			BackgroundColor3 = ArcadeKit.Night,
			BackgroundTransparency = 0.12,
			Parent = track,
		})
		ArcadeKit.Slant(p, 18, x > 0, true)
		local label = ArcadeKit.Label({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, if x > 0 then 14 else 9, 0.5, 0),
			Size = UDim2.new(1, if x > 0 then -28 else -22, 0.66, 0),
			-- (The digital face draws ":" as a dot, so the clock uses the narrow one.)
			FontFace = if name == "Clock" then ArcadeKit.Narrow else ArcadeKit.Digits,
			Text = "",
			TextColor3 = color,
			Parent = p,
		})
		return p, label
	end
	local _, cargo = plate("Bags", 0, 0.54, ArcadeKit.Yellow)
	local clockPlate, clockText = plate("Clock", 0.53, 0.45, ArcadeKit.White)
	local sign = frame({
		Name = "Sign",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, signH),
		BackgroundColor3 = ArcadeKit.Night,
		BackgroundTransparency = 0.12,
		ZIndex = 3,
		Parent = track,
	})
	ArcadeKit.Slant(sign, 16, false, true)
	local block = frame({
		Name = "Block",
		Size = UDim2.new(0, signH + (if compact then 6 else 8), 1, 0),
		BackgroundColor3 = ArcadeKit.Cyan,
		Parent = sign,
	})
	ArcadeKit.Slant(block, 16, false, true, signH)
	local dial = if compact then 28 else 42
	local arrow = frame({
		Name = "Arrow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, signH / 2 - 2, 0.5, 0),
		Size = UDim2.fromOffset(dial, dial),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = sign,
	})
	for side = -1, 1, 2 do
		shape(arrow, 0.5 + side * 0.19, 0.33, 0.17, 0.58, Colors.Ink).Rotation = -side * 42
	end
	shape(arrow, 0.5, 0.6, 0.17, 0.72, Colors.Ink)
	-- No target to point at (drop-off still hidden): a warning mark instead.
	local alert = ArcadeKit.Label({
		Name = "Alert",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, signH / 2 - 2, 0.5, 0),
		Size = UDim2.fromOffset(dial, dial + 6),
		Text = "!",
		TextColor3 = Colors.Ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 2,
		Parent = sign,
	})
	local textX = signH + (if compact then 10 else 14)
	local goal = ArcadeKit.Label({
		Name = "Goal",
		Position = UDim2.new(0, textX, 0.13, 0),
		Size = UDim2.new(1, -textX - 26, 0.36, 0),
		Text = "",
		Parent = sign,
	})
	local where = ArcadeKit.Label({
		Name = "Where",
		Position = UDim2.new(0, textX, 0.53, 0),
		Size = UDim2.new(1, -textX - 22, 0.27, 0),
		FontFace = ArcadeKit.Body,
		RichText = true,
		TextColor3 = ArcadeKit.Dim,
		Text = "",
		Parent = sign,
	})
	local barBack = frame({
		Name = "Bar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, textX, 1, if compact then -3 else -5),
		Size = UDim2.new(1, -textX - 26, 0, if compact then 4 else 6),
		BackgroundColor3 = ArcadeKit.Line,
		ZIndex = 5,
		Parent = sign,
	})
	local bar = frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = ArcadeKit.Yellow, Parent = barBack })
	local shownGoal, hotHex = "", "ffffff"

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
		Position = UDim2.fromScale(0.5, 0.27),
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
		if v.phase == "Accepted" and v.wanted then
			return "LOSE THE COPS FIRST", ArcadeKit.Red
		elseif v.phase == "Accepted" then
			return `MEET {string.upper(QuestConfig.Givers[v.giver].name)}`, ArcadeKit.Cyan
		elseif v.phase == "Pickup" then
			return if v.scenario == "Tipped" then "COPS COMING: HOLD OR GO" else "LOADING BAGS", ArcadeKit.Orange
		elseif v.phase == "Chase" then
			return if v.tracker then "JAM IT IN A HIDEOUT" else "LOSE THE COPS",
				if v.tracker then ArcadeKit.Pink else ArcadeKit.Red
		elseif v.phase == "Dropoff" then
			return "STOP: HANDING OVER", ArcadeKit.Lime
		end
		return if v.watched then "COP WATCHING: WAIT" else "GO TO THE DROP-OFF",
			if v.watched then ArcadeKit.Red else ArcadeKit.Lime
	end

	local function drawTracker(v: View)
		local now = workspace:GetServerTimeNow()
		local text, color = goalText(v)
		if text ~= shownGoal then
			-- A new order: the slab swaps colour, flashes and drives in, so you notice it at 100 mph.
			shownGoal = text
			goal.Text = text
			block.BackgroundColor3 = color
			hotHex = color:ToHex()
			ArcadeKit.Flash(sign, 16, signH)
			ArcadeKit.SlideIn(sign, -60)
		end
		local camera = workspace.CurrentCamera
		local root = player.Character and player.Character.PrimaryPart
		arrow.Visible = v.target ~= nil
		alert.Visible = v.target == nil
		if root then
			movePrompt(root.Position)
		end
		if v.target and camera and root then
			local to = v.target - root.Position
			local look = camera.CFrame.LookVector
			arrow.Rotation = math.deg(math.atan2(to.X, -to.Z) - math.atan2(look.X, -look.Z))
			where.Text = `<font color="#{hotHex}">{distance((to * Vector3.new(1, 0, 1)).Magnitude)}</font>   {v.area}`
		else
			where.Text = "Drop-off hidden until you're clean"
		end
		cargo.Text = if v.phase == "Accepted"
			then "LOAD AT THE VAN"
			else `{v.bags} BAG{if v.bags == 1 then "" else "S"}  {UiKit.FormatCash(v.atRisk)}`
		local quiet = v.quietEnds and v.quietEnds > now
		local tick, tone = "", ArcadeKit.White
		if v.phase == "Accepted" then
			tick = if v.ends then clock(v.ends - now) else ""
		elseif v.late then
			tick, tone = "LATE: 25%", ArcadeKit.Red
		elseif quiet then
			tick, tone = `COPS OFF {clock(v.quietEnds - now)}`, ArcadeKit.Lime
		elseif v.bonusEnds and v.bonusEnds > now then
			tick, tone = `BONUS {clock(v.bonusEnds - now)}`, ArcadeKit.Cyan
		elseif v.ends then
			tick = clock(v.ends - now)
			if v.ends - now < 30 then
				-- Last half minute: the clock blinks red, faster under ten seconds.
				local beat = if v.ends - now < 10 then 4 else 2
				tone = if math.floor(now * beat) % 2 == 0 then ArcadeKit.Red else ArcadeKit.White
			end
		end
		clockPlate.Visible = tick ~= ""
		clockText.Text = tick
		clockText.TextColor3 = tone
		local progress = math.max(v.loading or 0, v.handing or 0, v.jamming or 0)
		barBack.Visible = progress > 0
		bar.Size = UDim2.fromScale(progress, 1)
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
		local w = if compact then 340 else 440
		local h = if compact then 21 else 27
		local height = 96 + #lines * h + (if s.ok then 66 else 44) + 44 + 62
		local card = frame({
			Name = "Summary",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.46),
			Size = UDim2.fromOffset(w, height),
			BackgroundColor3 = ArcadeKit.Night,
			BackgroundTransparency = 0.06,
			Parent = endGui,
		})
		ending = card
		UiKit.Corner(card, 8)
		UiKit.Polish(card, 8)
		local fit = Instance.new("UIScale")
		fit.Scale = math.min(1, (endGui.AbsoluteSize.Y - 40) / height)
		fit.Parent = card
		local content = frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = card })
		local function text(y: number, height2: number, value: string, color: Color3?, right: boolean?): TextLabel
			return ArcadeKit.Label({
				Position = UDim2.fromOffset(22, y),
				Size = UDim2.new(1, -44, 0, height2),
				FontFace = if right then ArcadeKit.Digits else ArcadeKit.Body,
				Text = value,
				TextColor3 = color or ArcadeKit.White,
				TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
				Parent = content,
			})
		end
		-- Rank: one step each for every bag, the time bonus and never being spotted. Late is a D.
		local steps, late = 0, false
		for _, r in lines do
			local got, of = string.match(r.label, "(%d+) of (%d+)")
			if (got and got == of) or string.find(r.label, "Time", 1, true) or string.find(r.label, "Clean", 1, true) then
				steps += 1
			end
			late = late or r.amount < 0
		end
		local rank = if late then "D" else ({ "C", "B", "A", "S" })[math.min(steps, 3) + 1]
		local rankColor = if rank == "S"
			then ArcadeKit.Yellow
			elseif rank == "A" then ArcadeKit.Lime
			elseif rank == "B" then ArcadeKit.Cyan
			else ArcadeKit.Dim
		local hot = if s.ok then ArcadeKit.Lime else ArcadeKit.Red
		local banner = frame({
			Name = "Banner",
			Position = UDim2.fromOffset(4, 14),
			Size = UDim2.new(1, if s.ok then -112 else -8, 0, 44),
			BackgroundColor3 = hot,
			Parent = content,
		})
		ArcadeKit.Slant(banner, 16, false, true)
		ArcadeKit.Label({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 18, 0.5, 0),
			Size = UDim2.new(1, -44, 0.62, 0),
			Text = if s.ok then "DELIVERED" elseif s.reason == "Busted" then "BUSTED" else "JOB LOST",
			TextColor3 = Colors.Ink,
			Parent = banner,
		})
		local stamp = frame({
			Name = "Rank",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -60, 0, 44),
			Size = UDim2.fromOffset(90, 80),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 8,
			Parent = content,
		})
		ArcadeKit.Label({
			Size = UDim2.new(1, 0, 0, 9),
			FontFace = ArcadeKit.Pixel,
			TextScaled = false,
			TextSize = 14,
			Text = "RANK",
			TextColor3 = ArcadeKit.Dim,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = stamp,
		})
		ArcadeKit.Label({
			Position = UDim2.fromOffset(0, 12),
			Size = UDim2.new(1, 0, 0, 64),
			Text = rank,
			TextColor3 = rankColor,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = stamp,
		})
		text(66, 16, `{s.title}  ·  {QuestConfig.Givers[s.giver].name}`, ArcadeKit.Dim)
		ArcadeKit.SlideIn(banner, -160, 0.3)
		local still = player:GetAttribute(Names.Attributes.ScreenLights) == false
		local y = 96
		-- Lines tick in, the total counts up, then the rank hits.
		local at = 0.15
		local function show(objects: { GuiObject }, cue: string?)
			for _, o in objects do
				o.Visible = false
			end
			task.delay(at, function()
				if card.Parent then
					for _, o in objects do
						o.Visible = true
						ArcadeKit.SlideIn(o, 50, 0.16)
					end
					if cue then
						UiKit.PlaySound(cue)
					end
				end
			end)
		end
		if s.ok then
			for _, r in lines do
				local amount = `{if r.amount < 0 then "-" else "+"}{UiKit.FormatCash(math.abs(r.amount))}`
				show({
					text(y, h - 5, r.label),
					text(y, h - 5, amount, if r.amount < 0 then ArcadeKit.Red else ArcadeKit.Lime, true),
				}, "Select")
				at += 0.13
				y += h
			end
			local strip = frame({
				Name = "Total",
				Position = UDim2.fromOffset(22, y + 6),
				Size = UDim2.new(1, -44, 0, 48),
				BackgroundTransparency = 1,
				Parent = content,
			})
			frame({ Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = ArcadeKit.Line, Parent = strip })
			for k = 1, 2 do
				local label = ArcadeKit.Label({
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromScale(0, 0.56),
					Size = UDim2.new(1, 0, 0, if k == 1 then 24 else 38),
					FontFace = if k == 1 then ArcadeKit.Title else ArcadeKit.Digits,
					Text = if k == 1 then "TOTAL" else "$0",
					TextColor3 = if k == 1 then ArcadeKit.White else ArcadeKit.Yellow,
					TextXAlignment = if k == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
					Parent = strip,
				})
				if k == 2 then
					task.delay(at, function()
						if card.Parent then
							UiKit.CountTo(label, 0, UiKit.FormatCash)
							UiKit.CountTo(label, s.total, UiKit.FormatCash, 0.7)
						end
					end)
				end
			end
			show({ strip })
			at += 0.75
			y += 66
		else
			text(y, 22, s.text)
			y += 44
		end
		local grey = ArcadeKit.Dim
		text(
			y,
			16,
			`Time {clock(s.seconds)}   Top {s.topMph} mph   {s.nearMisses} near miss{if s.nearMisses == 1 then "" else "es"}`,
			grey
		)
		text(
			y + 19,
			16,
			`Wanted peak {s.wanted}   Streak {s.streak}{if s.xp then `   +{s.xp} XP` else ""}`,
			grey
		)
		task.delay(at, function()
			if not card.Parent then
				return
			end
			if s.ok then
				stamp.Visible = true
				ArcadeKit.Slam(stamp, if still then 1.05 else 3, 0.22)
				if not still then
					ArcadeKit.Flash(card)
				end
				UiKit.PlaySound(if rank == "S" then "Win" else "WinSmall")
			end
		end)
		local ok = UiKit.Button({
			Name = "Ok",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -12),
			Size = UDim2.new(1, -44, 0, 46),
			BackgroundColor3 = if s.ok then Colors.Accent else Colors.Row,
			TextColor3 = if s.ok then Colors.Ink else Colors.Text,
			Text = "CONTINUE",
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
				dropScene(true)
				track.Visible = false
				return
			end
			buildScene(mission)
			track.Visible = true
			if prompt then
				prompt.Enabled = not mission.wanted
			end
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
