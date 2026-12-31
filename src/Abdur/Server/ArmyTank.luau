--!strict
-- The army's tank (6-7 stars): rolls in on a lane ahead of the player, then drives after
-- them for the rest of the chase (swinging round once passed, catching up when left
-- behind), firing missiles. Every shot is telegraphed: a shrinking red circle marks the road where
-- the missile will land (leading the player), while the missile arcs in from the barrel and
-- explodes there, so a sharp lane change dodges it. A direct hit slows the car hard.
--
-- Police.luau decides when and where a tank appears (Spawn) and drives Update each tick.
-- The model (Assets/Abdur/Vehicles/ArmyTank) hangs on one solid box by its joints, so only that box is
-- moved here. Clients turn the turret, wheels and tracks (Client/TankRig) from AimYaw / AimPitch / Shots.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)
local Signal = require(ReplicatedStorage.Shared.Signal)
local SafeZones = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("SafeZones"))
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local Lethal = require(script.Parent.Lethal)
local PoliceCarBuilder = require(script.Parent.PoliceCarBuilder)
local FadeOut = require(script.Parent.FadeOut)

local PoliceConfig = Config.Police
local eventRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Event) :: RemoteEvent
local random = Random.new()

local ArmyTank = {}

-- (whose chase) when a player's weapons blew a tank up (Police holds the next one back).
ArmyTank.Destroyed = Signal.new() :: Signal.Signal<Player>

type Tank = {
	model: Model,
	root: BasePart, -- its pivot is on the road
	yaw: number, -- where the gun points, from the hull's nose
	pitch: number,
	told: number, -- when clients last heard about it
	nextShot: number,
	heading: Vector3, -- flat unit vector it drives along
	stuckFor: number?,
	backUntil: number?,
	ground: Vector3, -- road-level position
	speed: number, -- studs/s
	target: BasePart?, -- the chased player's car body
	cleared: boolean?, -- removed (chase over, driver died): shots in the air are called off
}

local tanks: { [Player]: { Tank } } = {}

-- Puts a tank at `position` (road level) facing `facing`, for `player`'s chase.
function ArmyTank.Spawn(player: Player, position: Vector3, facing: Vector3, folder: Instance)
	local skin = PoliceCarBuilder.FindSkin("ArmyTank")
	if not skin then
		warn("[ArmyTank] the model is missing")
		return
	end
	local model = skin:Clone() :: Model
	local root = model.PrimaryPart :: BasePart
	model:SetAttribute("Owner", Names.Owner)
	model:SetAttribute(Names.Attributes.Roadblock, true) -- radar shows it as a block ahead

	local heading = Vector3.new(facing.X, 0, facing.Z)
	heading = if heading.Magnitude > 0.01 then heading.Unit else Vector3.zAxis
	model:PivotTo(CFrame.lookAt(position, position + heading))
	model.Parent = folder

	local list = tanks[player] or {}
	tanks[player] = list
	table.insert(list, {
		model = model,
		root = root,
		yaw = 0,
		pitch = 0,
		told = 0,
		nextShot = os.clock() + PoliceConfig.TankFirstShotDelay,
		heading = heading,
		ground = position,
		speed = 0,
		target = nil,
	})
end

-- Driving (rebuilt 2026-12-29: it used to slide through buildings and cars). Every frame each tank
-- heads for a spot just behind its player: straight there when nothing is in between, else along
-- the roads. It turns in curves, brakes for walls, police and the player, and crushes traffic.
local CityPursuit = require(script.Parent.CityPursuit)
local PursuitGraph = require(script.Parent.PursuitGraph)
local FLAT = Vector3.new(1, 0, 1)
local CLEAR = 3 -- studs it stops short of anything solid
local sweepParams = RaycastParams.new()
sweepParams.FilterType = Enum.RaycastFilterType.Exclude
sweepParams.CollisionGroup = CollisionGroups.Solid
sweepParams.RespectCanCollide = true

local function carOf(part: BasePart): (Model?, string)
	local node = part:FindFirstAncestorWhichIsA("Model")
	while node do
		for _, tag in { Contract.Tags.TrafficCar, Contract.Tags.PlayerCar, Names.Tags.PoliceCar } do
			if CollectionService:HasTag(node, tag) then
				return node, tag
			end
		end
		node = node:FindFirstAncestorWhichIsA("Model")
	end
	return nil, ""
end

-- The fastest it may go along `way` and still stop short of what is there.
local function roomAhead(tank: Tank, way: Vector3, speed: number, dt: number): number
	local hitbox = tank.model:FindFirstChild("TankHitbox") :: BasePart?
	if not hitbox then
		return speed
	end
	local size = Vector3.new(hitbox.Size.X * 0.94, 3, hitbox.Size.Z * 0.96)
	local from = tank.ground + Vector3.new(0, 3.4, 0)
	local reach = speed * speed / (2 * PoliceConfig.TankBrake) + speed * dt * 2 + CLEAR + 2
	local skip: { Instance } = { tank.model }
	for _ = 1, 4 do
		sweepParams.FilterDescendantsInstances = skip
		local hit = workspace:Blockcast(CFrame.lookAt(from, from + tank.heading), size, way * reach, sweepParams)
		if not hit then
			return speed
		end
		local car, tag = carOf(hit.Instance)
		if car and tag == Contract.Tags.TrafficCar then
			-- Traffic is crushed when it gets there.
			if
				hit.Distance < speed * dt * 2 + 2
				and speed > 12
				and not car:GetAttribute(Contract.Attributes.Wrecked)
			then
				pcall(Contract.WreckCar, car, way * speed + Vector3.new(0, 18, 0))
			end
			table.insert(skip, car)
		elseif car or CityPursuit.IsSolid(hit) then
			return math.min(speed, math.sqrt(2 * PoliceConfig.TankBrake * math.max(hit.Distance - CLEAR, 0)))
		else
			table.insert(skip, hit.Instance)
		end
	end
	return speed
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true

local function isCar(part: BasePart): boolean
	local model = part:FindFirstAncestorWhichIsA("Model")
	while model do
		if
			CollectionService:HasTag(model, Contract.Tags.TrafficCar)
			or CollectionService:HasTag(model, Contract.Tags.PlayerCar)
			or CollectionService:HasTag(model, Names.Tags.PoliceCar)
		then
			return true
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return false
end

local function drive(tank: Tank, dt: number)
	local body = tank.target
	if not body or not body.Parent or not tank.model.Parent then
		return
	end
	local now = os.clock()
	local velocity = body.AssemblyLinearVelocity * FLAT
	local playerSpeed = velocity.Magnitude
	local back = if playerSpeed > 5 then velocity.Unit else tank.heading
	local goal = body.Position - back * PoliceConfig.TankFollow
	local position = tank.ground
	local toGoal = (goal - position) * FLAT
	local distance = toGoal.Magnitude

	-- Far behind: out of sight by now, so it comes back on a road well behind the player.
	if distance > PoliceConfig.TankRegroupDistance then
		local spot = PursuitGraph.Nearest(body.Position - back * 420, 120)
		if spot then
			tank.ground = spot.point + Vector3.new(0, spot.y + 0.5, 0)
			tank.heading = if spot.direction:Dot(back) >= 0 then spot.direction else -spot.direction
			tank.speed = math.min(playerSpeed, PoliceConfig.TankMaxSpeed)
			CityPursuit.Forget(tank.model)
		end
		return
	end

	-- Straight there with a clear view, else by road.
	if distance > 150 or not CityPursuit.ClearLine(position + Vector3.new(0, 3, 0), body.Position) then
		local aim = CityPursuit.RouteAim(tank.model, position, body.Position, math.max(40, tank.speed * 0.5), now)
		if aim then
			toGoal = (aim - position) * FLAT
		end
	end

	-- Steer toward the goal.
	if distance > 4 and toGoal.Magnitude > 1 then
		local want = toGoal.Unit
		local angle = math.atan2(tank.heading:Cross(want).Y, tank.heading:Dot(want))
		local pace = math.abs(tank.speed)
		local rate = math.min(PoliceConfig.TankTurnRate, 0.35 + pace / 40, 80 / math.max(pace, 1)) * dt
		local turn = math.clamp(angle, -rate, rate)
		tank.heading = (CFrame.Angles(0, turn, 0) * tank.heading) * FLAT
		tank.heading = tank.heading.Unit
	end
	-- Speed: match the player and close the gap; slow down to turn round.
	local facingGoal = if distance > 4 and toGoal.Magnitude > 1 then tank.heading:Dot(toGoal.Unit) else 1
	local want = math.clamp(playerSpeed + distance * 1.2, 0, PoliceConfig.TankMaxSpeed)
	want *= math.clamp((facingGoal + 1) / 2, 0.25, 1)
	tank.speed += math.clamp(want - tank.speed, -PoliceConfig.TankBrake * dt, PoliceConfig.TankAccel * dt)
	-- Nothing solid is ever driven into. Stuck against it: back out and try again.
	if now < (tank.backUntil or 0) then
		tank.speed = -roomAhead(tank, -tank.heading, 22, dt)
	else
		tank.speed = math.min(tank.speed, roomAhead(tank, tank.heading, math.max(tank.speed, 0), dt))
		local stuck = if want > 25 and tank.speed < 3 and distance > 90 then (tank.stuckFor or 0) + dt else 0
		if stuck > 1.5 then
			stuck = 0
			tank.backUntil = now + 1.8
		end
		tank.stuckFor = stuck
	end
	-- Hold at the edge of a safe zone (lobbies, fuel stations): an anchored tank would
	-- shove parked cars about.
	if SafeZones.IsSafe(position + tank.heading * math.max(tank.speed, 0) * 0.5) then
		tank.speed = 0
		return
	end
	position += tank.heading * tank.speed * dt

	-- Sit on the road under it (ignore cars; keep the last height if it's over one).
	groundParams.FilterDescendantsInstances = { tank.model.Parent :: Instance }
	local hit = workspace:Raycast(position + Vector3.new(0, 7, 0), Vector3.new(0, -60, 0), groundParams)
	local y = if hit and not isCar(hit.Instance) then hit.Position.Y else position.Y
	if math.abs(y - position.Y) > 9 then
		y = position.Y -- a roof or a hole, not the road it is on
	end
	position = Vector3.new(position.X, position.Y + (y - position.Y) * math.min(dt * 10, 1), position.Z)
	tank.ground = position
	tank.root:PivotTo(CFrame.lookAt(position, position + tank.heading))
end

local GUN_TURN = 2.6 -- radians/s
local GUN_UP = 0.3 -- radians at most

-- Where a missile fired now would have to land to meet the car.
local function leadOf(body: BasePart): Vector3
	return body.Position
		+ body.AssemblyLinearVelocity * FLAT * (PoliceConfig.ShellTelegraph + PoliceConfig.ShellLeadExtra)
end

-- The end of the gun, looking along it.
local function muzzle(tank: Tank): CFrame
	return tank.root:GetPivot()
		* CFrame.Angles(0, tank.yaw, 0)
		* CFrame.new(tank.model:GetAttribute("Trunnion"))
		* CFrame.Angles(tank.pitch, 0, 0)
		* CFrame.new(0, 0, -tank.model:GetAttribute("Muzzle"))
end

-- The turret keeps turning towards the spot it would fire at.
local function aim(tank: Tank, dt: number, now: number)
	local body = tank.target
	if not body or not body.Parent then
		return
	end
	local to = tank.root:GetPivot():PointToObjectSpace(leadOf(body))
	local flat = math.max((to * FLAT).Magnitude, 1)
	local gap = (math.atan2(-to.X, -to.Z) - tank.yaw + math.pi) % (2 * math.pi) - math.pi
	tank.yaw = (tank.yaw + math.clamp(gap, -GUN_TURN * dt, GUN_TURN * dt) + math.pi) % (2 * math.pi) - math.pi
	local up = math.clamp(math.atan(PoliceConfig.ShellArcHeight * math.pi / flat), 0, GUN_UP)
	tank.pitch += (up - tank.pitch) * math.min(dt * 3, 1)
	if now - tank.told > 0.08 then
		tank.told = now
		tank.model:SetAttribute("AimYaw", math.round(tank.yaw * 200) / 200)
		tank.model:SetAttribute("AimPitch", math.round(tank.pitch * 200) / 200)
	end
end

RunService.Heartbeat:Connect(function(dt)
	for _, list in tanks do
		for _, tank in list do
			drive(tank, dt)
			aim(tank, dt, os.clock())
		end
	end
end)

-- The server owns the deadline and the exact strike position. StrikeFX draws
-- the shrinking warning locally. A subtle static footprint remains if effects
-- have not loaded. The existing tag and pivot still drive the radar.
local function targetCircle(at: Vector3, impactAt: number, normal: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "MissileTarget"
	model:SetAttribute("Owner", Names.Owner)
	model:SetAttribute("ImpactAt", impactAt)
	model:SetAttribute("StrikeNormal", normal)
	local diameter = PoliceConfig.ShellBlastRadius * 2
	local disc = Instance.new("Part")
	disc.Name = "Circle"
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.1, diameter, diameter)
	disc.CFrame = CFrame.new(at + normal * 0.13) * CFrame.fromRotationBetweenVectors(Vector3.xAxis, normal)
	disc.Color = Color3.fromRGB(255, 40, 20)
	disc.Material = Enum.Material.Neon
	disc.Transparency = 0.79
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Parent = model
	model.PrimaryPart = disc
	-- Faint through-traffic silhouette without the old solid red strobe.
	local glow = Instance.new("Highlight")
	glow.FillColor = disc.Color
	glow.FillTransparency = 0.92
	glow.OutlineColor = disc.Color
	glow.OutlineTransparency = 0.25
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Parent = model
	CollectionService:AddTag(model, Names.Tags.MissileTarget)
	return model
end

-- One telegraphed missile from `tank`, leading the player: aimed where the car will be at
-- impact (its velocity x flight time), plus ShellLeadExtra seconds more.
local function fire(player: Player, tank: Tank, body: BasePart, explode: (Vector3, number, number, Player?) -> ())
	local flight = PoliceConfig.ShellTelegraph
	local target = leadOf(body)
	target = Vector3.new(target.X, body.Position.Y - 1.5, target.Z)
	-- Land on the road surface under the aim point when there is one.
	groundParams.FilterDescendantsInstances = { tank.model.Parent :: Instance }
	local hit = workspace:Raycast(target + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), groundParams)
	local normal = Vector3.yAxis
	if hit and not isCar(hit.Instance) then
		target = hit.Position
		if hit.Normal.Y > 0.55 then
			normal = hit.Normal
		end
	end
	local marker = targetCircle(target, workspace:GetServerTimeNow() + flight, normal)
	marker:SetAttribute("TargetUserId", player.UserId)
	marker.Parent = tank.model.Parent -- not the tank: it drives on, the circle stays put
	-- Clients fly the missile (StrikeFX) and kick the gun back (TankRig).
	tank.model:SetAttribute("Shots", (tank.model:GetAttribute("Shots") or 0) + 1)
	eventRemote:FireAllClients(
		"MissileLaunch",
		{ from = muzzle(tank), to = target, at = workspace:GetServerTimeNow() + flight }
	)

	task.delay(PoliceConfig.ShellTelegraph, function()
		marker:Destroy()
		if not tank.model.Parent or tank.cleared then
			return
		end
		eventRemote:FireAllClients("MissileImpact", target)
		explode(target, PoliceConfig.ShellBlastRadius, PoliceConfig.ShellBlastPower, nil)
		-- Hit: a big slow-down and real damage. Dead centre destroys the car outright
		-- (unless it's armoured up); the edge of the blast hurts.
		local car = Contract.GetPlayerCar(player)
		local carBody = car and car.PrimaryPart
		local distance = if carBody then (carBody.Position - target).Magnitude else math.huge
		if distance <= PoliceConfig.ShellBlastRadius then
			pcall(Contract.SlowCar, player, PoliceConfig.ShellHitSpeedKeep)
			local direct = distance <= PoliceConfig.ShellBlastRadius * 0.5
			Lethal.Hurt(
				player,
				if direct then PoliceConfig.ShellDirectDamage else PoliceConfig.ShellSplashDamage,
				"MISSILE",
				target
			)
		end
	end)
end

-- Points the tanks at the player's car and fires due shots. (`along` is unused since
-- the tanks chase; Police still passes it.)
-- A clear line from the barrel to the car: buildings, walls and bridges block a shot (Abdur
-- 2026-11-26: tanks were firing from out of sight). Small props and other cars don't.
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true
-- `hugging` (edge-hugging / off-road player, Police): a low wall or barrier between the road
-- and the shoulder or verge doesn't hide them; only something taller than a car does.
local function canSee(tank: Tank, body: BasePart, hugging: boolean): boolean
	local from = muzzle(tank).Position
	local car = body:FindFirstAncestorOfClass("Model")
	sightParams.FilterDescendantsInstances = { tank.model.Parent :: Instance, car or body }
	local hit = workspace:Raycast(from, body.Position - from, sightParams)
	if hit == nil or isCar(hit.Instance) or hit.Instance.Size.Magnitude < 20 then
		return true
	end
	if hugging then
		local part = hit.Instance
		local top = part.Position.Y + part.Size.Y / 2
		return part.Size.Y < 8 or top < body.Position.Y + 5
	end
	return false
end

-- `hugging`: the player is flagged as hugging the edges / off-road. The missiles already
-- lead the car's real position (shoulder, verge, grass); flagged, they also come faster and
-- over low barriers.
function ArmyTank.Update(
	player: Player,
	body: BasePart,
	now: number,
	along: (Vector3) -> number,
	explode: (Vector3, number, number, Player?) -> (),
	hugging: boolean?
)
	local list = tanks[player]
	if not list then
		return
	end
	local _ = along -- tanks chase now; kept for the Police call shape
	for i = #list, 1, -1 do
		local tank = list[i]
		if not tank.model.Parent then
			table.remove(list, i)
			continue
		end
		tank.target = body -- drive() chases it every frame
		local gap = ((tank.ground - body.Position) * Vector3.new(1, 0, 1)).Magnitude
		if
			now >= tank.nextShot
			and gap > 30
			and gap < PoliceConfig.TankRange
			and not SafeZones.IsSafe(body.Position)
			and canSee(tank, body, hugging == true)
		then
			local scale = if hugging then PoliceConfig.HugTankFireScale else 1
			tank.nextShot = now
				+ scale * random:NextNumber(PoliceConfig.TankFireInterval[1], PoliceConfig.TankFireInterval[2])
			fire(player, tank, body, explode)
		end
	end
end

-- How many tanks this player's chase has on the road.
function ArmyTank.Count(player: Player): number
	local list = tanks[player]
	return if list then #list else 0
end

-- Every tank on the road (Server/Combat).
function ArmyTank.Models(): { Model }
	local models = {}
	for _, list in tanks do
		for _, tank in list do
			table.insert(models, tank.model)
		end
	end
	return models
end

local WRECK_SECONDS = 6
local BURNT = Color3.fromRGB(28, 26, 24)

-- Shot to pieces: it blows up, burns where it stands and fades. False if it is no longer a tank in play.
function ArmyTank.Destroy(model: Model): boolean
	for player, list in tanks do
		for i, tank in list do
			if tank.model ~= model then
				continue
			end
			table.remove(list, i)
			tank.cleared = true
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.Color = part.Color:Lerp(BURNT, 0.85)
				end
			end
			local at = tank.ground + Vector3.new(0, 5, 0)
			-- Looks only: the players' cars near it are left alone.
			local blast = Instance.new("Explosion")
			blast.BlastPressure = 0
			blast.DestroyJointRadiusPercent = 0
			blast.ExplosionType = Enum.ExplosionType.NoCraters
			blast.BlastRadius = 22
			blast.Position = at
			blast.Parent = workspace
			local spot = Instance.new("Attachment")
			spot.Position = tank.root.CFrame:PointToObjectSpace(at)
			spot.Parent = tank.root
			local flames = Instance.new("Fire")
			flames.Size, flames.Heat = 18, 16
			flames.Parent = spot
			local smoke = Instance.new("Smoke")
			smoke.Color, smoke.Opacity = BURNT, 0.45
			smoke.Size, smoke.RiseVelocity = 8, 12
			smoke.Parent = spot
			task.delay(WRECK_SECONDS, FadeOut.Model, model)
			ArmyTank.Destroyed:Fire(player)
			return true
		end
	end
	return false
end

function ArmyTank.Clear(player: Player)
	local list = tanks[player]
	if list then
		for _, tank in list do
			tank.cleared = true
			FadeOut.Model(tank.model)
		end
	end
	tanks[player] = nil
end

return ArmyTank
