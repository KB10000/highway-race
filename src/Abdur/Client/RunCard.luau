--!strict
-- End-of-run results card (Abdur_RunSummary from Server/RunSummary): distance, top speed,
-- near misses, best combo, smashes, jumps, highest stars, longest chase, cash. Rows slide in one by one
-- and count up; stats that beat the saved best get a gold NEW BEST tag. Any key / click /
-- tap closes it; it closes by itself after 6 s. Shown above Nafis's menu (DisplayOrder 46).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared:WaitForChild("Names"))
local PoliceMath = require(AbdurShared:WaitForChild("PoliceMath"))
local UiKit = require(script.Parent.UiKit)
local ArcadeLook = require(script.Parent:WaitForChild("ArcadeLook"))

local Colors = UiKit.Colors
local AUTO_CLOSE = 6
-- let the arrest scene (Client/Aftermath) and the fade-in play first
local BUSTED_DELAY = (require(AbdurShared:WaitForChild("Config")) :: any).Police.BustScene + 1.8

local ROWS = {
	{
		key = "Miles",
		label = "DISTANCE",
		format = function(v: number)
			return string.format("%.1f mi", v)
		end,
	},
	{
		key = "TopMph",
		label = "TOP SPEED",
		format = function(v: number)
			return `{math.floor(v)} mph`
		end,
	},
	{ key = "NearMisses", label = "NEAR MISSES" },
	{
		key = "BestCombo",
		label = "BEST COMBO",
		format = function(v: number)
			return if v >= 1 then `x{math.floor(v)}` else "—"
		end,
	},
	{ key = "Smashes", label = "SMASHES" },
	{ key = "Jumps", label = "JUMPS" },
	{
		key = "Stars",
		label = "MOST WANTED",
		format = function(v: number)
			return if v >= 1 then string.rep("★", math.floor(v)) else "—"
		end,
	},
	{
		key = "ChaseTime",
		label = "LONGEST CHASE",
		format = function(v: number)
			return if v >= 1 then PoliceMath.formatClock(v) else "—"
		end,
	},
	{
		key = "Cash",
		label = "CASH EARNED",
		format = function(v: number)
			return UiKit.FormatCash(v)
		end,
	},
}

local RunCard = {}

function RunCard.Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurRunCard"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 46
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui:SetAttribute("Owner", Names.Owner)

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(0.4, 0.7)
	card.BackgroundColor3 = Colors.Panel
	card.BackgroundTransparency = 0.05
	card.Parent = gui
	ArcadeLook.Card(card, 18, Colors.Accent)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(280, 300)
	limit.MaxSize = Vector2.new(460, 520)
	limit.Parent = card

	local title = UiKit.Text({
		Position = UDim2.fromScale(0.06, 0.03),
		Size = UDim2.fromScale(0.88, 0.11),
		FontFace = UiKit.ArcadeFont,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "RUN OVER",
		Parent = card,
	})
	UiKit.RaiseText(title, 60)
	local hint = UiKit.Text({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromScale(0.8, 0.05),
		TextColor3 = Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "Tap or press any key to continue",
		Parent = card,
	})
	local _ = hint

	local rows: { { frame: Frame, value: TextLabel, best: TextLabel } } = {}
	for i, row in ROWS do
		local frame = Instance.new("Frame")
		frame.Position = UDim2.fromScale(0.06, 0.15 + (i - 1) * 0.085)
		frame.Size = UDim2.fromScale(0.88, 0.076)
		frame.BackgroundColor3 = Colors.Row
		frame.Parent = card
		ArcadeLook.Tile(frame, 9)
		UiKit.Text({
			Position = UDim2.fromScale(0.04, 0.15),
			Size = UDim2.fromScale(0.45, 0.7),
			TextColor3 = Colors.Muted,
			Text = row.label,
			Parent = frame,
		})
		local value = UiKit.Text({
			Position = UDim2.fromScale(0.45, 0.12),
			Size = UDim2.fromScale(0.3, 0.76),
			FontFace = UiKit.BoldFont,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "",
			Parent = frame,
		})
		local best = UiKit.Text({
			Position = UDim2.fromScale(0.77, 0.2),
			Size = UDim2.fromScale(0.21, 0.6),
			FontFace = UiKit.BoldFont,
			TextColor3 = Colors.Accent,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "NEW BEST",
			Visible = false,
			Parent = frame,
		})
		table.insert(rows, { frame = frame, value = value, best = best })
	end

	gui.Parent = player:WaitForChild("PlayerGui")

	local token = 0
	local function close()
		token += 1
		gui.Enabled = false
	end
	UserInputService.InputBegan:Connect(function(input)
		if not gui.Enabled then
			return
		end
		local kind = input.UserInputType
		if
			kind == Enum.UserInputType.Keyboard
			or kind == Enum.UserInputType.MouseButton1
			or kind == Enum.UserInputType.Touch
			or kind == Enum.UserInputType.Gamepad1
		then
			close()
		end
	end)

	local function show(summary: any)
		token += 1
		local mine = token
		title.Text = if summary.ending == "Busted" then "BUSTED · RUN OVER" else "RUN COMPLETE"
		title.TextColor3 = if summary.ending == "Busted" then Colors.Bad else Colors.Accent
		-- After a bust the station title card (Nafis's LobbyFade) comes first; the two were printed
		-- on top of each other (2026-12-24).
		local fade = player.PlayerGui:FindFirstChild("LobbyFade")
		local black = fade and fade:FindFirstChildWhichIsA("Frame")
		local waited = 0
		while black and black.BackgroundTransparency < 0.7 and waited < 8 do
			waited += task.wait(0.1)
		end
		if token ~= mine then
			return
		end
		gui.Enabled = true
		for i, row in ROWS do
			local entry = rows[i]
			entry.frame.BackgroundTransparency = 1
			entry.value.Text = ""
			entry.best.Visible = false
			task.delay((i - 1) * 0.12, function()
				if token ~= mine then
					return
				end
				TweenService:Create(entry.frame, TweenInfo.new(0.2), { BackgroundTransparency = 0 }):Play()
				local value = tonumber(summary.stats[row.key]) or 0
				local format = row.format or function(v: number)
					return UiKit.FormatNumber(v)
				end
				-- Count up over 0.5 s.
				for step = 1, 10 do
					if token ~= mine then
						return
					end
					local shown = if row.key == "Miles" then value * step / 10 else math.floor(value * step / 10)
					entry.value.Text = format(shown)
					task.wait(0.05)
				end
				entry.best.Visible = summary.newBest[row.key] == true
			end)
		end
		task.delay(AUTO_CLOSE, function()
			if token == mine then
				close()
			end
		end)
	end

	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.RunSummary) :: RemoteEvent
	remote.OnClientEvent:Connect(function(summary: any)
		if typeof(summary) ~= "table" or typeof(summary.stats) ~= "table" then
			return
		end
		summary.newBest = if typeof(summary.newBest) == "table" then summary.newBest else {}
		if summary.ending == "Busted" then
			task.delay(BUSTED_DELAY, show, summary)
		else
			show(summary)
		end
	end)
end

return RunCard
