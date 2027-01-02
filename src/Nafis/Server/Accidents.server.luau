-- Highway accidents (CarConfig.Accidents, Nafis 2026-12-13).
--
-- Now and then, ahead of a player driving the beltway or one of the local freeways:
--   * a pre-existing accident: two wrecked cars on fire across one or two lanes, (no people on
--     the road: Abdur 2026-12-24 "never on highway or roads"), one police car and an ambulance on standby. Placed far ahead, out of view; Client/AccidentWarning
--     shows CAR ACCIDENT with a caution sign as the player closes in.
--   * a live crash (beltway only): two traffic cars just ahead of the player crash into each
--     other with no warning (Contract.WreckCar). Once they settle they become a burning scene and
--     police and an ambulance turn up a little later; from then on approaching players get the
--     warning too.
--
-- Every scene is a Model tagged "AccidentScene" in workspace.Nafis.Accidents with attributes:
--   Kind "Beltway" | "Freeway", Warn (bool), Along / South / Lanes ("2,3") on the beltway,
--   Position / Forward on freeways. Server/Traffic reads them so traffic brakes for the blocked
--   lanes, merges round them and never spawns inside them.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local Units = Contract.Units
local CarBuilder = require(ReplicatedStorage.Nafis.CarBuilder)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local BlastMath = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("BlastMath"))
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))

local CFG = CarConfig.Accidents
local TRAFFIC = CarConfig.Traffic
local TAG = "AccidentScene"
local VEHICLE_TAG = "AccidentVehicle" -- Client/CarLights flashes the ambulance's light bar
local random = Random.new()

-- Abdur's police car builder (optional: the scene still works without them).
local abdurServer = ServerScriptService:WaitForChild("Abdur", 30)
local PoliceCarBuilder = abdurServer and abdurServer:FindFirstChild("PoliceCarBuilder")
PoliceCarBuilder = PoliceCarBuilder and require(PoliceCarBuilder) :: any

type Scene = {
	model: Model,
	kind: string,
	pos: Vector3,
	born: number,
	lastNear: number,
}

local scenes: { [Model]: Scene } = {}
local nextRoll: { [Player]: number } = {}
local cooldownUntil: { [Player]: number } = {}

local function folder(): Folder
	local root = workspace:FindFirstChild("Nafis") or Instance.new("Folder")
	root.Name = "Nafis"
	root.Parent = workspace
	local f = root:FindFirstChild("Accidents")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Accidents"
		f:SetAttribute("Owner", "Nafis")
		f.Parent = root
	end
	return f :: Folder
end

-- ---------- where the players are ----------
type Driver = { player: Player, car: Model, body: BasePart, velocity: Vector3 }

local function drivers(): { Driver }
	local list = {}
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if car:IsA("Model") and car:IsDescendantOf(workspace) and not car:GetAttribute(Contract.Attributes.Wrecked) then
			local owner = Contract.GetCarOwner(car)
			local body = car.PrimaryPart
			if owner and body then
				table.insert(list, { player = owner, car = car, body = body, velocity = body.AssemblyLinearVelocity })
			end
		end
	end
	return list
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

-- The real road surface at (x, z) close to height `nearY` (decks, ramps, viaduct).
local function ground(position: Vector3): Vector3?
	local ignore: { Instance } = {}
	for _, tag in { Contract.Tags.PlayerCar, Contract.Tags.TrafficCar, TAG } do
		for _, m in CollectionService:GetTagged(tag) do
			table.insert(ignore, m)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(position + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), groundParams)
	return hit and hit.Position or nil
end

-- ---------- scene pieces ----------
local function anchorAll(model: Instance)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
end

local function darken(model: Instance, amount: number)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and part.Material ~= Enum.Material.Glass then
			part.Color = part.Color:Lerp(Color3.fromRGB(18, 16, 14), amount)
		end
	end
end

local function carKind()
	local options = {}
	for _, kind in TRAFFIC.Types do
		if
			not kind.Hazard
			and kind.Size.Z <= 20
			and (not kind.NeedsSkin or CarBuilder.FindSkin({ "Traffic", kind.Skin }))
		then
			table.insert(options, kind)
		end
	end
	return options[random:NextInteger(1, #options)]
end

local function fireOn(part: BasePart, size: number)
	local fire = Instance.new("Fire")
	fire.Name = "AccidentFire"
	fire.Size = size
	fire.Heat = 14
	fire.Color = Color3.fromRGB(255, 120, 30)
	fire.SecondaryColor = Color3.fromRGB(255, 210, 60)
	fire.Parent = part
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(40, 40, 42)
	smoke.Opacity = 0.35
	smoke.Size = size * 1.4
	smoke.RiseVelocity = 9
	smoke.Parent = part
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 50)
	light.Brightness = 2.5
	light.Range = 26
	light.Shadows = false
	light.Parent = part
	local sound = Instance.new("Sound")
	sound.Name = "FireLoop"
	sound.SoundId = CFG.FireSound
	sound.Looped = true
	sound.Volume = 0.7
	sound.RollOffMinDistance = 15
	sound.RollOffMaxDistance = 160
	sound.Parent = part
	sound:Play()
end

-- A burning wreck at `cf` (on the road surface, facing anywhere).
local function wreck(cf: CFrame, parent: Instance)
	local kind = carKind()
	local paint = TRAFFIC.Colors[random:NextInteger(1, #TRAFFIC.Colors)]
	local model = CarBuilder.BuildTrafficCar(cf, kind.Size, paint, kind.Skin)
	model.Name = "Wreck"
	anchorAll(model)
	local tilt = cf * CFrame.Angles(math.rad(random:NextNumber(-3, 3)), 0, math.rad(random:NextNumber(-7, 7)))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			-- the whole car sits a little tipped (one tilt for every part)
			part.CFrame = tilt * cf:ToObjectSpace(part.CFrame)
			if part.Name == "Glass" then
				part.Transparency = 0.6
			end
		end
	end
	darken(model, random:NextNumber(0.45, 0.7))
	model:SetAttribute("LightsBroken", true)
	local body = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if body then
		fireOn(body :: BasePart, random:NextNumber(6, 9))
	end
	model.Parent = parent
	return model
end

local function debris(around: CFrame, parent: Instance, count: number)
	for _ = 1, count do
		local chunk = Instance.new("Part")
		chunk.Name = "Debris"
		chunk.CollisionGroup = "CarChassis" -- Shared/CollisionGroups: only the road. (A solid chunk stopped cars like a wall.)
		chunk.Size = Vector3.new(random:NextNumber(0.4, 1.6), random:NextNumber(0.1, 0.3), random:NextNumber(0.4, 1.8))
		chunk.Color = if random:NextNumber() < 0.5 then Color3.fromRGB(30, 30, 32) else Color3.fromRGB(80, 82, 86)
		chunk.Material = Enum.Material.Metal
		chunk.CFrame = around
			* CFrame.new(random:NextNumber(-12, 12), chunk.Size.Y / 2, random:NextNumber(-14, 14))
			* CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
		chunk.Anchored = true
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.Parent = parent
	end
end

local function cone(cf: CFrame, parent: Instance)
	local base = Instance.new("Part")
	base.Name = "Cone"
	base.Size = Vector3.new(1.6, 0.2, 1.6)
	base.Color = Color3.fromRGB(240, 100, 20)
	base.CFrame = cf * CFrame.new(0, 0.1, 0)
	local top = Instance.new("Part")
	top.Shape = Enum.PartType.Cylinder
	top.Size = Vector3.new(2.2, 0.9, 0.9)
	top.Color = Color3.fromRGB(245, 110, 25)
	top.CFrame = cf * CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(90))
	local stripe = Instance.new("Part")
	stripe.Shape = Enum.PartType.Cylinder
	stripe.Size = Vector3.new(0.35, 0.95, 0.95)
	stripe.Color = Color3.fromRGB(240, 240, 240)
	stripe.Material = Enum.Material.Neon
	stripe.CFrame = cf * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90))
	for _, p in { base, top, stripe } do
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Parent = parent
	end
end

local function flare(cf: CFrame, parent: Instance)
	local stick = Instance.new("Part")
	stick.Name = "Flare"
	stick.Size = Vector3.new(0.25, 0.25, 1)
	stick.Color = Color3.fromRGB(255, 40, 30)
	stick.Material = Enum.Material.Neon
	stick.CFrame = cf * CFrame.new(0, 0.15, 0)
	stick.Anchored = true
	stick.CanCollide = false
	stick.CanQuery = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 50, 40)
	light.Range = 12
	light.Brightness = 2
	light.Parent = stick
	stick.Parent = parent
end

-- ---------- responders ----------
local function police(cf: CFrame, parent: Instance)
	if not PoliceCarBuilder then
		return
	end
	local ok, car = pcall(PoliceCarBuilder.Build, cf, {
		skin = "PoliceCruiser",
		color = Color3.fromRGB(235, 235, 235),
		tintSkin = false,
		driven = false,
		anchored = true,
		outfit = "County",
	})
	if not ok or not car then
		return
	end
	local model = car.model
	model.Name = "AccidentPolice"
	model:SetAttribute("Roadblock", true) -- parked: steady headlights, no siren, traffic doesn't yield
	model:SetAttribute("Accident", true)
	pcall(PoliceCarBuilder.ApplyLivery, model, "County Police", random:NextInteger(11, 89))
	anchorAll(model)
	model.Parent = parent
end

local function ambulance(cf: CFrame, parent: Instance)
	local size = Vector3.new(7.6, 4, 18)
	if not CarBuilder.FindSkin({ "Traffic", "Ambulance" }) then
		return
	end
	local model = CarBuilder.BuildTrafficCar(cf, size, Color3.fromRGB(240, 240, 236), "Ambulance")
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if part.Name == "Cargo" then
				part.Color = Color3.fromRGB(240, 240, 236)
			elseif part.Name == "Stripe" then
				part.Color = Color3.fromRGB(210, 20, 20)
			end
		end
	end
	model.Name = "AccidentAmbulance"
	model:SetAttribute("Emergency", true) -- light bar flashes (Client/CarLights); no Siren attribute
	anchorAll(model)
	CollectionService:AddTag(model, VEHICLE_TAG)
	model.Parent = parent
end

-- ---------- a whole scene ----------
-- `frame`: on the road surface at the middle of the blocked lanes, facing the way traffic
-- drives. `lanes`: lateral offsets (studs, + = right) of the blocked lane centres from frame.
-- `shoulder`: lateral offset of the right shoulder. `wrecks`: existing CFrames for the two
-- wrecks (live crash) or nil to place them.
local function buildScene(
	frame: CFrame,
	lanes: { number },
	shoulder: number,
	attrs: { [string]: any },
	wrecks: { CFrame }?,
	withResponders: boolean
): Model
	local model = Instance.new("Model")
	model.Name = "Accident"
	for k, v in attrs do
		model:SetAttribute(k, v)
	end
	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Anchored = true
	anchor.CFrame = frame
	anchor.Parent = model
	model.PrimaryPart = anchor
	model.Parent = folder()
	-- the two burning cars
	local placed = wrecks or {}
	if not wrecks then
		local a = lanes[1]
		local b = lanes[#lanes]
		table.insert(placed, frame * CFrame.new(a, 0, -4) * CFrame.Angles(0, math.rad(random:NextNumber(25, 65)), 0))
		table.insert(placed, frame * CFrame.new(b, 0, 7) * CFrame.Angles(0, math.rad(random:NextNumber(-70, -20)), 0))
	end
	for _, cf in placed do
		wreck(cf, model)
	end
	debris(frame, model, 18)
	-- cones and flares upstream in each blocked lane
	for _, lateral in lanes do
		for k = 1, 3 do
			cone(frame * CFrame.new(lateral + (k - 2) * 3.5, 0, 34 + k * 5), model)
		end
		flare(frame * CFrame.new(lateral, 0, 56), model)
	end
	if withResponders then
		police(frame * CFrame.new(lanes[1], 0, 26) * CFrame.Angles(0, math.rad(random:NextNumber(-25, 25)), 0), model)
		ambulance(frame * CFrame.new(shoulder - 2, 0, -24), model)
	end
	CollectionService:AddTag(model, TAG)
	return model
end

-- Jump ramps (workspace.Nafis.JumpRamps) sit on the shoulders: never put a scene on one
-- (play test 2026-12-13 had the ambulance parked half inside a ramp).
local RAMP_CLEARANCE = 90
local rampParams = OverlapParams.new()
rampParams.FilterType = Enum.RaycastFilterType.Include
local function nearJumpRamp(position: Vector3): boolean
	local nafis = workspace:FindFirstChild("Nafis")
	local ramps = nafis and nafis:FindFirstChild("JumpRamps")
	if not ramps then
		return false
	end
	rampParams.FilterDescendantsInstances = { ramps }
	return #workspace:GetPartBoundsInRadius(position, RAMP_CLEARANCE, rampParams) > 0
end

local function register(model: Model)
	local now = os.clock()
	scenes[model] = {
		model = model,
		kind = model:GetAttribute("Kind") or "Beltway",
		pos = model:GetPivot().Position,
		born = now,
		lastNear = now,
	}
end

local function count(): number
	local n = 0
	for _ in scenes do
		n += 1
	end
	return n
end

-- ---------- beltway placement ----------
local ROAD = Highway.GetRoadWidth()
local HALF = ROAD / 2 + Highway.ShoulderWidth

-- Which carriageway (south?) the position is on, or nil when off the beltway.
local function carriageway(position: Vector3): (number?, boolean?, number?)
	local along, lateral = Highway.Locate(position)
	if math.abs(lateral) <= HALF then
		return along, false, lateral
	end
	local south = Highway.GetSouthboundOffset()
	if math.abs(lateral - south) <= HALF then
		return along, true, lateral
	end
	return nil
end

local function laneLateral(lane: number, south: boolean): number
	if south then
		return Highway.GetSouthboundOffset() + ROAD / 2 - (lane - 0.5) * Highway.LaneWidth
	end
	return (lane - 0.5) * Highway.LaneWidth - ROAD / 2
end

-- Lane number (1 = the driver's left) from a lateral offset on either carriageway.
local function laneOf(lateral: number, south: boolean): number
	local fromLeft = if south then Highway.GetSouthboundOffset() + ROAD / 2 - lateral else lateral + ROAD / 2
	return math.clamp(math.floor(fromLeft / Highway.LaneWidth) + 1, 1, Highway.LaneCount)
end

local function beltwayScene(
	along: number,
	south: boolean,
	wrecks: { CFrame }?,
	lanePick: { number }?,
	responders: boolean
): Model?
	if MapPlan.NearExit(along, CFG.ExitMargin) then
		return nil
	end
	-- one lane, or two side by side
	local lanes = lanePick
	if not lanes then
		local first = random:NextInteger(1, Highway.LaneCount)
		lanes = { first }
		if random:NextNumber() < 0.6 then
			local second = if first == Highway.LaneCount then first - 1 else first + 1
			table.insert(lanes, second)
			table.sort(lanes)
		end
	end
	local lanesList = lanes :: { number }
	local mid = 0
	for _, lane in lanesList do
		mid += laneLateral(lane, south)
	end
	mid /= #lanesList
	local facing = if south then -Highway.DirectionAt(along) else Highway.DirectionAt(along)
	local centre = Highway.Point(along, mid)
	local surface = ground(centre) or centre
	if not wrecks and nearJumpRamp(surface) then
		return nil -- a live crash stays where it happened; a placed scene moves on
	end
	local frame = CFrame.lookAt(surface, surface + facing)
	-- lateral offsets relative to frame (+ = traffic's right)
	local rightSign = if south then -1 else 1
	local offsets = {}
	for _, lane in lanesList do
		table.insert(offsets, (laneLateral(lane, south) - mid) * rightSign)
	end
	local roadRightEdge = if south then Highway.GetSouthboundOffset() - ROAD / 2 else ROAD / 2
	local shoulder = (roadRightEdge - mid) * rightSign + Highway.ShoulderWidth * 0.5
	local laneText = {}
	for _, lane in lanesList do
		table.insert(laneText, tostring(lane))
	end
	local model = buildScene(frame, offsets, shoulder, {
		Kind = "Beltway",
		Along = along,
		South = south,
		Lanes = table.concat(laneText, ","),
		Warn = responders,
		Owner = "Nafis",
	}, wrecks, responders)
	register(model)
	return model
end

-- ---------- freeway placement (Abdur's MapPlan: world X = x, world Z = -a) ----------
local freeways: { { Vector3 } }? = nil
local function freewayLines(): { { Vector3 } }
	if freeways then
		return freeways
	end
	local list = {}
	local ok, plan = pcall(MapPlan.Get)
	if ok and plan then
		for _, road in plan.roads do
			if road.kind == "freeway" then
				local pts = {}
				for _, p in road.line do
					table.insert(pts, Vector3.new(p[1], 0, -p[2]))
				end
				if road.closed and #pts > 1 then
					table.insert(pts, pts[1])
				end
				table.insert(list, pts)
			end
		end
	end
	freeways = list
	return list
end

local function nearInterchange(position: Vector3): boolean
	local ok, plan = pcall(MapPlan.Get)
	if not ok or not plan then
		return true
	end
	for _, p in plan.interchanges do
		if
			(Vector3.new(p[1], 0, -p[2]) - Vector3.new(position.X, 0, position.Z)).Magnitude < MapPlan.InterchangeZone
		then
			return true
		end
	end
	return false
end

-- The freeway under `position` (within 40 studs of its centre line): the line and where on it.
local function onFreeway(position: Vector3): ({ Vector3 }?, number?, number?)
	local flat = Vector3.new(position.X, 0, position.Z)
	for _, line in freewayLines() do
		for i = 1, #line - 1 do
			local a, b = line[i], line[i + 1]
			local ab = b - a
			local len = ab.Magnitude
			if len > 0 then
				local t = math.clamp((flat - a):Dot(ab) / (len * len), 0, 1)
				if (a + ab * t - flat).Magnitude < 40 then
					return line, i, t
				end
			end
		end
	end
	return nil
end

-- Walk `distance` along the line from segment i at t, in direction `dir` (+1 / -1).
local function walk(line: { Vector3 }, i: number, t: number, dir: number, distance: number): (Vector3?, Vector3?)
	local seg, pos = i, line[i]:Lerp(line[i + 1], t)
	local left = distance
	while true do
		local target = if dir > 0 then line[seg + 1] else line[seg]
		local step = (target - pos).Magnitude
		if step >= left then
			local unit = (target - pos).Unit
			return pos + unit * left, unit
		end
		left -= step
		pos = target
		seg += dir
		if seg < 1 or seg >= #line then
			return nil
		end
	end
end

-- Would a scene here appear right in front of somebody?
local function inView(position: Vector3): boolean
	for _, d in drivers() do
		if (d.body.Position - position).Magnitude < 800 then
			return true
		end
	end
	return false
end

local function freewayScene(driver: Driver): Model?
	local line, i, t = onFreeway(driver.body.Position)
	if not line or not i or not t then
		return nil
	end
	local segDir = (line[i + 1] - line[i]).Unit
	local dir = if driver.velocity:Dot(segDir) >= 0 then 1 else -1
	local point, forward = walk(line, i, t, dir, random:NextNumber(CFG.AheadMin, CFG.AheadMax))
	if not point or not forward or nearInterchange(point) or inView(point) then
		return nil
	end
	local right = forward:Cross(Vector3.yAxis).Unit
	local probe = ground(point + right * 14 + Vector3.new(0, driver.body.Position.Y, 0))
	if not probe or nearJumpRamp(probe) then
		return nil
	end
	local frame = CFrame.lookAt(probe, probe + forward)
	local twoLanes = random:NextNumber() < 0.5
	local offsets = if twoLanes then { -7, 7 } else { if random:NextNumber() < 0.5 then -7 else 7 }
	local model = buildScene(frame, offsets, 18, {
		Kind = "Freeway",
		Position = probe,
		Forward = forward,
		Warn = true,
		Owner = "Nafis",
	}, nil, true)
	register(model)
	return model
end

-- ---------- live crash (beltway) ----------
local function liveCrash(driver: Driver): boolean
	local along, south = carriageway(driver.body.Position)
	if not along or south == nil then
		return false
	end
	local sign = if south then -1 else 1
	-- two traffic cars side by side just ahead, same carriageway
	local candidates = {}
	for _, model in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
		local root = model:IsA("Model") and model.PrimaryPart
		if
			root
			and not model:GetAttribute("City")
			and not model:GetAttribute("Emergency")
			and not model:GetAttribute(Contract.Attributes.Wrecked)
		then
			local a, s, lateral = carriageway(root.Position)
			if a and s == south then
				local ahead = Highway.Delta(along, a) * sign
				if ahead > CFG.LiveAheadMin and ahead < CFG.LiveAheadMax then
					-- where it will be when the warning has been up for LiveWarn seconds
					local later = a + root.AssemblyLinearVelocity:Dot(Highway.DirectionAt(a)) * CFG.LiveWarn
					table.insert(
						candidates,
						{ model = model, root = root, along = a, later = later, lateral = lateral :: number }
					)
				end
			end
		end
	end
	for _, c1 in candidates do
		for _, c2 in candidates do
			local gap = math.abs(c1.lateral - c2.lateral)
			if
				c1 ~= c2
				and gap > Highway.LaneWidth * 0.6
				and gap < Highway.LaneWidth * 1.5
				and math.abs(Highway.Delta(c1.later, c2.later)) < 25
			then
				if MapPlan.NearExit(c1.along, CFG.ExitMargin) then
					return false
				end
				-- The warning first (Client/AccidentWarning), the crash a few seconds later.
				local soon = Instance.new("Configuration")
				soon.Name = "AccidentSoon"
				soon:SetAttribute("Kind", "Beltway")
				soon:SetAttribute("Along", Highway.Wrap(c1.later))
				soon:SetAttribute("South", south)
				soon:SetAttribute("Warn", true)
				CollectionService:AddTag(soon, "AccidentSoon")
				soon.Parent = folder()
				task.wait(CFG.LiveWarn)
				Debris:AddItem(soon, 6)
				for _, c in { c1, c2 } do
					if not c.root.Parent or not c.model.Parent or c.model:GetAttribute(Contract.Attributes.Wrecked) then
						soon:Destroy()
						return false
					end
				end
				if
					MapPlan.NearExit(Highway.Locate(c1.root.Position), CFG.ExitMargin)
					or (c1.root.Position - c2.root.Position).Magnitude > CFG.LiveMaxGap
				then
					soon:Destroy()
					return false
				end
				-- swerve into each other
				local across = (c2.root.Position - c1.root.Position)
				across = Vector3.new(across.X, 0, across.Z).Unit
				local v1 = c1.root.AssemblyLinearVelocity
				local v2 = c2.root.AssemblyLinearVelocity
				Contract.WreckCar(c1.model, v1 * 0.6 + across * 45)
				Contract.WreckCar(c2.model, v2 * 0.6 - across * 45)
				local lane1 = laneOf(c1.lateral, south :: boolean)
				task.delay(4.5, function()
					-- where they ended up becomes the scene (the physics wrecks are swapped for it)
					local spots = {}
					for _, c in { c1, c2 } do
						if c.model.Parent and c.root.Parent then
							local p = c.root.Position
							local look = c.root.CFrame.LookVector
							local flat = Vector3.new(look.X, 0, look.Z)
							local surface = ground(p) or p
							table.insert(
								spots,
								CFrame.lookAt(surface, surface + (if flat.Magnitude > 0.1 then flat else Vector3.zAxis))
							)
							c.model:Destroy()
						end
					end
					if #spots == 0 then
						return
					end
					local at = Highway.Locate(spots[1].Position)
					local lanes = { math.clamp(lane1, 1, Highway.LaneCount) }
					local scene = beltwayScene(at, south :: boolean, spots, lanes, false)
					if not scene then
						return
					end
					scene:SetAttribute("Warn", true)
					soon:Destroy()
					-- responders turn up once nobody is right on top of it (or after a while anyway)
					task.spawn(function()
						local waited = 0
						while scene.Parent and waited < CFG.ResponderDelay * 3 do
							task.wait(2)
							waited += 2
							local close = false
							for _, d in drivers() do
								if (d.body.Position - scene:GetPivot().Position).Magnitude < 260 then
									close = true
								end
							end
							if waited >= CFG.ResponderDelay and not close then
								break
							end
						end
						if not scene.Parent then
							return
						end
						local frame = scene:GetPivot()
						local roadRightEdge = if south then Highway.GetSouthboundOffset() - ROAD / 2 else ROAD / 2
						local _, lateral = Highway.Locate(frame.Position)
						local rightSign = if south then -1 else 1
						local shoulder = (roadRightEdge - lateral) * rightSign + Highway.ShoulderWidth * 0.5
						police(
							frame * CFrame.new(0, 0, 26) * CFrame.Angles(0, math.rad(random:NextNumber(-20, 20)), 0),
							scene
						)
						ambulance(frame * CFrame.new(shoulder - 2, 0, -24), scene)
					end)
				end)
				return true
			end
		end
	end
	return false
end

-- ---------- the loop ----------
local function roll(driver: Driver, now: number)
	if count() >= CFG.MaxScenes then
		return
	end
	local along, south = carriageway(driver.body.Position)
	local made = false
	if along and south ~= nil then
		if random:NextNumber() < CFG.LiveShare then
			made = liveCrash(driver)
		end
		if not made then
			local sign = if south then -1 else 1
			local dist = random:NextNumber(CFG.AheadMin, CFG.AheadMax)
			local where = Highway.Wrap(along + sign * dist)
			made = not inView(Highway.Point(where, if south then Highway.GetSouthboundOffset() else 0))
				and beltwayScene(where, south, nil, nil, true) ~= nil
		end
	else
		made = freewayScene(driver) ~= nil
	end
	if made then
		cooldownUntil[driver.player] = now + CFG.PlayerCooldown
	end
end

local function cleanup(now: number)
	local list = drivers()
	for model, scene in scenes do
		if not model.Parent then
			scenes[model] = nil
			continue
		end
		local near = false
		for _, d in list do
			if (d.body.Position - scene.pos).Magnitude < CFG.ClearRange then
				near = true
				break
			end
		end
		if near then
			scene.lastNear = now
		end
		local old = now - scene.born > CFG.Lifetime
		local forgotten = now - scene.lastNear > 25
		if forgotten or (old and not near) then
			scenes[model] = nil
			model:Destroy()
		end
	end
end

-- Nitro goes through these cars too (Nafis 2026-12-24: "any car"). Same rules and numbers as traffic in
-- Abdur's Server/NitroDemolition, which only knows cars that drive.
local BLAST_SPEED = Units.MphToStudsPerSecond(55)
local function blastThrough(body: BasePart, target: Model)
	local velocity = body.AssemblyLinearVelocity
	local side = if (target:GetPivot().Position - body.Position):Dot(body.CFrame.RightVector) >= 0 then 1 else -1
	local size = BlastMath.Of(target)
	pcall(
		Contract.WreckCar,
		target,
		velocity * 1.1
			+ body.CFrame.RightVector * side * velocity.Magnitude * 0.35
			+ Vector3.new(0, velocity.Magnitude * 0.45 + 40, 0)
	)
	for _, part in target:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup, part.CanQuery, part.CanTouch = "CarChassis", false, false
		end
	end
	local explosion = Instance.new("Explosion")
	explosion.Position, explosion.BlastRadius, explosion.BlastPressure = target:GetPivot().Position, 0, 0
	explosion.DestroyJointRadiusPercent, explosion.ExplosionType = 0, Enum.ExplosionType.NoCraters
	explosion:SetAttribute(BlastMath.Attribute, size)
	explosion.Parent = workspace
end
task.spawn(function()
	while true do
		task.wait(1 / 30)
		if next(scenes) == nil then
			task.wait(0.5)
			continue
		end
		for _, d in drivers() do
			local car = d.body:FindFirstAncestorOfClass("Model")
			local speed = d.body.AssemblyLinearVelocity:Dot(d.body.CFrame.LookVector)
			if not car or car:GetAttribute("AbdurBoosting") ~= true or speed < BLAST_SPEED then
				continue
			end
			local reach = 12 + math.clamp(speed * 0.28, 14, 110)
			for scene in scenes do
				if not scene.Parent or (scene:GetPivot().Position - d.body.Position).Magnitude > 260 then
					continue
				end
				for _, target in scene:GetChildren() do
					if target:IsA("Model") and not target:GetAttribute(Contract.Attributes.Wrecked) and target.Name ~= "Cone" then
						local at = d.body.CFrame:PointToObjectSpace(target:GetPivot().Position)
						if at.Z < 6 and at.Z > -reach and math.abs(at.X) < 11 and math.abs(at.Y) < 12 then
							blastThrough(d.body, target)
						end
					end
				end
			end
		end
	end
end)

-- Studio / tests: ServerStorage hook to force a scene ahead of a player now.
local hook = Instance.new("BindableFunction")
hook.Name = "NafisAccidentHook"
hook.OnInvoke = function(player: Player, mode: string?)
	for _, d in drivers() do
		if d.player == player then
			if mode == "live" then
				return liveCrash(d)
			end
			local along, south = carriageway(d.body.Position)
			if along and south ~= nil then
				local sign = if south then -1 else 1
				local scene = beltwayScene(
					Highway.Wrap(along + sign * (if mode == "near" then 260 else CFG.AheadMin)),
					south,
					nil,
					nil,
					true
				)
				return scene ~= nil
			end
			return freewayScene(d) ~= nil
		end
	end
	return false
end
hook.Parent = game:GetService("ServerStorage")

task.spawn(function()
	local minSpeed = Units.MphToStudsPerSecond(CFG.MinPlayerMph)
	while true do
		task.wait(2)
		local now = os.clock()
		cleanup(now)
		for _, d in drivers() do
			local due = nextRoll[d.player] or (now + CFG.CheckEvery)
			nextRoll[d.player] = due
			if now >= due then
				nextRoll[d.player] = now + CFG.CheckEvery
				if
					now >= (cooldownUntil[d.player] or 0)
					and d.velocity.Magnitude >= minSpeed
					and random:NextNumber() < CFG.Chance
				then
					-- (spawned: a live crash waits for its warning)
					task.spawn(function()
						local ok, err = pcall(roll, d, now)
						if not ok then
							warn("[Accidents] " .. tostring(err))
						end
					end)
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	nextRoll[player] = nil
	cooldownUntil[player] = nil
end)
