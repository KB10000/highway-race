--!strict
-- RS3 local instruments and moving controls. Shared car physics stay on the chassis.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)
local player = Players.LocalPlayer
local STEP = "AvdiRS3Driver"
local DRIVER = Vector3.new(-1.376,2.37,.80)
local RED, WHITE = Color3.fromRGB(255,53,60), Color3.fromRGB(247,248,255)
local ICE, DIM = Color3.fromRGB(130,218,255), Color3.fromRGB(51,64,82)
local BLACK = Color3.fromRGB(6,10,17)

local function part(parent: Instance, name: string, cf: CFrame, size: Vector3, col: Color3, mat: Enum.Material?): Part
	local p=Instance.new("Part")
	p.Name,p.Size,p.CFrame=name,size,cf
	p.Anchored,p.CanTouch,p.CanCollide,p.CanQuery=true,false,false,false
	p.CastShadow,p.Color,p.Material=false,col,mat or Enum.Material.SmoothPlastic
	p.Parent=parent
	return p
end

local function makePanel(car: Model)
	local panel=part(script,"RS3Instruments",CFrame.identity,Vector3.new(1.274,.421,.012),BLACK)
	panel.Parent=nil
	local centre=part(panel,"RSMonitor",CFrame.identity,Vector3.new(1.020,.477,.012),BLACK)
	local function screen(p: Part, w:number, h:number)
		local gui=Instance.new("SurfaceGui")
		gui.Name="DriveDisplay"
		gui.CanvasSize=Vector2.new(w,h)
		gui.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize
		gui.LightInfluence,gui.Brightness,gui.Face=0,1.15,Enum.NormalId.Back
		gui.Parent=p
		local bg=Instance.new("Frame")
		bg.Size=UDim2.fromScale(1,1)
		bg.BorderSizePixel,bg.BackgroundColor3=0,BLACK
		bg.Parent=gui
		return bg, gui
	end
	local cluster,gui=screen(panel,720,238)
	gui.Enabled=false
	local centreUI=screen(centre,520,244)
	local function bar(root: Frame,x:number,y:number,w:number,h:number,tint:Color3)
		local f=Instance.new("Frame")
		f.Position,f.Size=UDim2.fromOffset(x,y),UDim2.fromOffset(w,h)
		f.BorderSizePixel,f.BackgroundColor3=0,tint
		f.Parent=root
		return f
	end
	local function label(root:Frame, id:string, x:number,y:number,w:number,size:number,tint:Color3)
		local t=Instance.new("TextLabel")
		t.Name,t.Text,t.Font=id,id,Enum.Font.GothamBold
		t.TextSize,t.TextColor3,t.BackgroundTransparency=size,tint,1
		t.Position,t.Size=UDim2.fromOffset(x,y),UDim2.fromOffset(w,size+6)
		t.Parent=root
		return t
	end
	-- Swept bar tachometer with side gear and speed readouts.
	local revs: {Frame} = {}
	for i=1,24 do
		local height = 15+math.floor(19*math.sin(math.pi*i/25))
		local f=bar(cluster,36+(i-1)*27,51-height,20,height,if i>=21 then Color3.fromRGB(119,30,34) else DIM)
		f.Rotation=8
		revs[i]=f
	end
	local speed=label(cluster,"Speed",209,45,302,121,WHITE)
	label(cluster,"MPH",253,170,214,32,ICE)
	local gear=label(cluster,"Gear",518,64,145,85,WHITE)
	local mode=label(cluster,"AUTO",507,161,167,26,ICE)
	local rpmValue=label(cluster,"RPM",41,90,171,49,WHITE)
	label(cluster,"RPM",65,151,123,25,ICE)
	-- Performance monitor on the centre stack.
	local flag=bar(centreUI,23,14,16,30,RED)
	flag.Rotation=16
	label(centreUI,"RS 3",45,8,95,34,WHITE)
	label(centreUI,"DYNAMIC",315,11,185,27,ICE)
	bar(centreUI,19,56,482,3,DIM)
	local function meter(title:string, y:number, tint:Color3)
		label(centreUI,title,15,y,129,26,WHITE)
		bar(centreUI,152,y+8,252,15,DIM)
		local fill=bar(centreUI,152,y+8,0,15,tint)
		local num=label(centreUI,title.."Value",411,y-3,96,30,tint)
		return function(level:number)
			level=math.clamp(level,0,1)
			fill.Size=UDim2.fromOffset(math.round(level*252),15)
			num.Text=tostring(math.round(level*100)).."%"
		end
	end
	local throttle,brake,boost=meter("GAS",75,WHITE),meter("BRAKE",129,RED),meter("NITRO",183,ICE)
	local socket=Instance.new("Attachment")
	socket.Parent=panel
	socket.Position=Vector3.new(.40,.49,1.48)
	local glow=Instance.new("PointLight")
	glow.Color=Color3.fromRGB(217,224,255)
	glow.Brightness,glow.Range,glow.Shadows=2.5,4.3,false
	glow.Parent=socket
	local function position(origin:CFrame)
		panel.CFrame=origin*CFrame.new(-1.376474,2.907,-1.332)
		centre.CFrame=origin*CFrame.new(0,2.372,-1.299)
	end
	local last=-1
	local function update()
		local rpm=math.clamp(tonumber(car:GetAttribute("RpmFraction")) or 0,0,1)
		local lit=math.round(24*rpm)
		if lit~=last then
			for i,seg in revs do
				seg.BackgroundColor3=if i<=lit then (if i>=20 then RED else WHITE) else (if i>=21 then Color3.fromRGB(119,30,34) else DIM)
			end
			last=lit
		end
		rpmValue.Text=tostring(math.round(tonumber(car:GetAttribute("RPM")) or 0))
		gear.Text=tostring(car:GetAttribute("Gear") or "N")
		mode.Text=if car:GetAttribute("EngineOff") then "OFF" else string.upper(tostring(car:GetAttribute("Transmission") or "Auto"))
		throttle(math.max(0,tonumber(car:GetAttribute("Throttle")) or 0))
		brake(tonumber(car:GetAttribute("BrakeLoad")) or 0)
		boost(tonumber(car:GetAttribute("Nitro")) or 0)
		glow.Enabled=Lighting.ClockTime<6.5 or Lighting.ClockTime>17.4
	end
	-- Mirror the speedometer as soon as its text changes, including during shifts.
	local reading: TextLabel? = nil
	local watch: RBXScriptConnection? = nil
	local shift: RBXScriptConnection? = nil
	local function detach()
		if watch then watch:Disconnect() watch=nil end
		if shift then shift:Disconnect() shift=nil end
		reading=nil
	end
	local function sync()
		if reading and reading.Parent then return end
		detach()
		local hud=player.PlayerGui:FindFirstChild("AbdurHud")
		local gauge=hud and hud:FindFirstChild("Speedometer")
		local value=gauge and gauge:FindFirstChild("Value")
		if value and value:IsA("TextLabel") then
			reading=value
			local function refresh()
				speed.Text=value.Text
			end
			watch=value:GetPropertyChangedSignal("Text"):Connect(refresh)
			shift=car:GetAttributeChangedSignal("Gear"):Connect(function()
				gear.Text=tostring(car:GetAttribute("Gear") or "N")
			end)
			refresh()
		else
			speed.Text=tostring(math.round(Contract.Units.StudsPerSecondToMph(math.abs(tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0))))
		end
	end
	return panel,gui,update,position,sync,detach
end

-- CarBodyMotion already drives C0 for suspension. Use the steering side of
-- that same visual joint so no second weld can override it or move the hitbox.
local AXIS = Vector3.new(0, .355433, 1).Unit
local NAMES = {"RSGrip","RSHub","RSCarbon","RSAlloy","RSIndex","RSKeys"}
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
local disconnectDisplay: (() -> ())? = nil
local function clear()
	if disconnectDisplay then disconnectDisplay() disconnectDisplay=nil end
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
	if not car or not car:IsA("Model") or car:GetAttribute("VehicleId") ~= "AvdiRS3"
		or car:GetAttribute(Contract.Attributes.OwnerUserId) ~= player.UserId then return end
	local panel, gui, update, position, sync, detach = makePanel(car)
	disconnectDisplay=detach
	active = panel
	local nextRead, nextBind = 0, 0
	local lastAngle: number? = nil
	local function hide()
		restoreHUD()
		if gui.Enabled then
			detach()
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
			or (camera.CFrame.Position - body.CFrame:PointToWorldSpace(DRIVER)).Magnitude > 1.5 then
			hide()
			return
		end
		local screens = car:FindFirstChild("Screens")
		local offset = screens and screens:GetAttribute("RS3Frame")
		if not screens or not screens:IsA("MeshPart") or typeof(offset) ~= "CFrame" then
			hide()
			return
		end
		position(screens.CFrame * offset)
		if not gui.Enabled or now >= nextRead then
			sync()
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