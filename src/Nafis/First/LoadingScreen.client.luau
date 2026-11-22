--!strict
-- Loading screen (ReplicatedFirst, runs before anything else): replaces Roblox's default one.
-- A night-city scene (skyline layers drifting by, lit windows, a road with lane dashes and
-- speed lines) with a car silhouette cruising through it, the UNTITLED / HIGHWAY logo, a real
-- progress bar and rotating tips. Progress has three phases:
--   1. the game itself (game.Loaded),
--   2. the game's models and sounds (ContentProvider.PreloadAsync in chunks, time-capped),
--   3. the world: the server's map build (workspace.Abdur "MapReady") and streaming in the
--      spots the menu opens on (RequestStreamAroundAsync).
-- Once the essentials are in, a SKIP button lets the player go straight to the menu. At the
-- end it fades out and sets the LocalPlayer attribute "Loaded" so Client/MainMenu takes over.
-- Layout: a 16:9 canvas (1920 x 1080 design px) centred on screen, background layers full
-- screen; minimum text sizes keep it readable on phones.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
ReplicatedFirst:RemoveDefaultLoadingScreen()

local SKY_TOP = Color3.fromRGB(34, 18, 52)
local SKY_BOTTOM = Color3.fromRGB(8, 8, 16)
local ACCENT_A = Color3.fromRGB(255, 90, 46) -- the menu's PLAY gradient
local ACCENT_B = Color3.fromRGB(255, 176, 61)
local WHITE = Color3.new(1, 1, 1)
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local CANVAS = Vector2.new(1920, 1080)
local COMPACT = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local TIPS = {
	"Cut close past traffic for NEAR MISS points.",
	"Hold Shift through a bend to drift.",
	"Space pulls the handbrake for tight turns.",
	"Hold N for nitro. Near misses and drifts refill it.",
	"Smash lamp posts and hit the yellow ramps on the shoulder.",
	"Lose the cops by getting out of sight. The tunnel helps.",
	"Hit a fuel pump. Then keep driving.",
	"The beltway loops all the way round the city. Exits take you downtown.",
	"Fuel stations are safe zones: the cops can't touch you there.",
}
if COMPACT then
	TIPS[2] = "Hold DRIFT through a bend to slide."
	TIPS[4] = "Hold NITRO for a boost. Near misses and drifts refill it."
end

local function px(x: number, y: number): UDim2
	return UDim2.fromScale(x / CANVAS.X, y / CANVAS.Y)
end

local function font(weight: Enum.FontWeight, italic: boolean?): Font
	return Font.new(MONTSERRAT, weight, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
end

local function frame(parent: Instance, color: Color3, position: UDim2, size: UDim2, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BackgroundTransparency = alpha or 0
	f.BorderSizePixel = 0
	f.Position = position
	f.Size = size
	f.Parent = parent
	return f
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function label(parent: Instance, text: string, position: UDim2, size: UDim2, weight: Enum.FontWeight): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = position
	l.Size = size
	l.FontFace = font(weight)
	l.Text = text
	l.TextColor3 = WHITE
	l.TextScaled = true
	l.Parent = parent
	return l
end

local function minText(l: GuiObject, min: number)
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize = min
	c.Parent = l
end

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false

local back = frame(gui, WHITE, UDim2.new(), UDim2.fromScale(1, 1))
local sky = Instance.new("UIGradient")
sky.Color = ColorSequence.new(SKY_TOP, SKY_BOTTOM)
sky.Rotation = 90
sky.Parent = back

-- Background -------------------------------------------------------------------------

local random = Random.new(7)
-- A big soft glow on the horizon (the city's light in the haze).
local glow = frame(back, ACCENT_A, UDim2.fromScale(-0.1, 0.42), UDim2.fromScale(1.2, 0.4), 0)
local glowFade = Instance.new("UIGradient")
glowFade.Rotation = 90
glowFade.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.6, 0.78),
	NumberSequenceKeypoint.new(1, 1),
})
glowFade.Parent = glow

-- Skyline layers: two copies side by side scroll left and wrap, far layer slower.
type Layer = { holder: Frame, speed: number }
local layers: { Layer } = {}
local windows: { Frame } = {}
local function skyline(color: Color3, top: number, minH: number, maxH: number, speed: number, lit: number)
	local holder = frame(back, color, UDim2.fromScale(0, top), UDim2.fromScale(2, 1 - top), 1)
	for copy = 0, 1 do
		local rng = Random.new(math.floor(top * 1000)) -- same seed: both copies match at the seam
		local x = 0
		while x < 1 do
			local w = rng:NextNumber(0.025, 0.06)
			local h = rng:NextNumber(minH, maxH)
			local building =
				frame(holder, color, UDim2.fromScale((x + copy) / 2, 0.62 - h), UDim2.fromScale(w / 2, h + 0.4))
			if rng:NextNumber() < 0.25 then -- an antenna now and then
				frame(building, color, UDim2.fromScale(0.45, -0.08), UDim2.fromScale(0.08, 0.08))
			end
			-- Lit windows: a few warm dots per building.
			for _ = 1, math.floor(h * lit) do
				local win = frame(
					building,
					Color3.fromRGB(255, 214, 140),
					UDim2.fromScale(rng:NextNumber(0.1, 0.8), rng:NextNumber(0.04, 0.5)),
					UDim2.fromScale(0.1, 0.012),
					rng:NextNumber(0.1, 0.6)
				)
				table.insert(windows, win)
			end
			x += w + rng:NextNumber(0.002, 0.012)
		end
	end
	table.insert(layers, { holder = holder, speed = speed })
end
skyline(Color3.fromRGB(30, 22, 48), 0.36, 0.08, 0.24, 0.006, 40)
skyline(Color3.fromRGB(16, 14, 28), 0.42, 0.06, 0.2, 0.014, 60)

-- The road: asphalt band, an edge line and lane dashes that rush by.
local road = frame(back, Color3.fromRGB(12, 12, 20), UDim2.fromScale(0, 0.78), UDim2.fromScale(1, 0.22))
frame(road, ACCENT_A, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.012), 0.3)
local dashes = frame(road, WHITE, UDim2.fromScale(0, 0.42), UDim2.fromScale(2, 0.03), 1)
for i = 0, 15 do
	frame(dashes, WHITE, UDim2.fromScale(i / 16, 0), UDim2.fromScale(1 / 40, 1), 0.35)
end

-- Speed lines: thin streaks racing past at random heights.
type Streak = { f: Frame, speed: number }
local streaks: { Streak } = {}
for _ = 1, 22 do
	local f = frame(
		back,
		if random:NextNumber() < 0.3 then ACCENT_B else WHITE,
		UDim2.fromScale(random:NextNumber(0, 1.2), random:NextNumber(0.5, 0.95)),
		UDim2.fromScale(random:NextNumber(0.05, 0.2), 0.003),
		0
	)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new(1, 0.55)
	fade.Parent = f
	table.insert(streaks, { f = f, speed = random:NextNumber(1.2, 2.6) })
end

-- Canvas: logo, car, progress ------------------------------------------------------------

local canvas = Instance.new("Frame")
canvas.BackgroundTransparency = 1
canvas.AnchorPoint = Vector2.new(0.5, 0.5)
canvas.Position = UDim2.fromScale(0.5, 0.5)
canvas.Size = UDim2.fromScale(1, 1)
canvas.Parent = back
local ratio = Instance.new("UIAspectRatioConstraint")
ratio.AspectRatio = CANVAS.X / CANVAS.Y
ratio.Parent = canvas

-- Logo (matches Client/MainMenu: Montserrat Heavy italic, HIGHWAY in the accent gradient).
local logoTop = label(canvas, "UNTITLED", px(460, 150), px(1000, 150), Enum.FontWeight.Heavy)
logoTop.FontFace = font(Enum.FontWeight.Heavy, true)
local logoBottom = label(canvas, "HIGHWAY", px(460, 285), px(1000, 150), Enum.FontWeight.Heavy)
logoBottom.FontFace = font(Enum.FontWeight.Heavy, true)
local logoGradient = Instance.new("UIGradient")
logoGradient.Color = ColorSequence.new(ACCENT_A, ACCENT_B)
logoGradient.Parent = logoBottom
local logoStroke = Instance.new("UIStroke")
logoStroke.Color = Color3.fromRGB(60, 20, 30)
logoStroke.Thickness = 2
logoStroke.Transparency = 0.4
logoStroke.Parent = logoBottom

-- Car silhouette, driving right (the world scrolls left). Dark body with a neon outline.
local car = frame(canvas, WHITE, px(780, 670), px(360, 130), 1)
local CAR = Color3.fromRGB(14, 12, 22)
local function carPart(x: number, y: number, w: number, h: number, radius: number, z: number): Frame
	local f = frame(car, CAR, UDim2.fromScale(x, y), UDim2.fromScale(w, h))
	f.ZIndex = z
	corner(f, UDim.new(radius, 0))
	local stroke = Instance.new("UIStroke")
	stroke.Color = ACCENT_A
	stroke.Thickness = 2
	stroke.Transparency = 0.15
	stroke.Parent = f
	return f
end
carPart(0.27, 0.12, 0.42, 0.42, 0.45, 2) -- cabin
local body = carPart(0, 0.4, 1, 0.34, 0.35, 3)
frame(body, Color3.fromRGB(120, 200, 255), UDim2.fromScale(0.36, -0.62), UDim2.fromScale(0.13, 0.42), 0.55).ZIndex = 3
frame(body, Color3.fromRGB(120, 200, 255), UDim2.fromScale(0.52, -0.62), UDim2.fromScale(0.13, 0.42), 0.55).ZIndex = 3
local tail = frame(body, Color3.fromRGB(255, 40, 60), UDim2.fromScale(-0.01, 0.2), UDim2.fromScale(0.04, 0.32))
tail.ZIndex = 4
corner(tail, UDim.new(0.4, 0))
local head = frame(body, Color3.fromRGB(255, 244, 210), UDim2.fromScale(0.96, 0.18), UDim2.fromScale(0.04, 0.28))
head.ZIndex = 4
corner(head, UDim.new(0.4, 0))
-- Headlight beam.
local beam = frame(car, Color3.fromRGB(255, 240, 200), UDim2.fromScale(1, 0.38), UDim2.fromScale(0.9, 0.34), 0)
local beamFade = Instance.new("UIGradient")
beamFade.Transparency = NumberSequence.new(0.55, 1)
beamFade.Parent = beam
-- Wheels with a spinning spoke.
local spokes: { Frame } = {}
for _, x in { 0.13, 0.71 } do
	local wheel = frame(car, Color3.fromRGB(8, 8, 12), UDim2.fromScale(x, 0.55), UDim2.fromScale(0.16, 0.44))
	wheel.ZIndex = 5
	corner(wheel, UDim.new(0.5, 0))
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = wheel
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(190, 190, 205)
	rim.Thickness = 2
	rim.Parent = wheel
	local spoke = frame(wheel, Color3.fromRGB(190, 190, 205), UDim2.fromScale(0.1, 0.45), UDim2.fromScale(0.8, 0.1))
	spoke.ZIndex = 6
	table.insert(spokes, spoke)
end

-- Progress bar with a glowing head, the phase and the percentage.
local track = frame(canvas, WHITE, px(560, 880), px(800, 10), 0.85)
corner(track, UDim.new(1, 0))
local fill = frame(track, WHITE, UDim2.new(), UDim2.fromScale(0, 1))
corner(fill, UDim.new(1, 0))
local fillGradient = Instance.new("UIGradient")
fillGradient.Color = ColorSequence.new(ACCENT_A, ACCENT_B)
fillGradient.Parent = fill
local status = label(canvas, "Starting the engine", px(560, 840), px(560, 30), Enum.FontWeight.SemiBold)
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextTransparency = 0.2
minText(status, 11)
local percent = label(canvas, "0%", px(1160, 836), px(200, 36), Enum.FontWeight.ExtraBold)
percent.TextXAlignment = Enum.TextXAlignment.Right
minText(percent, 12)

-- Tip line: a TIP chip and the text.
local chip = label(canvas, "TIP", px(560, 920), px(70, 32), Enum.FontWeight.ExtraBold)
chip.BackgroundColor3 = ACCENT_A
chip.BackgroundTransparency = 0
chip.TextColor3 = Color3.fromRGB(26, 16, 32)
corner(chip, UDim.new(0, 6))
minText(chip, 10)
local tip = label(canvas, TIPS[math.random(1, #TIPS)], px(645, 920), px(715, 32), Enum.FontWeight.Medium)
tip.TextXAlignment = Enum.TextXAlignment.Left
tip.TextTransparency = 0.15
minText(tip, 11)

-- SKIP (shows once the essentials are in).
local skip = Instance.new("TextButton")
skip.Position = px(1600, 960)
skip.Size = px(250, 70)
skip.BackgroundColor3 = WHITE
skip.BackgroundTransparency = 0.88
skip.FontFace = font(Enum.FontWeight.ExtraBold)
skip.Text = "SKIP  ›"
skip.TextColor3 = WHITE
skip.TextScaled = true
skip.Visible = false
skip.Parent = canvas
corner(skip, UDim.new(0, 14))
local skipStroke = Instance.new("UIStroke")
skipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
skipStroke.Color = WHITE
skipStroke.Transparency = 0.6
skipStroke.Parent = skip
local skipPad = Instance.new("UIPadding")
skipPad.PaddingTop = UDim.new(0.22, 0)
skipPad.PaddingBottom = UDim.new(0.22, 0)
skipPad.Parent = skip
minText(skip, 12)

gui.Parent = player:WaitForChild("PlayerGui")

-- Animation ----------------------------------------------------------------------------

local scroll = 0
local animation = RunService.RenderStepped:Connect(function(dt)
	scroll += dt
	for _, layer in layers do
		local x = -((scroll * layer.speed) % 1)
		layer.holder.Position = UDim2.fromScale(x, layer.holder.Position.Y.Scale)
	end
	dashes.Position = UDim2.fromScale(-((scroll * 0.9) % 0.125), 0.42)
	for _, streak in streaks do
		local p = streak.f.Position
		local x = p.X.Scale - streak.speed * dt
		if x < -0.25 then
			x = 1 + random:NextNumber(0, 0.3)
		end
		streak.f.Position = UDim2.fromScale(x, p.Y.Scale)
	end
	-- Car: gentle bob and sway, spinning wheels, breathing glow.
	car.Position = px(780 + math.sin(scroll * 0.7) * 30, 670 + math.sin(scroll * 9) * 1.5)
	for _, spoke in spokes do
		spoke.Rotation = (scroll * 900) % 360
	end
	glowFade.Offset = Vector2.new(0, math.sin(scroll * 0.5) * 0.04)
	logoGradient.Offset = Vector2.new(math.sin(scroll * 0.8) * 0.15, 0)
end)

-- Windows twinkle now and then.
task.spawn(function()
	while gui.Parent do
		task.wait(0.15)
		local win = windows[random:NextInteger(1, math.max(#windows, 1))]
		if win then
			win.BackgroundTransparency = if win.BackgroundTransparency < 0.5 then 0.85 else random:NextNumber(0.05, 0.4)
		end
	end
end)

-- Tips crossfade every few seconds.
task.spawn(function()
	local index = table.find(TIPS, tip.Text) or 1
	while gui.Parent do
		task.wait(4.5)
		if not gui.Parent then
			break
		end
		TweenService:Create(tip, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		task.wait(0.3)
		index = index % #TIPS + 1
		tip.Text = TIPS[index]
		TweenService:Create(tip, TweenInfo.new(0.3), { TextTransparency = 0.15 }):Play()
	end
end)

-- Progress -----------------------------------------------------------------------------

local shown = 0
local function setProgress(fraction: number, phase: string?)
	fraction = math.clamp(fraction, shown, 1) -- never goes backwards
	shown = fraction
	TweenService:Create(fill, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(fraction, 1) }):Play()
	percent.Text = `{math.floor(fraction * 100)}%`
	if phase then
		status.Text = phase
	end
end

local skipped = false
skip.MouseButton1Click:Connect(function()
	skipped = true
end)
local function allowSkip()
	if not skip.Visible then
		skip.Visible = true
		skip.TextTransparency = 1
		TweenService:Create(skip, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
	end
end

-- 1. The game.
setProgress(0.02, "Starting the engine")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
setProgress(0.12, "Loading cars & sounds")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- 2. Models and sounds.
local list: { Instance } = {}
local assets = ReplicatedStorage:WaitForChild("Assets", 15)
if assets then
	for _, d in assets:GetDescendants() do
		if d:IsA("MeshPart") or d:IsA("Sound") or d:IsA("Decal") or d:IsA("Texture") then
			table.insert(list, d)
		end
	end
end
local function addId(id: any)
	if type(id) == "string" and id ~= "" then
		local sound = Instance.new("Sound")
		sound.SoundId = id
		table.insert(list, sound)
	end
end
local function addAll(value: any)
	if type(value) == "table" then
		for _, v in value do
			addAll(v)
		end
	else
		addId(value)
	end
end
-- The recorded engine sets, flame shots and driving sounds (CarConfig) live only as ids,
-- so preload them through throwaway Sound objects: no "Timeout" on the first rev.
local nafisShared = ReplicatedStorage:WaitForChild("Nafis", 15)
local configModule = nafisShared and nafisShared:WaitForChild("CarConfig", 15)
if configModule and configModule:IsA("ModuleScript") then
	local ok, CarConfig = pcall(require, configModule)
	if ok then
		addAll(CarConfig.EngineSamples)
		addAll(CarConfig.FlameShot)
		addAll(CarConfig.DrivingSounds or {})
	end
end
-- Recorded police lines (Shared/PoliceVoices): the first megaphone call lands on time.
local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
local voices = sharedFolder and sharedFolder:FindFirstChild("PoliceVoices")
if voices and voices:IsA("ModuleScript") then
	local ok, PoliceVoices = pcall(require, voices)
	if ok then
		addAll(PoliceVoices.Lines)
	end
end

local CHUNK = 20
local CHUNK_TIMEOUT = 4
local TOTAL_TIMEOUT = 25
local preloadStart = os.clock()
local done = 0
task.delay(6, allowSkip) -- a slow connection can always get through
for i = 1, #list, CHUNK do
	if skipped then
		break
	end
	local chunk = table.move(list, i, math.min(i + CHUNK - 1, #list), 1, {})
	-- An asset the account can't load (e.g. private audio in a collaborator's Studio) makes
	-- PreloadAsync hang until it times out, so each chunk gets at most CHUNK_TIMEOUT seconds
	-- and the whole preload at most TOTAL_TIMEOUT: loading never sticks on one bad asset.
	local finished = false
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, chunk)
		finished = true
	end)
	local started = os.clock()
	while not finished and not skipped and os.clock() - started < CHUNK_TIMEOUT do
		task.wait(0.1)
	end
	done += #chunk
	if os.clock() - preloadStart > TOTAL_TIMEOUT then
		break
	end
	setProgress(0.12 + 0.58 * done / math.max(#list, 1))
end
setProgress(0.7, "Building the city")
allowSkip()

-- 3. The world: the server's map build, then stream in where the menu opens.
local abdur = workspace:WaitForChild("Abdur", 10)
local buildStart = os.clock()
while not skipped and abdur and not abdur:GetAttribute("MapReady") and os.clock() - buildStart < 30 do
	-- creep toward 0.88 while the server builds (it logs ~10 s on a fresh server)
	setProgress(0.7 + 0.18 * (1 - math.exp(-(os.clock() - buildStart) / 6)))
	task.wait(0.2)
end
if not skipped and workspace.StreamingEnabled then
	setProgress(0.9, "Streaming the world")
	local spots: { Vector3 } = {}
	local abdurShared = ReplicatedStorage:FindFirstChild("Abdur")
	local planModule = abdurShared and abdurShared:FindFirstChild("MapPlan")
	if planModule and planModule:IsA("ModuleScript") then
		local ok, MapPlan = pcall(require, planModule)
		if ok and MapPlan.Centre then
			-- Client/MenuBackdrop's first shot: the downtown skyline (MapPlan frame: z = -a).
			table.insert(spots, Vector3.new(MapPlan.Centre.x, 0, -MapPlan.Centre.a))
		end
	end
	for n, spot in spots do
		if skipped then
			break
		end
		local finished = false
		task.spawn(function()
			-- Server/Menu points this player's ReplicationFocus here (the menu's first shot), so the
			-- whole streaming radius comes in, not just the 64-stud minimum.
			local remotes = ReplicatedStorage:FindFirstChild("Nafis")
				and ReplicatedStorage.Nafis:FindFirstChild("Remotes")
			local menu = remotes and remotes:WaitForChild("Nafis_Menu", 5)
			if menu and menu:IsA("RemoteEvent") then
				menu:FireServer("Focus", spot)
			end
			pcall(player.RequestStreamAroundAsync, player, spot, 8)
			task.wait(1.5) -- the rest of the radius arrives over the next moments
			finished = true
		end)
		local started = os.clock()
		while not finished and not skipped and os.clock() - started < 8 do
			task.wait(0.1)
		end
		setProgress(0.9 + 0.08 * n / #spots)
	end
end
setProgress(1, "Ready")
skip.Visible = false
task.wait(0.35)

-- Hand over to the menu: everything fades out together.
player:SetAttribute("Loaded", true)
local fade = TweenInfo.new(0.7, Enum.EasingStyle.Sine)
TweenService:Create(back, fade, { BackgroundTransparency = 1 }):Play()
for _, d in back:GetDescendants() do
	if d:IsA("TextLabel") or d:IsA("TextButton") then
		TweenService:Create(d, fade, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	elseif d:IsA("UIStroke") then
		TweenService:Create(d, fade, { Transparency = 1 }):Play()
	elseif d:IsA("Frame") then
		TweenService:Create(d, fade, { BackgroundTransparency = 1 }):Play()
	end
end
task.wait(0.8)
animation:Disconnect()
gui:Destroy()
