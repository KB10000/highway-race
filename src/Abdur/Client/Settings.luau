--!strict
-- Settings menu (client). SETTINGS menu button or the P key.
--
-- What it controls and how:
--   Volumes: SoundGroups under SoundService.HighwayAudio (master) > Engine, Siren, Effects,
--     Environment (weather, highway / city background, shop ambience), Menus (UiKit clicks).
--     Nested SoundGroups multiply, so the master scales the others. Abdur's siren plays
--     through Siren; Nafis's CarSounds uses Engine and Effects.
--   Default camera and gearbox: LocalPlayer attributes PreferredCameraMode
--     ("Chase" | "Outside" | "Dashboard" | "FirstPerson") and PreferredTransmission
--     ("Auto" | "Manual"); Nafis's camera and car controller follow them live.
--   Saving: loaded from Shared.PlayerSettings on join; every change is saved after a short
--     pause (the server allows 2 saves a second). Controls list: read-only.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Keybinds = require(ReplicatedStorage.Shared.Keybinds)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)
local ArcadeKit = require(script.Parent.ArcadeKit)
local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.P
local SAVE_DELAY = 0.8 -- seconds after the last change before saving
local LOAD_TRIES = 30 -- PlayerSettings.Get() returns nil while the save loads; retry each second

local FIXED_KEYS = {
	{ "Drive and brake", "W  S" },
	{ "Steer", "A  D" },
	{ "Camera view", "C" },
	{ "Garage", "G" },
	{ "Career", "J" },
	{ "Leaderboard", "L" },
	{ "How to play", "H" },
}

local LOOK = {
	Panel = Color3.fromRGB(13, 11, 26),
	Pane = Color3.fromRGB(20, 18, 38),
	Row = Color3.fromRGB(30, 27, 54),
	Line = Color3.fromRGB(46, 42, 77),
	Groove = Color3.fromRGB(5, 4, 12),
	Muted = Color3.fromRGB(181, 175, 210),
	Accent = Color3.fromRGB(168, 136, 255), -- the settings' own colour
}

local Settings = {}

export type Values = {
	Master: number,
	Engine: number,
	Siren: number,
	Effects: number,
	Environment: number, -- weather, traffic / city background, shop ambience
	Menus: number, -- button, panel and prize sounds (UiKit.Sounds)
	CameraMode: string,
	Transmission: string,
	Keybinds: { [string]: string },
}

local values: Values = {
	Master = 1,
	Engine = 1,
	Siren = 1,
	Effects = 1,
	Environment = 1,
	Menus = 1,
	CameraMode = "Chase",
	Transmission = "Auto",
	Keybinds = table.clone(Keybinds.Defaults),
}

-- Set while waiting for the next key press to rebind `listeningFor`; nil otherwise.
local listeningFor: Keybinds.Action? = nil

-- Same table, for reading and writing by key name from the generic rows below.
local valuesByKey: { [string]: any } = values :: any

-- Changes waiting to be saved, and the timer token that saves them.
local pending: { [string]: any } = {}
local saveToken = 0

local function queueSave(key: string)
	pending[key] = valuesByKey[key]
	saveToken += 1
	local token = saveToken
	task.delay(SAVE_DELAY, function()
		if token ~= saveToken or next(pending) == nil then
			return
		end
		local changes = pending
		pending = {}
		pcall(PlayerSettings.Set, changes)
	end)
end

local groups: { [string]: SoundGroup } = {}

local function getGroup(name: string, parent: Instance): SoundGroup
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = name
	group:SetAttribute("Owner", Names.Owner)
	group.Parent = parent
	return group
end

-- Mix gain per channel on top of the player's slider (play-test 2026-11-13: "too quiet, needs
-- more impact and depth"). A slider at 100% plays the channel at this gain.
-- Environment: background was too loud (Nafis 2026-11-26).
local CHANNEL_GAIN = { Master = 1, Engine = 2.2, Siren = 1, Effects = 1.6, Environment = 0.6, Menus = 1.6 }
local CHANNELS = { "Engine", "Siren", "Effects", "Environment", "Menus" }

local function addEffect(group: SoundGroup, className: string, props: { [string]: any })
	if group:FindFirstChild("Mix" .. className) then
		return
	end
	local effect = Instance.new(className)
	effect.Name = "Mix" .. className
	for key, value in props do
		(effect :: any)[key] = value
	end
	effect.Parent = group
end

-- The SoundGroup for a channel ("Engine", "Siren", "Effects"), creating the tree if needed.
function Settings.GetSoundGroup(channel: string): SoundGroup
	if not groups.Master then
		groups.Master = getGroup("HighwayAudio", SoundService)
		for _, name in CHANNELS do
			groups[name] = getGroup(name, groups.Master)
		end
		-- Depth: low-end boost on engines and impacts; a master compressor keeps the louder
		-- mix from clipping when crashes, sirens and engines stack.
		addEffect(groups.Engine, "EqualizerSoundEffect", { LowGain = 7, MidGain = 1.5, HighGain = -1, Priority = 5 })
		addEffect(groups.Effects, "EqualizerSoundEffect", { LowGain = 6, MidGain = 1, HighGain = 0, Priority = 5 })
		addEffect(
			groups.Master,
			"CompressorSoundEffect",
			{ Threshold = -4, Ratio = 4, Attack = 0.005, Release = 0.12, GainMakeup = 0, Priority = 5 }
		)
	end
	return groups[channel] or groups.Master
end

local function apply()
	Settings.GetSoundGroup("Master").Volume = values.Master * CHANNEL_GAIN.Master
	for _, channel in CHANNELS do
		Settings.GetSoundGroup(channel).Volume = valuesByKey[channel] * CHANNEL_GAIN[channel]
	end
	local player = Players.LocalPlayer
	player:SetAttribute("PreferredCameraMode", values.CameraMode)
	player:SetAttribute("PreferredTransmission", values.Transmission)
	for _, action in Keybinds.Actions do
		player:SetAttribute(`Keybind{action}`, values.Keybinds[action])
	end
end

local function percent(v: number): string
	return `{math.floor(v * 100 + 0.5)}%`
end

-- "LeftShift" -> "LEFT SHIFT"
local function keyLabel(name: string): string
	return (name:gsub("(%l)(%u)", "%1 %2")):upper()
end

local function frame(props: { [string]: any }): Frame
	props.BorderSizePixel = 0
	return ArcadeKit.Frame(props)
end

function Settings.Start()
	local player = Players.LocalPlayer
	apply()
	-- Studio tests: workspace attribute DevCompact shows the phone layout on a PC.
	local compact = UiKit.IsCompact() or (RunService:IsStudio() and workspace:GetAttribute("DevCompact") == true)

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurSettings"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 45 -- above Nafis's main menu (40), so it opens from there too
	gui:SetAttribute("Owner", Names.Owner)

	local openButton = UiKit.MenuButton("SettingsButton", "SETTINGS", "P", 4) -- shared menu bar

	-- Full screen, the garage's and the boxes' sibling: sections down the left, one page at a
	-- time on the right. Laid out in design units; `root` is scaled to fit every screen.
	local panel = frame({
		Name = "Settings",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Active = true,
		Visible = false,
		Parent = gui,
	})
	panel:SetAttribute("AbdurPolished", true) -- edge to edge, so no rim or rounded corners
	UiKit.ExclusivePanel(panel) -- one big panel at a time
	frame({
		Position = UDim2.fromOffset(-240, -240),
		Size = UDim2.new(1, 480, 1, 480),
		BackgroundColor3 = LOOK.Panel,
		Active = true,
		ZIndex = 0,
		Parent = panel,
	})
	local DESIGN = if compact then Vector2.new(900, 430) else Vector2.new(1360, 860)
	local root = frame({ Name = "Root", BackgroundTransparency = 1, Parent = panel })
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root
	local function fitRoot()
		local top = GuiService:GetGuiInset().Y -- clear of Roblox's own top bar
		local size = gui.AbsoluteSize - Vector2.new(0, top)
		if size.X < 10 or size.Y < 10 then
			return
		end
		local scale = math.min(size.X / DESIGN.X, size.Y / DESIGN.Y)
		rootScale.Scale = scale
		root.Position = UDim2.fromOffset(0, top)
		root.Size = UDim2.fromOffset(size.X / scale, size.Y / scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRoot)

	local HEAD = if compact then 52 else 84
	local SIDE = if compact then 190 else 300
	local PAD = if compact then 14 else 28
	local EDGE = if compact then 22 else 64 -- the page's own margin
	local TOP = if compact then 58 else 116 -- where a page's rows start
	local ROW = if compact then 50 else 76
	local LABEL = if compact then 150 else 200
	local small = if compact then 15 else 19
	local body = if compact then 18 else 23

	local function words(props: { [string]: any }): TextLabel
		props.TextScaled = false
		return UiKit.Text(props)
	end

	-- Header -----------------------------------------------------------------------------------
	frame({ Size = UDim2.new(1, 0, 0, HEAD), BackgroundColor3 = LOOK.Pane, Parent = root })
	frame({
		Position = UDim2.fromOffset(0, HEAD),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = LOOK.Line,
		ZIndex = 2,
		Parent = root,
	})
	local slab = frame({
		Position = UDim2.fromOffset(-60, 0),
		Size = UDim2.fromOffset(if compact then 266 else 400, HEAD),
		BackgroundColor3 = LOOK.Accent,
		ZIndex = 2,
		Parent = root,
	})
	ArcadeKit.Slant(slab, 14, false, true, HEAD)
	words({
		Name = "Heading",
		Position = UDim2.fromOffset(PAD, 0),
		Size = UDim2.fromOffset(300, HEAD),
		FontFace = UiKit.ArcadeFont,
		TextColor3 = Colors.Ink,
		TextSize = if compact then 27 else 42,
		Text = "SETTINGS",
		ZIndex = 4,
		Parent = root,
	})
	local close = UiKit.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -PAD, 0, HEAD / 2),
		Size = UDim2.fromOffset(if compact then 44 else 54, if compact then 40 else 54),
		BackgroundColor3 = Colors.Bad,
		TextScaled = false,
		TextSize = if compact then 20 else 26,
		Text = "X",
		ZIndex = 3,
	})
	close.Parent = root

	-- Sections -----------------------------------------------------------------------------------
	local side = frame({
		Name = "Sections",
		Position = UDim2.fromOffset(0, HEAD + 2),
		Size = UDim2.new(0, SIDE, 1, -(HEAD + 2)),
		BackgroundColor3 = LOOK.Pane,
		Parent = root,
	})
	frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = LOOK.Line,
		Parent = side,
	})
	words({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, PAD, 1, if compact then -10 else -24),
		Size = UDim2.new(1, -PAD, 0, 24),
		TextColor3 = LOOK.Muted,
		TextSize = small - 1,
		Text = "Saved to your account",
		Parent = side,
	})

	-- Our own little drawings, made of plain bars so they can take any colour.
	local function icon(kind: string, parent: Instance): { any }
		local parts: { any } = {}
		local holder = frame({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, PAD, 0.5, 0),
			Size = UDim2.fromOffset(28, 28),
			BackgroundTransparency = 1,
			ZIndex = 4,
			Parent = parent,
		})
		local iconScale = Instance.new("UIScale")
		iconScale.Scale = if compact then 0.8 else 1
		iconScale.Parent = holder
		local function bar(x: number, y: number, w: number, h: number, round: number?): Frame
			local b = frame({
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w, h),
				ZIndex = 4,
				Parent = holder,
			})
			if round then
				UiKit.Corner(b, round)
			end
			table.insert(parts, b)
			return b
		end
		local function outline(b: Frame, thick: number)
			b.BackgroundTransparency = 1
			local s = Instance.new("UIStroke")
			s.Thickness = thick
			s.Parent = b
			table.insert(parts, s)
		end
		if kind == "Sound" then
			for i, h in { 10, 22, 28, 16, 8 } do
				bar((i - 1) * 6, 14 - h / 2, 4, h)
			end
		elseif kind == "Screen" then
			outline(bar(2, 4, 24, 15), 3)
			bar(11, 20, 6, 4)
			bar(6, 24, 16, 3)
		elseif kind == "Driving" then
			outline(bar(3, 3, 22, 22, 11), 3)
			bar(3, 11, 22, 5)
			bar(12, 14, 4, 10)
		else
			outline(bar(2, 6, 24, 16), 3)
			for i = 0, 3 do
				bar(5 + i * 5, 9, 3, 3)
			end
			bar(8, 16, 12, 3)
		end
		return parts
	end

	local pages: { [string]: Frame } = {}
	local tabs: { [string]: { box: Frame, label: TextLabel, icon: { any } } } = {}
	local shown = ""
	local function showPage(id: string)
		if shown == id then
			return
		end
		shown = id
		for name, page in pages do
			page.Visible = name == id
		end
		for name, tab in tabs do
			local on = name == id
			tab.box.Visible = on
			tab.label.TextColor3 = if on then Colors.Ink else LOOK.Muted
			for _, piece in tab.icon do
				if piece:IsA("UIStroke") then
					piece.Color = tab.label.TextColor3
				else
					piece.BackgroundColor3 = tab.label.TextColor3
				end
			end
		end
		ArcadeKit.SlideIn(pages[id], 46)
	end
	local TAB = if compact then 50 else 76
	for order, id in { "Sound", "Screen", "Driving", "Keys" } do
		local hit = Instance.new("TextButton")
		hit.Name = id
		hit.Position = UDim2.fromOffset(0, (if compact then 14 else 32) + (order - 1) * (TAB + 4))
		hit.Size = UDim2.new(1, -2, 0, TAB)
		hit.BackgroundTransparency = 1
		hit.AutoButtonColor = false
		hit.Text = ""
		hit.Parent = side
		local box = frame({
			Position = UDim2.fromOffset(-30, 0),
			Size = UDim2.new(1, 26, 1, 0),
			BackgroundColor3 = LOOK.Accent,
			ZIndex = 2,
			Parent = hit,
		})
		ArcadeKit.Slant(box, 14, false, true, TAB)
		local label = words({
			Position = UDim2.fromOffset(PAD + (if compact then 34 else 48), 0),
			Size = UDim2.new(1, -PAD, 1, 0),
			FontFace = UiKit.ArcadeFont,
			TextSize = if compact then 18 else 25,
			Text = id:upper(),
			ZIndex = 4,
			Parent = hit,
		})
		tabs[id] = { box = box, label = label, icon = icon(id, hit) }
		UiKit.Juice(hit)
		hit.Activated:Connect(function()
			showPage(id)
		end)

		local page = frame({
			Name = id .. "Page",
			Position = UDim2.fromOffset(SIDE + EDGE, HEAD + 2),
			Size = UDim2.new(1, -(SIDE + EDGE * 2), 1, -(HEAD + 2)),
			BackgroundTransparency = 1,
			Visible = false,
			Parent = root,
		})
		words({
			Name = "PageTitle",
			Position = UDim2.fromOffset(0, if compact then 10 else 34),
			Size = UDim2.new(1, 0, 0, if compact then 40 else 60),
			FontFace = UiKit.ArcadeFont,
			TextSize = if compact then 26 else 40,
			Text = id:upper(),
			Parent = page,
		})
		pages[id] = page
	end

	-- Rows ---------------------------------------------------------------------------------------
	local refreshers: { () -> () } = {} -- redraw every row after loading the save
	local function refreshAll()
		for _, refresh in refreshers do
			refresh()
		end
	end
	local rowCount: { [Instance]: number } = {}
	local function row(page: Instance, name: string, height: number?): Frame
		local index = rowCount[page] or 0
		rowCount[page] = index + 1
		local tall = height or ROW
		local r = frame({
			Name = name,
			Position = UDim2.fromOffset(0, TOP + index * tall),
			Size = UDim2.new(1, 0, 0, tall),
			BackgroundTransparency = 1,
			Parent = page,
		})
		words({
			Size = UDim2.new(0, LABEL, 1, 0),
			FontFace = UiKit.BoldFont,
			TextSize = body,
			Text = name,
			Parent = r,
		})
		frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = LOOK.Line,
			Parent = r,
		})
		return r
	end

	-- A slider: press anywhere along it or drag. Snaps to 5%, ticking as it goes.
	local function volumeRow(name: string, key: string)
		local r = row(pages.Sound, name)
		local gutter = if compact then 62 else 100
		local track = frame({
			Name = "Track",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, LABEL + 10, 0.5, 0),
			Size = UDim2.new(1, -(LABEL + 10 + gutter), 0, if compact then 10 else 14),
			BackgroundColor3 = LOOK.Groove,
			Parent = r,
		})
		local fill = frame({ BackgroundColor3 = LOOK.Accent, Size = UDim2.fromScale(1, 1), Parent = track })
		local tall = if compact then 32 else 46
		local handle = frame({
			Name = "Handle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(if compact then 22 else 30, tall),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 3,
			Parent = track,
		})
		ArcadeKit.Slant(handle, 14, true, true, tall)
		local number = words({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, gutter, 1, 0),
			FontFace = UiKit.ArcadeFont,
			TextSize = if compact then 17 else 22,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "",
			Parent = r,
		})
		local function refresh()
			local v: number = valuesByKey[key]
			fill.Size = UDim2.fromScale(v, 1)
			handle.Position = UDim2.fromScale(v, 0.5)
			number.Text = percent(v)
			number.TextColor3 = if v == 0 then LOOK.Muted else Colors.Text
		end
		local function set(v: number)
			v = math.clamp(math.floor(v * 20 + 0.5) / 20, 0, 1)
			if v == valuesByKey[key] then
				return
			end
			valuesByKey[key] = v
			apply()
			refresh()
			queueSave(key)
			UiKit.PlaySound("Tick", 0.8 + v * 0.5)
		end
		-- Taller than the line, so a thumb can grab it.
		local grab = frame({
			Name = "Grab",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 34, 0, ROW - 4),
			BackgroundTransparency = 1,
			Active = true,
			Selectable = true,
			ZIndex = 5,
			Parent = track,
		})
		grab.NextSelectionLeft = grab
		grab.NextSelectionRight = grab
		local holding: InputObject? = nil
		local function follow(input: InputObject)
			set((input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X))
		end
		local press = Instance.new("UIScale")
		press.Parent = handle
		grab.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				holding = input
				press.Scale = 1.14
				follow(input)
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			local held = holding
			if not held then
				return
			end
			if input == held or (held.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType == Enum.UserInputType.MouseMovement) then
				follow(input)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			local held = holding
			if held and (input == held or input.UserInputType == held.UserInputType) then
				holding = nil
				press.Scale = 1
			end
		end)
		UserInputService.InputBegan:Connect(function(input) -- gamepad: d-pad left / right
			if GuiService.SelectedObject == grab then
				local way = if input.KeyCode == Enum.KeyCode.DPadLeft
					then -0.05
					elseif input.KeyCode == Enum.KeyCode.DPadRight then 0.05
					else 0
				if way ~= 0 then
					set(valuesByKey[key] + way)
				end
			end
		end)
		refresh()
		table.insert(refreshers, refresh)
	end

	-- Every choice laid out side by side: one tap picks.
	local function choiceRow(
		page: Instance,
		name: string,
		options: { { string } },
		get: () -> string,
		set: (string) -> ()
	): () -> ()
		local r = row(page, name)
		local tall = if compact then 36 else 50
		local holder = frame({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, LABEL + 10, 0.5, 0),
			Size = UDim2.new(1, -(LABEL + 10), 0, tall),
			BackgroundTransparency = 1,
			Parent = r,
		})
		local buttons: { [string]: { box: Frame, label: TextLabel } } = {}
		local function refresh()
			local now = get()
			for id, b in buttons do
				b.box.BackgroundColor3 = if id == now then Color3.new(1, 1, 1) else LOOK.Row
				b.label.TextColor3 = if id == now then Colors.Ink else LOOK.Muted
			end
		end
		for i, option in options do
			local hit = Instance.new("TextButton")
			hit.Name = option[1]
			hit.Position = UDim2.new((i - 1) / #options, 0, 0, 0)
			hit.Size = UDim2.new(1 / #options, if compact then 2 else 4, 1, 0)
			hit.BackgroundTransparency = 1
			hit.AutoButtonColor = false
			hit.Text = ""
			hit.Parent = holder
			local box = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = LOOK.Row, Parent = hit })
			ArcadeKit.Slant(box, 14, true, true, tall)
			local label = words({
				Size = UDim2.fromScale(1, 1),
				FontFace = UiKit.BoldFont,
				TextSize = if compact then 16 else 21,
				TextXAlignment = Enum.TextXAlignment.Center,
				Text = option[2],
				ZIndex = 3,
				Parent = hit,
			})
			buttons[option[1]] = { box = box, label = label }
			UiKit.Juice(hit)
			hit.Activated:Connect(function()
				if get() ~= option[1] then
					set(option[1])
					refresh()
					ArcadeKit.Flash(box, 14, tall)
				end
			end)
		end
		refresh()
		table.insert(refreshers, refresh)
		return refresh
	end
	-- A quiet line under the last row of a page.
	local function note(page: Instance, y: number, text: string): TextLabel
		return words({
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 26),
			TextSize = small,
			TextColor3 = LOOK.Muted,
			Text = text,
			Parent = page,
		})
	end

	volumeRow("Master", "Master")
	volumeRow("Engine", "Engine")
	volumeRow("Siren", "Siren")
	volumeRow("Effects", "Effects")
	volumeRow("Weather + city", "Environment")
	volumeRow("Menus", "Menus")

	-- Screen: graphics (Shared/Quality) and the flashing lights. Both last this visit only.
	local function mode(): string
		local value = player:GetAttribute(Quality.Attribute)
		return if typeof(value) == "string" then value else "Auto"
	end
	local graphicsNote: TextLabel
	local function describe()
		graphicsNote.Text = if mode() == "Auto"
			then `Auto is running {if Quality.Get().low then "Low" else "High"} on this device. These two reset when you leave.`
			else "These two reset when you leave."
	end
	local qualities = {}
	for _, id in Quality.Modes do
		table.insert(qualities, { id, id })
	end
	choiceRow(pages.Screen, "Graphics", qualities, mode, function(id)
		player:SetAttribute(Quality.Attribute, id)
		task.delay(0.1, describe) -- after Quality has re-picked
	end)
	local lights = Names.Attributes.ScreenLights
	choiceRow(pages.Screen, "Flashing lights", { { "On", "On" }, { "Off", "Off" } }, function()
		return if player:GetAttribute(lights) == false then "Off" else "On"
	end, function(id)
		player:SetAttribute(lights, id == "On")
	end)
	graphicsNote = note(pages.Screen, TOP + ROW * 2 + 14, "")
	describe()

	local function saved(key: string): (() -> string, (string) -> ())
		return function()
			return valuesByKey[key]
		end, function(id)
			valuesByKey[key] = id
			apply()
			queueSave(key)
		end
	end
	local getCamera, setCamera = saved("CameraMode")
	choiceRow(pages.Driving, "Camera", {
		{ "Chase", "Chase" },
		{ "Outside", "Outside" },
		{ "Dashboard", "Dashboard" },
		{ "FirstPerson", "First person" },
	}, getCamera, setCamera)
	local getGearbox, setGearbox = saved("Transmission")
	choiceRow(pages.Driving, "Gearbox", { { "Auto", "Auto" }, { "Manual", "Manual" } }, getGearbox, setGearbox)
	note(pages.Driving, TOP + ROW * 2 + 14, "The camera and gearbox you start with every time you play.")

	-- Keys: yours to change on the left, the fixed ones on the right.
	local KEYROW = if compact then 43 else 60
	local function column(x: number): Frame
		return frame({
			Position = UDim2.fromScale(x, 0),
			Size = UDim2.new(0.5, if compact then -14 else -32, 1, 0),
			BackgroundTransparency = 1,
			Parent = pages.Keys,
		})
	end
	local function widen(r: Frame) -- these rows need the label's room, not the slider's
		for _, child in r:GetChildren() do
			if child:IsA("TextLabel") then
				child.Size = UDim2.new(1, -120, 1, 0)
				child.TextSize = if compact then 18 else 20
			end
		end
	end
	local mine, fixed = column(0), column(0.5)
	fixed.Position = UDim2.new(0.5, if compact then 14 else 32, 0, 0)
	for _, action in Keybinds.Actions do
		local r = row(mine, Keybinds.Labels[action], KEYROW)
		widen(r)
		local cap = UiKit.Button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.fromOffset(if compact then 104 else 150, KEYROW - (if compact then 8 else 14)),
			BackgroundColor3 = LOOK.Row,
			TextScaled = false,
			TextSize = if compact then 16 else 18,
			Text = "",
		})
		cap.Parent = r
		local function refresh()
			local listening = listeningFor == action
			cap.Text = if listening then "PRESS A KEY" else keyLabel(values.Keybinds[action])
			cap.BackgroundColor3 = if listening then LOOK.Accent else LOOK.Row
			cap.TextColor3 = if listening then Colors.Ink else Colors.Text
		end
		cap.Activated:Connect(function()
			listeningFor = action
			refreshAll()
		end)
		refresh()
		table.insert(refreshers, refresh)
	end
	local reset = UiKit.Button({
		Name = "Reset",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, if compact then 12 else 40),
		Size = UDim2.fromOffset(if compact then 140 else 210, if compact then 34 else 48),
		BackgroundColor3 = LOOK.Row,
		TextScaled = false,
		TextSize = if compact then 14 else 18,
		Text = "RESET KEYS",
	})
	reset.Parent = pages.Keys
	reset.Activated:Connect(function()
		listeningFor = nil
		values.Keybinds = table.clone(Keybinds.Defaults)
		apply()
		queueSave("Keybinds")
		refreshAll()
	end)
	for _, line in FIXED_KEYS do
		local r = row(fixed, line[1], KEYROW)
		widen(r)
		words({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 120, 1, 0),
			FontFace = UiKit.ArcadeFont,
			TextSize = if compact then 18 else 20,
			TextColor3 = LOOK.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = line[2],
			Parent = r,
		})
	end
	showPage("Sound")

	-- Load the saved settings (nil while the save is still loading, so retry).
	task.spawn(function()
		for _ = 1, LOAD_TRIES do
			local ok, saved = pcall(PlayerSettings.Get)
			if ok and typeof(saved) == "table" then
				for key in values do
					local v = (saved :: any)[key]
					-- Keep a local change made before the save loaded; it'll be saved next.
					if key == "Keybinds" then
						if pending.Keybinds == nil then
							values.Keybinds = Keybinds.Resolve(if typeof(v) == "table" then v else nil)
						end
					elseif v ~= nil and pending[key] == nil then
						valuesByKey[key] = v
					end
				end
				apply()
				refreshAll()
				return
			end
			task.wait(1)
		end
	end)

	local function setOpen(open: boolean)
		panel.Visible = open
	end
	UiKit.PanelTab("Settings", 1, "SETTINGS", "P", panel, setOpen)
	UiKit.OnOpenPanel("Settings", function()
		setOpen(true)
	end)
	openButton.Activated:Connect(function()
		setOpen(not panel.Visible)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if listeningFor and not panel.Visible then
			listeningFor = nil -- closed without choosing
			refreshAll()
		end
		if listeningFor then
			local action = listeningFor
			if input.UserInputType == Enum.UserInputType.Keyboard then
				listeningFor = nil
				local keyName = input.KeyCode.Name
				if keyName ~= "Escape" and Keybinds.IsValidKeyName(keyName) then
					-- Swap rather than leaving two actions on the same key.
					for otherAction, bound in values.Keybinds do
						if otherAction ~= action and bound == keyName then
							values.Keybinds[otherAction] = values.Keybinds[action]
						end
					end
					values.Keybinds[action] = keyName
					apply()
					queueSave("Keybinds")
				end
				refreshAll()
			end
			return
		end
		if not processed and input.KeyCode == TOGGLE_KEY then
			setOpen(not panel.Visible)
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	fitRoot()
end

return Settings
