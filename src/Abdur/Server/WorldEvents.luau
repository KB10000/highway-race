--!strict
-- World events (Abdur 2026-12-29: "interactive world events"): one at a time, every few minutes,
-- for everybody in the server. Driving there is all it takes to join; nothing is held or pressed.
--   Supply drop  a crate comes down by parachute; the first car to touch it gets the cash, and cops.
--   Street race  drive into the start zone; checkpoints on real roads, paid by place. Computer
--                drivers fill the field when few players come.
-- Workspace attributes AbdurEventAt / AbdurEventName: the marker on everybody's map (Nafis's MapGui).
-- Remote Abdur_WorldEvent: Client/WorldEvents draws. Numbers: Shared/EventMath.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local EventMath = require(AbdurShared:WaitForChild("EventMath"))
local PoliceMath = require(AbdurShared:WaitForChild("PoliceMath"))
local PoliceConfig = require(AbdurShared:WaitForChild("Config")).Police
local CarBuilder = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarBuilder"))
local CarConfig = require(ReplicatedStorage.Nafis:WaitForChild("CarConfig"))
local SafeZones = require(ReplicatedStorage.Nafis:WaitForChild("SafeZones"))
local CityPursuit = require(script.Parent.CityPursuit)
local Police = require(script.Parent.Police)
local PursuitGraph = require(script.Parent.PursuitGraph)

local FLAT = Vector3.new(1, 0, 1)
local toStuds = Contract.Units.MphToStudsPerSecond

local WorldEvents = {}
local random = Random.new()
local remote: RemoteEvent
local folder: Folder
local running = false

local function carOf(player: Player): (Model?, BasePart?)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body or player:GetAttribute("InMenu") or car:GetAttribute(Contract.Attributes.Wrecked) then
		return nil, nil
	end
	return car, body
end

local function mark(at: Vector3?, name: string?)
	workspace:SetAttribute("AbdurEventAt", at)
	workspace:SetAttribute("AbdurEventName", name)
end

-- An open road spot `near` some player: road level position and the way the road runs.
local function findSpot(near: { number }): (Vector3?, Vector3?)
	local drivers: { BasePart } = {}
	for _, player in Players:GetPlayers() do
		local _, body = carOf(player)
		if body then
			table.insert(drivers, body)
		end
	end
	if #drivers == 0 then
		return nil, nil
	end
	for _ = 1, 25 do
		local from = drivers[random:NextInteger(1, #drivers)].Position
		local point, facing = PursuitGraph.SpawnPoint(Vector3.new(from.X, 2, from.Z), near[1], near[2])
		if point and facing then
			local road = PursuitGraph.Nearest(point + Vector3.new(0, 2, 0), 40)
			-- Between two junctions, not in one.
			local clear = road and (road.room or 0) > road.width / 2 + 45
			if road and clear and road.y < 3 and not SafeZones.IsSafe(road.point) then
				local at = road.point + Vector3.new(0, road.y + 0.6, 0)
				-- (Nothing overhead: the crate comes from the sky.)
				if not workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, 150, 0)) then
					return at, facing
				end
			end
		end
	end
	return nil, nil
end

------------------------------------------------------------------------------------------------
-- Supply drop

local function part(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, root: BasePart?, model: Model): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CFrame = if root then root.CFrame * offset else offset
	p.Anchored = root == nil
	if root then
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, p
		weld.Parent = p
	end
	p.Parent = model
	return p
end

local WOOD, STEEL = Color3.fromRGB(124, 98, 66), Color3.fromRGB(46, 48, 52)
local STRAP, OLIVE, CANVAS = Color3.fromRGB(34, 36, 40), Color3.fromRGB(92, 98, 74), Color3.fromRGB(206, 200, 182)

local function buildCrate(at: CFrame): (Model, BasePart, Model)
	local crate = Instance.new("Model")
	crate.Name = "SupplyCrate"
	local box = part(Vector3.new(6.6, 4.6, 6.6), at, WOOD, Enum.Material.WoodPlanks, nil, crate)
	box.Name = "Box"
	crate.PrimaryPart = box
	-- Steel frame along every edge, two skids below and two straps over the top.
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			part(Vector3.new(0.6, 5, 0.6), CFrame.new(x * 3.2, 0, z * 3.2), STEEL, Enum.Material.Metal, box, crate)
		end
		for _, y in { -1, 1 } do
			part(Vector3.new(5.8, 0.6, 0.6), CFrame.new(0, y * 2.2, x * 3.2), STEEL, Enum.Material.Metal, box, crate)
			part(Vector3.new(0.6, 0.6, 5.8), CFrame.new(x * 3.2, y * 2.2, 0), STEEL, Enum.Material.Metal, box, crate)
		end
		part(Vector3.new(0.9, 0.5, 7), CFrame.new(x * 1.8, -2.55, 0), WOOD:Lerp(STEEL, 0.4), Enum.Material.Wood, box, crate)
		part(Vector3.new(0.5, 4.74, 6.74), CFrame.new(x * 1.5, 0, 0), STRAP, Enum.Material.Fabric, box, crate)
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 226, 180), 22, 1.4
	glow.Parent = box
	-- The parachute: eight panels in two colours round a middle, with its lines.
	local chute = Instance.new("Model")
	chute.Name = "Parachute"
	for i = 1, 8 do
		local turn = CFrame.new(0, 17, 0) * CFrame.Angles(0, math.rad(i * 45), 0)
		local color = if i % 2 == 0 then OLIVE else CANVAS
		part(Vector3.new(6.4, 0.35, 7), turn * CFrame.new(0, 0.6, -3.4) * CFrame.Angles(math.rad(-14), 0, 0), color, Enum.Material.Fabric, box, chute)
		part(Vector3.new(8.6, 0.35, 5), turn * CFrame.new(0, -2.2, -8.4) * CFrame.Angles(math.rad(-44), 0, 0), color, Enum.Material.Fabric, box, chute)
		local rim, hook = Vector3.new(0, 13, -10), Vector3.new(0, 2.6, -2)
		local lineAt = CFrame.Angles(0, math.rad(i * 45), 0) * CFrame.lookAt((rim + hook) / 2, rim)
		part(Vector3.new(0.12, 0.12, (rim - hook).Magnitude), lineAt, STRAP, Enum.Material.Fabric, box, chute)
	end
	chute.Parent = crate
	crate.Parent = folder
	return crate, box, chute
end

local function supplyDrop(at: Vector3)
	local cfg = EventMath.Drop
	mark(at, "SUPPLY DROP")
	remote:FireAllClients("Drop", { at = at, land = cfg.Fall })
	local ground = CFrame.new(at + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, random:NextNumber(0, 6), 0)
	local crate, box, chute = buildCrate(ground + Vector3.new(0, 150, 0))
	TweenService:Create(box, TweenInfo.new(cfg.Fall, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = ground }):Play()
	local endsAt = os.clock() + cfg.Fall + cfg.Life
	local landed = false
	local winner: Player? = nil
	while os.clock() < endsAt and not winner do
		task.wait(0.1)
		if not landed and os.clock() > endsAt - cfg.Life then
			landed = true
			chute:Destroy()
		end
		local nearest = cfg.Range
		for _, player in Players:GetPlayers() do
			local _, body = carOf(player)
			if body and math.abs(body.Position.Y - box.Position.Y) < 7 then
				local gap = ((body.Position - box.Position) * FLAT).Magnitude
				if gap < nearest then
					nearest, winner = gap, player
				end
			end
		end
	end
	mark(nil, nil)
	crate:Destroy()
	if winner then
		Contract.AwardCash(winner, cfg.Pay, "earned")
		Police.SetStars(winner, math.max(Police.GetStars(winner), cfg.Stars))
	end
	remote:FireAllClients("DropOver", { at = at, name = winner and winner.DisplayName, id = winner and winner.UserId, pay = cfg.Pay })
end

------------------------------------------------------------------------------------------------
-- Street race

type Racer = {
	name: string,
	player: Player?,
	model: Model?, -- computer drivers
	body: BasePart?,
	steer: PoliceMath.SteerState?,
	drive: LinearVelocity?,
	align: AlignOrientation?,
	gate: number, -- gates passed
	left: number, -- studs to the next one
	place: number?, -- finished
	gone: number, -- seconds without a car
	pace: number,
	stuck: number, -- seconds standing still; below 0 it backs up
}

local RIVALS = { "Rico", "Vex", "Nadia", "Kaz", "Dre", "Mila" }
local RIVAL_CARS = { "BmvM3", "NissonGTX", "Stallion", "AvdiR8" } -- light models from the garage

-- Traffic cars look for their model among the traffic models, so a race car is lent to them there.
local function lend(id: string): string?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local nafis = assets and assets:FindFirstChild("Nafis")
	local cars, traffic = nafis and nafis:FindFirstChild("Vehicles"), nafis and nafis:FindFirstChild("Traffic")
	local car = cars and cars:FindFirstChild(id)
	if not car or not traffic then
		return nil
	end
	local name = "Race_" .. id
	if not traffic:FindFirstChild(name) then
		local copy = car:Clone()
		copy.Name = name
		copy.Parent = traffic
	end
	return name
end

local function buildRival(at: Vector3, facing: Vector3, name: string): Racer?
	local color = Color3.fromHSV(random:NextNumber(), 0.75, 0.85)
	local id = table.remove(RIVAL_CARS, random:NextInteger(1, #RIVAL_CARS - 1)) :: string
	table.insert(RIVAL_CARS, id) -- (last in the list: never picked twice in a row)
	local size = CarConfig.GetVehicle(id).Size
	local ok, model = pcall(CarBuilder.BuildTrafficCar, CFrame.lookAt(at, at + facing), size, color, lend(id))
	local body = ok and model and model.PrimaryPart
	if not body then
		return nil
	end
	local car = model :: Model
	car.Name = "RaceRival"
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
		elseif d:IsA("LinearVelocity") or d:IsA("AlignOrientation") then
			d:Destroy()
		end
	end
	local centre = Instance.new("Attachment")
	centre.Parent = body
	local drive = Instance.new("LinearVelocity")
	drive.Attachment0 = centre
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	drive.PrimaryTangentAxis, drive.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
	drive.ForceLimitsEnabled = true
	drive.MaxForce = 100000
	drive.Parent = body
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = centre
	align.AlignType = Enum.AlignType.PrimaryAxisParallel
	align.MaxTorque = 400000
	align.Responsiveness = 30
	align.AlignType = Enum.AlignType.AllAxes
	align.CFrame = CFrame.lookAt(Vector3.zero, facing)
	align.Parent = body
	car.Parent = folder
	pcall(body.SetNetworkOwner, body, nil)
	return {
		name = name,
		model = car,
		body = body,
		steer = { yaw = math.atan2(facing.X, facing.Z), speed = 0, yawRate = 0 },
		drive = drive,
		align = align,
		gate = 0,
		left = 0,
		gone = 0,
		pace = random:NextNumber(0.92, 1.06),
		stuck = 0,
	}
end

local function driveRival(racer: Racer, gates: { Vector3 }, lead: number, dt: number)
	local model, body, state = racer.model, racer.body, racer.steer
	if not model or not body or not body.Parent or not state or model:GetAttribute(Contract.Attributes.Wrecked) then
		return
	end
	local goal = gates[math.min(racer.gate + 1, #gates)]
	local position = body.Position
	local speed = math.max(state.speed, 0)
	local aim = CityPursuit.RouteAim(model, position, goal, math.max(32, speed * 0.42), os.clock()) or goal
	local way = (aim - position) * FLAT
	if way.Magnitude < 1 then
		way = body.CFrame.LookVector * FLAT
	end
	-- They wait a little for whoever is behind and push when they are.
	local top = toStuds(EventMath.Race.Mph) * racer.pace * math.clamp(1 + lead / 2500, 0.8, 1.25)
	top = math.min(top, CityPursuit.BendSpeed(model, position, math.max(speed, 40)))
	local want = CityPursuit.Avoid(body, way.Unit * top, 110)
	PoliceMath.steer(PoliceConfig.Steer, state, want.X, want.Z, dt)
	local heading = Vector3.new(math.sin(state.yaw), 0, math.cos(state.yaw))
	local velocity = CityPursuit.StopAtWalls(body, heading * state.speed, dt)
	if racer.stuck < 0 then
		racer.stuck = math.min(racer.stuck + dt, 0)
		velocity = CityPursuit.StopAtWalls(body, heading * -26, dt)
	else
		local still = (body.AssemblyLinearVelocity * FLAT).Magnitude < 5
		racer.stuck = if still then racer.stuck + dt else 0
		if racer.stuck > 4 then
			racer.stuck = -1.4
			state.speed = 0
		end
	end;
	(racer.drive :: LinearVelocity).PlaneVelocity = Vector2.new(velocity.X, velocity.Z);
	(racer.align :: AlignOrientation).CFrame = CFrame.lookAt(Vector3.zero, heading)
end

local function streetRace(start: Vector3, facing: Vector3)
	local cfg = EventMath.Race
	-- The course: by road to a few places round the map, one after the other.
	local gates: { Vector3 }, ways: { Vector3 }, wide: { number } = {}, {}, {}
	local gap = cfg.Gap
	local line: { { number } } = {}
	local stops = { start }
	for _ = 1, 40 do
		if #stops > cfg.Legs then
			break
		end
		local from = stops[#stops]
		local goal = PursuitGraph.SpawnPoint(Vector3.new(from.X, 2, from.Z), cfg.Leg[1], cfg.Leg[2])
		local fresh = goal ~= nil
		for _, stop in stops do -- on round the map, not back to where it came from
			fresh = fresh and (((goal :: Vector3) - stop) * FLAT).Magnitude > cfg.Leg[1] * 0.75
		end
		local route = fresh and PursuitGraph.Route(from + Vector3.new(0, 2, 0), (goal :: Vector3) + Vector3.new(0, 2, 0), 200)
		if route then
			table.insert(stops, goal :: Vector3)
			for _, p in route do
				table.insert(line, { p.X, p.Z })
			end
		end
	end
	if #stops <= cfg.Legs then
		return false
	end
	local function road(x: number, z: number): PursuitGraph.Hit?
		return PursuitGraph.Nearest(Vector3.new(x, 2, z), 60)
	end
	local found, step = EventMath.gates(line, cfg.Gap, cfg.Gates[1], cfg.Gates[2], function(x, z)
		local hit = road(x, z)
		return hit ~= nil and hit.kind ~= "ramp" and (hit.room or 0) > hit.width / 2 + 45
	end)
	gap = step
	for _, g in found do
		local hit = road(g[1], g[2])
		local way = Vector3.new(g[3], 0, g[4])
		if hit then
			way = if hit.direction:Dot(way) < 0 then -hit.direction else hit.direction
		end
		table.insert(gates, if hit then hit.point + Vector3.new(0, hit.y + 0.6, 0) else Vector3.new(g[1], 0.6, g[2]))
		table.insert(ways, way)
		table.insert(wide, if hit then hit.width else 40)
	end
	local first = (gates[1] - start) * FLAT
	if first:Dot(facing) < 0 then
		facing = -facing
	end
	mark(start, "STREET RACE")
	remote:FireAllClients("RaceOpen", {
		at = start,
		way = facing,
		wide = (road(start.X, start.Z) or { width = 40 }).width,
		seconds = cfg.Join,
	})
	local function inside(): { Player }
		local list = {}
		for _, player in Players:GetPlayers() do
			local _, body = carOf(player)
			local busy = player:GetAttribute("AbdurQuest") or player:GetAttribute("AbdurJobTarget")
			if body and not busy and ((body.Position - start) * FLAT).Magnitude < cfg.Zone and math.abs(body.Position.Y - start.Y) < 12 then
				table.insert(list, player)
			end
		end
		return list
	end
	-- The clock starts when the first car is there; nobody for three minutes: called off.
	local waited = os.clock()
	while #inside() == 0 do
		task.wait(0.5)
		if os.clock() - waited > 180 then
			mark(nil, nil)
			remote:FireAllClients("RaceOver", {})
			return true
		end
	end
	local right = facing:Cross(Vector3.yAxis)
	local racers: { Racer } = {}
	for i = 1, cfg.Field - 1 do
		local at = start - facing * (16 + 18 * (i // 3)) + right * (if i % 2 == 0 then 9 else -9)
		if #racers + 1 < cfg.Field then
			local rival = buildRival(at + Vector3.new(0, 1.6, 0), facing, table.remove(RIVALS, random:NextInteger(1, #RIVALS)) :: string)
			if rival then
				table.insert(racers, rival)
			end
		end
	end
	local function putBack()
		for _, racer in racers do
			if racer.model then
				table.insert(RIVALS, racer.name)
				CityPursuit.Forget(racer.model)
				Debris:AddItem(racer.model, 12)
			end
		end
	end
	for left = cfg.Join, 1, -1 do
		for _, player in inside() do
			remote:FireClient(player, "RaceCount", left)
		end
		task.wait(1)
	end
	local humans = 0
	for _, player in inside() do
		humans += 1
		player:SetAttribute("AbdurRace", true)
		table.insert(racers, 1, { name = player.DisplayName, player = player, gate = 0, left = 0, gone = 0, pace = 1, stuck = 0 })
	end
	-- Enough players: the computer drivers stay home.
	for i = #racers, 1, -1 do
		local racer = racers[i]
		if racer.model and (humans == 0 or #racers > math.max(cfg.Field, humans)) then
			table.insert(RIVALS, racer.name)
			racer.model:Destroy()
			table.remove(racers, i)
		end
	end
	mark(nil, nil)
	if humans == 0 then
		putBack()
		remote:FireAllClients("RaceOver", {})
		return true
	end
	remote:FireAllClients("RaceGo", { at = start })
	local finished = 0
	local startedAt = os.clock()
	local sent: { [Player]: string } = {}
	local sinceTick = 0
	local open = humans
	while open > 0 and os.clock() - startedAt < cfg.TimeOut do
		local dt = RunService.Heartbeat:Wait()
		sinceTick += dt
		local best = 0
		for _, racer in racers do
			if racer.player and not racer.place then
				best = math.max(best, racer.gate * gap - racer.left)
			end
		end
		for _, racer in racers do
			if racer.model and not racer.place then
				driveRival(racer, gates, best - (racer.gate * gap - racer.left), dt)
			elseif racer.model and racer.drive then
				racer.drive.PlaneVelocity *= 0.98
			end
		end
		if sinceTick < 0.1 then
			continue
		end
		for _, racer in racers do
			if racer.place or racer.gone >= 15 then
				continue
			end
			local body = racer.body
			if racer.player then
				local _, own = carOf(racer.player)
				body = own
				racer.gone = if own then 0 else racer.gone + sinceTick
				if racer.gone >= 15 or not racer.player.Parent then
					racer.gone = 15
					open -= 1
					if racer.player.Parent then
						racer.player:SetAttribute("AbdurRace", nil)
						racer.player:SetAttribute("AbdurJobTarget", nil)
						remote:FireClient(racer.player, "RaceResult", { place = 0 })
					end
					continue
				end
			end
			if not body then
				continue
			end
			local gate = gates[racer.gate + 1]
			racer.left = ((body.Position - gate) * FLAT).Magnitude
			if racer.left < cfg.Gate and math.abs(body.Position.Y - gate.Y) < 14 then
				racer.gate += 1
				if racer.gate >= #gates then
					finished += 1
					racer.place = finished
					local player = racer.player
					if player then
						open -= 1
						local pay = EventMath.pay(finished)
						if pay > 0 then
							Contract.AwardCash(player, pay, "earned")
						end
						player:SetAttribute("AbdurRace", nil)
						player:SetAttribute("AbdurJobTarget", nil)
						remote:FireClient(player, "RaceResult", { place = finished, pay = pay, time = os.clock() - startedAt })
					end
				else
					racer.left = ((body.Position - gates[racer.gate + 1]) * FLAT).Magnitude
				end
			end
		end
		sinceTick = 0
		for _, racer in racers do
			local player = racer.player
			if player and player.Parent and not racer.place and racer.gone < 15 then
				local place = EventMath.place(racer :: any, racers :: any)
				local key = `{racer.gate}/{place}`
				if sent[player] ~= key then
					sent[player] = key
					local gate = gates[racer.gate + 1]
					player:SetAttribute("AbdurJobTarget", Vector3.new(gate.X, 0, gate.Z))
					remote:FireClient(player, "RaceNext", {
						at = gate,
						way = ways[racer.gate + 1],
						wide = wide[racer.gate + 1],
						gate = racer.gate + 1,
						gates = #gates,
						place = place,
						field = #racers,
						startedAt = workspace:GetServerTimeNow() - (os.clock() - startedAt),
					})
				end
			end
		end
	end
	for _, racer in racers do
		local player = racer.player
		if player and player.Parent and not racer.place and racer.gone < 15 then
			player:SetAttribute("AbdurRace", nil)
			player:SetAttribute("AbdurJobTarget", nil)
			remote:FireClient(player, "RaceResult", { place = 0 })
		end
	end
	putBack()
	remote:FireAllClients("RaceOver", {})
	return true
end

------------------------------------------------------------------------------------------------

-- Runs one event now ("Drop" | "Race"); false when there is no place or driver for it.
function WorldEvents.Run(kind: string): boolean
	if running then
		return false
	end
	local cfg = if kind == "Race" then EventMath.Race else EventMath.Drop
	local at, facing = findSpot(cfg.Near)
	if not at or not facing then
		return false
	end
	running = true
	local ok, err = pcall(function()
		if kind == "Race" then
			streetRace(at, facing)
		else
			supplyDrop(at)
		end
	end)
	running = false
	if not ok then
		mark(nil, nil)
		warn(`[WorldEvents] {kind}: {err}`)
	end
	return ok
end

function WorldEvents.Start()
	remote = Instance.new("RemoteEvent")
	remote.Name = "Abdur_WorldEvent"
	remote.Parent = AbdurShared:WaitForChild("Remotes")
	folder = Instance.new("Folder")
	folder.Name = "WorldEvents"
	folder.Parent = workspace
	task.spawn(function()
		task.wait(EventMath.First)
		local kind = if random:NextNumber() < 0.5 then "Drop" else "Race"
		while true do
			if WorldEvents.Run(kind) then
				kind = if kind == "Drop" then "Race" else "Drop"
				task.wait(random:NextNumber(EventMath.Every[1], EventMath.Every[2]))
			else
				task.wait(20)
			end
		end
	end)
	if RunService:IsStudio() then
		-- Play-tests: ServerStorage.AbdurWorldEvent:Fire("Drop" | "Race")
		local hook = Instance.new("BindableEvent")
		hook.Name = "AbdurWorldEvent"
		hook.Event:Connect(WorldEvents.Run)
		hook.Parent = game:GetService("ServerStorage")
	end
end

return WorldEvents
