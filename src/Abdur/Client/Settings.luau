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
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Keybinds = require(ReplicatedStorage.Shared.Keybinds)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)
local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))

local Colors = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.P
local VOLUME_STEP = 0.1
local ROW_HEIGHT = 56
local SAVE_DELAY = 0.8 -- seconds after the last change before saving
local LOAD_TRIES = 30 -- PlayerSettings.Get() returns nil while the save loads; retry each second

local CAMERA_MODES = { "Chase", "Outside", "Dashboard", "FirstPerson" }
local TRANSMISSIONS = { "Auto", "Manual" }
local CONTROLS = {
	"W / S or arrows: drive and brake",
	"A / D: steer",
	"C: camera view",
	"G: garage   ·   J: career   ·   L: leaderboard   ·   P: settings   ·   H: how to play",
	"Drift, handbrake, nitro and shifting are rebindable below.",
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

local function nextIn(list: { string }, current: string): string
	local index = table.find(list, current) or 0
	return list[index % #list + 1]
end

local function percent(v: number): string
	return `{math.floor(v * 100 + 0.5)}%`
end

function Settings.Start()
	local player = Players.LocalPlayer
	apply()

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurSettings"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 45 -- above Nafis's main menu (40), so it opens from there too
	gui:SetAttribute("Owner", Names.Owner)

	local openButton = UiKit.MenuButton("SettingsButton", "SETTINGS", "P", 4) -- shared menu bar

	local panel = Instance.new("Frame")
	panel.Name = "Settings"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.54, 0.86)
	panel.BackgroundColor3 = Colors.Panel
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	UiKit.ExclusivePanel(panel) -- one big panel at a time
	panel.Parent = gui
	UiKit.Corner(panel, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(300, 300)
	limit.MaxSize = Vector2.new(680, 740)
	limit.Parent = panel

	UiKit.Text({
		Name = "Title",
		Position = UDim2.fromOffset(24, 22),
		Size = UDim2.new(1, -110, 0, 36),
		Font = Enum.Font.GothamBlack,
		Text = "SETTINGS",
		Parent = panel,
	})
	local close = UiKit.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 20),
		Size = UDim2.fromOffset(44, 42),
		BackgroundColor3 = Colors.Row,
		Text = "X",
	})
	close.Parent = panel

	local list = Instance.new("ScrollingFrame")
	list.Name = "Options"
	list.Position = UDim2.fromOffset(24, 76)
	list.Size = UDim2.new(1, -40, 1, -96)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local order = 0
	local refreshers: { () -> () } = {} -- redraw every row after loading the save
	local function row(height: number?): Frame
		order += 1
		local frame = Instance.new("Frame")
		frame.LayoutOrder = order
		frame.Size = UDim2.new(1, -8, 0, height or ROW_HEIGHT)
		frame.BackgroundColor3 = Colors.Row
		frame.Parent = list
		UiKit.Corner(frame, 8)
		return frame
	end

	local function heading(textValue: string)
		order += 1
		UiKit.Text({
			LayoutOrder = order,
			Size = UDim2.new(1, -8, 0, 38), -- the extra height sets sections apart
			TextScaled = false,
			TextSize = 20,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			TextColor3 = Colors.Accent,
			Font = Enum.Font.GothamBlack,
			Text = textValue,
			Parent = list,
		})
	end

	-- Volume row: name, fill bar, - and + buttons (touch friendly, no dragging).
	local function volumeRow(labelText: string, key: string)
		local frame = row()
		UiKit.Text({
			Position = UDim2.new(0, 16, 0.31, 0),
			Size = UDim2.new(0.28, -20, 0.38, 0),
			Text = labelText,
			Parent = frame,
		})
		local back = Instance.new("Frame")
		back.Position = UDim2.fromScale(0.28, 0.39)
		back.Size = UDim2.new(0.6, -118, 0.22, 0)
		back.BackgroundColor3 = Colors.Panel
		back.Parent = frame
		UiKit.Corner(back, 4)
		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = Colors.Good
		fill.BorderSizePixel = 0
		fill.Parent = back
		UiKit.Corner(fill, 4)
		local valueLabel = UiKit.Text({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -120, 0.31, 0),
			Size = UDim2.new(0.11, 0, 0.38, 0),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = frame,
		})
		local function refresh()
			local v: number = valuesByKey[key]
			fill.Size = UDim2.fromScale(v, 1)
			valueLabel.Text = percent(v)
		end
		for i, step in { -VOLUME_STEP, VOLUME_STEP } do
			local b = UiKit.Button({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, if i == 1 then -64 else -10, 0.5, 0),
				Size = UDim2.fromOffset(44, ROW_HEIGHT - 16),
				BackgroundColor3 = Colors.Panel,
				Text = if step < 0 then "-" else "+",
			})
			b.Parent = frame
			b.Activated:Connect(function()
				local v: number = valuesByKey[key]
				valuesByKey[key] = math.clamp(math.floor((v + step) * 10 + 0.5) / 10, 0, 1)
				apply()
				refresh()
				queueSave(key)
			end)
		end
		refresh()
		table.insert(refreshers, refresh)
	end

	-- Choice row: name and a button that cycles through the options.
	local function choiceRow(labelText: string, key: string, options: { string })
		local frame = row()
		UiKit.Text({
			Position = UDim2.new(0, 16, 0.31, 0),
			Size = UDim2.new(0.54, -16, 0.38, 0),
			Text = labelText,
			Parent = frame,
		})
		local b = UiKit.Button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.42, 0, 0, ROW_HEIGHT - 16),
			BackgroundColor3 = Colors.Panel,
			Text = valuesByKey[key],
		})
		b.Parent = frame
		b.Activated:Connect(function()
			valuesByKey[key] = nextIn(options, valuesByKey[key])
			b.Text = valuesByKey[key]
			apply()
			queueSave(key)
		end)
		table.insert(refreshers, function()
			b.Text = valuesByKey[key]
		end)
	end

	-- On/off row for a LocalPlayer attribute (this session only; not in the save schema).
	local function sessionToggleRow(labelText: string, attribute: string)
		local frame = row()
		UiKit.Text({
			Position = UDim2.new(0, 16, 0.31, 0),
			Size = UDim2.new(0.54, -16, 0.38, 0),
			Text = labelText,
			Parent = frame,
		})
		local b = UiKit.Button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.42, 0, 0, ROW_HEIGHT - 16),
			BackgroundColor3 = Colors.Panel,
			Text = "",
		})
		b.Parent = frame
		local function refresh()
			b.Text = if player:GetAttribute(attribute) == false then "Off" else "On"
		end
		b.Activated:Connect(function()
			player:SetAttribute(attribute, player:GetAttribute(attribute) == false)
			refresh()
		end)
		refresh()
	end

	heading("SOUND")
	volumeRow("Master", "Master")
	volumeRow("Engine", "Engine")
	volumeRow("Siren", "Siren")
	volumeRow("Effects", "Effects")
	volumeRow("Weather + city", "Environment")
	volumeRow("Menus", "Menus")
	heading("DEFAULTS")
	choiceRow("Camera view", "CameraMode", CAMERA_MODES)
	choiceRow("Gearbox", "Transmission", TRANSMISSIONS)
	-- Graphics: Auto (low on phones / Roblox graphics 1-4) / Low / High (Shared/Quality).
	local function graphicsRow()
		local frame = row()
		UiKit.Text({
			Position = UDim2.new(0, 16, 0.31, 0),
			Size = UDim2.new(0.54, -16, 0.38, 0),
			Text = "Graphics",
			Parent = frame,
		})
		local b = UiKit.Button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.42, 0, 0, ROW_HEIGHT - 16),
			BackgroundColor3 = Colors.Panel,
			Text = "",
		})
		b.Parent = frame
		local function mode(): string
			local value = player:GetAttribute(Quality.Attribute)
			return if typeof(value) == "string" then value else "Auto"
		end
		local function refresh()
			local current = mode()
			b.Text = if current == "Auto" then (if Quality.Get().low then "Auto (low)" else "Auto (high)") else current
		end
		b.Activated:Connect(function()
			player:SetAttribute(Quality.Attribute, nextIn(Quality.Modes, mode()))
			task.delay(0.1, refresh) -- after Quality has re-picked
		end)
		refresh()
	end

	heading("SCREEN")
	graphicsRow()
	sessionToggleRow("Screen flashes + police lights", Names.Attributes.ScreenLights)
	heading("CONTROLS")
	for _, line in CONTROLS do
		local frame = row(32)
		frame.BackgroundTransparency = 1
		UiKit.Text({
			Position = UDim2.new(0, 10, 0.1, 0),
			Size = UDim2.new(1, -20, 0.8, 0),
			Font = Enum.Font.Gotham,
			TextColor3 = Colors.Muted,
			Text = line,
			Parent = frame,
		})
	end

	-- Keybind row: name and a button that captures the next key press. If that key is
	-- already used by another action, the two swap so no binding is ever lost.
	local function keybindRow(action: Keybinds.Action)
		local frame = row()
		UiKit.Text({
			Position = UDim2.new(0, 16, 0.31, 0),
			Size = UDim2.new(0.54, -16, 0.38, 0),
			Text = Keybinds.Labels[action],
			Parent = frame,
		})
		local b = UiKit.Button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.42, 0, 0, ROW_HEIGHT - 16),
			BackgroundColor3 = Colors.Panel,
			Text = values.Keybinds[action],
		})
		b.Parent = frame
		local function refresh()
			b.Text = if listeningFor == action then "Press a key..." else values.Keybinds[action]
		end
		b.Activated:Connect(function()
			listeningFor = action
			for _, r in refreshers do
				r()
			end
		end)
		table.insert(refreshers, refresh)
	end

	heading("KEYBINDS (click, then press a key)")
	for _, action in Keybinds.Actions do
		keybindRow(action)
	end
	do
		local frame = row()
		local b = UiKit.Button({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -20, 0, ROW_HEIGHT - 16),
			BackgroundColor3 = Colors.Panel,
			Text = "Reset keybinds to default",
		})
		b.Parent = frame
		b.Activated:Connect(function()
			listeningFor = nil
			values.Keybinds = table.clone(Keybinds.Defaults)
			apply()
			queueSave("Keybinds")
			for _, r in refreshers do
				r()
			end
		end)
	end
	heading("Settings are saved to your account.")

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
				for _, refresh in refreshers do
					refresh()
				end
				return
			end
			task.wait(1)
		end
	end)

	local function setOpen(open: boolean)
		panel.Visible = open
	end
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
				for _, refresh in refreshers do
					refresh()
				end
			end
			return
		end
		if not processed and input.KeyCode == TOGGLE_KEY then
			setOpen(not panel.Visible)
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return Settings
