--!strict
-- Bastion roof gun, client side (overnight plan B10, B11, B14). Active when this player may
-- fire (in the GunnerSeat, or driving a turret car with the gunner seat empty). Aim = where
-- the mouse points (touch: the screen centre, i.e. where the camera looks); hold the left
-- mouse button / the FIRE button to shoot. The server (Server/Turret) decides everything:
-- this only sends aim points and draws the crosshair, heat bar and everyone's tracers.
-- Sights (Abdur 2026-12-31): in the GunnerSeat, hold the right mouse button (touch: AIM, controller:
-- L2) to look along the gun: zoom, slower turning, less spread, a small kick. The upright bar beside the
-- sight is the heat (car attribute TurretHeat): full = locked, steaming, until it is empty again.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local CombatMath = require(AbdurShared:WaitForChild("CombatMath"))
local TurretConfig = require(AbdurShared:WaitForChild("Config")).Combat.Turret
local remote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Turret") :: RemoteEvent

local EYE = CFrame.new(0, 0.69, 1.44) -- the gunner's eye from the gun's tilt pivot, looking through the sight
local SIGHT_FOV = 38
local TURN = 0.0021 -- radians per pixel through the sight
local STICK_TURN = 1.3 -- radians per second
local PITCH_MIN, PITCH_MAX = math.rad(-12), math.rad(80) -- steep: the helicopter hangs close above
local COLD, HOT = Color3.fromRGB(255, 176, 64), Color3.fromRGB(235, 52, 40)
local TRACER_LIFE = 0.08
local TRACER_COLOR = Color3.fromRGB(255, 214, 120)

-- HUD -------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "Turret"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local crosshair = Instance.new("Frame")
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Size = UDim2.fromOffset(26, 26)
crosshair.BackgroundTransparency = 1
crosshair.Parent = gui
for _, bar in { { 0.5, 0, 2, 9 }, { 0.5, 1, 2, 9 }, { 0, 0.5, 9, 2 }, { 1, 0.5, 9, 2 } } do
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(bar[1], bar[2])
	line.Position = UDim2.fromScale(bar[1], bar[2])
	line.Size = UDim2.fromOffset(bar[3], bar[4])
	line.BackgroundColor3 = Color3.new(1, 1, 1)
	line.BorderSizePixel = 0
	line.Parent = crosshair
end

-- Upright heat bar, just right of the crosshair.
local heatBack = Instance.new("Frame")
heatBack.AnchorPoint = Vector2.new(0, 0.5)
heatBack.Size = UDim2.fromOffset(7, 92)
heatBack.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
heatBack.BackgroundTransparency = 0.35
heatBack.BorderSizePixel = 0
heatBack.Parent = gui
local heatFill = Instance.new("Frame")
heatFill.AnchorPoint = Vector2.new(0, 1)
heatFill.Position = UDim2.fromScale(0, 1)
heatFill.BorderSizePixel = 0
heatFill.Parent = heatBack
local heatEdge = Instance.new("UIStroke")
heatEdge.Color = Color3.new(1, 1, 1)
heatEdge.Transparency = 0.7
heatEdge.Parent = heatBack

-- The sight: a thin ring and a dot.
local ring = Instance.new("Frame")
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.fromScale(0.5, 0.5)
ring.Size = UDim2.fromOffset(120, 120)
ring.BackgroundTransparency = 1
ring.Visible = false
ring.Parent = gui
local ringEdge = Instance.new("UIStroke")
ringEdge.Color = Color3.new(1, 1, 1)
ringEdge.Transparency = 0.35
ringEdge.Thickness = 1.5
ringEdge.Parent = ring
local ringCorner = Instance.new("UICorner")
ringCorner.CornerRadius = UDim.new(1, 0)
ringCorner.Parent = ring
local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(4, 4)
dot.BackgroundColor3 = HOT
dot.BorderSizePixel = 0
dot.Parent = ring

-- Which buttons, for the first seconds on the gun.
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -120)
hint.Size = UDim2.fromOffset(320, 18)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.GothamBold
hint.TextSize = 13
hint.TextColor3 = Color3.new(1, 1, 1)
hint.TextStrokeTransparency = 0.6
hint.Parent = gui

local fireButton = Instance.new("TextButton")
fireButton.AnchorPoint = Vector2.new(1, 1)
fireButton.Position = UDim2.new(1, -24, 1, -170)
fireButton.Size = UDim2.fromOffset(84, 84)
fireButton.BackgroundColor3 = Color3.fromRGB(200, 50, 40)
fireButton.Font = Enum.Font.GothamBold
fireButton.TextSize = 18
fireButton.TextColor3 = Color3.new(1, 1, 1)
fireButton.Text = "FIRE"
fireButton.Visible = UserInputService.TouchEnabled
fireButton.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = fireButton
local aimButton = fireButton:Clone()
aimButton.Position = UDim2.new(1, -124, 1, -170)
aimButton.Size = UDim2.fromOffset(64, 64)
aimButton.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
aimButton.TextSize = 15
aimButton.Text = "AIM"
aimButton.Parent = gui

-- Who may shoot (mirrors Server/Turret; the server re-checks) -------------------------------
local function turretCar(): (Model?, boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if not seat then
		return nil, false
	end
	local car = seat:FindFirstAncestorOfClass("Model")
	while car and not car:GetAttribute("HasTurret") do
		car = car:FindFirstAncestorOfClass("Model")
	end
	if not car or car:GetAttribute("Wrecked") then
		return nil, false
	end
	if seat.Name == "GunnerSeat" then
		return car, true
	end
	local gunnerSeat = car:FindFirstChild("GunnerSeat")
	if seat:IsA("VehicleSeat") and (not gunnerSeat or not (gunnerSeat :: Seat).Occupant) then
		return car, false
	end
	return nil, false
end

-- Input --------------------------------------------------------------------------------------
local fireHeld: { [any]: boolean } = {} -- by the button that holds it
local aimHeld: { [any]: boolean } = {}
local gunning = false -- in the GunnerSeat (the triggers drive the car for everyone else)
local turn = Vector2.zero -- pixels since the last frame
local stick = Vector2.zero
local FIRE = { [Enum.UserInputType.MouseButton1] = true, [Enum.KeyCode.ButtonR2] = true }
local AIM = { [Enum.UserInputType.MouseButton2] = true, [Enum.KeyCode.ButtonL2] = true }
local function buttonOf(input: InputObject): any
	return if input.UserInputType == Enum.UserInputType.Gamepad1 then input.KeyCode else input.UserInputType
end
UserInputService.InputBegan:Connect(function(input, processed)
	local button = buttonOf(input)
	if processed or (input.UserInputType == Enum.UserInputType.Gamepad1 and not gunning) then
		return
	end
	if FIRE[button] then
		fireHeld[button] = true
	elseif AIM[button] then
		aimHeld[button] = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	local button = buttonOf(input)
	fireHeld[button] = nil
	aimHeld[button] = nil
	if button == Enum.KeyCode.Thumbstick2 then
		stick = Vector2.zero
	end
end)
UserInputService.InputChanged:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = if input.Position.Magnitude > 0.15
			then Vector2.new(input.Position.X, input.Position.Y)
			else Vector2.zero
	elseif
		input.UserInputType == Enum.UserInputType.MouseMovement
		or (input.UserInputType == Enum.UserInputType.Touch and not processed)
	then
		turn += Vector2.new(input.Delta.X, input.Delta.Y)
	end
end)
aimButton.Activated:Connect(function()
	aimHeld.Touch = not aimHeld.Touch or nil
end)
fireButton.MouseButton1Down:Connect(function()
	fireHeld.Touch = true
end)
fireButton.MouseButton1Up:Connect(function()
	fireHeld.Touch = nil
end)
fireButton.MouseLeave:Connect(function()
	fireHeld.Touch = nil
end)

local sighting = false
local function aimPoint(car: Model): (Vector3, Vector2)
	local camera = workspace.CurrentCamera
	local screen = if sighting or UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		then camera.ViewportSize / 2
		else UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { car }
	if player.Character then
		table.insert(exclude, player.Character)
	end
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	local reach = if hit then hit.Distance else 600
	-- Rays go through the helicopter: aim at its body, not at the sky behind it (the camera sits off the gun).
	for _, heli in CollectionService:GetTagged("PoliceHelicopter") do
		local p, d = ray.Origin - heli:GetPivot().Position - Vector3.new(0, 3.6, 0), ray.Direction
		reach = math.min(reach, CombatMath.raySaucer(p.X, p.Y, p.Z, d.X, d.Y, d.Z, 11, 5) or 600)
	end
	return ray.Origin + ray.Direction * reach, screen
end

-- Sounds (own ElevenLabs takes, flow "Highway Race - Roof gun SFX", audio-raw/elevenlabs/gun).
-- A random take each time with a little pitch spread; empty lists play nothing.
local SOUNDS: { [string]: { string } } = {
	Shot = { "rbxassetid://102812252749683", "rbxassetid://102444104022099", "rbxassetid://76206436920359" },
	Impact = { "rbxassetid://91242112146881", "rbxassetid://134348715450494", "rbxassetid://124730892433142" },
	Overheat = { "rbxassetid://77021935602261", "rbxassetid://106483232549333", "rbxassetid://116210593839680" },
}

local function playAt(takes: { string }, position: Vector3, volume: number, maxDistance: number)
	if #takes == 0 then
		return
	end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - position).Magnitude > maxDistance then
		return
	end
	local holder = Instance.new("Attachment")
	holder.WorldPosition = position
	holder.Parent = workspace.Terrain
	local sound = Instance.new("Sound")
	sound.SoundId = takes[math.random(1, #takes)]
	sound.Volume = volume
	sound.PlaybackSpeed = 0.94 + math.random() * 0.12
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 12
	sound.RollOffMaxDistance = maxDistance
	local master = game:GetService("SoundService"):FindFirstChild("HighwayAudio") -- settings volume (Effects)
	local group = master and master:FindFirstChild("Effects")
	if group and group:IsA("SoundGroup") then
		sound.SoundGroup = group
	end
	sound.Parent = holder
	sound.Ended:Once(function()
		holder:Destroy()
	end)
	sound:Play()
	task.delay(4, function()
		if holder.Parent then
			holder:Destroy()
		end
	end)
end

-- Roof gun model (Abdur 2026-12-31, Assets/Nafis/Turret/RoofGun, origin = middle of the ring) -----
-- Each client mounts it on every HasTurret car: "Ring" is welded to the TurretMount, the shield and
-- cradle turn with one invisible pivot and the gun itself also tilts on a second one. This client
-- turns both towards the aim (the gunner's own aim here, everyone else's from the car's TurretAim
-- attribute set by Server/Turret), and the gunner with them.
local TILT = Vector3.new(0, 1.32, -1.15) -- the tilt pivot from the middle of the ring, gun facing forward
local MUZZLE = 5.75 -- studs from the middle of the ring to the barrel ends
local TURNS = { Shield = true, ShieldGlass = true, Cradle = true, Ammo = true } -- the rest tilts too
local GUNNER_BACK = CFrame.new(0, 0, 0.35)
type Gun = {
	turnWeld: Weld,
	tiltWeld: Weld,
	mount: Attachment,
	heat: CombatMath.Heat,
	steam: ParticleEmitter,
	kick: number,
}
local guns: { [Model]: Gun } = {}

local function gunTemplate(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Nafis")
	folder = folder and folder:FindFirstChild("Turret")
	local model = folder and folder:FindFirstChild("RoofGun")
	return if model and model:IsA("Model") then model else nil
end

local function mountGun(car: Model)
	local template = gunTemplate()
	local body = car.PrimaryPart
	local mount = body and body:FindFirstChild("TurretMount")
	if not template or not body or not mount or not mount:IsA("Attachment") then
		return
	end
	local gun = template:Clone()
	gun.Name = "RoofGunVisual"
	gun:PivotTo(mount.WorldCFrame)
	local function pivotOn(base: BasePart, name: string, at: CFrame): (BasePart, Weld)
		local pivot = Instance.new("Part")
		pivot.Name = name
		pivot.Transparency = 1
		pivot.Size = Vector3.new(0.2, 0.2, 0.2)
		pivot.CFrame = base.CFrame * at
		pivot.Parent = gun
		local weld = Instance.new("Weld")
		weld.Part0 = base
		weld.Part1 = pivot
		weld.C0 = at
		weld.Parent = pivot
		return pivot, weld
	end
	local turnPivot, turnWeld = pivotOn(body, "TurnPivot", mount.CFrame)
	local tiltPivot, tiltWeld = pivotOn(turnPivot, "TiltPivot", CFrame.new(TILT))
	for _, part in gun:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			if part ~= turnPivot and part ~= tiltPivot then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = if part.Name == "Ring" then body elseif TURNS[part.Name] then turnPivot else tiltPivot
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
	local tip = Instance.new("Attachment")
	tip.Position = Vector3.new(0, 0.12, -4.5)
	tip.Parent = tiltPivot
	for side, x in { Left = -0.3, Right = 0.3 } do
		local grip = Instance.new("Attachment")
		grip.Name = side .. "Grip"
		grip.Position = Vector3.new(x, -0.08, 1.05)
		grip.Parent = tiltPivot
	end
	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Color = ColorSequence.new(Color3.fromRGB(225, 228, 232))
	steam.Size = NumberSequence.new(0.35, 1.9)
	steam.Transparency = NumberSequence.new(0.55, 1)
	steam.Lifetime = NumberRange.new(0.6, 1.1)
	steam.Speed = NumberRange.new(2, 4)
	steam.SpreadAngle = Vector2.new(20, 20)
	steam.EmissionDirection = Enum.NormalId.Top
	steam.LightInfluence = 0.7
	steam.Rate = 22
	steam.Enabled = false
	steam.Parent = tip
	gun.Parent = car
	local state: Gun = {
		turnWeld = turnWeld,
		tiltWeld = tiltWeld,
		mount = mount,
		heat = CombatMath.newHeat(),
		steam = steam,
		kick = 0,
	}
	guns[car] = state
	-- The server says how hot the gun is after each shot; it cools here by the same rules.
	car:GetAttributeChangedSignal("TurretHeat"):Connect(function()
		local now = os.clock()
		local heat = tonumber(car:GetAttribute("TurretHeat")) or 0
		state.heat.at = now
		state.heat.heat = heat
		if heat >= 0.999 then
			state.heat.heat = 0
			state.heat.lockedUntil = now + TurretConfig.LockSeconds
			playAt(SOUNDS.Overheat, body.Position, 0.8, 60)
		end
	end)
end

-- Both hands on the grips for as long as they sit there.
local function holdGun(seatWeld: Weld, tiltPivot: BasePart)
	local character = seatWeld.Part1 and seatWeld.Part1.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end
	for _, side in { "Left", "Right" } do
		local hand, arm = character:FindFirstChild(side .. "Hand"), character:FindFirstChild(side .. "UpperArm")
		if hand and arm then -- R15 only
			local hold = Instance.new("IKControl")
			hold.Type = Enum.IKControlType.Position
			hold.ChainRoot = arm
			hold.EndEffector = hand
			hold.Target = tiltPivot:FindFirstChild(side .. "Grip")
			hold.Parent = humanoid
			seatWeld.AncestryChanged:Once(function()
				hold:Destroy()
			end)
		end
	end
end

-- Whoever sits at the gun turns with it (on this screen only; the server keeps them facing forward).
local function turnGunner(car: Model, state: Gun, turned: CFrame)
	local seat = car:FindFirstChild("GunnerSeat")
	local weld = seat and seat:FindFirstChild("SeatWeld")
	if weld and weld:IsA("Weld") then
		local start = weld:GetAttribute("Start")
		if typeof(start) ~= "CFrame" then
			start = weld.C0
			weld:SetAttribute("Start", start)
			holdGun(weld, state.tiltWeld.Part1 :: BasePart)
		end
		weld.C0 = turned * GUNNER_BACK * (start :: CFrame)
	end
end

local function aimGun(car: Model, state: Gun, aim: Vector3?, dt: number)
	local body = car.PrimaryPart
	if not body then
		return
	end
	local turned, tilted = CFrame.identity, CFrame.identity
	if aim then
		local to = (body.CFrame * state.mount.CFrame):PointToObjectSpace(aim) - Vector3.new(0, TILT.Y, 0)
		local flat = math.sqrt(to.X * to.X + to.Z * to.Z)
		if flat > 1 then
			turned = CFrame.Angles(0, math.atan2(-to.X, -to.Z), 0)
			tilted = CFrame.Angles(math.clamp(math.atan2(to.Y, flat), PITCH_MIN, PITCH_MAX), 0, 0)
		end
	end
	state.turnWeld.C0 = state.mount.CFrame * turned
	state.tiltWeld.C0 = CFrame.new(TILT) * tilted * CFrame.new(0, 0, state.kick * 0.12)
	turnGunner(car, state, turned)
	state.kick *= math.exp(-22 * dt)
	state.steam.Enabled = os.clock() < state.heat.lockedUntil
end

-- Sights: our own camera on the gun. Yaw and pitch are in the world, so the car can turn under it.
local yaw, pitch, kick = 0, 0, 0
local oldFov = 70
local function setSighting(on: boolean)
	if sighting == on then
		return
	end
	sighting = on
	local camera = workspace.CurrentCamera
	if on then
		oldFov = camera.FieldOfView
		local look = camera.CFrame.LookVector
		yaw = math.atan2(-look.X, -look.Z)
		pitch = math.clamp(math.asin(math.clamp(look.Y, -1, 1)), PITCH_MIN, PITCH_MAX)
		kick = 0
	else
		camera.FieldOfView = oldFov
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		for _, part in if player.Character then player.Character:GetDescendants() else {} do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = 0
			end
		end
	end
	ring.Visible = on
	crosshair.Visible = not on
	aimButton.BackgroundColor3 = if on then Color3.fromRGB(200, 120, 40) else Color3.fromRGB(40, 40, 48)
end

local function sightCamera(car: Model, state: Gun, dt: number)
	local camera = workspace.CurrentCamera
	local body = car.PrimaryPart :: BasePart
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	yaw -= turn.X * TURN + stick.X * STICK_TURN * dt
	pitch = math.clamp(pitch - turn.Y * TURN + stick.Y * STICK_TURN * dt, PITCH_MIN, PITCH_MAX)
	kick *= math.exp(-14 * dt)
	local ringAt = body.CFrame * state.mount.CFrame
	local rotation = CFrame.fromOrientation(pitch + kick, yaw, 0)
	local look = ringAt:VectorToObjectSpace(rotation.LookVector)
	local tiltAt = ringAt * CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0) * TILT
	camera.CFrame = CFrame.new(tiltAt) * rotation * EYE
	camera.Focus = camera.CFrame * CFrame.new(0, 0, -20)
	camera.FieldOfView += (SIGHT_FOV - camera.FieldOfView) * (1 - math.exp(-14 * dt))
	for _, part in if player.Character then player.Character:GetDescendants() else {} do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1 -- our own head is where the camera is
		end
	end
end

local lastSend = 0
local mySeatCar: Model? = nil
local hintUntil = 0
-- After the game's cameras (CarCamera + 1, CameraGuard + 3), so the sight wins.
RunService:BindToRenderStep("NafisTurret", Enum.RenderPriority.Camera.Value + 5, function(dt)
	-- Mount guns on turret cars that don't have one yet, aim everyone else's.
	for _, other in game:GetService("CollectionService"):GetTagged("PlayerCar") do
		if other:IsA("Model") and other:GetAttribute("HasTurret") and not guns[other] then
			mountGun(other)
		end
	end
	for other, state in guns do
		if not other.Parent then
			guns[other] = nil
		elseif other ~= mySeatCar then
			local aim = other:GetAttribute("TurretAim")
			aimGun(other, state, if typeof(aim) == "Vector3" then aim else nil, dt)
		end
	end

	local car, gunner = turretCar()
	if player:GetAttribute("Prologue") or player:GetAttribute("InMenu") then
		car, gunner = nil, false -- (no gun, and no gun text, in the tutorial)
	end
	local myGun = car and guns[car]
	local now = os.clock()
	if car ~= mySeatCar or gunner ~= gunning then
		hintUntil = now + 7
		aimHeld.Touch = nil
	end
	mySeatCar, gunning = car, gunner
	gui.Enabled = car ~= nil
	aimButton.Visible = gunner and fireButton.Visible
	setSighting(gunner and myGun ~= nil and next(aimHeld) ~= nil)
	if car and myGun and sighting then
		sightCamera(car, myGun, dt)
	end
	turn = Vector2.zero
	if not car then
		return
	end
	local aim, screen = aimPoint(car)
	local heat = 0
	if myGun then
		-- Through the sight the gun points exactly where the camera looks, so the two stay lined up.
		local tiltHeight = myGun.mount.WorldPosition + myGun.mount.WorldCFrame.UpVector * TILT.Y
		local gunAim = if sighting then tiltHeight + workspace.CurrentCamera.CFrame.LookVector * 600 else aim
		aimGun(car, myGun, gunAim, dt)
		heat = CombatMath.heatAt(myGun.heat, now, TurretConfig)
	end
	local locked = myGun ~= nil and now < myGun.heat.lockedUntil
	crosshair.Position = UDim2.fromOffset(screen.X, screen.Y)
	heatBack.Position = UDim2.fromOffset(screen.X + (if sighting then 78 else 30), screen.Y)
	heatFill.Size = UDim2.fromScale(1, math.clamp(heat, 0, 1))
	heatFill.BackgroundColor3 = if locked then HOT else COLD:Lerp(HOT, math.clamp(heat, 0, 1) ^ 2)
	heatFill.BackgroundTransparency = if locked and now % 0.36 < 0.18 then 0.6 else 0
	hint.Visible = now < hintUntil and not fireButton.Visible
	if hint.Visible then
		hint.Text = if not gunner
			then "Left mouse: fire the roof gun"
			elseif UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then "R2: fire   L2: sights"
			else "Left mouse: fire   Right mouse: sights"
	end
	if next(fireHeld) ~= nil and not locked and now - lastSend >= TurretConfig.Interval then
		lastSend = now
		remote:FireServer("Fire", aim, sighting)
	end
end)

-- Tracers (everyone's shots) ----------------------------------------------------------------
local tracerFolder = Instance.new("Folder")
tracerFolder.Name = "TurretTracers"
tracerFolder.Parent = workspace

-- Hit marker: the crosshair flashes red on a hit, and grows orange on a kill.
local markerToken = 0
local function hitMarker(kill: boolean)
	markerToken += 1
	local token = markerToken
	local color = if kill then Color3.fromRGB(255, 150, 40) else Color3.fromRGB(255, 60, 60)
	ringEdge.Color = color
	for _, line in crosshair:GetChildren() do
		if line:IsA("Frame") then
			line.BackgroundColor3 = color
		end
	end
	crosshair.Size = if kill then UDim2.fromOffset(40, 40) else UDim2.fromOffset(30, 30)
	task.delay(if kill then 0.35 else 0.12, function()
		if markerToken ~= token then
			return
		end
		ringEdge.Color = Color3.new(1, 1, 1)
		for _, line in crosshair:GetChildren() do
			if line:IsA("Frame") then
				line.BackgroundColor3 = Color3.new(1, 1, 1)
			end
		end
		crosshair.Size = UDim2.fromOffset(26, 26)
	end)
end

remote.OnClientEvent:Connect(function(action: string, from: any, to: any, hit: any, shooterUserId: any)
	if action == "Marker" then
		hitMarker(from == true)
		return
	end
	if action ~= "Tracer" or typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	-- Own shots start at our gun as we see it now (the server's origin is where the mount was
	-- when the shot reached it, a few studs behind at speed). Barrel fix, 2026-12-16.
	if shooterUserId == player.UserId then
		local car = turretCar()
		local body = car and car.PrimaryPart
		local mount = body and body:FindFirstChild("TurretMount")
		if mount and mount:IsA("Attachment") then
			from = mount.WorldPosition
		end
		if sighting then
			kick += math.rad(0.35)
			yaw += math.rad(math.random() - 0.5) * 0.3
		end
	end
	for _, state in guns do
		if (state.mount.WorldPosition - from).Magnitude < 12 then
			state.kick = 1
		end
	end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - from).Magnitude > 900 then
		return
	end
	local dir = (to - from).Unit
	-- Muzzle flash at the barrel ends + shot sound.
	local muzzle = from + dir * MUZZLE + Vector3.new(0, TILT.Y, 0)
	local flash = Instance.new("Part")
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.CastShadow = false
	flash.Shape = Enum.PartType.Ball
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.fromRGB(255, 200, 90)
	flash.Size = Vector3.new(1, 1, 1)
		* (0.9 + math.random() * 0.5)
		* (if sighting and shooterUserId == player.UserId then 0.3 else 1) -- it must not blind our own sight
	flash.Position = muzzle
	local light = Instance.new("PointLight")
	light.Color = flash.Color
	light.Range = 14
	light.Brightness = 3
	light.Parent = flash
	flash.Parent = tracerFolder
	task.delay(0.05, function()
		flash:Destroy()
	end)
	playAt(SOUNDS.Shot, muzzle, 0.9, 380)
	local tracer = Instance.new("Part")
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.CastShadow = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = TRACER_COLOR
	-- The tracer leaves the barrel tip (the muzzle), not the gun's mount inside the ring.
	local start = if (to - muzzle).Magnitude > 1 then muzzle else from
	local span = (to - start).Magnitude
	tracer.Size = Vector3.new(0.15, 0.15, span)
	tracer.CFrame = CFrame.lookAt(start, to) * CFrame.new(0, 0, -span / 2)
	tracer.Parent = tracerFolder
	task.delay(TRACER_LIFE, function()
		tracer:Destroy()
	end)
	if hit then
		local spark = Instance.new("Part")
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanQuery = false
		spark.CanTouch = false
		spark.Shape = Enum.PartType.Ball
		spark.Material = Enum.Material.Neon
		spark.Color = Color3.fromRGB(255, 240, 200)
		spark.Size = Vector3.new(0.8, 0.8, 0.8)
		spark.Position = to
		spark.Parent = tracerFolder
		task.delay(0.06, function()
			spark:Destroy()
		end)
		playAt(SOUNDS.Impact, to, 0.7, 200)
	end
end)
