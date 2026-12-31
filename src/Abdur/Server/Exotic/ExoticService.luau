--!strict
-- Project EXOTIC abilities (Abdur 2026-12-13). Server-authoritative, fail closed.
-- One 30 Hz fixed-step loop runs every active EXOTIC car. The client only sends intents
-- (Abdur_ExoticAction): "Input" {seq, throttle, steer, pitch, aim}, "Primary", "Secondary",
-- "Mode". The server validates each one (finite, clamped, sequenced, rate-limited, owner seated
-- in their own car) and decides everything. State goes back on Abdur_ExoticState.
--   AETHER  Primary = take off (anywhere outside SafeZones, grounded); Secondary = land.
--           Server owns the chassis while airborne; energy drains, a reserve lander always brings
--           it down at a capped speed, ceiling band. The landing is a shockwave.
--   HAVOC   Primary = fire the current mode toward the aim; Mode cycles Laser/Missile/Raygun.
--           Outside SafeZones, against everything Server/Combat knows; heat, shared fire lock,
--           per-mode cooldowns, server raycasts and server missiles.
--   NULL    Primary = phase burst along the road, at speed. The server sweeps
--           the full hull every sub-step; walls / barriers still stop it; it only passes parts
--           tagged ExoticPhaseable and other cars. Speed capped by the clear run
--           ahead. What it goes through is hurt.
--   CHRONOS Primary = rewind ~3 s along the path it actually drove (same zone, same life,
--           grounded samples only, hull clear at each step); cooldown, fail lock. It arrives with a pulse.
-- Everything is undone on exit, death, seat leave, car removal or player leave (cleanup()).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local ExoticConfig = require(AbdurShared.ExoticConfig)
local ExoticMath = require(AbdurShared.ExoticMath)
local Adapters = require(script.Parent.Adapters)
local Combat = require(script.Parent.Parent.Combat)
local CombatConfig = require(AbdurShared.Config).Combat

local ExoticService = {}

type Car = {
	model: Model,
	id: string,
	cfg: any,
	owner: Player,
	snap: Adapters.ChassisSnap?,
	mode: string, -- "Idle" or the ability's own phase
	input: { throttle: number, steer: number, pitch: number, aim: Vector3, at: number },
	seq: number,
	tokens: number,
	tokenT: number,
	-- AETHER
	flight: ExoticMath.FlightState?,
	lift: LinearVelocity?,
	align: AlignOrientation?,
	attach: Attachment?,
	heading: number,
	-- HAVOC
	combat: ExoticMath.CombatState?,
	weapon: string,
	missiles: { any },
	shots: number,
	-- NULL
	energy: number,
	cooldown: number,
	phaseT: number,
	phaseSpeed: number,
	phased: { [Model]: boolean }, -- what this burst has gone through
	ride: number, -- chassis height above the road while phasing
	-- CHRONOS
	history: { ExoticMath.Sample },
	sampleT: number,
	epoch: number,
	path: { CFrame }?,
	lock: number,
	status: string,
}

local cars: { [Model]: Car } = {}
local liveProjectiles = 0
local actionRemote: RemoteEvent
local stateRemote: RemoteEvent
local epochCounter = 0

local function isExotic(model: Model): boolean
	local id = model:GetAttribute("VehicleId")
	return typeof(id) == "string" and (ExoticConfig.Cars :: any)[id] ~= nil
end

local function driverOf(model: Model): Player?
	local seat = model:FindFirstChildOfClass("VehicleSeat")
	local hum = seat and seat.Occupant
	local p = Adapters.PlayerOf(hum)
	if p and p.UserId == model:GetAttribute(Contract.Attributes.OwnerUserId) then
		return p
	end
	return nil
end

local function body(c: Car): BasePart?
	local b = c.model.PrimaryPart
	return if b and b.Parent then b else nil
end

local function rayParams(c: Car): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = { c.model, c.owner.Character :: any }
	return p
end

local function grounded(c: Car): boolean
	local b = body(c)
	if not b then
		return false
	end
	local hit = workspace:Raycast(b.Position, Vector3.new(0, -8, 0), rayParams(c))
	return hit ~= nil and b.CFrame.UpVector.Y > 0.7
end

local function heightAboveGround(c: Car, pos: Vector3): number
	local hit = workspace:Raycast(pos, Vector3.new(0, -1000, 0), rayParams(c))
	return if hit then pos.Y - hit.Position.Y else 1000
end

local function push(c: Car)
	local s: { [string]: any } = { car = c.id, mode = c.mode, status = c.status }
	if c.flight then
		s.energy, s.cooldown = c.flight.energy, c.flight.cooldown
	elseif c.combat then
		s.heat, s.locked, s.weapon, s.ammo = c.combat.heat, c.combat.locked, c.weapon, c.combat.ammo
	else
		s.energy, s.cooldown = c.energy, c.cooldown
	end
	stateRemote:FireClient(c.owner, s)
end

-- ---------------------------------------------------------------- take / give back the chassis
local function take(c: Car): boolean
	if c.snap then
		return true
	end
	c.snap = Adapters.TakeChassis(c.model)
	return c.snap ~= nil
end

local function destroyMovers(c: Car)
	for _, inst in { c.lift :: Instance?, c.align :: Instance?, c.attach :: Instance? } do
		if inst then
			inst:Destroy()
		end
	end
	c.lift, c.align, c.attach = nil, nil, nil
end

local function release(c: Car)
	destroyMovers(c)
	local b = body(c)
	if b and c.snap and c.snap.anchored ~= nil then
		b.AssemblyLinearVelocity = Vector3.zero
		b.AssemblyAngularVelocity = Vector3.zero
	end
	Adapters.ReleaseChassis(c.model, c.snap, driverOf(c.model))
	c.snap = nil
	c.model:SetAttribute("ExoticMode", nil)
	c.mode = "Idle"
end

-- A power goes off around `at`: everything in reach is hurt, everybody sees it.
local function burst(c: Car, at: Vector3, area: { Power: number, Radius: number }, cause: string)
	if not Adapters.IsSafe(at) then
		Combat.Area(c.owner, c.model, at, at, area.Radius, { power = area.Power, cause = cause })
		stateRemote:FireAllClients({ fx = "Boom", at = at, radius = area.Radius })
	end
end

local function setMode(c: Car, mode: string, status: string?)
	c.mode = mode
	c.status = status or ""
	c.model:SetAttribute("ExoticMode", if mode == "Idle" then nil else mode)
	push(c)
end

-- ---------------------------------------------------------------- AETHER
local function startFlight(c: Car)
	local f = c.flight :: ExoticMath.FlightState
	local b = body(c)
	if not b then
		return
	end
	local zoneOk = not Adapters.IsSafe(b.Position)
	local ok, why = ExoticMath.canTakeOff(f, c.cfg, grounded(c), zoneOk)
	if not ok or not take(c) then
		setMode(c, c.mode, `Can't fly: {why or "chassis"}`)
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "ExoticLiftAttachment"
	att.Parent = b
	local lift = Instance.new("LinearVelocity")
	lift.Name = "ExoticLift"
	lift.Attachment0 = att
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.MaxForce = b.AssemblyMass * (c.cfg.maxNetAccel + workspace.Gravity)
	lift.VectorVelocity = Vector3.new(0, c.cfg.climb * 0.5, 0) + b.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	lift.Parent = b
	local align = Instance.new("AlignOrientation")
	align.Name = "ExoticAttitude"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.MaxTorque = b.AssemblyMass * 4000
	align.Responsiveness = 1 / c.cfg.responseTime * 10
	align.CFrame = b.CFrame.Rotation
	align.Parent = b
	c.lift, c.align, c.attach = lift, align, att
	local look = b.CFrame.LookVector
	c.heading = math.atan2(-look.X, -look.Z)
	f.mode, f.t = "Deploy", 0
	c.model:SetAttribute("ExoticDeploy", 1) -- client animates WingL/R etc.
	setMode(c, "Deploy", "Wings out")
end

local function stepFlight(c: Car, dt: number)
	local f = c.flight :: ExoticMath.FlightState
	local b = body(c)
	if f.mode == "Ground" then
		c.flight = (ExoticMath.flightTick(f, c.cfg, dt, true))
		return
	end
	if not b or not c.lift or not c.align then
		f.mode = "Ground"
		release(c)
		return
	end
	local height = heightAboveGround(c, b.Position)
	local landed = height < 3.5 and b.AssemblyLinearVelocity.Y > -c.cfg.landingSpeed - 4
	local nf, event = ExoticMath.flightTick(f, c.cfg, dt, landed)
	c.flight = nf
	if event == "deployed" then
		setMode(c, "Flight", "")
	elseif event == "depleted" then
		setMode(c, "EmergencyLand", "Energy empty: landing")
	elseif event == "landed" then
		c.model:SetAttribute("ExoticDeploy", 0)
		release(c)
		setMode(c, "Idle", "Landed")
		burst(c, b.Position, CombatConfig.Shockwave, "SHOCKWAVE")
		return
	end
	local inp = c.input
	if os.clock() - inp.at > ExoticConfig.InputTimeout then
		inp.throttle, inp.steer, inp.pitch = 0, 0, 0
	end
	local vel = b.AssemblyLinearVelocity
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	c.heading += ExoticMath.flightYawRate(-inp.steer, speed, c.cfg) * dt
	local fwd = Vector3.new(-math.sin(c.heading), 0, -math.cos(c.heading))
	local vy
	if nf.mode == "Landing" or nf.mode == "EmergencyLand" then
		vy = ExoticMath.landingVy(height, c.cfg, nf.mode == "EmergencyLand")
	elseif nf.mode == "Deploy" then
		vy = c.cfg.climb * 0.5
	else
		vy = if inp.pitch >= 0 then inp.pitch * c.cfg.climb else inp.pitch * c.cfg.descent
		vy = ExoticMath.ceilingClimb(vy, height, c.cfg.ceiling, c.cfg.ceilingBand)
	end
	local targetSpeed = if nf.mode == "Flight" then math.max(0, inp.throttle) * c.cfg.flight else speed * 0.97
	local current = Vector3.new(vel.X, 0, vel.Z)
	local want = fwd * targetSpeed
	local maxDv = c.cfg.maxNetAccel * dt
	local dv = want - current
	if dv.Magnitude > maxDv then
		dv = dv.Unit * maxDv
	end
	c.lift.VectorVelocity = current + dv + Vector3.new(0, vy, 0)
	local bank = -inp.steer * c.cfg.maxBank
	local pitch = math.clamp(vy / c.cfg.climb, -1, 1) * c.cfg.maxPitch
	c.align.CFrame = CFrame.Angles(0, c.heading, 0) * CFrame.Angles(pitch, 0, bank)
end

-- ---------------------------------------------------------------- HAVOC
local function muzzleWorld(c: Car, name: string): Vector3?
	local b = body(c)
	local off = c.cfg.muzzleOffsets[name]
	if not b or not off then
		return nil
	end
	local skin = c.model:FindFirstChild("Body", true)
	local base = if skin and skin:IsA("BasePart") then skin.CFrame * CFrame.new(0, -skin.Size.Y / 2, 0) else b.CFrame
	return (base * CFrame.new(off[1], off[2], off[3])).Position
end

-- Clamp the requested aim to the turret arc and pitch limits around the car's heading.
local function clampAim(c: Car, aim: Vector3): Vector3
	local b = body(c) :: BasePart
	local local_ = b.CFrame:VectorToObjectSpace(aim)
	local yaw = math.atan2(-local_.X, -local_.Z)
	local flat = math.sqrt(local_.X ^ 2 + local_.Z ^ 2)
	local pitch = math.atan2(local_.Y, flat)
	local arc = math.rad(c.cfg.aimArcDeg)
	yaw = math.clamp(yaw, -arc, arc)
	pitch = math.clamp(pitch, math.rad(c.cfg.pitchDeg[1]), math.rad(c.cfg.pitchDeg[2]))
	local dir = Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	return b.CFrame:VectorToWorldSpace(dir)
end

-- ExoticConfig counts damage in hundredths of a normal car.
local function power(damage: number): number
	return damage / 100 * CombatConfig.Hits.PlayerCar[1]
end

local function fire(c: Car)
	local b = body(c)
	if not b or Adapters.IsSafe(b.Position) then
		setMode(c, "Idle", "Safe zone")
		return
	end
	local now = os.clock()
	local nc, ok, why = ExoticMath.tryFire(c.combat :: ExoticMath.CombatState, c.cfg, c.weapon, now)
	c.combat = nc
	if not ok then
		c.status = why or ""
		push(c)
		return
	end
	local m = c.cfg[c.weapon]
	local aim = clampAim(c, c.input.aim)
	for _, muzzle in m.muzzles do
		local origin = muzzleWorld(c, muzzle)
		if not origin then
			continue
		end
		if c.weapon == "Missile" then
			if #c.missiles >= c.cfg.maxProjectilesPerCar or liveProjectiles >= c.cfg.maxProjectilesServer then
				break
			end
			liveProjectiles += 1
			table.insert(c.missiles, { pos = origin, vel = aim * m.speed, age = 0 })
			c.shots += 1
			stateRemote:FireAllClients({
				fx = "Missile",
				id = `{c.owner.UserId}_{c.shots}`,
				from = origin,
				vel = aim * m.speed,
				life = m.lifetime,
			})
			c.missiles[#c.missiles].id = `{c.owner.UserId}_{c.shots}`
			break -- one missile per shot, alternating sides
		else
			local to = Combat.Shot(c.owner, c.model, origin, aim, m.range, {
				power = power(m.damage) / #m.muzzles,
				cause = `HAVOC {string.upper(c.weapon)}`,
			})
			stateRemote:FireAllClients({
				fx = c.weapon,
				from = origin,
				to = to,
			})
		end
	end
	push(c)
end

local function explode(c: Car, missile: any, pos: Vector3)
	local m = c.cfg.Missile
	Combat.Area(c.owner, c.model, pos, pos, m.radius, { power = power(m.damage), cause = "HAVOC MISSILE" })
	stateRemote:FireAllClients({ fx = "Boom", at = pos, radius = m.radius, id = missile.id })
end

local function stepCombat(c: Car, dt: number)
	local now = os.clock()
	c.combat = ExoticMath.combatTick(c.combat :: ExoticMath.CombatState, c.cfg, dt, now)
	local m = c.cfg.Missile
	for i = #c.missiles, 1, -1 do
		local p = c.missiles[i]
		p.age += dt
		local step = p.vel * dt
		local hit = workspace:Raycast(p.pos, step, rayParams(c))
		if hit or p.age >= m.lifetime then
			explode(c, p, if hit then hit.Position else p.pos)
			table.remove(c.missiles, i)
			liveProjectiles -= 1
		else
			p.pos += step
		end
	end
end

-- ---------------------------------------------------------------- NULL
-- Studs of clear run ahead for a phased car: up to the first wall, or a safe zone.
local RUNOUT_MAX = 1800
local function solidParams(c: Car): RaycastParams
	local p = rayParams(c)
	p.CollisionGroup = Adapters.PhaseGroup -- only what a phased car still hits
	p.RespectCanCollide = true
	return p
end
local function runout(c: Car, from: CFrame): number
	local at = from.Position + from.UpVector * 2
	local hit = workspace:Raycast(at, from.LookVector * RUNOUT_MAX, solidParams(c))
	local room = if hit then hit.Distance else RUNOUT_MAX
	for along = 100, room, 100 do
		if Adapters.IsSafe(at + from.LookVector * along) then
			return along - 100
		end
	end
	return room
end

-- `cf` set down on the road under it, `ride` above it and level with it; nil without a road there.
local function onRoad(c: Car, cf: CFrame, ride: number): CFrame?
	local hit = workspace:Raycast(cf.Position + Vector3.new(0, 6, 0), Vector3.new(0, -ride - 16, 0), solidParams(c))
	if not hit or hit.Normal.Y < 0.8 then
		return nil
	end
	local up = hit.Normal
	local look = cf.LookVector - up * cf.LookVector:Dot(up)
	local at = hit.Position + up * ride
	return CFrame.lookAt(at, at + look, up)
end

-- The hull test box is lifted off the hull bottom (and a little smaller) so the road the car rests
-- on never counts as an obstacle; walls, barriers and other solids still do.
local function hullClear(c: Car, cf: CFrame, size: Vector3): boolean
	cf = cf * CFrame.new(0, size.Y * 0.2 + 0.25, 0)
	size = size * Vector3.new(1, 0.6, 1)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { c.model, c.owner.Character :: any }
	op.CollisionGroup = Adapters.PhaseGroup -- only what a phased car still collides with
	for _, part in workspace:GetPartBoundsInBox(cf, size * Vector3.new(0.92, 1, 0.95), op) do
		if part.CanCollide then
			return false
		end
	end
	return true
end

local function startPhase(c: Car)
	local b = body(c)
	if not b then
		return
	end
	local speed = b.AssemblyLinearVelocity.Magnitude
	local room = runout(c, b.CFrame)
	local ok, why = ExoticMath.canPhase(c.energy, c.cooldown, speed, c.cfg, not Adapters.IsSafe(b.Position), room)
	if not ok then
		setMode(c, c.mode, `Can't phase: {why}`)
		return
	end
	c.phaseT, c.phaseSpeed = 0, speed
	setMode(c, "Charge", "Charging")
end

local function endPhase(c: Car, why: string)
	local b = body(c)
	local fwd = if b then b.CFrame.LookVector else Vector3.zero
	release(c)
	if b then
		b.AssemblyLinearVelocity = fwd * math.min(c.phaseSpeed, c.cfg.exitSpeed)
	end
	c.cooldown, c.energy = c.cfg.cooldown, 0
	setMode(c, "Idle", why)
end

local function stepPhase(c: Car, dt: number)
	if c.mode == "Idle" then
		c.cooldown = math.max(0, c.cooldown - dt)
		if c.cooldown <= 0 then
			c.energy = math.min(c.cfg.energy, c.energy + c.cfg.regen * dt * 4)
		end
		return
	end
	local b = body(c)
	if not b then
		release(c)
		return
	end
	c.phaseT += dt
	if c.mode == "Charge" then
		if c.phaseT >= c.cfg.chargeTime then
			if not take(c) then
				setMode(c, "Idle", "Phase failed")
				return
			end
			local snap = c.snap :: Adapters.ChassisSnap
			Adapters.SetCarGroup(c.model, snap, Adapters.PhaseGroup)
			snap.anchored = b.Anchored
			b.Anchored = true -- the server moves it only after each sub-step sweep passes
			c.phaseT = 0
			table.clear(c.phased)
			local road = workspace:Raycast(b.Position, Vector3.new(0, -12, 0), solidParams(c))
			c.ride = if road then road.Distance else b.Size.Y / 2 + 1
			setMode(c, "Phase", "")
		end
		return
	end
	-- Phase: accelerate toward the runout-limited cap, sweep, then move.
	local cf = b.CFrame
	local from = cf.Position
	local room = runout(c, cf)
	local cap = ExoticMath.phaseCap(room - 20, c.cfg.phaseBrake, c.cfg.phase)
	if c.phaseSpeed > cap then
		c.phaseSpeed = math.max(cap, c.phaseSpeed - c.cfg.phaseBrake * dt)
	else
		c.phaseSpeed = math.min(cap, c.phaseSpeed + c.cfg.phaseAccel * dt)
	end
	local yaw = math.clamp(-c.input.steer, -1, 1) * c.cfg.phaseYawRate * dt
	cf = cf * CFrame.Angles(0, yaw, 0)
	local hullCf, size = Adapters.Hull(c.model)
	local offset = cf:ToObjectSpace(hullCf)
	local dist = c.phaseSpeed * dt
	local last = cf
	local _, clear = ExoticMath.sweepSteps(dist, c.cfg.maxStep, c.cfg.maxSteps, function(_, step)
		local next_ = onRoad(c, last + last.LookVector * step, c.ride)
		if not next_ or not hullClear(c, next_ * offset, size) then
			return false
		end
		last = next_
		return true
	end)
	b.CFrame = last
	Combat.Area(c.owner, c.model, from, last.Position, CombatConfig.Phase.Radius, {
		power = CombatConfig.Phase.Power,
		cause = "PHASE",
	}, c.phased)
	if not clear then
		endPhase(c, "Blocked")
	elseif c.phaseT >= c.cfg.phaseDuration or cap <= 1 then
		endPhase(c, "")
	end
end

-- ---------------------------------------------------------------- CHRONOS
local function sample(c: Car, dt: number)
	c.sampleT += dt
	if c.sampleT < c.cfg.sampleInterval then
		return
	end
	c.sampleT = 0
	local b = body(c)
	if not b or c.mode ~= "Idle" then
		return
	end
	local now = os.clock()
	ExoticMath.pushHistory(c.history, {
		t = now,
		epoch = c.epoch,
		zone = Adapters.ZoneId(b.Position),
		grounded = grounded(c),
		pos = b.Position,
		cf = b.CFrame,
	}, now, c.cfg.historySeconds, c.cfg.maxSamples)
end

local function startRewind(c: Car)
	local b = body(c)
	if not b or c.cooldown > 0 or c.lock > os.clock() then
		setMode(c, c.mode, "Rewind not ready")
		return
	end
	local now = os.clock()
	local here = b.Position
	local cands = ExoticMath.rewindCandidates(c.history, now, c.cfg, c.epoch, Adapters.ZoneId(here), function(s)
		return (s.pos - here).Magnitude
	end)
	local hullCf, size = Adapters.Hull(c.model)
	local offset = b.CFrame:ToObjectSpace(hullCf)
	for _, s in cands do
		if hullClear(c, s.cf * offset, size) then
			-- retrace the recorded path backwards (newest -> chosen sample)
			local path = {}
			for i = #c.history, 1, -1 do
				local h = c.history[i]
				if h.t < s.t then
					break
				end
				table.insert(path, h.cf)
			end
			if not take(c) then
				break
			end
			local snap = c.snap :: Adapters.ChassisSnap
			snap.anchored = b.Anchored
			b.Anchored = true
			c.path = path
			setMode(c, "Rewind", "")
			return
		end
	end
	c.lock = now + c.cfg.failLock
	setMode(c, "Idle", "No safe point to rewind to")
end

local function stepRewind(c: Car, dt: number)
	if c.mode ~= "Rewind" then
		c.cooldown = math.max(0, c.cooldown - dt)
		sample(c, dt)
		return
	end
	local b = body(c)
	local path = c.path
	if not b or not path then
		release(c)
		return
	end
	local budget = c.cfg.returnSpeed * dt
	local hullCf, size = Adapters.Hull(c.model)
	local offset = b.CFrame:ToObjectSpace(hullCf)
	while budget > 0 and #path > 0 do
		local target = path[1]
		local delta = target.Position - b.Position
		if delta.Magnitude <= budget then
			if not hullClear(c, target * offset, size) then
				path = {}
				break
			end
			b.CFrame = target
			budget -= delta.Magnitude
			table.remove(path, 1)
		else
			local next_ = b.CFrame:Lerp(target, budget / delta.Magnitude)
			if not hullClear(c, next_ * offset, size) then
				path = {}
				break
			end
			b.CFrame = next_
			budget = 0
		end
	end
	if #path == 0 then
		c.path = nil
		table.clear(c.history)
		release(c)
		c.cooldown = c.cfg.cooldown
		setMode(c, "Idle", "")
		burst(c, b.Position, CombatConfig.Pulse, "TIME PULSE")
	end
end

-- ---------------------------------------------------------------- lifecycle
local function cleanup(model: Model)
	local c = cars[model]
	if not c then
		return
	end
	cars[model] = nil
	liveProjectiles -= #c.missiles
	if model.Parent then
		model:SetAttribute("ExoticDeploy", nil)
		release(c)
	end
end

local function register(model: Model)
	if cars[model] or not isExotic(model) then
		return
	end
	local id = model:GetAttribute("VehicleId") :: string
	local owner = Contract.GetCarOwner(model)
	if not owner then
		return
	end
	local cfg = (ExoticConfig.Cars :: any)[id]
	epochCounter += 1
	local c: Car = {
		model = model,
		id = id,
		cfg = cfg,
		owner = owner,
		snap = nil,
		mode = "Idle",
		input = { throttle = 0, steer = 0, pitch = 0, aim = Vector3.new(0, 0, -1), at = 0 },
		seq = 0,
		tokens = ExoticConfig.ActionRate,
		tokenT = os.clock(),
		flight = if id == "AetherX01" then ExoticMath.newFlight(cfg) else nil,
		heading = 0,
		combat = if id == "HavocX02" then ExoticMath.newCombat(cfg) else nil,
		weapon = "Laser",
		missiles = {},
		shots = 0,
		energy = cfg.energy or 0,
		cooldown = 0,
		phaseT = 0,
		phaseSpeed = 0,
		phased = {},
		ride = 0,
		history = {},
		sampleT = 0,
		epoch = epochCounter,
		lock = 0,
		status = "",
	}
	cars[model] = c
	model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			cleanup(model)
		end
	end)
	local seat = model:FindFirstChildOfClass("VehicleSeat")
	if seat then
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			if not seat.Occupant and c.mode ~= "Idle" and c.mode ~= "Flight" and c.mode ~= "Deploy" then
				release(c) -- (a flying AETHER keeps its reserve lander and lands itself)
				setMode(c, "Idle", "")
			elseif not seat.Occupant and c.flight and c.flight.mode ~= "Ground" then
				c.flight.mode, c.flight.t = "EmergencyLand", 0
			end
		end)
	end
	model:GetAttributeChangedSignal(Contract.Attributes.Wrecked):Connect(function()
		if model:GetAttribute(Contract.Attributes.Wrecked) then
			cleanup(model)
		end
	end)
end

local function carOf(player: Player): Car?
	for _, c in cars do
		if c.owner == player then
			return c
		end
	end
	-- Tagged before its VehicleId or owner was set, or repaired after a wreck: take it in now.
	for _, model in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if model:IsA("Model") and driverOf(model) == player then
			register(model)
			return cars[model]
		end
	end
	return nil
end

local function onAction(player: Player, action: any, payload: any)
	local c = carOf(player)
	if not c or typeof(action) ~= "string" or driverOf(c.model) ~= player then
		return
	end
	local now = os.clock()
	local allowed
	allowed, c.tokens = ExoticMath.rateLimit(c.tokens, c.tokenT, now, ExoticConfig.ActionRate, ExoticConfig.ActionRate)
	c.tokenT = now
	if not allowed then
		return
	end
	if action == "Input" then
		if typeof(payload) ~= "table" or not ExoticMath.acceptSeq(c.seq, payload.seq) then
			return
		end
		c.seq = payload.seq
		c.input.throttle = ExoticMath.num(payload.throttle, -1, 1, 0)
		c.input.steer = ExoticMath.num(payload.steer, -1, 1, 0)
		c.input.pitch = ExoticMath.num(payload.pitch, -1, 1, 0)
		local aim = payload.aim
		if
			typeof(aim) == "Vector3"
			and ExoticMath.finite(aim.X)
			and ExoticMath.finite(aim.Y)
			and ExoticMath.finite(aim.Z)
			and aim.Magnitude > 0.1
		then
			c.input.aim = aim.Unit
		end
		c.input.at = now
	elseif action == "Primary" then
		if c.id == "AetherX01" then
			startFlight(c)
		elseif c.id == "HavocX02" then
			fire(c)
		elseif c.id == "NullX03" and c.mode == "Idle" then
			startPhase(c)
		elseif c.id == "ChronosX04" and c.mode == "Idle" then
			startRewind(c)
		end
	elseif action == "Secondary" then
		if c.flight and (c.flight.mode == "Flight" or c.flight.mode == "Deploy") then
			c.flight.mode, c.flight.t = "Landing", 0
			setMode(c, "Landing", "Landing")
		end
	elseif action == "Mode" and c.combat then
		local modes = c.cfg.modes
		local i = table.find(modes, c.weapon) or 1
		c.weapon = modes[i % #modes + 1]
		c.combat.modeSince = now
		push(c)
	end
end

local function step(dt: number)
	for model, c in cars do
		if not model.Parent then
			cleanup(model)
			continue
		end
		local ok, err = pcall(function()
			if c.id == "AetherX01" then
				stepFlight(c, dt)
			elseif c.id == "HavocX02" then
				stepCombat(c, dt)
			elseif c.id == "NullX03" then
				stepPhase(c, dt)
			elseif c.id == "ChronosX04" then
				stepRewind(c, dt)
			end
		end)
		if not ok then
			warn("[Exotic] step failed, car released:", err)
			release(c) -- fail closed
		end
	end
end

function ExoticService.Start()
	local remotes = AbdurShared:WaitForChild("Remotes")
	actionRemote = remotes:WaitForChild("Abdur_ExoticAction") :: RemoteEvent
	stateRemote = remotes:WaitForChild("Abdur_ExoticState") :: RemoteEvent
	Adapters.SetupGroups()
	CollectionService:GetInstanceAddedSignal("ExoticPhaseable"):Connect(function(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = Adapters.PhaseableGroup
		end
	end)
	for _, m in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if m:IsA("Model") then
			task.defer(register, m)
		end
	end
	CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(function(m)
		if m:IsA("Model") then
			task.defer(register, m) -- VehicleId is set while the car is built
		end
	end)
	actionRemote.OnServerEvent:Connect(onAction)
	Players.PlayerRemoving:Connect(function(p)
		for model, c in cars do
			if c.owner == p then
				cleanup(model)
			end
		end
	end)
	local acc = 0
	local fixed = 1 / ExoticConfig.TickRate
	RunService.Heartbeat:Connect(function(dt)
		acc = math.min(acc + dt, fixed * ExoticConfig.MaxCatchUpSteps)
		while acc >= fixed do
			acc -= fixed
			step(fixed)
		end
	end)
end

-- Test hooks (Dev/ExoticIntegration): read-only views.
function ExoticService._car(model: Model): any
	return cars[model]
end
ExoticService._register = register
ExoticService._step = step
ExoticService._onAction = onAction

return ExoticService
