--!strict
-- Daily prize wheel (Abdur 2026-12-18). Pops up over the loading screen (DisplayOrder above
-- its 100) as soon as the save is in, so there is something to do while the city loads, and
-- stays up over the menu until the player spins or closes it. A "SPIN" menu button brings it
-- back while a spin is left. The server (Server/DailyWheel) picks the prize; this only draws
-- today's wheel (Shared/WheelMath) and spins it to the slice it is told.
-- The wheel: each of the 12 wedges is a half-disc (a hard-step UIGradient on a circle)
-- inside a CanvasGroup whose own hard-step UIGradient masks the other side, so the two
-- half-planes cut out a 30-degree wedge. No clipping frames (they stop clipping once the
-- wheel rotates) and no images.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local WheelMath = require(AbdurShared:WaitForChild("WheelMath"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))

local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild("Abdur_DailyWheel", 60) :: RemoteFunction?
if not remote then
	return
end
local wheelRemote = remote :: RemoteFunction

local C = UiKit.Colors
local SLICES = WheelMath.SLICES
local STEP = 360 / SLICES
local DISC = 330 -- wheel diameter (design px)
local PANEL = Vector2.new(760, 420)
local SPIN_INFO = TweenInfo.new(5.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
-- Play-test 2026-12-18 ("make the wheel spin more fun to watch"): a wind-up before the
-- spin, a pointer that flicks on every peg, ticks that climb in pitch as it slows, an
-- overshoot that rocks back onto the prize, then confetti and a flash.
local WIND_UP = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SETTLE = TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local FLICK = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local OVERSHOOT = 3.5 -- degrees past the landing spot before rocking back
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local node = Instance.new(class)
	if node:IsA("GuiObject") then
		node.BorderSizePixel = 0
	end
	for key, value in props do
		(node :: any)[key] = value
	end
	node.Parent = parent
	return node
end

local function round(parent: Instance, scale: number?, offset: number?)
	make("UICorner", { CornerRadius = UDim.new(scale or 0, offset or 0) }, parent)
end

local function effects(): SoundGroup?
	local audio = SoundService:FindFirstChild("HighwayAudio")
	local group = audio and audio:FindFirstChild("Effects", true)
	return if group and group:IsA("SoundGroup") then group else nil
end

local function sound(volume: number, speed: number)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.SoundGroup = effects()
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

local function countdown(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	return if h > 0 then `{h}h {m}m` else `{m}m {seconds % 60}s`
end

-- Today's state from the server; waits for the save to load (nil after ~60 s of trying).
local function fetch(): { [string]: any }?
	for _ = 1, 30 do
		local ok, state = pcall(wheelRemote.InvokeServer, wheelRemote, "Get")
		if ok and typeof(state) == "table" and state.slices then
			return state
		end
		task.wait(2)
	end
	return nil
end

local state = fetch()
if not state then
	return
end
local slices: { WheelMath.Slice } = state.slices
local spins: number = state.spins or 0
local resetAt = os.clock() + (state.secondsLeft or 0)

-- Screen ------------------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "AbdurWheel",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 110, -- over the loading screen (100)
	Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
gui:SetAttribute("Owner", "Abdur")

make("Frame", {
	Name = "Dim",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.4,
	Active = true, -- clicks don't fall through to the menu
}, gui)

local panel = make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(PANEL.X, PANEL.Y),
	BackgroundColor3 = C.Panel,
	Active = true,
}, gui)
round(panel, 0, 18)
local fit = make("UIScale", { Name = "Fit" }, panel)
local fitScale = 1

-- Scale the whole panel to fit (phones in landscape are ~390 px tall).
local function refit()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local view = camera.ViewportSize
	fitScale = math.min(1.25, view.X * 0.94 / PANEL.X, view.Y * 0.94 / PANEL.Y)
	fit.Scale = fitScale
end
refit()
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(refit)
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
end

-- Wheel -------------------------------------------------------------------------------

local holder = make("Frame", {
	Name = "Wheel",
	Position = UDim2.fromOffset(28, 30),
	Size = UDim2.fromOffset(DISC + 30, DISC + 30),
	BackgroundColor3 = C.Ink,
}, panel)
round(holder, 0.5)
make("UIStroke", { Color = C.Accent, Thickness = 4 }, holder)

-- Rim lights: blink while the wheel turns.
local bulbs: { Frame } = {}
for i = 1, 24 do
	local angle = math.rad((i - 1) * 15)
	local r = (DISC + 30) / 2 - 7
	local bulb = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, math.sin(angle) * r, 0.5, -math.cos(angle) * r),
		Size = UDim2.fromOffset(7, 7),
		BackgroundColor3 = if i % 2 == 0 then C.Accent else Color3.new(1, 1, 1),
		ZIndex = 2,
	}, holder)
	round(bulb, 0.5)
	table.insert(bulbs, bulb)
end

local disc = make("Frame", {
	Name = "Disc",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(DISC, DISC),
	BackgroundTransparency = 1,
	ZIndex = 3,
}, holder)
local HALF_STEP = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.499, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 0),
})
local function shade(color: Color3, dark: boolean): Color3
	return if dark then color:Lerp(Color3.new(0, 0, 0), 0.22) else color
end

local labels: { TextLabel } = {}
local function drawSlices()
	disc:ClearAllChildren()
	table.clear(labels)
	for index, slice in slices do
		local start = (index - 1) * STEP
		-- Angles run clockwise from 12 o'clock. A hard-step gradient with Rotation r keeps the
		-- half-disc from r to r + 180: the face keeps start..start+180, the group's mask keeps
		-- (start+STEP-180)..(start+STEP), and together they leave start..start+STEP.
		local group = make("CanvasGroup", {
			Name = `Slice{index}`,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 1,
		}, disc)
		make("UIGradient", { Rotation = start + STEP - 180, Transparency = HALF_STEP }, group)
		local wedge = make("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = shade(rgb(slice.color), index % 2 == 0),
		}, group)
		round(wedge, 0.5)
		make("UIGradient", { Rotation = start, Transparency = HALF_STEP }, wedge)
		-- Label along the slice's middle, near the rim. GUI rotation turns about the frame's
		-- centre, so the spoke spans the whole diameter and the label sits in its top end.
		local spoke = make("Frame", {
			Name = `Spoke{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(78, DISC),
			Rotation = start + STEP / 2,
			BackgroundTransparency = 1,
			ZIndex = 20,
		}, disc)
		local dark = slice.box ~= nil
		local label = make("TextLabel", {
			Position = UDim2.fromOffset(0, 12),
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundTransparency = 1,
			FontFace = UiKit.ArcadeFont,
			Text = slice.label,
			TextColor3 = if dark then Color3.new(1, 1, 1) else C.Ink,
			TextScaled = true,
			TextWrapped = true,
			ZIndex = 21,
		}, spoke)
		make("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 9 }, label)
		table.insert(labels, label)
	end
	-- Thin lines between slices (each full-diameter line is two slice edges).
	for index = 1, SLICES // 2 do
		make("Frame", {
			Name = `Line{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(2, DISC),
			Rotation = (index - 1) * STEP,
			BackgroundColor3 = C.Ink,
			BackgroundTransparency = 0.35,
			ZIndex = 19,
		}, disc)
	end
end
drawSlices()

local hub = make("Frame", {
	Name = "Hub",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(64, 64),
	BackgroundColor3 = C.Ink,
	ZIndex = 5,
}, holder)
round(hub, 0.5)
make("UIStroke", { Color = C.Accent, Thickness = 3 }, hub)
make("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	Text = "★",
	TextColor3 = C.Accent,
	TextSize = 30,
	ZIndex = 6,
}, hub)

-- Pointer at 12 o'clock: a pink diamond whose lower tip points into the wheel.
local pointer = make("Frame", {
	Name = "Pointer",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.fromOffset(30, 30),
	Rotation = 45,
	BackgroundColor3 = C.Pink,
	ZIndex = 7,
}, holder)
round(pointer, 0, 4)
make("UIStroke", { Color = C.Ink, Thickness = 3 }, pointer)

-- Right column -------------------------------------------------------------------------

local column = make("Frame", {
	Name = "Info",
	Position = UDim2.fromOffset(DISC + 30 + 56, 30),
	Size = UDim2.new(1, -(DISC + 30 + 56 + 28), 1, -60),
	BackgroundTransparency = 1,
}, panel)

make("TextLabel", {
	Name = "Title",
	Size = UDim2.new(1, 0, 0, 52),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	Text = "DAILY SPIN",
	TextColor3 = C.Accent,
	TextSize = 46,
	TextXAlignment = Enum.TextXAlignment.Left,
}, column)

local sub = UiKit.Text({
	Name = "Sub",
	Position = UDim2.fromOffset(0, 54),
	Size = UDim2.new(1, 0, 0, 22),
	Text = "Cash, box keys, paint, nitro and extra spins",
	TextColor3 = C.Muted,
	TextScaled = false,
	TextSize = 17,
	TextWrapped = true,
})
sub.Parent = column

local result = make("TextLabel", {
	Name = "Result",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0, 150),
	Size = UDim2.new(1, 0, 0, 96),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	Text = "Spin the wheel!",
	TextColor3 = Color3.new(1, 1, 1),
	TextScaled = true,
	TextWrapped = true,
}, column)
make("UITextSizeConstraint", { MaxTextSize = 34 }, result)
make("UIStroke", { Color = C.Ink, Thickness = 2, Transparency = 0.3 }, result)
local resultPop = make("UIScale", { Name = "Pop" }, result)

local info = UiKit.Text({
	Name = "Spins",
	Position = UDim2.new(0, 0, 1, -146),
	Size = UDim2.new(1, 0, 0, 22),
	TextColor3 = C.Muted,
	TextScaled = false,
	TextSize = 17,
	TextXAlignment = Enum.TextXAlignment.Center,
})
info.Parent = column

local spinButton = UiKit.Button({
	Name = "SpinButton",
	Position = UDim2.new(0, 0, 1, -116),
	Size = UDim2.new(1, 0, 0, 64),
	BackgroundColor3 = C.Accent,
	TextColor3 = C.Ink,
	TextStrokeTransparency = 1,
	Text = "SPIN",
})
make("UITextSizeConstraint", { MaxTextSize = 30 }, spinButton)
spinButton.Parent = column

local closeButton = UiKit.Button({
	Name = "CloseButton",
	Position = UDim2.new(0, 0, 1, -44),
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundColor3 = C.Row,
	Text = "LATER",
})
make("UITextSizeConstraint", { MaxTextSize = 20 }, closeButton)
closeButton.Parent = column

UiKit.Polish(panel, 18)

-- Menu button: brings the wheel back while a spin is left.
local menuButton = UiKit.MenuButton("WheelButton", "SPIN", "", 0)
menuButton.BackgroundColor3 = C.Accent
menuButton.TextColor3 = C.Ink

-- State ------------------------------------------------------------------------------

local spinning = false
local rotation = 0

local function refresh()
	local left = math.max(0, resetAt - os.clock())
	if spinning then
		return
	end
	if spins > 0 then
		info.Text = `{spins} spin{if spins == 1 then "" else "s"} left`
		spinButton.Text = "SPIN"
		spinButton.Active = true
		spinButton.AutoButtonColor = false
		spinButton.BackgroundColor3 = C.Accent
		spinButton.TextColor3 = C.Ink
		closeButton.Text = "LATER"
	else
		info.Text = `New wheel in {countdown(left)}`
		spinButton.Text = "SEE YOU TOMORROW"
		spinButton.Active = false
		spinButton.BackgroundColor3 = C.Row
		spinButton.TextColor3 = C.Muted
		closeButton.Text = "CLOSE"
	end
	menuButton.Visible = spins > 0
end

local function open()
	gui.Enabled = true
	-- Pop open: the fit scale starts 15 % small and springs to size.
	fit.Scale = fitScale * 0.85
	TweenService:Create(fit, POP, { Scale = fitScale }):Play()
	refresh()
end

local function close()
	if spinning then
		return
	end
	gui.Enabled = false
end

-- A new day while the game is open: fetch the new wheel.
local function newDay()
	local fresh = fetch()
	if fresh then
		slices = fresh.slices
		spins = fresh.spins or 0
		resetAt = os.clock() + (fresh.secondsLeft or 0)
		rotation = 0
		disc.Rotation = 0
		drawSlices()
		result.Text = "Spin the wheel!"
		refresh()
	else
		resetAt = os.clock() + 60 -- try again in a minute
	end
end

local function blink(on: boolean)
	for i, bulb in bulbs do
		bulb.BackgroundColor3 = if (i % 2 == 0) == on then C.Accent else Color3.new(1, 1, 1)
	end
end

-- Chasing lights while spinning: a band of three lit bulbs runs round the rim.
local function chase(step: number)
	for i, bulb in bulbs do
		local lit = (i + step) % 6 < 3
		bulb.BackgroundColor3 = if lit then C.Accent else Color3.fromRGB(70, 60, 30)
	end
end

-- Confetti over the whole panel: ribbons fall and spin out, in the prize colour and gold.
local CONFETTI_COLORS = { C.Accent, C.Pink, Color3.new(1, 1, 1), Color3.fromRGB(64, 224, 255) }
local function confetti(color: Color3, amount: number)
	for k = 1, amount do
		local piece = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(math.random(), 0, 0, -10),
			Size = UDim2.fromOffset(math.random(6, 11), math.random(10, 16)),
			Rotation = math.random(0, 360),
			BackgroundColor3 = if k % 3 == 0 then color else CONFETTI_COLORS[math.random(#CONFETTI_COLORS)],
			ZIndex = 20,
		}, panel)
		local time = 1.2 + math.random() * 0.9
		TweenService:Create(piece, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(piece.Position.X.Scale + (math.random() - 0.5) * 0.25, 0, 1, 30),
			Rotation = piece.Rotation + math.random(-540, 540),
			BackgroundTransparency = 0.3,
		}):Play()
		task.delay(time + 0.05, function()
			piece:Destroy()
		end)
	end
end

-- A white flash over the wheel that fades out, and a little bump of the whole panel.
local function flash(strength: number)
	local glow = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1 - 0.55 * strength,
		ZIndex = 8,
	}, holder)
	round(glow, 0.5)
	TweenService:Create(glow, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	task.delay(0.55, function()
		glow:Destroy()
	end)
	fit.Scale = fitScale * (1 + 0.035 * strength)
	TweenService:Create(fit, POP, { Scale = fitScale }):Play()
end

-- Reward reveal: once the wheel lands, a card drops over the panel with turning rays, a
-- medallion in the prize colour with the prize's icon, the prize itself in big letters and
-- a COLLECT button. The player sees exactly what they rolled before the wheel comes back.
local REVEAL_IN = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local reveal = make("Frame", {
	Name = "Reveal",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(8, 6, 20),
	BackgroundTransparency = 1,
	Visible = false,
	Active = true,
	ZIndex = 30,
	ClipsDescendants = true,
}, panel)
round(reveal, 0, 18)
local rays = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.fromOffset(900, 900),
	BackgroundTransparency = 1,
	ZIndex = 31,
}, reveal)
for k = 0, 11 do
	local ray = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 70, 1, 0),
		Rotation = k * 15,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		ZIndex = 31,
	}, rays)
	make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 90,
	}, ray)
end
local medal = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.36),
	Size = UDim2.fromOffset(150, 150),
	BackgroundColor3 = C.Accent,
	ZIndex = 33,
}, reveal)
round(medal, 0.5)
local medalRing = make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 6, Transparency = 0.1 }, medal)
make("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 170)),
}, medal)
local medalPop = make("UIScale", { Scale = 0 }, medal)
-- Prize icons are drawn from shapes, not emoji. Each one sits centred in the medallion and
-- has depth: a soft drop shadow, a top-lit gradient (cylinders get a side-lit one), a dark
-- outline, a gloss band across the top and a twinkle that pulses on its brightest spot.
local GLYPH_EDGE = Color3.fromRGB(28, 18, 40)
local GOLD = { Color3.fromRGB(255, 236, 140), Color3.fromRGB(224, 150, 34) }
local CHROME = { Color3.fromRGB(250, 252, 255), Color3.fromRGB(140, 152, 178) }
local MINT = { Color3.fromRGB(186, 246, 178), Color3.fromRGB(58, 156, 84) }
local WHEEL_FACE = { Color3.fromRGB(255, 96, 120), Color3.fromRGB(150, 24, 70) }
local TWINKLE = TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local glyph = make("Frame", {
	Name = "Glyph",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.66, 0.66),
	BackgroundTransparency = 1,
	ZIndex = 34,
}, medal)

type Look = {
	colors: { Color3 }?,
	side: boolean?, -- side-lit, for cylinders
	corner: UDim?,
	rotation: number?,
	gloss: boolean?,
	shadow: boolean?,
	stroke: number?,
	z: number?,
	parent: GuiObject?,
}

local function solid(x: number, y: number, w: number, h: number, look: Look): Frame
	local parent = look.parent or glyph
	local z = look.z or 36
	if look.shadow ~= false then
		local drop = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x + 0.025, y + 0.035),
			Size = UDim2.fromScale(w, h),
			Rotation = look.rotation or 0,
			BackgroundColor3 = GLYPH_EDGE,
			BackgroundTransparency = 0.55,
			ZIndex = z - 1,
		}, parent)
		if look.corner then
			make("UICorner", { CornerRadius = look.corner }, drop)
		end
	end
	local node = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(w, h),
		Rotation = look.rotation or 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = z,
	}, parent)
	if look.corner then
		make("UICorner", { CornerRadius = look.corner }, node)
	end
	local colors = look.colors or GOLD
	make("UIGradient", {
		Rotation = if look.side then 0 else 90,
		Color = if look.side
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, colors[2]),
				ColorSequenceKeypoint.new(0.35, colors[1]),
				ColorSequenceKeypoint.new(1, colors[2]),
			})
			else ColorSequence.new(colors[1], colors[2]),
	}, node)
	if (look.stroke or 2.5) > 0 then
		make("UIStroke", { Color = GLYPH_EDGE, Thickness = look.stroke or 2.5 }, node)
	end
	if look.gloss then
		local gloss = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.08),
			Size = UDim2.fromScale(0.8, 0.3),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.45,
			ZIndex = z + 1,
		}, node)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, gloss)
		make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new(0, 1),
		}, gloss)
	end
	return node
end

local function twinkle(x: number, y: number, size: number)
	local star = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(size * 1.25, size * 1.25),
		BackgroundTransparency = 1,
		ZIndex = 40,
	}, glyph)
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	for k = 0, 1 do
		local ray = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = if k == 0 then UDim2.fromScale(0.16, 1) else UDim2.fromScale(1, 0.16),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 40,
		}, star)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ray)
		make("UIGradient", { Rotation = if k == 0 then 90 else 0, Transparency = fade }, ray)
	end
	local core = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.26, 0.26),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 41,
	}, star)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, core)
	local pulse = make("UIScale", { Scale = 0.55 }, star)
	TweenService:Create(pulse, TWINKLE, { Scale = 1.05 }):Play()
end

local function glyphText(parent: GuiObject, text: string, color: Color3, z: number)
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = UiKit.ArcadeFont,
		Text = text,
		TextColor3 = color,
		TextScaled = true,
		ZIndex = z,
	}, parent)
end

local ROUND = UDim.new(0.5, 0)

local function drawGlyph(kind: string, tint: Color3)
	glyph:ClearAllChildren()
	local tintColors = { tint:Lerp(Color3.new(1, 1, 1), 0.45), tint:Lerp(Color3.new(0, 0, 0), 0.35) }
	if kind == "Cash" then
		-- Two banknotes, the back one fanned out, with a gold $ coin on the front one.
		solid(0.5, 0.45, 0.88, 0.5, { colors = MINT, corner = UDim.new(0.1, 0), rotation = -9, z = 35 })
		local bill = solid(0.5, 0.55, 0.88, 0.5, { colors = MINT, corner = UDim.new(0.1, 0), gloss = true, z = 37 })
		local frame = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.86, 0.74),
			BackgroundTransparency = 1,
			ZIndex = 38,
		}, bill)
		make("UICorner", { CornerRadius = UDim.new(0.12, 0) }, frame)
		make("UIStroke", { Color = Color3.fromRGB(40, 120, 60), Thickness = 2 }, frame)
		local coin = solid(0.5, 0.55, 0.32, 0.32, { corner = ROUND, z = 39, shadow = false })
		glyphText(coin, "$", Color3.fromRGB(120, 70, 10), 40)
		twinkle(0.63, 0.41, 0.26)
	elseif kind == "Spin" then
		-- A little prize wheel: gold rim with bulbs, coloured face, spokes and a gold hub.
		solid(0.5, 0.5, 0.92, 0.92, { corner = ROUND, z = 35, stroke = 3 })
		local face = solid(0.5, 0.5, 0.72, 0.72, { colors = WHEEL_FACE, corner = ROUND, z = 37, shadow = false })
		for k = 0, 3 do
			local spoke = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.06, 0.94),
				Rotation = k * 45,
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = if k % 2 == 0 then 0.15 else 0.5,
				ZIndex = 38,
			}, face)
			make("UICorner", { CornerRadius = ROUND }, spoke)
		end
		for k = 0, 7 do
			local angle = math.rad(k * 45 + 22.5)
			local bulb = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + 0.41 * math.sin(angle), 0.5 - 0.41 * math.cos(angle)),
				Size = UDim2.fromScale(0.07, 0.07),
				BackgroundColor3 = if k % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(255, 120, 90),
				ZIndex = 37,
			}, glyph)
			make("UICorner", { CornerRadius = ROUND }, bulb)
		end
		solid(0.5, 0.5, 0.22, 0.22, { corner = ROUND, z = 39, gloss = true })
		twinkle(0.3, 0.26, 0.26)
	elseif kind == "Paint" then
		-- Spray can: chrome body with a rainbow label, a cap in the paint colour and a nozzle.
		local body = solid(0.5, 0.6, 0.46, 0.6, { colors = CHROME, side = true, corner = UDim.new(0.14, 0), z = 36 })
		local band = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.56),
			Size = UDim2.fromScale(1, 0.38),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 37,
		}, body)
		make("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 100)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 205, 60)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 210, 255)),
			}),
		}, band)
		solid(0.5, 0.27, 0.36, 0.08, { colors = CHROME, corner = UDim.new(0.4, 0), z = 36, shadow = false })
		solid(0.5, 0.17, 0.28, 0.14, {
			colors = { Color3.fromRGB(255, 120, 140), Color3.fromRGB(200, 30, 70) },
			corner = UDim.new(0.25, 0),
			gloss = true,
			z = 37,
		})
		solid(0.5, 0.07, 0.1, 0.07, { colors = CHROME, corner = UDim.new(0.3, 0), z = 36, stroke = 2 })
		twinkle(0.36, 0.44, 0.24)
	elseif kind == "Nitro" then
		-- Nitro bottle: side-lit tank in the prize colour, chrome neck and valve, N2O label.
		local tank = solid(0.5, 0.6, 0.44, 0.64, { colors = tintColors, side = true, corner = ROUND, z = 36 })
		local tag = solid(0.5, 0.5, 1, 0.3, { colors = CHROME, z = 37, shadow = false, stroke = 0, parent = tank })
		glyphText(tag, "N2O", GLYPH_EDGE, 38)
		solid(0.5, 0.22, 0.16, 0.1, { colors = CHROME, side = true, z = 35, shadow = false, stroke = 2 })
		solid(0.5, 0.13, 0.36, 0.08, { colors = CHROME, corner = UDim.new(0.4, 0), gloss = true, z = 37 })
		twinkle(0.38, 0.4, 0.24)
	elseif kind == "Key" then
		-- Gold key on a diagonal: round bow with a hole, shaft and two teeth, centred as a whole.
		local key = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.96, 0.96),
			Rotation = -45,
			BackgroundTransparency = 1,
			ZIndex = 35,
		}, glyph)
		solid(0.68, 0.5, 0.58, 0.13, { corner = UDim.new(0.3, 0), z = 36, parent = key })
		solid(0.82, 0.62, 0.08, 0.14, { z = 36, parent = key, shadow = false })
		solid(0.93, 0.63, 0.08, 0.16, { z = 36, parent = key, shadow = false })
		local bow = solid(0.24, 0.5, 0.44, 0.44, { corner = ROUND, gloss = true, z = 38, parent = key })
		local hole = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.36, 0.36),
			BackgroundColor3 = tint,
			ZIndex = 40,
		}, bow)
		make("UICorner", { CornerRadius = ROUND }, hole)
		make("UIStroke", { Color = GLYPH_EDGE, Thickness = 2.5 }, hole)
		twinkle(0.28, 0.6, 0.24)
	else
		local star = solid(0.5, 0.5, 0.7, 0.7, { corner = ROUND, gloss = true })
		glyphText(star, "★", Color3.fromRGB(120, 70, 10), 38)
		twinkle(0.68, 0.3, 0.24)
	end
end

local revealTitle = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.04),
	Size = UDim2.new(0.8, 0, 0, 40),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	Text = "YOU WON!",
	TextColor3 = C.Accent,
	TextScaled = true,
	ZIndex = 34,
}, reveal)
make("UIStroke", { Color = C.Ink, Thickness = 3 }, revealTitle)
local prize = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.6),
	Size = UDim2.new(0.86, 0, 0, 64),
	BackgroundTransparency = 1,
	FontFace = UiKit.ArcadeFont,
	Text = "",
	TextColor3 = Color3.new(1, 1, 1),
	TextScaled = true,
	ZIndex = 34,
}, reveal)
make("UIStroke", { Color = C.Ink, Thickness = 3 }, prize)
local prizePop = make("UIScale", { Scale = 0 }, prize)
local collect = UiKit.Button({
	Name = "Collect",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -22),
	Size = UDim2.fromOffset(260, 58),
	BackgroundColor3 = C.Accent,
	TextColor3 = C.Ink,
	Text = "COLLECT",
	ZIndex = 35,
})
collect.Parent = reveal
local collected = Instance.new("BindableEvent")
local raysTurning: Tween? = nil

local function showReveal(slice: { [string]: any }, text: string)
	medal.BackgroundColor3 = rgb(slice.color)
	medalRing.Color = rgb(slice.color):Lerp(Color3.new(1, 1, 1), 0.55)
	drawGlyph(slice.kind, rgb(slice.color))
	prize.Text = text
	prize.TextColor3 = rgb(slice.color):Lerp(Color3.new(1, 1, 1), 0.35)
	for _, ray in rays:GetChildren() do
		if ray:IsA("Frame") then
			ray.BackgroundColor3 = rgb(slice.color):Lerp(Color3.new(1, 1, 1), 0.5)
		end
	end
	reveal.BackgroundTransparency = 1
	reveal.Visible = true
	collect.Visible = false
	medalPop.Scale = 0
	prizePop.Scale = 0
	TweenService:Create(reveal, TweenInfo.new(0.25), { BackgroundTransparency = 0.12 }):Play()
	rays.Rotation = 0
	raysTurning = TweenService:Create(rays, TweenInfo.new(14, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), {
		Rotation = 360,
	});
	(raysTurning :: Tween):Play()
	task.wait(0.15)
	UiKit.PlaySound("Open", 1.1)
	TweenService:Create(medalPop, REVEAL_IN, { Scale = 1 }):Play()
	task.wait(0.3)
	UiKit.PlaySound("Confirm", 1.2)
	TweenService:Create(prizePop, REVEAL_IN, { Scale = 1 }):Play()
	UiKit.Burst(medal, rgb(slice.color), 2.5)
	task.wait(0.45)
	collect.Visible = true
	-- The medallion keeps bobbing gently until the prize is collected.
	task.spawn(function()
		local t = 0
		while reveal.Visible do
			t += task.wait()
			medal.Rotation = math.sin(t * 2.4) * 6
		end
		medal.Rotation = 0
	end)
end

collect.Activated:Connect(function()
	if not reveal.Visible then
		return
	end
	UiKit.Burst(collect, C.Accent, 1.5)
	TweenService:Create(medalPop, TweenInfo.new(0.2), { Scale = 0 }):Play()
	TweenService:Create(prizePop, TweenInfo.new(0.2), { Scale = 0 }):Play()
	local fade = TweenService:Create(reveal, TweenInfo.new(0.25), { BackgroundTransparency = 1 })
	fade:Play()
	collect.Visible = false
	fade.Completed:Wait()
	if raysTurning then
		raysTurning:Cancel()
	end
	reveal.Visible = false
	collected:Fire()
end)

local pointerFlick = TweenService:Create(pointer, FLICK, { Rotation = 45 })

local function spin()
	if spinning or spins <= 0 then
		return
	end
	spinning = true
	spinButton.Active = false
	spinButton.Text = "SPINNING..."
	closeButton.Active = false
	result.Text = ""
	local ok, reply = pcall(wheelRemote.InvokeServer, wheelRemote, "Spin")
	if not ok or typeof(reply) ~= "table" or not reply.ok then
		spinning = false
		closeButton.Active = true
		result.Text = if ok and typeof(reply) == "table" and reply.message then reply.message else "Try again"
		if ok and typeof(reply) == "table" and typeof(reply.spins) == "number" then
			spins = reply.spins
		end
		refresh()
		return
	end
	local index: number = reply.index
	-- Land the middle of the slice under the pointer, a little off-centre, after 6 turns.
	local centre = (index - 0.5) * STEP
	local jitter = (math.random() - 0.5) * STEP * 0.7
	local base = rotation + 360 * 6
	local target = base + ((-centre + jitter - base) % 360)
	local value = Instance.new("NumberValue")
	value.Value = rotation
	local start = rotation
	local lastSlice = math.floor((-rotation % 360) / STEP)
	local lights = 0
	value.Changed:Connect(function(v)
		disc.Rotation = v
		-- Tick each time a peg passes the pointer: the pointer flicks back and springs, and
		-- the tick climbs in pitch as the wheel slows (most of the turn is done).
		local under = math.floor((-v % 360) / STEP)
		if under ~= lastSlice then
			lastSlice = under
			local done = math.clamp((v - start) / math.max(target - start, 1), 0, 1)
			UiKit.PlaySound("Tick", 0.9 + done * 0.55)
			pointer.Rotation = 45 - 22
			pointerFlick:Play()
			lights += 1
			chase(lights)
		end
	end)
	-- Wind-up: the wheel pulls back a few degrees before it lets go.
	UiKit.PlaySound("Open", 0.8)
	TweenService:Create(value, WIND_UP, { Value = rotation + 9 }):Play()
	task.wait(WIND_UP.Time)
	-- The long spin, overshooting the prize slightly, then rocking back onto it.
	local tween = TweenService:Create(value, SPIN_INFO, { Value = target - OVERSHOOT })
	tween:Play()
	tween.Completed:Wait()
	local settle = TweenService:Create(value, SETTLE, { Value = target })
	settle:Play()
	settle.Completed:Wait()
	value:Destroy()
	rotation = target % 360
	disc.Rotation = rotation
	blink(false)

	-- Prize.
	local slice = slices[index]
	spins = reply.spins or 0
	resetAt = os.clock() + (reply.secondsLeft or 0)
	local won = if slice.kind == "Cash" then UiKit.FormatCash(slice.amount) else tostring(reply.text)
	result.Text = `YOU WON\n{won}!`
	result.TextColor3 = rgb(slice.color)
	resultPop.Scale = 0.4
	TweenService:Create(resultPop, POP, { Scale = 1 }):Play()
	-- Big prizes (jackpot cash, Midnight Box key, an extra spin) get the full show.
	local big = slice.weight <= 3 or slice.kind == "Spin"
	sound(0.45, 1.2)
	task.delay(0.12, sound, 0.45, 1.5)
	task.delay(0.24, sound, 0.45, 1.8)
	UiKit.PlaySound("Flash")
	if big then
		UiKit.PlaySound("Win")
	end
	flash(if big then 1 else 0.6)
	confetti(rgb(slice.color), if big then 90 else 45)
	UiKit.Burst(result, rgb(slice.color), if big then 3 else 2)
	local label = labels[index]
	for k = 1, if big then 10 else 6 do
		if label then
			label.TextTransparency = if k % 2 == 1 then 0.7 else 0
		end
		blink(k % 2 == 0)
		task.wait(0.12)
	end
	if label then
		label.TextTransparency = 0
	end
	blink(false)
	-- The reveal card, then back to the wheel once the prize is collected.
	showReveal(slice, string.upper(won))
	collected.Event:Wait()
	spinning = false
	closeButton.Active = true
	refresh()
end

spinButton.Activated:Connect(spin)
closeButton.Activated:Connect(close)
menuButton.Activated:Connect(open)

gui.Parent = player:WaitForChild("PlayerGui")
refresh()
if spins > 0 then
	open()
end

-- Countdown and the 00:00 UTC rollover; only ticks while the wheel is on screen or a new
-- day is due.
task.spawn(function()
	while true do
		task.wait(1)
		if os.clock() >= resetAt then
			newDay()
		elseif gui.Enabled then
			refresh()
		end
	end
end)
