--!strict
-- Fade to black and back when the server spawns your car at a lobby (plan A17). Server/
-- PlayerCars sets the player attribute "SpawnFade" just before it places the car; this shows
-- black at once with a title card for the lobby (CITY STATION / FARMLAND STATION), holds
-- while the car lands and the driver is fitted, then fades in. Client/MainMenu dips to
-- black on PLAY and hands over to this.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local HOLD = 1.3
local FADE_IN = 0.9
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local ACCENT = Color3.fromRGB(255, 90, 46)

local CARDS: { [string]: { title: string, sub: string } } = {
	City = { title = "CITY STATION", sub = "DOWNTOWN  ·  SAFE ZONE" },
	Outskirts = { title = "FARMLAND STATION", sub = "BELTWAY  ·  SAFE ZONE" },
}

local gui = Instance.new("ScreenGui")
gui.Name = "LobbyFade"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")
local black = Instance.new("Frame")
black.Size = UDim2.fromScale(1, 1)
black.BackgroundColor3 = Color3.new(0, 0, 0)
black.BackgroundTransparency = 1
black.BorderSizePixel = 0
black.Parent = gui

-- Title card: an accent bar, the lobby name and a small subtitle, centred (scales to phones).
local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromScale(0.6, 0.16)
card.BackgroundTransparency = 1
card.Parent = black
local ratio = Instance.new("UIAspectRatioConstraint")
ratio.AspectRatio = 6
ratio.Parent = card

local function text(y: number, h: number, weight: Enum.FontWeight, italic: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.fromScale(0.5, y)
	l.Size = UDim2.fromScale(1, h)
	l.FontFace = Font.new(MONTSERRAT, weight, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	l.TextTransparency = 1
	l.Text = ""
	l.Parent = card
	return l
end
local title = text(0.08, 0.5, Enum.FontWeight.Heavy, true)
local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.fromScale(0.5, 0.64)
bar.Size = UDim2.fromScale(0, 0.035)
bar.BackgroundColor3 = ACCENT
bar.BackgroundTransparency = 1
bar.BorderSizePixel = 0
bar.Parent = card
local sub = text(0.75, 0.2, Enum.FontWeight.Bold, false)
sub.TextColor3 = Color3.fromRGB(210, 210, 220)

local token = 0
player:GetAttributeChangedSignal("SpawnFade"):Connect(function()
	token += 1
	local mine = token
	black.BackgroundTransparency = 0
	-- Abdur 2026-11-20: a bust respawns the car straight away, so Abdur's BUSTED card
	-- (Client/Hud, drawn above this black) would sit on top of the title. Wait for it to
	-- finish first (player attribute ResultCardUntil = its os.clock() end time). The short
	-- first wait lets the card's remote land if it arrives just after this attribute.
	task.wait(0.15)
	local cardUntil = player:GetAttribute("ResultCardUntil")
	if typeof(cardUntil) == "number" and cardUntil > os.clock() then
		task.wait(math.min(cardUntil - os.clock(), 4) + 0.1)
	end
	if mine ~= token then
		return
	end
	local info = CARDS[tostring(player:GetAttribute("Lobby"))]
	title.Text = if info then info.title else ""
	sub.Text = if info then info.sub else ""
	if info then
		-- Title rises in, the bar draws out from the centre.
		local ease = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		title.Position = UDim2.fromScale(0.5, 0.18)
		TweenService:Create(title, ease, { TextTransparency = 0, Position = UDim2.fromScale(0.5, 0.08) }):Play()
		bar.Size = UDim2.fromScale(0, 0.035)
		bar.BackgroundTransparency = 0
		TweenService:Create(bar, TweenInfo.new(0.7, Enum.EasingStyle.Quint), { Size = UDim2.fromScale(0.42, 0.035) })
			:Play()
		TweenService:Create(sub, TweenInfo.new(0.6), { TextTransparency = 0.15 }):Play()
	end
	task.wait(HOLD)
	if mine ~= token then
		return
	end
	local out = TweenInfo.new(FADE_IN, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(black, out, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(title, out, { TextTransparency = 1 }):Play()
	TweenService:Create(sub, out, { TextTransparency = 1 }):Play()
	TweenService:Create(bar, out, { BackgroundTransparency = 1 }):Play()
end)
