--!strict
-- Brings the army's tanks to life on this client (Abdur 2026-12-30): the turret and gun follow the
-- player, the gun kicks back when it fires and rocks the hull, wheels and tracks run with the road.
-- The server moves one part and says where the gun points (AimYaw, AimPitch) and how often it has
-- fired (Shots); everything else hangs on that part by its joints, which only move here.
local RunService = game:GetService("RunService")
local Quality = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur").Quality)

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local NEAR = 900
local LINK = 0.4225 -- studs from one track link to the next
local LINKS_PER_FRAME = 0.35 -- faster than this and they would seem to run backwards
local FRONT, REAR = Vector3.new(0, 1.42, -7.7), Vector3.new(0, 1.42, 7.6) -- the end wheels
local TRACK_RADIUS, WHEEL_RADIUS = 1.4, 0.84
local KICK = 1.35 -- studs the gun slides back
local ROCK = 0.35 -- radians/s it knocks the hull

type Joint = { weld: Weld, rest: CFrame, pivot: CFrame }
type Rig = {
	model: Model,
	root: BasePart,
	hull: Joint,
	turret: Joint,
	gun: Joint,
	wheels: { Joint },
	low: Joint,
	top: Joint,
	front: Joint,
	rear: Joint,
	dust: { ParticleEmitter },
	exhaust: { ParticleEmitter },
	last: Vector3,
	speed: number,
	roll: number,
	links: number,
	yaw: number,
	pitch: number,
	shots: number,
	fired: number,
	rock: number,
	rockSpeed: number,
}

local TankRig = {}
local rigs: { [Model]: Rig } = {}

-- `parentAt`: where the part it hangs on sits in the model. `point`: what it turns about.
local function joint(part: BasePart, parentAt: CFrame, point: Vector3?): Joint
	local weld = part:WaitForChild("Joint") :: Weld
	local pivot = if point then CFrame.new(parentAt:PointToObjectSpace(point)) else CFrame.new(weld.C0.Position)
	return { weld = weld, rest = weld.C0, pivot = pivot }
end

local function turn(j: Joint, by: CFrame)
	j.weld.C0 = j.pivot * by * j.pivot:Inverse() * j.rest
end

local function smoke(root: BasePart, at: Vector3, color: Color3, size: number, life: number): ParticleEmitter
	local spot = Instance.new("Attachment")
	spot.Position = root.PivotOffset:PointToWorldSpace(at)
	spot.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new(size, size * 4)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.2, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Speed = NumberRange.new(2, 5)
	e.SpreadAngle = Vector2.new(30, 30)
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-40, 40)
	e.Drag = 1.5
	e.Rate = 0
	e.Parent = spot
	return e
end

local function step(rig: Rig, dt: number, now: number)
	local root = rig.root
	local cf = root.CFrame
	-- The road: one smooth speed out of the server's uneven steps.
	local moved = (cf.Position - rig.last):Dot(cf.LookVector)
	rig.last = cf.Position
	local before = rig.speed
	if math.abs(moved) < 40 then
		rig.speed += (moved / dt - rig.speed) * math.min(dt * 7, 1)
	end
	local pace = math.clamp(rig.speed, -70, 70) -- wheels blur beyond this
	rig.roll = (rig.roll + pace * dt / WHEEL_RADIUS) % (2 * math.pi)
	for _, wheel in rig.wheels do
		turn(wheel, CFrame.Angles(-rig.roll, 0, 0))
	end
	rig.links = (rig.links + math.clamp(rig.speed * dt / LINK, -LINKS_PER_FRAME, LINKS_PER_FRAME)) % 1
	local slide = (rig.links - 0.5) * LINK
	rig.low.weld.C0 = rig.low.rest * CFrame.new(0, 0, slide)
	rig.top.weld.C0 = rig.top.rest * CFrame.new(0, 0, -slide)
	turn(rig.front, CFrame.Angles(-slide / TRACK_RADIUS, 0, 0))
	turn(rig.rear, CFrame.Angles(-slide / TRACK_RADIUS, 0, 0))

	-- The gun.
	local yaw, pitch = rig.model:GetAttribute("AimYaw") or 0, rig.model:GetAttribute("AimPitch") or 0
	local ease = math.min(dt * 9, 1)
	rig.yaw += ((yaw - rig.yaw + math.pi) % (2 * math.pi) - math.pi) * ease
	rig.pitch += (pitch - rig.pitch) * ease
	local shots = rig.model:GetAttribute("Shots") or 0
	if shots ~= rig.shots then
		rig.shots, rig.fired = shots, now
		rig.rockSpeed += ROCK
	end
	local since = now - rig.fired
	local back = if since < 0.05 then since / 0.05 else math.exp(-(since - 0.05) * 3.6)
	turn(rig.turret, CFrame.Angles(0, rig.yaw, 0))
	turn(rig.gun, CFrame.Angles(rig.pitch, 0, 0) * CFrame.new(0, 0, KICK * back))

	-- The hull on its springs: knocked by the gun, squatting when it pulls away, dipping when it brakes.
	rig.rockSpeed += (-90 * rig.rock - 8 * rig.rockSpeed) * dt
	rig.rock += rig.rockSpeed * dt
	local pull = (rig.speed - before) / dt
	local squat = math.clamp(pull * 0.0002, -0.012, 0.012)
	turn(rig.hull, CFrame.Angles(squat + rig.rock * math.cos(rig.yaw), 0, -rig.rock * math.sin(rig.yaw)))

	local budget = if Quality.Get().low then 0.35 else 1
	for _, e in rig.dust do
		e.Rate = math.clamp(math.abs(rig.speed) * 0.35 - 2, 0, 26) * budget
	end
	for _, e in rig.exhaust do
		e.Rate = (5 + math.clamp(pull * 0.2, 0, 14)) * budget
	end
end

function TankRig.Attach(item: Instance)
	if not item:IsA("Model") or not item:IsDescendantOf(workspace) or rigs[item] then
		return
	end
	local root = item:WaitForChild("TankHitbox", 5) :: BasePart?
	if not root then
		return
	end
	local function get(name: string): BasePart
		return item:WaitForChild(name) :: BasePart
	end
	local rootAt = root.PivotOffset:Inverse() -- in the model, whose pivot is on the road
	local hull = joint(get("H_Hull"), rootAt, Vector3.new(0, 1.4, 0))
	local hullAt = rootAt * hull.rest
	local turret = joint(get("T_Turret"), hullAt, Vector3.zero)
	local gun = joint(get("T_Barrel"), hullAt * turret.rest, item:GetAttribute("Trunnion"))
	local wheels = {}
	for i = 1, 9 do
		table.insert(wheels, joint(get("H" .. i), rootAt))
		if i < 9 then
			table.insert(wheels, joint(get("W" .. i), rootAt))
		end
	end
	local rig: Rig = {
		model = item,
		root = root,
		hull = hull,
		turret = turret,
		gun = gun,
		wheels = wheels,
		low = joint(get("K_Low"), rootAt),
		top = joint(get("K_Top"), rootAt),
		front = joint(get("K_Front"), rootAt, FRONT),
		rear = joint(get("K_Rear"), rootAt, REAR),
		dust = {},
		exhaust = {},
		last = root.Position,
		speed = 0,
		roll = 0,
		links = 0,
		yaw = item:GetAttribute("AimYaw") or 0,
		pitch = 0,
		shots = item:GetAttribute("Shots") or 0,
		fired = -10,
		rock = 0,
		rockSpeed = 0,
	}
	for _, side in { -1, 1 } do
		table.insert(rig.dust, smoke(root, Vector3.new(side * 4.1, 0.6, 8.6), Color3.fromRGB(150, 140, 122), 1.6, 1.4))
		table.insert(rig.exhaust, smoke(root, Vector3.new(side * 3, 3.4, 9), Color3.fromRGB(62, 60, 60), 0.6, 1.1))
	end
	rigs[item] = rig
end

function TankRig.Start()
	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		local now = os.clock()
		for model, rig in rigs do
			if not model:IsDescendantOf(workspace) then
				rigs[model] = nil
			elseif camera and (camera.CFrame.Position - rig.root.Position).Magnitude < NEAR then
				step(rig, math.clamp(dt, 1 / 240, 1 / 30), now)
			end
		end
	end)
end

return TankRig
