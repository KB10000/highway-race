--!strict
-- The army's tank (6-7 stars): rolls in on a lane ahead of the player, then drives after
-- them for the rest of the chase (swinging round once passed, catching up when left
-- behind), firing missiles. Every shot is telegraphed: a shrinking red circle marks the road where
-- the missile will land (leading the player), while the missile arcs in from the barrel and
-- explodes there, so a sharp lane change dodges it. A direct hit slows the car hard.
--
-- Police.luau decides when and where a tank appears (Spawn) and drives Update each tick.
-- Uses the Blender model Assets/Abdur/Vehicles/ArmyTank when imported, else a block tank.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)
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

type Tank = {
	model: Model,
	barrelTip: BasePart,
	nextShot: number,
	heading: Vector3, -- flat unit vector it drives along
	stuckFor: number?,
	backUntil: number?,
	rel: CFrame, -- model pivot relative to its road-level frame
	ground: Vector3, -- road-level position
	speed: number, -- studs/s
	target: BasePart?, -- the chased player's car body
	cleared: boolean?, -- removed (chase over, driver died): shots in the air are called off
}

local tanks: { [Player]: { Tank } } = {}

local OLIVE = Color3.fromRGB(74, 84, 52)
local DARK = Color3.fromRGB(40, 44, 30)

local function block(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = Enum.Material.Metal
	part.Anchored = true
	part.CanCollide = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = model
	return part
end

-- Block tank facing `facing` (the barrel points at the oncoming player).
local function buildBlocks(model: Model, ground: CFrame): BasePart
	local hull = block(model, "Hull", Vector3.new(10, 3.6, 17), ground * CFrame.new(0, 2.6, 0), OLIVE)
	model.PrimaryPart = hull
	for _, side in { -1, 1 } do
		block(model, "Track", Vector3.new(2.4, 2.8, 18), ground * CFrame.new(side * 5.4, 1.4, 0), DARK)
	end
	block(model, "Turret", Vector3.new(6.5, 2.6, 7), ground * CFrame.new(0, 5.7, 1), OLIVE)
	local barrel = block(
		model,
		"Barrel",
		Vector3.new(9, 0.9, 0.9),
		ground * CFrame.new(0, 5.9, -6.5) * CFrame.Angles(0, math.rad(90), 0),
		DARK,
		Enum.PartType.Cylinder
	)
	return barrel
end

-- One invisible solid box around the hull and tracks, from the road up (Abdur 2026-12-02:
-- fast cars slid under the tank). The visible parts are meshes whose collision didn't reach
-- the road, and the Default group never touches a player car's hitbox; CarSolid touches the
-- car hitbox (CarSkin), and the cars' swept check (CarController sweepAhead) sees it too.
-- The barrel is left out so the box isn't longer than the tank's body.
local function addHitbox(model: Model, ground: CFrame)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part.Name == "Barrel" or part.Transparency >= 1 then
			continue
		end
		local half = part.Size / 2
		for _, corner in
			{
				Vector3.new(1, 1, 1),
				Vector3.new(1, 1, -1),
				Vector3.new(1, -1, 1),
				Vector3.new(1, -1, -1),
				Vector3.new(-1, 1, 1),
				Vector3.new(-1, 1, -1),
				Vector3.new(-1, -1, 1),
				Vector3.new(-1, -1, -1),
			}
		do
			local p = ground:PointToObjectSpace(part.CFrame:PointToWorldSpace(half * corner))
			low, high = low:Min(p), high:Max(p)
		end
	end
	if low.X > high.X then
		return
	end
	-- Hull height at most: the turret top isn't needed and the box stays out of bridges' way.
	local top = math.min(high.Y, low.Y + 6)
	local bottom = 0.15 -- just off the road so it slides over it
	local hitbox = Instance.new("Part")
	hitbox.Name = "TankHitbox"
	hitbox.Size = Vector3.new(high.X - low.X, top - bottom, high.Z - low.Z)
	hitbox.CFrame = ground * CFrame.new((low.X + high.X) / 2, (top + bottom) / 2, (low.Z + high.Z) / 2)
	hitbox.Transparency = 1
	hitbox.Anchored = true
	hitbox.CanCollide = true
	hitbox.CanTouch = false
	hitbox.CanQuery = true
	hitbox.CollisionGroup = CollisionGroups.Solid
	hitbox.Parent = model
end

-- Puts a tank at `position` (road level) facing `facing`, for `player`'s chase.
function ArmyTank.Spawn(player: Player, position: Vector3, facing: Vector3, folder: Instance)
	local ground = CFrame.lookAt(position, position + facing)
	local model = Instance.new("Model")
	model.Name = "ArmyTank"
	model:SetAttribute("Owner", Names.Owner)
	model:SetAttribute(Names.Attributes.Roadblock, true) -- radar shows it as a block ahead

	local barrelTip: BasePart
	local skin = PoliceCarBuilder.FindSkin("ArmyTank")
	if skin then
		local clone = skin:Clone()
		clone:PivotTo(ground)
		-- However the import is oriented: turn it so the gun (part "Barrel") points the
		-- way we face, and sit its bottom on the road.
		local gun = clone:FindFirstChild("Barrel", true)
		if gun and gun:IsA("BasePart") then
			local box = clone:GetBoundingBox()
			local out = (gun.Position - box.Position) * Vector3.new(1, 0, 1)
			if out.Magnitude > 0.5 then
				local angle = math.atan2(out.Unit:Cross(facing).Y, out.Unit:Dot(facing))
				clone:PivotTo(
					CFrame.new(position) * CFrame.Angles(0, angle, 0) * (CFrame.new(-position) * clone:GetPivot())
				)
			end
		end
		local boxCFrame, boxSize = clone:GetBoundingBox()
		local bottom = boxCFrame.Position.Y - boxSize.Y / 2
		clone:PivotTo(clone:GetPivot() + Vector3.new(0, position.Y - bottom, 0))
		for _, part in clone:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		for _, child in clone:GetChildren() do
			child.Parent = model
		end
		model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart", true)
		local tip = model:FindFirstChild("Barrel", true)
		barrelTip = if tip and tip:IsA("BasePart") then tip else model.PrimaryPart :: BasePart
	else
		barrelTip = buildBlocks(model, ground)
	end
	addHitbox(model, ground)
	model.Parent = folder

	local list = tanks[player] or {}
	tanks[player] = list
	local heading = Vector3.new(facing.X, 0, facing.Z)
	heading = if heading.Magnitude > 0.01 then heading.Unit else Vector3.zAxis
	local base = CFrame.lookAt(position, position + heading)
	table.insert(list, {
		model = model,
		barrelTip = barrelTip,
		nextShot = os.clock() + PoliceConfig.TankFirstShotDelay,
		heading = heading,
		rel = base:Inverse() * model:GetPivot(),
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
			if hit.Distance < speed * dt * 2 + 2 and speed > 12 and not car:GetAttribute(Contract.Attributes.Wrecked) then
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
	tank.model:PivotTo(CFrame.lookAt(position, position + tank.heading) * tank.rel)
end

RunService.Heartbeat:Connect(function(dt)
	for _, list in tanks do
		for _, tank in list do
			drive(tank, dt)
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

-- The missile itself: a dark body with a hot tail and a smoke trail, flown on an arc from
-- the barrel to the target over `flight` seconds (anchored, moved every frame).
local function launchMissile(from: Vector3, to: Vector3, flight: number, parent: Instance)
	local missile = Instance.new("Part")
	missile.Name = "TankMissile"
	missile.Size = Vector3.new(0.9, 0.9, 4.2)
	missile.Color = Color3.fromRGB(46, 50, 40)
	missile.Material = Enum.Material.Metal
	missile.Anchored = true
	missile.CanCollide = false
	missile.CanQuery = false
	missile.CanTouch = false
	missile:SetAttribute("Owner", Names.Owner)
	local tail = Instance.new("Attachment")
	tail.Position = Vector3.new(0, 0, 2.1)
	tail.Parent = missile
	local tip = Instance.new("Attachment")
	tip.Position = Vector3.new(0, 0, 1.6)
	tip.Parent = missile
	local trail = Instance.new("Trail")
	trail.Attachment0 = tail
	trail.Attachment1 = tip
	trail.Lifetime = 0.5
	trail.WidthScale = NumberSequence.new(1, 3)
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 170, 70), Color3.fromRGB(120, 120, 120))
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.LightEmission = 0.6
	trail.Parent = missile
	local flame = Instance.new("PointLight")
	flame.Color = Color3.fromRGB(255, 150, 60)
	flame.Brightness = 4
	flame.Range = 14
	flame.Parent = missile
	local fire = Instance.new("Fire")
	fire.Size = 2
	fire.Heat = 0
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 230, 120)
	fire.Parent = missile
	local function point(t: number): Vector3
		return from:Lerp(to, t) + Vector3.new(0, math.sin(t * math.pi) * PoliceConfig.ShellArcHeight, 0)
	end
	missile.CFrame = CFrame.lookAt(from, point(0.02))
	missile:AddTag("AbdurTankMissile") -- StrikeFX draws the launch flash and smoke
	missile.Parent = parent
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = (os.clock() - started) / flight
		if t >= 1 or not missile.Parent then
			connection:Disconnect()
			missile:Destroy()
			return
		end
		local here = point(t)
		missile.CFrame = CFrame.lookAt(here, point(math.min(t + 0.02, 1)))
	end)
end

-- One telegraphed missile from `tank`, leading the player: aimed where the car will be at
-- impact (its velocity x flight time), plus ShellLeadExtra seconds more.
local function fire(player: Player, tank: Tank, body: BasePart, explode: (Vector3, number, number, Player?) -> ())
	local flat = body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local flight = PoliceConfig.ShellTelegraph
	local target = body.Position + flat * (flight + PoliceConfig.ShellLeadExtra)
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
	launchMissile(tank.barrelTip.Position, target, flight, tank.model.Parent :: Instance)

	-- Muzzle flash right away (the shell is in the air for the telegraph time).
	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 200, 120)
	flash.Brightness = 8
	flash.Range = 30
	flash.Parent = tank.barrelTip
	Debris:AddItem(flash, 0.15)
	local smoke = Instance.new("Smoke")
	smoke.Size = 3
	smoke.RiseVelocity = 3
	smoke.Parent = tank.barrelTip
	Debris:AddItem(smoke, 1.2)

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
	local from = tank.barrelTip.Position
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
