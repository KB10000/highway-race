--!strict
-- Career panel (CAREER menu button or the J key): player level and XP, today's three
-- missions with progress and rewards, achievements and lifetime records. The menu button
-- itself shows the level and a thin XP bar, so progress is always in view.
-- Data: Abdur_Progress from Server/Progression (sent on join and on every change).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared:WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)
local PoliceMath = require(AbdurShared:WaitForChild("PoliceMath"))

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.J
local MISSION_HEIGHT = 72
local ACHIEVEMENT_HEIGHT = 56
local INSET = 16 -- space inside every row, left and right

local RECORD_LABELS = {
	{ key = "Escapes", label = "Escapes" },
	{ key = "EscapeStars", label = "Best escape (stars)" },
	{ key = "ReachStars", label = "Most wanted (stars)" },
	{ key = "Takedowns", label = "Police takedowns" },
	{ key = "NearMiss", label = "Near misses" },
	{ key = "ComboSize", label = "Biggest combo" },
	{ key = "DriftPoints", label = "Drift points" },
	{ key = "TopSpeed", label = "Top speed (mph)" },
	{ key = "CashBanked", label = "Cash banked" },
	{ key = "Smashes", label = "Street props smashed" },
	{ key = "Jumps", label = "Big jumps" },
	{ key = "BestAir", label = "Longest air (s)" },
	{ key = "ChaseTime", label = "Longest chase" },
}

local Career = {}

local function bar(parent: Instance, position: UDim2, size: UDim2, color: Color3): Frame
	local back = Instance.new("Frame")
	back.Position = position
	back.Size = size
	back.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
	back.BorderSizePixel = 0
	back.Parent = parent
	UiKit.Corner(back, 4)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	UiKit.Corner(fill, 4)
	return fill
end

local function setFill(fill: Frame, fraction: number, animate: boolean)
	local target = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	if animate then
		TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = target }):Play()
	else
		fill.Size = target
	end
end

local function duration(seconds: number): string
	local hours = math.floor(seconds / 3600)
	local minutes = math.floor(seconds % 3600 / 60)
	return if hours > 0 then `{hours}h {minutes}m` else `{minutes}m`
end

function Career.Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurCareer"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 45 -- above Nafis's main menu (40), so it opens from there too
	gui:SetAttribute("Owner", Names.Owner)

	-- Menu button: "CAREER (J)" plus the level and a thin XP bar along its bottom.
	local openButton = UiKit.MenuButton("CareerButton", "CAREER", "J", 2)
	local buttonXp = bar(openButton, UDim2.new(0, 6, 1, -5), UDim2.new(1, -12, 0, 3), Colors.Accent)

	local panel = Instance.new("Frame")
	panel.Name = "Career"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.56, 0.86)
	panel.BackgroundColor3 = Colors.Panel
	panel.BackgroundTransparency = 0.06
	panel.Visible = false
	UiKit.ExclusivePanel(panel) -- one big panel at a time
	panel.Parent = gui
	UiKit.Corner(panel, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(300, 300)
	limit.MaxSize = Vector2.new(700, 740)
	limit.Parent = panel

	-- Header: level badge, XP bar, save notice.
	local badge = Instance.new("Frame")
	badge.Position = UDim2.fromOffset(24, 22)
	badge.Size = UDim2.fromOffset(64, 64)
	badge.BackgroundColor3 = Colors.Accent
	badge.Parent = panel
	UiKit.Corner(badge, 32)
	local badgeLevel = UiKit.Text({
		Size = UDim2.fromScale(1, 0.62),
		Position = UDim2.fromScale(0, 0.1),
		FontFace = UiKit.BoldFont,
		TextColor3 = Colors.Panel,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "1",
		Parent = badge,
	})
	UiKit.Text({
		Size = UDim2.fromScale(1, 0.22),
		Position = UDim2.fromScale(0, 0.68),
		TextColor3 = Colors.Panel,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "LEVEL",
		Parent = badge,
	})
	UiKit.Text({
		Position = UDim2.fromOffset(106, 20),
		Size = UDim2.new(1, -190, 0, 30),
		FontFace = UiKit.BoldFont,
		Name = "Title",
		Text = "CAREER",
		Parent = panel,
	})
	local xpLabel = UiKit.Text({
		Position = UDim2.fromOffset(106, 54),
		Size = UDim2.new(1, -190, 0, 16),
		TextColor3 = Colors.Muted,
		Text = "",
		Parent = panel,
	})
	local xpFill = bar(panel, UDim2.fromOffset(106, 78), UDim2.new(1, -130, 0, 10), Colors.Accent)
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
	list.Position = UDim2.fromOffset(20, 108)
	list.Size = UDim2.new(1, -36, 1, -128)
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
	-- Room for a row's outline and hover lift, so the scroll edge never cuts them.
	local listPad = Instance.new("UIPadding")
	listPad.PaddingLeft, listPad.PaddingRight = UDim.new(0, 4), UDim.new(0, 8)
	listPad.PaddingTop, listPad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 8)
	listPad.Parent = list

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local function heading(text: string): TextLabel
		return UiKit.Text({
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 36), -- the extra height sets sections apart
			TextScaled = false,
			TextSize = 20,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			TextColor3 = Colors.Accent,
			FontFace = UiKit.BoldFont,
			Text = text,
			Parent = list,
		})
	end

	-- Tappable rows: hover lifts the row and lights its edge, a click squashes it, ticks and
	-- sparks, and opens a detail line under it (how far along, what's left, what it pays).
	-- Rows also spring in one after another each time the panel opens.
	local DETAIL_HEIGHT = 28
	local ROW_HOVER = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local ROW_SPRING = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	type Tappable = { frame: Frame, detail: TextLabel, open: boolean, base: number, describe: () -> string }
	local tappables: { Tappable } = {}
	local function makeTappable(frame: Frame, baseHeight: number, accent: Color3): Tappable
		local pop = Instance.new("UIScale")
		pop.Name = "Pop"
		pop.Parent = frame
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = accent
		edge.Thickness = 2
		edge.Transparency = 1
		edge.Parent = frame
		local detail = UiKit.Text({
			Name = "Detail",
			Position = UDim2.fromOffset(INSET, baseHeight - 4),
			Size = UDim2.new(1, -INSET * 2, 0, DETAIL_HEIGHT - 10),
			TextColor3 = accent,
			Text = "",
			Visible = false,
			Parent = frame,
		})
		local tap = Instance.new("TextButton")
		tap.Name = "Tap"
		tap.Size = UDim2.fromScale(1, 1)
		tap.BackgroundTransparency = 1
		tap.Text = ""
		tap.ZIndex = 5
		tap.Parent = frame
		local row: Tappable = {
			frame = frame,
			detail = detail,
			open = false,
			base = baseHeight,
			describe = function()
				return ""
			end,
		}
		tap.MouseEnter:Connect(function()
			UiKit.PlaySound("Hover")
			TweenService:Create(pop, ROW_HOVER, { Scale = 1.015 }):Play()
			TweenService:Create(edge, ROW_HOVER, { Transparency = 0.2 }):Play()
		end)
		tap.MouseLeave:Connect(function()
			TweenService:Create(pop, ROW_HOVER, { Scale = 1 }):Play()
			TweenService:Create(edge, ROW_HOVER, { Transparency = 1 }):Play()
		end)
		tap.MouseButton1Down:Connect(function()
			TweenService:Create(pop, ROW_HOVER, { Scale = 0.97 }):Play()
			UiKit.PlaySound("Press")
		end)
		tap.Activated:Connect(function()
			row.open = not row.open
			detail.Text = row.describe()
			detail.Visible = row.open
			TweenService:Create(frame, ROW_SPRING, {
				Size = UDim2.new(1, -8, 0, row.base + (if row.open then DETAIL_HEIGHT else 0)),
			}):Play()
			TweenService:Create(pop, ROW_SPRING, { Scale = 1 }):Play()
			UiKit.PlaySound("Confirm", if row.open then 1.1 else 0.9)
			UiKit.Burst(frame, accent, 0.6)
		end)
		table.insert(tappables, row)
		return row
	end

	local saveNote = UiKit.Text({
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 18),
		TextColor3 = Colors.Bad,
		Text = "Progress isn't being saved right now (save loading). It's kept for this session.",
		Visible = false,
		Parent = list,
	})

	local missionsHeading = heading("DAILY MISSIONS")
	local missionRows: { { frame: Frame, text: TextLabel, reward: TextLabel, fill: Frame, count: TextLabel, tap: Tappable } } =
		{}
	for _ = 1, 3 do
		local frame = Instance.new("Frame")
		frame.LayoutOrder = nextOrder()
		frame.Size = UDim2.new(1, -8, 0, MISSION_HEIGHT)
		frame.BackgroundColor3 = Colors.Row
		frame.Parent = list
		UiKit.Corner(frame, 8)
		local text = UiKit.Text({
			Position = UDim2.fromOffset(INSET, 12),
			Size = UDim2.new(0.64, -INSET, 0, 22),
			Text = "",
			Parent = frame,
		})
		local reward = UiKit.Text({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -INSET, 0, 13),
			Size = UDim2.new(0.32, 0, 0, 20),
			TextColor3 = Colors.Good,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "",
			Parent = frame,
		})
		local fill = bar(frame, UDim2.fromOffset(INSET, 48), UDim2.new(0.74, -INSET, 0, 10), Colors.Good)
		local count = UiKit.Text({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -INSET, 0, 45),
			Size = UDim2.new(0.2, 0, 0, 16),
			TextColor3 = Colors.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "",
			Parent = frame,
		})
		local tap = makeTappable(frame, MISSION_HEIGHT, Colors.Good)
		table.insert(
			missionRows,
			{ frame = frame, text = text, reward = reward, fill = fill, count = count, tap = tap }
		)
	end

	local achievementsHeading = heading("ACHIEVEMENTS")
	-- One small card per achievement: star + name, reward on the right, and while it's
	-- locked a progress bar with "12 / 25" (from the server's progress / goal).
	type AchievementRow = {
		frame: Frame,
		name: TextLabel,
		reward: TextLabel,
		fill: Frame,
		bar: Frame,
		count: TextLabel,
		tap: Tappable,
	}
	local achievementRows: { AchievementRow } = {}
	local function newAchievementRow(layoutOrder: number): AchievementRow
		local frame = Instance.new("Frame")
		frame.LayoutOrder = layoutOrder
		frame.Size = UDim2.new(1, -8, 0, ACHIEVEMENT_HEIGHT)
		frame.BackgroundColor3 = Colors.Row
		frame.Parent = list
		UiKit.Corner(frame, 8)
		local name = UiKit.Text({
			Position = UDim2.fromOffset(INSET, 9),
			Size = UDim2.new(0.62, -INSET, 0, 20),
			Parent = frame,
		})
		local reward = UiKit.Text({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -INSET, 0, 9),
			Size = UDim2.new(0.34, -INSET, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = frame,
		})
		local fill = bar(frame, UDim2.fromOffset(INSET, 39), UDim2.new(0.62, -INSET, 0, 6), Colors.Accent)
		local track = fill.Parent :: Frame
		local count = UiKit.Text({
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -INSET, 0, 49),
			Size = UDim2.new(0.34, -INSET, 0, 15),
			TextColor3 = Colors.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = frame,
		})
		local tap = makeTappable(frame, ACHIEVEMENT_HEIGHT, Colors.Accent)
		return { frame = frame, name = name, reward = reward, fill = fill, bar = track, count = count, tap = tap }
	end
	local recordsHeading = heading("RECORDS")
	local recordRows: { [string]: TextLabel } = {}
	for _, entry in RECORD_LABELS do
		local frame = Instance.new("Frame")
		frame.LayoutOrder = nextOrder()
		frame.Size = UDim2.new(1, -8, 0, 32)
		frame.BackgroundTransparency = 1
		frame.Parent = list
		UiKit.Text({
			Position = UDim2.fromOffset(INSET, 6),
			Size = UDim2.new(0.6, -INSET, 1, -12),
			TextColor3 = Colors.Muted,
			Text = entry.label,
			Parent = frame,
		})
		recordRows[entry.key] = UiKit.Text({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -INSET, 0, 6),
			Size = UDim2.new(0.36, 0, 1, -12),
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "0",
			Parent = frame,
		})
	end
	-- Records go after the achievements, whose rows are created on the first state.
	local recordsOrderBase = 1000
	recordsHeading.LayoutOrder = recordsOrderBase
	for i, entry in RECORD_LABELS do
		local row = recordRows[entry.key]
		if row.Parent and row.Parent:IsA("GuiObject") then
			row.Parent.LayoutOrder = recordsOrderBase + i
		end
	end

	local recordValues: { [string]: number } = {}
	local function recordFormat(key: string): (number) -> string
		return function(value: number): string
			return if key == "CashBanked"
				then UiKit.FormatCash(math.floor(value))
				elseif key == "BestAir" then string.format("%.1f", value)
				elseif key == "ChaseTime" then PoliceMath.formatClock(value)
				else UiKit.FormatNumber(math.floor(value))
		end
	end
	-- Each open: rows spring in top to bottom, records count up from zero.
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible then
			return
		end
		local shown = 0
		for _, row in tappables do
			if row.frame.Visible then
				local pop = row.frame:FindFirstChild("Pop") :: UIScale?
				if pop then
					shown += 1
					pop.Scale = 0.86
					TweenService:Create(
						pop,
						TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, shown * 0.035),
						{ Scale = 1 }
					):Play()
				end
			end
		end
		for key, row in recordRows do
			local value = recordValues[key]
			if value then
				UiKit.CountTo(row, 0, recordFormat(key), 0)
				UiKit.CountTo(row, value, recordFormat(key), 0.9)
			end
		end
	end)

	local lastLevel = 0
	local function apply(state: Names.ProgressState)
		local animate = panel.Visible
		badgeLevel.Text = tostring(state.level)
		openButton.Text = if UiKit.IsCompact() then `CAREER  LV{state.level}` else `LV{state.level} CAREER` -- as long as the others, so one line (J opens it too)
		local fraction = if state.levelNeed > 0 then state.levelXp / state.levelNeed else 1
		setFill(xpFill, fraction, animate)
		setFill(buttonXp, fraction, lastLevel == state.level)
		xpLabel.Text = if state.levelNeed > 0
			then `{UiKit.FormatNumber(state.levelXp)} / {UiKit.FormatNumber(state.levelNeed)} XP to level {state.level + 1}`
			else "MAX LEVEL"
		lastLevel = state.level
		saveNote.Visible = not state.saved

		missionsHeading.Text = `DAILY MISSIONS  ·  new in {duration(state.missionsResetIn)}`
		for i, row in missionRows do
			local mission = state.missions[i]
			row.frame.Visible = mission ~= nil
			if mission then
				row.text.Text = mission.Text
				row.reward.Text = if mission.Done
					then "DONE ✓"
					else `{UiKit.FormatCash(mission.Cash)} + {mission.Xp} XP`
				row.reward.TextColor3 = if mission.Done then Colors.Accent else Colors.Good
				setFill(row.fill, mission.Progress / math.max(mission.Goal, 1), animate)
				row.count.Text = `{UiKit.FormatNumber(mission.Progress)} / {UiKit.FormatNumber(mission.Goal)}`
				row.frame.BackgroundColor3 = if mission.Done then Colors.RowHighlight else Colors.Row
				local m = mission
				row.tap.describe = function()
					local pays = `{UiKit.FormatCash(m.Cash)} + {m.Xp} XP`
					if m.Done then
						return `Done! Paid {pays}.`
					end
					local pct = math.floor(m.Progress / math.max(m.Goal, 1) * 100)
					return `{pct}% done · {UiKit.FormatNumber(math.max(m.Goal - m.Progress, 0))} to go · pays {pays}`
				end
				if row.tap.open then
					row.tap.detail.Text = row.tap.describe()
				end
			end
		end

		local unlockedCount = 0
		for i, achievement in state.achievements do
			if achievement.unlocked then
				unlockedCount += 1
			end
			local row = achievementRows[i]
			if not row then
				row = newAchievementRow(500 + i)
				achievementRows[i] = row
			end
			local unlocked = achievement.unlocked
			row.name.Text = if unlocked then `★  {achievement.name}` else `☆  {achievement.name}`
			row.name.TextColor3 = if unlocked then Colors.Accent else Colors.Text
			row.reward.Text = UiKit.FormatCash(achievement.cash)
			row.reward.TextColor3 = if unlocked then Colors.Accent else Colors.Muted
			row.frame.BackgroundColor3 = if unlocked then Colors.RowHighlight else Colors.Row
			local goal = achievement.goal
			local progress = achievement.progress or 0
			local showBar = not unlocked and typeof(goal) == "number" and goal > 0
			row.bar.Visible = showBar
			row.count.Visible = showBar
			-- With no bar under them, the name and the cash sit in the middle of the row.
			local top = if showBar then 9 else (ACHIEVEMENT_HEIGHT - 20) / 2
			row.name.Position = UDim2.fromOffset(INSET, top)
			row.reward.Position = UDim2.new(1, -INSET, 0, top)
			if showBar and goal then
				setFill(row.fill, progress / goal, animate)
				-- Whole numbers, except decimals for air time.
				local shown = if progress % 1 ~= 0
					then string.format("%.1f", progress)
					else UiKit.FormatNumber(progress)
				row.count.Text = `{shown} / {UiKit.FormatNumber(goal)}`
			end
			local a = achievement
			row.tap.describe = function()
				if a.unlocked then
					return `Unlocked! You earned {UiKit.FormatCash(a.cash)}.`
				end
				local g = a.goal
				if typeof(g) == "number" and g > 0 then
					local have = a.progress or 0
					local pct = math.floor(have / g * 100)
					return `{pct}% there · unlocks {UiKit.FormatCash(a.cash)}`
				end
				return `Locked · unlocks {UiKit.FormatCash(a.cash)}`
			end
			if row.tap.open then
				row.tap.detail.Text = row.tap.describe()
			end
		end
		achievementsHeading.LayoutOrder = 500
		achievementsHeading.Text = `ACHIEVEMENTS  ·  {unlockedCount} / {#state.achievements}`

		for key, row in recordRows do
			recordValues[key] = state.records[key] or 0
			if not panel.Visible then
				UiKit.CountTo(row, recordValues[key], recordFormat(key))
			else
				UiKit.CountTo(row, recordValues[key], recordFormat(key), 0.45)
			end
		end
	end

	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Progress) :: RemoteEvent
	remote.OnClientEvent:Connect(function(state: any)
		if typeof(state) == "table" then
			apply(state)
		end
	end)

	local function setOpen(open: boolean)
		panel.Visible = open
	end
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
end

return Career
