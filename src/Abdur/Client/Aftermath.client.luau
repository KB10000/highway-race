-- The death scene (Abdur 2026-12-22, "like GTA 5"): BOOM on the frame you die, the camera
-- is thrown back in one quick zoom-out, colour drains, then caution tape slaps across the
-- screen and a road sign says how you died. Local only; Server/Lethal names the cause and
-- shows the blast to everyone else. Respawn waits for it (Players.RespawnTime = 5).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local Contract = require(RS.Shared.Contract)
local Names = require(RS.Abdur.Names)
local Quality = require(RS.Abdur.Quality)
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local red = Color3.fromRGB(255, 75, 63)
local black = Color3.fromRGB(5, 7, 13)
local white = Color3.fromRGB(248, 246, 236)
local function element(class, parent, props)
	local v = Instance.new(class)
	for k, value in props do
		v[k] = value
	end
	v.Parent = parent
	return v
end
local gui = element(
	"ScreenGui",
	pg,
	{
		Name = "AbdurAftermath",
		DisplayOrder = 92,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}
)
local function rect(name, x, y, w, h, color, z)
	return element(
		"Frame",
		gui,
		{
			Name = name,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w, h),
			ZIndex = z,
		}
	)
end
local vignette = rect("Vignette", 0, 0, 1, 1, black, 1)
element(
	"UIGradient",
	vignette,
	{
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.3, 0.95),
			NumberSequenceKeypoint.new(0.6, 0.95),
			NumberSequenceKeypoint.new(1, 0.1),
		}),
	}
)
local SignKit = require(script.Parent:WaitForChild("SignKit"))
local TweenService = game:GetService("TweenService")
local flash = rect("Flash", 0, 0, 1, 1, Color3.fromRGB(255, 240, 205), 8)
local wash = rect("Cut", 0, 0, 1, 1, black, 9)
-- The verdict: two tapes crossed behind the lettering, a warning sign under it.
local stage = element(
	"Frame",
	gui,
	{
		Name = "Verdict",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1000, 420),
		BackgroundTransparency = 1,
		ZIndex = 4,
	}
)
local fit = element("UIScale", stage, { Scale = 1 })
local tapeA = SignKit.Tape(
	{ Name = "TapeA", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Rotation = -5, ZIndex = 1, Parent = stage },
	3400,
	46
)
local tapeB = SignKit.Tape(
	{ Name = "TapeB", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Rotation = 4, ZIndex = 1, Parent = stage },
	3400,
	46
)
-- Roblox stops text at 100 px (scaled text even after a UIScale), so: fixed size, scaled up.
local big = element(
	"Frame",
	stage,
	{
		Name = "Big",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.35),
		Size = UDim2.fromOffset(620, 110),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}
)
element("UIScale", big, { Scale = 1.65 })
local title = SignKit.Label(
	{
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		TextScaled = false,
		TextSize = 100,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = SignKit.Red,
		Rotation = -3,
		Parent = big,
	},
	8
)
local sign = SignKit.Sign(
	{
		Name = "Cause",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.74),
		Size = UDim2.fromOffset(560, 96),
		BackgroundColor3 = SignKit.Yellow,
		Rotation = 1.5,
		ZIndex = 4,
		Parent = stage,
	},
	16
)
sign.Line.UIStroke.Color = SignKit.Ink
local small = SignKit.Label({
	Name = "By",
	Position = UDim2.new(0, 20, 0, 14),
	Size = UDim2.new(1, -40, 0, 20),
	Text = "DEATH BY",
	TextColor3 = SignKit.Ink,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 5,
	Parent = sign,
})
local cause = SignKit.Label({
	Name = "Why",
	Position = UDim2.new(0, 20, 0, 38),
	Size = UDim2.new(1, -40, 0, 42),
	Text = "",
	TextColor3 = SignKit.Ink,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 5,
	Parent = sign,
})
local detail = SignKit.Label(
	{
		Name = "Detail",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.89, 0),
		Size = UDim2.fromOffset(560, 24),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
		Parent = stage,
	},
	3
)
local function fitStage()
	local s = gui.AbsoluteSize
	fit.Scale = math.clamp(math.min(s.X / 1040, s.Y / 520), 0.3, 1.35)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitStage)
fitStage()
local BOOM = "rbxassetid://165969964"
local CRUNCH = "rbxassetid://127531372579097" -- CarConfig's CrashHeavy
local THUD = "rbxasset://sounds/collide.wav"
local function sound(id, volume, pitch)
	local s = element(
		"Sound",
		game:GetService("SoundService"),
		{ Name = "DeathSound", SoundId = id, Volume = volume, PlaybackSpeed = pitch }
	)
	local audio = game:GetService("SoundService"):FindFirstChild("HighwayAudio")
	local effects = audio and audio:FindFirstChild("Effects")
	if effects and effects:IsA("SoundGroup") then
		s.SoundGroup = effects
	end
	s:Play()
	game:GetService("Debris"):AddItem(s, 6)
end
local reasons = {
	["MISSILE"] = "TANK MISSILE",
	["POLICE"] = "POLICE GUNFIRE",
	["SPIKES"] = "SPIKE STRIP",
	["UFO LASER"] = "UFO LASER",
	["UFO"] = "UFO ABDUCTION",
	["CRASH"] = "A BAD CRASH",
	["FALL"] = "A LONG DROP",
}
local function deathText(driving, below)
	local stamp = player:GetAttribute(Names.Attributes.DeathByAt)
	local reason = player:GetAttribute(Names.Attributes.DeathBy)
	if
		typeof(stamp) == "number"
		and math.abs(workspace:GetServerTimeNow() - stamp) < 4
		and typeof(reason) == "string"
	then
		return reasons[reason] or reason
	end
	if below then
		return "A LONG DROP"
	end
	return if driving then "ENGINE FIRE" else "BAD LUCK"
end
-- Cache only inert render geometry for the occupied seat. The server can destroy
-- the actual vehicle before even the first replicated Died callback reaches us.
local shell, sourceCar, rootFrame, lastCar, lastOnFoot, lastCamera, lastFov
local speed = 0
local function clearShell()
	if shell then
		shell:Destroy()
	end
	shell, sourceCar, rootFrame, lastCar = nil, nil, nil, nil
end
local function remember(car, body)
	clearShell()
	sourceCar = car
	shell = Instance.new("Model")
	shell.Name = "ScorchedBody"
	local from = body.CFrame
	local count = 0
	for _, part in car:GetDescendants() do
		if count >= 145 then
			break
		end
		if
			not part:IsA("BasePart")
			or part.Transparency >= 0.96
			or part:IsA("Seat")
			or part:IsA("VehicleSeat")
			or not part.Archivable
			or (part.Position - from.Position).Magnitude > 28
		then
			continue
		end
		if not (part:IsA("MeshPart") or part:IsA("Part") or part:IsA("WedgePart") or part:IsA("UnionOperation")) then
			continue
		end
		local p = part:Clone()
		if not p then
			continue
		end
		for _, v in p:GetChildren() do
			if not v:IsA("DataModelMesh") then
				v:Destroy()
			end
		end
		for _, tag in p:GetTags() do
			p:RemoveTag(tag)
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.LocalTransparencyModifier = 0
		p.Color = part.Color:Lerp(Color3.fromRGB(32, 29, 32), 0.7)
		if p.Material == Enum.Material.Neon then
			p.Material = Enum.Material.Metal
		end
		p.CFrame = from:ToObjectSpace(part.CFrame)
		p.Parent = shell
		count += 1
	end
	shell.WorldPivot = CFrame.identity
end
local function fire(scene, at, reduced)
	local source = element(
		"Part",
		scene,
		{
			Name = "Burn",
			Size = Vector3.one,
			Transparency = 1,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CFrame = CFrame.new(at),
		}
	)
	local low = Quality.Get().low
	local function burst(name, texture, colorA, colorB, speedA, speedB, radius, life, glow, accel, amount, rate)
		local plume = element("ParticleEmitter", source, {
			Name = name,
			Texture = "rbxasset://textures/particles/" .. texture .. ".dds",
			LightEmission = glow,
			LightInfluence = 0.1,
			Color = ColorSequence.new(colorA, colorB),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, radius * 0.36),
				NumberSequenceKeypoint.new(0.44, radius),
				NumberSequenceKeypoint.new(1, radius * 1.15),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.14),
				NumberSequenceKeypoint.new(0.64, 0.43),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-95, 95),
			Lifetime = NumberRange.new(life * 0.62, life),
			SpreadAngle = Vector2.new(71, 71),
			Drag = 2.6,
			Speed = NumberRange.new(speedA, speedB),
			Acceleration = Vector3.new(0, accel, 0),
			Rate = if low then rate * 0.4 else rate,
			Enabled = rate > 0,
		})
		plume:Emit(if low then math.ceil(amount * 0.5) else amount)
	end
	local hot = Color3.fromRGB(255, 219, 98)
	local amber = Color3.fromRGB(255, 86, 18)
	burst("Soot", "smoke_main", Color3.fromRGB(66, 61, 61), Color3.fromRGB(29, 31, 38), 3, 9, 7.8, 2.55, 0.01, 17, 8, 6)
	burst("Fire", "fire_main", hot, amber, 5, 13, 5.4, 0.93, 0.86, 7, 17, 14)
	burst("Embers", "sparkles_main", hot, amber, 19, 55, 0.84, 1.55, 0.98, -34, 46, 8)
	if not reduced then
		burst("Burst", "fire_main", white, amber, 30, 62, 17, 0.7, 0.95, 6, 46, 0)
		burst(
			"Column",
			"smoke_main",
			Color3.fromRGB(90, 70, 60),
			Color3.fromRGB(24, 22, 28),
			12,
			30,
			15,
			2.8,
			0.05,
			14,
			16,
			0
		)
	end
	-- A shock ring along the ground and a few burning scraps thrown out.
	local ring = element(
		"Part",
		scene,
		{
			Name = "Ring",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 6, 6),
			Material = Enum.Material.Neon,
			Color = hot,
			Transparency = 0.35,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			CFrame = CFrame.new(at - Vector3.yAxis * 1.2) * CFrame.Angles(0, 0, math.rad(90)),
		}
	)
	TweenService:Create(
		ring,
		TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.3, 74, 74), Transparency = 1 }
	):Play()
	for i = 1, if low then 5 else 10 do
		local bit = element(
			"Part",
			scene,
			{
				Name = "Scrap",
				Size = Vector3.new(math.random() + 0.4, 0.2, math.random() * 1.4 + 0.5),
				Color = Color3.fromRGB(38, 34, 38),
				Material = Enum.Material.Metal,
				CanTouch = false,
				CanQuery = false,
				CastShadow = false,
				CFrame = CFrame.new(at + Vector3.new(math.random(-2, 2), 1.5, math.random(-2, 2)))
					* CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			}
		)
		if i % 2 == 0 then
			element("Fire", bit, { Size = 3, Heat = 6 })
		end
		local angle = math.random() * math.pi * 2
		bit.AssemblyLinearVelocity = Vector3.new(
			math.cos(angle) * math.random(22, 55),
			math.random(45, 85),
			math.sin(angle) * math.random(22, 55)
		)
		bit.AssemblyAngularVelocity = Vector3.new(math.random(-18, 18), math.random(-18, 18), math.random(-18, 18))
	end
	return element("PointLight", source, { Color = amber, Range = 48, Brightness = 0, Shadows = false })
end
local active = nil
local function finish()
	local a = active
	if not a then
		return
	end
	active = nil
	gui.Enabled = false
	a.grade:Destroy()
	a.scene:Destroy()
	local cam = workspace.CurrentCamera
	if cam and cam == a.camera and cam.CameraType == Enum.CameraType.Scriptable then
		cam.FieldOfView = a.fov
		cam.CameraType = Enum.CameraType.Custom
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h then
			cam.CameraSubject = h
		end
	end
	player:SetAttribute("DeathCameraActive", nil)
end
local function start(character)
	local cam = workspace.CurrentCamera
	if active or not cam or player.Character ~= character or player:GetAttribute("InMenu") then
		return
	end
	local now = os.clock()
	local driving = rootFrame and lastCar and (now - lastCar) < 0.65
	local cf = if driving then rootFrame else lastOnFoot or character:GetPivot()
	local focus = cf.Position + Vector3.new(0, 1.45, 0)
	local startView = lastCamera or cam.CFrame
	local from = startView.Position - focus
	local flat = Vector3.new(from.X, 0, from.Z)
	if flat.Magnitude < 4 then
		local v = -startView.LookVector
		flat = Vector3.new(v.X, 0, v.Z)
	end
	local back = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local reduced = player:GetAttribute(Names.Attributes.ScreenLights) == false or GuiService.ReducedMotionEnabled
	local scene = element("Folder", workspace, { Name = "LocalAftermath" })
	local grade = element("ColorCorrectionEffect", Lighting, { Name = "AbdurAftermathGrade" })
	local a = {
		character = character,
		start = now,
		camera = cam,
		scene = scene,
		grade = grade,
		back = back,
		focus = focus,
		driving = driving,
		below = cf.Y < workspace.FallenPartsDestroyHeight + 30,
		reduced = reduced,
		fov = lastFov or cam.FieldOfView,
		view = startView,
		speed = speed,
		duration = math.clamp(Players.RespawnTime, 1, 6),
	}
	active = a
	task.delay(a.duration + 0.3, function()
		if active == a then
			finish()
		end
	end)
	player:SetAttribute("DeathCameraActive", true)
	if driving and shell then
		shell:PivotTo(cf)
		shell.Parent = scene
		a.wreck, a.rest = shell, cf
		shell = nil
	end
	-- Every death goes up, in a car or on foot. Not a fall into nothing: no ground to burn.
	if not a.below then
		a.light = fire(scene, focus + (if driving then cf.LookVector * 3 else Vector3.zero), reduced)
	end
	sound(BOOM, 1.1, 0.92)
	if driving then
		sound(CRUNCH, 0.8, 0.85)
	end
	clearShell()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { scene, character }
	params.RespectCanCollide = true
	a.params = params
	title.Text = if driving then "WRECKED" else "FLATLINED"
	cause.Text, detail.Text = "", ""
	a.said, a.named = false, false
	stage.Visible = false
	sign.Visible, detail.Visible = false, false
	flash.BackgroundTransparency = if reduced then 1 else 0.15
	wash.BackgroundTransparency = 1
	gui.Enabled = true
end
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
-- Seconds after the bang: hold on it, throw the camera back, tape and title, the reason.
local HOLD, THROW, TITLE_AT, CAUSE_AT = 0.1, 0.62, 1.05, 1.75
local function draw(a)
	local t = os.clock() - a.start
	if
		t >= a.duration
		or player.Character ~= a.character
		or player:GetAttribute("InMenu")
		or workspace.CurrentCamera ~= a.camera
	then
		finish()
		return
	end
	local cam = a.camera
	-- Quick zoom-out: most of the way in THROW seconds, then a slow drift up and round.
	local q = math.clamp((t - HOLD) / THROW, 0, 1)
	local out = 1 - (1 - q) ^ 4
	local drift = math.max(0, t - HOLD)
	local spin = if a.reduced then 0 else 0.3 * out + 0.07 * drift
	local far = 13 + out * 31 + drift * 2.6
	local up = 4 + out * 15 + drift * 2.4
	local offset = CFrame.Angles(0, spin, 0):VectorToWorldSpace(a.back) * far + Vector3.yAxis * up
	local hit = workspace:Raycast(a.focus, offset, a.params)
	if hit then
		-- A bridge or tunnel has a low roof. Keep the camera under it.
		local distance = math.max(2, hit.Distance - 1.5)
		offset = offset.Unit * distance
		if hit.Normal.Y < -0.5 and distance < 26 then
			local low = a.back * 24 + Vector3.yAxis * math.max(1, offset.Y - 0.75)
			local wall = workspace:Raycast(a.focus, low, a.params)
			offset = if wall then low.Unit * math.max(2, wall.Distance - 1) else low
		end
	end
	-- Eased toward, so a lamp post crossing the line of sight doesn't make it jump.
	a.reach = if a.reach then a.reach:Lerp(offset, if q < 1 then 1 else 0.12) else offset
	local goal = CFrame.lookAt(a.focus + a.reach, a.focus + Vector3.yAxis * 1.5)
	cam.CameraType = Enum.CameraType.Scriptable
	local shake = if a.reduced then 0 else 1.5 * math.exp(-t * 4.2)
	cam.CFrame = a.view:Lerp(goal, smooth(t / (HOLD + 0.12)))
		* CFrame.new(math.noise(t * 26, 1) * shake, math.noise(t * 26, 7) * shake, 0)
		* CFrame.Angles(0, 0, math.rad(math.noise(t * 20, 3) * shake * 3))
	cam.Focus = CFrame.new(a.focus)
	-- The lens snaps wide with the throw, then settles.
	cam.FieldOfView = a.fov
		+ (if a.reduced then 0 else 20 * math.exp(-((t - HOLD - 0.16) / 0.2) ^ 2))
		+ (58 - a.fov) * smooth((t - 0.5) / 1.2)
	-- The wreck jumps once and drops back.
	if a.wreck and t < 0.95 then
		local h = math.max(0, t * (0.9 - t)) * 27
		a.wreck:PivotTo(a.rest * CFrame.new(0, h, 0) * CFrame.Angles(math.rad(-h * 3), 0, math.rad(h * 5)))
	elseif a.wreck and not a.landed then
		a.landed = true
		a.wreck:PivotTo(a.rest)
		sound(THUD, 0.6, 0.6)
	end
	local reveal = smooth((t - 0.45) / 0.6)
	a.grade.Saturation = -0.85 * reveal
	a.grade.Contrast = 0.12 * reveal
	a.grade.Brightness = 0.07 * reveal
	a.grade.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 214, 196), reveal)
	if a.light then
		a.light.Brightness = if a.reduced then 1.4 else 2.2 + 22 * math.exp(-t * 4) + 0.3 * math.sin(17 * t)
	end
	if not a.reduced then
		flash.BackgroundTransparency = 0.15 + 0.85 * math.min(1, t / 0.28)
	end
	vignette.BackgroundTransparency = 1 - 0.6 * reveal
	wash.BackgroundTransparency = 1 - smooth((t - a.duration + 0.45) / 0.4)
	if t >= TITLE_AT and not a.said then
		a.said = true
		stage.Visible = true
		local slide = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		tapeA.Position, tapeB.Position = UDim2.new(0.5, -2600, 0.36, 0), UDim2.new(0.5, 2600, 0.36, 0)
		TweenService:Create(tapeA, slide, { Position = UDim2.fromScale(0.5, 0.36) }):Play()
		TweenService:Create(tapeB, slide, { Position = UDim2.fromScale(0.5, 0.36) }):Play()
		SignKit.Slam(title, if a.reduced then 1.05 else 2.4, 0.28)
		sound(THUD, 1, 0.5)
	end
	if t >= CAUSE_AT and not a.named then
		a.named = true
		cause.Text = deathText(a.driving, a.below)
		detail.Text = if a.driving and a.speed > 2 then "AT " .. a.speed .. " MPH" else ""
		sign.Visible, detail.Visible = true, true
		SignKit.Slam(sign, if a.reduced then 1.05 else 1.7, 0.24)
		sound(THUD, 0.7, 0.85)
	end
end
local function watch(character)
	finish()
	clearShell()
	lastOnFoot, lastCamera = nil, nil
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and player.Character == character then
		humanoid.Died:Once(function()
			start(character)
		end)
	end
end
player.CharacterAdded:Connect(watch)
if player.Character then
	task.spawn(watch, player.Character)
end
local nextSample = 0
RunService:BindToRenderStep("AbdurAftermath", Enum.RenderPriority.Last.Value - 1, function()
	if active then
		local ok, err = pcall(draw, active)
		if not ok then
			finish()
			warn("[Aftermath] " .. tostring(err))
		end
		return
	end
	local now = os.clock()
	if now < nextSample then
		return
	end
	nextSample = now + 0.065
	local character = player.Character
	local h = character and character:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	if not h or h.Health <= 0 or not cam or player:GetAttribute("InMenu") then
		if lastCar and now - lastCar > 0.8 then
			clearShell()
		end
		return
	end
	lastOnFoot = character:GetPivot()
	local seat = h.SeatPart
	local car = seat and seat.Parent
	local body = car and car:IsA("Model") and car.PrimaryPart
	if body and car:GetAttribute("VehicleId") then
		if sourceCar ~= car then
			remember(car, body)
		end
		lastCar = now
		speed = math.round(math.abs(Contract.Units.StudsPerSecondToMph(car:GetAttribute("Speed") or 0)))
		rootFrame = body.CFrame
	elseif lastCar and now - lastCar > 0.65 then
		clearShell()
	end
	lastCamera = cam.CFrame
	lastFov = cam.FieldOfView
end)
