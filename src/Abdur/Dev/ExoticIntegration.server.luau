-- Project EXOTIC integration tests (Abdur 2026-12-13). Runs ONLY in the scratch test place built
-- from src/Abdur/Dev/exotic_test.project.json (never in the game: Dev is not in default.project).
-- Press Play; results print as "EXOTIC TEST ..." and land in workspace attribute ExoticTestReport.
-- Builds its own zones and stand-in cars (box hulls with the CarBuilder layout: Chassis + Hitbox +
-- Body + VehicleSeat + Drive/Turn movers), with a recording NafisAddDamage BindableEvent.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local ExoticConfig = require(ReplicatedStorage.Abdur.ExoticConfig)
local ExoticService = require(ServerScriptService.Exotic.ExoticService)

local results, passes, failures = {}, 0, 0
local function check(name: string, ok: boolean, detail: any?)
	if ok then
		passes += 1
	else
		failures += 1
	end
	local line = `{if ok then "PASS" else "FAIL"} {name}` .. (if detail ~= nil then ` ({detail})` else "")
	table.insert(results, line)
	print("EXOTIC TEST " .. line)
end

-- ---------------------------------------------------------------- world
local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = workspace
	return p
end
part({
	Name = "TestGround",
	Size = Vector3.new(2048, 2, 6000),
	Position = Vector3.new(0, -1, 0),
	Color = Color3.fromRGB(60, 62, 70),
})
local function zone(name: string, tag: string, size: Vector3, pos: Vector3, color: Color3)
	local z = part({
		Name = name,
		Size = size,
		Position = pos,
		Transparency = 0.85,
		CanCollide = false,
		CanQuery = false,
		Color = color,
	})
	CollectionService:AddTag(z, tag)
	return z
end
zone(
	"FlightZone",
	"ExoticFlightZone",
	Vector3.new(700, 600, 700),
	Vector3.new(-600, 300, 0),
	Color3.fromRGB(80, 200, 255)
)
zone("Arena", "ExoticArena", Vector3.new(300, 80, 300), Vector3.new(300, 40, -800), Color3.fromRGB(255, 80, 60))
zone(
	"PhaseCorridor",
	"ExoticPhaseCorridor",
	Vector3.new(60, 40, 4000),
	Vector3.new(400, 20, 600),
	Color3.fromRGB(160, 90, 255)
)
local ghostWall = part({
	Name = "PhaseableWall",
	Size = Vector3.new(60, 30, 4),
	Position = Vector3.new(400, 15, 1500),
	Color = Color3.fromRGB(150, 90, 255),
	Transparency = 0.4,
})
CollectionService:AddTag(ghostWall, "ExoticPhaseable")
local hardWall = part({
	Name = "SolidWall",
	Size = Vector3.new(60, 30, 4),
	Position = Vector3.new(400, 15, 2300),
	Color = Color3.fromRGB(230, 230, 230),
})
CollectionService:AddTag(hardWall, "Barrier")

local damage = {}
local addDamage = Instance.new("BindableEvent")
addDamage.Name = "NafisAddDamage"
addDamage.Event:Connect(function(player, amount)
	table.insert(damage, { player = player, amount = amount })
end)
addDamage.Parent = ServerStorage

-- ---------------------------------------------------------------- stand-in car
local function makeCar(player: Player, id: string, cf: CFrame, sit: boolean): Model
	local m = Instance.new("Model")
	m.Name = id
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = Vector3.new(8, 2, 18)
	chassis.Transparency = 1
	chassis.CFrame = cf
	chassis.Parent = m
	m.PrimaryPart = chassis
	local function welded(name: string, size: Vector3, offset: CFrame, color: Color3, collide: boolean)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf * offset
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = collide
		p.Massless = true
		p.Parent = m
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = chassis, p
		w.Parent = p
		return p
	end
	welded("Body", Vector3.new(8, 3, 18), CFrame.new(0, 1, 0), Color3.fromRGB(110, 60, 220), false)
	welded("Glass", Vector3.new(6, 1.6, 7), CFrame.new(0, 3.3, 1), Color3.fromRGB(20, 20, 30), false)
	welded("Hitbox", Vector3.new(6.4, 2.6, 17), CFrame.new(0, 0.8, 0), Color3.new(), false).Transparency = 1
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 1, 2)
	seat.CFrame = cf * CFrame.new(-1.4, 2.6, 1)
	seat.Transparency = 1
	seat.Massless = true
	seat.Parent = m
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = chassis, seat
	w.Parent = seat
	local att = Instance.new("Attachment")
	att.Parent = chassis
	local drive = Instance.new("LinearVelocity")
	drive.Name = "Drive"
	drive.Attachment0 = att
	drive.Enabled = false -- the client controller turns it on; here it stays off
	drive.Parent = chassis
	local turn = Instance.new("AngularVelocity")
	turn.Name = "Turn"
	turn.Attachment0 = att
	turn.Enabled = false
	turn.Parent = chassis
	m:SetAttribute("VehicleId", id)
	m:SetAttribute(Contract.Attributes.OwnerUserId, player.UserId)
	m.Parent = workspace
	CollectionService:AddTag(m, Contract.Tags.PlayerCar)
	if sit then
		-- lihfolk-ignore: findfirstchild-chain (run() waits for the Humanoid first)
		local hum = (player.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
		seat:Sit(hum)
	end
	task.wait(0.3)
	return m
end

local function act(player: Player, action: string, payload: any?)
	ExoticService._onAction(player, action, payload)
end
local seq = 100000 -- above the real client's own counter, so the test's aim wins (the server keeps only newer seqs)
local function input(player: Player, t: { [string]: any })
	seq += 1
	t.seq = seq
	act(player, "Input", t)
end

-- ---------------------------------------------------------------- run
local function run()
	local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
	local char = player.Character or player.CharacterAdded:Wait()
	char:WaitForChild("Humanoid")
	task.wait(1)
	ExoticService.Start()

	-- AETHER ------------------------------------------------------------
	local aether = makeCar(player, "AetherX01", CFrame.new(0, 2, 0), true)
	local c = ExoticService._car(aether)
	check("aether registered", c ~= nil)
	act(player, "Primary")
	check("aether denied outside flight zone", c.mode == "Idle" and c.status:find("no%-fly") ~= nil, c.status)
	aether:PivotTo(CFrame.new(-600, 2, 0))
	task.wait(0.5)
	act(player, "Primary")
	check("aether takes off in zone", c.mode == "Deploy", c.status)
	check("server owns chassis while flying", aether:GetAttribute("ExoticServerDrive") == true)
	local y0 = aether.PrimaryPart.Position.Y
	for _ = 1, 30 do
		input(player, { throttle = 1, steer = 0, pitch = 1, aim = Vector3.new(0, 0, -1) })
		task.wait(0.1)
	end
	local y1 = aether.PrimaryPart.Position.Y
	check("aether climbs", y1 > y0 + 20, string.format("%.1f -> %.1f", y0, y1))
	check("aether in Flight", c.mode == "Flight", c.mode)
	-- junk input spam: NaN, inf, strings, objects, replayed seq
	local okSpam = pcall(function()
		for i = 1, 300 do
			act(
				player,
				"Input",
				{ seq = seq, throttle = 0 / 0, steer = math.huge, pitch = "up", aim = Vector3.new(0 / 0, 1, 0) }
			)
			act(player, "Input", { seq = 1e12, throttle = {}, steer = -math.huge })
			act(player, i % 2 == 0 and "Primary" or "Bogus", { 1, 2, 3 })
		end
	end)
	check("junk input spam handled", okSpam)
	check("inputs stay finite", c.input.throttle == c.input.throttle and math.abs(c.input.steer) <= 1)
	act(player, "Secondary")
	local landed = false
	for _ = 1, 400 do
		task.wait(0.1)
		if c.mode == "Idle" then
			landed = true
			break
		end
	end
	check("aether lands (reserve lander)", landed, c.mode)
	check(
		"chassis given back",
		aether:GetAttribute("ExoticServerDrive") == nil and aether.PrimaryPart.Drive.Enabled == false
	)
	check("flight cooldown after landing", c.flight.cooldown > 0, c.flight.cooldown)
	check("no flight movers left", aether.PrimaryPart:FindFirstChild("ExoticLift") == nil)
	aether:Destroy()
	task.wait(0.2)

	-- HAVOC -------------------------------------------------------------
	local havoc = makeCar(player, "HavocX02", CFrame.new(0, 2, -400), true)
	local h = ExoticService._car(havoc)
	act(player, "Primary")
	check("havoc no weapons outside arena", h.status:find("arena") ~= nil, h.status)
	havoc:PivotTo(CFrame.new(300, 2, -760))
	local target = makeCar(player, "TargetCar", CFrame.new(300, 2, -840), false)
	task.wait(1.6)
	table.clear(damage)
	input(player, { throttle = 0, steer = 0, pitch = 0, aim = Vector3.new(0, -0.02, -1) })
	act(player, "Primary")
	task.wait(0.3) -- BindableEvent handlers run deferred
	check(
		"laser hits target in arena",
		#damage > 0,
		string.format(
			"%d hits, heat %.0f, status %s, car %s, target %s",
			#damage,
			h.combat.heat,
			h.status,
			tostring(havoc:GetPivot().Position),
			tostring(target:GetPivot().Position)
		)
	)
	local laserHp = 0
	for _, d in damage do
		laserHp += d.amount
	end
	check("laser damage = 8 hp of 100", math.abs(laserHp - 0.08) < 1e-6, laserHp)
	-- spam: 200 fire requests in one frame -> at most one more shot
	table.clear(damage)
	for _ = 1, 200 do
		act(player, "Primary")
	end
	check("fire spam rate-limited", #damage <= 2, #damage)
	task.wait(1.5) -- let the action rate limit refill
	-- missiles
	act(player, "Mode")
	task.wait(0.5)
	check("mode switched to Missile", h.weapon == "Missile", h.weapon)
	table.clear(damage)
	input(player, { throttle = 0, steer = 0, pitch = 0, aim = Vector3.new(0, -0.06, -1).Unit })
	act(player, "Primary")
	task.wait(1.5)
	check("missile splash damages target", #damage > 0, #damage)
	check("missile ammo used", h.combat.ammo == ExoticConfig.Cars.HavocX02.Missile.ammo - 1, h.combat.ammo)
	-- overheat lock
	act(player, "Mode") -- Raygun
	task.wait(0.5)
	local shots = 0
	for _ = 1, 40 do
		local before = h.combat.heat
		act(player, "Primary")
		if h.combat.heat > before then
			shots += 1
		end
		task.wait(0.2)
		if h.combat.locked then
			break
		end
	end
	check(
		"raygun overheats and locks",
		h.combat.locked,
		string.format("heat %.0f after %d shots", h.combat.heat, shots)
	)
	check("heat never above cap", h.combat.heat <= 100, h.combat.heat)
	-- target outside the arena takes nothing
	target:PivotTo(CFrame.new(300, 2, -980))
	table.clear(damage)
	task.wait(3)
	act(player, "Mode")
	act(player, "Mode") -- Laser
	task.wait(0.5)
	act(player, "Primary")
	check("no damage outside the arena", #damage == 0, #damage)
	havoc:Destroy()
	target:Destroy()
	task.wait(0.2)

	-- NULL --------------------------------------------------------------
	local null = makeCar(player, "NullX03", CFrame.new(400, 2, -1000) * CFrame.Angles(0, math.pi, 0), true)
	local n = ExoticService._car(null)
	n.energy = ExoticConfig.Cars.NullX03.energy
	null.PrimaryPart.AssemblyLinearVelocity = Vector3.new(0, 0, -ExoticConfig.Cars.NullX03.minEntrySpeed - 30)
	act(player, "Primary")
	check("phase denied outside corridor", n.mode == "Idle" and n.status:find("corridor") ~= nil, n.status)
	null:PivotTo(CFrame.new(400, 2, 0) * CFrame.Angles(0, math.pi, 0)) -- facing +Z down the corridor
	task.wait(0.3)
	null.PrimaryPart.AssemblyLinearVelocity = Vector3.new(0, 0, 100)
	act(player, "Primary")
	check("phase denied too slow", n.status:find("slow") ~= nil, n.status)
	null.PrimaryPart.AssemblyLinearVelocity = Vector3.new(0, 0, ExoticConfig.Cars.NullX03.minEntrySpeed + 30)
	act(player, "Primary")
	check("phase charges", n.mode == "Charge", n.status)
	local maxZ = -math.huge
	for _ = 1, 60 do
		task.wait(0.1)
		maxZ = math.max(maxZ, null.PrimaryPart.Position.Z)
		if n.mode == "Idle" then
			break
		end
	end
	check("passed the phaseable wall", maxZ > ghostWall.Position.Z, string.format("max z %.0f", maxZ))
	check(
		"stopped before the solid wall",
		maxZ < hardWall.Position.Z - 2,
		string.format("max z %.0f, wall %.0f", maxZ, hardWall.Position.Z)
	)
	check("phase ended + cooldown", n.mode == "Idle" and n.cooldown > 0, n.status)
	check(
		"collision groups restored",
		null.PrimaryPart.CollisionGroup ~= "ExoticPhase" and not null.PrimaryPart.Anchored
	)
	null:Destroy()
	task.wait(0.2)

	-- CHRONOS -----------------------------------------------------------
	local chronos = makeCar(player, "ChronosX04", CFrame.new(-100, 2, 300), true)
	local r = ExoticService._car(chronos)
	act(player, "Primary")
	check("rewind with no history fails safely", r.mode == "Idle" and r.lock > os.clock(), r.status)
	task.wait(2.1)
	local start = chronos.PrimaryPart.Position
	local positions = {}
	for i = 1, 45 do -- drive 4.5 s along -Z (moved each 0.1 s, like a car at ~45 studs/s)
		chronos:PivotTo(CFrame.new(-100, 2, 300 - i * 4.5))
		positions[i] = chronos.PrimaryPart.Position
		task.wait(0.1)
	end
	local before = chronos.PrimaryPart.Position
	act(player, "Primary")
	check("rewind starts", r.mode == "Rewind", r.status)
	for _ = 1, 100 do
		task.wait(0.1)
		if r.mode == "Idle" then
			break
		end
	end
	local after = chronos.PrimaryPart.Position
	local back = (before - after).Magnitude
	check("rewound ~3 s of path", back > 90 and back < 160, string.format("%.0f studs back", back))
	check("stayed on its own path", math.abs(after.X - start.X) < 1)
	check("rewind cooldown", r.cooldown > 0, r.cooldown)
	check(
		"chassis released after rewind",
		not chronos.PrimaryPart.Anchored and chronos:GetAttribute("ExoticServerDrive") == nil
	)
	-- cleanup on removal mid-ability
	r.cooldown = 0
	chronos:Destroy()
	task.wait(0.3)
	check("removed car cleaned up", ExoticService._car(chronos) == nil)

	local summary = `{passes} passed, {failures} failed`
	print("EXOTIC TEST SUMMARY " .. summary)
	workspace:SetAttribute("ExoticTestReport", summary .. "\n" .. table.concat(results, "\n"))
end

task.spawn(function()
	local ok, err = pcall(run)
	if not ok then
		print("EXOTIC TEST CRASH " .. tostring(err))
		workspace:SetAttribute("ExoticTestReport", "CRASH " .. tostring(err) .. "\n" .. table.concat(results, "\n"))
	end
end)
