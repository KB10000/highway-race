-- Decides when cars need their lamps and draws the soft glow round them.
--   * Lamps go on at night (as before), in fog, in rain and inside the tunnel. This script writes the
--     attribute "LampsOn" on each car near the camera, on this client only. Client/NightLights,
--     Client/CarLights and Client/CarRig (Nafis) read it next to Lighting "IsNight".
--   * Fog and rain scatter light, so each lamp gets a soft glow that grows with the weather.
--     On a clear night it stays small. You see it from the side the lamp points at.
-- The glow is additive soft particles, not a picture on a card: nothing gets cut off at the road.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Highway = require(ReplicatedStorage.Shared.Highway)
local Quality = require(ReplicatedStorage.Abdur.Quality)
local BrakeColour = require(ReplicatedStorage.Abdur.BrakeColour)
local Rigs = require(ReplicatedStorage.Nafis.Rigs)

local CarLamps = {}

local TAGS = { "TrafficCar", "PlayerCar", "PoliceCar" }
local FOG_ON, RAIN_ON = 0.2, 0.3 -- Lighting "Fog" / "Rain" from which cars drive with lamps on
local LAMP_RANGE = 700 -- studs from the camera
local GLOW_RANGE = 420
local CARS, CARS_LOW = 12, 4 -- cars that may glow at once
local SCAN, STEP = 0.5, 0.1

local SOFT = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local WHITE = Color3.fromRGB(255, 244, 222)
local RED = Color3.fromRGB(255, 34, 22)

type Lamp = { halo: ParticleEmitter, core: ParticleEmitter, at: Vector3, out: number, size: number, shown: number }
type Glow = { car: Model, body: BasePart, lamps: { Lamp }, used: boolean, front: number, rear: Color3 }
local glows: { [Model]: Glow } = {}
local started = false

local function level(name: string): number
	local value = Lighting:GetAttribute(name)
	return if type(value) == "number" then math.clamp(value, 0, 1) else 0
end

local function inTunnel(position: Vector3, from: number, to: number): boolean
	local along = Highway.GetDistanceAlong(position)
	if along <= from or along >= to then
		return false
	end
	local side = Highway.GetLateralOffset(position)
	return side > -126 and side < 44 and position.Y < Highway.Origin.Y + Highway.GetElevation(along) + 24
end

local function tunnelRange(): (number?, number?)
	local root = workspace:FindFirstChild("Nafis")
	local tunnel = root and root:FindFirstChild("Tunnel")
	if tunnel then
		local from, to = tunnel:GetAttribute("Start"), tunnel:GetAttribute("End")
		if type(from) == "number" and type(to) == "number" then
			return from, to
		end
	end
	return nil, nil
end

-- Where a lamp part sits in the body's frame: its middle, half its width and half its length.
local function box(body: BasePart, part: BasePart): (Vector3, number, number)
	local cf, half = body.CFrame:ToObjectSpace(part.CFrame), part.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	return cf.Position,
		math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z,
		math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
end

local function find(car: Model, body: BasePart, names: { string }): BasePart?
	for _, name in names do
		local part = car:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local _, _, long = box(body, part)
			-- Some lamp meshes hold both ends of the car: their middle says nothing.
			if long < body.Size.Z / 4 then
				return part
			end
		end
	end
	return nil
end

-- The lamp is drawn a little towards the camera, so the bumper doesn't cut into the glow.
local function emitter(parent: Attachment, colour: Color3, offset: number): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	new.Texture = SOFT
	new.Color = ColorSequence.new(colour)
	new.LightEmission = 1
	new.LightInfluence = 0
	new.LockedToPart = true
	new.Speed = NumberRange.new(0)
	new.Lifetime = NumberRange.new(0.6)
	new.Rate = 7
	new.ZOffset = offset
	new.Enabled = false
	new.Parent = parent
	return new
end

-- A car with a rig says where its lamps shine from (Beams, in the rig's space, driver's side given as +X).
-- Lamps that sweep round the corner need it: the middle of their box is behind the glass.
local function beamSpot(car: Model, body: BasePart, beam: string): Vector3?
	local rig = Rigs.Get(car)
	local data = rig and rig.Beams and rig.Beams[beam]
	local shell = rig and rig.Anchor and car:FindFirstChild("Body", true)
	if not data or not shell or not shell:IsA("BasePart") then
		return nil
	end
	return body.CFrame:PointToObjectSpace(shell.CFrame * (data.At - rig.Anchor.At))
end

local function lamps(
	body: BasePart,
	part: BasePart,
	out: number,
	colour: Color3,
	size: number,
	list: { Lamp },
	spot: Vector3?
)
	local middle, wide, long = box(body, part)
	for _, side in { -1, 1 } do
		local at = if spot
			then Vector3.new(side * math.abs(spot.X), spot.Y, spot.Z)
			else Vector3.new(middle.X + side * wide * 0.78, middle.Y, middle.Z + out * long * 0.3)
		local attachment = Instance.new("Attachment")
		attachment.Name = "LampGlow"
		attachment.Position = at
		attachment.Parent = body
		local halo, core = emitter(attachment, colour, 3), emitter(attachment, colour, 3.2)
		table.insert(list, { halo = halo, core = core, at = at, out = out, size = size, shown = 0 })
	end
end

local function build(car: Model, body: BasePart): Glow
	local list: { Lamp } = {}
	local head = find(car, body, { "Headlights", "LowBeam", "HeadlightLens", "Lens" })
	local tail = find(car, body, { "Taillights", "RunningLights", "TailLens" })
	-- The front of a car body is -Z; the lamps themselves say so for the odd one that is turned.
	local front = -1
	if head then
		front = if box(body, head).Z <= 0 then -1 else 1
	elseif tail then
		front = if box(body, tail).Z > 0 then -1 else 1
	end
	if head then
		lamps(body, head, front, WHITE, 3.4, list, beamSpot(car, body, "Low"))
	end
	if tail then
		lamps(body, tail, -front, RED, 2.6, list, beamSpot(car, body, "Brake"))
	end
	local glow: Glow = { car = car, body = body, lamps = list, used = false, front = front, rear = RED }
	glows[car] = glow
	return glow
end

-- About four particles overlap, each fading in and out, so together they hold still.
local function pulse(strength: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 1 - strength),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function show(lamp: Lamp, strength: number, weather: number)
	strength = math.floor(strength * 20 + 0.5) / 20
	if strength == lamp.shown then
		return
	end
	lamp.shown = strength
	lamp.halo.Enabled, lamp.core.Enabled = strength > 0, strength > 0
	if strength > 0 then
		lamp.halo.Transparency, lamp.core.Transparency = pulse(0.3 * strength), pulse(0.45 * strength)
		lamp.halo.Size = NumberSequence.new(lamp.size * (0.6 + 0.9 * weather))
		lamp.core.Size = NumberSequence.new(lamp.size * 0.45)
	end
end

local function drop(car: Model)
	local glow = glows[car]
	if glow then
		glows[car] = nil
		for _, lamp in glow.lamps do
			local attachment = lamp.halo.Parent
			if attachment then
				attachment:Destroy()
			end
		end
	end
end

-- Brake light colour from the tuning shop.
local function tint(glow: Glow)
	local rear = BrakeColour.Of(glow.car) or RED
	if rear == glow.rear then
		return
	end
	glow.rear = rear
	for _, lamp in glow.lamps do
		if lamp.out ~= glow.front then
			lamp.halo.Color, lamp.core.Color = ColorSequence.new(rear), ColorSequence.new(rear)
		end
	end
end

local near: { { car: Model, body: BasePart, d: number } } = {}
local function scan(camPos: Vector3)
	local dark = Lighting:GetAttribute("IsNight") == true
	local everywhere = dark or level("Fog") >= FOG_ON or level("Rain") >= RAIN_ON
	local from, to = tunnelRange()
	table.clear(near)
	for _, tag in TAGS do
		for _, car in CollectionService:GetTagged(tag) do
			local body = car:IsA("Model") and car.PrimaryPart
			if not body then
				continue
			end
			local d = (body.Position - camPos).Magnitude
			local on = d < LAMP_RANGE
				and (everywhere or (from ~= nil and to ~= nil and inTunnel(body.Position, from, to)))
			if (car:GetAttribute("LampsOn") == true) ~= on then
				car:SetAttribute("LampsOn", if on then true else nil)
			end
			if
				on
				and d < GLOW_RANGE
				and car:GetAttribute("LightsBroken") ~= true
				and car:GetAttribute("EngineOff") ~= true
			then
				table.insert(near, { car = car :: Model, body = body, d = d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for _, glow in glows do
		glow.used = false
	end
	local most = if Quality.Get().low then CARS_LOW else CARS
	for i = 1, math.min(most, #near) do
		local car, body = near[i].car, near[i].body
		local glow = glows[car]
		if glow and (glow.body ~= body or #glow.lamps == 0) then
			drop(car) -- streamed out and back, or its lamps had not arrived yet
			glow = nil :: any
		end
		glow = glow or build(car, body)
		glow.used = true
		tint(glow)
	end
end

local function draw(camPos: Vector3)
	local weather = math.max(level("Fog"), level("Rain") * 0.7)
	local base = 0.55 + 0.45 * weather
	for _, glow in glows do
		for _, lamp in glow.lamps do
			local strength = 0
			if glow.used then
				local cf = glow.body.CFrame
				local to = camPos - cf * lamp.at
				local facing = (cf.LookVector * -lamp.out):Dot(to.Unit)
				local fade = math.clamp((GLOW_RANGE - to.Magnitude) / 80, 0, 1)
				strength = base * fade * math.clamp((facing - 0.05) / 0.5, 0, 1)
			end
			show(lamp, strength, weather)
		end
	end
end

function CarLamps.Start()
	if started then
		return
	end
	started = true
	for _, tag in TAGS do
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(car)
			drop(car :: Model)
		end)
	end
	local sinceScan, sinceDraw = SCAN, 0
	RunService.Heartbeat:Connect(function(dt)
		sinceScan += dt
		sinceDraw += dt
		if sinceDraw < STEP then
			return
		end
		sinceDraw = 0
		local camera = workspace.CurrentCamera
		local camPos = if camera then camera.CFrame.Position else Vector3.zero
		if sinceScan >= SCAN then
			sinceScan = 0
			scan(camPos)
		end
		draw(camPos)
	end)
end

return CarLamps
