--!strict
-- Daily reward card and global leaderboard panel. Data comes from the contract's client API
-- ReplicatedStorage.Shared.Leaderboard (Nafis's server keeps the data).
--
-- Daily reward: a gold card under the score ("DAILY REWARD +$500", streak pips 1-7), shown
-- once per session when the reward lands (event, or the DailyRewardAmount attribute if the
-- event fired before this script connected).
-- Leaderboard: a "TOP (L)" button under the GARAGE button, or the L key, opens the top 10
-- by total cash earned; the local player's row is highlighted.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Leaderboard = require(ReplicatedStorage.Shared.Leaderboard)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared:WaitForChild("Names"))
local PoliceMath = require(AbdurShared:WaitForChild("PoliceMath"))
local UiKit = require(script.Parent.UiKit)
local LoginBonus = require(script.Parent.LoginBonus)

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.L
local CARD_SECONDS = 5
local MAX_STREAK = 7
local ROW_HEIGHT = 50

local Rewards = {}

local function buildRewardCard(gui: ScreenGui): (Frame, TextLabel, { Frame })
	local card = Instance.new("Frame")
	card.Name = "DailyReward"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.fromScale(0.5, 0.32) -- below the score / wanted panel
	card.Size = UDim2.fromScale(0.34, 0.12)
	card.BackgroundColor3 = Colors.Panel
	card.BackgroundTransparency = 0.1
	card.Visible = false
	card.Parent = gui
	UiKit.Corner(card, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(240, 70)
	limit.MaxSize = Vector2.new(460, 120)
	limit.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Accent
	stroke.Thickness = 2
	stroke.Parent = card

	local title = UiKit.Text({
		Name = "Title",
		Position = UDim2.fromScale(0.05, 0.08),
		Size = UDim2.fromScale(0.9, 0.5),
		Font = Enum.Font.GothamBlack,
		TextColor3 = Colors.Accent,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "",
	})
	title.Parent = card

	local pips: { Frame } = {}
	for day = 1, MAX_STREAK do
		local pip = Instance.new("Frame")
		pip.Name = `Day{day}`
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.Position = UDim2.fromScale(0.5 + (day - (MAX_STREAK + 1) / 2) * 0.1, 0.78)
		pip.Size = UDim2.fromScale(0.07, 0.16)
		pip.BackgroundColor3 = Colors.Row
		pip.Parent = card
		UiKit.Corner(pip, 4)
		pips[day] = pip
	end
	return card, title, pips
end

local function buildTopPanel(gui: ScreenGui): (Frame, ScrollingFrame, TextLabel, TextButton)
	local panel = Instance.new("Frame")
	panel.Name = "Top"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.44, 0.7)
	panel.BackgroundColor3 = Colors.Panel
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	panel.Parent = gui
	UiKit.Corner(panel, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(280, 300)
	limit.MaxSize = Vector2.new(640, 680)
	limit.Parent = panel

	UiKit.Text({
		Name = "Title",
		Position = UDim2.fromOffset(24, 24),
		Size = UDim2.new(1, -300, 0, 32),
		Font = Enum.Font.GothamBlack,
		Text = "TOP EARNERS",
		Parent = panel,
	})

	local close = UiKit.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 20),
		Size = UDim2.fromOffset(44, 42),
		BackgroundColor3 = Colors.Row,
		Text = "X",
	})
	close.Parent = panel

	local list = Instance.new("ScrollingFrame")
	list.Name = "Entries"
	list.Position = UDim2.fromOffset(24, 78)
	list.Size = UDim2.new(1, -40, 1, -136)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local footer = UiKit.Text({
		Name = "Footer",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = UDim2.new(1, -48, 0, 18),
		TextColor3 = Colors.Muted,
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "Total cash ever earned, all servers. Updates every minute.",
	})
	footer.Parent = panel

	return panel, list, footer, close
end

function Rewards.Start()
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurRewards"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6
	gui:SetAttribute("Owner", Names.Owner)

	-- Daily reward card
	local card, cardTitle, pips = buildRewardCard(gui)
	local shownReward = false

	-- Nothing opens by itself in the opening or before a brand new player's first drive is over
	-- (Server/Prologue). Whether they are new is known once PrologueChecked is set.
	local function waitForFirstDrive()
		local asked = os.clock()
		while not player:GetAttribute("PrologueChecked") and os.clock() - asked < 30 do
			task.wait(0.25)
		end
		if not (player:GetAttribute("Onboarding") or player:GetAttribute("Prologue")) then
			return
		end
		-- Held back: then in the menu, or once they stand still with nothing else on the screen.
		local calm = 0
		while calm < 1 do
			local waited = task.wait(0.25)
			local free = true
			for _, attr in { "Onboarding", "Prologue", "InTuning", "AbdurPanelOpen", "DeathCameraActive" } do
				free = free and not player:GetAttribute(attr)
			end
			local wheel = player:WaitForChild("PlayerGui"):FindFirstChild("AbdurWheel")
			local root = player.Character and player.Character.PrimaryPart
			local still = root ~= nil and root.AssemblyLinearVelocity.Magnitude < 8
			free = free and not (wheel and wheel:IsA("ScreenGui") and wheel.Enabled)
			calm = if free and (still or player:GetAttribute("InMenu")) then calm + waited else 0
		end
	end

	local function showReward(amount: number, streak: number)
		if shownReward or amount <= 0 then
			return
		end
		shownReward = true
		waitForFirstDrive()
		-- The big interactive WELCOME BACK screen (LoginBonus); the small card is the fallback
		-- if it fails for any reason.
		-- LoginRun / LoginKey: Server/LoginStreak. LoginRun comes last, so both are there with it.
		local asked = os.clock()
		while player:GetAttribute("LoginRun") == nil and os.clock() - asked < 5 do
			task.wait(0.1)
		end
		local run = player:GetAttribute("LoginRun")
		local key = player:GetAttribute("LoginKey")
		if
			pcall(
				LoginBonus.Show,
				amount,
				if typeof(run) == "number" then run else streak,
				if typeof(key) == "string" then key else nil
			)
		then
			return
		end
		cardTitle.Text = `DAILY REWARD +{UiKit.FormatCash(amount)}  ·  DAY {streak} STREAK`
		for day, pip in pips do
			pip.BackgroundColor3 = if day <= streak then Colors.Accent else Colors.Row
		end
		card.Visible = true
		card.Position = UDim2.fromScale(0.5, 0.28)
		TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.32) })
			:Play()
		task.delay(CARD_SECONDS, function()
			card.Visible = false
		end)
	end

	-- Leaderboard button + panel
	local topButton = UiKit.MenuButton("TopButton", "TOP", "L", 3) -- shared menu bar, after GARAGE
	local panel, list, footer, close = buildTopPanel(gui)
	-- One big panel at a time: TOP used to open underneath Settings / Garage and both stayed up.
	UiKit.ExclusivePanel(panel)
	-- Two boards: richest drivers (Nafis) and longest police escapes (Server/EscapeBoard).
	local boardMode = "Cash"
	local modeButton = UiKit.Button({
		Name = "BoardMode",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -80, 0, 20),
		Size = UDim2.fromOffset(184, 42),
		BackgroundColor3 = Colors.Row,
		Text = "LONGEST ESCAPES",
	})
	local modeLimit = Instance.new("UITextSizeConstraint")
	modeLimit.MaxTextSize = 14
	modeLimit.Parent = modeButton
	modeButton.Parent = panel
	local escapeRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.EscapeBoard) :: RemoteFunction

	local function renderTop(entries: { Leaderboard.Entry })
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		if #entries == 0 then
			footer.Text = "No scores yet. Escape a chase to get on the board!"
			return
		end
		footer.Text = if boardMode == "Escapes"
			then "Longest police chase escaped, all servers. Updates every minute."
			else "Total cash ever earned, all servers. Updates every minute."
		for _, entry in entries do
			local mine = entry.UserId == player.UserId
			local row = Instance.new("Frame")
			row.Name = `Rank{entry.Rank}`
			row.LayoutOrder = entry.Rank
			row.Size = UDim2.new(1, -8, 0, ROW_HEIGHT)
			row.BackgroundColor3 = if mine then Colors.RowHighlight else Colors.Row
			row.Parent = list
			UiKit.Corner(row, 8)
			UiKit.Text({
				Name = "Rank",
				Position = UDim2.new(0, 16, 0.26, 0),
				Size = UDim2.new(0, 44, 0.48, 0),
				Font = Enum.Font.GothamBlack,
				TextColor3 = if entry.Rank <= 3 then Colors.Accent else Colors.Muted,
				Text = `#{entry.Rank}`,
				Parent = row,
			})
			UiKit.Text({
				Name = "Name",
				Position = UDim2.new(0, 72, 0.26, 0),
				Size = UDim2.new(0.6, -72, 0.48, 0),
				Text = entry.Name,
				Parent = row,
			})
			UiKit.Text({
				Name = "Total",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -16, 0.26, 0),
				Size = UDim2.new(0.4, -16, 0.48, 0),
				TextColor3 = if boardMode == "Escapes" then Colors.Accent else Colors.Good,
				TextXAlignment = Enum.TextXAlignment.Right,
				Text = if boardMode == "Escapes"
					then PoliceMath.formatClock((entry :: any).Seconds or 0)
					else UiKit.FormatCash(entry.TotalEarned),
				Parent = row,
			})
		end
	end

	local function refreshTop()
		footer.Text = "Loading..."
		task.spawn(function()
			local ok, entries = pcall(function(): any
				if boardMode == "Escapes" then
					return escapeRemote:InvokeServer()
				end
				return Leaderboard.GetTop()
			end)
			if ok and typeof(entries) == "table" then
				renderTop(entries)
			else
				footer.Text = "Leaderboard unavailable, try again soon."
			end
		end)
	end

	local function setOpen(open: boolean)
		panel.Visible = open
		if open then
			refreshTop()
		end
	end

	modeButton.Activated:Connect(function()
		boardMode = if boardMode == "Cash" then "Escapes" else "Cash"
		modeButton.Text = if boardMode == "Cash" then "LONGEST ESCAPES" else "RICHEST DRIVERS"
		refreshTop()
	end)

	topButton.Activated:Connect(function()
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

	-- The reward event may fire before this connects; the attribute covers that case.
	task.spawn(function()
		Leaderboard.DailyReward:Connect(function(reward: Leaderboard.DailyReward)
			showReward(reward.Amount, reward.Streak)
		end)
	end)
	local function checkAttribute()
		local amount = player:GetAttribute("DailyRewardAmount")
		local streak = player:GetAttribute("DailyStreak")
		if typeof(amount) == "number" and amount > 0 then
			task.spawn(showReward, amount, if typeof(streak) == "number" then streak else 1)
		end
	end
	player:GetAttributeChangedSignal("DailyRewardAmount"):Connect(checkAttribute)
	checkAttribute()
end

return Rewards
