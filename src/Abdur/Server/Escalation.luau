--!strict
-- The higher your stars, the crazier it gets (play-test 2026-11-16):
--   4 stars  "SWAT DEPLOYED" (big banner for you; SWAT vans join, Config AgencyByStar)
--   6 stars  city-wide alert: everyone's screen shows "CITY-WIDE ALERT" and hears the
--            sirens; tanks start shelling (TankFromStars)
--   7 stars  the army; and if you keep running for AlienDelay seconds: an ALIEN INVASION.
--            Every player gets "ALIENS ARE INVADING", the sky turns purple, the police
--            radio glitches, and a UFO arrives over you: it blinks (teleports) around you
--            and grabs your car with a tractor beam (lifts and slows it).
-- Events go to clients over Abdur_Event (Client/Events shows them). The UFO model is
-- Assets/Abdur/Vehicles/UFO (Blender); a glowing fallback saucer is built if missing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local SafeZones = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("SafeZones"))
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local Lethal = require(script.Parent.Lethal)
local Police = require(script.Parent.Police)

local AlienConfig = Config.Aliens
local eventRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Event) :: RemoteEvent

type Invasion = {
	player: Player,
	ufo: Model,
	startedAt: number,
	nextBlink: number,
	nextBeam: number,
	beamUntil: number,
	beam: BasePart?,
	rest: CFrame, -- turns the model upright (see uprightRotation)
	yaw: number,
	abducting: boolean,
	nextLaser: number, -- 0 until the player first escapes a beam
}

local Escalation = {}

local sevenSince: { [Player]: number } = {}
local invasions: { [Player]: Invasion } = {}
local random = Random.new()

local function folder(): Folder
	local abdur = workspace:FindFirstChild("Abdur") or Instance.new("Folder")
	abdur.Name = "Abdur"
	abdur.Parent = workspace
	local f = abdur:FindFirstChild("Aliens")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Aliens"
		f.Parent = abdur
	end
	return f :: Folder
end

local function neon(name: string, shape: Enum.PartType, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = parent
	return part
end

-- The UFO: the Blender model if imported, otherwise a glowing saucer.
local function buildUfo(): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local node: Instance? = assets
	for _, name in { "Abdur", "Vehicles", "UFO" } do
		node = node and node:FindFirstChild(name)
	end
	local model: Model
	if node and node:IsA("Model") then
		model = node:Clone()
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
		end
	else
		model = Instance.new("Model")
		local hull = Instance.new("Part")
		hull.Name = "Hull"
		hull.Shape = Enum.PartType.Cylinder
		hull.Size = Vector3.new(3, 34, 34)
		hull.Color = Color3.fromRGB(120, 125, 140)
		hull.Material = Enum.Material.Metal
		hull.Anchored = true
		hull.CanCollide = false
		hull.CFrame = CFrame.Angles(0, 0, math.rad(90))
		hull.Parent = model
		local dome = neon("Dome", Enum.PartType.Ball, Vector3.new(14, 14, 14), Color3.fromRGB(80, 255, 140), model)
		dome.Transparency = 0.35
		dome.CFrame = CFrame.new(0, 2, 0)
		local ring = neon("Ring", Enum.PartType.Cylinder, Vector3.new(1, 36, 36), Color3.fromRGB(170, 60, 255), model)
		ring.CFrame = CFrame.new(0, -0.6, 0) * CFrame.Angles(0, 0, math.rad(90))
		model.PrimaryPart = hull
	end
	model.Name = "UFO"
	model:SetAttribute("Owner", Names.Owner)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(150, 80, 255)
	light.Range = 60
	light.Brightness = 3
	light.Parent = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	model.Parent = folder()
	return model
end

-- The imported model can come in on its side or upside down (Blender is Z-up), so its
-- "up" is worked out from the geometry: the Dome sits on top of the hull. Returns the
-- rotation (relative to the pivot) that turns that up to world +Y.
local function uprightRotation(model: Model): CFrame
	local dome = model:FindFirstChild("Dome", true)
	if not dome or not dome:IsA("BasePart") then
		return model:GetPivot().Rotation
	end
	local up = dome.Position - model:GetBoundingBox().Position
	if up.Magnitude < 0.01 then
		return model:GetPivot().Rotation
	end
	local upLocal = model:GetPivot():VectorToObjectSpace(up.Unit)
	return CFrame.fromRotationBetweenVectors(upLocal, Vector3.yAxis)
end

local function hoverSpot(body: BasePart): Vector3
	local ahead = body.Position + body.AssemblyLinearVelocity * 1.2
	return ahead + Vector3.new(random:NextNumber(-30, 30), AlienConfig.HoverHeight, random:NextNumber(-30, 30))
end

-- Upright, turned `yaw` about the vertical.
local function place(invasion: Invasion, position: Vector3)
	invasion.ufo:PivotTo(CFrame.new(position) * CFrame.Angles(0, invasion.yaw, 0) * invasion.rest)
end

local function flash(position: Vector3)
	local ball = neon("Blink", Enum.PartType.Ball, Vector3.one * 6, Color3.fromRGB(170, 80, 255), folder())
	ball.Position = position
	TweenService:Create(ball, TweenInfo.new(0.5), { Size = Vector3.one * 40, Transparency = 1 }):Play()
	task.delay(0.6, function()
		ball:Destroy()
	end)
end

local function endInvasion(player: Player)
	local invasion = invasions[player]
	if not invasion then
		return
	end
	invasions[player] = nil
	player:SetAttribute("AbdurUfo", nil)
	if invasion.beam then
		invasion.beam:Destroy()
	end
	local car = Contract.GetPlayerCar(player)
	if car then
		car:SetAttribute("AbdurTractor", nil)
	end
	local ufo = invasion.ufo
	-- Leaves straight up.
	if ufo.Parent then
		local pivot = ufo:GetPivot()
		local value = Instance.new("CFrameValue")
		value.Value = pivot
		value.Changed:Connect(function(cf)
			if ufo.Parent then
				ufo:PivotTo(cf)
			end
		end)
		TweenService:Create(value, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Value = pivot + Vector3.new(0, 600, 0),
		}):Play()
		task.delay(2.1, function()
			value:Destroy()
			ufo:Destroy()
		end)
	end
	-- The sky goes back to normal for everyone once no invasion is left.
	if next(invasions) == nil then
		eventRemote:FireAllClients("InvasionOver")
	end
end

local function startInvasion(player: Player, body: BasePart)
	local ufo = buildUfo()
	local now = os.clock()
	local invasion: Invasion = {
		player = player,
		ufo = ufo,
		startedAt = now,
		nextBlink = now + 2,
		nextBeam = now + AlienConfig.BeamDelay,
		beamUntil = 0,
		rest = uprightRotation(ufo),
		yaw = random:NextNumber(0, math.pi * 2),
		abducting = false,
		nextLaser = 0,
	}
	place(invasion, hoverSpot(body) + Vector3.new(0, 400, 0))
	invasions[player] = invasion
	player:SetAttribute("AbdurUfo", true) -- a threat: the wanted stars stay up (Server/Police)
	eventRemote:FireAllClients("Invasion", player.DisplayName)
end

-- Laser strikes on the road ahead of the player: a cyan ring warns where it lands,
-- then a beam from the saucer and a blast. Swerve out of the ring.
local laserParams = RaycastParams.new()
laserParams.FilterType = Enum.RaycastFilterType.Exclude
laserParams.IgnoreWater = true

local function laserStrike(invasion: Invasion)
	local player = invasion.player
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body or not invasion.ufo.Parent or invasion.abducting then
		return
	end
	local lead = random:NextNumber(AlienConfig.LaserLead[1], AlienConfig.LaserLead[2])
	local flat = body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	-- Edge hugging / off-road (Police.IsHugging): dead on their line, no scatter.
	local scatter = if Police.IsHugging(player) then 0 else 6
	local target = body.Position
		+ flat * lead
		+ Vector3.new(random:NextNumber(-scatter, scatter), 0, random:NextNumber(-scatter, scatter))
	laserParams.FilterDescendantsInstances = { folder(), car }
	local hit = workspace:Raycast(target + Vector3.new(0, 25, 0), Vector3.new(0, -80, 0), laserParams)
	target = if hit then hit.Position else target - Vector3.new(0, 1.5, 0)
	if SafeZones.IsSafe(target) or SafeZones.IsSafe(body.Position) then
		return -- no strikes on safe zones (lobbies, fuel stations)
	end

	local size = AlienConfig.LaserRadius * 2
	local ring = neon(
		"LaserTarget",
		Enum.PartType.Cylinder,
		Vector3.new(0.1, size, size),
		Color3.fromRGB(30, 207, 255),
		folder()
	)
	local normal = if hit and hit.Normal.Y > 0.55 then hit.Normal else Vector3.yAxis
	ring.CastShadow = false
	ring.Transparency = 0.82
	ring.CFrame = CFrame.new(target + normal * 0.13) * CFrame.fromRotationBetweenVectors(Vector3.xAxis, normal)
	ring:SetAttribute("StrikeNormal", normal)
	ring:SetAttribute("TargetUserId", player.UserId)
	ring:SetAttribute("ImpactAt", workspace:GetServerTimeNow() + AlienConfig.LaserTelegraph)
	ring:AddTag("AbdurLaserTarget")

	task.delay(AlienConfig.LaserTelegraph, function()
		ring:Destroy()
		if not invasion.ufo.Parent or invasions[player] ~= invasion then -- reset (died, chase over)
			return
		end
		eventRemote:FireAllClients("LaserStrike", { origin = invasion.ufo:GetPivot().Position, target = target })
		Contract.Explode(target, AlienConfig.LaserRadius, 50000, nil)
		local nowCar = Contract.GetPlayerCar(player)
		local nowBody = nowCar and nowCar.PrimaryPart
		if nowBody and (nowBody.Position - target).Magnitude <= AlienConfig.LaserRadius + 2 then
			Lethal.Hurt(player, AlienConfig.LaserDamage, "UFO LASER", invasion.ufo:GetPivot().Position)
		end
	end)
end

local function laserVolley(invasion: Invasion)
	for k = 1, AlienConfig.LaserVolley do
		task.delay((k - 1) * AlienConfig.LaserGap, laserStrike, invasion)
	end
end

-- Caught: the car is drawn up into the saucer and the driver is gone.
local function abduct(invasion: Invasion, car: Model, body: BasePart)
	invasion.abducting = true
	local player = invasion.player
	body.Anchored = true
	local from = car:GetPivot()
	local into = invasion.ufo:GetPivot().Position - Vector3.new(0, 3, 0)
	local value = Instance.new("CFrameValue")
	value.Value = from
	value.Changed:Connect(function(cf)
		if car.Parent then
			car:PivotTo(cf)
		end
	end)
	local info = TweenInfo.new(AlienConfig.AbductTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(value, info, { Value = CFrame.new(into) * from.Rotation }):Play()
	eventRemote:FireClient(player, "Tractor")
	task.delay(AlienConfig.AbductTime, function()
		value:Destroy()
		flash(into)
		Lethal.MarkDeath(player, "UFO")
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = 0 -- PlayerCars removes the car when the driver dies
		elseif car.Parent then
			car:Destroy() -- no driver to kill: don't leave the car anchored in the sky
		end
		endInvasion(player)
	end)
end

local function updateInvasion(invasion: Invasion, now: number)
	if invasion.abducting then
		return
	end
	local player = invasion.player
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body or not invasion.ufo.Parent then
		endInvasion(player)
		return
	end
	local ufo = invasion.ufo
	-- Glide after the car; every few seconds blink (teleport) to a new spot.
	if now >= invasion.nextBlink then
		invasion.nextBlink = now + random:NextNumber(AlienConfig.BlinkEvery[1], AlienConfig.BlinkEvery[2])
		flash(ufo:GetPivot().Position)
		place(invasion, hoverSpot(body))
		flash(ufo:GetPivot().Position)
	else
		local target = body.Position + Vector3.new(0, AlienConfig.HoverHeight, 0)
		-- Locks on harder while the beam is on, so it's hard to shake off.
		local follow = if invasion.beamUntil > 0 then 0.18 else 0.08
		invasion.yaw += 0.06
		place(invasion, ufo:GetPivot().Position:Lerp(target, follow))
	end
	-- Tractor beam.
	if now >= invasion.nextBeam and invasion.beamUntil == 0 then
		invasion.beamUntil = now + AlienConfig.BeamTime
		invasion.nextBeam = now + AlienConfig.BeamTime + AlienConfig.BeamEvery
		car:SetAttribute("AbdurTractor", true)
		eventRemote:FireClient(player, "Tractor")
	end
	if invasion.beamUntil > 0 then
		if now >= invasion.beamUntil then
			invasion.beamUntil = 0
			car:SetAttribute("AbdurTractor", nil)
			if invasion.beam then
				invasion.beam:Destroy()
				invasion.beam = nil
			end
			-- Still under the saucer when the beam ends: abducted (never inside a safe zone).
			local gap = ufo:GetPivot().Position - body.Position
			if
				Vector3.new(gap.X, 0, gap.Z).Magnitude <= AlienConfig.AbductRadius
				and not SafeZones.IsSafe(body.Position)
			then
				abduct(invasion, car, body)
				return
			end
			-- Escaped the beam: the saucer opens fire on the road ahead.
			laserVolley(invasion)
			invasion.nextLaser = now + AlienConfig.LaserEvery
		else
			local top = ufo:GetPivot().Position
			local bottom = body.Position
			local length = math.max((top - bottom).Magnitude, 1)
			local beam = invasion.beam
				or neon("TractorBeam", Enum.PartType.Cylinder, Vector3.one, Color3.fromRGB(120, 255, 160), folder())
			beam.Transparency = 0.88
			beam.CastShadow = false
			beam.Size = Vector3.new(length, 16, 16)
			beam.CFrame = CFrame.lookAt((top + bottom) / 2, bottom) * CFrame.Angles(0, math.rad(90), 0)
			if not invasion.beam then
				beam.Color = Color3.fromRGB(53, 192, 255)
				beam:AddTag("AbdurTractorBeam")
			end
			invasion.beam = beam
			Contract.SlowCar(player, AlienConfig.BeamSpeedKeep)
		end
	end
	-- Hugging the edges / off-road: the saucer opens fire on their line straight away.
	if invasion.nextLaser == 0 and Police.IsHugging(player) then
		invasion.nextLaser = now
	end
	-- Between beams (after the first escape): more volleys, not right before a beam.
	if
		invasion.nextLaser > 0
		and invasion.beamUntil == 0
		and now >= invasion.nextLaser
		and invasion.nextBeam - now > 1.5
	then
		invasion.nextLaser = now + AlienConfig.LaserEvery
		laserVolley(invasion)
	end
end

-- Studio tests (DevHook "Ufo"): treat the player as having held max stars long
-- enough, so the saucer arrives on the next tick if they are still at max stars.
function Escalation.SkipToInvasion(player: Player)
	sevenSince[player] = os.clock() - AlienConfig.Delay
end

function Escalation.Start()
	Police.StarsChanged:Connect(function(player, stars)
		if stars == 4 then
			eventRemote:FireClient(player, "Swat")
		elseif stars == 6 then
			eventRemote:FireAllClients("CityAlert", player.DisplayName)
		elseif stars >= 7 then
			eventRemote:FireClient(player, "Army")
		end
	end)
	Police.ChaseEnded:Connect(function(player)
		sevenSince[player] = nil
		endInvasion(player)
	end)
	-- Died / lost the car mid-chase: the UFO goes too, and the next run starts fresh.
	Police.ChaseReset:Connect(function(player)
		sevenSince[player] = nil
		endInvasion(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		sevenSince[player] = nil
		endInvasion(player)
	end)
	task.spawn(function()
		while true do
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local stars = Police.GetStars(player)
				if stars >= Config.Police.MaxStars then
					sevenSince[player] = sevenSince[player] or now
					local car = Contract.GetPlayerCar(player)
					local body = car and car.PrimaryPart
					if body and not invasions[player] and now - sevenSince[player] >= AlienConfig.Delay then
						startInvasion(player, body)
					end
				else
					sevenSince[player] = nil
					if invasions[player] then
						endInvasion(player)
					end
				end
			end
			for _, invasion in invasions do
				updateInvasion(invasion, now)
			end
			task.wait(0.1)
		end
	end)
end

return Escalation
