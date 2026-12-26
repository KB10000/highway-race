--!strict
-- The leaderboard: full screen, the Career panel's other tab (UiKit.PanelTab), L opens it directly.
-- Two rankings, GLOBAL (all servers, top 10) and THIS SERVER (everyone playing here now), each by
-- total cash earned or by longest police escape. Global cash comes from the contract's client API
-- (Shared.Leaderboard); the rest from Server/EscapeBoard.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Leaderboard = require(ReplicatedStorage.Shared.Leaderboard)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared:WaitForChild("Names"))
local PoliceMath = require(AbdurShared:WaitForChild("PoliceMath"))
local ArcadeKit = require(script.Parent.ArcadeKit)
local UiKit = require(script.Parent.UiKit)

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.L
local LIVE_SECONDS = 5 -- how often THIS SERVER is asked again while it is on the screen
local LOOK = {
	Panel = Color3.fromRGB(13, 11, 26),
	Pane = Color3.fromRGB(20, 18, 38),
	Row = Color3.fromRGB(28, 25, 50),
	Mine = Color3.fromRGB(70, 56, 12),
	Line = Color3.fromRGB(46, 42, 77),
	Muted = Color3.fromRGB(181, 175, 210),
	Accent = Color3.fromRGB(255, 214, 10),
	Cash = Color3.fromRGB(124, 255, 79),
	Cyan = Color3.fromRGB(46, 230, 255),
}
local MEDALS = { Color3.fromRGB(255, 214, 10), Color3.fromRGB(205, 214, 230), Color3.fromRGB(230, 145, 78) }

type Row = { Rank: number, UserId: number, Name: string, TotalEarned: number?, Seconds: number? }

local LeaderPanel = {}

local function frame(props: { [string]: any }): Frame
	props.BorderSizePixel = 0
	return ArcadeKit.Frame(props)
end

local function words(props: { [string]: any }): TextLabel
	props.TextScaled = false
	props.Text = props.Text or ""
	return UiKit.Text(props)
end

function LeaderPanel.Start()
	local player = Players.LocalPlayer
	-- Studio tests: workspace attribute DevCompact shows the phone layout on a PC.
	local compact = UiKit.IsCompact() or (RunService:IsStudio() and workspace:GetAttribute("DevCompact") == true)

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurLeaderboard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 45
	gui:SetAttribute("Owner", Names.Owner)

	local panel = frame({
		Name = "Top",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Active = true,
		Visible = false,
		Parent = gui,
	})
	panel:SetAttribute("AbdurPolished", true) -- edge to edge, so no rim or rounded corners
	UiKit.ExclusivePanel(panel)
	frame({
		Position = UDim2.fromOffset(-240, -240),
		Size = UDim2.new(1, 480, 1, 480),
		BackgroundColor3 = LOOK.Panel,
		Active = true,
		ZIndex = 0,
		Parent = panel,
	})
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
	local SIDE = if compact then 210 else 330
	local ROW = if compact then 44 else 62
	local GAP = if compact then 6 else 8
	local small = if compact then 14 else 19
	local body = if compact then 18 else 26

	-- Header
	frame({ Size = UDim2.new(1, 0, 0, HEAD), BackgroundColor3 = LOOK.Pane, Parent = root })
	frame({
		Position = UDim2.fromOffset(0, HEAD),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = LOOK.Line,
		ZIndex = 2,
		Parent = root,
	})
	local slab = frame({
		Position = UDim2.fromOffset(-60, 0),
		Size = UDim2.fromOffset(if compact then 330 else 500, HEAD),
		BackgroundColor3 = LOOK.Accent,
		ZIndex = 2,
		Parent = root,
	})
	ArcadeKit.Slant(slab, 14, false, true, HEAD)
	words({
		Name = "Heading",
		Position = UDim2.fromOffset(PAD, 0),
		Size = UDim2.fromOffset(if compact then 240 else 400, HEAD),
		FontFace = UiKit.ArcadeFont,
		TextColor3 = Colors.Ink,
		TextSize = if compact then 27 else 42,
		Text = "LEADERBOARD",
		ZIndex = 4,
		Parent = root,
	})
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

	-- Left: which ranking
	local side = frame({
		Name = "Choices",
		Position = UDim2.fromOffset(0, HEAD + 2),
		Size = UDim2.new(0, SIDE, 1, -(HEAD + 2)),
		BackgroundColor3 = LOOK.Pane,
		Parent = root,
	})
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, PAD), UDim.new(0, PAD)
	pad.PaddingTop = UDim.new(0, if compact then 12 else 28)
	pad.Parent = side
	local column = Instance.new("UIListLayout")
	column.SortOrder = Enum.SortOrder.LayoutOrder
	column.Padding = UDim.new(0, if compact then 7 else 12)
	column.Parent = side

	local scope, board = "Global", "Cash"
	local refresh: () -> ()
	local choices: { { button: TextButton, on: () -> boolean } } = {}
	local function mark()
		for _, choice in choices do
			choice.button:SetAttribute("On", choice.on())
		end
	end
	local slot = 0
	local function heading(text: string)
		slot += 1
		words({
			Size = UDim2.new(1, 0, 0, if compact then 18 else 34),
			TextColor3 = LOOK.Muted,
			TextSize = small,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			Text = text,
			LayoutOrder = slot,
			Parent = side,
		})
	end
	local function choice(name: string, label: string, on: () -> boolean, pick: () -> ())
		slot += 1
		local button = UiKit.Shortcut(name, label, "")
		button.Size = UDim2.new(1, 0, 0, if compact then 40 else 58)
		button.TextSize = if compact then 18 else 24
		button.LayoutOrder = slot
		button.Parent = side
		button.Activated:Connect(function()
			pick()
			mark()
			refresh()
		end)
		table.insert(choices, { button = button, on = on })
	end
	heading("WHO")
	choice("GlobalRanking", "GLOBAL", function()
		return scope == "Global"
	end, function()
		scope = "Global"
	end)
	choice("ServerRanking", "THIS SERVER", function()
		return scope == "Server"
	end, function()
		scope = "Server"
	end)
	heading("RANKED BY")
	choice("CashBoard", "CASH EARNED", function()
		return board == "Cash"
	end, function()
		board = "Cash"
	end)
	choice("EscapeRanking", "LONGEST ESCAPE", function()
		return board == "Escapes"
	end, function()
		board = "Escapes"
	end)

	-- Right: the ranking
	local list = Instance.new("ScrollingFrame")
	list.Name = "Entries"
	list.Position = UDim2.fromOffset(SIDE + PAD, HEAD + 2 + (if compact then 10 else 22))
	list.Size = UDim2.new(1, -SIDE - PAD * 2, 1, -(HEAD + 2) - (if compact then 40 else 70))
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local footer = words({
		Name = "Footer",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, SIDE + PAD, 1, if compact then -6 else -12),
		Size = UDim2.new(1, -SIDE - PAD * 2, 0, 24),
		TextColor3 = LOOK.Muted,
		TextSize = small,
		Parent = root,
	})

	local function clear()
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end

	local function render(rows: { Row })
		clear()
		local onBoard = false
		for _, entry in rows do
			local mine = entry.UserId == player.UserId
			onBoard = onBoard or mine
			local medal = MEDALS[entry.Rank]
			local row = frame({
				Name = `Rank{entry.Rank}`,
				LayoutOrder = entry.Rank,
				Size = UDim2.new(1, -10, 0, ROW),
				BackgroundColor3 = if mine then LOOK.Mine else LOOK.Row,
				Parent = list,
			})
			UiKit.Corner(row, 6)
			local strip = frame({
				Size = UDim2.new(0, 6, 1, 0),
				BackgroundColor3 = medal or LOOK.Line,
				Parent = row,
			})
			UiKit.Corner(strip, 3)
			words({
				Name = "Rank",
				Position = UDim2.fromOffset(18, 0),
				Size = UDim2.new(0, if compact then 44 else 64, 1, 0),
				FontFace = UiKit.ArcadeFont,
				TextColor3 = medal or LOOK.Muted,
				TextSize = body,
				Text = `#{entry.Rank}`,
				Parent = row,
			})
			local face = Instance.new("ImageLabel")
			face.Name = "Face"
			face.AnchorPoint = Vector2.new(0, 0.5)
			face.Position = UDim2.new(0, if compact then 66 else 92, 0.5, 0)
			face.Size = UDim2.fromOffset(ROW - 12, ROW - 12)
			face.BackgroundColor3 = LOOK.Line
			face.BorderSizePixel = 0
			if entry.UserId > 0 then
				face.Image = `rbxthumb://type=AvatarHeadShot&id={entry.UserId}&w=150&h=150`
			end
			face.Parent = row
			UiKit.Corner(face, ROW)
			words({
				Name = "Name",
				Position = UDim2.fromOffset((if compact then 66 else 92) + ROW + 4, 0),
				Size = UDim2.new(0.6, -(if compact then 66 else 92) - ROW, 1, 0),
				TextSize = body,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = if mine then `{entry.Name}  (YOU)` else entry.Name,
				Parent = row,
			})
			local seconds = entry.Seconds or 0
			words({
				Name = "Total",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -20, 0, 0),
				Size = UDim2.new(0.4, -20, 1, 0),
				FontFace = UiKit.BoldFont,
				TextColor3 = if board == "Escapes" then LOOK.Cyan else LOOK.Cash,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextSize = body,
				Text = if board == "Cash"
					then UiKit.FormatCash(entry.TotalEarned or 0)
					elseif seconds > 0 then PoliceMath.formatClock(seconds)
					else "No escape yet",
				Parent = row,
			})
		end
		if scope == "Server" then
			footer.Text = "Everyone playing in this server right now."
		elseif #rows == 0 then
			footer.Text = "No scores yet. Escape a chase to get on the board!"
		elseif onBoard then
			footer.Text = "You are in the top 10 of all servers! Updates every minute."
		else
			footer.Text = "The top 10 of all servers. Keep driving to get your name up here!"
		end
	end

	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.EscapeBoard) :: RemoteFunction
	local asked = 0
	local function ask(quiet: boolean)
		asked += 1
		local mine = asked
		local wantScope, wantBoard = scope, board
		if not quiet then
			clear()
			footer.Text = "Loading..."
		end
		task.spawn(function()
			local ok, rows = pcall(function(): any
				if wantScope == "Global" and wantBoard == "Cash" then
					return Leaderboard.GetTop()
				end
				return remote:InvokeServer(wantScope, wantBoard)
			end)
			if mine ~= asked then
				return -- another ranking was picked meanwhile
			end
			if ok and typeof(rows) == "table" then
				render(rows)
			elseif not quiet then
				footer.Text = "Leaderboard unavailable, try again soon."
			end
		end)
	end
	refresh = function()
		ask(false)
	end

	local function setOpen(open: boolean)
		if open == panel.Visible then
			return
		end
		panel.Visible = open
		if open then
			fitRoot()
			mark()
			refresh()
		end
	end
	task.spawn(function()
		while true do
			task.wait(LIVE_SECONDS)
			if panel.Visible and scope == "Server" then
				ask(true)
			end
		end
	end)

	UiKit.PanelTab("Career", 2, "LEADERBOARD", "L", panel, setOpen)
	UiKit.OnOpenPanel("Leaderboard", function()
		setOpen(true)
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
end

return LeaderPanel
