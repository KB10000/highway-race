--!strict
-- Small UI helpers shared by Abdur's client panels (labels, buttons, money formatting) and
-- the shared menu-button bar (GARAGE / TOP / SETTINGS / HOW TO).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local SpinArt = require(script.Parent:WaitForChild("SpinArt"))

local UiKit = {}

-- Modern, clean type for every panel (Builder Sans). Callers may still pass Font = ... for
-- a title or a monospace line.
UiKit.Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
UiKit.BoldFont = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
-- Arcade face for buttons and panel titles (Roblox built-in Fredoka One). One constant, so
-- the whole kit can swap to another face in one line. See docs/ui-arcade-rules.md.
-- 2026-12-22: Montserrat heavy italic (was Fredoka One), the lettering of Client/ArcadeKit.
UiKit.ArcadeFont = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)

-- Touch-first device (phone / tablet without a keyboard): layouts switch to compact spots
-- that keep clear of the thumbstick (bottom-left) and Nafis's touch buttons (bottom-right).
function UiKit.IsCompact(): boolean
	-- Studio tests: workspace attribute DevCompact shows the phone layout on a PC.
	if RunService:IsStudio() and workspace:GetAttribute("DevCompact") == true then
		return true
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- Arcade palette (Figma "Highway Race – Arcade UI", docs/ui-arcade-rules.md): deep night
-- purple panels, ink outlines, and bright yellow / pink / cyan / lime accents.
UiKit.Colors = {
	Panel = Color3.fromRGB(20, 17, 40),
	Row = Color3.fromRGB(36, 32, 66),
	RowHighlight = Color3.fromRGB(70, 56, 12),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(169, 163, 201),
	Accent = Color3.fromRGB(255, 214, 10),
	Good = Color3.fromRGB(46, 184, 84),
	Bad = Color3.fromRGB(255, 69, 69),
	Ink = Color3.fromRGB(10, 8, 20),
	Pink = Color3.fromRGB(255, 61, 139),
	Cyan = Color3.fromRGB(46, 230, 255),
	Lime = Color3.fromRGB(124, 255, 79),
}

-- 1234567 -> "1,234,567"
function UiKit.FormatNumber(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return if n < 0 then "-" .. formatted else formatted
end

function UiKit.FormatCash(n: number): string
	return "$" .. UiKit.FormatNumber(n)
end

function UiKit.Corner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

-- Soft drop shadow under any GuiObject: a rounded black sibling a few pixels lower that
-- follows the target's real on-screen box (so UISizeConstraints and moves are respected).
-- Updates only when the target moves / resizes / shows, never per frame.
function UiKit.DropShadow(target: GuiObject, radius: number?, offset: number?): Frame
	local parent = target.Parent :: any
	assert(parent and parent:IsA("GuiBase2d"), "UiKit.DropShadow: parent the target first")
	local drop = offset or 3
	local shadow = Instance.new("Frame")
	shadow.Name = target.Name .. "Shadow"
	shadow.BackgroundColor3 = Color3.new(0, 0, 0)
	shadow.BackgroundTransparency = 0.6
	shadow.BorderSizePixel = 0
	shadow.Active = false
	if target.ZIndex < 2 then
		target.ZIndex = 2
	end
	shadow.ZIndex = target.ZIndex - 1
	UiKit.Corner(shadow, (radius or 8) + 2)
	local function sync()
		local origin = parent.AbsolutePosition
		local pos = target.AbsolutePosition - origin
		shadow.Position = UDim2.fromOffset(pos.X - 1, pos.Y + drop)
		shadow.Size = UDim2.fromOffset(target.AbsoluteSize.X + 2, target.AbsoluteSize.Y + 1)
		shadow.Visible = target.Visible
	end
	sync()
	target:GetPropertyChangedSignal("AbsolutePosition"):Connect(sync)
	target:GetPropertyChangedSignal("AbsoluteSize"):Connect(sync)
	target:GetPropertyChangedSignal("Visible"):Connect(sync)
	parent:GetPropertyChangedSignal("AbsolutePosition"):Connect(sync)
	shadow.Parent = parent
	return shadow
end

-- Glass panel look shared by the HUD: dark fill with a faint top-to-bottom sheen and a
-- hairline light edge.
function UiKit.Glass(panel: GuiObject, radius: number)
	UiKit.Corner(panel, radius)
	local sheen = Instance.new("UIGradient")
	sheen.Name = "Sheen"
	sheen.Rotation = 90
	sheen.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 165))
	sheen.Parent = panel
	local edge = Instance.new("UIStroke")
	edge.Name = "Edge"
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	-- Arcade chip edge: a solid ink outline, so HUD pieces read against a bright sky too.
	edge.Color = UiKit.Colors.Ink
	edge.Transparency = 0.15
	edge.Thickness = 2
	edge.Parent = panel
end

-- Glint: a soft diagonal band of light that sweeps across `target` (under its children, so
-- it never covers text or eats clicks). Auto sweeps repeat every few seconds while the
-- target is on screen; otherwise call the returned function (e.g. on hover).
local autoShines: { { frame: Frame, target: GuiObject } } = {}
local shineLoop = false
local SHINE_INFO = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
function UiKit.Shine(target: GuiObject, radius: number, auto: boolean?): () -> ()
	local frame = Instance.new("Frame")
	frame.Name = "Shine"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.ZIndex = 0 -- under the target's own children
	UiKit.Corner(frame, radius)
	local band = Instance.new("UIGradient")
	band.Rotation = 22
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.8),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	band.Offset = Vector2.new(-1, 0)
	band.Parent = frame
	frame.Parent = target
	local function sweep()
		band.Offset = Vector2.new(-1, 0)
		TweenService:Create(band, SHINE_INFO, { Offset = Vector2.new(1, 0) }):Play()
	end
	if auto then
		table.insert(autoShines, { frame = frame, target = target })
		if not shineLoop then
			shineLoop = true
			task.spawn(function()
				while true do
					task.wait(4.5)
					for i = #autoShines, 1, -1 do
						local entry = autoShines[i]
						if not entry.frame.Parent then
							table.remove(autoShines, i)
						elseif entry.target.Visible then
							local gradient = entry.frame:FindFirstChildOfClass("UIGradient")
							if gradient then
								gradient.Offset = Vector2.new(-1, 0)
								TweenService:Create(gradient, SHINE_INFO, { Offset = Vector2.new(1, 0) }):Play()
							end
						end
					end
				end
			end)
		end
	end
	return sweep
end

-- Finish for a big panel: top-lit shading (lighter top, deeper bottom), a gradient rim that
-- catches the light along the top edge, and the periodic glint. Keeps what the panel
-- already has (its own UIGradient / UIStroke are reused, not doubled).
function UiKit.Polish(panel: GuiObject, radius: number?)
	if panel:GetAttribute("AbdurPolished") then
		return
	end
	panel:SetAttribute("AbdurPolished", true)
	local r = radius or 12
	if not panel:FindFirstChildOfClass("UIGradient") then
		local shade = Instance.new("UIGradient")
		shade.Name = "Shade"
		shade.Rotation = 90
		shade.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(215, 215, 228)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 170)),
		})
		shade.Parent = panel
	end
	local rim = panel:FindFirstChildOfClass("UIStroke")
	if not rim then
		local made = Instance.new("UIStroke")
		made.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		made.Thickness = 3
		made.Color = Color3.fromRGB(255, 255, 255)
		made.Parent = panel
		rim = made
	end
	local rimStroke = rim :: UIStroke
	-- Running light: a hot yellow-pink spot that travels round a dim violet edge while the
	-- panel is open (2026-12-22).
	rimStroke.Thickness = math.max(rimStroke.Thickness, 3)
	if not rimStroke:FindFirstChildOfClass("UIGradient") then
		rimStroke.Color = Color3.fromRGB(255, 255, 255)
		local glow = Instance.new("UIGradient")
		glow.Rotation = 0
		glow.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, UiKit.Colors.Accent),
			ColorSequenceKeypoint.new(0.22, UiKit.Colors.Pink),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(78, 66, 140)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(46, 40, 88)),
		})
		glow.Parent = rimStroke
		local run = TweenService:Create(
			glow,
			TweenInfo.new(7, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
			{ Rotation = 360 }
		)
		local function sync()
			if panel.Visible then
				run:Play()
			else
				run:Pause()
			end
		end
		panel:GetPropertyChangedSignal("Visible"):Connect(sync)
		sync()
	end
	UiKit.Shine(panel, r, true)
end

-- Smoothly counts a label up/down to `value` (score, cash). `format` turns the number
-- into text. Re-targeting mid-count continues from the number currently shown.
local counters: { [Instance]: { value: NumberValue, tween: Tween? } } = {}
function UiKit.CountTo(label: TextLabel, value: number, format: (number) -> string, seconds: number?)
	local state = counters[label]
	if not state then
		local holder = Instance.new("NumberValue")
		holder.Value = value
		holder.Changed:Connect(function(v)
			label.Text = format(v)
		end)
		state = { value = holder, tween = nil }
		counters[label] = state
		label.Destroying:Connect(function()
			counters[label] = nil
		end)
		label.Text = format(value)
		return
	end
	if state.tween then
		state.tween:Cancel()
	end
	local tween = game:GetService("TweenService"):Create(
		state.value,
		TweenInfo.new(seconds or 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Value = value }
	)
	state.tween = tween
	tween:Play()
end

function UiKit.Text(props: { [string]: any }): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = UiKit.Font
	label.TextColor3 = UiKit.Colors.Text
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	for key, value in props do
		(label :: any)[key] = value
	end
	return label
end

-- Button juice, shared by every UiKit button (docs/ui-arcade-rules.md, rules 5-8):
--   press   -> squash to 92 % in 70 ms and the bottom lip sinks (face "pushed in"), soft tick
--   release -> springs back with a small overshoot (Back out, 260 ms)
--   hover   -> lifts to 104 % with a light outline (mouse only; touch has no hover)
-- One UIScale per button and tweens only on input: nothing runs per frame.
local SQUASH_IN = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SPRING_OUT = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local HOVER = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local LIP_DOWN = Vector2.new(0, 0.12)

-- UI sound kit (rebuilt 2026-12-22: "every single action must have a sound"). One matched
-- family for the whole game: Google's Material Design sound set (CC BY 4.0, credited in
-- docs/ui-arcade-rules.md) from the Creator Store, plus two whooshes from Roblox's own UI
-- pack. `backup` is a sound built into the client, used if the store copy ever goes away.
-- Each cue keeps one reused Sound with a little pitch jitter so repeats don't grate, routed
-- through the "Menus" sound group, which has its own volume row in Settings.
type Cue = { id: string, volume: number, pitch: number, jitter: number, backup: string? }
local PING = "rbxasset://sounds/electronicpingshort.wav"
local CLICK = "rbxasset://sounds/clickfast.wav"
local SWOOSH = "rbxasset://sounds/swoosh.wav"
UiKit.Sounds = {
	Hover = { id = "rbxassetid://8970347647", volume = 0.12, pitch = 1.25, jitter = 0.06, backup = CLICK },
	Press = { id = "rbxassetid://3623733749", volume = 0.4, pitch = 1, jitter = 0.05, backup = CLICK },
	Select = { id = "rbxassetid://8997089404", volume = 0.3, pitch = 1, jitter = 0.03, backup = PING },
	Confirm = { id = "rbxassetid://3623740277", volume = 0.34, pitch = 1, jitter = 0.02, backup = PING },
	Back = { id = "rbxassetid://108038441910574", volume = 0.32, pitch = 1, jitter = 0.03, backup = CLICK },
	Toggle = { id = "rbxassetid://88258639627967", volume = 0.3, pitch = 1.1, jitter = 0.02, backup = CLICK },
	Denied = { id = "rbxassetid://127829361473403", volume = 0.35, pitch = 1, jitter = 0.02, backup = CLICK },
	Open = { id = "rbxassetid://86797626996300", volume = 0.3, pitch = 1.05, jitter = 0.03, backup = SWOOSH },
	Close = { id = "rbxassetid://92044948572397", volume = 0.26, pitch = 1.1, jitter = 0.03, backup = SWOOSH },
	Type = { id = "rbxassetid://122966251252708", volume = 0.2, pitch = 1.3, jitter = 0.16, backup = CLICK },
	Scroll = { id = "rbxassetid://114030580225727", volume = 0.09, pitch = 1.6, jitter = 0.1, backup = CLICK },
	Tick = { id = "rbxassetid://123087446204451", volume = 0.4, pitch = 1, jitter = 0.03, backup = CLICK },
	Coin = { id = "rbxassetid://8997089404", volume = 0.22, pitch = 1.5, jitter = 0.04, backup = PING },
	Unlock = { id = "rbxassetid://114190135436459", volume = 0.45, pitch = 1, jitter = 0.02, backup = PING },
	WindUp = { id = "rbxassetid://15675024286", volume = 0.4, pitch = 0.9, jitter = 0.03, backup = SWOOSH },
	Whoosh = { id = "rbxassetid://15675028888", volume = 0.45, pitch = 1, jitter = 0.03, backup = SWOOSH },
	Flash = { id = "rbxassetid://117728785646872", volume = 0.4, pitch = 1, jitter = 0, backup = PING },
	Reveal = { id = "rbxassetid://136042426699722", volume = 0.4, pitch = 1, jitter = 0, backup = PING },
	WinSmall = { id = "rbxassetid://85218505327576", volume = 0.45, pitch = 1, jitter = 0, backup = PING },
	Win = { id = "rbxassetid://105521712034820", volume = 0.55, pitch = 1, jitter = 0, backup = PING },
} :: { [string]: Cue }

local cueSounds: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}
-- Makes a cue's Sound (once). Falls back to the built-in sound if it can't be fetched.
function UiKit.LoadSound(name: string, key: string?): Sound
	local cue = UiKit.Sounds[name]
	local made = Instance.new("Sound")
	made.Name = `Ui{name}`
	made.SoundId = cue.id
	local SoundService = game:GetService("SoundService")
	local audio = SoundService:FindFirstChild("HighwayAudio")
	local menus = audio and audio:FindFirstChild("Menus")
	if menus and menus:IsA("SoundGroup") then
		made.SoundGroup = menus
	end
	made.Parent = SoundService
	cueSounds[key or name] = made
	local backup = cue.backup
	if backup then
		task.delay(15, function()
			if made.Parent and not made.IsLoaded then
				made.SoundId = backup
			end
		end)
	end
	return made
end

-- Cues that repeat fast (wheel ticks, coins) take turns on several Sounds, so each one rings
-- out instead of being cut off by the next.
local VOICES: { [string]: number } = { Tick = 4, Coin = 4, Type = 2, Hover = 2 }
local voiceTurn: { [string]: number } = {}

-- Plays a UiKit.Sounds cue by name. `pitch` multiplies the cue's pitch (a rising ladder for
-- ticks); `volume` multiplies its volume. Repeats of one cue are held 30 ms apart.
function UiKit.PlaySound(name: string, pitch: number?, volume: number?)
	local cue = UiKit.Sounds[name]
	if not cue then
		return
	end
	local now = os.clock()
	if now - (lastPlayed[name] or 0) < 0.03 then
		return
	end
	lastPlayed[name] = now
	local key = name
	local voices = VOICES[name]
	if voices then
		local turn = (voiceTurn[name] or 0) % voices + 1
		voiceTurn[name] = turn
		key = if turn == 1 then name else name .. turn
	end
	local sound = cueSounds[key]
	if not sound or not sound.Parent then
		sound = UiKit.LoadSound(name, key)
	end
	local s = sound :: Sound
	s.Volume = cue.volume * (volume or 1)
	s.PlaybackSpeed = cue.pitch * (pitch or 1) + (math.random() - 0.5) * cue.jitter
	s.TimePosition = 0
	s:Play()
end

local function playClick()
	UiKit.PlaySound("Press")
end

-- Fetch every cue up front, so the first click is as quick as the rest.
task.spawn(function()
	task.wait(1) -- let Settings build the Menus sound group first
	for name in UiKit.Sounds do
		if not cueSounds[name] then
			UiKit.LoadSound(name)
		end
	end
end)

-- Which sound a button makes when it is used. A button can name one itself (attribute
-- "UiSound"); otherwise its words decide: leaving, switching and big decisions each have
-- their own sound, and everything else gets the light "Select".
local BACK_WORDS = { "close", "back", "cancel", "later", "exit", "skip", "no thanks", "leave" }
local GO_WORDS = { "buy", "claim", "collect", "equip", "play", "start", "drive", "upgrade", "unlock" }
for _, word in { "redeem", "open", "confirm", "accept", "apply", "install", "race", "yes" } do
	table.insert(GO_WORDS, word)
end
local function hasWord(text: string, words: { string }): boolean
	for _, word in words do
		if text:find("%f[%a]" .. word .. "%f[%A]") then
			return true
		end
	end
	return false
end
local function buttonSound(button: GuiButton): string
	local own = button:GetAttribute("UiSound")
	if typeof(own) == "string" and UiKit.Sounds[own] then
		return own
	end
	local text = if button:IsA("TextButton") then button.Text:lower() else ""
	if text == "on" or text == "off" or text:find("%f[%a]on$") or text:find("%f[%a]off$") then
		return "Toggle"
	end
	if text == "x" or text == "×" or text == "<" or hasWord(text, BACK_WORDS) then
		return "Back"
	end
	local name = button.Name:lower()
	if name:find("close", 1, true) or name:find("cancel", 1, true) or name:find("back", 1, true) == 1 then
		return "Back"
	end
	return if hasWord(text, GO_WORDS) then "Confirm" else "Select"
end

-- Sound with no squash or sparks, for buttons that animate themselves or are tiny.
-- Full-screen "tap anywhere" layers stay silent: they are not something you press.
function UiKit.SoundOnly(button: GuiButton)
	if button:GetAttribute("AbdurJuice") or button:GetAttribute("AbdurSound") then
		return
	end
	button:SetAttribute("AbdurSound", true)
	local cue = "Select"
	local function loud(): boolean
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local size = button.AbsoluteSize
		return size.X * size.Y < view.X * view.Y * 0.4
	end
	button.MouseButton1Down:Connect(function()
		if button.Active and loud() then
			cue = buttonSound(button)
			playClick()
		end
	end)
	button.Activated:Connect(function()
		if loud() then
			UiKit.PlaySound(cue)
		end
	end)
end

-- Text boxes click as you type, and lists tick softly as you scroll them.
local lastScrollInput = 0
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel or input.UserInputType == Enum.UserInputType.Touch then
		lastScrollInput = os.clock()
	end
end)
local function soundInput(node: Instance)
	if node:GetAttribute("AbdurSound") then
		return
	end
	if node:IsA("TextBox") then
		node:SetAttribute("AbdurSound", true)
		local length = #node.Text
		node.Focused:Connect(function()
			length = #node.Text
			UiKit.PlaySound("Select", 1.15)
		end)
		node.FocusLost:Connect(function(entered)
			UiKit.PlaySound(if entered then "Confirm" else "Back")
		end)
		node:GetPropertyChangedSignal("Text"):Connect(function()
			if node:IsFocused() then
				UiKit.PlaySound("Type", if #node.Text < length then 0.8 else 1)
			end
			length = #node.Text
		end)
	elseif node:IsA("ScrollingFrame") then
		node:SetAttribute("AbdurSound", true)
		local last = node.CanvasPosition
		node:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			local moved = (node.CanvasPosition - last).Magnitude
			if moved < 44 then
				return
			end
			last = node.CanvasPosition
			if os.clock() - lastScrollInput < 0.6 then
				UiKit.PlaySound("Scroll")
			end
		end)
	end
end

-- Click burst: a ring and a few sparks fly out of the button's centre on every click. Drawn
-- in one top-most overlay ScreenGui so no panel clips it; each burst cleans itself up.
local fxGui: ScreenGui? = nil
local function overlay(): ScreenGui?
	local gui = fxGui
	if gui and gui.Parent then
		return gui
	end
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local made = Instance.new("ScreenGui")
	made.Name = "AbdurClickFx"
	made.IgnoreGuiInset = true
	made.ResetOnSpawn = false
	made.DisplayOrder = 250
	made.Parent = playerGui
	fxGui = made
	return made
end

local BURST_OUT = TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
function UiKit.Burst(target: GuiObject, color: Color3?, strength: number?)
	local gui = overlay()
	if not gui then
		return
	end
	local power = strength or 1
	local tint = color or UiKit.Colors.Accent
	local size = target.AbsoluteSize
	local centre = target.AbsolutePosition + size / 2
	local host = target:FindFirstAncestorOfClass("ScreenGui")
	if host and not host.IgnoreGuiInset then
		centre += game:GetService("GuiService"):GetGuiInset()
	end
	local reach = math.clamp(math.min(size.X, size.Y), 30, 90)
	-- Ring
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromOffset(centre.X, centre.Y)
	ring.Size = UDim2.fromOffset(reach * 0.5, reach * 0.5)
	ring.BackgroundTransparency = 1
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = ring
	local edge = Instance.new("UIStroke")
	edge.Color = tint
	edge.Thickness = 4
	edge.Parent = ring
	ring.Parent = gui
	local grow = reach * (1.5 + 0.5 * power)
	TweenService:Create(ring, BURST_OUT, { Size = UDim2.fromOffset(grow, grow) }):Play()
	TweenService:Create(edge, BURST_OUT, { Transparency = 1, Thickness = 0.5 }):Play()
	-- Sparks
	local count = math.floor(6 * power + 0.5)
	local turn = math.random() * math.pi * 2
	for k = 1, count do
		local angle = turn + (k / count) * math.pi * 2
		local dir = Vector2.new(math.cos(angle), math.sin(angle))
		local spark = Instance.new("Frame")
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.BorderSizePixel = 0
		spark.BackgroundColor3 = if k % 2 == 0 then Color3.new(1, 1, 1) else tint
		spark.Size = UDim2.fromOffset(10, 4)
		spark.Rotation = math.deg(angle)
		local start = centre + dir * reach * 0.3
		spark.Position = UDim2.fromOffset(start.X, start.Y)
		local pill = Instance.new("UICorner")
		pill.CornerRadius = UDim.new(1, 0)
		pill.Parent = spark
		spark.Parent = gui
		local finish = centre + dir * reach * (1.1 + 0.4 * power) * (0.85 + math.random() * 0.3)
		TweenService:Create(spark, BURST_OUT, {
			Position = UDim2.fromOffset(finish.X, finish.Y),
			Size = UDim2.fromOffset(3, 3),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(0.42, function()
			spark:Destroy()
		end)
	end
	task.delay(0.42, function()
		ring:Destroy()
	end)
end

-- A light rumble when a gamepad presses a button (where the pad supports it).
local function rumble()
	local HapticService = game:GetService("HapticService")
	local pad = Enum.UserInputType.Gamepad1
	if
		not HapticService:IsVibrationSupported(pad)
		or not HapticService:IsMotorSupported(pad, Enum.VibrationMotor.Small)
	then
		return
	end
	HapticService:SetMotor(pad, Enum.VibrationMotor.Small, 0.35)
	task.delay(0.06, function()
		HapticService:SetMotor(pad, Enum.VibrationMotor.Small, 0)
	end)
end

-- The button being held, so a release anywhere on screen (finger slid off, mouse let go
-- outside) still springs it back. One global listener for every button.
local heldRelease: (() -> ())? = nil
UserInputService.InputEnded:Connect(function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		local release = heldRelease
		if release then
			heldRelease = nil
			release()
		end
	end
end)

local function mouseHover(): boolean
	local last = UserInputService:GetLastInputType()
	return last == Enum.UserInputType.MouseMovement or last == Enum.UserInputType.MouseButton1
end

-- Adds the press / hover / sound feel to any GuiButton (UiKit.Button calls it; screens with
-- their own ImageButtons or TextButtons can call it too). `lip` is the bevel gradient that
-- sinks while pressed, if the button has one.
function UiKit.Juice(button: GuiButton, lip: UIGradient?)
	if button:GetAttribute("AbdurJuice") then
		return
	end
	button:SetAttribute("AbdurJuice", true)
	-- lihfolk-ignore: findfirstchild-chain (type cast, nil-checked below)
	local scale = button:FindFirstChild("Press") :: UIScale?
	if not scale then
		local made = Instance.new("UIScale")
		made.Name = "Press"
		made.Parent = button
		scale = made
	end
	local press = scale :: UIScale
	-- lihfolk-ignore: findfirstchild-chain (type cast, nil-checked where used)
	local outline = button:FindFirstChild("Outline") :: UIStroke?
	local outlineColor = outline and outline.Color
	local hovering = false
	local held = false
	-- Big buttons (list rows, cards) move less, so they don't overlap their neighbours.
	local function big(): boolean
		local size = button.AbsoluteSize
		return size.X > 280 or size.Y > 90
	end
	local function hoverScale(): number
		return if big() then 1.015 else 1.04
	end
	local function squash(): number
		return if big() then 0.97 else 0.92
	end
	local function restScale(): number
		return if hovering then hoverScale() else 1
	end
	local function setLip(down: boolean)
		if lip then
			lip.Offset = if down then LIP_DOWN else Vector2.zero
		end
	end
	local function release()
		if not held then
			return
		end
		held = false
		setLip(false)
		TweenService:Create(press, SPRING_OUT, { Scale = restScale() }):Play()
	end
	local cue = "Select"
	button.MouseButton1Down:Connect(function()
		if not button.Visible then
			return
		end
		if not button.Active then
			UiKit.PlaySound("Denied")
			return
		end
		cue = buttonSound(button) -- before the click changes the label
		held = true
		heldRelease = release
		setLip(true)
		TweenService:Create(press, SQUASH_IN, { Scale = squash() }):Play()
		playClick()
	end)
	button.MouseButton1Up:Connect(release)
	button.MouseEnter:Connect(function()
		if not mouseHover() or not button.Active then
			return
		end
		hovering = true
		UiKit.PlaySound("Hover")
		if outline then
			outline.Color = Color3.new(1, 1, 1)
		end
		if not held then
			TweenService:Create(press, HOVER, { Scale = hoverScale() }):Play()
		end
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		if outline and outlineColor then
			outline.Color = outlineColor
		end
		if held then
			release()
		else
			TweenService:Create(press, HOVER, { Scale = 1 }):Play()
		end
	end)
	button.Activated:Connect(function(input: InputObject?)
		local kind = input and input.UserInputType
		if kind and kind.Name:sub(1, 7) == "Gamepad" then
			cue = buttonSound(button)
			playClick()
			rumble()
		end
		UiKit.PlaySound(cue)
		-- Big rows get a softer burst so a list doesn't fill with sparks.
		-- Sparks take the button's own face colour when it is bright, else the gold accent.
		local face = button.BackgroundColor3
		local _, _, bright = face:ToHSV()
		local tint: Color3? = if (button.BackgroundTransparency < 0.5 or button:GetAttribute("GlassFace"))
				and bright > 0.55
			then face
			else nil
		local custom = button:GetAttribute("BurstColor")
		if typeof(custom) == "Color3" then
			tint = custom
		end
		UiKit.Burst(button, tint, if big() then 0.5 else 1)
	end)
	button.SelectionGained:Connect(function() -- gamepad / keyboard focus
		UiKit.PlaySound("Hover")
	end)
	-- A button hidden mid-press (its panel closed) comes back at rest next time.
	button:GetPropertyChangedSignal("Visible"):Connect(function()
		if not button.Visible then
			held = false
			hovering = false
			setLip(false)
			press.Scale = 1
		end
	end)
end

-- A size on screen, back in the design units of whatever UIScales stand above it.
local function unscaled(node: GuiObject, pixels: number): number
	local at: Instance? = node
	while at and at:IsA("GuiBase2d") do
		local scale = at:FindFirstChildOfClass("UIScale")
		if scale then
			pixels /= math.max(scale.Scale, 0.01)
		end
		at = at.Parent
	end
	return pixels
end

-- Children always draw over their parent's own text, whatever their ZIndex, so a label that carries
-- pictures shows its words through a copy on top. Callers go on setting the label itself.
local COPIED = {
	"Text",
	"TextSize",
	"TextScaled",
	"TextWrapped",
	"FontFace",
	"TextTransparency",
	"TextXAlignment",
	"TextYAlignment",
	"RichText",
}
local function copyText(label: TextLabel | TextButton, name: string, z: number): TextLabel
	local twin = Instance.new("TextLabel")
	twin.Name = name
	twin.BackgroundTransparency = 1
	twin.Size = UDim2.fromScale(1, 1)
	twin.ZIndex = z
	for _, key in COPIED do
		local function copy()
			(twin :: any)[key] = (label :: any)[key]
		end
		copy()
		label:GetPropertyChangedSignal(key :: any):Connect(copy)
	end
	local function limit(child: Instance)
		if child:IsA("UITextSizeConstraint") then
			local mine = child:Clone()
			mine.Parent = twin
			child.Changed:Connect(function()
				mine.MaxTextSize, mine.MinTextSize = child.MaxTextSize, child.MinTextSize
			end)
		end
	end
	for _, child in label:GetChildren() do
		limit(child)
	end
	label.ChildAdded:Connect(limit)
	twin.Parent = label
	return twin
end
function UiKit.FrontText(node: Instance): TextLabel?
	if not (node:IsA("TextLabel") or node:IsA("TextButton")) then
		return nil
	end
	local old = node:FindFirstChild("Front")
	if old then
		return old :: TextLabel
	end
	local front = copyText(node, "Front", 0)
	local function color()
		front.TextColor3 = node.TextColor3
	end
	node:GetPropertyChangedSignal("TextColor3"):Connect(color)
	color()
	return front
end

-- Rendered glass (Client/SpinArt) as the face of `node`, in its own BackgroundColor3: the glass
-- stands on a darker block and sinks into it while `node` is pressed. The node's own fill goes
-- clear. The pieces lie under the node's text and children.
local GLASS = Vector2.new(768, 254)
function UiKit.GlassFace(node: GuiObject, height: number?): { ImageLabel }
	node.BackgroundTransparency = 1
	node:SetAttribute("GlassFace", true)
	UiKit.FrontText(node)
	-- The plates sit below the node's other children, which only works layer in layer.
	local function layered()
		local screen = node:FindFirstAncestorWhichIsA("LayerCollector")
		if screen and screen.ZIndexBehavior ~= Enum.ZIndexBehavior.Sibling then
			screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		end
	end
	node.AncestryChanged:Connect(layered)
	layered()
	local base = SpinArt.Plate("BtnBase", GLASS, 40, { ZIndex = -5 }, node)
	local face = SpinArt.Plate("BtnTop", GLASS, 40, { ZIndex = -4 }, node)
	local gloss = SpinArt.Plate("BtnGloss", GLASS, 40, { ZIndex = -3 }, node)
	local pieces = { base, face, gloss }
	local deep = 4
	local down = false
	-- A UIPadding for the text would shrink the glass too, so its room is given back.
	local pad = node:FindFirstChildOfClass("UIPadding")
	local left, right = if pad then pad.PaddingLeft.Offset else 0, if pad then pad.PaddingRight.Offset else 0
	local top, bottom = if pad then pad.PaddingTop.Offset else 0, if pad then pad.PaddingBottom.Offset else 0
	local x, y = (right - left) / 2, (bottom - top) / 2
	local function place()
		local sink = if down then deep - 1 else 0
		base.Position = UDim2.new(0.5, x, 0.5, y + deep / 2)
		for _, piece in { face, gloss } do
			piece.Position = UDim2.new(0.5, x, 0.5, y + sink - deep / 2)
		end
	end
	local known = 0
	local function fit()
		local tall = height
			or (if node.Size.Y.Scale == 0 then node.Size.Y.Offset else unscaled(node, node.AbsoluteSize.Y))
		if tall < 4 or math.abs(tall - known) < 1 then
			return
		end
		known = tall
		deep = math.clamp(math.round(tall * 0.09), 2, 7)
		for _, piece in pieces do
			piece.Size = UDim2.new(1, left + right, 1, top + bottom - deep)
			piece.SliceScale = math.min((tall - deep) / GLASS.Y, 0.34) -- tall ones keep small corners
		end
		place()
	end
	-- The slice's own size, so tall plates stretch in the middle instead of growing huge corners.
	for _, piece in pieces do
		piece.SliceCenter = Rect.new(100, 100, 668, 154)
	end
	local function paint()
		face.ImageColor3 = node.BackgroundColor3
		base.ImageColor3 = node.BackgroundColor3:Lerp(UiKit.Colors.Ink, 0.55)
		local _, _, bright = node.BackgroundColor3:ToHSV()
		gloss.ImageTransparency = if bright < 0.4 then 0.45 else 0
	end
	node:GetPropertyChangedSignal("BackgroundColor3"):Connect(paint)
	node:GetPropertyChangedSignal("Size"):Connect(fit)
	if not height then
		node:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if node.Size.Y.Scale ~= 0 then
				fit()
			end
		end)
	end
	node.ChildRemoved:Connect(function(child)
		if child == pad then
			left, right, top, bottom, x, y, known = 0, 0, 0, 0, 0, 0, 0
			fit()
		end
	end)
	paint()
	fit()
	if node:IsA("GuiButton") then
		local function set(to: boolean)
			if down ~= to then
				down = to
				place()
			end
		end
		node.MouseButton1Down:Connect(function()
			set(node.Active)
		end)
		node.MouseButton1Up:Connect(function()
			set(false)
		end)
		node.MouseLeave:Connect(function()
			set(false)
		end)
	end
	return pieces
end

-- Lettering that stands off its button: an ink outline and a dark side under the letters.
function UiKit.RaiseText(label: TextLabel | TextButton, height: number)
	label.TextStrokeTransparency = 1
	local thick = math.clamp(height / 22, 1.2, 3)
	local side = copyText(label, "Side", -1)
	side.Position = UDim2.fromOffset(0, math.clamp(height / 16, 1.5, 4))
	side.TextColor3 = UiKit.Colors.Ink
	for _, target in { side, UiKit.FrontText(label) :: TextLabel } do
		local line = Instance.new("UIStroke")
		line.Name = "Letters"
		line.Thickness = thick
		line.LineJoinMode = Enum.LineJoinMode.Round
		line.Color = UiKit.Colors.Ink
		local function fade()
			line.Transparency = label.TextTransparency
		end
		fade()
		label:GetPropertyChangedSignal("TextTransparency"):Connect(fade)
		line.Parent = target
	end
end

-- Arcade button (2026-12-31): rendered glass on a block, raised white lettering, the hover glint
-- and UiKit.Juice for the press feel. Set BackgroundColor3, Text and Size as on any TextButton.
function UiKit.Button(props: { [string]: any }): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = false -- UiKit.Juice gives the feedback; no grey flash
	button.FontFace = UiKit.ArcadeFont
	button.TextColor3 = UiKit.Colors.Text
	button.TextScaled = true
	for key, value in props do
		(button :: any)[key] = value
	end
	UiKit.Corner(button, 6)
	local tall = if button.Size.Y.Offset > 0 then button.Size.Y.Offset else 44
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, math.min(6, math.round(tall * 0.1)))
	padding.PaddingBottom = UDim.new(0, math.min(12, math.round(tall * 0.19)))
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = button
	if button.BackgroundTransparency < 0.95 then
		UiKit.GlassFace(button)
	end
	-- White letters with an ink outline read on every colour, so dark lettering is turned white.
	local function light()
		local c = button.TextColor3
		if c.R + c.G + c.B < 0.9 then
			button.TextColor3 = UiKit.Colors.Text
		end
	end
	button:GetPropertyChangedSignal("TextColor3"):Connect(light)
	light()
	UiKit.RaiseText(button, tall)
	local glint = UiKit.Shine(button, 8)
	button.MouseEnter:Connect(glint)
	UiKit.Juice(button)
	return button
end

-- Arcade skin for buttons a screen built by hand (its own TextButtons / ImageButtons):
-- the press / hover / sound feel, the arcade face on labelled buttons, and an ink outline
-- where the button has no stroke of its own. Invisible click-catchers (no fill, no text,
-- e.g. the "tap to skip" layer) are left alone.
local function skinButton(button: GuiButton)
	if button:GetAttribute("AbdurJuice") then
		return
	end
	if button.BackgroundTransparency >= 0.95 then
		local labelled = button:IsA("TextButton") and button.Text ~= ""
		if not labelled and not button:IsA("ImageButton") then
			UiKit.SoundOnly(button)
			return
		end
	end
	if button:IsA("TextButton") and button.Text ~= "" then
		button.FontFace = UiKit.ArcadeFont
	end
	if button.BackgroundTransparency < 0.95 and not button:FindFirstChildOfClass("UIStroke") then
		local outline = Instance.new("UIStroke")
		outline.Name = "Outline"
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Color = UiKit.Colors.Ink
		outline.Thickness = 2
		outline.Transparency = 0.2
		outline.Parent = button
	end
	button.AutoButtonColor = false
	local shade = button:FindFirstChildOfClass("UIGradient")
	UiKit.Juice(button, if shade and shade.Rotation == 90 then shade else nil)
end

-- Skins every button in `gui`, now and as the screen adds more (cards, rows). Watches only
-- for new descendants, so it costs nothing while the screen just sits there.
function UiKit.Arcadify(gui: Instance)
	if gui:GetAttribute("AbdurArcade") then
		return
	end
	gui:SetAttribute("AbdurArcade", true)
	local function consider(node: Instance)
		if node:IsA("GuiButton") then
			-- Next frame: the screen sets text / colours / strokes right after creating it.
			task.defer(skinButton, node)
		else
			soundInput(node)
		end
	end
	for _, node in gui:GetDescendants() do
		consider(node)
	end
	gui.DescendantAdded:Connect(consider)
end

-- Feel without the skin, for every other screen in the game (main menu, tuning shop, store,
-- map...): each button gets the press squash, hover tick, click sounds and sparks of
-- UiKit.Juice, and big panels spring open instead of blinking in. Looks stay as their
-- owner made them. Buttons that already carry their own UIScale (scripted animation) and
-- tiny ones (slider knobs) are left alone.
local SCREEN_POP = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function canJuice(button: GuiButton): boolean
	for _, child in button:GetChildren() do
		if child:IsA("UIScale") and child.Name ~= "Press" then
			return false
		end
	end
	local size = button.AbsoluteSize
	return size.X >= 24 and size.Y >= 18
end

-- A big panel (a quarter of the screen or more, not full screen) springs from 94 % with a
-- soft whoosh whenever it is shown or its screen is switched on.
local function isBigPanel(panel: GuiObject): boolean
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local size = panel.AbsoluteSize
	local wide, tall = size.X / view.X, size.Y / view.Y
	return wide >= 0.25 and tall >= 0.25 and not (wide > 0.95 and tall > 0.95)
end
local function popPanel(panel: GuiObject)
	if not panel.Visible or not isBigPanel(panel) then
		return
	end
	UiKit.PlaySound("Open", 1, 0.8)
	local scale = panel:FindFirstChildOfClass("UIScale")
	if scale and scale.Name ~= "AbdurPop" then
		return -- the screen scales this panel itself
	end
	if not scale then
		local made = Instance.new("UIScale")
		made.Name = "AbdurPop"
		made.Parent = panel
		scale = made
	end
	local pop = scale :: UIScale
	pop.Scale = 0.94
	TweenService:Create(pop, SCREEN_POP, { Scale = 1 }):Play()
end

function UiKit.JuiceAll(gui: ScreenGui)
	if gui:GetAttribute("AbdurJuiceAll") then
		return
	end
	gui:SetAttribute("AbdurJuiceAll", true)
	local function consider(node: Instance)
		soundInput(node)
		if node:IsA("GuiButton") then
			-- Next frame, once the screen has sized and decorated it.
			task.defer(function()
				if node.Parent and canJuice(node) then
					UiKit.Juice(node)
				elseif node.Parent then
					UiKit.SoundOnly(node)
				end
			end)
		elseif node:IsA("GuiObject") and node.Parent == gui then
			node:GetPropertyChangedSignal("Visible"):Connect(function()
				if gui.Enabled then
					if not node.Visible and isBigPanel(node) then
						UiKit.PlaySound("Close", 1, 0.8)
					end
					task.defer(popPanel, node)
				end
			end)
		end
	end
	for _, node in gui:GetDescendants() do
		consider(node)
	end
	gui.DescendantAdded:Connect(consider)
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if gui.Enabled then
			for _, child in gui:GetChildren() do
				if child:IsA("GuiObject") then
					task.defer(popPanel, child)
				end
			end
		end
	end)
end

-- Every one of Abdur's ScreenGuis ("Abdur..." and the EXOTIC HUD) gets the full skin; every
-- other screen gets the feel only (UiKit.JuiceAll), so it looks as its owner made it.
task.spawn(function()
	local player = Players.LocalPlayer
	if not player then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local function maybe(child: Instance)
		if child:IsA("ScreenGui") and (child.Name:sub(1, 5) == "Abdur" or child.Name == "ExoticHud") then
			UiKit.Arcadify(child)
		elseif child:IsA("ScreenGui") then
			UiKit.JuiceAll(child)
		end
	end
	for _, child in playerGui:GetChildren() do
		maybe(child)
	end
	playerGui.ChildAdded:Connect(maybe)
end)

-- The driving HUD has a shallow shortcut rail at the right and a pair of
-- help buttons at the top. Buttons retain their original names and callbacks.
local menuFrame: Frame? = nil
local menuToggle: TextButton? = nil

local function getMenu(): Frame
	if menuFrame then
		return menuFrame
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurMenu"
	UiKit.HideWhenBusy(gui)
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui:SetAttribute("Owner", "Abdur")

	local frame = Instance.new("Frame")
	frame.Name = "Buttons"
	frame.BackgroundTransparency = 1
	frame.Parent = gui

	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	if UiKit.IsCompact() then
		local toggle = UiKit.Button({
			Name = "MenuToggle",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -8, 0, 8),
			Size = UDim2.fromOffset(92, 34),
			BackgroundColor3 = UiKit.Colors.Panel,
			BackgroundTransparency = 0.2,
			Text = "MENU",
		})
		toggle.Parent = gui
		toggle.Activated:Connect(function()
			frame.Visible = not frame.Visible
		end)
		menuToggle = toggle

		frame.AnchorPoint = Vector2.new(1, 0)
		frame.Position = UDim2.new(1, -8, 0, 48)
		frame.Size = UDim2.fromOffset(132, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y -- grows with however many buttons there are
		frame.Visible = false
		grid.CellSize = UDim2.fromOffset(132, 36)
		grid.CellPadding = UDim2.fromOffset(0, 8)
		grid.FillDirectionMaxCells = 1
	else
		frame.AnchorPoint = Vector2.new(1, 0.5)
		frame.Position = UDim2.new(1, -14, 0.52, 0)
		frame.Size = UDim2.fromOffset(155, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.BackgroundColor3 = Color3.fromRGB(10, 16, 27)
		frame.BackgroundTransparency = 0.14
		frame.BorderSizePixel = 0
		UiKit.Corner(frame, 11)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
		pad.Parent = frame
		local rim = Instance.new("UIStroke")
		rim.Color = Color3.fromRGB(201, 220, 252)
		rim.Transparency = 0.68
		rim.Parent = frame
		local factor = Instance.new("UIScale")
		factor.Parent = frame
		local function resize()
			local view = gui.AbsoluteSize
			factor.Scale = math.clamp((view.Y - 100) / 345, 0.66, 1)
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
		local player = Players.LocalPlayer
		local function fold()
			frame.Visible = not player:GetAttribute("ControlsOpen")
		end
		player:GetAttributeChangedSignal("ControlsOpen"):Connect(fold)
		fold()
		grid.CellSize = UDim2.fromOffset(135, 36)
		grid.CellPadding = UDim2.fromOffset(0, 8)
		grid.FillDirectionMaxCells = 1
	end
	grid.Parent = frame

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	menuFrame = frame
	return frame
end

-- A single keycap on a flat shortcut, reused in the top row and side rail.
-- Dark slab, one hot colour each: a strip down the edge and the key. Hover fills it.
local SHORTCUT_COLORS: { [string]: Color3 } = {
	GARAGE = Color3.fromRGB(40, 220, 255),
	CAREER = Color3.fromRGB(255, 140, 26),
	LEADER = Color3.fromRGB(150, 92, 255),
	SETTINGS = Color3.fromRGB(170, 176, 208),
	BOX = Color3.fromRGB(255, 45, 130),
	REPAIR = Color3.fromRGB(255, 58, 66),
	QUEST = Color3.fromRGB(112, 245, 90),
	SPIN = Color3.fromRGB(255, 214, 10),
	PHOTO = Color3.fromRGB(70, 255, 214),
}
local SHORTCUT_FONT =
	Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
-- `glass`: the rendered glass face, for tabs and choices inside the menus.
function UiKit.Shortcut(name: string, label: string, key: string, glass: boolean?): TextButton
	local hot = Color3.fromRGB(40, 220, 255)
	for word, color in SHORTCUT_COLORS do
		if string.find(string.upper(label), word, 1, true) then
			hot = color
		end
	end
	local idle = if glass then Color3.fromRGB(58, 48, 112) else Color3.fromRGB(16, 14, 34)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = label
	b.TextSize = 16
	b.TextWrapped = false
	b.BackgroundColor3 = idle
	b.BackgroundTransparency = 0.08
	b.TextColor3 = UiKit.Colors.Text
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.FontFace = SHORTCUT_FONT
	b.TextXAlignment = if key == "" then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	UiKit.Corner(b, 4)
	local left = 14
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, left), UDim.new(0, if key == "" then 10 else 36)
	pad.Parent = b
	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.BorderSizePixel = 0
	strip.BackgroundColor3 = hot
	strip.Position = UDim2.fromOffset(-left, 0)
	strip.Size = UDim2.new(0, 5, 1, 0)
	strip.Visible = not glass
	strip.Parent = b
	UiKit.Corner(strip, 3)
	if glass then
		UiKit.GlassFace(b)
		UiKit.RaiseText(b, 28)
	end
	local cap: TextLabel? = nil
	if key ~= "" then
		local made = UiKit.Text({
			Name = "Key",
			Text = key,
			TextScaled = false,
			TextSize = 14,
			FontFace = SHORTCUT_FONT,
			TextColor3 = hot,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 29, 0.5, 0),
			Size = UDim2.fromOffset(24, 22),
			BackgroundColor3 = UiKit.Colors.Ink,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			Parent = b,
		})
		UiKit.Corner(made, 3)
		local rim = Instance.new("UIStroke")
		rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rim.Color = hot
		rim.Transparency = 0.35
		rim.Thickness = 1.5
		rim.Parent = made
		cap = made
	end
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = Color3.fromRGB(62, 56, 112)
	edge.Thickness = 1.5
	edge.Enabled = not glass
	edge.Parent = b
	local quick = TweenInfo.new(0.1)
	local function light(on: boolean)
		on = on or b:GetAttribute("On") == true -- the tab you are on stays lit
		TweenService:Create(b, quick, { BackgroundColor3 = if on then hot else idle }):Play()
		b.TextColor3 = if on and not glass then UiKit.Colors.Ink else UiKit.Colors.Text
		edge.Color = if on then hot else Color3.fromRGB(62, 56, 112)
		if cap then
			cap.BackgroundTransparency = if on then 0 else 0.2
		end
	end
	b.MouseEnter:Connect(function()
		light(true)
	end)
	b.MouseLeave:Connect(function()
		light(false)
	end)
	b.Activated:Connect(function()
		light(false)
	end)
	b:GetAttributeChangedSignal("On"):Connect(function()
		light(false)
	end)
	UiKit.Juice(b)
	return b
end

-- The daily spin: a glowing gold sign on top of the menu, there only while a spin is waiting.
-- It pops in, breathes light, and a glint runs over it with a little hop to catch the eye.
function UiKit.SpinSign(): TextButton
	local menu = getMenu()
	local compact = UiKit.IsCompact()
	local gold, ink = Color3.fromRGB(255, 214, 10), Color3.fromRGB(40, 22, 0)
	local sign = Instance.new("TextButton")
	sign.Name = "WheelButton"
	sign.Text = ""
	sign.AutoButtonColor = false
	sign.BorderSizePixel = 0
	sign.BackgroundColor3 = Color3.new(1, 1, 1)
	sign.AnchorPoint = if compact then Vector2.new(1, 0) else Vector2.new(0.5, 1)
	sign.Size = if compact then UDim2.fromOffset(112, 36) else UDim2.fromOffset(168, 54)
	sign.Position = UDim2.new(1, -166, 0, 7)
	sign.Visible = false
	UiKit.Corner(sign, 10)
	local fill = Instance.new("UIGradient")
	fill.Rotation = 90
	fill.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 150)),
		ColorSequenceKeypoint.new(0.45, gold),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 158, 0)),
	})
	fill.Parent = sign
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = Color3.fromRGB(255, 250, 200)
	edge.Thickness = 2
	edge.Parent = sign
	-- Soft light round it: rings that fade outwards.
	local glows: { Frame } = {}
	for i = 1, 6 do
		local ring = Instance.new("Frame")
		ring.Name = "Glow"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.new(1, i * 6, 1, i * 6)
		ring.BackgroundColor3 = gold
		ring.BackgroundTransparency = 0.9
		ring.BorderSizePixel = 0
		ring.ZIndex = -1
		ring.Parent = sign
		UiKit.Corner(ring, 10 + i * 3)
		glows[i] = ring
	end
	-- A little wheel that never stops turning.
	local size = if compact then 24 else 38
	local wheel = Instance.new("Frame")
	wheel.Name = "Wheel"
	wheel.AnchorPoint = Vector2.new(0.5, 0.5)
	wheel.Position = UDim2.new(0, size / 2 + 8, 0.5, 0)
	wheel.Size = UDim2.fromOffset(size, size)
	wheel.BackgroundColor3 = ink
	wheel.BorderSizePixel = 0
	wheel.ZIndex = 2
	wheel.Parent = sign
	UiKit.Corner(wheel, size)
	for i = 1, 8 do
		local angle = (i - 0.5) / 8 * 2 * math.pi
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5 + math.cos(angle) * 0.33, 0.5 + math.sin(angle) * 0.33)
		dot.Size = UDim2.fromScale(0.22, 0.22)
		dot.BackgroundColor3 = Color3.fromHSV((i - 1) / 8, 0.85, 1)
		dot.BorderSizePixel = 0
		dot.ZIndex = 3
		dot.Parent = wheel
		UiKit.Corner(dot, size)
	end
	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromScale(0.3, 0.3)
	hub.BackgroundColor3 = Color3.new(1, 1, 1)
	hub.BorderSizePixel = 0
	hub.ZIndex = 3
	hub.Parent = wheel
	UiKit.Corner(hub, size)
	local function line(text: string, y: number, height: number, textSize: number)
		UiKit.Text({
			Text = text,
			TextScaled = false,
			TextSize = textSize,
			FontFace = SHORTCUT_FONT,
			TextColor3 = ink,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.new(0, size + 16, y, 0),
			Size = UDim2.new(1, -size - 20, height, 0),
			ZIndex = 2,
			Parent = sign,
		})
	end
	if compact then
		line("SPIN", 0, 1, 18)
	else
		line("DAILY SPIN", 0.1, 0.5, 22)
		line("FREE  -  READY NOW", 0.56, 0.32, 12)
	end
	local band = Instance.new("Frame")
	band.Name = "Glint"
	band.Size = UDim2.fromScale(1, 1)
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.BorderSizePixel = 0
	band.Active = false
	band.ZIndex = 4
	band.Parent = sign
	UiKit.Corner(band, 10)
	local glint = Instance.new("UIGradient")
	glint.Rotation = 24
	glint.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 1),
		NumberSequenceKeypoint.new(0.5, 0.15),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	glint.Offset = Vector2.new(-1, 0)
	glint.Parent = band
	local pop = Instance.new("UIScale")
	pop.Parent = sign
	sign.Parent = menu.Parent

	local loop: RBXScriptConnection? = nil
	local clock, born = 0, 0
	local function step(dt: number)
		clock += dt
		local gui = sign:FindFirstAncestorOfClass("ScreenGui")
		if not gui or not gui.Enabled then
			return
		end
		if not compact then
			-- Sits on top of the menu, wherever that is on this screen.
			local scale = menu:FindFirstChildOfClass("UIScale")
			local half = menu.AbsoluteSize.X / 2
			sign.Position = UDim2.fromOffset(
				menu.AbsolutePosition.X - gui.AbsolutePosition.X + half,
				menu.AbsolutePosition.Y - gui.AbsolutePosition.Y - 14
			)
			sign.Visible = menu.Visible
			pop:SetAttribute("Base", if scale then scale.Scale else 1)
		end
		local breath = 0.5 + 0.5 * math.sin(clock * 3.2)
		for i, ring in glows do
			ring.BackgroundTransparency = 0.78 + i * 0.03 - 0.1 * breath * (1 - i / 8)
		end
		edge.Transparency = 0.45 * (1 - breath)
		wheel.Rotation = (clock * 90) % 360
		local beat = clock % 3.4
		glint.Offset = Vector2.new(math.clamp(beat / 0.8, 0, 1) * 2 - 1, 0)
		local hop = if beat < 0.5 then math.sin(beat / 0.5 * math.pi) else 0
		local grow = math.min(1, (clock - born) / 0.35)
		local spring = 1 + 2.7 * (grow - 1) ^ 3 + 1.7 * (grow - 1) ^ 2 -- pops in a touch too big, settles
		sign.Rotation = if beat < 0.5 then math.sin(beat / 0.5 * math.pi * 4) * 2 else 0
		pop.Scale = (pop:GetAttribute("Base") or 1) * math.max(0.01, spring) * (1 + 0.05 * hop)
	end
	sign:GetAttributeChangedSignal("Ready"):Connect(function()
		local ready = sign:GetAttribute("Ready") == true
		sign.Visible = ready
		if ready and not loop then
			born = clock
			loop = RunService.RenderStepped:Connect(step)
		elseif not ready and loop then
			loop:Disconnect()
			loop = nil
		end
	end)
	return sign
end

-- The key guide's own little button, top right (F1 does the same). HOW TO PLAY is in Settings.
local guide: Frame? = nil
function UiKit.GuideButton(name: string, title: string, key: string, slot: number): TextButton
	if not guide then
		local gui = Instance.new("ScreenGui")
		gui.Name = "DrivingGuide"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 4
		UiKit.HideWhenBusy(gui)
		local bar = Instance.new("Frame")
		bar.Name = "QuickHelp"
		bar.AnchorPoint = Vector2.new(1, 0)
		bar.Position = UDim2.new(1, -14, 0, 10)
		bar.Size = UDim2.fromOffset(92, 34)
		bar.BackgroundTransparency = 1
		bar.Parent = gui
		local factor = Instance.new("UIScale")
		factor.Parent = bar
		local function resize()
			factor.Scale = math.clamp((gui.AbsoluteSize.Y - 100) / 345, 0.66, 1)
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		resize()
		guide = bar
	end
	local button = UiKit.Shortcut(name, if name == "ControlsButton" then "KEYS" else title, key)
	button.Size = UDim2.fromOffset(92, 34)
	button.Position = UDim2.fromOffset((1 - slot) * 100, 0) -- further ones to the left of it
	button.Parent = guide
	return button
end

-- Menus that belong together share one row of tabs at the top of the screen (Garage + Boxes,
-- Career + Leaderboard, Settings + help and photo), so the driving HUD needs one button each.
type Tab = { order: number, button: TextButton, panel: GuiObject?, set: ((boolean) -> ())? }
type TabRow = { row: Frame, tabs: { Tab } }
local tabRows: { [string]: TabRow } = {}
local tabGui: ScreenGui? = nil

local function tabRow(group: string): TabRow
	local found = tabRows[group]
	if found then
		return found
	end
	local gui = tabGui
	if not gui then
		local made = Instance.new("ScreenGui")
		made.Name = "AbdurTabs"
		made.ResetOnSpawn = false
		made.IgnoreGuiInset = true
		made.DisplayOrder = 48 -- over the full-screen panels (45)
		made:SetAttribute("Owner", "Abdur")
		made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		tabGui = made
		gui = made
	end
	local row = Instance.new("Frame")
	row.Name = group
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.new(0.5, 0, 0, math.max(24, GuiService:GetGuiInset().Y / 2))
	row.Size = UDim2.fromOffset(0, 36)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.BackgroundTransparency = 1
	row.Visible = false
	row.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = row
	local made: TabRow = { row = row, tabs = {} }
	tabRows[group] = made
	return made
end

local function paintTabs(group: TabRow)
	local shown = false
	for _, tab in group.tabs do
		local on = tab.panel ~= nil and tab.panel.Visible
		shown = shown or on
		tab.button:SetAttribute("On", on)
	end
	group.row.Visible = shown
end

local function addTab(group: string, order: number, button: TextButton, width: number): Tab
	local rows = tabRow(group)
	button.LayoutOrder = order
	button.Size = UDim2.fromOffset(width, 36)
	button.Parent = rows.row
	local tab: Tab = { order = order, button = button }
	table.insert(rows.tabs, tab)
	return tab
end

local function hideTabInMenu(button: TextButton)
	local player = Players.LocalPlayer
	local function show()
		button.Visible = not player:GetAttribute("InMenu")
	end
	player:GetAttributeChangedSignal("InMenu"):Connect(show)
	show()
end

-- A tab that shows `panel`. `set` opens or closes it (the panel's own function).
function UiKit.PanelTab(
	group: string,
	order: number,
	label: string,
	key: string,
	panel: GuiObject,
	set: (boolean) -> (),
	notInMenu: boolean? -- true: nothing to show in the main menu, so no tab there
)
	local button = UiKit.Shortcut(label .. "Tab", label, if UiKit.IsCompact() then "" else key, true)
	local tab = addTab(group, order, button, if UiKit.IsCompact() then 104 else 172)
	tab.panel, tab.set = panel, set
	if notInMenu then
		hideTabInMenu(button)
	end
	local rows = tabRows[group]
	button.Activated:Connect(function()
		if panel.Visible then
			return
		end
		for _, other in rows.tabs do
			if other ~= tab and other.panel and other.panel.Visible and other.set then
				other.set(false)
			end
		end
		set(true)
	end)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		paintTabs(rows)
	end)
	paintTabs(rows)
end

-- A tab that closes the open panel and then does something on the driving HUD (photo, controls).
-- Hidden in the main menu, where there is nothing to do it to. Connect to its Activated.
function UiKit.ActionTab(group: string, order: number, name: string, label: string, key: string): TextButton
	local button = UiKit.Shortcut(name, label, if UiKit.IsCompact() then "" else key, true)
	addTab(group, order, button, if UiKit.IsCompact() then 104 else 172)
	local rows = tabRows[group]
	button.Activated:Connect(function()
		for _, other in rows.tabs do
			if other.panel and other.panel.Visible and other.set then
				other.set(false)
			end
		end
	end)
	hideTabInMenu(button)
	return button
end

-- Adds a button to the shared menu bar. `order` sets its slot (1 = first).
-- Compact layouts drop the key hint, e.g. "GARAGE (G)" -> "GARAGE".
function UiKit.MenuButton(name: string, label: string, keyHint: string, order: number): TextButton
	local compact = UiKit.IsCompact()
	local button = UiKit.Shortcut(name, label, if compact or keyHint == "-" then "" else keyHint)
	button.LayoutOrder = order
	local menu = getMenu()
	button.Parent = menu
	if compact and menuToggle then
		-- Picking an item closes the drop-down so it doesn't sit over the touch buttons.
		button.Activated:Connect(function()
			menu.Visible = false
		end)
	end
	return button
end

-- The Blender model for a car id (ReplicatedStorage/Assets/Nafis/Vehicles/<Skin or Id>),
-- for 3D previews (Garage, mystery box reveal), or nil if it isn't imported.
function UiKit.VehicleTemplate(id: string): Model?
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local skin = id
	local carConfig = ReplicatedStorage:FindFirstChild("Nafis")
	carConfig = carConfig and carConfig:FindFirstChild("CarConfig")
	if carConfig and carConfig:IsA("ModuleScript") then
		local ok, config = pcall(require, carConfig)
		local entry = ok and typeof(config) == "table" and (config :: any).Vehicles and (config :: any).Vehicles[id]
		if ok and typeof((config :: any).SkinFor) == "function" then
			skin = (config :: any).SkinFor(id)
		elseif entry and typeof(entry.Skin) == "string" then
			skin = entry.Skin
		end
	end
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for _, name in { "Nafis", "Vehicles", skin } do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("Model") then node else nil
end

-- Nafis's main menu: hide a HUD ScreenGui while LocalPlayer "InMenu" is true.
function UiKit.HideInMenu(gui: ScreenGui)
	local player = Players.LocalPlayer
	local function apply()
		gui.Enabled = player:GetAttribute("InMenu") ~= true and player:GetAttribute("DeathCameraActive") ~= true
	end
	player:GetAttributeChangedSignal("DeathCameraActive"):Connect(apply)
	apply()
	player:GetAttributeChangedSignal("InMenu"):Connect(apply)
end

-- LocalPlayer "OnFoot" is true whenever you are not in a driver's seat: the speedometer,
-- score, radar, ability pill and accident warning only show while you drive (Abdur 2026-12-22).
-- "Fitting" (the server re-seating the driver) counts as driving, so nothing blinks.
local function watchDriving(player: Player)
	local function follow(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 20)
		if not humanoid or not humanoid:IsA("Humanoid") then
			return
		end
		local function apply()
			if player.Character ~= character then
				return
			end
			local seat = humanoid.SeatPart
			local driving = (seat ~= nil and seat:IsA("VehicleSeat")) or character:GetAttribute("Fitting") == true
			player:SetAttribute("OnFoot", if driving then nil else true)
		end
		humanoid:GetPropertyChangedSignal("SeatPart"):Connect(apply)
		character:GetAttributeChangedSignal("Fitting"):Connect(apply)
		apply()
	end
	player:SetAttribute("OnFoot", true)
	player.CharacterAdded:Connect(follow)
	if player.Character then
		task.spawn(follow, player.Character)
	end
end
if Players.LocalPlayer then
	watchDriving(Players.LocalPlayer)
end

-- One big panel at a time (Garage, Career, Settings, How to play): when a registered
-- panel becomes visible, the others close. Play-test screenshot 2026-11-11: Career opened
-- on top of the Garage and both stayed up.
-- While one is up, LocalPlayer "AbdurPanelOpen" is true and the HUD steps aside
-- (UiKit.HideWhenBusy), so nothing draws over or under the panel. None opens over Nafis's
-- tuning screen (LocalPlayer "InTuning"), and starting tuning closes them.
local exclusivePanels: { GuiObject } = {}
-- A soft dark layer between the open panel and whatever is behind it (main menu, HUD), so the
-- two never read as one crowded screen. It takes no clicks.
local scrim: Frame? = nil
local function setScrim(over: GuiObject?)
	local on = over ~= nil
	local shade = scrim
	if not shade then
		if not on then
			return
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "AbdurScrim"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		shade = Instance.new("Frame")
		shade.Name = "Shade"
		shade.Size = UDim2.fromScale(1, 1)
		shade.BackgroundColor3 = Color3.fromRGB(4, 3, 10)
		shade.BackgroundTransparency = 1
		shade.BorderSizePixel = 0
		shade.Parent = gui
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		scrim = shade
	end
	-- Just under the panel's own screen, whichever layer that is on.
	local screen = over and over:FindFirstAncestorOfClass("ScreenGui")
	local layer = (shade :: Frame).Parent :: ScreenGui
	if screen then
		layer.DisplayOrder = screen.DisplayOrder - 1
	end
	TweenService:Create(shade :: Frame, TweenInfo.new(0.18), { BackgroundTransparency = if on then 0.28 else 1 }):Play()
end

local function refreshBusy()
	local open = false
	local top: GuiObject? = nil
	for _, panel in exclusivePanels do
		if panel.Visible then
			open = true
			top = panel
		end
	end
	setScrim(top)
	local player = Players.LocalPlayer
	-- A car showcase (the NITRO preview's side view) keeps the screen clear too.
	open = open or player:GetAttribute("CarShowcase") == true
	if (player:GetAttribute("AbdurPanelOpen") == true) ~= open then
		player:SetAttribute("AbdurPanelOpen", open or nil)
	end
end
local tuningWatched = false
local PANEL_POP = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
function UiKit.ExclusivePanel(panel: GuiObject)
	table.insert(exclusivePanels, panel)
	UiKit.Polish(panel, 14)
	local player = Players.LocalPlayer
	if not tuningWatched then
		tuningWatched = true
		player:GetAttributeChangedSignal("InTuning"):Connect(function()
			if player:GetAttribute("InTuning") then
				for _, other in exclusivePanels do
					other.Visible = false
				end
			end
		end)
		player:GetAttributeChangedSignal("CarShowcase"):Connect(refreshBusy)
	end
	player:GetAttributeChangedSignal("DeathCameraActive"):Connect(function()
		if player:GetAttribute("DeathCameraActive") then
			panel.Visible = false
		end
	end)
	-- Pop open: 92 % -> 100 % with a small spring (skipped if the panel already scales
	-- itself with its own UIScale).
	local pop: UIScale? = nil
	if not panel:FindFirstChildOfClass("UIScale") then
		local made = Instance.new("UIScale")
		made.Name = "Pop"
		made.Parent = panel
		pop = made
	end
	local titled = false
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			if player:GetAttribute("InTuning") or player:GetAttribute("DeathCameraActive") then
				panel.Visible = false -- finish tuning first
				return
			end
			for _, other in exclusivePanels do
				if other ~= panel and other.Visible then
					other.Visible = false
				end
			end
			if not titled then
				titled = true
				UiKit.ArcadeTitles(panel)
			end
			if pop then
				pop.Scale = 0.92
				TweenService:Create(pop, PANEL_POP, { Scale = 1 }):Play()
			end
			UiKit.PlaySound("Open")
		else
			task.defer(function()
				if player:GetAttribute("AbdurPanelOpen") ~= true and not player:GetAttribute("InTuning") then
					UiKit.PlaySound("Close")
				end
			end)
		end
		refreshBusy()
	end)
end

-- Panel titles (TextLabels named "Title") get the arcade face, in brand yellow when they
-- were plain white. Runs once, the first time the panel opens (after it is built).
function UiKit.ArcadeTitles(root: Instance)
	for _, node in root:GetDescendants() do
		if node:IsA("TextLabel") and node.Name == "Title" then
			node.FontFace = UiKit.ArcadeFont
			if node.TextColor3 == UiKit.Colors.Text then
				node.TextColor3 = UiKit.Colors.Accent
			end
		end
	end
end

-- Closes whichever big panel is open (before something else takes the screen, e.g. the coach).
function UiKit.CloseAllPanels()
	for _, panel in exclusivePanels do
		panel.Visible = false
	end
end

-- HUD pieces: hidden while Nafis's main menu is up, while a big panel is open and while
-- tuning, so they never sit on top of (or peek out from under) a panel.
function UiKit.HideWhenBusy(gui: ScreenGui)
	local player = Players.LocalPlayer
	local function apply()
		gui.Enabled = player:GetAttribute("InMenu") ~= true
			and player:GetAttribute("AbdurPanelOpen") ~= true
			and player:GetAttribute("InTuning") ~= true
			and player:GetAttribute("DeathCameraActive") ~= true
	end
	player:GetAttributeChangedSignal("DeathCameraActive"):Connect(apply)
	apply()
	player:GetAttributeChangedSignal("InMenu"):Connect(apply)
	player:GetAttributeChangedSignal("AbdurPanelOpen"):Connect(apply)
	player:GetAttributeChangedSignal("InTuning"):Connect(apply)
end

-- Nafis's main menu buttons set LocalPlayer "OpenPanel" = "Garage" | "Career" | "Settings"
-- (cleared 0.1 s later): run `open` when it names this panel.
function UiKit.OnOpenPanel(name: string, open: () -> ())
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if player:GetAttribute("OpenPanel") == name then
			open()
		end
	end)
end

return UiKit
