--!strict
-- Everything the opening draws over the picture: film bars, black, the title, the freeze-frame
-- lesson, one quiet line of radio, the run's clock and the ending card. Built to be nearly empty.
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Screen = {}
Screen.__index = Screen

local FAMILY = "rbxasset://fonts/families/Montserrat.json"
Screen.ACCENT = Color3.fromRGB(255, 90, 46)
local WHITE = Color3.new(1, 1, 1)
local BAR = 0.115

local function text(parent: Instance, props: { [string]: any }, weight: Enum.FontWeight, italic: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.TextColor3, l.TextScaled, l.Text = 1, WHITE, true, ""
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

local WIDE = 200 -- how far past its own edges a full-screen sheet goes

function Screen.new(onSkip: () -> ())
	-- Subtitles can be turned off with the player attribute "SubtitlesOff".
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "Opening", true, false, 70
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self = setmetatable({ gui = gui }, Screen) :: any

	-- Freeze frame: a soft dark lift from the bottom so white type always reads.
	local shade = Instance.new("Frame")
	shade.Size, shade.Position, shade.BackgroundColor3 = UDim2.new(1, 2 * WIDE, 1, 0), UDim2.fromOffset(-WIDE, 0), Color3.new()
	shade.BorderSizePixel, shade.BackgroundTransparency, shade.Visible, shade.Parent = 0, 0, false, gui
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.34, 1), NumberSequenceKeypoint.new(0.72, 1), NumberSequenceKeypoint.new(1, 0.45) })
	fade.Parent = shade
	self.shade = shade
	-- A phone keeps a ScreenGui clear of its notch: whatever covers the picture has to reach past that.
	gui.ClipToDeviceSafeArea = false
	-- (and a television keeps it off its outer 5 %)
	local by = game:GetService("UserInputService").PreferredInput
	self.edge = if by == Enum.PreferredInput.Touch then 40 elseif by == Enum.PreferredInput.Gamepad then 140 else 0

	local bars = {}
	for i, y in { 0, 1 } do
		local b = Instance.new("Frame")
		b.AnchorPoint, b.Position = Vector2.new(0, y), UDim2.new(0, -WIDE, y, if y == 0 then -self.edge else self.edge)
		b.Size, b.BackgroundColor3, b.BorderSizePixel, b.ZIndex = UDim2.new(1, 2 * WIDE, 0, 0), Color3.new(), 0, 5
		b.Parent = gui
		bars[i] = b
	end
	self.bars = bars

	-- Lesson: small heading, the move in big type, the key to press.
	local lesson = Instance.new("CanvasGroup")
	lesson.AnchorPoint, lesson.Position, lesson.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.97), UDim2.fromScale(0.8, 0.86)
	lesson.BackgroundTransparency, lesson.GroupTransparency, lesson.ZIndex, lesson.Parent = 1, 1, 6, gui -- (never hidden, only emptied: shown again, a CanvasGroup first flashes what it held before)
	self.lesson = lesson
	self.big = text(lesson, { Size = UDim2.fromScale(1, 0.15), Position = UDim2.fromScale(0, 0) }, Enum.FontWeight.Heavy, true)
	self.sub = text(lesson, { Size = UDim2.fromScale(1, 0.05), Position = UDim2.fromScale(0, 0.155), TextColor3 = Color3.fromRGB(214, 218, 228) }, Enum.FontWeight.Medium)
	local key = Instance.new("Frame")
	key.AnchorPoint, key.Position, key.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.885), UDim2.fromScale(0.2, 0.095)
	key.BackgroundColor3, key.AutomaticSize, key.Visible, key.Parent = Screen.ACCENT, Enum.AutomaticSize.None, false, lesson
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0.22, 0), key
	self.keyScale = Instance.new("UIScale")
	self.keyScale.Parent = key
	self.key = text(key, { Size = UDim2.fromScale(0.86, 0.56), Position = UDim2.fromScale(0.07, 0.22) }, Enum.FontWeight.Heavy, true)

	self.radio = text(gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.978), Size = UDim2.fromScale(0.86, 0.046), TextTransparency = 1, ZIndex = 7, TextColor3 = Color3.fromRGB(214, 222, 236) }, Enum.FontWeight.SemiBold, true)
	self.call = text(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.15), Size = UDim2.fromScale(0.6, 0.07), TextTransparency = 1, ZIndex = 7 }, Enum.FontWeight.Heavy, true)
	self.clock = text(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.035), Size = UDim2.fromScale(0.52, 0.043), TextTransparency = 1, ZIndex = 7 }, Enum.FontWeight.Heavy, true)

	local black = Instance.new("Frame")
	black.Position, black.Size = UDim2.fromOffset(-WIDE, -WIDE), UDim2.new(1, 2 * WIDE, 1, 2 * WIDE)
	black.BackgroundColor3, black.BorderSizePixel, black.ZIndex, black.Parent = Color3.new(), 0, 20, gui
	self.black = black
	local flash = black:Clone()
	flash.BackgroundColor3, flash.BackgroundTransparency, flash.ZIndex, flash.Parent = WHITE, 1, 4, gui
	self.flash = flash

	local skip = Instance.new("TextButton")
	skip.AnchorPoint, skip.Position, skip.Size = Vector2.new(1, 0), UDim2.new(1, -18, 0.03, 0), UDim2.fromScale(0.15, 0.028)
	skip.BackgroundTransparency, skip.Text, skip.TextScaled, skip.ZIndex = 1, "SKIP  ›", true, 21
	skip.FontFace, skip.TextColor3, skip.TextTransparency = Font.new(FAMILY, Enum.FontWeight.Bold), WHITE, 0.45
	skip.TextXAlignment = Enum.TextXAlignment.Right
	if by == Enum.PreferredInput.Touch then -- a thumb needs more to hit than a mouse
		skip.Position, skip.Size = UDim2.new(1, -10, 0, 0), UDim2.fromScale(0.24, 0.12)
		local most = Instance.new("UITextSizeConstraint")
		most.MaxTextSize, most.Parent = 15, skip
	end
	skip.Parent = gui
	skip.Activated:Connect(onSkip)
	self.skip = skip
	return self
end

function Screen:Bars(on: boolean, seconds: number?)
	for _, b in self.bars do
		tween(b, seconds or 0.45, { Size = UDim2.new(1, 2 * WIDE, if on then BAR else 0, if on then self.edge else 0) })
	end
end

function Screen:Black(on: boolean, seconds: number)
	tween(self.black, seconds, { BackgroundTransparency = if on then 0 else 1 }, Enum.EasingStyle.Sine)
end

-- Whose film this is: the WICKED STUDIOS card on the black, while the opening is still being built
-- behind it. Two eyes open in the dark, then the logo lands on `hit`, which waits a moment for its
-- sound to be `ready`. The words go, the W winks and rushes past us (`leave`). Gives back a function
-- that waits until the card has been seen and is gone.
Screen.Logo, Screen.Eyes = "rbxassetid://133093967793649", "rbxassetid://134584145151959" -- (the logo without the eye that winks) images; "" (or not loaded in time) = the name alone, in the middle
local PURPLE = Color3.fromRGB(168, 24, 255)
local fetched = 0
task.spawn(function() -- long before they are needed, behind the loading screen
	local pictures = {} -- (real labels: asked for by id alone, every image answers Failure)
	for i, id in { Screen.Logo, Screen.Eyes } do
		pictures[i] = Instance.new("ImageLabel")
		pictures[i].Image = id
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, pictures, function(_, status: Enum.AssetFetchStatus)
		if status == Enum.AssetFetchStatus.Success then
			fetched += 1
		end
	end)
end)
function Screen:Studio(calm: boolean, ready: () -> boolean, hit: () -> (), leave: () -> ()): () -> ()
	local card = Instance.new("Frame")
	card.Name, card.BackgroundTransparency, card.Size, card.ZIndex, card.Parent = "StudioCard", 1, UDim2.fromScale(1, 1), 22, self.gui
	local push = Instance.new("UIScale")
	push.Parent = card
	card.AnchorPoint, card.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)

	local function art(id: string, z: number): ImageLabel
		local i = Instance.new("ImageLabel")
		i.AnchorPoint, i.Position, i.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.36), UDim2.fromScale(0.68, 0.68)
		i.SizeConstraint, i.BackgroundTransparency, i.ImageTransparency = Enum.SizeConstraint.RelativeYY, 1, 0.995 -- (at 1 it is not even prepared)
		i.Image, i.ZIndex, i.Parent = id, z, card
		return i
	end
	local eyes, logo = art(Screen.Eyes, 22), art(Screen.Logo, 23)
	local slam = Instance.new("UIScale")
	slam.Parent = logo
	-- The winking eye is a piece of the eyes picture (156 x 122 of its 1024), so it can close on its own.
	local OPEN = UDim2.fromScale(156 / 1024, 122 / 1024)
	local wink = Instance.new("ImageLabel")
	wink.AnchorPoint, wink.Position, wink.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(618 / 1024, 495 / 1024), OPEN
	wink.Image, wink.ImageRectOffset, wink.ImageRectSize = Screen.Eyes, Vector2.new(540, 434), Vector2.new(156, 122)
	wink.BackgroundTransparency, wink.ImageTransparency, wink.ZIndex, wink.Parent = 1, 0.995, 24, logo

	local words = Instance.new("Frame")
	words.BackgroundTransparency, words.Size, words.ZIndex, words.Parent = 1, UDim2.fromScale(1, 1), 24, card
	local name = text(words, { Size = UDim2.fromScale(0.8, 0.13), Position = UDim2.fromScale(0.1, 0.575), Text = "WICKED", TextTransparency = 1, ZIndex = 24 }, Enum.FontWeight.Heavy, true)
	local line = Instance.new("Frame")
	line.AnchorPoint, line.Position, line.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.73), UDim2.new(0, 0, 0, 3)
	line.BackgroundColor3, line.BorderSizePixel, line.ZIndex, line.Parent = PURPLE, 0, 24, words
	local studios = text(words, { Size = UDim2.fromScale(0.8, 0.045), Position = UDim2.fromScale(0.1, 0.755), Text = "S  T  U  D  I  O  S", TextTransparency = 1, ZIndex = 24 }, Enum.FontWeight.Bold)
	local presents = text(words, { Size = UDim2.fromScale(0.8, 0.03), Position = UDim2.fromScale(0.1, 0.835), Text = "P R E S E N T S", TextTransparency = 1, ZIndex = 24, TextColor3 = Color3.fromRGB(176, 166, 196) }, Enum.FontWeight.Medium)

	local gone = false
	task.spawn(function()
		local asked = os.clock()
		while fetched < 2 and os.clock() - asked < 1.2 do
			task.wait()
		end
		task.wait(0.2)
		if not calm then
			tween(push, 4, { Scale = 1.05 }, Enum.EasingStyle.Linear)
		end
		local pictured = fetched >= 2
		eyes.Visible, logo.Visible = pictured, pictured
		if pictured then
			tween(eyes, 0.35, { ImageTransparency = 0 }, Enum.EasingStyle.Sine)
			task.wait(0.85)
		else
			words.Position = UDim2.fromScale(0, -0.215)
		end
		while not ready() and os.clock() - asked < 2.4 do
			task.wait()
		end
		if pictured then
			if not calm then
				slam.Scale = 1.4
				tween(slam, 0.16, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
			tween(logo, 0.12, { ImageTransparency = 0 })
			tween(wink, 0.12, { ImageTransparency = 0 })
			task.wait(if calm then 0 else 0.05) -- (a sound takes a moment to be heard)
		end
		hit()
		tween(name, 0.3, { TextTransparency = 0 })
		task.delay(0.15, function()
			eyes.Visible = false -- the logo has its own
		end)
		tween(line, 1.4, { Size = UDim2.new(0.24, 0, 0, 3) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) -- from the middle out, like a loading bar
		tween(studios, 0.5, { TextTransparency = 0 })
		task.wait(0.35)
		tween(presents, 0.5, { TextTransparency = 0 })
		task.wait(1.25)
		for _, l in { name, studios, presents } do
			tween(l, 0.4, { TextTransparency = 1 }, Enum.EasingStyle.Sine)
		end
		tween(line, 0.4, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
		if pictured then
			tween(logo, 0.55, { Position = UDim2.fromScale(0.5, 0.5), Rotation = if calm then 0 else -3 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			task.wait(0.6)
			if not calm then
				tween(logo, 0.3, { Rotation = 5 }, Enum.EasingStyle.Back)
			end
			tween(wink, 0.12, { Size = UDim2.fromScale(OPEN.X.Scale, OPEN.Y.Scale * 0.05) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(0.2)
			tween(wink, 0.17, { Size = OPEN }, Enum.EasingStyle.Quad)
			task.wait(0.4)
			leave()
			if not calm then
				tween(slam, 0.42, { Scale = 9 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
				task.wait(0.2)
			end
			tween(logo, 0.22, { ImageTransparency = 1 }, Enum.EasingStyle.Sine)
			tween(wink, 0.22, { ImageTransparency = 1 }, Enum.EasingStyle.Sine)
			task.wait(0.24)
		else
			task.wait(0.45)
		end
		card:Destroy()
		gone = true
	end)
	return function()
		while not gone and self.gui.Parent do
			task.wait()
		end
	end
end

function Screen:Flash(strength: number)
	self.flash.BackgroundTransparency = 1 - strength
	tween(self.flash, 0.35, { BackgroundTransparency = 1 })
end

-- The title. HIGHWAY lands like something heavy, UNTITLED rides on its shoulder, and under them the
-- lane markings of a road fly past at full speed, brake, and stand still with the note that resolves
-- the theme: caught. Then the tagline. Red and blue breathe behind it all.
function Screen:Reveal(_main: string, tag: string, calm: boolean, landed: () -> ())
	-- Text stops growing at 100, so the title is laid out small and scaled up as one piece.
	local WORD = 505
	local view = self.gui.AbsoluteSize
	local fit = math.max(math.min(view.X * 0.62 / WORD, view.Y * 0.44 / 178), 0.2)
	local group = Instance.new("Frame")
	group.Name, group.AnchorPoint, group.Position, group.Size = "Reveal", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.45), UDim2.fromOffset(WORD, 178)
	group.BackgroundTransparency, group.ZIndex, group.Parent = 1, 30, self.gui
	local scale = Instance.new("UIScale")
	scale.Scale, scale.Parent = fit * (if calm then 1 else 1.34), group
	local washes = {}
	for k, color in { Color3.fromRGB(255, 34, 34), Color3.fromRGB(40, 90, 255) } do
		local wash = Instance.new("Frame")
		wash.AnchorPoint, wash.Position, wash.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(if k == 1 then 0.2 else 0.8, 0.5), UDim2.fromScale(0.9, 1)
		wash.BackgroundColor3, wash.BackgroundTransparency, wash.BorderSizePixel, wash.ZIndex, wash.Parent = color, 1, 0, 21, self.gui
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = wash
		washes[k] = wash
	end
	local over = text(group, { Size = UDim2.fromScale(0.42, 0.13), Position = UDim2.fromScale(0.068, 0.02), Text = "U N T I T L E D", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, TextTransparency = 1 }, Enum.FontWeight.Bold, true)
	local ghosts = {}
	for k, color in { Color3.fromRGB(70, 110, 255), Color3.fromRGB(255, 60, 50) } do
		ghosts[k] = text(group, { Size = UDim2.fromScale(1.04, 0.62), TextScaled = false, TextSize = 100, Text = "HIGHWAY", ZIndex = 30, TextTransparency = 1, TextColor3 = color, Position = UDim2.fromScale(if k == 1 then 0.012 else -0.012, 0.14) }, Enum.FontWeight.Heavy, true)
	end
	local face = text(group, { Size = UDim2.fromScale(1, 0.62), TextScaled = false, TextSize = 100, Position = UDim2.fromScale(0, 0.14), Text = "HIGHWAY", ZIndex = 31, TextTransparency = 1 }, Enum.FontWeight.Heavy, true)
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.42, WHITE), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 176, 140)),
		ColorSequenceKeypoint.new(0.58, WHITE), ColorSequenceKeypoint.new(1, WHITE),
	})
	shine.Rotation, shine.Offset, shine.Parent = 18, Vector2.new(-1, 0), face
	-- The road under the word.
	local road = Instance.new("Frame")
	road.ClipsDescendants = true
	road.AnchorPoint, road.Position, road.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.79), UDim2.fromScale(0, 0.034)
	road.BackgroundTransparency, road.ZIndex, road.Parent = 1, 31, group
	local dashes, STEP = {}, 0.16
	for i = 0, 7 do
		local d = Instance.new("Frame")
		d.Size, d.Position, d.BackgroundColor3, d.BorderSizePixel, d.ZIndex, d.Parent = UDim2.fromScale(0.105, 1), UDim2.fromScale((i - 0.5) * STEP, 0), Screen.ACCENT, 0, 32, road
		dashes[i] = d
	end
	local under = text(group, { Size = UDim2.fromScale(0.7, 0.125), Position = UDim2.fromScale(0.15, 0.93), Text = tag, ZIndex = 31, TextTransparency = 1, TextColor3 = Color3.fromRGB(226, 230, 240) }, Enum.FontWeight.Bold)

	local RESOLVE = 3.68 -- seconds into the music: the theme comes home
	local t, gone = 0, 0 -- gone: 0 to 1 as the title leaves
	local leaving: number? = nil
	local drive = RunService.PreRender:Connect(function(dt)
		t += dt
		if leaving then
			gone = math.min(gone + dt / leaving, 1)
		end
		-- Full speed, then the brakes; how far the markings have run by now.
		local left = math.max(RESOLVE - t, 0)
		local run = if calm then 0 else 0.62 * left ^ 2.1
		for i, d in dashes do
			local at = (i - 0.5 + (run / STEP) % 1) * STEP
			d.Position = UDim2.fromScale(at, 0)
			local edge = math.clamp(math.min(at + 0.0525, 1 - at - 0.0525) / 0.16, 0, 1) -- thins out towards both ends
			d.BackgroundTransparency = 1 - edge * (1 - gone)
		end
	end)
	group.Destroying:Connect(function()
		drive:Disconnect()
	end)
	-- The slam.
	face.TextTransparency = 0
	tween(scale, 0.3, { Scale = fit }, Enum.EasingStyle.Exponential)
	for _, ghost in ghosts do
		ghost.TextTransparency = 0.4
		tween(ghost, 0.8, { TextTransparency = 1, Position = UDim2.fromScale(0, 0.14) })
	end
	landed()
	task.delay(0.22, function()
		over.Position = UDim2.fromScale(-0.03, 0.02)
		tween(over, 0.7, { TextTransparency = 0.08, Position = UDim2.fromScale(0.068, 0.02) })
		tween(road, 0.8, { Size = UDim2.fromScale(0.9, 0.034) }, Enum.EasingStyle.Quint)
	end)
	for k, wash in washes do
		TweenService:Create(wash, TweenInfo.new(0.95, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 5, true, k * 0.45 - 0.45), { BackgroundTransparency = if calm then 0.93 else 0.84 }):Play()
	end
	task.delay(0.9, function()
		tween(shine, 1.6, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Sine)
	end)
	task.delay(RESOLVE, function()
		tween(under, 0.35, { TextTransparency = 0 }, Enum.EasingStyle.Sine)
	end)
	-- Alive while it holds: a slow push in.
	task.delay(0.36, function()
		TweenService:Create(scale, TweenInfo.new(10, Enum.EasingStyle.Linear), { Scale = fit * (if calm then 1 else 1.05) }):Play()
	end)
	return function(seconds: number)
		leaving = seconds * 0.8
		for _, d in group:GetDescendants() do
			if d:IsA("TextLabel") then
				tween(d, seconds, { TextTransparency = 1 }, Enum.EasingStyle.Sine)
			end
		end
		for _, wash in washes do
			tween(wash, seconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
			task.delay(seconds + 0.1, wash.Destroy, wash)
		end
		task.delay(seconds + 0.1, group.Destroy, group)
	end
end

-- One quiet sentence in the middle of the dark (or of the picture).
function Screen:Say(line: string, y: number?): (number) -> ()
	local l = text(self.gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y or 0.47), Size = UDim2.fromScale(0.7, 0.075), Text = line, ZIndex = 32, TextTransparency = 1 }, Enum.FontWeight.Heavy, true)
	tween(l, 0.9, { TextTransparency = 0 }, Enum.EasingStyle.Sine)
	return function(seconds: number)
		tween(l, seconds, { TextTransparency = 1 }, Enum.EasingStyle.Sine)
		task.delay(seconds + 0.1, l.Destroy, l)
	end
end

function Screen:Radio(line: string, seconds: number?)
	if Players.LocalPlayer:GetAttribute("SubtitlesOff") == true then
		return
	end
	self.radio.Text = "“" .. line .. "”"
	tween(self.radio, 0.2, { TextTransparency = 0.05 })
	local mine = self.radio.Text
	task.delay(seconds or 3, function()
		if self.radio.Parent and self.radio.Text == mine then
			tween(self.radio, 0.4, { TextTransparency = 1 })
		end
	end)
end

function Screen:Call(line: string, color: Color3?)
	self.call.Text, self.call.TextColor3, self.call.TextTransparency = line, color or WHITE, 0
	local y=if self.shade.Visible then .325 else .15
 self.call.Position=UDim2.fromScale(.5,y+.02)
	tween(self.call, 0.25, { Position = UDim2.fromScale(0.5, y) }, Enum.EasingStyle.Back)
	task.delay(0.9, function()
		if self.call.Text == line then
			tween(self.call, 0.35, { TextTransparency = 1 })
		end
	end)
end

function Screen:Lesson(big: string?, sub: string?, key: string?)
	if big then
		self.call.Position=UDim2.fromScale(.5,.325)
 self.big.Text, self.sub.Text, self.key.Text = big, sub or "", key or ""
		self.shade.Visible, self.key.Parent.Visible = true, true
 self.radio.Position=UDim2.fromScale(.5,.855)
		self.lesson.Position = UDim2.fromScale(0.5, 0.955)
		tween(self.lesson, 0.3, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, 0.97) })
	else
		self.shade.Visible = false
 self.radio.Position=UDim2.fromScale(.5,.978)
		self.big.Text, self.sub.Text, self.key.Text = "", "", ""
		self.key.Parent.Visible = false
		self.call.Position=UDim2.fromScale(.5,.15)
 self.lesson.GroupTransparency = 1
	end
end

-- A lesson about a button that is on the screen: no second one that only looks like it, but a ring
-- round the real one. `button` nil takes it away.
function Screen:Point(button: GuiObject?)
	if self.ring then
		self.ring:Destroy()
		self.ring = nil
	end
	if button then
		local ring = Instance.new("Frame")
		ring.Name, ring.BackgroundTransparency, ring.ZIndex = "LessonRing", 1, 10
		ring.AnchorPoint, ring.Position, ring.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.3, 1.3)
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(1, 0), ring
		local line = Instance.new("UIStroke")
		line.Color, line.Thickness, line.Parent = Screen.ACCENT, 5, ring
		local scale = Instance.new("UIScale")
		scale.Name, scale.Parent = "Pulse", ring
		ring.Parent = button
		self.ring = ring
	end
	self.key.Parent.Visible = button == nil and self.key.Text ~= ""
end

-- A police dashboard camera: a thin frame, a clock, a red dot.
function Screen:Dash(on: boolean)
	if on and not self.dashFrame then
		local f = Instance.new("Frame")
		f.Size, f.Position, f.BackgroundTransparency, f.ZIndex, f.Parent = UDim2.fromScale(0.94, 0.7), UDim2.fromScale(0.03, 0.15), 1, 6, self.gui
		local dot = Instance.new("Frame")
		dot.Size, dot.SizeConstraint, dot.Position = UDim2.fromScale(0.024, 0.024), Enum.SizeConstraint.RelativeYY, UDim2.fromScale(0, 0.018)
		dot.BackgroundColor3, dot.ZIndex, dot.Parent = Color3.fromRGB(255, 50, 40), 6, f
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(1, 0), dot
		text(f, { Size = UDim2.fromScale(0.4, 0.05), Position = UDim2.fromScale(0.022, 0.004), Text = "UNIT 12   22:47:03", TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 0.15, ZIndex = 6 }, Enum.FontWeight.Medium)
		self.dashFrame = f
	elseif not on and self.dashFrame then
		self.dashFrame:Destroy()
		self.dashFrame = nil
	end
end

-- Tape running backwards: a few pale lines racing up the picture.
function Screen:Result(word:string, result:any)
 local headline=self:Say(word,.765)
 local duration=math.floor(result.seconds)
 local detail=text(self.gui,{
 AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.83),Size=UDim2.fromScale(.65,.031),
 Text=string.format("%d:%02d    /    %.2f MI    /    %d PTS",duration//60,duration%60,math.max(0,result.miles),result.points),
 ZIndex=32,TextTransparency=1,TextColor3=Color3.fromRGB(214,226,242)
 },Enum.FontWeight.Bold,true)
 tween(detail,.48,{TextTransparency=.05})
 return function(seconds:number)
  headline(seconds)
  tween(detail,seconds,{TextTransparency=1})
  task.delay(seconds+.1,detail.Destroy,detail)
 end
end

function Screen:Rewind(calm: boolean)
	local tag = self:Say("◀◀  REW", .32)
 task.delay(.56,tag,.12)
 for i = 1, if calm then 2 else 18 do
		local l = Instance.new("Frame")
		l.Size, l.Position = UDim2.fromScale(1, 0.004 + 0.012 * math.random()), UDim2.fromScale(0, 0.3 + 0.7 * i / (if calm then 2 else 18))
		l.BackgroundColor3, l.BackgroundTransparency, l.BorderSizePixel, l.ZIndex, l.Parent = if i%3==0 then Color3.fromRGB(105,220,255) else WHITE, if calm then .86 else .68, 0, 6, self.gui
		tween(l, 0.45, { Position = l.Position - UDim2.fromScale(0, 0.6), BackgroundTransparency = 1 }, Enum.EasingStyle.Linear)
		task.delay(0.5, l.Destroy, l)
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
