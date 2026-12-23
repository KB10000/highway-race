--!strict
-- Local reticles, saucer beams and impact afterglow. The server supplies the
-- target and deadline. Neither lifting nor damage depends on rendering.
local Players = game:GetService("Players")
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Abdur")
local Config = require(shared.Config)
local Names = require(shared.Names)
local Quality = require(shared.Quality)
local Flipbook = require(script.Parent:WaitForChild("Flipbook"))
local player = Players.LocalPlayer

local CYAN = Color3.fromRGB(13, 226, 255)
local VIOLET = Color3.fromRGB(145, 64, 255)
local RED = Color3.fromRGB(255, 40, 24)
local GOLD = Color3.fromRGB(255, 163, 39)
local WHITE = Color3.fromRGB(246, 255, 255)
local ROTATE_UP = CFrame.Angles(0, 0, math.pi / 2)
local FX = {}
local started = false

local function lit(): boolean
	return not Quality.Get().low and player:GetAttribute(Names.Attributes.ScreenLights) ~= false
end

local function near(point: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - point).Magnitude < 950
end

local function part(parent: Instance, cf: CFrame, size: Vector3, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = "StrikeLight"
	p.Anchored = true
	p.CastShadow = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.Transparency = transparency
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function fade(item: Instance, duration: number, props: any)
	TweenService:Create(item, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function panel(
	root: Instance,
	x: number,
	y: number,
	width: number,
	height: number,
	color: Color3,
	degrees: number
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(width, height)
	f.Position = UDim2.new(0.5, x, 0.5, y)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Rotation = degrees
	f.Parent = root
	return f
end

-- A fixed canvas keeps outlines legible across the road, including slopes.
local function canvas(plate: Part): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sight"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(640, 640)
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = plate
	return gui
end

local function ring(root: Instance, diameter: number, color: Color3, width: number): Frame
	local circle = panel(root, 0, 0, diameter, diameter, color, 0)
	circle.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	local edge = Instance.new("UIStroke")
	edge.Color = color
	edge.Thickness = width
	edge.Parent = circle
	return circle
end

local function marker(owner: Instance, laser: boolean)
	local deadline = owner:GetAttribute("ImpactAt")
	if typeof(deadline) ~= "number" or deadline <= workspace:GetServerTimeNow() then
		return
	end
	local point: Vector3
	if owner:IsA("Model") then
		local center = owner.PrimaryPart or owner:WaitForChild("Circle", 0.4)
		if not owner.Parent then
			return
		end
		point = if center and center:IsA("BasePart") then center.Position else owner:GetPivot().Position
	elseif owner:IsA("BasePart") then
		point = owner.Position
	else
		return
	end
	if not near(point) then
		return
	end
	local duration = if laser then Config.Aliens.LaserTelegraph else Config.Police.ShellTelegraph
	local radius = if laser then Config.Aliens.LaserRadius else Config.Police.ShellBlastRadius
	local startScale = if laser then 1.55 else Config.Police.ShellRingStart
	local normal = owner:GetAttribute("StrikeNormal")
	if typeof(normal) ~= "Vector3" then
		normal = Vector3.yAxis
	end
	local cf = CFrame.new(point + normal * 0.10) * CFrame.fromRotationBetweenVectors(Vector3.yAxis, normal)
	local primary, accent = if laser then CYAN else RED, if laser then VIOLET else GOLD
	local size = radius * 2 * startScale * 1.15
	local plate = part(workspace, cf, Vector3.new(size, 0.025, size), primary, 1)
	plate.Name = if laser then "SaucerLock" else "ShellLock"
	Debris:AddItem(plate, duration + 0.3)
	local gui = canvas(plate)
	local diameter = 640 * radius * 2 / size
	-- The inner, solid edge is the actual danger radius throughout. The
	-- moving ring closes in on it in server time, even if replication is late.
	ring(gui, diameter, primary, 8)
	ring(gui, diameter * 0.46, accent, 4)
	local outer = ring(gui, diameter * startScale, accent, 5)
	local ticks = if Quality.Get().low then 12 else 28
	for i = 0, ticks - 1 do
		local a = 2 * math.pi * i / ticks
		local major = i % (ticks / 4) == 0
		local r = (diameter * 0.5) - 18
		panel(
			gui,
			math.cos(a) * r,
			math.sin(a) * r,
			if major then 24 else 12,
			if major then 9 else 5,
			if major then WHITE else primary,
			math.deg(a)
		)
	end
	local arms = if laser then 3 else 4
	for i = 0, arms - 1 do
		local a = math.pi * 2 * i / arms
		local dx, dz = math.cos(a), math.sin(a)
		panel(gui, dx * 27, dz * 27, 31, 5, WHITE, math.deg(a))
		-- Each pair of segments is anchored to the moving edge.
		for _, side in { -1, 1 } do
			local mark =
				panel(outer, dx * 16 - side * dz * 11, dz * 16 + side * dx * 11, 32, 8, WHITE, math.deg(a) + side * 46)
			mark.Position += UDim2.fromScale(dx * 0.5, dz * 0.5)
		end
	end
	local beacon = part(plate, cf * CFrame.new(0, 6, 0) * ROTATE_UP, Vector3.new(12, 0.34, 0.34), accent, 0.18)
	beacon.Shape = Enum.PartType.Cylinder
	local air = part(plate, beacon.CFrame, Vector3.new(12, 2.6, 2.6), primary, 0.87)
	air.Shape = Enum.PartType.Cylinder
	-- Upright perimeter marks remain visible at a low chase-camera angle.
	for i = 0, arms - 1 do
		local a = math.pi * 2 * i / arms
		local frame = cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.5, radius)
		part(plate, frame, Vector3.new(0.38, 3, 0.36), primary, 0.22)
		part(plate, frame * CFrame.new(0, 1.5, 0), Vector3.new(0.75, 0.35, 0.75), accent, 0.07)
	end
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local left = deadline - workspace:GetServerTimeNow()
		if left <= 0 or not plate.Parent or not owner:IsDescendantOf(workspace) then
			connection:Disconnect()
			plate:Destroy()
			return
		end
		local t = 1 - math.clamp(left / duration, 0, 1)
		local d = diameter * (1 + (startScale - 1) * (1 - t * t))
		outer.Size = UDim2.fromOffset(d, d)
		outer.Rotation = if laser then 120 * t else -35 * (1 - t)
		local h = 12 - 10 * t
		local both = cf * CFrame.new(0, h * 0.5, 0) * ROTATE_UP
		beacon.Size = Vector3.new(h, 0.36 + t * 0.7, 0.36 + t * 0.7)
		air.Size = Vector3.new(h, 2.6 + t, 2.6 + t)
		beacon.CFrame = both
		air.CFrame = both
	end)
end

-- Spots that already have their own effect, so the Explosion that follows doesn't double it.
local struck: { { at: Vector3, time: number } } = {}
local function alreadyStruck(point: Vector3): boolean
	for i = #struck, 1, -1 do
		if os.clock() - struck[i].time > 1 then
			table.remove(struck, i)
		elseif (struck[i].at - point).Magnitude < 4 then
			return true
		end
	end
	return false
end

-- Fire and smoke. `size` is roughly how wide it gets, in studs. The drawings are flat cards, so
-- they float clear of the road: one that crosses it shows a straight cut (Abdur 2026-12-22).
local function blast(point: Vector3, size: number)
	local camera = workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - point).Magnitude else 0
	local turn = math.random(0, 359)
	local middle = point + Vector3.yAxis * size * 0.52
	Flipbook.Burst("Fireball", middle, { size = size * 1.3, spin = turn, front = 2 })
	-- Right on top of you one fireball already fills the screen; more is a white-out.
	if distance > 350 or distance < 45 or Quality.Get().low then
		return
	end
	-- A second, smaller burst off to one side keeps two blasts from looking the same.
	local side = Vector3.new(math.cos(turn), 0.7, math.sin(turn)) * size * 0.26
	Flipbook.Burst(
		"Fireball",
		middle + side,
		{ size = size * 0.8, spin = turn + 130, delay = 0.09, time = 1.2, front = 3 }
	)
end

local function impact(target: Vector3, source: Vector3?)
	table.insert(struck, { at = target, time = os.clock() })
	if not near(target) then
		return
	end
	local primary, secondary = if source then CYAN else GOLD, if source then VIOLET else RED
	local radius = if source then Config.Aliens.LaserRadius else Config.Police.ShellBlastRadius
	local group = Instance.new("Folder")
	group.Name = if source then "SaucerStrike" else "ShellBurst"
	group.Parent = workspace
	Debris:AddItem(group, 1)
	local base = CFrame.new(target + Vector3.yAxis * 0.4)
	local core = part(group, base, Vector3.one, primary, 1) -- only carries the light
	if source then
		Flipbook.Burst("Plasma", target + Vector3.yAxis * radius * 1.1, { size = radius * 2.6, color = CYAN, front = 3 })
	else
		blast(target, radius * 2.1)
	end
	local field = part(group, base, Vector3.new(radius * 3, 0.04, radius * 3), primary, 1)
	local edge = ring(canvas(field), 85, primary, 17)
	local outline = edge:FindFirstChildWhichIsA("UIStroke") :: UIStroke
	fade(edge, 0.49, { Size = UDim2.fromOffset(621, 621) })
	fade(outline, 0.49, { Thickness = 2, Transparency = 1 })
	if lit() then
		local light = Instance.new("PointLight")
		light.Range = radius * 2.3
		light.Brightness = 4
		light.Color = primary
		light.Parent = core
		fade(light, 0.48, { Brightness = 0 })
	end
	if source and (source - target).Magnitude > 0.05 then
		local distance = (source - target).Magnitude
		local beam = CFrame.lookAt((source + target) * 0.5, target) * CFrame.Angles(0, math.pi / 2, 0)
		-- Three concentric layers cool down independently after the strike.
		local function shaft(width: number, tint: Color3, transparency: number, lifetime: number)
			local line = part(group, beam, Vector3.new(distance, width, width), tint, transparency)
			line.Shape = Enum.PartType.Cylinder
			fade(line, lifetime, { Transparency = 1, Size = Vector3.new(distance, 0.08, 0.08) })
		end
		shaft(1.6, WHITE, 0, 0.4)
		shaft(3.6, CYAN, 0.32, 0.5)
		shaft(8, VIOLET, 0.76, 0.58)
		if not Quality.Get().low then
			for i = 1, 5 do
				local pos = beam * CFrame.new(distance * (i / 6 - 0.5), 0, 0)
				local wave = part(group, pos, Vector3.new(0.27, 3, 3), if i % 2 == 0 then CYAN else VIOLET, 0.29)
				wave.Shape = Enum.PartType.Cylinder
				fade(
					wave,
					0.38,
					{ CFrame = pos * CFrame.new(distance / 7, 0, 0), Size = Vector3.new(0.05, 10, 10), Transparency = 1 }
				)
			end
		end
	end
	local count = if Quality.Get().low then 6 else 14
	for i = 1, count do
		local angle = i * 2 * math.pi / count
		local direction = Vector3.new(math.cos(angle), 0.33 + (i % 3) * 0.4, math.sin(angle)).Unit
		local start = CFrame.lookAt(base.Position, base.Position + direction)
		local spark =
			part(group, start, Vector3.new(0.18, 0.18, 1.3 + i % 4), if i % 2 == 0 then primary else secondary, 0.05)
		fade(
			spark,
			0.28 + 0.065 * (i % 5),
			{ CFrame = start * CFrame.new(0, 0, -radius * (0.83 + 0.15 * (i % 4))), Size = Vector3.new(0.05, 0.05, 0.28), Transparency = 1 }
		)
	end
end

-- The replicated cylinder runs from the car (+X) to the saucer (-X).
local function tractor(column: Instance)
	if not column:IsA("BasePart") or not near(column.Position) then
		return
	end
	local rings: { Part } = {}
	local count = if Quality.Get().low then 3 else 6
	for i = 1, count do
		local layer = part(column, column.CFrame, Vector3.new(12, 0.04, 12), CYAN, 1)
		local top = canvas(layer)
		ring(top, 568, if i % 2 == 0 then CYAN else VIOLET, 13)
		local bottom = top:Clone()
		bottom.Face = Enum.NormalId.Bottom
		bottom.Parent = layer
		rings[i] = layer
	end
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		if not column:IsDescendantOf(workspace) then
			connection:Disconnect()
			for _, layer in rings do
				layer:Destroy()
			end
			return
		end
		local phase = workspace:GetServerTimeNow() * 0.58
		for i, layer in rings do
			local t = (phase + i / count) % 1
			local width = 20 - 13 * t
			layer.CFrame = column.CFrame * CFrame.new((0.5 - t) * column.Size.X, 0, 0) * ROTATE_UP
			layer.Size = Vector3.new(width, 0.04, width)
		end
	end)
end

-- Every explosion in the game is a Roblox Explosion in workspace, whoever made it. Ours is
-- drawn instead of the stock one, and the plain glowing ball that comes with it is hidden.
local function onWorkspaceChild(child: Instance)
	if child:IsA("Explosion") then
		child.Visible = false
		local point, radius = child.Position, child.BlastRadius
		local size = child:GetAttribute("BlastSize") -- a vehicle: as big as it is (Shared/BlastMath)
		task.wait() -- the strike event for the same blast may arrive just after it
		if near(point) and not alreadyStruck(point) then
			blast(point, if typeof(size) == "number" then math.clamp(size, 8, 60) else math.clamp(radius * 2, 18, 34))
		end
	elseif child.Name == "Fireball" and child:IsA("BasePart") then
		child.LocalTransparencyModifier = 1 -- its light stays
	end
end

-- Launch flash and a rolling smoke tail on the tank's missile.
local function missile(body: Instance)
	if not body:IsA("BasePart") or not near(body.Position) then
		return
	end
	Flipbook.Burst("Fireball", body.Position, { size = 11, time = 0.7, spin = math.random(0, 359), front = 2 })
	local tail = Instance.new("Attachment")
	tail.Position = Vector3.new(0, 0, 2.2)
	tail.Parent = body
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate = if Quality.Get().low then 25 else 70
	smoke.Lifetime = NumberRange.new(0.5, 0.9)
	smoke.Speed = NumberRange.new(0, 2)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-50, 50)
	smoke.LightInfluence = 0.4
	smoke.LightEmission = 0.25
	smoke.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(0.15, 2), NumberSequenceKeypoint.new(1, 5) })
	smoke.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.4, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 226, 150)),
		ColorSequenceKeypoint.new(0.12, Color3.fromRGB(255, 122, 30)),
		ColorSequenceKeypoint.new(0.32, Color3.fromRGB(110, 98, 92)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 70, 76)),
	})
	smoke.Parent = tail
end

function FX.Start(remote: RemoteEvent)
	if started then
		return
	end
	started = true
	Flipbook.Preload({ "Fireball", "Plasma" })
	workspace.ChildAdded:Connect(onWorkspaceChild)
	local function watch(tag: string, receive: (Instance) -> ())
		Tags:GetInstanceAddedSignal(tag):Connect(receive)
		for _, obj in Tags:GetTagged(tag) do
			task.spawn(receive, obj)
		end
	end
	watch(Names.Tags.MissileTarget, function(obj)
		marker(obj, false)
	end)
	watch("AbdurLaserTarget", function(obj)
		marker(obj, true)
	end)
	watch("AbdurTractorBeam", tractor)
	watch("AbdurTankMissile", missile)
	remote.OnClientEvent:Connect(function(kind, data)
		if kind == "MissileImpact" and typeof(data) == "Vector3" then
			impact(data, nil)
		elseif
			kind == "LaserStrike"
			and typeof(data) == "table"
			and typeof(data.target) == "Vector3"
			and typeof(data.origin) == "Vector3"
		then
			impact(data.target, data.origin)
		end
	end)
end

return FX
