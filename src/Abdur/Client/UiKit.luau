--!strict
-- Small UI helpers shared by Abdur's client panels (labels, buttons, money formatting) and
-- the shared menu-button bar (GARAGE / TOP / SETTINGS / HOW TO).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UiKit = {}

-- Modern, clean type for every panel (Builder Sans). Callers may still pass Font = ... for
-- a title or a monospace line.
UiKit.Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
UiKit.BoldFont = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

-- Touch-first device (phone / tablet without a keyboard): layouts switch to compact spots
-- that keep clear of the thumbstick (bottom-left) and Nafis's touch buttons (bottom-right).
function UiKit.IsCompact(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

UiKit.Colors = {
	Panel = Color3.fromRGB(16, 16, 20),
	Row = Color3.fromRGB(30, 30, 36),
	RowHighlight = Color3.fromRGB(44, 40, 18),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(170, 170, 180),
	Accent = Color3.fromRGB(255, 214, 10),
	Good = Color3.fromRGB(40, 170, 90),
	Bad = Color3.fromRGB(255, 70, 70),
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
	edge.Color = Color3.new(1, 1, 1)
	edge.Transparency = 0.82
	edge.Thickness = 1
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
		made.Thickness = 1.5
		made.Color = Color3.fromRGB(120, 120, 140)
		made.Parent = panel
		rim = made
	end
	local rimStroke = rim :: UIStroke
	if not rimStroke:FindFirstChildOfClass("UIGradient") then
		local glow = Instance.new("UIGradient")
		glow.Rotation = 90
		glow.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 160)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(200, 200, 215)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 70, 86)),
		})
		glow.Parent = rimStroke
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

function UiKit.Button(props: { [string]: any }): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = true
	button.FontFace = UiKit.BoldFont
	button.TextColor3 = UiKit.Colors.Text
	button.TextScaled = true
	for key, value in props do
		(button :: any)[key] = value
	end
	UiKit.Corner(button, 8)
	-- Bevel: lit from above. Multiplies whatever BackgroundColor3 the caller sets.
	local shade = Instance.new("UIGradient")
	shade.Name = "Shade"
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 198))
	shade.Parent = button
	local glint = UiKit.Shine(button, 8)
	button.MouseEnter:Connect(glint)
	-- Press feedback: the button sinks a touch while held and springs back on release, so
	-- every UiKit button answers a click with motion (not just a colour change).
	local press = Instance.new("UIScale")
	press.Name = "Press"
	press.Parent = button
	local pressIn = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local pressOut = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(press, pressIn, { Scale = 0.94 }):Play()
	end)
	local function release()
		TweenService:Create(press, pressOut, { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = button
	return button
end

-- Shared menu bar: one ScreenGui "AbdurMenu" for every menu button, so they never stack
-- into other controls. Desktop: a vertical column on the right edge (from 34% height).
-- Compact (touch): a single MENU button in the top-right corner (the player list is hidden
-- there on phones) that drops the buttons down as a list; picking one closes it again.
-- Short phones put Nafis's touch buttons as high as ~70 px from the top, so a permanent
-- grid there would cover them.
local menuFrame: Frame? = nil
local menuToggle: TextButton? = nil

local function getMenu(): Frame
	if menuFrame then
		return menuFrame
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurMenu"
	-- The side buttons stay off while Nafis's main menu is up and while tuning (the tuning
	-- screen is its own full mode; its CLOSE gets you back).
	do
		local player = Players.LocalPlayer
		local function apply()
			gui.Enabled = player:GetAttribute("InMenu") ~= true and player:GetAttribute("InTuning") ~= true
		end
		apply()
		player:GetAttributeChangedSignal("InMenu"):Connect(apply)
		player:GetAttributeChangedSignal("InTuning"):Connect(apply)
	end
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
		grid.CellPadding = UDim2.fromOffset(0, 6)
		grid.FillDirectionMaxCells = 1
	else
		frame.AnchorPoint = Vector2.new(1, 0)
		frame.Position = UDim2.new(1, -12, 0.34, -20)
		frame.Size = UDim2.fromOffset(112, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y -- was 4 slots; 6+ buttons spilled past it
		grid.CellSize = UDim2.fromOffset(112, 40)
		grid.CellPadding = UDim2.fromOffset(0, 8)
		grid.FillDirectionMaxCells = 1
	end
	grid.Parent = frame

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	menuFrame = frame
	return frame
end

-- Adds a button to the shared menu bar. `order` sets its slot (1 = first).
-- Compact layouts drop the key hint, e.g. "GARAGE (G)" -> "GARAGE".
function UiKit.MenuButton(name: string, label: string, keyHint: string, order: number): TextButton
	local compact = UiKit.IsCompact()
	local button = UiKit.Button({
		Name = name,
		LayoutOrder = order,
		BackgroundColor3 = UiKit.Colors.Panel,
		BackgroundTransparency = 0.2,
		Text = if compact then label else `{label} ({keyHint})`,
	})
	-- Same text size on every menu button: TextScaled alone makes short labels ("TOP (L)")
	-- bigger than long ones (play-test screenshot 2026-11-10).
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 15
	textLimit.Parent = button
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
		gui.Enabled = player:GetAttribute("InMenu") ~= true
	end
	apply()
	player:GetAttributeChangedSignal("InMenu"):Connect(apply)
end

-- One big panel at a time (Garage, Career, Settings, How to play): when a registered
-- panel becomes visible, the others close. Play-test screenshot 2026-11-11: Career opened
-- on top of the Garage and both stayed up.
-- While one is up, LocalPlayer "AbdurPanelOpen" is true and the HUD steps aside
-- (UiKit.HideWhenBusy), so nothing draws over or under the panel. None opens over Nafis's
-- tuning screen (LocalPlayer "InTuning"), and starting tuning closes them.
local exclusivePanels: { GuiObject } = {}
local function refreshBusy()
	local open = false
	for _, panel in exclusivePanels do
		if panel.Visible then
			open = true
		end
	end
	local player = Players.LocalPlayer
	-- A car showcase (the NITRO preview's side view) keeps the screen clear too.
	open = open or player:GetAttribute("CarShowcase") == true
	if (player:GetAttribute("AbdurPanelOpen") == true) ~= open then
		player:SetAttribute("AbdurPanelOpen", open or nil)
	end
end
local tuningWatched = false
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
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			if player:GetAttribute("InTuning") then
				panel.Visible = false -- finish tuning first
				return
			end
			for _, other in exclusivePanels do
				if other ~= panel and other.Visible then
					other.Visible = false
				end
			end
		end
		refreshBusy()
	end)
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
	end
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
