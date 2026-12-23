--!strict
-- LocalScript in StarterPlayerScripts. The panel follows the original K63 screen
-- mesh, including the car's visual suspension, without changing its assembly.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)
local player = Players.LocalPlayer
local STEP = "K63CabinDisplay"
-- cab_csc.py, four studs per metre. The Back face is 0.018 studs from the
-- display centre, just outside the original glass face at 0.012 studs.
local MOUNT = CFrame.new(0, 3.944, -1.998) * CFrame.Angles(0.12, 0, 0) * CFrame.new(0, 0, 0.008)
local ICE, WHITE = Color3.fromRGB(108, 222, 247), Color3.fromRGB(237, 245, 252)
local HOT, TRACK = Color3.fromRGB(255, 86, 63), Color3.fromRGB(42, 60, 76)

-- The existing three clocks sit 0.448 studs apart. Draw on their faces
-- only while the player is in the driver's view, at the screen's 20 Hz rate.
local DIALS = CFrame.new(-1.504, 3.724, -1.887) * CFrame.Angles(-math.atan(0.15), 0, 0)
local function makeClocks(panel: Part)
	local face = panel:Clone()
	face.Name, face.Size = "InstrumentGlass", Vector3.new(1.344, 0.464, 0.012)
	face.Parent = panel
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face = "Cluster", Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(672, 232)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.Brightness, gui.LightInfluence = 1.1, 0
	gui.Parent = face
	local function rect(x: number, y: number, w: number, h: number, color: Color3, layer: number)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position, f.Size = UDim2.fromOffset(x,y), UDim2.fromOffset(w,h)
		f.BorderSizePixel, f.BackgroundColor3, f.ZIndex = 0, color, layer
		f.Parent = gui
		return f
	end
	local function disc(x: number, radius: number, color: Color3, z: number)
		local f = rect(x,116,2*radius,2*radius,color,z)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1,0)
		corner.Parent = f
		return f
	end
	local function clock(x: number, r: number, title: string, color: Color3)
		disc(x,r,TRACK,1)
		disc(x,r-4,Color3.fromRGB(6,11,18),2)
		for i=0,10 do
			local degrees = -126+i*25.2
			local t = math.rad(degrees)
			local tick = rect(x+math.sin(t)*(r-17),116-math.cos(t)*(r-17),6,if i%2==0 then 17 else 10,
				if i >= 9 and title == "RPM" then HOT else ICE,3)
			tick.Rotation = degrees
		end
		local label = Instance.new("TextLabel")
		label.Position = UDim2.fromOffset(x-62,116+r*0.32)
		label.Size = UDim2.fromOffset(124,36)
		label.Font, label.Text, label.TextSize = Enum.Font.GothamBold, title, 26
		label.TextColor3, label.BackgroundTransparency, label.ZIndex = WHITE,1,3
		label.Parent = gui
		local needle = rect(x,116,7,r-24,color,4)
		disc(x,10,WHITE,5)
		return function(v: number)
			local deg = math.clamp(v,0,1)*252-126
			local t = math.rad(deg)
			needle.Position = UDim2.fromOffset(x+math.sin(t)*(r-24)/2,116-math.cos(t)*(r-24)/2)
			needle.Rotation = deg
		end
	end
	local speed, rpm, boost = clock(112,80,"MPH",HOT),clock(336,104,"RPM",HOT),clock(560,80,"N2O",ICE)
	return face, function(mph: number, revs: number, charge: number)
		speed(mph/220)
		rpm(revs)
		boost(charge)
	end
end

local function makePanel(car: Model)
	local panel = Instance.new("Part")
	panel.Name = "K63InstrumentPanel"
	panel.Size = Vector3.new(0.944, 0.312, 0.02)
	panel.Anchored, panel.Massless = true, true
	panel.CanCollide, panel.CanTouch, panel.CanQuery = false, false, false
	panel.CastShadow, panel.Transparency = false, 1
	local face, needles = makeClocks(panel)
	local strips = {}
	for _,side in {-1,1} do
		local strip = Instance.new("Part")
		strip.Name, strip.Size = "InnerSeal", Vector3.new(0.187,0.046,1.25)
		strip.Color, strip.Material = Color3.fromRGB(21,22,26), Enum.Material.Fabric
		strip.Anchored, strip.CastShadow = true, false
		strip.CanCollide, strip.CanQuery, strip.CanTouch = false, false, false
		strip.Parent = panel
		strips[strip] = CFrame.new(side*2.125,5.286,0.068) * CFrame.Angles(-0.235,0,-side*0.25)
	end
	panel.Archivable = false
	local mount = Instance.new("Attachment")
	mount.Position, mount.Parent = Vector3.new(-1.12,0.36,2.2), panel
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(212,230,255), 3.75, 2
	light.Shadows, light.Parent = false, mount
	local function position(origin: CFrame)
		panel.CFrame = origin * MOUNT
		face.CFrame = origin * DIALS
		for strip, offset in strips do strip.CFrame = origin * offset end
	end

	local gui = Instance.new("SurfaceGui")
	gui.Name = "K63Instruments"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(472, 156)
	gui.LightInfluence, gui.Brightness = 0, 1.15
	gui.AlwaysOnTop, gui.Enabled = false, false
	gui.Parent = panel
	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(7, 15, 24)
	root.BorderSizePixel = 0
	root.Parent = gui

	local function label(s: string, x: number, y: number, w: number, size: number, tint: Color3)
		local t = Instance.new("TextLabel")
		t.Name = s
		t.Position = UDim2.fromOffset(x, y)
		t.Size = UDim2.fromOffset(w, size + 10)
		t.BackgroundTransparency = 1
		t.Font, t.TextSize, t.TextColor3, t.Text = Enum.Font.GothamBold, size, tint, s
		t.Parent = root
		return t
	end
	local function bar(x: number, y: number, w: number, h: number, tint: Color3)
		local f = Instance.new("Frame")
		f.Position, f.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		f.BackgroundColor3, f.BorderSizePixel = tint, 0
		f.Parent = root
		return f
	end
	label("K63", 9, 18, 90, 30, ICE)
	label("MPH", 9, 67, 90, 26, WHITE)
	local speed = label("Speed", 102, 9, 198, 96, WHITE)
	bar(322, 17, 3, 90, TRACK)
	local gear = label("Gear", 332, 5, 128, 78, ICE)
	local mode = label("AUTO", 332, 87, 128, 19, WHITE)
	-- Normalized tachometer. Keep the redline segment visible at idle.
	bar(18, 125, 436, 14, TRACK)
	bar(410, 125, 44, 14, Color3.fromRGB(124, 46, 46))
	local fill = bar(18, 125, 0, 14, ICE)
	local primary: TextLabel? = nil
	local mirror: RBXScriptConnection? = nil
	local function disconnectMirror()
		if mirror then mirror:Disconnect() mirror = nil end
		primary = nil
	end
	local function update()
		local velocity = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
		local mph = math.round(Contract.Units.StudsPerSecondToMph(math.abs(velocity)))
		-- Keep both readouts on the HUD's clock while accelerating or braking.
		if not primary or not primary.Parent then
			disconnectMirror()
			local hud = player.PlayerGui:FindFirstChild("AbdurHud")
			local gauge = hud and hud:FindFirstChild("Speedometer")
			local value = gauge and gauge:FindFirstChild("Value")
			if value and value:IsA("TextLabel") then
				primary = value
				local function sync()
					if tonumber(value.Text) then speed.Text = value.Text end
				end
				sync()
				mirror = value:GetPropertyChangedSignal("Text"):Connect(sync)
			end
		end
		if not primary or not tonumber(primary.Text) then speed.Text = tostring(mph) end
		gear.Text = tostring(car:GetAttribute("Gear") or "N")
		mode.Text = if car:GetAttribute("EngineOff") then "OFF"
			else string.upper(tostring(car:GetAttribute("Transmission") or "Auto"))
		local rpm = math.clamp(tonumber(car:GetAttribute("RpmFraction")) or 0, 0, 1)
		needles(mph, rpm, tonumber(car:GetAttribute("Nitro")) or 0)
		local hour = game:GetService("Lighting").ClockTime
		light.Enabled = hour > 17.5 or hour < 6.5
		fill.Size = UDim2.fromOffset(math.round(436 * rpm), 14)
		fill.BackgroundColor3 = if rpm >= 0.9 then HOT else ICE
	end
	return panel, gui, update, position, disconnectMirror
end

-- CarBodyMotion already drives C0 for suspension. Use the steering side of
-- that same visual joint so no second weld can override it or move the hitbox.
local AXIS = Vector3.new(0, 0.46, 1).Unit
local NAMES = {"K63Grip", "K63Hub", "K63Spokes", "K63Emblem", "K63Keys", "K63Index"}
type Joint = {motor: Weld, base: CFrame, rest: CFrame}
local joints: {[string]: Joint} = {}

local function release(j: Joint)
	if j.motor.Parent then j.motor.C1 = j.base end
end

local function bind(car: Model)
	for _, name in NAMES do
		if joints[name] then continue end
		local part = car:FindFirstChild(name)
		if not part or not part:IsA("MeshPart") then continue end
		local rest = part:GetAttribute("ColumnRest")
		local motor = part:FindFirstChild("BodyMotion")
		if typeof(rest) ~= "CFrame" or not motor or not motor:IsA("Weld") or motor.Part1 ~= part then continue end
		joints[name] = {motor = motor, base = motor.C1, rest = rest}
	end
end

-- In the driver's view the default speedometer sits directly over the wheel.
local moved: GuiObject? = nil
local saved = UDim2.new()
local function restoreHUD()
	if moved and moved.Parent then moved.Position = saved end
	moved = nil
end
local function alignHUD(view: Vector2)
	if view.X < 1150 or view.Y < 670 then restoreHUD() return end
	local hud = player.PlayerGui:FindFirstChild("AbdurHud")
	local gauge = hud and hud:FindFirstChild("Speedometer")
	if not gauge or not gauge:IsA("GuiObject") then restoreHUD() return end
	if moved ~= gauge then
		restoreHUD()
		moved, saved = gauge, gauge.Position
	end
	local pos = UDim2.new(1, -math.round((1-gauge.AnchorPoint.X)*gauge.AbsoluteSize.X)-24, saved.Y.Scale, saved.Y.Offset)
	if gauge.Position ~= pos then gauge.Position = pos end
end

local seatConnection: RBXScriptConnection? = nil
local active: Part? = nil
local clearMirror: (() -> ())? = nil
local function clear()
	if clearMirror then clearMirror() clearMirror = nil end
	restoreHUD()
	for _, joint in joints do release(joint) end
	table.clear(joints)
	if active then
		RunService:UnbindFromRenderStep(STEP)
		active:Destroy()
		active = nil
	end
end

local function seatChanged(h: Humanoid)
	clear()
	local seat = h.SeatPart
	if not seat or not seat:IsA("VehicleSeat") then return end
	local car = seat.Parent
	if not car or not car:IsA("Model") or car:GetAttribute("VehicleId") ~= "MercK63Coupe"
		or car:GetAttribute(Contract.Attributes.OwnerUserId) ~= player.UserId then return end
	local panel, gui, update, position, disconnectMirror = makePanel(car)
	clearMirror = disconnectMirror
	active = panel
	local nextRead, nextBind = 0, 0
	local lastAngle: number? = nil
	local function hide()
		restoreHUD()
		if gui.Enabled then
			disconnectMirror()
			gui.Enabled = false
			panel.Parent = nil
		end
	end
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, function()
		if h.SeatPart ~= seat or h.Health <= 0 or seat.Parent ~= car or not car:IsDescendantOf(workspace) then
			clear()
			return
		end
		local now = os.clock()
		if now >= nextBind then
			bind(car)
			nextBind = math.huge
			for _, name in NAMES do
				if not joints[name] then nextBind = now + 0.25 break end
			end
			lastAngle = nil
		end
		local angle = -math.rad(110) * math.clamp(tonumber(car:GetAttribute("SteerInput")) or 0, -1, 1)
		for name, j in joints do
			if not j.motor.Parent or not j.motor.Part1 or j.motor.Part1.Parent ~= car then
				release(j)
				joints[name] = nil
				nextBind = 0
			elseif lastAngle ~= angle then
				j.motor.C1 = j.rest:Inverse() * CFrame.fromAxisAngle(AXIS, -angle) * j.rest * j.base
			end
		end
		lastAngle = angle
		-- CarCamera sets this only for its two interior modes. The dashboard
		-- camera sits forward of the screen, so only the driver's eyes qualify.
		local glass = car:FindFirstChild("Glass")
		local camera, body = workspace.CurrentCamera, car.PrimaryPart
		if not camera or not body or not glass or not glass:IsA("BasePart") or glass.LocalTransparencyModifier < 0.8
			or (camera.CFrame.Position - body.CFrame:PointToWorldSpace(Vector3.new(-1.48, 3.34, 1.0))).Magnitude > 1.5 then
			hide()
			return
		end
		local screens = car:FindFirstChild("Screens")
		local offset = screens and screens:GetAttribute("K63Frame")
		if not screens or not screens:IsA("MeshPart") or typeof(offset) ~= "CFrame" then
			hide()
			return
		end
		position(screens.CFrame * offset)
		if not gui.Enabled or now >= nextRead then
			alignHUD(camera.ViewportSize)
			update()
			nextRead = now + 0.05
			if not gui.Enabled then
				gui.Enabled = true
				panel.Parent = car
			end
		end
	end)
end

local function disconnect()
	if seatConnection then seatConnection:Disconnect() seatConnection = nil end
	clear()
end
local function follow(character: Model)
	disconnect()
	local h = character:WaitForChild("Humanoid", 10)
	if not h or not h:IsA("Humanoid") or player.Character ~= character then return end
	seatConnection = h:GetPropertyChangedSignal("SeatPart"):Connect(function() seatChanged(h) end)
	seatChanged(h)
end
player.CharacterRemoving:Connect(disconnect)
player.CharacterAdded:Connect(follow)
script.Destroying:Connect(disconnect)
if player.Character then task.spawn(follow, player.Character) end