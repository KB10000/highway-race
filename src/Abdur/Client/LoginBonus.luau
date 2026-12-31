--!strict
-- Login bonus screen (play-test 2026-11-16: "make the UI more lively, interactive with log
-- in bonuses"). When Nafis's daily reward lands (Shared/Leaderboard.DailyReward, or the
-- DailyRewardAmount attribute), a WELCOME BACK panel pops up with the 7-day streak:
-- past days ticked, today's tile pulsing gold with the amount, later days locked. CLAIM
-- bursts coins into your cash and closes it. (The cash itself is already paid by the
-- server; this is the celebration.)
-- Day 7 also gives a chest key (Server/LoginStreak; its kind changes weekly, chances in
-- Shared/LoginMath, shown under the tiles). The day 7 tile holds the three keys in turn; claiming day 7 shows the one you won.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local LoginMath = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("LoginMath"))
local CrateModel = require(script.Parent.CrateModel)
local Settings = require(script.Parent.Settings)
local UiKit = require(script.Parent.UiKit)
local ArcadeLook = require(script.Parent:WaitForChild("ArcadeLook"))
local SpinArt = require(script.Parent:WaitForChild("SpinArt"))

local Colors = UiKit.Colors
local DAYS = LoginMath.DAYS
local GOLD = Color3.fromRGB(255, 200, 40)

local LoginBonus = {}

local gui: ScreenGui? = nil

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function chime(pitch: number)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.Volume = 0.4
	s.PlaybackSpeed = pitch
	s.SoundGroup = Settings.GetSoundGroup("Effects")
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

-- A 3D picture of a chest's key. Returns the view and a function that turns the key.
local function keyView(box: string): (ViewportFrame, (number) -> ())
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(170, 170, 190)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-0.5, -0.7, -1)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 34
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 2.1, 7.6), Vector3.new(0, 2, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	local model = CrateModel.BuildKey(box)
	model.Parent = view
	return view, function(angle: number)
		model:PivotTo(CFrame.Angles(0, angle, 0) * CFrame.new(0, 0.06, 0))
	end
end

-- `run` = days in a row, today included; `key` = the box id of the key won today (day 7).
function LoginBonus.Show(amount: number, run: number, key: string?)
	local streak = LoginMath.dayOf(run)
	-- The daily cash grows with the days in a row and stays at its day 7 level after that.
	local perDay = amount / math.clamp(run, 1, DAYS)
	local player = Players.LocalPlayer
	local dayNumber = player:GetAttribute("LoginDay")
	if typeof(dayNumber) ~= "number" then
		dayNumber = workspace:GetServerTimeNow() // 86400
	end
	local week = LoginMath.weekOf(LoginMath.keyDay(dayNumber, run))
	if gui then
		gui:Destroy()
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "AbdurLoginBonus"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = 70
	screen:SetAttribute("Owner", "Abdur")
	gui = screen

	local dim = frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
	})
	dim.Parent = screen
	local scene = ArcadeLook.Scene(dim, {
		Color3.fromRGB(255, 180, 40),
		Color3.fromRGB(255, 60, 150),
		Color3.fromRGB(110, 90, 255),
	}, 0.4)
	local compact = UiKit.IsCompact()
	local panel = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(if compact then 400 else 720, if compact then 310 else 390),
		BackgroundColor3 = Colors.Panel,
	})
	local outline = ArcadeLook.Card(panel, 22, GOLD)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.6
	scale.Parent = panel
	panel.Parent = dim

	local title = ArcadeLook.Word(
		{
			Position = UDim2.fromOffset(16, if compact then 12 else 18),
			Size = UDim2.new(1, -32, 0, if compact then 40 else 52),
		},
		if compact then 34 else 48,
		{
			depth = if compact then 5 else 7,
			edge = 4,
			side = Color3.fromRGB(180, 80, 10),
			face = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(255, 205, 90)),
		},
		panel
	)
	title.Text = "WELCOME BACK!"
	local sub = UiKit.Text({
		Position = UDim2.fromOffset(0, if compact then 60 else 76),
		Size = UDim2.new(1, 0, 0, 22),
		Text = if streak == DAYS
			then `{run} days in a row! Today comes with a {week.Kind}`
			else `{run} day{if run == 1 then "" else "s"} in a row · {DAYS - streak} more for a {week.Kind}`,
		TextColor3 = Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	sub.Parent = panel

	local row = frame({
		Position = UDim2.fromOffset(if compact then 16 else 28, if compact then 98 else 126),
		Size = UDim2.new(1, if compact then -32 else -56, 0, if compact then 96 else 120),
		BackgroundTransparency = 1,
	})
	row.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, if compact then 6 else 12)
	layout.Parent = row
	local todayTile: Frame? = nil
	local todayCoin: ImageLabel? = nil
	local tileKeys: { { view: ViewportFrame, turn: (number) -> () } } = {}
	for day = 1, DAYS do
		local done = day < streak
		local today = day == streak
		local tile = frame({
			LayoutOrder = day,
			Size = UDim2.new(1 / DAYS, if compact then -6 else -11, 1, 0),
			BackgroundColor3 = if today
				then Color3.fromRGB(70, 55, 10)
				elseif done then Colors.Row
				else Color3.fromRGB(34, 28, 66),
		})
		ArcadeLook.Tile(tile, 12, if today then GOLD elseif done then Colors.Good else nil)
		local dayLabel = UiKit.Text({
			Position = UDim2.fromOffset(0, 6),
			Size = UDim2.new(1, 0, 0, 18),
			Text = `DAY {day}`,
			TextColor3 = Colors.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		dayLabel.Parent = tile
		if day == DAYS then
			for _, option in week.Keys do
				local view, turn = keyView(option.Box)
				view.Position = UDim2.fromOffset(0, 22)
				view.Size = UDim2.new(1, 0, 1, -46)
				view.Visible = #tileKeys == 0
				view.Parent = tile
				table.insert(tileKeys, { view = view, turn = turn })
			end
		else
			-- A coin: bright today, dim on days to come, with a tick once it has been collected.
			local coin = SpinArt.Image("S_Coin", {
				Size = UDim2.fromScale(0.56, 0.56),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				ImageColor3 = if today
					then Color3.new(1, 1, 1)
					elseif done then Color3.fromRGB(150, 235, 140)
					else Color3.fromRGB(112, 104, 160),
				ImageTransparency = if today or done then 0 else 0.25,
			}, tile)
			SpinArt.CoinFrame(coin, 0)
			if today then
				todayCoin = coin
			end
			if done then
				UiKit.RaiseText(
					UiKit.Text({
						Position = UDim2.fromScale(0.2, 0.2),
						Size = UDim2.fromScale(0.6, 0.6),
						Text = "✓",
						FontFace = UiKit.BoldFont,
						TextXAlignment = Enum.TextXAlignment.Center,
						ZIndex = 2,
						Parent = coin,
					}),
					40
				)
			end
		end
		local value = UiKit.Text({
			Position = UDim2.new(0, 2, 1, -24),
			Size = UDim2.new(1, -4, 0, 18),
			Text = UiKit.FormatCash(perDay * math.clamp(run - streak + day, 1, DAYS)),
			TextColor3 = if today or day == DAYS then GOLD else Colors.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		value.Parent = tile
		tile.Parent = row
		if today then
			todayTile = tile
		end
	end

	-- What day 7 can give, with the chances.
	local odds = frame({
		Position = UDim2.fromOffset(12, if compact then 203 else 262),
		Size = UDim2.new(1, -24, 0, if compact then 18 else 24),
		BackgroundTransparency = 1,
	})
	local oddsLayout = Instance.new("UIListLayout")
	oddsLayout.FillDirection = Enum.FillDirection.Horizontal
	oddsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	oddsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	oddsLayout.Padding = UDim.new(0, if compact then 12 else 22)
	oddsLayout.Parent = odds
	local function oddsText(order: number, text: string, color: Color3)
		UiKit.Text({
			LayoutOrder = order,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			TextScaled = false,
			TextSize = if compact then 14 else 19,
			Text = text,
			TextColor3 = color,
			Parent = odds,
		})
	end
	oddsText(0, `Day {DAYS} key`, Colors.Text)
	for i, option in week.Keys do
		oddsText(i, `{option.Name} {option.Chance}%`, CrateModel.Accent(option.Box):Lerp(Colors.Text, 0.25))
	end
	odds.Parent = panel

	local claim = UiKit.Button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if compact then -20 else -32),
		Size = UDim2.fromOffset(240, 52),
		BackgroundColor3 = GOLD,
		TextColor3 = Color3.new(0, 0, 0),
		Text = `CLAIM {UiKit.FormatCash(amount)}`,
	})
	claim.Parent = panel
	screen.Parent = player:WaitForChild("PlayerGui")

	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	chime(1.2)

	local turnWon: ((number) -> ())? = nil -- set while the key won today is on show
	-- Today's tile pulses; the claim button breathes.
	local pulse = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		if todayTile then
			todayTile.Rotation = math.sin(t * 6) * 2
			if todayCoin then
				SpinArt.CoinFrame(todayCoin, t * 0.8)
			end
		end
		local shown = math.floor(t / 1.6) % math.max(1, #tileKeys) + 1
		for i, option in tileKeys do
			option.view.Visible = i == shown
			if i == shown then
				option.turn(math.sin(t * 2) * 0.7)
			end
		end
		if turnWon then
			turnWon(t * 1.8)
		end
		claim.Size = UDim2.fromOffset(240 + math.sin(t * 4) * 8, 52 + math.sin(t * 4) * 2)
	end)

	local function close()
		pulse:Disconnect()
		TweenService:Create(scale, TweenInfo.new(0.25), { Scale = 0.01 }):Play()
		scene:Destroy()
		TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		task.delay(0.35, function()
			screen:Destroy()
			if gui == screen then
				gui = nil
			end
		end)
	end

	-- Day 7: the tiles make way for the key that was won.
	local won = if key then LoginMath.find(key) else nil
	local canClose = false
	local function showKey(prize: LoginMath.Key)
		local accent = CrateModel.Accent(prize.Box)
		row.Visible = false
		odds.Visible = false
		title.Text = `{prize.Name:upper()} KEY!`
		title.TextColor3 = accent
		outline.ImageColor3 = accent
		sub.Text = `Opens the {prize.Opens} in BOXES`
		local top = if compact then 84 else 104
		local bottom = if compact then 78 else 94
		local view, turn = keyView(prize.Box)
		view.AnchorPoint = Vector2.new(0.5, 0.5)
		view.Position = UDim2.new(0.5, 0, 0.5, (top - bottom) / 2)
		view.Size = UDim2.new(1, -40, 1, -(top + bottom))
		view.Parent = panel
		local pop = Instance.new("UIScale")
		pop.Scale = 0.2
		pop.Parent = view
		TweenService:Create(pop, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
		turnWon = turn
		UiKit.PlaySound("Flash")
		UiKit.PlaySound(if prize.Chance <= 20 then "Win" else "WinSmall")
		UiKit.Burst(view, accent, if prize.Chance <= 20 then 2 else 1.3)
		claim.Text = "NICE!"
		canClose = true
	end

	local claimed = false
	claim.Activated:Connect(function()
		if canClose then
			canClose = false
			close()
			return
		end
		if claimed then
			return
		end
		claimed = true
		claim.Text = "CLAIMED!"
		chime(1.6)
		-- Coin burst from the button up to the top-right (where the cash is).
		local from = claim.AbsolutePosition + claim.AbsoluteSize / 2
		local to = Vector2.new(screen.AbsoluteSize.X - 140, 40)
		for i = 1, 22 do
			local coin = SpinArt.Image("S_Coin", {
				Position = UDim2.fromOffset(from.X, from.Y),
				Size = UDim2.fromOffset(38, 38),
				Rotation = math.random(-40, 40),
				ZIndex = 5,
			}, screen)
			SpinArt.CoinFrame(coin, i / 16)
			local spread = Vector2.new(math.random(-160, 160), math.random(-140, -20))
			local mid = from + spread
			local first = TweenService:Create(
				coin,
				TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Position = UDim2.fromOffset(mid.X, mid.Y) }
			)
			first:Play()
			task.delay(0.35 + i * 0.02, function()
				TweenService:Create(coin, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Position = UDim2.fromOffset(to.X, to.Y),
					Size = UDim2.fromOffset(16, 16),
				}):Play()
				task.delay(0.5, function()
					coin:Destroy()
					if i % 4 == 0 then
						chime(1.8 + i * 0.02)
					end
				end)
			end)
		end
		task.delay(1.4, function()
			if won then
				showKey(won)
			else
				close()
			end
		end)
	end)
end

return LoginBonus
