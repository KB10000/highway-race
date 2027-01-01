--!strict
-- H opens the same guide as Tutorial Help. The live coach is an explicit
-- choice, so checking a shortcut cannot trigger a practice chase.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)
local ArcadeLook = require(script.Parent:WaitForChild("ArcadeLook"))
local Tutorial = require(script.Parent.Tutorial)
local Contract = require(ReplicatedStorage.Shared.Contract)

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.H

local Scoring, Police = Config.Scoring, Config.Police

type Card = { title: string, body: string }

local CARDS: { Card } = {
	{
		title = "Build your first combo",
		body = `Reach {Scoring.MinMph} mph and pass close to traffic without hitting it. Chain moves within {Scoring.ComboWindow} seconds to build a multiplier up to ×{Scoring.MaxMultiplier}. Drift and score near misses to refill the blue nitro bar.`,
	},
	{
		title = "Land a jump",
		body = "Line up with a carrier or a raised road deck on the shoulder. Bring speed. In the air, use W or S to adjust the nose and A or D to bank. Land on your wheels after at least 0.6 seconds to earn Big Air points and refill nitro.",
	},
	{
		title = "Read the pursuit",
		body = `Each wanted star boosts your stunt score by {math.floor(Scoring.HeatBonusPerStar * 100 + 0.5)}%. Watch the map for spikes and roadblocks. Steer clear of the marked lanes and leave missile target rings before impact.`,
	},
	{
		title = "Lose the police",
		body = `The light red zone on your map is how far the police can detect you. It grows with your stars and while they stay on your tail. Get out of it, or break line of sight behind a building. Stay unseen for {Police.EscapeTime} seconds at one star to bank your score. Higher wanted levels take longer.`,
	},
	{
		title = "Keep moving",
		body = `If an armed officer walks up to your stopped car, or you’re fully boxed in, you have {Police.BustTime} seconds to get away before you’re busted. That costs you the unbanked score from this run. Check the map before heading into a tight street.`,
	},
	{
		title = "Spend your earnings",
		body = "Use Garage for cars, upgrades and boxes. Career shows your daily missions, level, achievements and the leaderboard. Boxes tell you the odds for cars, paints and nitro effects. Change your key bindings in Settings.",
	},
}

local HowToPlay = {}

function HowToPlay.Start()
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurHowToPlay"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 8
	gui:SetAttribute("Owner", Names.Owner)

	UiKit.HideInMenu(gui)

	local panel = Instance.new("Frame")
	panel.Name = "HowToPlay"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.72, 0.8)
	panel.BackgroundColor3 = Colors.Panel -- same arcade panel as Career and Settings
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	ArcadeLook.Card(panel, 18, Color3.fromRGB(150, 90, 255)) -- first: it brings its own edge
	UiKit.ExclusivePanel(panel) -- one big panel at a time
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(285, 250)
	limit.MaxSize = Vector2.new(640, 372)
	limit.Parent = panel

	local chapter = UiKit.Text({
		Name = "Chapter",
		Position = UDim2.fromOffset(28, 24),
		Size = UDim2.new(1, -110, 0, 21),
		TextScaled = false,
		TextSize = 14,
		FontFace = UiKit.BoldFont,
		TextColor3 = Colors.Accent,
		Text = "",
		Parent = panel,
	})
	local dismiss = UiKit.Button({
		Name = "Close",
		Position = UDim2.new(1, -68, 0, 20),
		Size = UDim2.fromOffset(44, 42),
		BackgroundColor3 = Color3.fromRGB(235, 64, 82),
		Text = "X",
		Parent = panel,
	})

	local title = UiKit.Text({
		Name = "Heading",
		Position = UDim2.fromOffset(28, 64),
		Size = UDim2.new(1, -56, 0, 32),
		FontFace = UiKit.ArcadeFont,
		TextColor3 = Colors.Text,
		Text = "",
	})
	UiKit.RaiseText(title, 44)
	title.Parent = panel

	local body = UiKit.Text({
		Name = "Body",
		Position = UDim2.fromOffset(28, 110),
		Size = UDim2.new(1, -56, 1, -216),
		FontFace = UiKit.Font,
		TextColor3 = Color3.fromRGB(205, 219, 238),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
	})
	body.Parent = panel
	local bodySize = Instance.new("UITextSizeConstraint")
	bodySize.MaxTextSize = 20
	bodySize.MinTextSize = 12
	bodySize.Parent = body

	local dots: { Frame } = {}
	for i = 1, #CARDS do
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.new(0.5, (i - (#CARDS + 1) / 2) * 35, 1, -88)
		dot.Size = UDim2.fromOffset(28, 8)
		dot.BackgroundColor3 = Colors.Row
		dot.Parent = panel
		ArcadeLook.Fill(dot, 8)
		dots[i] = dot
	end

	local function foot(name: string, label: string, x: number, w: number)
		local button = UiKit.Button({
			Name = name,
			Text = label,
			Position = UDim2.new(x, if x == 0 then 28 else 8, 1, -68),
			Size = UDim2.new(w, if w == 0.5 then -16 else -36, 0, 44),
			BackgroundColor3 = Colors.Row,
		})
		local size = Instance.new("UITextSizeConstraint")
		size.MaxTextSize = 18
		size.Parent = button
		button.Parent = panel
		return button
	end
	local back = foot("Back", "BACK", 0, 0.25)
	local coach = foot("Coach", "DRIVE WITH RICO", 0.25, 0.5)
	coach.TextColor3 = Colors.Accent
	local nextButton = foot("Next", "NEXT", 0.75, 0.25)
	nextButton.BackgroundColor3 = Colors.Accent
	nextButton.TextColor3 = Colors.Ink

	local index = 1
	local function show(i: number)
		index = i
		chapter.Text = string.format("HOW TO PLAY    /    %02d    OF    %02d", i, #CARDS)
		back.Text = if i == 1 then "CLOSE" else "BACK"
		coach.Visible = Contract.GetPlayerCar(player) ~= nil
		coach.Text = if Tutorial.IsRunning() then "RESUME COACH" else "DRIVE WITH RICO"
		local card = CARDS[i]
		title.Text = card.title
		body.Text = card.body
		for d, dot in dots do
			dot.BackgroundColor3 = if d == i then Colors.Accent else Colors.Row
		end
		nextButton.Text = if i == #CARDS then "DONE" else "NEXT"
	end

	local function close()
		panel.Visible = false
	end
	nextButton.Activated:Connect(function()
		if index >= #CARDS then
			close()
		else
			show(index + 1)
		end
	end)
	back.Activated:Connect(function()
		if index == 1 then
			close()
		else
			show(index - 1)
		end
	end)
	dismiss.Activated:Connect(close)
	coach.Activated:Connect(function()
		close()
		if Contract.GetPlayerCar(player) and not Tutorial.IsRunning() then
			Tutorial.Start()
		end
	end)
	local function toggle()
		if panel.Visible then
			close()
		elseif gui.Enabled and not player:GetAttribute("InTuning") then
			show(1)
			panel.Visible = true
		end
	end
	-- A tab of Settings (H still opens it directly).
	UiKit.PanelTab("Settings", 2, "HOW TO PLAY", "H", panel, function(open)
		if open ~= panel.Visible then
			toggle()
		end
	end, true)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == TOGGLE_KEY then
			toggle()
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return HowToPlay
