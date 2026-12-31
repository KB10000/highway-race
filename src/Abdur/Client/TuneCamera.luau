--!strict
-- The tuning shop's camera and car card (Abdur 2026-12-24: "hold and drag the camera around and
-- zoom in and zoom out and check the information along with tuning settings while looking around").
-- Nafis/Client/TuningShop owns the tabs and gives each one a view (yaw, pitch, distance, focus);
-- this turns that into a smooth camera the player can move at any time:
--   mouse    hold left and drag = look round, hold right and drag = slide, wheel = zoom,
--            double-click = back to the tab's view
--   touch    one finger = look round, two fingers = pinch to zoom and slide, double-tap = reset
--   gamepad  right stick = look round, triggers = zoom, click the right stick = reset
-- Every value eases by time (same feel at any frame rate) and a drag keeps a little spin. The eye
-- stays inside the private bay (attributes CamCentre / CamHalf, Server/TuneBays), above the floor
-- and outside the car. The card on the right shows the car's numbers with the tune on it.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UiKit = require(script.Parent.UiKit) :: any
local ArcadeLook = require(script.Parent.ArcadeLook) :: any

local TuneCamera = {}
TuneCamera.__index = TuneCamera

export type View = { yaw: number, pitch: number, dist: number, focusY: number, focusZ: number }
-- the car, the tab's view, and how much of the opening sweep is left (1 -> 0)
export type Source = () -> (Model?, View, number)

local DRAG = 0.0075 -- radians per pixel
local PAN = 0.0016 -- share of the distance per pixel
local ZOOM_STEP = 0.88
local ZOOM_MIN, ZOOM_MAX = 0.4, 2.4
local PITCH_MIN, PITCH_MAX = math.rad(-14), math.rad(78)
local SPIN_FADE = 4.5 -- how fast a flick dies out
local FLOOR_GAP = 0.9
local TAP_SECS, TAP_PIXELS = 0.32, 12

local player = Players.LocalPlayer

local function ease(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

local function shortest(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

function TuneCamera.new(gui: ScreenGui, panel: GuiObject)
	local self = setmetatable({
		gui = gui,
		panel = panel,
		source = nil :: Source?,
		connections = {} :: { RBXScriptConnection },
		-- what the player asked for, and where the camera is on its way there
		goal = { yaw = 0, pitch = 0, zoom = 1, panX = 0, panY = 0 },
		now = { yaw = 0, pitch = 0, zoom = 1, panX = 0, panY = 0 },
		view = nil :: View?,
		spinYaw = 0,
		spinPitch = 0,
		mode = nil :: string?, -- "look" / "slide" while a mouse button is held
		touches = {} :: { [InputObject]: Vector2 },
		lastTap = 0,
		lastTapAt = Vector2.zero,
		dist = 20,
		size = Vector3.new(8, 5, 18),
		offset = CFrame.identity,
		measured = 0,
		used = {} :: { [string]: boolean },
	}, TuneCamera)
	self:_buildUi()
	return self
end

function TuneCamera.Reset(self: any)
	local goal = self.goal
	self.now.yaw = shortest(self.now.yaw)
	goal.yaw, goal.pitch, goal.zoom, goal.panX, goal.panY = 0, 0, 1, 0, 0
	self.spinYaw, self.spinPitch = 0, 0
end

local function overPanel(self: any, at: Vector2): boolean
	local panel: GuiObject = self.panel
	if not panel.Visible or not self.gui.Enabled then
		return false
	end
	-- input positions leave the top bar out, AbsolutePosition in this gui does not
	local p = at + GuiService:GetGuiInset() - panel.AbsolutePosition
	local s = panel.AbsoluteSize
	return p.X >= 0 and p.Y >= 0 and p.X <= s.X and p.Y <= s.Y
end

local function mark(self: any, what: string)
	self.used[what] = true
	if self.used.look and self.used.zoom then
		self:_hint(false)
	end
end

local function look(self: any, dx: number, dy: number)
	local goal = self.goal
	goal.yaw -= dx * DRAG
	goal.pitch += dy * DRAG * 0.8
	mark(self, "look")
end

local function slide(self: any, dx: number, dy: number)
	local goal, reach = self.goal, self.size.Z * 0.5
	goal.panX = math.clamp(goal.panX - dx * PAN * self.dist, -reach, reach)
	goal.panY = math.clamp(goal.panY + dy * PAN * self.dist, -self.size.Y * 0.6, self.size.Y * 1.6)
end

local function zoom(self: any, factor: number)
	self.goal.zoom = math.clamp(self.goal.zoom * factor, ZOOM_MIN, ZOOM_MAX)
	mark(self, "zoom")
end

local function tapped(self: any, at: Vector2)
	local now = os.clock()
	if now - self.lastTap < TAP_SECS and (at - self.lastTapAt).Magnitude < TAP_PIXELS then
		self.lastTap = 0
		self:Reset()
	else
		self.lastTap, self.lastTapAt = now, at
	end
end

local function twoTouches(self: any): (Vector2?, Vector2?)
	local a: Vector2?, b: Vector2? = nil, nil
	for _, p in self.touches do
		if not a then
			a = p
		elseif not b then
			b = p
		end
	end
	return a, b
end

local function onBegan(self: any, input: InputObject, processed: boolean)
	local at = Vector2.new(input.Position.X, input.Position.Y)
	local kind = input.UserInputType
	if input.KeyCode == Enum.KeyCode.ButtonR3 then
		self:Reset()
	elseif processed or overPanel(self, at) then
		return
	elseif kind == Enum.UserInputType.MouseButton1 then
		self.mode = "look"
		self.spinYaw, self.spinPitch = 0, 0
		tapped(self, at)
	elseif kind == Enum.UserInputType.MouseButton2 or kind == Enum.UserInputType.MouseButton3 then
		self.mode = "slide"
	elseif kind == Enum.UserInputType.Touch then
		self.touches[input] = at
		self.spinYaw, self.spinPitch = 0, 0
		tapped(self, at)
	end
end

local function onChanged(self: any, input: InputObject, processed: boolean)
	local kind = input.UserInputType
	local delta = input.Delta
	if kind == Enum.UserInputType.MouseMovement then
		if self.mode == "look" then
			look(self, delta.X, delta.Y)
		elseif self.mode == "slide" then
			slide(self, delta.X, delta.Y)
		end
	elseif kind == Enum.UserInputType.MouseWheel then
		if not processed and not overPanel(self, Vector2.new(input.Position.X, input.Position.Y)) then
			zoom(self, ZOOM_STEP ^ input.Position.Z)
		end
	elseif kind == Enum.UserInputType.Touch and self.touches[input] then
		local a, b = twoTouches(self)
		self.touches[input] = Vector2.new(input.Position.X, input.Position.Y)
		if a and b then
			local c, d = twoTouches(self)
			if c and d then
				zoom(self, math.clamp((a - b).Magnitude / math.max((c - d).Magnitude, 1), 0.8, 1.25))
				local moved = (c + d - a - b) / 2
				slide(self, moved.X, moved.Y)
			end
		else
			look(self, delta.X, delta.Y)
		end
	end
end

local function onEnded(self: any, input: InputObject)
	local kind = input.UserInputType
	if
		kind == Enum.UserInputType.MouseButton1
		or kind == Enum.UserInputType.MouseButton2
		or kind == Enum.UserInputType.MouseButton3
	then
		self.mode = nil
	elseif kind == Enum.UserInputType.Touch then
		self.touches[input] = nil
	end
end

local function gamepad(self: any, dt: number)
	if not UserInputService.GamepadEnabled then
		return
	end
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		local p = input.Position
		if input.KeyCode == Enum.KeyCode.Thumbstick2 and Vector2.new(p.X, p.Y).Magnitude > 0.15 then
			look(self, p.X * 320 * dt, -p.Y * 260 * dt)
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 and p.Z > 0.1 then
			zoom(self, math.exp(-1.2 * p.Z * dt))
		elseif input.KeyCode == Enum.KeyCode.ButtonL2 and p.Z > 0.1 then
			zoom(self, math.exp(1.2 * p.Z * dt))
		end
	end
end

-- How far from `from` along `dir` before leaving the box centre +- half (both in the same space).
-- `open` leaves the bottom face out: a low view slides along the floor instead of closing in.
local function exitDistance(from: Vector3, dir: Vector3, centre: Vector3, half: Vector3, open: boolean?): number
	local best = math.huge
	for _, axis in { "X", "Y", "Z" } do
		local d, o = (dir :: any)[axis], (from :: any)[axis] - (centre :: any)[axis]
		local h = (half :: any)[axis]
		if math.abs(d) > 1e-4 and not (open and axis == "Y" and d < 0) then
			best = math.min(best, ((if d > 0 then h else -h) - o) / d)
		end
	end
	return math.max(best, 0)
end

local function inside(p: Vector3, centre: Vector3, half: Vector3): Vector3
	return (p - centre):Max(-half):Min(half) + centre
end

local function step(self: any, dt: number)
	local source = self.source :: Source?
	if not source then
		return
	end
	local car, want, sweep = source()
	if not car or not car.Parent then
		return
	end
	dt = math.min(dt, 0.1)
	gamepad(self, dt)
	-- The bounding box walks every part of the car: measure it now and then, not every frame.
	local pivot = car:GetPivot()
	if os.clock() - self.measured > 0.5 then
		self.measured = os.clock()
		local boxCf, boxSize = car:GetBoundingBox()
		self.size, self.offset = boxSize, pivot:ToObjectSpace(boxCf)
	end
	local cf: CFrame = pivot * self.offset
	local size: Vector3 = self.size

	-- a drag leaves some spin behind, which fades
	local goal, now = self.goal, self.now
	local held = self.mode == "look" or next(self.touches) ~= nil
	if held then
		local rate = ease(18, dt)
		self.spinYaw += ((goal.yaw - (self.lastYaw or goal.yaw)) / dt - self.spinYaw) * rate
		self.spinPitch += ((goal.pitch - (self.lastPitch or goal.pitch)) / dt - self.spinPitch) * rate
	else
		goal.yaw += self.spinYaw * dt
		goal.pitch += self.spinPitch * dt
		self.spinYaw *= math.exp(-SPIN_FADE * dt)
		self.spinPitch *= math.exp(-SPIN_FADE * dt)
	end
	self.lastYaw = goal.yaw

	-- the tab's view glides to the next one
	local view = self.view
	if not view then
		view = table.clone(want)
		self.view = view
	end
	local glide = ease(4.5, dt)
	view.yaw += math.deg(shortest(math.rad(want.yaw - view.yaw))) * glide
	for _, key in { "pitch", "dist", "focusY", "focusZ" } do
		(view :: any)[key] += ((want :: any)[key] - (view :: any)[key]) * glide
	end
	goal.pitch = math.clamp(goal.pitch, PITCH_MIN - math.rad(want.pitch), PITCH_MAX - math.rad(want.pitch))
	self.lastPitch = goal.pitch
	local follow = ease(if held then 22 else 11, dt)
	for key, value in goal do
		(now :: any)[key] += (value - (now :: any)[key]) * follow
	end

	local yaw = math.rad(view.yaw) + now.yaw + math.rad(200) * sweep
	local pitch = math.clamp(math.rad(view.pitch) + now.pitch + math.rad(28) * sweep, PITCH_MIN, PITCH_MAX)
	local dir = cf.Rotation
		* Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
	local facing = CFrame.lookAt(Vector3.zero, -dir)
	local target = cf * Vector3.new(0, size.Y * view.focusY, size.Z * view.focusZ)
	target += facing.RightVector * now.panX + facing.UpVector * now.panY
	local dist = size.Z * view.dist * now.zoom * (1 + 1.6 * sweep)
	-- never inside the car
	local clear = exitDistance(
		cf:PointToObjectSpace(target),
		cf:VectorToObjectSpace(dir),
		Vector3.zero,
		size / 2 + Vector3.new(1.4, 0.8, 1.4)
	)
	dist = math.max(dist, clear)
	-- never through a wall or the floor
	local bays = workspace:FindFirstChild("TuneBays")
	local bay = bays and bays:FindFirstChild(`Bay_{player.UserId}`)
	local centre, half = bay and bay:GetAttribute("CamCentre"), bay and bay:GetAttribute("CamHalf")
	local floor = cf.Position.Y - size.Y / 2 + FLOOR_GAP
	if typeof(centre) == "Vector3" and typeof(half) == "Vector3" then
		floor = centre.Y - half.Y
		target = inside(target, centre, half)
		dist = math.min(dist, exitDistance(target, dir, centre, half, true))
	end
	self.dist = dist
	local eye = target + dir * dist
	if eye.Y < floor then
		eye = Vector3.new(eye.X, floor, eye.Z)
		facing = CFrame.lookAt(eye, target).Rotation
	end

	-- The panel covers the left: turn the eye a little so the car sits in the middle of the free space.
	local camera = workspace.CurrentCamera
	local screen = camera.ViewportSize
	local shift = 0
	local panel: GuiObject = self.panel
	if panel.Visible and self.gui.Enabled and screen.X > 0 then
		shift = (panel.AbsolutePosition.X + panel.AbsoluteSize.X) / 2
	end
	self.shift = (self.shift or 0) + (shift - (self.shift or 0)) * ease(6, dt)
	local focal = screen.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
	camera.CFrame = CFrame.new(eye) * facing * CFrame.Angles(0, math.atan(self.shift / math.max(focal, 1)), 0)
	camera.Focus = CFrame.new(target)
end

function TuneCamera.Start(self: any, source: Source)
	self:Stop()
	self:Reset()
	self.source = source
	self.view = nil
	self.measured = 0
	self.shift = 0
	for key, value in self.goal do
		self.now[key] = value
	end
	workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	table.insert(
		self.connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			onBegan(self, input, processed)
		end)
	)
	table.insert(
		self.connections,
		UserInputService.InputChanged:Connect(function(input, processed)
			onChanged(self, input, processed)
		end)
	)
	table.insert(
		self.connections,
		UserInputService.InputEnded:Connect(function(input)
			onEnded(self, input)
		end)
	)
	table.insert(
		self.connections,
		RunService.RenderStepped:Connect(function(dt)
			step(self, dt)
		end)
	)
	self:_hint(not (self.used.look and self.used.zoom))
end

function TuneCamera.Stop(self: any)
	for _, connection in self.connections do
		connection:Disconnect()
	end
	table.clear(self.connections)
	table.clear(self.touches)
	self.mode = nil
	if self.source then
		self.source = nil
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
	self:_setMenu(true)
end

------------------------------------------------------------------------------------------------
-- Buttons (zoom, reset, hide the menu), the how-to line and the car card

local PANEL = Color3.fromRGB(18, 20, 24)
local TEXT = Color3.fromRGB(236, 238, 240)
local MUTED = Color3.fromRGB(150, 156, 165)
local BETTER = Color3.fromRGB(95, 211, 154)

function TuneCamera._setMenu(self: any, shown: boolean)
	self.panel.Visible = shown
	self.menuButton.Text = if shown then "HIDE MENU" else "SHOW MENU"
end

function TuneCamera._hint(self: any, shown: boolean)
	local hint: TextLabel = self.hint
	self.hintToken = (self.hintToken or 0) + 1
	local token = self.hintToken
	if shown then
		hint.Text = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled
			then "Drag to look around  ·  Pinch to zoom  ·  Double-tap to reset"
			elseif
				UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
			then "Right stick to look around  ·  Triggers to zoom"
			else "Hold and drag to look around  ·  Scroll to zoom  ·  Right-drag to slide"
		hint.TextTransparency = 0
		hint.Visible = true
		task.delay(12, function()
			if self.hintToken == token then
				self:_hint(false)
			end
		end)
	elseif hint.Visible then
		local fade = TweenService:Create(hint, TweenInfo.new(0.5), { TextTransparency = 1 })
		fade.Completed:Once(function()
			if self.hintToken == token then
				hint.Visible = false
			end
		end)
		fade:Play()
	end
end

function TuneCamera._buildUi(self: any)
	local compact = UiKit.IsCompact()
	local h = if compact then 40 else 44
	local row = Instance.new("Frame")
	row.Name = "CameraButtons"
	row.AnchorPoint = Vector2.new(1, 1)
	row.Position = UDim2.new(1, -16, 1, -16)
	row.Size = UDim2.fromOffset(0, h)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.BackgroundTransparency = 1
	row.Parent = self.gui
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.Padding = UDim.new(0, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local function button(name: string, words: string, width: number, order: number, act: () -> ()): TextButton
		local b: TextButton = UiKit.Button({
			Name = name,
			Text = words,
			Size = UDim2.fromOffset(width, h),
			LayoutOrder = order,
			TextSize = if #words == 1 then 26 else 14,
			BackgroundColor3 = Color3.fromRGB(74, 60, 138),
		})
		b.Parent = row
		b.Activated:Connect(act)
		return b
	end
	self.menuButton = button("HideMenu", "HIDE MENU", 124, 1, function()
		self:_setMenu(not self.panel.Visible)
	end)
	button("ResetView", "RESET", 84, 2, function()
		self:Reset()
	end)
	button("ZoomOut", "−", h + 4, 3, function()
		zoom(self, 1.22)
	end)
	button("ZoomIn", "+", h + 4, 4, function()
		zoom(self, 1 / 1.22)
	end)

	local hint = Instance.new("TextLabel")
	hint.Name = "CameraHint"
	hint.AnchorPoint = Vector2.new(1, 1)
	hint.Position = UDim2.new(1, -16, 1, -(h + 28))
	hint.Size = UDim2.fromOffset(0, 30)
	hint.AutomaticSize = Enum.AutomaticSize.X
	hint.BackgroundColor3 = PANEL
	hint.TextColor3 = TEXT
	hint.Font = Enum.Font.GothamMedium
	hint.TextSize = if compact then 12 else 14
	hint.Visible = false
	hint.Parent = self.gui
	ArcadeLook.Behind(hint, 10, Color3.fromRGB(112, 98, 176))
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	pad.Parent = hint
	self.hint = hint

	local card = Instance.new("Frame")
	card.Name = "CarCard"
	card.AnchorPoint = Vector2.new(1, 0)
	card.Position = UDim2.new(1, -16, 0, if compact then 40 else 60)
	card.Size = UDim2.fromOffset(if compact then 190 else 250, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = PANEL
	card.BackgroundTransparency = 0.12
	card.BorderSizePixel = 0
	card.Active = true
	card.Visible = false
	card.Parent = self.gui
	ArcadeLook.Behind(card, 14, Color3.fromRGB(255, 120, 50))
	local inner = Instance.new("UIPadding")
	local p = UDim.new(0, if compact then 10 else 16)
	inner.PaddingLeft, inner.PaddingRight, inner.PaddingTop, inner.PaddingBottom = p, p, p, p
	inner.Parent = card
	local rows = Instance.new("UIListLayout")
	rows.Padding = UDim.new(0, if compact then 3 else 7)
	rows.SortOrder = Enum.SortOrder.LayoutOrder
	rows.Parent = card
	self.card, self.rows, self.compact = card, {}, compact
end

local function cardRow(self: any, key: string, order: number, title: boolean): (TextLabel, TextLabel)
	local found = self.rows[key]
	if found then
		return found[1], found[2]
	end
	local textSize = if title then (if self.compact then 13 else 16) else (if self.compact then 11 else 13)
	local line = Instance.new("Frame")
	line.Name = key
	line.LayoutOrder = order
	line.BackgroundTransparency = 1
	line.Size = UDim2.new(1, 0, 0, textSize + 5)
	line.Parent = self.card
	local function part(x: Enum.TextXAlignment, colour: Color3, bold: boolean): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
		l.TextSize = textSize
		l.TextColor3 = colour
		l.TextXAlignment = x
		l.Text = ""
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.Parent = line
		return l
	end
	local left = part(Enum.TextXAlignment.Left, if title then TEXT else MUTED, title)
	local right = part(Enum.TextXAlignment.Right, TEXT, true)
	self.rows[key] = { left, right }
	return left, right
end

-- `vehicle` = CarConfig entry, `state` = Nafis_Tuning's answer (its dyno curves carry the tune).
function TuneCamera.Info(self: any, vehicle: any, state: any)
	if not vehicle then
		self.card.Visible = false
		return
	end
	local real = vehicle.Real or {}
	local function peak(points: any, key: string): number
		local best = 0
		for _, point in points or {} do
			best = math.max(best, point[key] or 0)
		end
		return math.floor(best + 0.5)
	end
	local dyno = state and state.Dyno or {}
	local hp0, hp1 = peak(dyno.Stock, "hp"), peak(dyno.Tuned, "hp")
	local tq0, tq1 = peak(dyno.Stock, "lbft"), peak(dyno.Tuned, "lbft")
	if hp1 == 0 then
		hp0, hp1, tq0, tq1 = real.Hp or 0, real.Hp or 0, real.Torque or 0, real.Torque or 0
	end
	player:SetAttribute("TunePeakHp", hp1) -- Client/TuneBay's wall screens show the same numbers
	player:SetAttribute("TunePeakTorque", tq1)
	local name = cardRow(self, "Name", 1, true)
	name.Text = vehicle.DisplayName
	local shop = cardRow(self, "Shop", 2, false)
	local garage = player:GetAttribute("GarageName")
	shop.Text = if typeof(garage) == "string" then garage else "Tuning shop"
	local function row(key: string, order: number, title: string, value: string, gain: number?)
		local left, right = cardRow(self, key, order, false)
		left.Text = title
		right.Text = if gain and gain > 0 then `{value}  +{gain}` else value
		right.TextColor3 = if gain and gain > 0 then BETTER else TEXT
	end
	row("Power", 3, "Power", `{hp1} hp`, hp1 - hp0)
	row("Torque", 4, "Torque", `{tq1} lb-ft`, tq1 - tq0)
	row("Sprint", 5, "0-60 (stock)", `{real.ZeroTo60 or "?"} s`)
	row("Top", 6, "Top speed", `{vehicle.MaxSpeedMph or real.TopMph or "?"} mph`)
	row("Drive", 7, "Drive", real.Drive or "RWD")
	row("Tier", 8, "Car tier", tostring(vehicle.Tier or 1))
	self.card.Visible = true
end

return TuneCamera
