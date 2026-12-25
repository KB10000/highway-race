-- Car camera with four views (Chase, Outside, Dashboard, FirstPerson), cycled
-- with C, gamepad Y or the on-screen touch button. Speed effects: the field of
-- view widens with speed and kicks on hard acceleration, the outside views drop
-- back as you speed up, every view leans into turns, and the camera shakes a
-- little near top speed. Hands back to Roblox's camera when you leave the car.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))
local Units = Contract.Units
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local DriverEyes = require(ReplicatedStorage.Nafis:WaitForChild("DriverEyes"))
local CameraGuard = require(script.Parent.Parent:WaitForChild("Abdur"):WaitForChild("CameraGuard"))

local C = CarConfig.Camera
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local RENDER_STEP = "NafisCarCamera"
local TOGGLE_ACTION = "NafisCameraMode"

type State = {
	car: Model,
	body: BasePart,
	seat: VehicleSeat,
	humanoid: Humanoid,
	maxSpeed: number,
	lastSpeed: number,
	accel: number, -- smoothed longitudinal acceleration (studs/s^2)
	fov: number,
	roll: number, -- degrees
	pullback: number, -- studs
	lengthDistance: number, -- extra camera distance for long cars (studs)
	lengthHeight: number, -- extra camera height for long cars (studs)
	heading: CFrame, -- smoothed yaw, outside views only
	dip: number, -- smoothed brake load (CarController's BrakeLoad): the nose dips under braking
	boost: number, -- 0..1, smoothed: nitro burning
	punch: number?, -- 1 as the nitro kicks in, gone within a second or so
	boosting: boolean?,
	cockpitFov: number?, -- detailed cars: the first-person view's own field of view
	bend: number?, -- ... and how far it has turned into the bend (radians)
}

local rush: BlurEffect? = nil -- made the first time nitro burns

local BRAKE_DIP = 2.2 -- studs the chase view's focus drops at full brake load

local modeIndex = 1
local state: State? = nil

-- Free look (Nafis 2026-11-27): hold the right mouse button and drag to look around the car,
-- in every view. Let go and the view eases back behind the car.
local LOOK_SENSITIVITY = 0.006 -- radians per pixel of mouse movement
local LOOK_RETURN = 3 -- how fast the view swings back once released
local MAX_PITCH_UP, MAX_PITCH_DOWN = 0.9, 0.5 -- radians
local lookYaw, lookPitch = 0, 0
local lookDragging = false

UserInputService.InputBegan:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.MouseButton2 and not processed and state then
		lookDragging = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
	end
end)
-- Mouse wheel in a detailed car's first person: field of view (LocalPlayer "CockpitFov").
UserInputService.InputChanged:Connect(function(input, processed)
	local rig = state and Rigs.Get(state.car)
	if input.UserInputType == Enum.UserInputType.MouseWheel and not processed and rig and C.Modes[modeIndex] == "FirstPerson" then
		local V = rig.Cockpit.View
		local now = tonumber(player:GetAttribute("CockpitFov")) or V.Fov
		player:SetAttribute("CockpitFov", math.clamp(now - input.Position.Z * 2, V.Min, V.Max))
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 and lookDragging then
		lookDragging = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end)

local function smoothing(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function flatForwardOf(cframe: CFrame): Vector3
	local look = cframe.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

-- Hides the local character for the inside views. With `headOnly` (first
-- person), only the head and accessories go, so the arms on the wheel and
-- shifter stay visible.
local function setCharacterHidden(hidden: boolean, headOnly: boolean?)
	local character = player.Character
	if not character then
		return
	end
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") or descendant:IsA("Decal") then
			local isHead = descendant.Name == "Head"
				or descendant:FindFirstAncestorOfClass("Accessory") ~= nil
				or (descendant:IsA("Decal") and descendant.Parent and descendant.Parent.Name == "Head")
			local hide = hidden and (not headOnly or isHead)
			descendant.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
end

local function currentMode(): string
	return C.Modes[modeIndex]
end

local stopCamera: () -> ()

-- See DriverEyes.BareHide. On this screen only.
local function openShell(car: Model, inside: boolean)
	if not DriverEyes.Bare[car:GetAttribute("VehicleId")] then
		return
	end
	for _, name in DriverEyes.BareHide do
		local part = car:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.LocalTransparencyModifier = if inside then 1 else 0
		end
	end
	for _, name in DriverEyes.BareShow do
		local part = car:FindFirstChild(name, true)
		if part and part:IsA("BasePart") then
			part.LocalTransparencyModifier = if inside then 0 else 1
		end
	end
end

local function cabinGlass(car: Model, inside: boolean)
	if Rigs.Get(car) then
		for _, name in { "Glass", "GlassDoor_L", "GlassDoor_R", "GlassRear" } do
			local pane = car:FindFirstChild(name)
			if pane and pane:IsA("BasePart") then
				pane.LocalTransparencyModifier = if inside then 0.8 else 0
				-- Roblox's Glass hides every see-through thing behind it (mirrors, smoke, flames),
				-- so from inside the windows are plain clear panes.
				local material = if inside then Enum.Material.SmoothPlastic else Enum.Material.Glass
				if pane.Material ~= material then
					pane.Material = material
				end
			end
		end
		return
	end
	local id = car:GetAttribute("VehicleId")
	if id ~= "MercK63Coupe" and id ~= "AvdiRS3" and not DriverEyes.Eyes[id] then return end
	local glass = car:FindFirstChild("Glass")
	if glass and glass:IsA("BasePart") then
		glass.LocalTransparencyModifier = if inside then 0.86 else 0
	end
end

local function update(dt: number)
	local current = state
	if not current then
		return
	end
	local body = current.body
	-- The car was removed (reset, death) or the driver died: hand the camera back.
	if not body:IsDescendantOf(workspace) or current.humanoid.Health <= 0 then
		stopCamera()
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	-- Free look: drag while the right button is held, ease back when released.
	if lookDragging then
		local delta = UserInputService:GetMouseDelta()
		lookYaw -= delta.X * LOOK_SENSITIVITY
		lookPitch = math.clamp(lookPitch - delta.Y * LOOK_SENSITIVITY, -MAX_PITCH_DOWN, MAX_PITCH_UP)
	else
		local k = smoothing(LOOK_RETURN, dt)
		lookYaw = lerp(lookYaw, 0, k)
		lookPitch = lerp(lookPitch, 0, k)
	end
	-- Keep the yaw in -pi..pi so a full spin eases back the short way round.
	lookYaw = (lookYaw + math.pi) % (2 * math.pi) - math.pi
	local looking = math.clamp(math.abs(lookYaw) / 0.4 + math.abs(lookPitch) / 0.3, 0, 1)

	local forward = flatForwardOf(body.CFrame)
	local speed = body.AssemblyLinearVelocity:Dot(forward)
	local rawAccel = (speed - current.lastSpeed) / math.max(dt, 1 / 240)
	current.lastSpeed = speed
	-- Ignore the huge one-frame spikes from crashes and the highway loop.
	rawAccel = math.clamp(rawAccel, -C.AccelReference * 3, C.AccelReference * 3)
	current.accel = lerp(current.accel, rawAccel, smoothing(5, dt))

	local speedRatio = math.clamp(math.abs(speed) / current.maxSpeed, 0, 1)
	local accelRatio = math.clamp(current.accel / C.AccelReference, -1, 1)

	-- Nitro: eases in fast, out slowly.
	local boosting = current.car:GetAttribute("NitroActive") == true
		or current.car:GetAttribute("AbdurBoosting") == true
	current.boost = lerp(current.boost, if boosting then 1 else 0, smoothing(if boosting then 5 else 2.2, dt))
	local boost = current.boost
	-- The kick itself: everything at once, then it calms down. (Nobody who asked for less motion gets it.)
	if boosting and not current.boosting and speed > 40 and not GuiService.ReducedMotionEnabled then
		current.punch = 1
	end
	current.boosting = boosting
	local punch = math.max((current.punch or 0) - dt / C.NitroPunchTime, 0)
	current.punch = punch
	local surge = punch * punch * (3 - 2 * punch)
	if surge > 0 and not rush then
		local blur = Instance.new("BlurEffect")
		blur.Name, blur.Size, blur.Parent = "NitroRush", 0, Lighting
		rush = blur
	end
	if rush then
		rush.Size = C.NitroBlur * surge * surge
	end

	-- Field of view: widens with speed, extra kick on throttle, pulls in on brakes.
	local targetFov = C.BaseFov
		+ C.NitroFov * boost
		+ C.NitroPunchFov * surge
		+ C.SpeedFov * speedRatio ^ 1.4
		+ C.AccelFov * math.max(accelRatio, 0)
		- C.BrakeFov * math.max(-accelRatio, 0)
	current.fov = math.min(lerp(current.fov, targetFov, smoothing(if surge > 0 then 11 else 4, dt)), 116)
	-- Detailed cars, first person: a steady view (rig.Cockpit.View), wide as the player likes it.
	local rigView = Rigs.Get(current.car)
	local view1p = if rigView and currentMode() == "FirstPerson" then rigView.Cockpit.View else nil
	if view1p then
		local wanted = math.clamp(tonumber(player:GetAttribute("CockpitFov")) or view1p.Fov, view1p.Min, view1p.Max)
			+ view1p.SpeedFov * speedRatio
			+ view1p.NitroFov * boost
			+ C.NitroPunchFov * 0.8 * surge
			+ view1p.AccelFov * math.max(accelRatio, 0)
			- view1p.BrakeFov * math.max(-accelRatio, 0)
		current.cockpitFov = lerp(current.cockpitFov or wanted, wanted, smoothing(if surge > 0 then 11 else 6, dt))
		camera.FieldOfView = current.cockpitFov :: number
	else
		current.cockpitFov = nil
		camera.FieldOfView = current.fov
	end

	-- Lean into turns, more at speed.
	local yawRate = body.AssemblyAngularVelocity.Y
	if view1p then
		local most = math.rad(view1p.BendMaxDeg)
		current.bend = lerp(current.bend or 0, math.clamp(yawRate * view1p.IntoBend, -most, most), smoothing(4, dt))
	end
	local targetRoll = math.clamp(-yawRate * C.RollPerYaw, -C.MaxRollDegrees, C.MaxRollDegrees)
		* (0.35 + 0.65 * speedRatio)
	current.roll = lerp(current.roll, targetRoll, smoothing(6, dt))

	-- Speed shake, growing with the square of speed.
	local t = os.clock()
	local shakeAmount = (C.ShakeAtTopSpeed * speedRatio * speedRatio + C.NitroShake * (boost + 1.5 * surge)) * (if view1p then view1p.Shake else 1)
	local shake = Vector3.new(math.noise(t * 9, 0.37) * shakeAmount, math.noise(t * 11, 7.13) * shakeAmount, 0)

	local mode = currentMode()
	if player:GetAttribute("CarView") ~= mode then
		player:SetAttribute("CarView", mode) -- the HUD makes room in first person (CockpitHud)
	end
	local cframe: CFrame
	if mode == "Chase" or mode == "Outside" then
		local view = if mode == "Chase" then C.Chase else C.Outside
		-- Drifting / sliding: look partly along where the car is going, not where its nose
		-- points, so the slide shows the car side-on instead of the camera whipping round.
		local aim = forward
		local moving = body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		if moving.Magnitude > 25 and moving.Unit:Dot(forward) > 0.3 then
			aim = forward:Lerp(moving.Unit, C.SlideFollow)
		end
		local targetHeading = CFrame.lookAt(Vector3.zero, aim)
		-- Showcase (LocalPlayer "CarShowcase", Abdur's NITRO preview): swing round to a
		-- three-quarter rear view so what trails behind the car is in frame, not under the HUD.
		if player:GetAttribute("CarShowcase") then
			targetHeading *= CFrame.Angles(0, math.rad(40), 0)
		end
		current.heading = current.heading:Lerp(targetHeading, smoothing(view.Swing, dt))

		local targetPullback = C.SpeedPullback * speedRatio + C.AccelPullback * accelRatio
		current.pullback = lerp(current.pullback, targetPullback, smoothing(3, dt))

		-- Nose dive under braking: the view tips forward and drops a little, like the car's
		-- weight going onto the front wheels (smooth braking, 2026-11-16).
		local load = tonumber(current.car:GetAttribute("BrakeLoad")) or 0
		current.dip = lerp(current.dip, load, smoothing(6, dt))
		local focus = body.Position
			+ current.heading.LookVector * view.LookAhead
			+ Vector3.new(0, view.LookHeight - BRAKE_DIP * current.dip, 0)
		local offset = Vector3.new(
			0,
			view.Height + current.lengthHeight - BRAKE_DIP * 0.3 * current.dip + C.NitroLift * boost,
			view.Distance + current.lengthDistance + current.pullback + C.NitroPullback * boost + C.NitroPunchPullback * surge
		)
		-- Free look orbits the camera round the car (yaw), and up / down (pitch).
		local orbit = current.heading * CFrame.Angles(0, lookYaw, 0) * CFrame.Angles(-lookPitch, 0, 0)
		local position = body.Position + orbit:VectorToWorldSpace(offset)
		-- Looking around: aim at the car itself instead of the road ahead.
		focus = focus:Lerp(body.Position + Vector3.new(0, view.LookHeight, 0), looking)
		-- Never inside a truck, a wall or the ground (Abdur 2026-12-22): Client/CameraGuard.
		local ignore: { Instance } = { current.car }
		if player.Character then
			table.insert(ignore, player.Character)
		end
		local scene = player:GetAttribute("Prologue") and workspace:FindFirstChild("OpeningWorld")
		if scene then
			table.insert(ignore, scene) -- a police car right behind us turns to glass instead (Opening/Cops)
		end
		local roof = body.Position + Vector3.new(0, view.LookHeight + 1, 0)
		position = CameraGuard.Clear(roof, position, ignore, body.Size.Z * 0.75, dt)
		cframe = CFrame.lookAt(position, focus)
	else
		local size = body.Size
		local eye: Vector3
		local rig = Rigs.Get(current.car)
		local ownEye, ownPitch = nil :: Vector3?, nil :: number?
		if mode == "FirstPerson" and not rig then
			ownEye, ownPitch = DriverEyes.Get(current.car)
		end
		local shell = rig and current.car:FindFirstChild(rig.Anchor.Part)
		if rig and shell and shell:IsA("BasePart") then
			-- Detailed cars name their own eye points, measured from the car itself.
			local mount = if mode == "Dashboard" then rig.Cockpit.Dash else rig.Cockpit.Eye
			eye = shell.CFrame:PointToWorldSpace(mount - rig.Anchor.At)
		elseif ownEye then
			eye = ownEye -- behind this car's own steering wheel
		elseif current.car:GetAttribute("VehicleId") == "AvdiRS3" then
			-- The generic eye position is behind the Avdi's integral head restraint.
			local mount = if mode == "Dashboard" then Vector3.new(0, 2.55, -3.45) else Vector3.new(-1.376,2.37,.80)
			eye = body.CFrame:PointToWorldSpace(mount)
		elseif current.car:GetAttribute("VehicleId") == "MercK63Coupe" then
			-- The detailed K63 interior sits above the generic collision chassis.
			local mount = if mode == "Dashboard" then Vector3.new(0, 3.7, -3.6) else Vector3.new(-1.48, 3.34, 1.0)
			eye = body.CFrame:PointToWorldSpace(mount)
		elseif mode == "Dashboard" then
			eye = (body.CFrame * CFrame.new(0, size.Y / 2 + 0.9, -size.Z / 2 + 2.5)).Position
		else
			-- First person: at the driver's eyes (the head scales with the driver).
			local head = current.humanoid.Parent and current.humanoid.Parent:FindFirstChild("Head")
			eye = if head and head:IsA("BasePart")
				then head.Position + forward * head.Size.Z * 0.3 + Vector3.new(0, head.Size.Y * 0.15, 0)
				else (current.seat.CFrame * CFrame.new(0, current.seat.Size.Y / 2 + 2.6, -0.2)).Position
		end
		local load = tonumber(current.car:GetAttribute("BrakeLoad")) or 0
		current.dip = lerp(current.dip, load, smoothing(6, dt))
		local pitch = math.rad(-C.InteriorPitchDegrees * accelRatio - 1.5 * current.dip)
		if mode == "FirstPerson" and rig then
			pitch += math.rad(rig.Cockpit.EyePitch)
		elseif ownPitch then
			pitch += math.rad(ownPitch)
		elseif mode == "FirstPerson" and current.car:GetAttribute("VehicleId") == "MercK63Coupe" then
			pitch -= math.rad(5)
		elseif mode == "FirstPerson" and current.car:GetAttribute("VehicleId") == "AvdiRS3" then
			pitch -= math.rad(11.55)
		end
		cframe = CFrame.lookAt(Vector3.zero, forward) + eye
		-- Free look: turn the head (left / right, up / down).
		cframe *= CFrame.Angles(0, lookYaw + (if view1p then current.bend or 0 else 0), 0) * CFrame.Angles(pitch + lookPitch, 0, 0)
		setCharacterHidden(true, mode == "FirstPerson" and ownEye == nil) -- (their body sits lower than these eyes: an arm across the road)
	end

	cabinGlass(current.car, mode == "Dashboard" or mode == "FirstPerson")
	openShell(current.car, mode == "FirstPerson")
	camera.CFrame = cframe * CFrame.new(shake) * CFrame.Angles(0, 0, math.rad(current.roll * (if view1p then view1p.Roll else 1)))
end

local function onToggle(_actionName: string, inputState: Enum.UserInputState)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	modeIndex = modeIndex % #C.Modes + 1
	local mode = currentMode()
	if mode == "Chase" or mode == "Outside" then
		setCharacterHidden(false)
	end
	ContextActionService:SetTitle(TOGGLE_ACTION, mode)
	return Enum.ContextActionResult.Sink
end

function stopCamera()
	local current = state
	if not current then
		return
	end
	cabinGlass(current.car, false)
	openShell(current.car, false)
	CameraGuard.Reset()
	state = nil
	if rush then
		rush.Size = 0
	end
	lookYaw, lookPitch = 0, 0
	if lookDragging then
		lookDragging = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	RunService:UnbindFromRenderStep(RENDER_STEP)
	ContextActionService:UnbindAction(TOGGLE_ACTION)
	setCharacterHidden(false)
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = current.humanoid
	camera.FieldOfView = C.BaseFov
end

local function startCamera(humanoid: Humanoid, seat: VehicleSeat)
	stopCamera()
	local car = seat.Parent
	if
		not car
		or not car:IsA("Model")
		or not CollectionService:HasTag(car, Contract.Tags.PlayerCar)
		or car:GetAttribute(Contract.Attributes.OwnerUserId) ~= player.UserId
	then
		return
	end
	local body = car.PrimaryPart
	if not body then
		return
	end

	local vehicle = CarConfig.GetVehicle(car:GetAttribute("VehicleId"))
	-- Real-size cars are longer: pull the outside views back to match (CarConfig.Camera.Length*).
	local hitbox = car:FindFirstChild("Hitbox")
	local length = if hitbox and hitbox:IsA("BasePart") then hitbox.Size.Z else body.Size.Z
	local over = math.max(length - (C.LengthRef or length), 0)
	state = {
		car = car,
		body = body,
		seat = seat,
		humanoid = humanoid,
		maxSpeed = Units.MphToStudsPerSecond(CarConfig.GameTopMph(vehicle.MaxSpeedMph)),
		lastSpeed = 0,
		accel = 0,
		fov = C.BaseFov,
		boost = 0,
		roll = 0,
		pullback = 0,
		lengthDistance = over * (C.LengthDistance or 0),
		lengthHeight = over * (C.LengthHeight or 0),
		dip = 0,
		heading = CFrame.lookAt(Vector3.zero, flatForwardOf(body.CFrame)),
	}

	-- Start in the view picked in Settings (PreferredCameraMode, set by Abdur's menu).
	local preferredIndex = table.find(C.Modes, player:GetAttribute("PreferredCameraMode"))
	if preferredIndex then
		modeIndex = preferredIndex
	end

	ContextActionService:BindAction(TOGGLE_ACTION, onToggle, true, Enum.KeyCode.C, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle(TOGGLE_ACTION, currentMode())
	ContextActionService:SetPosition(TOGGLE_ACTION, UDim2.new(1, -95, 1, -280)) -- top of the touch grid (2026-11-17); NITRO took its old spot
	RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 1, update)
end

-- Changing the default in Settings while driving switches the view right away.
player:GetAttributeChangedSignal("PreferredCameraMode"):Connect(function()
	local index = table.find(C.Modes, player:GetAttribute("PreferredCameraMode"))
	if index and state then
		modeIndex = index
		setCharacterHidden(false)
		ContextActionService:SetTitle(TOGGLE_ACTION, currentMode())
	end
end)

-- Spawn fade: the screen starts black on every spawn and fades in once the
-- driver is seated and fitted, so the spawn / seat / size shuffle isn't seen.
local fadeGui = Instance.new("ScreenGui")
fadeGui.Name = "NafisSpawnFade"
fadeGui.IgnoreGuiInset = true
fadeGui.DisplayOrder = 100
fadeGui.ResetOnSpawn = false
local fadeFrame = Instance.new("Frame")
fadeFrame.Size = UDim2.fromScale(1, 1)
fadeFrame.BackgroundColor3 = Color3.new(0, 0, 0)
fadeFrame.BorderSizePixel = 0
fadeFrame.BackgroundTransparency = 1
fadeFrame.Parent = fadeGui
fadeGui.Parent = player:WaitForChild("PlayerGui")

local fadeToken = 0
local function spawnFade(character: Model, humanoid: Humanoid)
	fadeToken += 1
	local token = fadeToken
	fadeFrame.BackgroundTransparency = 0
	task.spawn(function()
		local started = os.clock()
		-- Ready = seated in a car and not being fitted (or give up after 6 s).
		while os.clock() - started < 6 do
			if token ~= fadeToken then
				return
			end
			if humanoid.SeatPart and not character:GetAttribute("Fitting") then
				break
			end
			task.wait(0.05)
		end
		task.wait(0.15) -- let the camera settle behind the car
		local fadeStart = os.clock()
		while token == fadeToken and os.clock() - fadeStart < 0.35 do
			fadeFrame.BackgroundTransparency = (os.clock() - fadeStart) / 0.35
			task.wait()
		end
		if token == fadeToken then
			fadeFrame.BackgroundTransparency = 1
		end
	end)
end

local function onCharacterAdded(character: Model)
	stopCamera()
	spawnFade(character, character:WaitForChild("Humanoid") :: Humanoid)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(function(isSeated, seatPart)
		if isSeated and seatPart and seatPart:IsA("VehicleSeat") then
			if state and state.seat == seatPart then
				return -- re-seated in the same car while the server fits the driver
			end
			startCamera(humanoid, seatPart)
		elseif not character:GetAttribute("Fitting") then
			stopCamera()
		end
	end)
	character:GetAttributeChangedSignal("Fitting"):Connect(function()
		if not character:GetAttribute("Fitting") and not humanoid.SeatPart then
			stopCamera()
		end
	end)
	local seatPart = humanoid.SeatPart
	if seatPart and seatPart:IsA("VehicleSeat") then
		startCamera(humanoid, seatPart)
	end
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end



