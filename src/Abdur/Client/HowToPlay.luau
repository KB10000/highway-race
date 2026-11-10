--!strict
-- How-to-play cards: 5 short cards with Skip / Next, opened by the "?" button (right edge,
-- under SETTINGS) or the H key, and automatically once for new players.
--
-- "New player" for now = joined with $0 cash (leaderstats.Cash). That's a stand-in until
-- PlayerData has a saved "seen the tutorial" flag (requested from Nafis in mail).
-- Card numbers come from Config, so they stay right if tuning changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.H
local AUTO_OPEN_DELAY = 6 -- seconds after joining (after the daily reward card)

local Scoring, Police = Config.Scoring, Config.Police

type Card = { title: string, body: string }

local CARDS: { Card } = {
	{
		title = "CUT UP THROUGH TRAFFIC",
		body = `Drive fast and pass cars close. Every near miss scores. Chain them within {Scoring.ComboWindow} s for a combo up to x{Scoring.MaxMultiplier}. Crash and the combo is lost.`,
	},
	{
		title = "HEAT BRINGS THE POLICE",
		body = "Risky driving builds heat (watch the bar under your score). Heat earns stars: more cruisers, then ramming, roadblocks and spike strips at 5 stars.",
	},
	{
		title = "ESCAPE TO BANK YOUR CASH",
		body = `Get {Police.SightDistance} studs away from every police car for {Police.EscapeTime} s. Your score turns into cash, plus a bonus for every star.`,
	},
	{
		title = "DON'T GET BUSTED",
		body = `Slow down next to a police car for {Police.BustTime} s and you're busted: everything you haven't banked is lost. The radar on the left shows police, roadblocks and spikes ahead.`,
	},
	{
		title = "SPEND IT IN THE GARAGE",
		body = "Press G to buy faster cars. Come back every day for a reward, and press L to see the top earners. P opens settings, H shows these tips again.",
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

	local helpButton = UiKit.Button({
		Name = "HelpButton",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.34, 144), -- under GARAGE, TOP and SETTINGS
		Size = UDim2.fromOffset(112, 40),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.2,
		Text = "? HOW TO (H)",
	})
	helpButton.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "HowToPlay"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.46, 0.46)
	panel.BackgroundColor3 = Colors.Panel
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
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

	local function open()
		show(1)
		panel.Visible = true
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
	skip.Activated:Connect(close)
	helpButton.Activated:Connect(function()
		if panel.Visible then
			close()
		else
			open()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == TOGGLE_KEY then
			if panel.Visible then
				close()
			else
				open()
			end
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")

	-- Auto-open for new players (stand-in rule: no cash yet).
	task.delay(AUTO_OPEN_DELAY, function()
		local leaderstats = player:FindFirstChild("leaderstats")
		local cash = leaderstats and leaderstats:FindFirstChild("Cash")
		if cash and cash:IsA("ValueBase") and (cash :: any).Value == 0 and not panel.Visible then
			open()
		end
	end)
end

return HowToPlay
