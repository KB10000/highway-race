--!strict
-- Photo mode (the PHOTO button, or F2): the HUD steps away, the camera goes round your car or you,
-- and there are filters, lenses, blur, film bars and tilt. SNAP takes a real Roblox screenshot that
-- the player can save or share through Roblox's own prompts. Client only: nothing reaches the server.
--   mouse   drag = look round, right-drag = move, wheel = zoom
--   touch   one finger = look round, two fingers = zoom and move
-- The car still drives and opens its doors (W A S D, X, O), so rolling shots work. It closes itself when police want you.

local CaptureService = game:GetService("CaptureService")
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Quality = require(ReplicatedStorage.Abdur.Quality)
local ArcadeKit = require(script.Parent.ArcadeKit)
local UiKit = require(script.Parent.UiKit)

local PhotoMode = {}

local STEP = "AbdurPhotoMode"
local KEYS = "AbdurPhotoKeys"
local DRAG = 0.0065 -- radians per pixel
local PAN = 0.0016 -- share of the distance per pixel
local PAN_MAX = 26 -- studs the middle of the picture may leave the car
local PITCH_MIN, PITCH_MAX = math.rad(-12), math.rad(82)
local FAR = 90
local MAX_SPEED = 6 -- studs a second: open it standing still, then drive if you like

local rgb = Color3.fromRGB

type Filter = {
	name: string,
	bright: number,
	contrast: number,
	colour: number,
	tint: Color3,
	top: Color3,
	low: Color3,
}
local FILTERS: { Filter } = {
	{
		name = "NATURAL",
		bright = 0,
		contrast = 0,
		colour = 0,
		tint = rgb(255, 255, 255),
		top = rgb(92, 168, 240),
		low = rgb(70, 74, 92),
	},
	{
		name = "GOLDEN",
		bright = 0.04,
		contrast = 0.06,
		colour = 0.15,
		tint = rgb(255, 224, 184),
		top = rgb(255, 196, 92),
		low = rgb(150, 74, 46),
	},
	{
		name = "MIDNIGHT",
		bright = 0.02,
		contrast = 0.06,
		colour = -0.05,
		tint = rgb(182, 204, 255),
		top = rgb(58, 92, 200),
		low = rgb(14, 18, 52),
	},
	{
		name = "NEON",
		bright = 0.06,
		contrast = 0.06,
		colour = 0.4,
		tint = rgb(255, 234, 255),
		top = rgb(255, 45, 160),
		low = rgb(40, 190, 255),
	},
	{
		name = "HEAT",
		bright = 0.04,
		contrast = 0.08,
		colour = 0.25,
		tint = rgb(255, 202, 176),
		top = rgb(255, 104, 50),
		low = rgb(110, 20, 40),
	},
	{
		name = "FADED",
		bright = 0.07,
		contrast = -0.12,
		colour = -0.38,
		tint = rgb(255, 240, 220),
		top = rgb(206, 196, 176),
		low = rgb(132, 134, 136),
	},
	{
		name = "NOIR",
		bright = 0.06,
		contrast = 0.12,
		colour = -1,
		tint = rgb(255, 255, 255),
		top = rgb(206, 206, 206),
		low = rgb(26, 26, 26),
	},
}

type Choice = { name: string, value: number }
type Row = { id: string, title: string, choices: { Choice } }
local ROWS: { Row } = {
	{
		id = "Lens",
		title = "LENS",
		choices = { { name = "STREET", value = 50 }, { name = "WIDE", value = 80 }, { name = "ZOOM", value = 24 } },
	},
	{
		id = "Blur",
		title = "BLUR",
		choices = { { name = "OFF", value = 0 }, { name = "SOFT", value = 0.4 }, { name = "STRONG", value = 0.9 } },
	},
	{
		id = "Bars",
		title = "FRAME",
		choices = { { name = "FULL", value = 0 }, { name = "FILM", value = 2.35 }, { name = "SQUARE", value = 1 } },
	},
	{
		id = "Tilt",
		title = "TILT",
		choices = { { name = "LEVEL", value = 0 }, { name = "LEFT", value = 9 }, { name = "RIGHT", value = -9 } },
	},
}

-- Panels and popups that must not open underneath. Driving keys are left alone.
local SUNK = {
	Enum.KeyCode.G,
	Enum.KeyCode.J,
	Enum.KeyCode.B,
	Enum.KeyCode.L,
	Enum.KeyCode.P,
	Enum.KeyCode.K,
	Enum.KeyCode.H,
	Enum.KeyCode.T,
	Enum.KeyCode.M,
	Enum.KeyCode.C,
	Enum.KeyCode.E,
	Enum.KeyCode.F1,
}

local player = Players.LocalPlayer
local isOpen = false
local stars = 0
local picked: { [string]: number } = { Filter = 1, Lens = 1, Blur = 1, Bars = 1, Tilt = 1 }

local gui: ScreenGui
local barsGui: ScreenGui
local talk: ScreenGui
local bars: { Frame } = {}
local flash: Frame
local paint: (string) -> () -- shows the picked option on its button
local showCard: (string?) -> ()
local say: (string) -> ()

-- where the player wants the camera, and where it is on its way there
local goal = { yaw = 0, pitch = 0, dist = 20, x = 0, y = 0, z = 0 }
local now = table.clone(goal)
local subject: BasePart? = nil
local car: Model? = nil
local box, boxAt = Vector3.new(4, 5, 4), CFrame.identity
local mode: string? = nil -- what a mouse drag does right now
local close: () -> ()

local function choice(id: string): Choice
	for _, row in ROWS do
		if row.id == id then
			return row.choices[picked[id]]
		end
	end
	error(id)
end

------------------------------------------------------------------------------------------------
-- Camera

local cast = RaycastParams.new()
cast.FilterType = Enum.RaycastFilterType.Exclude
cast.CollisionGroup = "CarSolid" -- sees vehicles too, like Client/CameraGuard

-- How far the camera can go before something solid is in the way.
local function reach(from: Vector3, offset: Vector3): number
	local length = offset.Magnitude
	if length < 0.05 then
		return length
	end
	local skip: { Instance } = {}
	if car then
		table.insert(skip, car)
	end
	if player.Character then
		table.insert(skip, player.Character)
	end
	for _ = 1, 8 do
		cast.FilterDescendantsInstances = skip
		local hit = workspace:Spherecast(from, 0.6, offset, cast)
		if not hit then
			return length
		end
		local part = hit.Instance
		if part == workspace.Terrain or part.Transparency < 0.95 or part.Name == "Hitbox" then
			return math.max(hit.Distance - 0.1, 0)
		end
		table.insert(skip, part)
	end
	return length
end

-- How far from `from` along `dir` before leaving the subject's own box: never look from inside it.
local function outOfBox(from: Vector3, dir: Vector3, cf: CFrame): number
	local half = box / 2 + Vector3.new(0.7, 0.5, 0.7)
	local o, d = cf:PointToObjectSpace(from), cf:VectorToObjectSpace(dir)
	if math.abs(o.X) > half.X or math.abs(o.Y) > half.Y or math.abs(o.Z) > half.Z then
		return 0
	end
	local function side(at: number, way: number, h: number): number
		return if math.abs(way) < 1e-4 then math.huge else ((if way > 0 then h else -h) - at) / way
	end
	return math.min(side(o.X, d.X, half.X), side(o.Y, d.Y, half.Y), side(o.Z, d.Z, half.Z))
end

local function toward(yaw: number, pitch: number): Vector3
	return Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
end

local lift = 0 -- extra pitch while a wall leaves no room at the side
local grade: ColorCorrectionEffect? = nil
local lens: DepthOfFieldEffect? = nil

-- Black and white: the game's own colour effects would tint it again, so they rest meanwhile.
local rested: { ColorCorrectionEffect } = {}
local function restWorld(rest: boolean)
	if rest then
		for _, e in Lighting:GetChildren() do
			if e:IsA("ColorCorrectionEffect") and e.Enabled then
				e.Enabled = false
				if not table.find(rested, e) then
					table.insert(rested, e)
				end
			end
		end
	elseif #rested > 0 then
		for _, e in rested do
			e.Enabled = true
		end
		table.clear(rested)
	end
end

local function step(dt: number)
	local s = subject
	if not s or not s:IsDescendantOf(workspace) then
		close()
		return
	end
	if mode then
		-- The driving camera locks the mouse on a right click; here the cursor stays free.
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	dt = math.min(dt, 0.1)
	local follow = 1 - math.exp(-13 * dt)
	for key, value in goal do
		(now :: any)[key] += (value - (now :: any)[key]) * follow
	end
	local cf = s.CFrame * boxAt
	local heart = cf.Position
	local shift = Vector3.new(now.x, now.y, now.z)
	local focus = heart
	if shift.Magnitude > 0.05 then
		focus += shift.Unit * reach(heart, shift)
	end
	-- No room between the subject and a wall: go up and look over it, never into the bodywork.
	local up = 0
	for _, more in { 0, 0.35, 0.7, 1.05, 1.4 } do
		up = math.min(more, math.max(PITCH_MAX - now.pitch, 0))
		local way = toward(now.yaw, now.pitch + up)
		local need = outOfBox(focus, way, cf)
		if reach(focus, way * need) >= need - 0.05 then
			break
		end
	end
	lift = math.max(up, lift + (up - lift) * follow) -- up at once, down gently
	local dir = toward(now.yaw, now.pitch + lift)
	local dist = math.max(now.dist, outOfBox(focus, dir, cf))
	dist = reach(focus, dir * dist)
	local eye = focus + dir * dist
	local camera = workspace.CurrentCamera
	camera.FieldOfView = choice("Lens").value
	camera.CFrame = CFrame.lookAt(eye, eye - dir) * CFrame.Angles(0, 0, math.rad(choice("Tilt").value))
	camera.Focus = CFrame.new(focus)
	local l = lens
	if l then
		local amount = choice("Blur").value
		l.Enabled = amount > 0
		l.FocusDistance = (eye - heart).Magnitude
		l.InFocusRadius = box.Magnitude * 0.6
		l.FarIntensity = amount
		l.NearIntensity = amount * 0.6
	end
end

local function look(dx: number, dy: number)
	-- A long lens needs a slower hand.
	local slow = DRAG * math.clamp(choice("Lens").value / 60, 0.45, 1)
	goal.yaw -= dx * slow
	goal.pitch = math.clamp(goal.pitch + dy * slow, PITCH_MIN, PITCH_MAX)
end

local function slide(dx: number, dy: number)
	local camera = workspace.CurrentCamera
	local scale = PAN * math.max(now.dist, 6) * choice("Lens").value / 60
	local move = (camera.CFrame.UpVector * dy - camera.CFrame.RightVector * dx) * scale
	local to = Vector3.new(goal.x, goal.y, goal.z) + move
	if to.Magnitude > PAN_MAX then
		to = to.Unit * PAN_MAX
	end
	goal.x, goal.y, goal.z = to.X, to.Y, to.Z
end

local function zoom(factor: number)
	goal.dist = math.clamp(goal.dist * factor, 2.5, FAR)
end

local function resetView()
	local s = subject
	if not s then
		return
	end
	local ahead = s.CFrame.LookVector
	goal.pitch = math.rad(9)
	goal.dist = math.max(box.Z, 6) * 1.25
	-- three-quarter view of the front, or the next side that has room
	local front, most = math.atan2(ahead.X, ahead.Z), -1
	for _, turn in { 35, -35, 80, -80, 145, -145 } do
		local yaw = front + math.rad(turn)
		local room = reach((s.CFrame * boxAt).Position, toward(yaw, goal.pitch) * goal.dist)
		if room > most + 0.5 then
			goal.yaw, most = yaw, room
		end
	end
	now.yaw = goal.yaw + (now.yaw - goal.yaw + math.pi) % (2 * math.pi) - math.pi -- the short way round
	goal.x, goal.y, goal.z = 0, 0, 0
end

------------------------------------------------------------------------------------------------
-- Looks

local function applyFilter()
	local g = grade
	if not g then
		return
	end
	local f = FILTERS[picked.Filter]
	TweenService:Create(g, TweenInfo.new(0.25), {
		Brightness = f.bright,
		Contrast = f.contrast,
		Saturation = f.colour,
		TintColor = f.tint,
	}):Play()
end

local function applyBars()
	local shape = choice("Bars").value
	local view = barsGui.AbsoluteSize
	local wide, tall = 0, 0 -- each bar's share of the screen
	if shape > 0 and view.X > 0 and view.Y > 0 then
		local own = view.X / view.Y
		if shape > own then
			tall = (1 - own / shape) / 2
		else
			wide = (1 - shape / own) / 2
		end
	end
	local info = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	for i, bar in bars do
		local size = if i <= 2 then UDim2.fromScale(1, tall) else UDim2.fromScale(wide, 1)
		TweenService:Create(bar, info, { Size = size }):Play()
	end
end

------------------------------------------------------------------------------------------------
-- Opening and closing

local hidden: { ScreenGui } = {}
local core: { [any]: boolean } = {}
local connections: { RBXScriptConnection } = {}
local touches: { [InputObject]: Vector2 } = {}
local mouseAt = Vector2.zero
local taught = false
local oldFov = 70
local oldPrompts = true
local oldView: string? = nil

-- Every frame, because several HUD parts switch themselves back on.
local function hideOthers()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for _, g in if playerGui then playerGui:GetChildren() else {} do
		if g:IsA("ScreenGui") and g ~= gui and g ~= barsGui and g ~= talk and g.Enabled then
			g.Enabled = false
			if not table.find(hidden, g) then
				table.insert(hidden, g)
			end
		end
	end
end

local BLOCKERS = { "InMenu", "InTuning", "DeathCameraActive", "Onboarding", "Prologue" }

local function refusal(): string?
	for _, name in BLOCKERS do
		if player:GetAttribute(name) then
			return "Not right now"
		end
	end
	if stars > 0 then
		return "Lose the police first"
	end
	local root = player.Character and player.Character.PrimaryPart
	if not root then
		return "Not right now"
	end
	if root.AssemblyLinearVelocity.Magnitude > MAX_SPEED then
		return "Stop first to take photos"
	end
	return nil
end

local function onBegan(input: InputObject, processed: boolean)
	if input.KeyCode == Enum.KeyCode.Return and not processed then
		PhotoMode.Snap()
		return
	end
	if processed then
		return
	end
	local kind = input.UserInputType
	mouseAt = UserInputService:GetMouseLocation()
	if kind == Enum.UserInputType.MouseButton1 then
		mode = "look"
	elseif kind == Enum.UserInputType.MouseButton2 then
		mode = "slide"
	elseif kind == Enum.UserInputType.Touch then
		touches[input] = Vector2.new(input.Position.X, input.Position.Y)
	else
		return
	end
	if not gui.Enabled and not PhotoMode.Busy then
		gui.Enabled = true -- HIDE: any tap brings the buttons back
	end
end

local function twoTouches(): (Vector2?, Vector2?)
	local a: Vector2?, b: Vector2? = nil, nil
	for _, at in touches do
		if not a then
			a = at
		elseif not b then
			b = at
		end
	end
	return a, b
end

local function onChanged(input: InputObject, processed: boolean)
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseMovement then
		-- Delta is only filled in while the mouse is locked; a free cursor has to be followed.
		local at = UserInputService:GetMouseLocation()
		local free = UserInputService.MouseBehavior == Enum.MouseBehavior.Default
		local dx = if free then at.X - mouseAt.X else input.Delta.X
		local dy = if free then at.Y - mouseAt.Y else input.Delta.Y
		mouseAt = at
		if mode == "look" then
			look(dx, dy)
		elseif mode == "slide" then
			slide(dx, dy)
		end
	elseif kind == Enum.UserInputType.MouseWheel then
		if not processed then
			zoom(0.87 ^ input.Position.Z)
		end
	elseif kind == Enum.UserInputType.Touch and touches[input] then
		local a, b = twoTouches()
		local was = touches[input]
		touches[input] = Vector2.new(input.Position.X, input.Position.Y)
		if a and b then
			local c, d = twoTouches()
			if c and d then
				zoom(math.clamp((a - b).Magnitude / math.max((c - d).Magnitude, 1), 0.8, 1.25))
				local moved = (c + d - a - b) / 2
				slide(moved.X, moved.Y)
			end
		else
			look(touches[input].X - was.X, touches[input].Y - was.Y)
		end
	end
end

local function onEnded(input: InputObject)
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2 then
		mode = nil
	elseif kind == Enum.UserInputType.Touch then
		touches[input] = nil
	end
end

function close()
	if not isOpen then
		return
	end
	isOpen = false
	PhotoMode.Busy = false
	RunService:UnbindFromRenderStep(STEP)
	ContextActionService:UnbindAction(KEYS)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(touches)
	mode = nil
	showCard(nil)
	restWorld(false)
	gui.Enabled, barsGui.Enabled = false, false
	if grade then
		grade:Destroy()
		grade = nil
	end
	if lens then
		lens:Destroy()
		lens = nil
	end
	workspace.CurrentCamera.FieldOfView = oldFov
	ProximityPromptService.Enabled = oldPrompts
	for kind, on in core do
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, on)
	end
	table.clear(core)
	for _, g in hidden do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hidden)
	player:SetAttribute("PhotoMode", nil)
	player:SetAttribute("CarShowcase", nil) -- the HUD comes back by its own rules, after the rest
	if oldView then
		player:SetAttribute("PreferredCameraMode", oldView)
		oldView = nil
	end
end

local function open()
	if isOpen then
		return
	end
	local why = refusal()
	if why then
		say(why)
		UiKit.PlaySound("Denied")
		return
	end
	local character = player.Character :: Model
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	car = if seat and seat:IsA("VehicleSeat") then Contract.GetPlayerCar(player) else nil
	local thing = car or character
	subject = thing.PrimaryPart
	if not subject then
		return
	end
	isOpen = true
	local cf, size = thing:GetBoundingBox()
	box, boxAt = size, (subject :: BasePart).CFrame:ToObjectSpace(cf)

	UiKit.CloseAllPanels()
	player:SetAttribute("PhotoMode", true)
	player:SetAttribute("CarShowcase", true) -- UiKit: the HUD steps aside, nothing pops up
	-- The views from inside hide your head and parts of the car.
	local view = player:GetAttribute("CarView")
	if car and (view == "FirstPerson" or view == "Dashboard") then
		oldView = view
		player:SetAttribute("PreferredCameraMode", nil)
		player:SetAttribute("PreferredCameraMode", "Chase")
	end
	oldPrompts = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack } do
		core[kind] = StarterGui:GetCoreGuiEnabled(kind)
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
	end

	local camera = workspace.CurrentCamera
	oldFov = camera.FieldOfView
	local g = Instance.new("ColorCorrectionEffect")
	g.Name = "PhotoGrade"
	g.Parent = camera
	grade = g
	if not Quality.Get().low then
		local l = Instance.new("DepthOfFieldEffect")
		l.Name = "PhotoLens"
		l.Enabled = false
		l.Parent = camera
		lens = l
	end
	-- glide in from where the camera is now
	resetView()
	local from = camera.CFrame.Position - cf.Position
	now.yaw = goal.yaw + (math.atan2(from.X, from.Z) - goal.yaw + math.pi) % (2 * math.pi) - math.pi
	now.pitch = math.clamp(math.asin(math.clamp(from.Unit.Y, -1, 1)), PITCH_MIN, PITCH_MAX)
	now.dist = math.clamp(from.Magnitude, 4, FAR)
	now.x, now.y, now.z = 0, 0, 0

	hideOthers()
	gui.Enabled, barsGui.Enabled = true, true
	applyFilter()
	applyBars()
	UiKit.PlaySound("Open")
	if not taught then
		taught = true
		say(
			if UserInputService.TouchEnabled
				then "Drag to look around, pinch to zoom"
				else "Drag to look around, scroll to zoom"
		)
	end
	ContextActionService:BindActionAtPriority(KEYS, function()
		return Enum.ContextActionResult.Sink
	end, false, 5000, table.unpack(SUNK))
	table.insert(connections, UserInputService.InputBegan:Connect(onBegan))
	table.insert(connections, UserInputService.InputChanged:Connect(onChanged))
	table.insert(connections, UserInputService.InputEnded:Connect(onEnded))
	table.insert(connections, player.CharacterRemoving:Connect(close))
	table.insert(connections, barsGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyBars))
	if humanoid then
		table.insert(connections, humanoid:GetPropertyChangedSignal("SeatPart"):Connect(close))
	end
	for _, name in BLOCKERS do
		table.insert(
			connections,
			player:GetAttributeChangedSignal(name):Connect(function()
				if player:GetAttribute(name) then
					close()
				end
			end)
		)
	end
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value, function(dt)
		hideOthers()
		restWorld(FILTERS[picked.Filter].colour == -1)
		step(dt)
	end)
end

------------------------------------------------------------------------------------------------
-- Taking the photo

PhotoMode.Busy = false

function PhotoMode.Snap()
	if not isOpen or PhotoMode.Busy then
		return
	end
	PhotoMode.Busy = true
	showCard(nil)
	gui.Enabled, talk.Enabled = false, false
	UiKit.PlaySound("Press", 0.8, 1.4)
	-- two frames, so the buttons are really gone
	RunService.RenderStepped:Wait()
	RunService.RenderStepped:Wait()
	local done = false
	local function finish(id: string?)
		if done then
			return
		end
		done = true
		if not isOpen then
			return
		end
		PhotoMode.Busy = false
		gui.Enabled = true
		flash.BackgroundTransparency = 0.15
		TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		UiKit.PlaySound(if id then "Confirm" else "Denied")
		if id then
			showCard(id)
		else
			say("Photo failed. Tap HIDE and use your own screenshot button")
		end
	end
	local ok = pcall(function()
		CaptureService:CaptureScreenshot(function(id: any)
			finish(if id and tostring(id) ~= "" then tostring(id) else nil)
		end)
	end)
	if not ok then
		finish(nil)
	end
	task.delay(5, finish, nil)
end

------------------------------------------------------------------------------------------------
-- The buttons

local SLAB = rgb(16, 14, 34)

local function build()
	local playerGui = player:WaitForChild("PlayerGui")
	local compact = UiKit.IsCompact() or workspace:GetAttribute("DevCompact") == true

	barsGui = Instance.new("ScreenGui")
	barsGui.Name = "AbdurPhotoFrame"
	barsGui.ResetOnSpawn = false
	barsGui.IgnoreGuiInset = true
	barsGui.DisplayOrder = 60
	barsGui.Enabled = false
	for i, spot in
		{
			{ Vector2.new(0, 0), UDim2.fromScale(0, 0) },
			{ Vector2.new(0, 1), UDim2.fromScale(0, 1) },
			{ Vector2.new(0, 0), UDim2.fromScale(0, 0) },
			{ Vector2.new(1, 0), UDim2.fromScale(1, 0) },
		}
	do
		bars[i] = ArcadeKit.Frame({
			Name = "Bar",
			AnchorPoint = spot[1],
			Position = spot[2],
			Size = UDim2.new(),
			BackgroundColor3 = rgb(0, 0, 0),
			Parent = barsGui,
		})
	end
	barsGui.Parent = playerGui

	gui = Instance.new("ScreenGui")
	gui.Name = "AbdurPhoto"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 61
	gui.Enabled = false
	gui:SetAttribute("Owner", "Abdur")

	flash = ArcadeKit.Frame({
		Name = "Shutter",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rgb(255, 255, 255),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = gui,
	})

	local edge = if compact then 12 else 20
	local rowH = if compact then 34 else 42
	local rowW = if compact then 128 else 168
	local painters: { [string]: () -> () } = {}
	paint = function(id: string)
		local f = painters[id]
		if f then
			f()
		end
	end

	-- A dark slab with a hot strip, like the side rail's buttons.
	local function slab(name: string, size: UDim2, hot: Color3): TextButton
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = ""
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.BackgroundColor3 = SLAB
		b.BackgroundTransparency = 0.1
		b.Size = size
		UiKit.Corner(b, 5)
		ArcadeKit.Edge(b, 1.5, ArcadeKit.Line)
		local strip = ArcadeKit.Frame({
			Name = "Strip",
			Size = UDim2.new(0, 5, 1, 0),
			BackgroundColor3 = hot,
			Parent = b,
		})
		UiKit.Corner(strip, 3)
		UiKit.Juice(b)
		return b
	end

	-- BACK, under Roblox's own top-left icons
	local back = slab("Back", UDim2.fromOffset(rowW, rowH), ArcadeKit.Pink)
	back.Position = UDim2.fromOffset(edge, if compact then 52 else 66)
	back.Parent = gui
	ArcadeKit.Label({
		Text = "BACK",
		TextScaled = false,
		TextSize = if compact then 15 else 18,
		Position = UDim2.fromOffset(18, 0),
		Size = UDim2.new(1, -24, 1, 0),
		Parent = back,
	})
	back.Activated:Connect(function()
		UiKit.PlaySound("Close")
		close()
	end)

	-- Left: lens, blur, frame, tilt. Each tap goes to the next choice.
	local column = ArcadeKit.Frame({
		Name = "Options",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, edge, 0.5, if compact then 4 else 0),
		Size = UDim2.fromOffset(rowW, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, if compact then 6 else 9)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = column
	local hots = { ArcadeKit.Cyan, ArcadeKit.Violet, ArcadeKit.Orange, ArcadeKit.Lime }
	for i, row in ROWS do
		local b = slab(row.id, UDim2.fromOffset(rowW, rowH), hots[i])
		b.LayoutOrder = i
		b.Parent = column
		ArcadeKit.Label({
			Text = row.title,
			FontFace = ArcadeKit.Narrow,
			TextColor3 = ArcadeKit.Dim,
			TextScaled = false,
			TextSize = if compact then 13 else 15,
			Position = UDim2.fromOffset(16, 0),
			Size = UDim2.new(0.5, -16, 1, 0),
			Parent = b,
		})
		local value = ArcadeKit.Label({
			Text = "",
			FontFace = ArcadeKit.Narrow,
			TextScaled = false,
			TextSize = if compact then 15 else 18,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromScale(0.4, 0),
			Size = UDim2.new(0.6, -12, 1, 0),
			Parent = b,
		})
		painters[row.id] = function()
			value.Text = row.choices[picked[row.id]].name
			value.TextColor3 = if picked[row.id] == 1 then ArcadeKit.White else hots[i]
			if row.id == "Blur" then
				b.Visible = not Quality.Get().low -- weak devices have no depth of field
			end
		end
		b.Activated:Connect(function()
			picked[row.id] = picked[row.id] % #row.choices + 1
			paint(row.id)
			if row.id == "Bars" then
				applyBars()
			end
		end)
	end
	Quality.Changed:Connect(function()
		paint("Blur")
	end)

	-- Right: the shutter, with HIDE above and RESET below.
	local big = if compact then 68 else 88
	local snap = Instance.new("TextButton")
	snap.Name = "Snap"
	snap.Text = ""
	snap.AutoButtonColor = false
	snap.AnchorPoint = Vector2.new(1, 0.5)
	snap.Position = UDim2.new(1, -edge - (if compact then 8 else 12), 0.5, 0)
	snap.Size = UDim2.fromOffset(big, big)
	snap.BackgroundColor3 = ArcadeKit.Yellow
	snap.BorderSizePixel = 0
	UiKit.Corner(snap, big)
	ArcadeKit.Edge(snap, 4, ArcadeKit.White)
	snap.Parent = gui
	UiKit.Juice(snap)
	-- our own camera icon: body, bump and lens
	local u = big / 88
	local function piece(x: number, y: number, w: number, h: number, colour: Color3, round: number)
		local f = ArcadeKit.Frame({
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, x * u, 0.5, y * u),
			Size = UDim2.fromOffset(w * u, h * u),
			BackgroundColor3 = colour,
			Parent = snap,
		})
		UiKit.Corner(f, math.floor(round * u))
	end
	piece(0, -13, 20, 12, SLAB, 3)
	piece(0, 3, 46, 30, SLAB, 6)
	piece(0, 3, 20, 20, ArcadeKit.Yellow, 10)
	piece(0, 3, 10, 10, SLAB, 5)
	piece(17, -6, 5, 4, ArcadeKit.Yellow, 2)
	snap.Activated:Connect(PhotoMode.Snap)
	local function small(name: string, words: string, side: number, act: () -> ())
		local w, h = if compact then 76 else 96, if compact then 32 else 36
		local b = slab(name, UDim2.fromOffset(w, h), ArcadeKit.Yellow)
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(
			1,
			-edge - (if compact then 8 else 12) - big / 2,
			0.5,
			side * (big / 2 + h / 2 + (if compact then 10 else 16))
		)
		b.Parent = gui
		ArcadeKit.Label({
			Text = words,
			FontFace = ArcadeKit.Narrow,
			TextScaled = false,
			TextSize = if compact then 15 else 17,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(5, 0),
			Size = UDim2.new(1, -5, 1, 0),
			Parent = b,
		})
		b.Activated:Connect(act)
	end
	small("Hide", "HIDE", -1, function()
		gui.Enabled = false
	end)
	small("Reset", "RESET", 1, resetView)

	-- Bottom: the filters. Slides sideways when the screen is narrow.
	local cellW, cellH = if compact then 78 else 104, if compact then 44 else 58
	local gap = if compact then 6 else 8
	local strip = Instance.new("ScrollingFrame")
	strip.Name = "Filters"
	strip.AnchorPoint = Vector2.new(0.5, 1)
	strip.Position = UDim2.new(0.5, 0, 1, if compact then -10 else -20)
	strip.Size = UDim2.new(1, -edge * 2, 0, cellH + 8)
	strip.BackgroundTransparency = 1
	strip.BorderSizePixel = 0
	strip.ScrollBarThickness = 0
	strip.ScrollingDirection = Enum.ScrollingDirection.X
	strip.CanvasSize = UDim2.new()
	strip.AutomaticCanvasSize = Enum.AutomaticSize.X
	strip.Parent = gui
	local wide = Instance.new("UISizeConstraint")
	wide.MaxSize = Vector2.new(#FILTERS * (cellW + gap) + 4, 200)
	wide.Parent = strip
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingTop = UDim.new(0, 4), UDim.new(0, 4)
	pad.Parent = strip
	local along = Instance.new("UIListLayout")
	along.FillDirection = Enum.FillDirection.Horizontal
	along.Padding = UDim.new(0, gap)
	along.SortOrder = Enum.SortOrder.LayoutOrder
	along.Parent = strip
	local rims: { UIStroke } = {}
	for i, f in FILTERS do
		local b = Instance.new("TextButton")
		b.Name = f.name
		b.Text = ""
		b.AutoButtonColor = false
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(cellW, cellH)
		b.BackgroundColor3 = rgb(255, 255, 255)
		b.BorderSizePixel = 0
		UiKit.Corner(b, 5)
		local wash = Instance.new("UIGradient")
		wash.Rotation = 90
		wash.Color = ColorSequence.new(f.top, f.low)
		wash.Parent = b
		rims[i] = ArcadeKit.Edge(b, 2, ArcadeKit.Line)
		local plate = ArcadeKit.Frame({
			Name = "Plate",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, if compact then 18 else 22),
			BackgroundColor3 = SLAB,
			BackgroundTransparency = 0.15,
			Parent = b,
		})
		UiKit.Corner(plate, 5)
		ArcadeKit.Label({
			Text = f.name,
			FontFace = ArcadeKit.Narrow,
			TextScaled = false,
			TextSize = if compact then 13 else 15,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Parent = plate,
		})
		b.Parent = strip
		UiKit.Juice(b)
		b.Activated:Connect(function()
			picked.Filter = i
			paint("Filter")
			applyFilter()
		end)
	end
	painters.Filter = function()
		for i, rim in rims do
			rim.Color = if i == picked.Filter then ArcadeKit.Yellow else ArcadeKit.Line
			rim.Thickness = if i == picked.Filter then 3 else 2
		end
	end

	-- The finished photo, with Roblox's own save and share prompts behind the buttons.
	local cardW = if compact then 240 else 300
	local picH = math.floor((cardW - 16) * 9 / 16)
	local cardButton = if compact then 32 else 38
	local card = ArcadeKit.Frame({
		Name = "Photo",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -edge - big - (if compact then 24 else 40), 0, if compact then 12 else 66),
		Size = UDim2.fromOffset(cardW, picH + cardButton + 24),
		BackgroundColor3 = SLAB,
		Visible = false,
		ZIndex = 10,
		Active = true,
		Parent = gui,
	})
	UiKit.Corner(card, 8)
	ArcadeKit.Edge(card, 2, ArcadeKit.Yellow)
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.Position = UDim2.fromOffset(8, 8)
	picture.Size = UDim2.fromOffset(cardW - 16, picH)
	picture.BackgroundColor3 = rgb(0, 0, 0)
	picture.BorderSizePixel = 0
	picture.ScaleType = Enum.ScaleType.Fit
	picture.ZIndex = 11
	picture.Parent = card
	local shown: string? = nil
	local third = math.floor((cardW - 32) / 3)
	local function cardAction(order: number, words: string, colour: Color3, act: (string) -> ())
		local b = UiKit.Button({
			Name = words,
			Text = words,
			TextScaled = false,
			TextSize = if compact then 13 else 17,
			Position = UDim2.fromOffset(8 + (order - 1) * (third + 8), picH + 16),
			Size = UDim2.fromOffset(third, cardButton),
			BackgroundColor3 = colour,
			ZIndex = 11,
		})
		b.Parent = card
		b.Activated:Connect(function()
			if shown then
				act(shown)
			end
		end)
	end
	showCard = function(id: string?)
		shown = id
		card.Visible = id ~= nil
		if id then
			picture.Image = id
			ArcadeKit.Slam(card, 1.15)
		end
	end
	cardAction(1, "SAVE", rgb(46, 184, 84), function(id)
		local ok = pcall(function()
			CaptureService:PromptSaveCapturesToGallery({ id }, function(results: any)
				if typeof(results) == "table" and results[id] then
					say("Saved to your Captures")
					showCard(nil)
				end
			end)
		end)
		if not ok then
			say("Saving isn't possible on this device")
		end
	end)
	cardAction(2, "SHARE", rgb(30, 130, 230), function(id)
		local ok = pcall(function()
			(CaptureService :: any):PromptShareCapture(Content.fromUri(id), "", function() end, function() end)
		end)
		if not ok then
			say("Sharing isn't possible on this device")
		end
	end)
	cardAction(3, "CLOSE", rgb(70, 64, 110), function()
		showCard(nil)
	end)

	-- One line of words: how to move, and why something did not work.
	talk = Instance.new("ScreenGui")
	talk.Name = "AbdurPhotoWords"
	talk.ResetOnSpawn = false
	talk.IgnoreGuiInset = true
	talk.DisplayOrder = 62
	talk.Parent = playerGui
	local words = ArcadeKit.Label({
		Name = "Words",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if compact then 14 else 70),
		Size = UDim2.fromOffset(0, if compact then 28 else 34),
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = ArcadeKit.Body,
		TextScaled = false,
		TextSize = if compact then 14 else 17,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = SLAB,
		BackgroundTransparency = 0.1,
		Visible = false,
		Parent = talk,
	})
	UiKit.Corner(words, 6)
	local side = Instance.new("UIPadding")
	side.PaddingLeft, side.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	side.Parent = words
	local turn = 0
	say = function(text: string)
		turn += 1
		local mine = turn
		words.Text = text
		words.Visible = true
		talk.Enabled = true
		task.delay(3.5, function()
			if turn == mine then
				words.Visible = false
			end
		end)
	end
	for id in painters do
		paint(id)
	end
	gui.Parent = playerGui
end

function PhotoMode.Start()
	build()
	-- A tab of Settings (F2 still opens it directly); waits for the panel to be gone.
	UiKit.ActionTab("Settings", 4, "PhotoButton", "PHOTO", "F2").Activated:Connect(function()
		task.delay(0.15, open)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= Enum.KeyCode.F2 or UserInputService:GetFocusedTextBox() then
			return
		end
		if isOpen then
			UiKit.PlaySound("Close")
			close()
		else
			open()
		end
	end)
	local remotes = ReplicatedStorage.Abdur:WaitForChild("Remotes")
	local wanted = remotes:WaitForChild("Abdur_WantedState", 30)
	if wanted and wanted:IsA("RemoteEvent") then
		wanted.OnClientEvent:Connect(function(state: any)
			stars = if typeof(state) == "table" and typeof(state.stars) == "number" then state.stars else 0
			if stars > 0 and isOpen then
				close()
				say("The police are after you")
			end
		end)
	end
end

return PhotoMode
