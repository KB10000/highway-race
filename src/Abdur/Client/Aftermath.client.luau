-- The death scene (Abdur 2026-12-22, "like GTA 5"): BOOM on the frame you die, the camera
-- is thrown back in one quick zoom-out, colour drains, then a black bar opens across the
-- screen with WASTED in red and, a beat later, how you died. Local only; Server/Lethal names the cause and
-- shows the blast to everyone else. Respawn waits for it (Players.RespawnTime = 5).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local Contract = require(RS.Shared.Contract)
local Names = require(RS.Abdur.Names)
local Quality = require(RS.Abdur.Quality)
local UiKit = require(script.Parent:WaitForChild("UiKit"))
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
local TweenService = game:GetService("TweenService")
local flash = rect("Flash", 0, 0, 1, 1, Color3.fromRGB(255, 240, 205), 8)
local wash = rect("Cut", 0, 0, 1, 1, black, 9)
-- The verdict: a black bar across the middle, WASTED in red, the reason under it.
local bar = element(
	"Frame",
	gui,
	{
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 4,
	}
)
element(
	"UIGradient",
	bar,
	{
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.09, 0),
			NumberSequenceKeypoint.new(0.91, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}
)
-- Roblox stops text at 100 px, so the lettering is a fixed size and scaled up.
local big = element(
	"Frame",
	bar,
	{
		Name = "Big",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromOffset(700, 110),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}
)
local bigScale = element("UIScale", big, { Scale = 1 })
local title = element(
	"TextLabel",
	big,
	{
		Name = "Title",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Font.new("rbxasset://fonts/families/DenkOne.json"),
		Text = "WASTED",
		TextSize = 100,
		TextColor3 = Color3.fromRGB(214, 32, 38),
		ZIndex = 5,
	}
)
local titleEdge =
	element("UIStroke", title, { Color = Color3.new(0, 0, 0), Thickness = 3, LineJoinMode = Enum.LineJoinMode.Round })
local cause = element(
	"TextLabel",
	bar,
	{
		Name = "Why",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.76),
		Size = UDim2.new(0.9, 0, 0, 30),
		BackgroundTransparency = 1,
		FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
		Text = "",
		TextSize = 22,
		TextColor3 = white,
		ZIndex = 5,
	}
)
local unit = 1
local function fitStage()
	unit = math.clamp(math.min(gui.AbsoluteSize.X / 1100, gui.AbsoluteSize.Y / 620), 0.5, 1.4)
	cause.TextSize = math.max(15, math.round(24 * unit))
	cause.Size = UDim2.new(0.9, 0, 0, 30 * unit)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitStage)
fitStage()
-- Busted (Abdur 2026-12-22: "even when captured by police"): the same throw-back with no blast,
-- the bar says BUSTED and pulses in siren colours. Server/Police holds the car for BustScene.
local PoliceConfig = (require(RS.Abdur.Config) :: any).Police
local CollectionService = game:GetService("CollectionService")
local WASTED_RED, SIREN_BLUE, SIREN_RED = title.TextColor3, Color3.fromRGB(64, 132, 255), Color3.fromRGB(255, 58, 64)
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
local lastGround -- where there was last a floor under you: a fall is filmed from there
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
local function start(character, bust)
	local cam = workspace.CurrentCamera
	if active and active.bust and not bust then
		finish()
	end -- killed while being arrested
	if active or not cam or player.Character ~= character or player:GetAttribute("InMenu") then
		return
	end
	local now = os.clock()
	local driving = rootFrame and lastCar and (now - lastCar) < 0.65
	local cf = if driving then rootFrame else lastOnFoot or character:GetPivot()
	local focus = cf.Position + Vector3.new(0, 1.45, 0)
	local dropped = lastGround and focus.Y < lastGround.Y - 30
	if dropped then
		focus = lastGround + Vector3.new(0, 1.45, 0)
	end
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
		below = dropped or cf.Y < workspace.FallenPartsDestroyHeight + 30,
		reduced = reduced,
		fov = lastFov or cam.FieldOfView,
		view = startView,
		speed = speed,
		duration = math.clamp(Players.RespawnTime, 1, 6),
		bust = bust,
	}
	a.cut = a.duration
	if bust then
		a.cut, a.duration = PoliceConfig.BustScene, PoliceConfig.BustScene + 2
	end -- black until the respawn's own fade takes over
	title.Text = if bust then "BUSTED" else "WASTED"
	title.TextColor3 = if bust then SIREN_BLUE else WASTED_RED
	active = a
	task.delay(a.duration + 0.3, function()
		if active == a then
			finish()
		end
	end)
	player:SetAttribute("DeathCameraActive", true)
	if driving and shell and not bust then
		shell:PivotTo(cf)
		shell.Parent = scene
		a.wreck, a.rest = shell, cf
		shell = nil
	end
	-- Every death goes up, in a car or on foot. Not a fall into nothing: no ground to burn.
	if not a.below and not bust then
		a.light = fire(scene, focus + (if driving then cf.LookVector * 3 else Vector3.zero), reduced)
	end
	if not bust then
		sound(BOOM, 1.1, 0.92)
	end
	if driving and not bust then
		sound(CRUNCH, 0.8, 0.85)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { scene, character }
	if bust then
		-- The car is still there, with cruisers parked all round it.
		if sourceCar then
			table.insert(skip, sourceCar)
		end
		for _, cruiser in CollectionService:GetTagged(Names.Tags.PoliceCar) do
			table.insert(skip, cruiser.Parent)
		end
	end
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	a.params = params
	clearShell()
	cause.Text, cause.TextTransparency = "", 1
	a.said, a.named = false, false
	bar.Visible = false
	flash.BackgroundTransparency = if reduced or bust then 1 else 0.15
	wash.BackgroundTransparency = 1
	gui.Enabled = true
end
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
-- Seconds after the bang: hold on it, throw the camera back, the bar and WASTED, the reason.
local HOLD, THROW, TITLE_AT, CAUSE_AT = 0.1, 0.62, 1.05, 1.8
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
	local shake = if a.reduced then 0 else (if a.bust then 0.35 else 1.5) * math.exp(-t * 4.2)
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
	a.grade.Saturation = -(if a.bust then 0.5 else 0.85) * reveal
	a.grade.Contrast = 0.12 * reveal
	a.grade.Brightness = 0.07 * reveal
	a.grade.TintColor = Color3.new(1, 1, 1)
		:Lerp(if a.bust then Color3.fromRGB(206, 220, 255) else Color3.fromRGB(255, 214, 196), reveal)
	if a.bust and not a.reduced then
		title.TextColor3 = SIREN_BLUE:Lerp(SIREN_RED, smooth(0.5 + 1.4 * math.sin(t * 7.5)))
	end
	if a.light then
		a.light.Brightness = if a.reduced then 1.4 else 2.2 + 22 * math.exp(-t * 4) + 0.3 * math.sin(17 * t)
	end
	if not a.reduced and not a.bust then
		flash.BackgroundTransparency = 0.15 + 0.85 * math.min(1, t / 0.28)
	end
	vignette.BackgroundTransparency = 1 - 0.6 * reveal
	wash.BackgroundTransparency = 1 - smooth((t - a.cut + 0.45) / 0.4)
	if t >= TITLE_AT and not a.said then
		a.said = true
		bar.Visible = true
		bar.Size = UDim2.new(1, 0, 0, 0)
		TweenService:Create(
			bar,
			TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Size = UDim2.new(1, 0, 0, 230 * unit) }
		):Play()
		bigScale.Scale = (if a.reduced then 1.5 else 2.1) * unit
		title.TextTransparency, titleEdge.Transparency = 1, 1
		local settle = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		TweenService:Create(bigScale, settle, { Scale = 1.45 * unit }):Play()
		TweenService:Create(title, settle, { TextTransparency = 0 }):Play()
		TweenService:Create(titleEdge, settle, { Transparency = 0 }):Play()
		sound(THUD, 1, 0.42)
	end
	if t >= CAUSE_AT and not a.named then
		a.named = true
		local why = if a.bust then "CAUGHT BY THE COPS" .. a.bust else deathText(a.driving, a.below)
		cause.Text = if a.bust
			then why
			elseif a.driving and a.speed > 2 then why .. "  ·  " .. a.speed .. " MPH"
			else why
		TweenService:Create(cause, TweenInfo.new(0.35), { TextTransparency = 0 }):Play()
	end
end
local function watch(character)
	finish()
	clearShell()
	lastOnFoot, lastCamera, lastGround = nil, nil, nil
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and player.Character == character then
		humanoid.Died:Once(function()
			start(character)
		end)
	end
end
player.CharacterAdded:Connect(watch)
RS.Abdur:WaitForChild("Remotes"):WaitForChild(Names.Remotes.ChaseResult).OnClientEvent:Connect(function(result)
	if typeof(result) ~= "table" or result.result ~= "Busted" or not player.Character then
		return
	end
	local taken = tonumber(result.taken) or 0
	start(player.Character, if taken > 0 then "  ·  THEY TOOK $" .. UiKit.FormatNumber(taken) else "")
end)
player:GetAttributeChangedSignal("SpawnFade"):Connect(function()
	if active and active.bust then
		finish()
	end
end)
if player.Character then
	task.spawn(watch, player.Character)
end
local nextSample = 0
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
local function dropping(at)
	return lastGround and at.Y < lastGround.Y - 30
end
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
	local at = if body and rootFrame then rootFrame.Position else lastOnFoot.Position
	groundParams.FilterDescendantsInstances = if car then { character, car } else { character }
	if workspace:Raycast(at, Vector3.new(0, -14, 0), groundParams) then
		lastGround = at
	end
	if not dropping(at) then
		lastCamera = cam.CFrame
	end
	lastFov = cam.FieldOfView
end)
