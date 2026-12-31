-- Project EXOTIC client (Abdur 2026-12-13): sends intents only; the server decides everything.
-- Active only while you sit in your own EXOTIC car. Keys (ContextActionService, so they also
-- get touch buttons on phones):
--   Q / ButtonX  ability (fly, fire, phase, rewind)
--   E / ButtonY  land (AETHER) / next weapon (HAVOC)
--   Space / LeftControl  climb / dive while flying
-- Also plays the visuals the server reports: wing deploy (ExoticDeploy attribute) and HAVOC shot
-- tracers. No damage, movement or cooldown is decided here.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Contract = require(ReplicatedStorage.Shared.Contract)
local ExoticConfig = require(AbdurShared.ExoticConfig)
local remotes = AbdurShared:WaitForChild("Remotes")
local actionRemote = remotes:WaitForChild("Abdur_ExoticAction") :: RemoteEvent
local stateRemote = remotes:WaitForChild("Abdur_ExoticState") :: RemoteEvent

local player = Players.LocalPlayer
local seq = 0
local pitchUp, pitchDown = false, false
local bound = false
local lastSend = 0

local LABELS = {
	AetherX01 = { "Fly", "Land" },
	HavocX02 = { "Fire", "Weapon" },
	NullX03 = { "Phase", nil },
	ChronosX04 = { "Rewind", nil },
}

-- ---------------------------------------------------------------- HUD
local gui = Instance.new("ScreenGui")
gui.Name = "ExoticHud"
gui.ResetOnSpawn = false
gui.Enabled = false
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -96)
panel.Size = UDim2.fromOffset(300, 58)
panel.BackgroundColor3 = Color3.fromRGB(16, 12, 28)
panel.BackgroundTransparency = 0.2
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = panel
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(150, 90, 255)
stroke.Thickness = 2
stroke.Parent = panel
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Size = UDim2.new(1, -16, 0, 22)
title.Position = UDim2.fromOffset(8, 4)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = Color3.fromRGB(200, 170, 255)
title.Parent = panel
local bar = Instance.new("Frame")
bar.Position = UDim2.fromOffset(8, 30)
bar.Size = UDim2.new(1, -16, 0, 8)
bar.BackgroundColor3 = Color3.fromRGB(40, 32, 60)
bar.Parent = panel
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.fromRGB(80, 230, 255)
fill.Parent = bar
local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Size = UDim2.new(1, -16, 0, 16)
status.Position = UDim2.fromOffset(8, 40)
status.Font = Enum.Font.Gotham
status.TextSize = 13
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextColor3 = Color3.fromRGB(220, 220, 235)
status.Parent = panel
gui.Parent = player:WaitForChild("PlayerGui")

local function myExoticCar(): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local car = seat and seat:FindFirstAncestorOfClass("Model")
	if car and car:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId then
		local id = car:GetAttribute("VehicleId")
		if typeof(id) == "string" and LABELS[id] then
			return car
		end
	end
	return nil
end

-- ---------------------------------------------------------------- input
local function send(action: string, payload: any?)
	actionRemote:FireServer(action, payload)
end

local function onPrimary(_, state)
	if state == Enum.UserInputState.Begin then
		send("Primary")
	end
	return Enum.ContextActionResult.Sink
end

local function onSecondary(_, state)
	if state == Enum.UserInputState.Begin then
		local car = myExoticCar()
		send(if car and car:GetAttribute("VehicleId") == "HavocX02" then "Mode" else "Secondary")
	end
	return Enum.ContextActionResult.Sink
end

local function onPitch(name, state)
	local down = state == Enum.UserInputState.Begin
	if name == "ExoticClimb" then
		pitchUp = down
	else
		pitchDown = down
	end
	local car = myExoticCar()
	local flying = car and car:GetAttribute("ExoticMode") ~= nil and car:GetAttribute("VehicleId") == "AetherX01"
	return if flying then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
end

local function bind(id: string)
	if bound then
		return
	end
	bound = true
	local labels = LABELS[id]
	ContextActionService:BindAction("ExoticPrimary", onPrimary, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle("ExoticPrimary", labels[1])
	if labels[2] then
		ContextActionService:BindAction("ExoticSecondary", onSecondary, true, Enum.KeyCode.E, Enum.KeyCode.ButtonY)
		ContextActionService:SetTitle("ExoticSecondary", labels[2])
	end
	if id == "AetherX01" then
		ContextActionService:BindAction("ExoticClimb", onPitch, false, Enum.KeyCode.Space)
		ContextActionService:BindAction("ExoticDive", onPitch, false, Enum.KeyCode.LeftControl)
	end
	title.Text = `{ExoticConfig.DisplayNames[id]}  ·  Q {labels[1]}`
		.. (if labels[2] then `  ·  E {labels[2]}` else "")
	status.Text = ""
	gui.Enabled = true
end

local function unbind()
	if not bound then
		return
	end
	bound = false
	for _, n in { "ExoticPrimary", "ExoticSecondary", "ExoticClimb", "ExoticDive" } do
		ContextActionService:UnbindAction(n)
	end
	pitchUp, pitchDown = false, false
	gui.Enabled = false
end

-- From the roof of the car towards what the mouse (touch: the screen centre) points at.
local function aimFrom(car: Model): Vector3
	local camera = workspace.CurrentCamera
	local screen = if UserInputService.MouseEnabled
		then UserInputService:GetMouseLocation()
		else camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { car, player.Character :: any }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	local at = if hit then hit.Position else ray.Origin + ray.Direction * 600
	return (at - car:GetPivot().Position - Vector3.new(0, 4, 0)).Unit
end

RunService.Heartbeat:Connect(function()
	local car = myExoticCar()
	if not car then
		unbind()
		return
	end
	bind(car:GetAttribute("VehicleId") :: string)
	local now = os.clock()
	if now - lastSend < 1 / 15 then
		return
	end
	lastSend = now
	local seat = car:FindFirstChildOfClass("VehicleSeat")
	seq += 1
	local aim = aimFrom(car)
	send("Input", {
		seq = seq,
		throttle = if seat then seat.ThrottleFloat else 0,
		steer = if seat then seat.SteerFloat else 0,
		pitch = (if pitchUp then 1 else 0) - (if pitchDown then 1 else 0),
		aim = aim,
	})
end)

-- Mouse click also fires for HAVOC (when not over UI).
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
		local car = myExoticCar()
		if car and car:GetAttribute("VehicleId") == "HavocX02" then
			send("Primary")
		end
	end
end)

-- ---------------------------------------------------------------- server state + effects
local function tracer(from: Vector3, to: Vector3, color: Color3)
	local len = (to - from).Magnitude
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = Vector3.new(0.3, 0.3, len)
	p.CFrame = CFrame.lookAt((from + to) / 2, to)
	p.Parent = workspace
	Debris:AddItem(p, 0.08)
end

-- HAVOC's missile as the server flies it, until it lands or its time is up.
local missiles: { [string]: Part } = {}
local function missile(id: string, from: Vector3, velocity: Vector3, life: number)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 170, 70)
	p.Size = Vector3.new(0.5, 0.5, 2.4)
	p.CFrame = CFrame.lookAt(from, from + velocity)
	local smoke = Instance.new("Smoke")
	smoke.Size, smoke.Opacity, smoke.RiseVelocity = 0.6, 0.35, 0
	smoke.Parent = p
	p.Parent = workspace
	missiles[id] = p
	TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Linear), { Position = from + velocity * life }):Play()
	task.delay(life + 0.2, function()
		missiles[id] = nil
		p:Destroy()
	end)
end

stateRemote.OnClientEvent:Connect(function(s)
	if typeof(s) ~= "table" then
		return
	end
	if s.fx then
		if s.fx == "Laser" and typeof(s.from) == "Vector3" and typeof(s.to) == "Vector3" then
			tracer(s.from, s.to, Color3.fromRGB(255, 60, 40))
		elseif s.fx == "Raygun" and typeof(s.from) == "Vector3" and typeof(s.to) == "Vector3" then
			tracer(s.from, s.to, Color3.fromRGB(80, 255, 160))
		elseif s.fx == "Missile" then
			missile(s.id, s.from, s.vel, s.life)
		elseif s.fx == "Boom" and typeof(s.at) == "Vector3" then
			if s.id and missiles[s.id] then
				missiles[s.id]:Destroy()
			end
			local e = Instance.new("Explosion")
			e.BlastPressure, e.BlastRadius, e.DestroyJointRadiusPercent = 0, s.radius or 13, 0
			e.Position = s.at
			e.Parent = workspace
		end
		return
	end
	local value, max = nil, 100
	if s.heat ~= nil then
		value = 100 - s.heat
		fill.BackgroundColor3 = if s.locked then Color3.fromRGB(255, 70, 50) else Color3.fromRGB(255, 170, 60)
	elseif s.energy ~= nil then
		value = s.energy
		fill.BackgroundColor3 = Color3.fromRGB(80, 230, 255)
	end
	if typeof(value) == "number" then
		fill.Size = UDim2.fromScale(math.clamp(value / max, 0, 1), 1)
	end
	local parts = {}
	if typeof(s.weapon) == "string" then
		table.insert(parts, `{s.weapon}` .. (if s.weapon == "Missile" and s.ammo then ` ({s.ammo})` else ""))
	end
	if typeof(s.cooldown) == "number" and s.cooldown > 0 then
		table.insert(parts, `ready in {math.ceil(s.cooldown)}s`)
	end
	if typeof(s.status) == "string" and s.status ~= "" then
		table.insert(parts, s.status)
	end
	status.Text = table.concat(parts, "  ·  ")
end)
