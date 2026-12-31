--!strict
-- One rare open-highway encounter per qualifying chase. The same server
-- timestamps govern the road marker, driver's countdown and damage check.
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

local Director = require(script.Parent.UfoDirector)
local Crew = require(script.Parent.InvasionCrew)
local Highway = Contract.Highway
local AlienConfig = Config.Aliens
local eventRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Event) :: RemoteEvent

type Attack = {
	tractor: boolean,
	locked: boolean,
	ring: Part,
	column: Part?,
	target: Vector3,
	lock: number,
	impact: number,
	previous: Vector3,
	sample: number,
}

type Invasion = {
	player: Player,
	ufo: Model,
	startedAt: number,
	nextBlink: number,
	nextBeam: number,
	car: Model,
	catches: number,
	coveredSince: number?,
	shots: number,
	attack: Attack?,
	rest: CFrame, -- turns the model upright (see uprightRotation)
	yaw: number,
	abducting: boolean,
	nextLaser: number,
}

local Escalation = {}

local chaseSince: { [Player]: number } = {}
local rolled: { [Player]: boolean } = {}
local forced: { [Player]: boolean } = {}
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

local function clearAttack(invasion: Invasion)
	local a = invasion.attack
	if a then
		a.ring:Destroy()
		if a.column then
			a.column:Destroy()
		end
		invasion.attack = nil
	end
end

-- Shot down: it tips over, burns and drops beside the road.
local function crash(ufo: Model)
	local from = ufo:GetPivot()
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 26, 12
	fire.Parent = ufo:FindFirstChild("Hull") or ufo:FindFirstChildWhichIsA("BasePart")
	local side = CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0).LookVector * 45
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { ufo }
	local ground = workspace:Raycast(from.Position + side, Vector3.new(0, -400, 0), params)
	local to = if ground then ground.Position else from.Position + side - Vector3.new(0, AlienConfig.HoverHeight, 0)
	flash(from.Position)
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(t)
		if ufo.Parent then
			local spin = CFrame.Angles(t * 0.7, t * 5, t * 0.35)
			ufo:PivotTo(CFrame.new(from.Position:Lerp(to, t)) * spin * from.Rotation)
		end
	end)
	local info = TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(value, info, { Value = 1 }):Play()
	task.delay(1.85, function()
		value:Destroy()
		-- Looks only, as in Lethal: it must not hurt whoever shot it down.
		local blast = Instance.new("Explosion")
		blast.BlastPressure = 0
		blast.DestroyJointRadiusPercent = 0
		blast.ExplosionType = Enum.ExplosionType.NoCraters
		blast.BlastRadius = 34
		blast.Position = to
		blast.Parent = workspace
		task.wait(0.15)
		ufo:Destroy()
	end)
end

local function endInvasion(player: Player, shotDown: boolean?)
	local invasion = invasions[player]
	if not invasion then
		return
	end
	invasions[player] = nil
	player:SetAttribute("AbdurUfo", nil)
	clearAttack(invasion)
	invasion.car:SetAttribute("AbdurTractor", nil)
	local ufo = invasion.ufo
	if shotDown then
		crash(ufo)
	elseif ufo.Parent then
		-- Leaves straight up.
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

local function startInvasion(player: Player, car: Model, body: BasePart)
	local ufo = buildUfo()
	local now = os.clock()
	local invasion: Invasion = {
		player = player,
		ufo = ufo,
		startedAt = now,
		nextBlink = now + 2,
		nextBeam = now + AlienConfig.BeamDelay,
		car = car,
		catches = 0,
		shots = 0,
		rest = uprightRotation(ufo),
		yaw = random:NextNumber(0, math.pi * 2),
		abducting = false,
		nextLaser = math.huge,
	}
	place(invasion, hoverSpot(body) + Vector3.new(0, 400, 0))
	Crew.Seat(ufo)
	invasions[player] = invasion
	player:SetAttribute("AbdurUfo", true) -- a threat: the wanted stars stay up (Server/Police)
	eventRemote:FireAllClients("Invasion", player.DisplayName)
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
		if car.Parent and invasions[player] == invasion then
			car:PivotTo(cf)
		end
	end)
	local info = TweenInfo.new(AlienConfig.AbductTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(value, info, { Value = CFrame.new(into) * from.Rotation }):Play()
	eventRemote:FireClient(player, "Abducted")
	task.delay(AlienConfig.AbductTime, function()
		value:Destroy()
		if invasions[player] ~= invasion or not car.Parent or Contract.GetPlayerCar(player) ~= car then
			if body.Parent then
				body.Anchored = false
			end
			return
		end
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

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.IgnoreWater = true
ray.RespectCanCollide = true
local violet = Color3.fromRGB(179, 66, 255)
local scarlet = Color3.fromRGB(255, 35, 78)

local function exposed(car: Model, p: Vector3): boolean
	if not Director.Highway(Highway, p) or SafeZones.IsSafe(p) then
		return false
	end
	ray.FilterDescendantsInstances = { car }
	local roof = workspace:Raycast(p + 4 * Vector3.yAxis, Vector3.yAxis * AlienConfig.HoverHeight, ray)
	return not roof or roof.Instance.Transparency >= 0.9
end

local function predict(car: Model, body: BasePart, lead: number): (Vector3?, Vector3?)
	local aim = Director.Predict(Highway, body.Position, body.AssemblyLinearVelocity, lead)
	if not aim or not exposed(car, aim) then
		return nil, nil
	end
	local floor = workspace:Raycast(aim + Vector3.yAxis * 0.8, -Vector3.yAxis * 2, ray)
	if not floor or floor.Normal.Y < 0.82 then
		return nil, nil
	end
	return floor.Position, floor.Normal
end

local function pointAt(a: Attack, target: Vector3, normal: Vector3)
	a.target = target
	a.ring.CFrame = CFrame.new(target + normal * 0.14) * CFrame.fromRotationBetweenVectors(Vector3.xAxis, normal)
	a.ring:SetAttribute("StrikeNormal", normal)
end

local function align(a: Attack, origin: Vector3)
	local column = a.column
	if not column then
		return
	end
	local length = math.max(1, (origin - a.target).Magnitude)
	column.Size = Vector3.new(length, 4.5, 4.5)
	column.CFrame = CFrame.lookAt((origin + a.target) * 0.5, a.target) * CFrame.Angles(0, math.pi / 2, 0)
	column.Color = if a.locked then scarlet else violet
end

local function beginAttack(inv: Invasion, body: BasePart, tractor: boolean): boolean
	local now = workspace:GetServerTimeNow()
	local track = if tractor then AlienConfig.TrackTime else 0
	local lead = track + (if tractor then AlienConfig.BeamTime else AlienConfig.LaserTelegraph)
	local pos, normal = predict(inv.car, body, lead)
	if not pos or not normal then
		return false
	end
	local radius = if tractor then AlienConfig.AbductRadius else AlienConfig.LaserRadius
	local ring = neon(
		if tractor then "TractorTarget" else "LaserTarget",
		Enum.PartType.Cylinder,
		Vector3.new(0.1, radius * 2, radius * 2),
		if tractor then violet else scarlet,
		folder()
	)
	ring.Transparency, ring.CastShadow = 0.82, false
	local a: Attack = {
		tractor = tractor,
		locked = not tractor,
		target = pos,
		ring = ring,
		lock = now + track,
		impact = now + lead,
		previous = body.Position,
		sample = now,
	}
	inv.attack = a
	pointAt(a, pos, normal)
	local function stamp(part: Part)
		part:SetAttribute("ImpactAt", a.impact)
		part:SetAttribute("LockAt", a.lock)
		part:SetAttribute("TargetUserId", inv.player.UserId)
	end
	stamp(ring)
	if tractor then
		local column = neon("TractorBeam", Enum.PartType.Cylinder, Vector3.one, violet, folder())
		column.CastShadow, column.Transparency = false, 0.87
		a.column = column
		align(a, inv.ufo:GetPivot().Position)
		stamp(column)
		column:AddTag("AbdurTractorBeam")
	end
	ring:AddTag(if tractor then "AbdurTractorTarget" else "AbdurLaserTarget")
	eventRemote:FireClient(inv.player, "AlienAim", {
		tractor = tractor,
		lock = a.lock,
		impact = a.impact,
		last = inv.catches > 0,
	})
	return true
end

local function resolve(inv: Invasion, a: Attack, body: BasePart, stamp: number)
	local player = inv.player
	-- At highway speeds a tenth of a second can be two lanes. Interpolate to
	-- the actual deadline, and skip a hit on a stalled server or teleport.
	local dt = stamp - a.sample
	local at = a.previous:Lerp(body.Position, math.clamp((a.impact - a.sample) / math.max(0.001, dt), 0, 1))
	local radius = if a.tractor then AlienConfig.AbductRadius else AlienConfig.LaserRadius
	local hit = dt <= 0.32
		and (a.previous - body.Position).Magnitude < 150
		and Director.Inside(at, a.target, radius)
		and not SafeZones.IsSafe(at)
	clearAttack(inv)
	eventRemote:FireAllClients("LaserStrike", { origin = inv.ufo:GetPivot().Position, target = a.target })
	if a.tractor then
		inv.nextBeam = os.clock() + AlienConfig.BeamEvery
		inv.shots = AlienConfig.LaserVolley
		inv.nextLaser = os.clock() + 2.2
		if hit then
			inv.catches += 1
			if inv.catches >= 2 then
				abduct(inv, inv.car, body)
				return
			end
			-- One brief weakening pulse, never a compounding slow during a dodge.
			inv.car:SetAttribute("AbdurTractor", true)
			Contract.SlowCar(player, AlienConfig.BeamSpeedKeep)
			task.delay(0.38, function()
				if inv.car.Parent then
					inv.car:SetAttribute("AbdurTractor", nil)
				end
			end)
		end
		eventRemote:FireClient(player, "TractorResult", hit)
	elseif hit then
		-- Cosmetic blast only for spectators. No blast impulse outside the ring.
		Lethal.Hurt(player, AlienConfig.LaserDamage, "UFO LASER", inv.ufo:GetPivot().Position)
	end
end

local function updateInvasion(inv: Invasion, now: number)
	if inv.abducting then
		return
	end
	local player, ufo = inv.player, inv.ufo
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or car ~= inv.car or not body or not ufo.Parent then
		endInvasion(player)
		return
	end
	if now - inv.startedAt >= AlienConfig.Duration or SafeZones.IsSafe(body.Position) then
		endInvasion(player)
		eventRemote:FireClient(player, "UfoClear")
		return
	end
	-- Bridges cancel the shot. A moment underneath one does not erase
	-- a whole encounter. Sustained shelter or exiting the highway does.
	if not exposed(car, body.Position) then
		inv.coveredSince = inv.coveredSince or now
		if inv.attack then
			clearAttack(inv)
			eventRemote:FireClient(player, "AlienLost")
		end
		inv.nextBeam = math.max(inv.nextBeam, now + 1.2)
		inv.nextLaser = math.max(inv.nextLaser, now + 1.2)
		if now - inv.coveredSince >= (AlienConfig.CoverTime or 1.35) then
			endInvasion(player)
			eventRemote:FireClient(player, "UfoClear")
		end
		return
	end
	inv.coveredSince = nil
	local a = inv.attack
	if not a and now >= inv.nextBlink then
		inv.nextBlink = now + random:NextNumber(AlienConfig.BlinkEvery[1], AlienConfig.BlinkEvery[2])
		flash(ufo:GetPivot().Position)
		place(inv, hoverSpot(body))
		flash(ufo:GetPivot().Position)
	else
		local point = body.Position + body.AssemblyLinearVelocity * 0.8
		if a and a.tractor then
			point = a.target
		end
		local target = point + Vector3.yAxis * AlienConfig.HoverHeight
		inv.yaw += 0.04
		place(inv, ufo:GetPivot().Position:Lerp(target, if a then 0.24 else 0.11))
	end
	if a then
		local stamp = workspace:GetServerTimeNow()
		if not a.locked then
			if stamp >= a.lock then
				-- Freeze on the last visible position. Never snap to the car at lock.
				a.locked = true
				a.ring.Color = scarlet
			else
				local p, n = predict(car, body, a.impact - stamp)
				if not p or not n then
					clearAttack(inv)
					inv.nextBeam = now + 3
					eventRemote:FireClient(player, "AlienLost")
					return
				end
				pointAt(a, p, n)
			end
		end
		align(a, ufo:GetPivot().Position)
		if stamp >= a.impact then
			resolve(inv, a, body, stamp)
		else
			a.previous, a.sample = body.Position, stamp
		end
		return
	end
	local remaining = AlienConfig.Duration - (now - inv.startedAt)
	if now >= inv.nextBeam and remaining > AlienConfig.TrackTime + AlienConfig.BeamTime + 0.4 then
		if not beginAttack(inv, body, true) then
			inv.nextBeam = now + 1
		end
	elseif
		inv.shots > 0
		and now >= inv.nextLaser
		and remaining > AlienConfig.LaserTelegraph + 0.4
		and inv.nextBeam - now > AlienConfig.LaserTelegraph + 0.5
	then
		inv.shots -= 1
		inv.nextLaser = now + AlienConfig.LaserGap
		beginAttack(inv, body, false)
	end
end

-- The saucers in the sky, as something weapons can hit (Server/Combat).
function Escalation.Ufos(): { { model: Model, at: Vector3, radius: number, height: number } }
	local list = {}
	for _, inv in invasions do
		local hull = inv.ufo:FindFirstChild("Hull")
		if hull and hull:IsA("BasePart") then
			table.insert(list, { model = inv.ufo, at = hull.Position, radius = 19, height = 6 })
		end
	end
	return list
end

-- False if it had left already.
function Escalation.ShootDown(ufo: Model): boolean
	for player, inv in invasions do
		if inv.ufo == ufo then
			endInvasion(player, true)
			eventRemote:FireClient(player, "UfoClear")
			return true
		end
	end
	return false
end

local function reset(player: Player)
	sevenSince[player], chaseSince[player], rolled[player], forced[player] = nil, nil, nil, nil
	endInvasion(player)
end

-- Existing Studio dev hook bypasses the lottery, never the live roll.
function Escalation.SkipToInvasion(player: Player)
	if game:GetService("RunService"):IsStudio() then
		forced[player] = true
	end
end

local function consider(player: Player, now: number)
	local stars = Police.GetStars(player)
	if stars == 0 then
		if chaseSince[player] or invasions[player] then
			reset(player)
		end
		return
	end
	chaseSince[player] = chaseSince[player] or now
	if stars < Config.Police.MaxStars then
		sevenSince[player] = nil
		if invasions[player] then
			endInvasion(player)
		end
		return
	end
	sevenSince[player] = sevenSince[player] or now
	if next(invasions) ~= nil or (rolled[player] and not forced[player]) then
		return
	end
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body then
		return
	end
	local speed = (body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local go = forced[player]
		or Director.Eligible(AlienConfig, now - chaseSince[player], now - sevenSince[player], speed, true)
	if not go or not exposed(car, body.Position) then
		return
	end
	local skip = forced[player]
	rolled[player], forced[player] = true, nil
	if skip or random:NextNumber() < AlienConfig.Chance then
		startInvasion(player, car, body)
	end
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
	Police.ChaseEnded:Connect(reset)
	Police.ChaseReset:Connect(reset)
	Players.PlayerRemoving:Connect(reset)
	task.spawn(function()
		while true do
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				consider(player, now)
			end
			for _, inv in invasions do
				updateInvasion(inv, now)
			end
			task.wait(0.1)
		end
	end)
end
return Escalation
