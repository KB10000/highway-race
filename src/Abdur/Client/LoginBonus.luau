--!strict
-- Login bonus screen (play-test 2026-11-16: "make the UI more lively, interactive with log
-- in bonuses"). When Nafis's daily reward lands (Shared/Leaderboard.DailyReward, or the
-- DailyRewardAmount attribute), a WELCOME BACK panel pops up with the 7-day streak:
-- past days ticked, today's tile pulsing gold with the amount, later days locked. CLAIM
-- bursts coins into your cash and closes it. (The cash itself is already paid by the
-- server; this is the celebration.)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Settings = require(script.Parent.Settings)
local UiKit = require(script.Parent.UiKit)

local Colors = UiKit.Colors
local DAYS = 7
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

function LoginBonus.Show(amount: number, streak: number)
	local player = Players.LocalPlayer
	if gui then
		gui:Destroy()
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "AbdurLoginBonus"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 70
	screen:SetAttribute("Owner", "Abdur")
	gui = screen

	local dim = frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
	})
	dim.Parent = screen
	local compact = UiKit.IsCompact()
	local panel = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(if compact then 400 else 720, if compact then 310 else 390),
		BackgroundColor3 = Colors.Panel,
	})
	UiKit.Corner(panel, 18)
	local outline = Instance.new("UIStroke")
	outline.Color = GOLD
	outline.Thickness = 2
	outline.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Scale = 0.6
	scale.Parent = panel
	panel.Parent = dim

	local title = UiKit.Text({
		Position = UDim2.fromOffset(0, if compact then 16 else 26),
		Size = UDim2.new(1, 0, 0, 40),
		Text = "WELCOME BACK!",
		FontFace = UiKit.BoldFont,
		TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	title.Parent = panel
	local sub = UiKit.Text({
		Position = UDim2.fromOffset(0, if compact then 60 else 76),
		Size = UDim2.new(1, 0, 0, 22),
		Text = `Day {streak} login streak · come back tomorrow for day {math.min(streak + 1, DAYS)}`,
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
	for day = 1, DAYS do
		local done = day < streak
		local today = day == streak
		local tile = frame({
			LayoutOrder = day,
			Size = UDim2.new(1 / DAYS, if compact then -6 else -11, 1, 0),
			BackgroundColor3 = if today
				then Color3.fromRGB(70, 55, 10)
				elseif done then Colors.Row
				else Color3.fromRGB(22, 22, 28),
		})
		UiKit.Corner(tile, 10)
		local tileStroke = Instance.new("UIStroke")
		tileStroke.Color = if today then GOLD elseif done then Colors.Good else Color3.fromRGB(60, 60, 70)
		tileStroke.Thickness = if today then 3 else 1
		tileStroke.Parent = tile
		local dayLabel = UiKit.Text({
			Position = UDim2.fromOffset(0, 6),
			Size = UDim2.new(1, 0, 0, 18),
			Text = `DAY {day}`,
			TextColor3 = Colors.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		dayLabel.Parent = tile
		local icon = UiKit.Text({
			Position = UDim2.fromScale(0, 0.3),
			Size = UDim2.fromScale(1, 0.4),
			Text = if done then "✓" elseif today then "$" else (if day == DAYS then "★" else "?"),
			FontFace = UiKit.BoldFont,
			TextColor3 = if done then Colors.Good elseif today then GOLD else Colors.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		icon.Parent = tile
		local value = UiKit.Text({
			Position = UDim2.new(0, 2, 1, -24),
			Size = UDim2.new(1, -4, 0, 18),
			Text = if today then UiKit.FormatCash(amount) elseif day == DAYS then "BIG" else "",
			TextColor3 = GOLD,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		value.Parent = tile
		tile.Parent = row
		if today then
			todayTile = tile
		end
	end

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

	-- Today's tile pulses; the claim button breathes.
	local pulse = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		if todayTile then
			todayTile.Rotation = math.sin(t * 6) * 2
		end
		claim.Size = UDim2.fromOffset(240 + math.sin(t * 4) * 8, 52 + math.sin(t * 4) * 2)
	end)

	local claimed = false
	claim.Activated:Connect(function()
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
			local coin = frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(from.X, from.Y),
				Size = UDim2.fromOffset(18, 18),
				BackgroundColor3 = GOLD,
				ZIndex = 5,
			})
			UiKit.Corner(coin, 9)
			coin.Parent = screen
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
					Size = UDim2.fromOffset(8, 8),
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
			pulse:Disconnect()
			TweenService:Create(scale, TweenInfo.new(0.25), { Scale = 0.01 }):Play()
			TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
			task.delay(0.35, function()
				screen:Destroy()
				if gui == screen then
					gui = nil
				end
			end)
		end)
	end)
end

return LoginBonus
