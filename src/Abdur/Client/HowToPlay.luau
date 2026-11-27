--!strict
-- How-to-play cards: 5 short cards with Skip / Next, opened by the "? HOW TO" menu button
-- or the H key, and automatically once per account: while the saved
-- PlayerSettings.SeenTutorial is false. Finishing or skipping the cards saves it as true.
-- Card numbers come from Config, so they stay right if tuning changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)
local Tutorial = require(script.Parent.Tutorial)
local Contract = require(ReplicatedStorage.Shared.Contract)

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.H

local Scoring, Police = Config.Scoring, Config.Police

type Card = { title: string, body: string }

local CARDS: { Card } = {
	{
		title = "CUT UP THROUGH TRAFFIC",
		body = `Drive fast and pass cars close: every near miss scores. So do drifts (hold Shift), smashing street lights, big air off the yellow ramps and blowing cars up. Chain them within {Scoring.ComboWindow} s for a combo up to x{Scoring.MaxMultiplier}. Risky moves refill your NITRO (hold N). Tuck in behind a car to SLIPSTREAM, then swing out and pass for a SLINGSHOT bonus.`,
	},
	{
		title = "HEAT BRINGS THE POLICE",
		body = `Risky driving builds heat. Stars bring more cruisers, ramming, roadblocks and spikes at 5, SWAT at 6, and at 7 the ARMY with a tank: dodge the red rings. Wreck police cars for TAKEDOWN points. While wanted, every stunt pays +{math.floor(
			Scoring.HeatBonusPerStar * 100 + 0.5
		)}% per star.`,
	},
	{
		title = "ESCAPE TO BANK YOUR CASH",
		body = `Stay out of police sight for {Police.EscapeTime} s (longer at more stars): {Police.SightDistance} studs away, or in the city behind buildings round a corner. Your score turns into cash, plus a bonus for every star. The clock left of the stars counts the chase: surviving 0:30, 1:00, 2:00 and more pays a bonus.`,
	},
	{
		title = "DON'T GET BUSTED",
		body = `Slow down next to a police car for {Police.BustTime} s and you're busted: everything you haven't banked is lost. The radar on the left shows police, roadblocks and spikes ahead.`,
	},
	{
		title = "SPEND IT IN THE GARAGE",
		body = "Press G to buy and upgrade cars. J shows your level and 3 daily missions that pay cash, so come back every day (there is a daily reward too). L: top earners, P: settings, H: these tips.",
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

	local helpButton = UiKit.MenuButton("HelpButton", "? HOW TO", "H", 5) -- shared menu bar

	local panel = Instance.new("Frame")
	panel.Name = "HowToPlay"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.46, 0.46)
	panel.BackgroundColor3 = Colors.Panel
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	UiKit.ExclusivePanel(panel) -- one big panel at a time
	panel.Parent = gui
	UiKit.Corner(panel, 16)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(300, 230)
	limit.MaxSize = Vector2.new(560, 340)
	limit.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Accent
	stroke.Thickness = 2
	stroke.Parent = panel

	local title = UiKit.Text({
		Name = "Title",
		Position = UDim2.fromOffset(18, 14),
		Size = UDim2.new(1, -36, 0.16, 0),
		Font = Enum.Font.GothamBlack,
		TextColor3 = Colors.Accent,
		Text = "",
	})
	title.Parent = panel

	local body = UiKit.Text({
		Name = "Body",
		Position = UDim2.new(0, 18, 0.24, 0),
		Size = UDim2.new(1, -36, 0.44, 0),
		Font = Enum.Font.Gotham,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
	})
	body.Parent = panel
	local bodySize = Instance.new("UITextSizeConstraint")
	bodySize.MaxTextSize = 22
	bodySize.MinTextSize = 12
	bodySize.Parent = body

	local dots: { Frame } = {}
	for i = 1, #CARDS do
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5 + (i - (#CARDS + 1) / 2) * 0.05, 0.74)
		dot.Size = UDim2.fromOffset(10, 10)
		dot.BackgroundColor3 = Colors.Row
		dot.Parent = panel
		UiKit.Corner(dot, 5)
		dots[i] = dot
	end

	local skip = UiKit.Button({
		Name = "Skip",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -14),
		Size = UDim2.new(0.3, 0, 0, 40),
		BackgroundColor3 = Colors.Row,
		Text = "SKIP",
	})
	skip.Parent = panel
	local nextButton = UiKit.Button({
		Name = "Next",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -14),
		Size = UDim2.new(0.4, 0, 0, 40),
		BackgroundColor3 = Colors.Good,
		Text = "NEXT",
	})
	nextButton.Parent = panel

	local index = 1
	local function show(i: number)
		index = i
		local card = CARDS[i]
		title.Text = card.title
		body.Text = card.body
		for d, dot in dots do
			dot.BackgroundColor3 = if d == i then Colors.Accent else Colors.Row
		end
		nextButton.Text = if i == #CARDS then "LET'S DRIVE!" else "NEXT"
	end

	local savedSeen = false
	local function open()
		show(1)
		panel.Visible = true
	end
	local function close()
		panel.Visible = false
		if not savedSeen then
			savedSeen = true
			task.spawn(pcall, PlayerSettings.Set, { SeenTutorial = true })
		end
	end

	nextButton.Activated:Connect(function()
		if index >= #CARDS then
			close()
		else
			show(index + 1)
		end
	end)
	skip.Activated:Connect(close)
	-- HOW TO: while driving, Rico (the live coach, Client/Tutorial) takes you through it;
	-- without a car (e.g. in the main menu) the quick-reference cards open instead.
	local function toggle()
		if panel.Visible then
			close()
		elseif Contract.GetPlayerCar(player) and not Tutorial.IsRunning() then
			UiKit.CloseAllPanels() -- the coach never talks over an open panel
			Tutorial.Start()
		elseif not Tutorial.IsRunning() then
			open()
		end
	end
	helpButton.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == TOGGLE_KEY then
			toggle()
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")

	-- First-timers no longer get these cards: Nafis's menu requests the live coach
	-- (Client/Tutorial) when they press PLAY.
	local _ = savedSeen
end

return HowToPlay
