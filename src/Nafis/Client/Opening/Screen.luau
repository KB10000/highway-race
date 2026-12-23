--!strict
-- Everything the opening draws over the picture: film bars, black, the title, the freeze-frame
-- lesson, one quiet line of radio, the run's clock and the ending card. Built to be nearly empty.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Screen = {}
Screen.__index = Screen

local FAMILY = "rbxasset://fonts/families/Montserrat.json"
Screen.ACCENT = Color3.fromRGB(255, 90, 46)
local WHITE = Color3.new(1, 1, 1)
local BAR = 0.115

local function text(parent: Instance, props: { [string]: any }, weight: Enum.FontWeight, italic: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.TextColor3, l.TextScaled = 1, WHITE, true
	l.FontFace = Font.new(FAMILY, weight, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function tween(i: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, way: Enum.EasingDirection?): Tween
	local t = TweenService:Create(i, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, way or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end
Screen.Tween = tween

function Screen.new(onSkip: () -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "Opening", true, false, 70
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self = setmetatable({ gui = gui }, Screen) :: any

	-- Freeze frame: a soft dark lift from the bottom so white type always reads.
	local shade = Instance.new("Frame")
	shade.Size, shade.Position, shade.BackgroundColor3 = UDim2.fromScale(1, 0.62), UDim2.fromScale(0, 0.38), Color3.new()
	shade.BorderSizePixel, shade.BackgroundTransparency, shade.Visible, shade.Parent = 0, 0, false, gui
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.12) })
	fade.Parent = shade
	self.shade = shade

	local bars = {}
	for i, y in { 0, 1 } do
		local b = Instance.new("Frame")
		b.AnchorPoint, b.Position = Vector2.new(0, y), UDim2.fromScale(0, y)
		b.Size, b.BackgroundColor3, b.BorderSizePixel, b.ZIndex = UDim2.fromScale(1, 0), Color3.new(), 0, 5
		b.Parent = gui
		bars[i] = b
	end
	self.bars = bars

	-- Lesson: small heading, the move in big type, the key to press.
	local lesson = Instance.new("CanvasGroup")
	lesson.AnchorPoint, lesson.Position, lesson.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.86), UDim2.fromScale(0.8, 0.3)
	lesson.BackgroundTransparency, lesson.GroupTransparency, lesson.ZIndex, lesson.Visible, lesson.Parent = 1, 1, 6, false, gui
	self.lesson = lesson
	self.big = text(lesson, { Size = UDim2.fromScale(1, 0.42), Position = UDim2.fromScale(0, 0) }, Enum.FontWeight.Heavy, true)
	self.sub = text(lesson, { Size = UDim2.fromScale(1, 0.16), Position = UDim2.fromScale(0, 0.44), TextColor3 = Color3.fromRGB(214, 218, 228) }, Enum.FontWeight.Medium)
	local key = Instance.new("Frame")
	key.AnchorPoint, key.Position, key.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.67), UDim2.fromScale(0.3, 0.3)
	key.BackgroundColor3, key.AutomaticSize, key.Parent = Screen.ACCENT, Enum.AutomaticSize.None, lesson
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0.22, 0), key
	self.keyScale = Instance.new("UIScale")
	self.keyScale.Parent = key
	self.key = text(key, { Size = UDim2.fromScale(0.86, 0.56), Position = UDim2.fromScale(0.07, 0.22) }, Enum.FontWeight.Heavy, true)

	self.radio = text(gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.975), Size = UDim2.fromScale(0.7, 0.032), TextTransparency = 1, ZIndex = 7, TextColor3 = Color3.fromRGB(196, 206, 224) }, Enum.FontWeight.Medium, true)
	self.call = text(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.15), Size = UDim2.fromScale(0.6, 0.07), TextTransparency = 1, ZIndex = 7 }, Enum.FontWeight.Heavy, true)
	self.clock = text(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.035), Size = UDim2.fromScale(0.3, 0.05), TextTransparency = 1, ZIndex = 7 }, Enum.FontWeight.Heavy, true)

	-- Title: one hard line of type, an accent bar under it.
	local title = Instance.new("CanvasGroup")
	title.AnchorPoint, title.Position, title.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.86, 0.26)
	title.BackgroundTransparency, title.GroupTransparency, title.ZIndex, title.Visible, title.Parent = 1, 1, 8, false, gui
	self.title = title
	self.titleText = text(title, { Size = UDim2.fromScale(1, 0.7) }, Enum.FontWeight.Heavy, true)
	self.titleSub = text(title, { Size = UDim2.fromScale(1, 0.15), Position = UDim2.fromScale(0, 0.82), TextColor3 = Color3.fromRGB(220, 224, 234) }, Enum.FontWeight.Bold)
	local line = Instance.new("Frame")
	line.AnchorPoint, line.Position, line.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.745), UDim2.fromScale(0, 0.022)
	line.BackgroundColor3, line.BorderSizePixel, line.Parent = Screen.ACCENT, 0, title
	self.line = line
	self.titleScale = Instance.new("UIScale")
	self.titleScale.Parent = title

	local black = Instance.new("Frame")
	black.Size, black.BackgroundColor3, black.BorderSizePixel, black.ZIndex, black.Parent = UDim2.fromScale(1, 1), Color3.new(), 0, 20, gui
	self.black = black
	local flash = black:Clone()
	flash.BackgroundColor3, flash.BackgroundTransparency, flash.ZIndex, flash.Parent = WHITE, 1, 4, gui
	self.flash = flash

	local skip = Instance.new("TextButton")
	skip.AnchorPoint, skip.Position, skip.Size = Vector2.new(1, 0), UDim2.new(1, -18, 0.03, 0), UDim2.fromScale(0.09, 0.05)
	skip.BackgroundTransparency, skip.Text, skip.TextScaled, skip.ZIndex = 1, "SKIP  ›", true, 21
	skip.FontFace, skip.TextColor3, skip.TextTransparency = Font.new(FAMILY, Enum.FontWeight.Bold), WHITE, 0.45
	skip.Parent = gui
	skip.Activated:Connect(onSkip)
	self.skip = skip
	return self
end

function Screen:Bars(on: boolean, seconds: number?)
	for _, b in self.bars do
		tween(b, seconds or 0.45, { Size = UDim2.fromScale(1, if on then BAR else 0) })
	end
end

function Screen:Black(on: boolean, seconds: number)
	tween(self.black, seconds, { BackgroundTransparency = if on then 0 else 1 }, Enum.EasingStyle.Sine)
end

function Screen:Flash(strength: number)
	self.flash.BackgroundTransparency = 1 - strength
	tween(self.flash, 0.35, { BackgroundTransparency = 1 })
end

function Screen:Title(main: string, sub: string, hold: number)
	self.titleText.Text, self.titleSub.Text = main, sub
	self.title.Visible, self.title.GroupTransparency, self.titleScale.Scale = true, 0, 1.35
	self.line.Size = UDim2.fromScale(0, 0.022)
	tween(self.titleScale, 0.28, { Scale = 1 }, Enum.EasingStyle.Exponential)
	tween(self.line, 0.6, { Size = UDim2.fromScale(0.34, 0.022) })
	task.delay(hold, function()
		tween(self.title, 0.35, { GroupTransparency = 1 }, Enum.EasingStyle.Sine)
	end)
end

function Screen:Radio(line: string, seconds: number?)
	self.radio.Text = line
	tween(self.radio, 0.2, { TextTransparency = 0.05 })
	local mine = line
	task.delay(seconds or 3, function()
		if self.radio.Parent and self.radio.Text == mine then
			tween(self.radio, 0.4, { TextTransparency = 1 })
		end
	end)
end

function Screen:Call(line: string, color: Color3?)
	self.call.Text, self.call.TextColor3, self.call.TextTransparency = line, color or WHITE, 0
	self.call.Position = UDim2.fromScale(0.5, 0.17)
	tween(self.call, 0.25, { Position = UDim2.fromScale(0.5, 0.15) }, Enum.EasingStyle.Back)
	task.delay(0.9, function()
		if self.call.Text == line then
			tween(self.call, 0.35, { TextTransparency = 1 })
		end
	end)
end

function Screen:Lesson(big: string?, sub: string?, key: string?)
	if big then
		self.big.Text, self.sub.Text, self.key.Text = big, sub or "", key or ""
		self.shade.Visible, self.lesson.Visible = true, true
		self.lesson.Position = UDim2.fromScale(0.5, 0.885)
		tween(self.lesson, 0.3, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, 0.86) })
	else
		self.shade.Visible = false
		tween(self.lesson, 0.12, { GroupTransparency = 1 })
	end
end

function Screen:Clock(line: string?)
	self.clock.Text = line or ""
	self.clock.TextTransparency = if line then 0.05 else 1
end

function Screen:Destroy()
	self.gui:Destroy()
end

return Screen
