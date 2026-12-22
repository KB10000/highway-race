--!strict
-- Quest Board, the client side (Server/Quests/QuestServer decides everything):
--   * The board: five cards (Cash Runs and the locked Phase 2 ones), streak, refresh timer.
--     Opens from a Quest Board prompt, the QUESTS menu button / K, or the clipboard on phones.
--   * The tracker beside the minimap: objective, arrow, distance, bags at risk, timers.
--   * The scene, local to this player: the seller by the van, the drop-off van, the zone.
--   * The summary card at the end.
-- Style: Client/SignKit (2026-12-22). The board is flyers stuck to a strip of road, the
-- tracker is a highway sign with plates, the summary is a till receipt with a rubber stamp.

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
local SignKit = require(Client:WaitForChild("SignKit"))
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
	SignKit.Corner(tile, 0.5)
	if ICON_COLOR[kind] then
		SignKit.Outline(tile, math.max(3, size / 18))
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
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.95, 0.92),
		BackgroundColor3 = SignKit.Asphalt,
		Visible = false,
		Parent = boardGui,
	})
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(1150, 580)
	limit.Parent = panel
	UiKit.Corner(panel, 18)
	-- Lane paint behind the flyers.
	for i = 0, 1 do
		frame({
			Position = UDim2.new(0, 6, 0.56, i * 14),
			Size = UDim2.new(1, -12, 0, 7),
			BackgroundColor3 = SignKit.Yellow,
			BackgroundTransparency = 0.25,
			ZIndex = 1,
			Parent = panel,
		})
	end
	local body = frame({
		Name = "Body",
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -32, 1, if compact then -8 else -12),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = panel,
	})
	-- The overhead sign, hung over the top edge.
	local gantry = SignKit.Sign({
		Name = "Gantry",
		Position = UDim2.fromOffset(0, if compact then -4 else -14),
		Size = UDim2.fromOffset(if compact then 176 else 330, if compact then 46 else 82),
		BackgroundColor3 = SignKit.Green,
		Rotation = -1.5,
		Parent = body,
	}, 12)
	SignKit.Label({
		Name = "Heading",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.new(1, -30, 0.62, 0),
		Text = "QUEST BOARD",
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gantry,
	}, if compact then 2 else 3)
	local headX = if compact then 188 else 352
	local streakPlate = SignKit.Sign({
		Name = "Streak",
		Position = UDim2.fromOffset(headX, if compact then 7 else 16),
		Size = UDim2.fromOffset(if compact then 96 else 142, if compact then 30 else 44),
		BackgroundColor3 = SignKit.Orange,
		Rotation = 2,
		Parent = body,
	}, 9)
	local streakText = SignKit.Label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.54),
		Size = UDim2.new(1, -18, 0.56, 0),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = streakPlate,
	}, 2)
	local statusX = headX + (if compact then 106 else 160)
	local statusText = SignKit.Label({
		Name = "Status",
		Position = UDim2.fromOffset(statusX, if compact then 14 else 28),
		Size = UDim2.new(1, -statusX - 60, 0, if compact then 16 else 21),
		FontFace = SignKit.Round,
		Text = "",
		Parent = body,
	})
	local close = UiKit.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, if compact then 3 else 14),
		Size = UDim2.fromOffset(if compact then 44 else 50, if compact then 42 else 48),
		BackgroundColor3 = SignKit.Red,
		Text = "X",
		Parent = body,
	})
	local top = if compact then 48 else 78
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
	list.ScrollBarImageColor3 = SignKit.Yellow
	list.Parent = body
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = if compact then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
	row.Padding = UDim.new(0, 14)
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

	-- Five flyers made once and refilled (pooled). Each sits in a fixed slot, so tilting or
	-- popping one never moves the others.
	type CardUi = {
		root: Frame,
		art: Frame,
		icon: Frame?,
		wild: Frame,
		tag: Frame,
		lamps: { Frame },
		set: { [string]: TextLabel },
		button: TextButton,
		id: string,
		state: string,
	}
	local cardUis: { CardUi } = {}
	local artH = if compact then 62 else 132
	local TILT = { -1.3, 0.9, -0.7, 1.2, -1 }
	for i = 1, QuestConfig.Board.Cards do
		local slot = frame({
			Name = `Slot{i}`,
			LayoutOrder = i,
			Size = UDim2.new(0, if compact then 196 else 207, 1, 0),
			BackgroundTransparency = 1,
			Parent = list,
		})
		local root = frame({
			Name = `Card{i}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = SignKit.Cream,
			-- (A scrolling list can't clip tilted frames, and phones scroll it.)
			Rotation = if compact then 0 else TILT[i],
			Parent = slot,
		})
		UiKit.Corner(root, 12)
		SignKit.Outline(root, 4)
		local art = frame({
			Name = "Art",
			Size = UDim2.new(1, 0, 0, artH),
			BackgroundColor3 = SignKit.Blue,
			Parent = root,
		})
		UiKit.Corner(art, 12)
		SignKit.Bands(art, 0.16, 12)
		frame({
			Name = "Rule",
			Position = UDim2.new(0, 0, 0, artH - 5),
			Size = UDim2.new(1, 0, 0, 5),
			BackgroundColor3 = SignKit.Ink,
			ZIndex = 3,
			Parent = root,
		})
		local set: { [string]: TextLabel } = {}
		local function text(name: string, x: number, y: number, h: number, props: { [string]: any }?, ink: number?)
			local all: { [string]: any } = {
				Name = name,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.new(1, -x - 10, 0, h),
				FontFace = SignKit.Round,
				TextColor3 = SignKit.Ink,
				Text = "",
				ZIndex = 4,
				Parent = root,
			}
			for key, value in props or {} do
				all[key] = value
			end
			set[name] = SignKit.Label(all, ink)
		end
		local white = Color3.new(1, 1, 1)
		if compact then
			text("scenario", 62, 17, 26, { FontFace = SignKit.Fat, TextColor3 = white }, 2)
			text("from", 28, 67, 15)
			text("to", 28, 84, 15)
			text("meta", 10, 102, 14, { TextTransparency = 0.3 })
		else
			text("scenario", 8, 8, 29, {
				FontFace = SignKit.Fat,
				TextColor3 = white,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, -16, 0, 29),
			}, 3)
			text("title", 12, artH + 8, 22, { FontFace = SignKit.Fat })
			text("giver", 12, artH + 32, 16, { TextTransparency = 0.35 })
			text("from", 30, artH + 56, 17)
			text("to", 30, artH + 77, 17)
			text("meta", 12, artH + 100, 16, { TextTransparency = 0.3 })
			text("hint", 12, artH + 200, 46, {
				Size = UDim2.new(1, -24, 1, -(artH + 200) - 64),
				TextScaled = false,
				TextSize = 15,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextTransparency = 0.15,
			})
		end
		-- Route: a dot for the pickup, a dot for the drop-off.
		local fromY, toY = set.from.Position.Y.Offset, set.to.Position.Y.Offset
		for k, y in { fromY, toY } do
			local dot = frame({
				Name = "Dot",
				Position = UDim2.fromOffset(if compact then 10 else 12, y + 2),
				Size = UDim2.fromOffset(11, 11),
				BackgroundColor3 = if k == 1 then SignKit.Blue else SignKit.Green,
				ZIndex = 4,
				Parent = root,
			})
			SignKit.Corner(dot, 0.5)
			SignKit.Outline(dot, 2)
		end
		-- Risk: five siren lamps.
		local lamps = {}
		for k = 1, 5 do
			local lamp = frame({
				Name = "Lamp",
				Position = UDim2.fromOffset(
					(if compact then 10 else 12) + (k - 1) * (if compact then 17 else 24),
					if compact then 121 else artH + 124
				),
				Size = UDim2.fromOffset(if compact then 13 else 18, if compact then 11 else 16),
				ZIndex = 4,
				Parent = root,
			})
			SignKit.Corner(lamp, 0.45)
			SignKit.Outline(lamp, 2)
			lamps[k] = lamp
		end
		-- The price, on a sticker slapped across the flyer.
		local tag = frame({
			Name = "Price",
			Position = UDim2.fromOffset(if compact then 5 else -4, if compact then 138 else artH + 152),
			Size = UDim2.new(1, if compact then -10 else 8, 0, if compact then 30 else 40),
			BackgroundColor3 = SignKit.Yellow,
			Rotation = if compact then 0 else -2.5,
			ZIndex = 5,
			Parent = root,
		})
		UiKit.Corner(tag, 7)
		SignKit.Outline(tag, 3)
		text("pay", 0, 0, 0, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.54),
			Size = UDim2.new(1, -16, 0.66, 0),
			FontFace = SignKit.Fat,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = tag,
		})
		local wild = frame({
			Name = "Wild",
			AnchorPoint = Vector2.new(1, 0),
			Position = if compact then UDim2.new(1, 0, 0, 0) else UDim2.new(1, 10, 0, artH - 34),
			Size = UDim2.fromOffset(if compact then 70 else 102, if compact then 17 else 26),
			BackgroundColor3 = SignKit.Pink,
			Rotation = if compact then 0 else -7,
			Visible = false,
			ZIndex = 6,
			Parent = root,
		})
		UiKit.Corner(wild, 5)
		SignKit.Outline(wild, 3)
		SignKit.Label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.55),
			Size = UDim2.new(1, -10, 0.7, 0),
			Text = "WILDCARD",
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = wild,
		})
		local button = UiKit.Button({
			Name = "Take",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, if compact then -7 else -10),
			Size = UDim2.new(1, -20, 0, if compact then 44 else 50),
			BackgroundColor3 = Colors.Accent,
			Text = "",
			ZIndex = 5,
			Parent = root,
		})
		local ui: CardUi = {
			root = root,
			art = art,
			icon = nil,
			wild = wild,
			tag = tag,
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
	end
	-- Opening the board slaps the flyers on, left to right.
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			for i, ui in cardUis do
				task.delay((i - 1) * 0.045, SignKit.Slam, ui.root, 1.18, 0.26)
			end
		end
	end)

	local ART: { [string]: Color3 } = {
		Moon = SignKit.Violet,
		Siren = SignKit.Red,
		Signal = SignKit.Orange,
		Race = SignKit.Teal,
		Delivery = SignKit.Blue,
	}
	local STATE: { [string]: { any } } = {
		Open = { "ACCEPT", Colors.Good, "Confirm" },
		Active = { "ABANDON", Colors.Bad, "Back" },
		Done = { "DONE", SignKit.Asphalt, "Denied" },
		Failed = { "FAILED", SignKit.Asphalt, "Denied" },
		Abandoned = { "DROPPED", SignKit.Asphalt, "Denied" },
		Soon = { "SOON", SignKit.Asphalt, "Denied" },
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
			local icon = drawIcon(kind, if compact then 44 else 84)
			if compact then
				icon.Position = UDim2.fromOffset(9, 7)
			else
				icon.AnchorPoint = Vector2.new(0.5, 0)
				icon.Position = UDim2.new(0.5, 0, 0, 41)
				icon.Rotation = -6
			end
			icon.ZIndex = 4
			icon.Parent = ui.root
			ui.icon = icon
			ui.art.BackgroundColor3 = ART[kind] or SignKit.Blue
			ui.wild.Visible = card.kind == "Wildcard"
			ui.tag.Visible = scenario ~= nil
			local set = ui.set
			for k, lamp in ui.lamps do
				lamp.Visible = scenario ~= nil
				lamp.BackgroundColor3 = if k <= (card.risk or 0) then SignKit.Red else Color3.fromRGB(214, 200, 170)
			end
			for _, dot in ui.root:GetChildren() do
				if dot.Name == "Dot" then
					(dot :: Frame).Visible = scenario ~= nil
				end
			end
			if set.title then
				set.title.Text = card.title
				set.giver.Text = if scenario then `from {card.giver}` else ""
				local hintY = if scenario then artH + 200 else artH + 40
				set.hint.Position = UDim2.fromOffset(12, hintY)
				set.hint.Size = UDim2.new(1, -24, 1, -hintY - 64)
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
			local look = STATE[card.state] or { `LEVEL {card.level}`, SignKit.Asphalt, "Denied" }
			ui.button.Text = look[1]
			ui.button.BackgroundColor3 = look[2]
			buttonSound(ui.button, look[3])
			local on = card.state == "Open" or card.state == "Active"
			ui.button.TextTransparency = if on then 0 else 0.35
			ui.root.BackgroundColor3 = if on then SignKit.Cream else Color3.fromRGB(196, 188, 178)
			if not on then
				ui.art.BackgroundColor3 = ui.art.BackgroundColor3:Lerp(Color3.fromRGB(110, 106, 120), 0.6)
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
		streakText.Text = `STREAK {board.streak}`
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
	-- A highway sign that changes colour with the job, and two plates on top of it like exit
	-- numbers: what you carry and the clock.
	local signH = if compact then 48 else 82
	local plateH = if compact then 21 else 32
	local track = frame({
		Name = "Tracker",
		Size = if compact then UDim2.fromOffset(222, 72) else UDim2.fromOffset(330, 120),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = hud,
	})
	local function plate(name: string, x: number, w: number, color: Color3): (Frame, TextLabel)
		local p = frame({
			Name = name,
			Position = UDim2.new(x, 6, 0, 3),
			Size = UDim2.new(w, -10, 0, plateH + 8),
			BackgroundColor3 = color,
			Parent = track,
		})
		UiKit.Corner(p, 7)
		SignKit.Outline(p, 3)
		local label = SignKit.Label({
			Position = UDim2.fromOffset(8, if compact then 3 else 6),
			Size = UDim2.new(1, -16, 0, plateH - (if compact then 5 else 10)),
			Text = "",
			TextColor3 = SignKit.Ink,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = p,
		})
		return p, label
	end
	local _, cargo = plate("Bags", 0, 0.55, SignKit.Yellow)
	local clockPlate, clockText = plate("Clock", 0.55, 0.45, SignKit.Cream)
	local sign = SignKit.Sign({
		Name = "Sign",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, signH),
		BackgroundColor3 = SignKit.Green,
		ZIndex = 3,
		Parent = track,
	}, 12)
	local dial = if compact then 34 else 56
	local arrow = frame({
		Name = "Arrow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, dial / 2 + 12, 0.5, 0),
		Size = UDim2.fromOffset(dial, dial),
		BackgroundTransparency = 1,
		Parent = sign,
	})
	local white = Color3.new(1, 1, 1)
	for layer = 1, 2 do
		local grow = if layer == 1 then 0.14 else 0
		local color = if layer == 1 then SignKit.Ink else white
		for side = -1, 1, 2 do
			local blade = shape(arrow, 0.5 + side * 0.17, 0.36, 0.22 + grow, 0.6 + grow, color, 0.4)
			blade.Rotation = -side * 42
			blade.ZIndex = layer
		end
		shape(arrow, 0.5, 0.62, 0.2 + grow, 0.62 + grow, color, 0.4).ZIndex = layer
	end
	local textX = dial + 24
	local goal = SignKit.Label({
		Name = "Goal",
		Position = UDim2.new(0, textX, 0.14, 0),
		Size = UDim2.new(1, -textX - 14, 0.4, 0),
		Text = "",
		Parent = sign,
	}, if compact then 2 else 3)
	local where = SignKit.Label({
		Name = "Where",
		Position = UDim2.new(0, textX, 0.58, 0),
		Size = UDim2.new(1, -textX - 14, 0.26, 0),
		FontFace = SignKit.Round,
		Text = "",
		Parent = sign,
	})
	local barBack = frame({
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if compact then 5 else 7),
		Size = UDim2.new(1, -24, 0, if compact then 10 else 14),
		BackgroundColor3 = SignKit.Ink,
		Visible = false,
		ZIndex = 5,
		Parent = sign,
	})
	UiKit.Corner(barBack, 7)
	SignKit.Outline(barBack, 3)
	local bar = frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = SignKit.Yellow, Parent = barBack })
	UiKit.Corner(bar, 7)
	local shownGoal = ""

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
			return `MEET {string.upper(QuestConfig.Givers[v.giver].name)}`, SignKit.Blue
		elseif v.phase == "Pickup" then
			return if v.scenario == "Tipped" then "COPS COMING: HOLD OR GO" else "LOADING BAGS", SignKit.Orange
		elseif v.phase == "Chase" then
			return if v.tracker then "JAM IT IN A HIDEOUT" else "LOSE THE COPS",
				if v.tracker then SignKit.Pink else SignKit.Red
		elseif v.phase == "Dropoff" then
			return "STOP: HANDING OVER", SignKit.Green
		end
		return if v.watched then "COP WATCHING: WAIT" else "GO TO THE DROP-OFF",
			if v.watched then SignKit.Red else SignKit.Green
	end

	local function drawTracker(v: View)
		local now = workspace:GetServerTimeNow()
		local text, color = goalText(v)
		if text ~= shownGoal then
			-- A new order: the sign swaps colour and jumps once, so you notice it at 100 mph.
			shownGoal = text
			goal.Text = text
			sign.BackgroundColor3 = color
			SignKit.Slam(sign, 1.14, 0.3)
		end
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
		cargo.Text = if v.phase == "Accepted"
			then "LOAD AT THE VAN"
			else `{v.bags} BAG{if v.bags == 1 then "" else "S"}  {UiKit.FormatCash(v.atRisk)}`
		local quiet = v.quietEnds and v.quietEnds > now
		local tick, back = "", SignKit.Cream
		if v.phase == "Accepted" then
			tick = if v.ends then clock(v.ends - now) else ""
		elseif v.late then
			tick, back = "LATE: 25%", SignKit.Red
		elseif quiet then
			tick, back = `COPS OFF {clock(v.quietEnds - now)}`, Color3.fromRGB(120, 232, 130)
		elseif v.bonusEnds and v.bonusEnds > now then
			tick = `BONUS {clock(v.bonusEnds - now)}`
		elseif v.ends then
			tick = clock(v.ends - now)
			if v.ends - now < 30 then
				back = SignKit.Orange
			end
		end
		clockPlate.Visible = tick ~= ""
		clockText.Text = tick
		clockPlate.BackgroundColor3 = back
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
		local w = if compact then 300 else 380
		local h = if compact then 21 else 27
		local height = 108 + #lines * h + (if s.ok then 58 else 40) + 42 + 66
		local card = frame({
			Name = "Summary",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.48),
			Size = UDim2.fromOffset(w, height),
			BackgroundTransparency = 1,
			Parent = endGui,
		})
		ending = card
		local fit = Instance.new("UIScale")
		fit.Scale = math.min(1, (endGui.AbsoluteSize.Y - 40) / height)
		fit.Parent = card
		-- Receipt paper: ink behind, cream in front, a torn bottom edge.
		local teeth = math.floor(w / 19)
		for layer = 1, 2 do
			local ink = layer == 1
			local color = if ink then SignKit.Ink else SignKit.Cream
			local grow = if ink then 5 else 0
			frame({
				Position = UDim2.fromOffset(-grow, -grow),
				Size = UDim2.new(1, grow * 2, 1, grow),
				BackgroundColor3 = color,
				ZIndex = layer,
				Parent = card,
			})
			for i = 0, teeth - 1 do
				frame({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new((i + 0.5) / teeth, 0, 1, if ink then 4 else -1),
					Size = UDim2.fromOffset(w / teeth * 0.71 + grow, w / teeth * 0.71 + grow),
					Rotation = 45,
					BackgroundColor3 = color,
					ZIndex = layer,
					Parent = card,
				})
			end
		end
		local content = frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = card })
		local function text(y: number, height2: number, value: string, color: Color3?, right: boolean?): TextLabel
			return SignKit.Label({
				Position = UDim2.fromOffset(20, y),
				Size = UDim2.new(1, -40, 0, height2),
				FontFace = SignKit.Round,
				Text = value,
				TextColor3 = color or SignKit.Ink,
				TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
				Parent = content,
			})
		end
		local stampColor = if s.ok then SignKit.Green else SignKit.Red
		local stamp = frame({
			Name = "Stamp",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 42),
			Size = UDim2.new(1, -56, 0, 56),
			BackgroundTransparency = 1,
			Rotation = -4,
			Visible = false,
			ZIndex = 8,
			Parent = content,
		})
		UiKit.Corner(stamp, 8)
		SignKit.Outline(stamp, 5, stampColor)
		SignKit.Label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.55),
			Size = UDim2.new(1, -20, 0.76, 0),
			Text = if s.ok then "DELIVERED" elseif s.reason == "Busted" then "BUSTED" else "JOB LOST",
			TextColor3 = stampColor,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = stamp,
		})
		local under =
			text(80, 18, `{s.title}  ·  {QuestConfig.Givers[s.giver].name}`, SignKit.Ink:Lerp(SignKit.Cream, 0.4))
		under.TextXAlignment = Enum.TextXAlignment.Center
		local still = player:GetAttribute(Names.Attributes.ScreenLights) == false
		local y = 108
		-- Printed line by line, then the total, then the stamp comes down.
		local at = 0.15
		local function show(objects: { GuiObject }, cue: string?)
			for _, o in objects do
				o.Visible = false
			end
			task.delay(at, function()
				if card.Parent then
					for _, o in objects do
						o.Visible = true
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
					text(y, h - 5, amount, if r.amount < 0 then SignKit.Red else SignKit.Green, true),
				}, "Select")
				at += 0.13
				y += h
			end
			local strip = frame({
				Name = "Total",
				Position = UDim2.fromOffset(-8, y + 6),
				Size = UDim2.new(1, 16, 0, 44),
				BackgroundColor3 = SignKit.Yellow,
				Rotation = -1.5,
				Parent = content,
			})
			SignKit.Outline(strip, 4)
			for k = 1, 2 do
				local label = SignKit.Label({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.55),
					Size = UDim2.new(1, -40, 0, 30),
					Text = if k == 1 then "TOTAL" else "$0",
					TextColor3 = SignKit.Ink,
					TextXAlignment = if k == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
					Parent = strip,
				})
				if k == 2 then
					task.delay(at, function()
						if card.Parent then
							UiKit.CountTo(label, s.total, UiKit.FormatCash)
						end
					end)
				end
			end
			show({ strip })
			at += 0.45
			y += 58
		else
			text(y, 22, s.text).TextXAlignment = Enum.TextXAlignment.Center
			y += 40
		end
		local grey = SignKit.Ink:Lerp(SignKit.Cream, 0.35)
		text(
			y,
			16,
			`Time {clock(s.seconds)}  ·  Top {s.topMph} mph  ·  {s.nearMisses} near miss{if s.nearMisses == 1
				then ""
				else "es"}`,
			grey
		).TextXAlignment =
			Enum.TextXAlignment.Center
		text(y + 19, 16, `Wanted peak {s.wanted}  ·  Streak {s.streak}{if s.xp then `  ·  +{s.xp} XP` else ""}`, grey).TextXAlignment =
			Enum.TextXAlignment.Center
		task.delay(at, function()
			if not card.Parent then
				return
			end
			stamp.Visible = true
			SignKit.Slam(stamp, if still then 1.05 else 2.2, 0.22)
			if s.ok and not still then
				-- Loose bills off the stack.
				for i = 1, 14 do
					local bill = frame({
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.3),
						Size = UDim2.fromOffset(34, 18),
						BackgroundColor3 = Color3.fromRGB(92, 204, 108),
						ZIndex = 7,
						Parent = card,
					})
					SignKit.Outline(bill, 2)
					local mark = shape(bill, 0.5, 0.5, 0.28, 0.56, SignKit.Cream, 0.5)
					mark.ZIndex = 8
					local angle = math.rad(180 + i / 15 * 180)
					local reach = 0.75 + (i % 4) * 0.16
					local up = UDim2.fromScale(0.5 + math.cos(angle) * reach, 0.3 + math.sin(angle) * reach * 0.62)
					TweenService:Create(bill, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Position = up,
						Rotation = i * 47,
					}):Play()
					task.delay(0.36, function()
						TweenService:Create(bill, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
							Position = up + UDim2.fromScale(0, 1.7),
							Rotation = i * 47 + 220,
						}):Play()
						task.wait(1)
						bill:Destroy()
					end)
				end
			end
		end)
		local ok = UiKit.Button({
			Name = "Ok",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -12),
			Size = UDim2.fromOffset(170, 48),
			BackgroundColor3 = if s.ok then SignKit.Green else SignKit.Red,
			Text = if s.ok then "NICE" else "OK",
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
