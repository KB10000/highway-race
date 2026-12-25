--!strict
-- Bastion roof gun, client side (overnight plan B10, B11, B14). Active when this player may
-- fire (in the GunnerSeat, or driving a turret car with the gunner seat empty). Aim = where
-- the mouse points (touch: the screen centre, i.e. where the camera looks); hold the left
-- mouse button / the FIRE button to shoot. The server (Server/Turret) decides everything:
-- this only sends aim points and draws the crosshair, heat bar and everyone's tracers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Turret") :: RemoteEvent

local SEND_INTERVAL = 0.11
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

local heatBack = Instance.new("Frame")
heatBack.AnchorPoint = Vector2.new(0.5, 1)
heatBack.Position = UDim2.new(0.5, 0, 1, -120)
heatBack.Size = UDim2.fromOffset(200, 8)
heatBack.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
heatBack.BorderSizePixel = 0
heatBack.Parent = gui
local heatFill = Instance.new("Frame")
heatFill.Size = UDim2.fromScale(0, 1)
heatFill.BackgroundColor3 = Color3.fromRGB(255, 170, 60)
heatFill.BorderSizePixel = 0
heatFill.Parent = heatBack
local heatLabel = Instance.new("TextLabel")
heatLabel.AnchorPoint = Vector2.new(0.5, 1)
heatLabel.Position = UDim2.new(0.5, 0, 0, -2)
heatLabel.Size = UDim2.fromOffset(200, 16)
heatLabel.BackgroundTransparency = 1
heatLabel.Font = Enum.Font.GothamBold
heatLabel.TextSize = 12
heatLabel.TextColor3 = Color3.new(1, 1, 1)
heatLabel.Text = "ROOF GUN  ·  hold left mouse"
heatLabel.Parent = heatBack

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

-- Who may shoot (mirrors Server/Turret; the server re-checks) -------------------------------
local function turretCar(): Model?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if not seat then
		return nil
	end
	local car = seat:FindFirstAncestorOfClass("Model")
	while car and not car:GetAttribute("HasTurret") do
		car = car:FindFirstAncestorOfClass("Model")
	end
	if not car then
		return nil
	end
	if seat.Name == "GunnerSeat" then
		return car
	end
	local gunnerSeat = car:FindFirstChild("GunnerSeat")
	if seat:IsA("VehicleSeat") and (not gunnerSeat or not (gunnerSeat :: Seat).Occupant) then
		return car
	end
	return nil
end

-- Input --------------------------------------------------------------------------------------
local mouseDown = false
local touchDown = false
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseDown = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseDown = false
	end
end)
fireButton.MouseButton1Down:Connect(function()
	touchDown = true
end)
fireButton.MouseButton1Up:Connect(function()
	touchDown = false
end)
fireButton.MouseLeave:Connect(function()
	touchDown = false
end)

local function aimPoint(car: Model): (Vector3, Vector2)
	local camera = workspace.CurrentCamera
	local screen = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled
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
	return if hit then hit.Position else ray.Origin + ray.Direction * 600, screen
end

-- Roof gun model (Blender: tools/blender/roofgun.py -> Assets/Nafis/Turret/RoofGun) ---------
-- Each client mounts it on every HasTurret car: "Ring" is welded to the TurretMount, the rest
-- hangs off an invisible pivot whose weld this client turns towards the aim (the gunner's own
-- aim here, everyone else's from the car's TurretAim attribute set by Server/Turret).
local PIVOT_Z = 1.9 -- matches roofgun.py
type Gun = { pivotWeld: Weld, mount: Attachment, aim: Vector3? }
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
	local pivot = Instance.new("Part")
	pivot.Name = "Pivot"
	pivot.Transparency = 1
	pivot.Size = Vector3.new(0.2, 0.2, 0.2)
	pivot.Parent = gun
	-- Blender up = +Z and forward = -Y import as Roblox up = +Y, forward = -Z, so the model's
	-- own pivot sits at the ring centre; place it on the mount, then weld.
	gun:PivotTo(mount.WorldCFrame)
	pivot.CFrame = mount.WorldCFrame * CFrame.new(0, PIVOT_Z, 0)
	local pivotWeld = Instance.new("Weld")
	pivotWeld.Part0 = body
	pivotWeld.Part1 = pivot
	pivotWeld.C0 = mount.CFrame * CFrame.new(0, PIVOT_Z, 0)
	pivotWeld.Parent = pivot
	for _, part in gun:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			if part ~= pivot then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = if part.Name == "Ring" then body else pivot
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
	gun.Parent = car
	guns[car] = { pivotWeld = pivotWeld, mount = mount }
end

local function aimGun(car: Model, state: Gun, aim: Vector3?)
	local body = car.PrimaryPart
	if not body then
		return
	end
	local base = body.CFrame * state.mount.CFrame * CFrame.new(0, PIVOT_Z, 0)
	local rotation = CFrame.new()
	if aim then
		local localDir = base:VectorToObjectSpace(aim - base.Position)
		if localDir.Magnitude > 1 then
			local yaw = math.atan2(-localDir.X, -localDir.Z)
			local flat = math.sqrt(localDir.X * localDir.X + localDir.Z * localDir.Z)
			local pitch = math.clamp(math.atan2(localDir.Y, flat), math.rad(-15), math.rad(55))
			rotation = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		end
	end
	state.pivotWeld.C0 = state.mount.CFrame * CFrame.new(0, PIVOT_Z, 0) * rotation
end

local lastSend = 0
local mySeatCar: Model? = nil
RunService.RenderStepped:Connect(function()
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
			aimGun(other, state, if typeof(aim) == "Vector3" then aim else nil)
		end
	end

	local car = if player:GetAttribute("Prologue") then nil else turretCar() -- (no gun, and no gun text, in the tutorial)
	mySeatCar = car
	gui.Enabled = car ~= nil
	if not car then
		return
	end
	local aim, screen = aimPoint(car)
	local myGun = guns[car]
	if myGun then
		aimGun(car, myGun, aim)
	end
	crosshair.Position = UDim2.fromOffset(screen.X, screen.Y)
	local heat = tonumber(player:GetAttribute("TurretHeat")) or 0
	heatFill.Size = UDim2.fromScale(math.clamp(heat, 0, 1), 1)
	heatFill.BackgroundColor3 = if heat > 0.85 then Color3.fromRGB(255, 70, 50) else Color3.fromRGB(255, 170, 60)
	local now = os.clock()
	if (mouseDown or touchDown) and now - lastSend >= SEND_INTERVAL then
		lastSend = now
		remote:FireServer("Fire", aim)
	end
end)

-- Tracers (everyone's shots) ----------------------------------------------------------------
local tracerFolder = Instance.new("Folder")
tracerFolder.Name = "TurretTracers"
tracerFolder.Parent = workspace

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

-- Overheat: the lock hiss for the gunner when the heat bar tops out.
player:GetAttributeChangedSignal("TurretHeat"):Connect(function()
	local heat = tonumber(player:GetAttribute("TurretHeat")) or 0
	local car = turretCar()
	if heat >= 1 and car and car.PrimaryPart then
		playAt(SOUNDS.Overheat, car.PrimaryPart.Position, 0.8, 60)
	end
end)

-- Hit marker: the crosshair flashes red on a hit, and grows orange on a kill.
local markerToken = 0
local function hitMarker(kill: boolean)
	markerToken += 1
	local token = markerToken
	local color = if kill then Color3.fromRGB(255, 150, 40) else Color3.fromRGB(255, 60, 60)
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
	end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - from).Magnitude > 900 then
		return
	end
	local dir = (to - from).Unit
	-- Muzzle flash at the barrel ends (roofgun.py: ~5.5 forward, ~2 up from the mount) + shot sound.
	local muzzle = from + dir * 5.5 + Vector3.new(0, PIVOT_Z, 0)
	local flash = Instance.new("Part")
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.CastShadow = false
	flash.Shape = Enum.PartType.Ball
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.fromRGB(255, 200, 90)
	flash.Size = Vector3.new(1, 1, 1) * (0.9 + math.random() * 0.5)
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
