--!strict
-- Police on foot as living NPCs (Abdur's list item 3, 2026-11-24): roadblock and spike
-- strip guards and officers out of their cars are normal Roblox characters (NpcRigs) that
--   * play the stock R15 animations: breathing, glancing round, pointing, walking, running,
--   * keep shifting their feet and never stand frozen (fidget), and kick with each shot,
--   * turn to face the player, raise their gun and (guards) open fire in range,
--   * dive aside or run when a car speeds at them (not always in time),
--   * are knocked flying as a ragdoll when hit: by a player's car, the Prism laser
--     (Server/Combat: lasers, the roof turret, HAVOC's guns)
--     or any blast (every Contract.Explode makes an Explosion in workspace),
--   * and the body despawns after a while.
-- Everything is decided on the server from replicated car positions; nothing the client
-- says can kill an officer. A kill credited to a player fires PoliceNpcs.Killed (Police
-- adds heat and a takedown). Cheap: anchored roots moved with PivotTo, one Heartbeat for
-- all of them, at most Config.Police.NpcMax alive.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Signal = require(ReplicatedStorage.Shared.Signal)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local CarBoxes = require(AbdurShared.CarBoxes)
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local Lethal = require(script.Parent.Lethal)
local NpcRigs = require(script.Parent.NpcRigs)
local FadeOut = require(script.Parent.FadeOut)

local PoliceConfig = Config.Police
local Units = Contract.Units

local ANIMATIONS = {
	Idle = "rbxassetid://507766388",
	Run = "rbxassetid://507767714",
	Walk = "rbxassetid://507777826",
	Look = "rbxassetid://507766666", -- glances around, shifts weight
	Point = "rbxassetid://507770453", -- "you, stop!"
	Fall = "rbxassetid://507767968",
}
local GESTURES = { Look = true, Point = true } -- played once, over the idle
local STEP_SPEED = 3.2 -- studs a second, shifting position
local APPROACH_SPEED = 9 -- studs a second, going up to a stopped car
local STEP_RANGE = 1.6 -- studs from their post (they never wander into the props around them)
local RAGDOLL_GROUP = "PoliceRagdoll"
local TRACER_COLOR = Color3.fromRGB(255, 220, 120)
local TURN_RATE = 7 -- radians a second
local LOGIC_STEP = 0.1 -- seconds between threat / shooting checks
local DIVE_TIME = 0.45
local DIVE_DISTANCE = 9
local LIE_TIME = 0.9
local GETUP_TIME = 0.45
local FLEE_TIME = 1.3
local FLEE_SPEED = 16 -- studs a second
local LYING_HEIGHT = 0.9 -- root height of a body lying on the road
local CHAR_COLOR = Color3.fromRGB(26, 23, 21)
local HIT_RADIUS = 1.7 -- a bullet / laser passing this close to the body hits

export type Options = {
	kind: string, -- "Guard" (roadblock / spikes, shoots on its own) or "Officer" (PoliceOfficers shoots)
	target: Player?, -- who they watch and shoot at (else the nearest car)
}

type Mode = "Guard" | "Dive" | "Lie" | "GetUp" | "Flee" | "Stunned"

type Npc = {
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	kind: string,
	target: Player?,
	tracks: { [string]: AnimationTrack },
	playing: string?,
	ground: Vector3, -- feet
	yaw: number, -- facing (radians, around Y)
	standHeight: number, -- root centre above the feet
	lastSet: Vector3, -- where we last put the root (detects outside moves: the highway loop)
	mode: Mode,
	modeAt: number,
	from: Vector3,
	to: Vector3,
	aiming: boolean,
	nextShot: number,
	nextReact: number,
	home: Vector3, -- the post they shift around
	stepTo: Vector3?, -- walking there now (from `from`, since `stepAt`)
	stepAt: number,
	nextFidget: number,
	detour: number?, -- degrees off the straight way on the last step (the sign = which way round)
	approaching: boolean?, -- this step is part of walking up to a car
	hurt: number?, -- share of its life lost to weapons
}

local PoliceNpcs = {}

-- (killer, officer model, kind) when a player knocked an officer down.
PoliceNpcs.Killed = Signal.new() :: Signal.Signal<Player, Model, string>

local npcs: { [Model]: Npc } = {}
local count = 0
local bodies: { Model } = {}
local animations: { [string]: Animation } = {}
local carSizes: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
local random = Random.new()
local wantedCheck: (Player) -> boolean = function(_player: Player)
	return true
end

local function animation(name: string): Animation
	local existing = animations[name]
	if existing then
		return existing
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = ANIMATIONS[name]
	animations[name] = anim
	return anim
end

local function play(npc: Npc, name: string?)
	if npc.playing == name then
		return
	end
	if npc.playing then
		local old = npc.tracks[npc.playing]
		if old then
			old:Stop(0.2)
		end
	end
	npc.playing = name
	local track = name and npc.tracks[name]
	if track then
		track:Play(0.2)
		if name == "Walk" then
			track:AdjustSpeed(0.7)
		end
	end
end

local function setAim(npc: Npc, aiming: boolean)
	if npc.aiming ~= aiming then
		npc.aiming = aiming
		NpcRigs.Aim(npc.model, aiming)
		if aiming then
			for name in GESTURES do
				local track = npc.tracks[name]
				if track then
					track:Stop(0.1)
				end
			end
		end
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function yawTowards(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

-- The road surface under `point` (police props, cars and bodies ignored), or nil. The
-- highway frame is flat but the real road rises and falls: stand on what's there.
local function groundBelow(point: Vector3, model: Model): Vector3?
	local ignore: { Instance } = { model }
	if model.Parent then
		table.insert(ignore, model.Parent)
	end
	local bodyFolder = workspace:FindFirstChild("PoliceBodies")
	if bodyFolder then
		table.insert(ignore, bodyFolder)
	end
	local nafis = workspace:FindFirstChild("Nafis")
	local cars = nafis and nafis:FindFirstChild("Cars")
	if cars then
		table.insert(ignore, cars)
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(point + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), groundParams)
	return hit and hit.Position
end

local function place(npc: Npc, ground: Vector3, height: number, tilt: CFrame?)
	local cframe = CFrame.new(ground + Vector3.new(0, height, 0)) * CFrame.Angles(0, npc.yaw, 0)
	if tilt then
		cframe *= tilt
	end
	npc.root.CFrame = cframe
	npc.lastSet = cframe.Position
end

-- A short tracer from `from` to `to` with a muzzle flash.
function PoliceNpcs.Tracer(from: Vector3, to: Vector3, parent: Instance)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local beam = Instance.new("Part")
	beam.Name = "Tracer"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.Material = Enum.Material.Neon
	beam.Color = TRACER_COLOR
	beam.Size = Vector3.new(0.12, 0.12, length)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	local flash = Instance.new("PointLight")
	flash.Color = TRACER_COLOR
	flash.Range = 10
	flash.Brightness = 3
	flash.Parent = beam
	beam.Parent = parent
	Debris:AddItem(beam, 0.07)
end

function PoliceNpcs.Sparks(position: Vector3, parent: Instance)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 230, 150), Color3.fromRGB(255, 140, 40))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.3, 0)
	emitter.Lifetime = NumberRange.new(0.1, 0.3)
	emitter.Speed = NumberRange.new(10, 22)
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Rate = 0
	emitter.Parent = part
	part.Parent = parent
	emitter:Emit(10)
	Debris:AddItem(part, 0.6)
end

-- Makes `model` (from NpcRigs.Standing, already placed) a living NPC. Returns false when
-- it can't (a fallback block, or NpcMax are already alive): it then stays a still figure.
function PoliceNpcs.Register(model: Model, options: Options): boolean
	if npcs[model] or count >= PoliceConfig.NpcMax then
		return false
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return false
	end
	-- Nothing for the humanoid to decide: we move it ourselves (anchored root).
	humanoid.EvaluateStateMachine = false
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		local created = Instance.new("Animator")
		created.Parent = humanoid
		animator = created
	end
	local tracks: { [string]: AnimationTrack } = {}
	for name in ANIMATIONS do
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(animation(name))
		end)
		if ok and track then
			track.Looped = name ~= "Fall" and not GESTURES[name]
			track.Priority = if name == "Idle"
				then Enum.AnimationPriority.Idle
				elseif GESTURES[name] then Enum.AnimationPriority.Action
				else Enum.AnimationPriority.Movement
			tracks[name] = track
		end
	end
	local pivot = root.CFrame
	local standHeight = humanoid.HipHeight + root.Size.Y / 2
	local look = flat(pivot.LookVector)
	local feet = pivot.Position - Vector3.new(0, standHeight, 0)
	local npc: Npc = {
		model = model,
		root = root,
		humanoid = humanoid,
		kind = options.kind,
		target = options.target,
		tracks = tracks,
		playing = nil,
		ground = groundBelow(feet, model) or feet,
		yaw = if look.Magnitude > 0.01 then yawTowards(look) else 0,
		standHeight = standHeight,
		lastSet = pivot.Position,
		mode = "Guard",
		modeAt = os.clock(),
		from = pivot.Position,
		to = pivot.Position,
		aiming = model:FindFirstChild("AimHold", true) ~= nil, -- NpcRigs.Standing may have raised it
		nextShot = os.clock() + random:NextNumber(1, 2),
		nextReact = 0,
		home = groundBelow(feet, model) or feet,
		stepTo = nil,
		stepAt = 0,
		nextFidget = os.clock() + random:NextNumber(0.3, 2.5), -- a group never moves in step
	}
	npcs[model] = npc
	count += 1
	model:SetAttribute("PoliceNpc", true)
	place(npc, npc.ground, standHeight)
	play(npc, "Idle")
	model.Destroying:Once(function()
		if npcs[model] then
			npcs[model] = nil
			count -= 1
		end
	end)
	return true
end

function PoliceNpcs.IsDead(model: Model): boolean
	return model:GetAttribute("Dead") == true
end

-- True while diving, running or getting up (no shooting).
function PoliceNpcs.IsBusy(model: Model): boolean
	local npc = npcs[model]
	return npc ~= nil and npc.mode ~= "Guard"
end

-- One step of the way to `spot` (an arrest: Server/PoliceOfficers calls it every tick), round the cars
-- and walls in between.
-- False when there is no way on from where they stand.
function PoliceNpcs.Approach(model: Model, spot: Vector3): boolean
	local npc = npcs[model]
	if not npc or npc.mode ~= "Guard" then
		return true
	end
	local way = flat(spot - npc.ground)
	if way.Magnitude < 0.5 then
		npc.home = npc.ground
		return true
	end
	groundParams.FilterDescendantsInstances = { npc.model }
	-- Straight there, else keep going round the same side of what is in the way.
	-- Turning back at most 70 degrees a step, or they would walk to and fro in front of it.
	local last = npc.detour or 0
	local side = if last < 0 then -1 else 1
	local first = math.max(math.abs(last) - 70, 0)
	for try = 0, 19 do -- long steps first, then short ones for a narrow gap
		local i = try % 10
		local reach = math.min(way.Magnitude, if try < 10 then 3 else 1.2)
		local turn = if i < 5 then (first + i * 35) * side else (i - 4) * -35 * side
		local stride = CFrame.Angles(0, math.rad(turn), 0) * way.Unit * reach
		local clear = not workspace:Raycast(npc.root.Position, stride + stride.Unit * 1.2, groundParams)
		if clear then
			for _, box in CarBoxes.List() do
				if math.abs(box.position.Y - npc.root.Position.Y) < 7 and CarBoxes.WayOut(npc.ground + stride, 1.3, box)
					-- already squeezed against it: stepping away from it is fine
					and not (CarBoxes.WayOut(npc.ground, 1.3, box) and stride:Dot(npc.ground - box.position) > 0)
				then
					clear = false
					break
				end
			end
		end
		if clear then
			npc.detour = turn
			npc.from = npc.ground
			npc.stepTo = groundBelow(npc.ground + stride, npc.model) or npc.ground + stride
			npc.home = npc.stepTo :: Vector3
			npc.stepAt = os.clock()
			npc.nextFidget = npc.stepAt + 2
			npc.approaching = true
			return true
		end
	end
	return false
end

-- Removes a roadblock / officer model, except a body: that despawns on its own.
function PoliceNpcs.Discard(model: Instance)
	if model:IsA("Model") and PoliceNpcs.IsDead(model) then
		return
	end
	-- Stop it acting at once (no more aiming or shooting), then fade it out (2026-11-26).
	if model:IsA("Model") and npcs[model] then
		npcs[model] = nil
		count -= 1
	end
	FadeOut.Model(model)
end

local function setupRagdollGroup()
	local ok = pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(RAGDOLL_GROUP) then
			PhysicsService:RegisterCollisionGroup(RAGDOLL_GROUP)
		end
		-- Bodies land on the road and bounce off barriers, but never bump cars.
		for _, group in PhysicsService:GetRegisteredCollisionGroups() do
			local name = group.name
			local collides = name == "Default" or name == "Barrier" or name == RAGDOLL_GROUP
			PhysicsService:CollisionGroupSetCollidable(RAGDOLL_GROUP, name, collides)
		end
	end)
	if not ok then
		warn("[PoliceNpcs] could not set up the ragdoll collision group")
	end
end

local function bodiesFolder(): Instance
	local folder = workspace:FindFirstChild("PoliceBodies")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "PoliceBodies"
		folder.Parent = workspace
	end
	return folder :: Instance
end

-- Knocks the officer down: a ragdoll flung with `impulse` (studs/s). `killer` gets the
-- credit (heat + takedown) when known.
function PoliceNpcs.Kill(model: Model, impulse: Vector3, killer: Player?)
	local npc = npcs[model]
	if not npc or PoliceNpcs.IsDead(model) then
		return
	end
	npcs[model] = nil
	count -= 1
	model:SetAttribute("Dead", true)
	for _, track in npc.tracks do
		track:Stop(0)
	end
	NpcRigs.Aim(model, false) -- arms off the gun, or they stay stiff on the ground
	-- Joints become loose ball sockets; the limbs collide with the road. Description-built
	-- rigs pose with AnimationConstraints and already carry the ball sockets: switch the
	-- animated joints off (the Root stays, keeping the hip on the root part). Classic
	-- Motor6D rigs get sockets made here.
	for _, joint in model:GetDescendants() do
		if joint:IsA("AnimationConstraint") and joint.Name ~= "Root" then
			joint.Enabled = false
		elseif joint:IsA("BallSocketConstraint") then
			joint.Enabled = true
		elseif joint:IsA("Motor6D") and joint.Name ~= "Root" and joint.Part0 and joint.Part1 then
			local a0 = Instance.new("Attachment")
			a0.CFrame = joint.C0
			a0.Parent = joint.Part0
			local a1 = Instance.new("Attachment")
			a1.CFrame = joint.C1
			a1.Parent = joint.Part1
			local socket = Instance.new("BallSocketConstraint")
			socket.Attachment0 = a0
			socket.Attachment1 = a1
			socket.LimitsEnabled = true
			socket.UpperAngle = if joint.Name == "Neck" then 40 else 70
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -40
			socket.TwistUpperAngle = 40
			socket.Parent = joint.Part1
			joint.Enabled = false
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CollisionGroup = RAGDOLL_GROUP
			if part ~= npc.root and not part:FindFirstChildOfClass("Weld") then
				part.CanCollide = true
			end
		end
	end
	-- Let the humanoid go limp (it stops balancing the body upright).
	npc.humanoid.EvaluateStateMachine = true
	npc.humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	npc.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	npc.humanoid.PlatformStand = true
	model.Parent = bodiesFolder()
	pcall(function()
		npc.root:SetNetworkOwner(nil) -- the server owns the fall (no client flings it)
	end)
	-- (Loose limbs would hold the hip back: every part gets the push.)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = impulse
		end
	end
	npc.root.AssemblyAngularVelocity =
		Vector3.new(random:NextNumber(-8, 8), random:NextNumber(-4, 4), random:NextNumber(-8, 8))
	table.insert(bodies, model)
	while #bodies > PoliceConfig.NpcBodyMax do
		local oldest = table.remove(bodies, 1)
		if oldest then
			oldest:Destroy()
		end
	end
	-- They stay down where they fell (Abdur 2026-12-30), until nobody is there to see them go.
	task.spawn(function()
		task.wait(PoliceConfig.NpcBodyLifetime / 2)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true -- at rest: costs no physics
			end
		end
		local seen = true
		while seen and model.Parent do
			task.wait(PoliceConfig.NpcBodyLifetime / 2)
			seen = false
			for _, player in Players:GetPlayers() do
				local car = Contract.GetPlayerCar(player)
				local body = car and car.PrimaryPart
				seen = seen
					or (body ~= nil and (body.Position - npc.root.Position).Magnitude < PoliceConfig.NpcBodyRange)
			end
		end
		local index = table.find(bodies, model)
		if index then
			table.remove(bodies, index)
		end
		model:Destroy()
	end)
	if killer then
		PoliceNpcs.Killed:Fire(killer, model, npc.kind)
	end
end

-- Burnt black: uniform, skin and gear, still smoking for a while.
local function char(model: Model)
	for _, d in model:GetDescendants() do
		if
			d:IsA("Clothing")
			or d:IsA("ShirtGraphic")
			or d:IsA("BodyColors")
			or d:IsA("Decal")
			or d:IsA("SurfaceAppearance")
		then
			d:Destroy()
		elseif d:IsA("SpecialMesh") then
			d.TextureId = ""
			d.VertexColor = Vector3.one
		elseif d:IsA("BasePart") then
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
			d.Color = d.Color:Lerp(CHAR_COLOR, 0.9)
			d.Material = Enum.Material.Slate
		end
	end
	local torso = model:FindFirstChild("UpperTorso")
	if torso then
		local fire = Instance.new("Fire")
		fire.Size, fire.Heat = 3, 5
		fire.Parent = torso
		local smoke = Instance.new("Smoke")
		smoke.Color, smoke.Opacity = Color3.fromRGB(40, 40, 40), 0.15
		smoke.Size, smoke.RiseVelocity = 1, 3
		smoke.Parent = torso
		Debris:AddItem(fire, 7)
		Debris:AddItem(smoke, 14)
	end
end

-- A police car that blew up (`thrown`) or burnt out: black, glass gone, every light dead. The figure
-- in the seat goes, and a burnt body comes out beside the car. The wreck itself is already scored.
function PoliceNpcs.BurnCar(car: Model, thrown: boolean)
	car:SetAttribute("Exploded", true) -- nothing left to blow up; Client/PoliceLights goes dark
	car:SetAttribute("LightsBroken", true) -- NightLights, CarLamps
	local seated = {}
	for _, part in car:GetDescendants() do
		if part:GetAttribute("Driver") then
			table.insert(seated, part)
		elseif part:IsA("BasePart") and part.Transparency < 1 then
			part.Color = part.Color:Lerp(CHAR_COLOR, 0.9)
			part.Reflectance = 0
			if part.Material == Enum.Material.Neon then
				part.Material = Enum.Material.SmoothPlastic
			elseif part.Name == "Glass" then
				part.Transparency = 1 -- blown out
			end
		end
	end
	local body = car.PrimaryPart
	if #seated == 0 or not body then
		return
	end
	for _, part in seated do
		part:Destroy()
	end
	local look = flat(body.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local side = look:Cross(Vector3.yAxis) * -1 -- the driver's side
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { car }
	local reach = body.Size.X / 2 + 2.5
	if workspace:Raycast(body.Position, side * reach, params) then
		side = -side -- a wall on that side: out of the other door
	end
	local outfit = car:GetAttribute("DriverOutfit")
	local at = body.Position + side * reach
	local model =
		NpcRigs.Standing(if typeof(outfit) == "string" then outfit else "County", CFrame.lookAt(at, at + look), false)
	if not model then
		return
	end
	model:SetAttribute("Burnt", true) -- no shout (Client/CityLife)
	model.Parent = bodiesFolder()
	if not PoliceNpcs.Register(model, { kind = "Officer" }) then
		model:Destroy() -- too many officers already: nothing left of this one
		return
	end
	local fling = if thrown then side * 24 + Vector3.new(0, 42, 0) else side * 7 + Vector3.new(0, 4, 0)
	PoliceNpcs.Kill(model, flat(body.AssemblyLinearVelocity) * 0.6 + fling, nil)
	char(model)
end

local function bodyPoints(npc: Npc): (Vector3, Vector3)
	local centre = npc.root.Position
	return centre - Vector3.new(0, npc.standHeight * 0.6, 0), centre + Vector3.new(0, 1.6, 0)
end

local function distanceToSegment(point: Vector3, a: Vector3, b: Vector3): (number, number)
	local ab = b - a
	local lengthSq = ab:Dot(ab)
	local t = if lengthSq > 0 then math.clamp((point - a):Dot(ab) / lengthSq, 0, 1) else 0
	return (a + ab * t - point).Magnitude, t
end

-- Takes `share` of an officer's life; true when that was the last of it.
local function wound(npc: Npc, share: number, impulse: Vector3, shooter: Player?): boolean
	npc.hurt = (npc.hurt or 0) + share
	if npc.hurt < 0.9999 then
		return false
	end
	PoliceNpcs.Kill(npc.model, impulse, shooter)
	return true
end

-- A shot from `from` to `to` (Server/Combat): the first living officer it passes through loses
-- `share` of their life. Returns where it hit them and whether they went down, or nil.
function PoliceNpcs.ShootRay(
	shooter: Player?,
	from: Vector3,
	to: Vector3,
	force: number,
	share: number
): (Vector3?, boolean)
	local best: Npc?, bestT = nil, math.huge
	for _, npc in npcs do
		local low, high = bodyPoints(npc)
		local d1, t1 = distanceToSegment(low, from, to)
		local d2, t2 = distanceToSegment(high, from, to)
		local d, t = math.min(d1, d2), if d1 < d2 then t1 else t2
		if d < HIT_RADIUS and t < bestT then
			best, bestT = npc, t
		end
	end
	if not best then
		return nil, false
	end
	local at = from + (to - from) * bestT
	local direction = (to - from).Unit
	return at, wound(best, share, direction * force + Vector3.new(0, 25, 0), shooter)
end

-- Every officer within `radius` of the line `a`-`b` loses `share` of their life (blasts, NULL's phase).
function PoliceNpcs.HitNear(shooter: Player?, a: Vector3, b: Vector3, radius: number, share: number)
	local near: { Npc } = {}
	for _, npc in npcs do
		if distanceToSegment(npc.root.Position, a, b) <= radius then
			table.insert(near, npc)
		end
	end
	for _, npc in near do
		local away = flat(npc.root.Position - a)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		wound(npc, share, away * 60 + Vector3.new(0, 45, 0), shooter)
	end
end

-- The player whose car is nearest `position` (within `range`), for blast credit.
local function nearestDriver(position: Vector3, range: number): Player?
	local best, bestDistance = nil, range
	for _, player in Players:GetPlayers() do
		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		if body then
			local distance = (body.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = player, distance
			end
		end
	end
	return best
end

-- Every Contract.Explode (car blow-ups, turret kills, tank shells, UFO lasers, fuel pumps).
local function onBlast(position: Vector3, radius: number)
	local reach = radius * PoliceConfig.NpcBlastKillRadius
	local victims = {}
	for model, npc in npcs do
		local offset = npc.root.Position - position
		if offset.Magnitude <= reach then
			table.insert(victims, { model = model, offset = offset })
		end
	end
	if #victims == 0 then
		return
	end
	local killer = nearestDriver(position, 120)
	for _, victim in victims do
		local away = flat(victim.offset)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		local strength = 70 * (1 - victim.offset.Magnitude / (reach + 1)) + 30
		PoliceNpcs.Kill(victim.model, away * strength + Vector3.new(0, strength * 0.8, 0), killer)
	end
end

type CarInfo = { player: Player, car: Model, body: BasePart, velocity: Vector3, size: Vector3 }

local function playerCars(): { CarInfo }
	local list = {}
	for _, player in Players:GetPlayers() do
		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		if car and body and not car:GetAttribute(Contract.Attributes.Wrecked) then
			local size = carSizes[car]
			if not size then
				size = car:GetExtentsSize()
				carSizes[car] = size
			end
			table.insert(list, {
				player = player,
				car = car,
				body = body,
				velocity = body.AssemblyLinearVelocity,
				size = size :: Vector3,
			})
		end
	end
	return list
end

-- Ran over: the car's box (stretched back by how far it moved this frame) covers the body.
local function runOverBy(npc: Npc, cars: { CarInfo }, dt: number): CarInfo?
	local minSpeed = Units.MphToStudsPerSecond(PoliceConfig.NpcRunOverMph)
	for _, info in cars do
		local speed = info.velocity.Magnitude
		if speed < minSpeed then
			continue
		end
		local relative = info.body.CFrame:PointToObjectSpace(npc.root.Position)
		local halfWidth = math.min(info.size.X, info.size.Z) / 2 + 1
		local halfLength = math.max(info.size.X, info.size.Z) / 2 + 1
		local travel = speed * dt + 1
		if
			math.abs(relative.X) < halfWidth
			and math.abs(relative.Y) < info.size.Y / 2 + npc.standHeight
			and relative.Z > -halfLength
			and relative.Z < halfLength + travel
		then
			return info
		end
	end
	return nil
end

-- A car about to hit them: returns the side to get out to (a flat unit vector), or nil.
local function threatFrom(npc: Npc, cars: { CarInfo }): Vector3?
	for _, info in cars do
		local velocity = flat(info.velocity)
		local speed = velocity.Magnitude
		if speed < Units.MphToStudsPerSecond(PoliceConfig.NpcRunOverMph) then
			continue
		end
		local offset = flat(npc.root.Position - info.body.Position)
		local heading = velocity / speed
		local ahead = offset:Dot(heading)
		if ahead <= 0 or ahead / speed > PoliceConfig.NpcReactTime then
			continue
		end
		local sideways = offset - heading * ahead
		local halfWidth = math.min(info.size.X, info.size.Z) / 2
		if sideways.Magnitude < halfWidth + 3 then
			local right = Vector3.new(-heading.Z, 0, heading.X)
			return if sideways:Dot(right) >= 0 then right else -right
		end
	end
	return nil
end

local function targetOf(npc: Npc, cars: { CarInfo }): CarInfo?
	local best, bestDistance = nil, math.huge
	for _, info in cars do
		if npc.target and info.player ~= npc.target then
			continue
		end
		local distance = (info.body.Position - npc.root.Position).Magnitude
		if distance < bestDistance then
			best, bestDistance = info, distance
		end
	end
	return best
end

local function guardShoot(npc: Npc, info: CarInfo, now: number)
	local distance = (info.body.Position - npc.root.Position).Magnitude
	if now < npc.nextShot or distance > PoliceConfig.NpcGuardRange or not wantedCheck(info.player) then
		return
	end
	local interval = PoliceConfig.NpcGuardShotInterval
	npc.nextShot = now + random:NextNumber(interval[1], interval[2])
	local mph = Units.StudsPerSecondToMph(info.velocity.Magnitude)
	-- Pistols and rifles have their own aim (Config.Police.Pistol*, NpcGuard*).
	local rifle = NpcRigs.HasRifle(npc.model)
	local best = if rifle then PoliceConfig.NpcGuardHitChance else PoliceConfig.PistolHitChance
	local worst = if rifle then PoliceConfig.OfficerMinHitChance else PoliceConfig.PistolMinHitChance
	local wide = if rifle then 6 else PoliceConfig.PistolMissSpread
	local chance = math.clamp(best - mph / 220 - distance / 400, worst, best)
	local hit = random:NextNumber() < chance
	NpcRigs.Recoil(npc.model)
	local muzzle = NpcRigs.Muzzle(npc.model) or npc.root.Position + Vector3.new(0, 1.2, 0)
	local aim = info.body.Position
	local endPoint = if hit
		then aim + Vector3.new(random:NextNumber(-1.5, 1.5), random:NextNumber(-0.5, 0.8), random:NextNumber(-1.5, 1.5))
		else aim + (aim - muzzle).Unit * random:NextNumber(4, 12) + Vector3.new(
			random:NextNumber(-wide, wide),
			random:NextNumber(-1, wide / 2),
			random:NextNumber(-wide, wide)
		)
	local parent = npc.model.Parent or workspace
	PoliceNpcs.Tracer(muzzle, endPoint, parent)
	if hit then
		PoliceNpcs.Sparks(endPoint, parent)
		local player = info.player
		player:SetAttribute("AbdurOfficerHits", (tonumber(player:GetAttribute("AbdurOfficerHits")) or 0) + 1)
		Lethal.Hurt(player, PoliceConfig.NpcGuardHitDamage, "POLICE", muzzle)
	end
end

local function setMode(npc: Npc, mode: Mode, now: number)
	npc.mode = mode
	npc.modeAt = now
	npc.stepTo = nil
	if mode == "Guard" then
		-- Back on their feet after a dive or a run: stand on the road where they ended up.
		npc.ground = groundBelow(npc.ground, npc.model) or npc.ground
		npc.home = npc.ground
	end
end

-- Something small every few seconds: a couple of steps around their post, a glance about,
-- or pointing at the driver. With the gun up they only shift their feet.
local function fidget(npc: Npc, now: number, watching: boolean)
	if npc.stepTo or now < npc.nextFidget then
		return
	end
	npc.nextFidget = now + random:NextNumber(1.8, 4.5)
	if npc.aiming or random:NextNumber() < 0.45 then
		local angle = random:NextNumber(0, 2 * math.pi)
		local spot = npc.home
			+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(0.7, 1) * STEP_RANGE
		local way = flat(spot - npc.ground)
		if way.Magnitude < 0.6 then
			return
		end
		for _, other in npcs do
			if other ~= npc and flat((other.stepTo or other.ground) - spot).Magnitude < 3.2 then
				return -- somebody is standing there
			end
		end
		groundParams.FilterDescendantsInstances = { npc.model }
		if workspace:Raycast(npc.root.Position, way + way.Unit * 1.2, groundParams) then
			return -- a car or a wall is in the way
		end
		npc.from = npc.ground
		npc.stepTo = groundBelow(spot, npc.model) or spot
		npc.stepAt = now
	else
		local track = npc.tracks[if watching and random:NextNumber() < 0.6 then "Point" else "Look"]
		if track then
			track:Play(0.25)
		end
	end
end

-- Threats, facing and shooting (every LOGIC_STEP).
local function think(npc: Npc, cars: { CarInfo }, now: number)
	if npc.mode ~= "Guard" or now < npc.nextReact then
		return
	end
	local side = threatFrom(npc, cars)
	if side then
		npc.nextReact = now + 1.5
		if random:NextNumber() >= PoliceConfig.NpcDodgeChance then
			setMode(npc, "Stunned", now) -- froze in the headlights
			setAim(npc, false)
			return
		end
		setAim(npc, false)
		npc.from = npc.ground
		if random:NextNumber() < PoliceConfig.NpcFleeChance then
			npc.to = npc.ground + side * FLEE_SPEED * FLEE_TIME
			npc.yaw = yawTowards(side)
			setMode(npc, "Flee", now)
			play(npc, "Run")
		else
			npc.to = npc.ground + side * DIVE_DISTANCE
			npc.yaw = yawTowards(side)
			setMode(npc, "Dive", now)
			play(npc, "Fall")
		end
	end
end

-- Turns towards the target car, aims while they're wanted, and (guards) shoots.
local function face(npc: Npc, cars: { CarInfo }, dt: number, now: number)
	local info = targetOf(npc, cars)
	local direction = if info then flat(info.body.Position - npc.root.Position) else Vector3.zero
	if info and direction.Magnitude > 0.5 and direction.Magnitude < PoliceConfig.NpcGuardRange * 1.4 then
		local delta = (yawTowards(direction) - npc.yaw + math.pi) % (2 * math.pi) - math.pi
		local turn = math.clamp(delta, -TURN_RATE * dt, TURN_RATE * dt)
		npc.yaw += turn
		local wanted = wantedCheck(info.player)
		setAim(npc, wanted or npc.kind == "Officer")
		fidget(npc, now, true)
		if npc.kind == "Guard" and math.abs(delta) < 0.35 then
			guardShoot(npc, info, now)
		end
		if not npc.stepTo and math.abs(turn) < 1e-4 and (npc.root.Position - npc.lastSet).Magnitude < 0.01 then
			return -- already facing it: no need to move the root this frame
		end
	else
		setAim(npc, npc.kind == "Officer")
		fidget(npc, now, false)
	end
	local spot = npc.stepTo
	if spot then
		local alpha = math.min((now - npc.stepAt) * (if npc.approaching then APPROACH_SPEED else STEP_SPEED) / math.max((spot - npc.from).Magnitude, 0.1), 1)
		npc.ground = npc.from:Lerp(spot, alpha)
		if alpha >= 1 then
			npc.stepTo = nil
			npc.approaching = nil
		end
	end
	place(npc, npc.ground, npc.standHeight)
end

-- Nobody stands in a car: one parking or rolling up to them moves them aside.
local BODY_RADIUS = 1.2
local function stepAside(npc: Npc)
	for _, box in CarBoxes.List() do
		if math.abs(box.position.Y - npc.root.Position.Y) > 7 then
			continue
		end
		local out = CarBoxes.WayOut(npc.ground, BODY_RADIUS, box)
		if out then
			npc.ground += out
			npc.home += out
			npc.from += out
			npc.to += out
			npc.stepTo = nil
			if npc.mode == "Guard" or npc.mode == "Stunned" then
				place(npc, npc.ground, npc.standHeight)
			end
		end
	end
end

-- Moves one NPC this frame.
local function step(npc: Npc, cars: { CarInfo }, dt: number, now: number, thinkNow: boolean)
	-- Moved from outside (the highway loop shifts the whole chase): follow.
	local moved = npc.root.Position - npc.lastSet
	if moved.Magnitude > 5 then
		npc.ground += moved
		npc.from += moved
		npc.to += moved
		npc.home += moved
		npc.stepTo = npc.stepTo and npc.stepTo + moved
	end
	local hitBy = runOverBy(npc, cars, dt)
	if hitBy then
		-- Thrown like the walkers (Client/CityLife): along the car's path, a little to the side.
		local along = flat(hitBy.velocity)
		local right = hitBy.body.CFrame.RightVector
		local side = if (npc.root.Position - hitBy.body.Position):Dot(right) >= 0 then 1 else -1
		local launch = along * 0.75 + right * side * along.Magnitude * 0.18
		if launch.Magnitude > 140 then
			launch = launch.Unit * 140
		end
		local fling = launch + Vector3.new(0, 38 + along.Magnitude * 0.12, 0)
		PoliceNpcs.Kill(npc.model, fling, hitBy.player)
		return
	end
	stepAside(npc)
	local elapsed = now - npc.modeAt
	if thinkNow then
		NpcRigs.Aim(npc.model, npc.aiming) -- keeps the arms right if the humanoid rebuilt its joints
	end
	if npc.mode == "Guard" then
		if thinkNow then
			think(npc, cars, now)
		end
		if npc.mode == "Guard" then
			play(npc, if not npc.stepTo then "Idle" elseif npc.approaching then "Run" else "Walk")
			face(npc, cars, dt, now)
		end
	elseif npc.mode == "Stunned" then
		if elapsed > 1 then
			setMode(npc, "Guard", now)
		end
	elseif npc.mode == "Dive" then
		local alpha = math.min(elapsed / DIVE_TIME, 1)
		npc.ground = npc.from:Lerp(npc.to, alpha)
		local arc = math.sin(alpha * math.pi) * 1.5
		local height = npc.standHeight + (LYING_HEIGHT - npc.standHeight) * alpha + arc
		place(npc, npc.ground, height, CFrame.Angles(-math.rad(85) * alpha, 0, 0))
		if alpha >= 1 then
			setMode(npc, "Lie", now)
			play(npc, nil)
		end
	elseif npc.mode == "Lie" then
		place(npc, npc.ground, LYING_HEIGHT, CFrame.Angles(-math.rad(85), 0, 0))
		if elapsed > LIE_TIME then
			setMode(npc, "GetUp", now)
		end
	elseif npc.mode == "GetUp" then
		local alpha = math.min(elapsed / GETUP_TIME, 1)
		local height = LYING_HEIGHT + (npc.standHeight - LYING_HEIGHT) * alpha
		place(npc, npc.ground, height, CFrame.Angles(-math.rad(85) * (1 - alpha), 0, 0))
		if alpha >= 1 then
			setMode(npc, "Guard", now)
		end
	elseif npc.mode == "Flee" then
		local alpha = math.min(elapsed / FLEE_TIME, 1)
		npc.ground = npc.from:Lerp(npc.to, alpha)
		place(npc, npc.ground, npc.standHeight)
		if alpha >= 1 then
			setMode(npc, "Guard", now)
		end
	end
end

-- Police passes its wanted test, so guards only shoot at wanted players.
function PoliceNpcs.SetWantedCheck(check: (Player) -> boolean)
	wantedCheck = check
end

local started = false
function PoliceNpcs.Start()
	if started then
		return
	end
	started = true
	setupRagdollGroup()
	bodiesFolder() -- Client/CityLife listens there for the shout

	workspace.ChildAdded:Connect(function(child)
		if child:IsA("Explosion") and count > 0 then
			-- CrashPhysics sets BlastRadius to 0.6 x the Contract.Explode radius.
			onBlast(child.Position, child.BlastRadius / 0.6)
		end
	end)

	Contract.CarExploded:Connect(function(car: Model)
		if CollectionService:HasTag(car, Names.Tags.PoliceCar) then
			PoliceNpcs.BurnCar(car, true)
		end
	end)

	local sinceThink = 0
	RunService.Heartbeat:Connect(function(dt)
		if count == 0 then
			return
		end
		sinceThink += dt
		local thinkNow = sinceThink >= LOGIC_STEP
		if thinkNow then
			sinceThink = 0
		end
		local cars = playerCars()
		local now = os.clock()
		for model, npc in npcs do
			if not model.Parent then
				continue
			end
			step(npc, cars, dt, now, thinkNow)
		end
	end)
end

return PoliceNpcs
