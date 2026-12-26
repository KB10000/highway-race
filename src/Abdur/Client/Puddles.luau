--!strict
-- Puddles in the gutters (Abdur's list, 2026-12-26), drawn on this client only. They fill while it
-- rains, dry up slowly, and a few small ones stay on dry nights.
-- Every lamp, signal and car light near a puddle is mirrored in it: the reflection sits where a real
-- mirror would show it from this camera, smeared towards you, and ends where the water ends.
-- A puddle is only placed where the road under all of it is flat, so none sticks through a kerb.
-- Streets only: freeways and farm lanes have a painted line along the edge, just where the water would be.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))

local Puddles = {}

local CELL = 24 -- studs: one puddle at most in each square of this size
local CHANCE = 0.7
local STAY = 0.4 -- share of the puddles that is still there on a dry night
local NIGHT_SIZE = 0.6
local RANGE, RANGE_LOW = 130, 70
local MOST, MOST_LOW = 26, 8
local BEAMS, BEAMS_LOW = 45, 10
local FILL, DRY = 25, 150 -- seconds
local TOP = 0.06 -- studs the water stands over the road
local FLAT = 0.04 -- studs the road may differ under a puddle
local STREET = 40 -- studs: narrower roads are lanes
local LIGHT_RANGE = 170
local SOFT = "rbxasset://textures/particles/explosion01_implosion_main.dds" -- plain soft dot
local CAR_TAGS = { "TrafficCar", "PlayerCar", "PoliceCar" }
local NIGHT_WATER, DAY_WATER = Color3.fromRGB(42, 47, 62), Color3.fromRGB(84, 87, 90)
local LAID = CFrame.Angles(math.pi / 2, 0, 0) -- lays a beam flat on the road
local DAMP = Color3.fromRGB(12, 11, 14)
local WINDOWS = 70 -- lit windows a puddle remembers, each way
local WINDOW_RANGE = 90 -- studs: further off a puddle only shows lamps
local WINDOW_GAP = 7 -- studs between two windows
local WINDOWS_SEEN = 6 -- in one puddle at a time (more add up to white)
local WARM, COOL = Color3.fromRGB(255, 168, 62), Color3.fromRGB(96, 150, 255)

type Light = { at: Vector3, colour: Color3, size: number, power: number }
type Puddle = {
	key: string,
	ground: BasePart, -- the road it lies on
	frame: CFrame, -- middle on the road, X along the water, Y up
	x: number, -- half sizes of the main pool
	z: number,
	lobes: { { part: Part, x: number, z: number, at: Vector3 } },
	damp: Beam,
	ahead: { Light }, -- windows seen past +X, and past -X
	behind: { Light },
	stays: boolean,
	shown: number,
	night: boolean?,
}
type Streak = { beam: Beam, ripple: Beam, a: Attachment, b: Attachment, on: boolean }

local home: Folder
local holder: Part
local puddles: { [string]: Puddle | false } = {}
local count = 0
local lights: { Light } = {}
local streaks: { Streak } = {}
local wet = 0
local cast = RaycastParams.new()
cast.FilterType = Enum.RaycastFilterType.Exclude

local function ghost(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

------------------------------------------------------------------------------------------------
-- Finding a place

local skip: { Instance } = {}
-- The road under a point; cars and people standing on it don't count.
local function road(x: number, y: number, z: number): (Vector3?, Vector3?, BasePart?)
	for _ = 1, 6 do
		cast.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, -30, 0), cast)
		if not hit then
			return nil, nil
		end
		if CollectionService:HasTag(hit.Instance, "Road") then
			return hit.Position, hit.Normal, hit.Instance :: BasePart
		end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		local moves = false
		while model do
			if model:FindFirstChildOfClass("Humanoid") then
				moves = true
			end
			for _, tag in CAR_TAGS do
				moves = moves or CollectionService:HasTag(model, tag)
			end
			if moves then
				break
			end
			model = model:FindFirstAncestorOfClass("Model")
		end
		if not moves or not model then
			return nil, nil
		end
		table.insert(skip, model)
	end
	return nil, nil
end

-- Crossings and stop lines are painted a little above the road and would cut through the water.
local paint: { [BasePart]: boolean } = {}
local function onPaint(at: Vector3, reach: number): boolean
	for part in paint do
		local l = part.CFrame:PointToObjectSpace(at)
		if
			math.abs(l.X) < part.Size.X / 2 + reach
			and math.abs(l.Z) < part.Size.Z / 2 + reach
			and math.abs(l.Y) < 3
		then
			return true
		end
	end
	return false
end

local function nearOther(found: { Light }, at: Vector3): boolean
	for _, light in found do
		if (light.at - at).Magnitude < WINDOW_GAP then
			return true
		end
	end
	return false
end

-- The buildings a driver sees in this puddle: looks up along the street once and keeps the spots it
-- meets as lit windows, in the two colours of the city's windows. Most drivers look nearly along it.
local function windowsNear(frame: CFrame, random: Random, ahead: number): { Light }
	local found: { Light } = {}
	local from = frame.Position + frame.UpVector
	for _ = 1, 110 do
		if #found >= WINDOWS then
			break
		end
		local turn = math.rad((2 + 28 * random:NextNumber() ^ 2) * (if random:NextNumber() < 0.5 then -1 else 1))
		local rise = math.tan(math.rad(random:NextNumber(7, 34)))
		local way = frame:VectorToWorldSpace(Vector3.new(math.cos(turn) * ahead, rise, math.sin(turn))).Unit
		local hit = workspace:Raycast(from, way * 320, cast)
		local at = hit and frame:PointToObjectSpace(hit.Position)
		-- (closer than 35 studs it is a tree or a pole)
		if
			hit
			and at
			and at.Y > 9
			and hit.Distance > 35
			and hit.Instance.Transparency < 0.9
			and not nearOther(found, at)
		then
			local warm = random:NextNumber() < 0.65
			table.insert(found, {
				at = at,
				colour = if warm then WARM else COOL,
				size = random:NextNumber(1.2, 2.2),
				power = random:NextNumber(0.35, 0.7),
			})
		end
	end
	return found
end

local SIDES = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
-- A soft dark edge round the water: a flat beam with a soft texture.
local function dampRim(): Beam
	local beam = Instance.new("Beam")
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = holder, holder
	beam.Name = "Damp"
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Texture = SOFT
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.Segments = 4 -- (one segment draws nothing)
	beam.LightEmission = 0
	beam.LightInfluence = 1
	beam.Color = ColorSequence.new(DAMP)
	beam.Transparency = NumberSequence.new(0.25)
	beam.Enabled = false
	beam.Parent = holder
	return beam
end

local function place(cx: number, cz: number, y: number): Puddle | false
	table.clear(skip)
	local random = Random.new(cx * 73856093 + cz * 19349663)
	if random:NextNumber() > CHANCE then
		return false
	end
	local stays = random:NextNumber() < STAY
	local start, up, ground = road((cx + random:NextNumber()) * CELL, y, (cz + random:NextNumber()) * CELL)
	if not start or not up or not ground or up.Y < 0.97 then
		return false
	end
	if not ground:FindFirstAncestor("Streets") or math.min(ground.Size.X, ground.Size.Z) < STREET then
		return false
	end
	-- Water runs to the kerb: look for the nearest edge of the road and lie down along it.
	local side, far = nil :: Vector3?, 25
	for _, way in SIDES do
		for reach = 3, far - 1, 3 do
			local at = start + way * reach
			local below = road(at.X, at.Y + 3, at.Z)
			if not below or math.abs(below.Y - at.Y) > 0.35 + reach * 0.1 then
				side, far = way, reach
				break
			end
		end
	end
	if not side then
		return false
	end
	local low, high = far - 3, far
	for _ = 1, 5 do
		local try = (low + high) / 2
		local at = start + side * try
		local below = road(at.X, at.Y + 3, at.Z)
		if below and math.abs(below.Y - at.Y) < 0.35 + try * 0.1 then
			low = try
		else
			high = try
		end
	end
	local z = random:NextNumber(1.1, 2.3)
	local x = z * random:NextNumber(2, 3.4)
	local middle = road((start + side * (low - z - 0.5)).X, start.Y + 3, (start + side * (low - z - 0.5)).Z)
	if not middle then
		return false
	end
	local along = side:Cross(up).Unit
	local frame = CFrame.fromMatrix(middle, along, up)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local rim = frame * Vector3.new(math.cos(a) * (x * 1.35 + 0.3), 0, math.sin(a) * (z * 1.15 + 0.2))
		local below = road(rim.X, rim.Y + 3, rim.Z)
		if not below or math.abs(frame:PointToObjectSpace(below).Y) > FLAT then
			return false
		end
	end
	-- Rain has to reach it.
	if workspace:Raycast(middle + up, Vector3.new(0, 70, 0), cast) then
		return false
	end
	if onPaint(middle, x * 1.4) then
		return false
	end
	local lobes = {}
	local function lobe(lx: number, lz: number, at: Vector3)
		local part = ghost("Puddle")
		part.Material = Enum.Material.SmoothPlastic
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere -- a flat lens: no edge standing up from the road
		mesh.Parent = part
		table.insert(lobes, { part = part, x = lx, z = lz, at = at })
	end
	lobe(x, z, Vector3.zero)
	for i = 1, random:NextInteger(2, 4) do
		local lx = x * random:NextNumber(0.35, 0.6)
		local way = if i % 2 == 0 then 1 else -1
		lobe(
			lx,
			z * random:NextNumber(0.45, 0.75),
			Vector3.new(
				way * (x * random:NextNumber(1.0, 1.25) - lx * 0.75),
				-0.002 * i,
				z * random:NextNumber(-0.35, 0.35)
			)
		)
	end
	return {
		key = "",
		ground = ground,
		frame = frame,
		x = x,
		z = z,
		lobes = lobes,
		damp = dampRim(),
		ahead = windowsNear(frame, random, 1),
		behind = windowsNear(frame, random, -1),
		stays = stays,
		shown = 0,
		night = nil,
	}
end

------------------------------------------------------------------------------------------------
-- Water

local function show(puddle: Puddle, size: number, night: boolean)
	if math.abs(size - puddle.shown) > 0.02 or (size == 0 and puddle.shown ~= 0) then
		for _, lobe in puddle.lobes do
			local part = lobe.part
			if size > 0 then
				part.Size = Vector3.new(lobe.x * 2 * size, TOP * 2, lobe.z * 2 * size)
				part.CFrame = puddle.frame * CFrame.new(lobe.at * Vector3.new(size, 1, size))
			end
			part.Parent = if size > 0 then home else nil
		end
		do
			local beam = puddle.damp
			beam.Enabled = size > 0
			local a, b = beam.Attachment0, beam.Attachment1
			if a and b and size > 0 then
				a.CFrame = puddle.frame * CFrame.new(-puddle.x * 1.7 * size, 0.02, 0) * LAID
				b.CFrame = puddle.frame * CFrame.new(puddle.x * 1.7 * size, 0.02, 0) * LAID
				beam.Width0, beam.Width1 = puddle.z * 3.4 * size, puddle.z * 3.4 * size
			end
		end
		puddle.shown = size
	end
	if puddle.night ~= night then
		puddle.night = night
		for _, lobe in puddle.lobes do
			lobe.part.Color = if night then NIGHT_WATER else DAY_WATER
			lobe.part.Reflectance = if night then 0.2 else 0.13
		end
	end
end

local function remove(key: string)
	local puddle = puddles[key]
	if puddle then
		for _, lobe in puddle.lobes do
			lobe.part:Destroy()
		end
		do
			local beam = puddle.damp
			if beam.Attachment0 and beam.Attachment1 then
				beam.Attachment0:Destroy()
				beam.Attachment1:Destroy()
			end
			beam:Destroy()
		end
		count -= 1
	end
	puddles[key] = nil
end

------------------------------------------------------------------------------------------------
-- Lights worth mirroring

local lampParts: { [BasePart]: boolean } = {}
local ready = false
local function watchCity()
	local function add(d: Instance)
		if d:IsA("BasePart") and (d.Name == "Lamp" or CollectionService:HasTag(d, "StreetLamp")) then
			lampParts[d] = true
		elseif
			d:IsA("BasePart")
			and (
				d.Name == "Zebra"
				or d.Name == "StopLine"
				or (d.Name == "Markings" and d.Parent and d.Parent.Name == "Intersection")
			)
		then
			paint[d] = true
		end
	end
	local function drop(d: Instance)
		if d:IsA("BasePart") then
			lampParts[d] = nil
			paint[d] = nil
		end
	end
	for _, name in { "Nafis", "Abdur" } do
		local city = workspace:WaitForChild(name)
		city.DescendantAdded:Connect(add)
		city.DescendantRemoving:Connect(drop)
		for i, d in city:GetDescendants() do
			add(d)
			if i % 20000 == 0 then
				task.wait()
			end
		end
	end
	ready = true
end

local function findLights(camPos: Vector3)
	table.clear(lights)
	local function add(at: Vector3, colour: Color3, size: number, power: number)
		if (at - camPos).Magnitude < LIGHT_RANGE then
			table.insert(lights, { at = at, colour = colour, size = size, power = power })
		end
	end
	for part in lampParts do
		add(part.Position, Color3.fromRGB(255, 214, 150), 1.1, 1)
	end
	for _, signal in CollectionService:GetTagged("TrafficLight") do
		if signal:IsA("Model") and (signal:GetPivot().Position - camPos).Magnitude < LIGHT_RANGE then
			for _, name in { "RedLamp", "YellowLamp", "GreenLamp" } do
				local part = signal:FindFirstChild(name)
				if part and part:IsA("BasePart") and part.Material == Enum.Material.Neon then
					add(part.Position, part.Color, 0.9, 1)
				end
			end
		end
	end
end

-- Client/CarLamps already knows where every car's lamps are: it hangs its glow there.
local carLamps: { { at: Attachment, glow: ParticleEmitter } } = {}
local function findCars(camPos: Vector3)
	table.clear(carLamps)
	for _, tag in CAR_TAGS do
		for _, car in CollectionService:GetTagged(tag) do
			local body = car:IsA("Model") and car.PrimaryPart
			if body and (body.Position - camPos).Magnitude < 110 then
				for _, child in body:GetChildren() do
					if child.Name == "LampGlow" and child:IsA("Attachment") then
						local glow = child:FindFirstChildOfClass("ParticleEmitter")
						if glow then
							table.insert(carLamps, { at = child, glow = glow })
						end
					end
				end
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Reflections

local FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.15, 0),
	NumberSequenceKeypoint.new(0.85, 0),
	NumberSequenceKeypoint.new(1, 1),
})
local function newBeam(a: Attachment, b: Attachment): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Texture = SOFT
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 0.1 -- only the middle of the dot, drawn out: a streak with soft sides
	beam.TextureSpeed = 0
	beam.FaceCamera = false
	beam.Segments = 4 -- (one segment draws nothing)
	beam.CurveSize0, beam.CurveSize1 = 0, 0
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Transparency = FADE
	beam.Enabled = false
	beam.Parent = holder
	return beam
end
-- A light on water: a soft streak, and brighter bars across it where the ripples catch it.
local function newStreak(): Streak
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = holder, holder
	return { beam = newBeam(a, b), ripple = newBeam(a, b), a = a, b = b, on = false }
end

local used = 0
-- `eye` and `lamp` are seen from the puddle.
local function mirror(puddle: Puddle, light: Light, eye: Vector3, lamp: Vector3, most: number, now: number)
	if used >= most then
		return
	end
	local size = puddle.shown
	if eye.Y < 0.5 or lamp.Y < 0.3 then
		return
	end
	-- Where the mirrored light shows on the water, and the way the smear runs.
	local gap = Vector3.new(lamp.X - eye.X, 0, lamp.Z - eye.Z)
	local long = gap.Magnitude
	if long < 1 then
		return
	end
	local way = gap / long
	local share = eye.Y / (eye.Y + lamp.Y)
	local mx, mz = eye.X + gap.X * share, eye.Z + gap.Z * share
	local ex, ez = puddle.x * size * 0.93, puddle.z * size * 0.93 -- (just inside the rim)
	-- The line through that point, cut to the water (an ellipse).
	local qa = (way.X / ex) ^ 2 + (way.Z / ez) ^ 2
	local qb = 2 * (mx * way.X / ex ^ 2 + mz * way.Z / ez ^ 2)
	local qc = (mx / ex) ^ 2 + (mz / ez) ^ 2 - 1
	local root = qb * qb - 4 * qa * qc
	if root <= 0 then
		return
	end
	root = math.sqrt(root)
	local from, to = (-qb - root) / (2 * qa), (-qb + root) / (2 * qa)
	-- Ripples smear a light along the line of sight, more the flatter you look.
	local smear = math.clamp(0.16 * long * share / math.max(eye.Y / 8, 0.4), 2.5, 12)
	from, to = math.max(from, -smear), math.min(to, smear)
	local length = to - from
	if length < 0.35 then
		return
	end
	-- Never wider than the water is there.
	local half = (from + to) / 2
	local off = math.sqrt(((mx + way.X * half) / ex) ^ 2 + ((mz + way.Z * half) / ez) ^ 2)
	local room = (1 - off) * ez * 1.7
	if room < 0.2 then
		return
	end
	used += 1
	local streak = streaks[used]
	if not streak then
		streak = newStreak()
		streaks[used] = streak
	end
	local function point(s: number): Vector3
		return Vector3.new(mx + way.X * s, TOP + 0.02, mz + way.Z * s)
	end
	streak.a.CFrame = puddle.frame * CFrame.fromMatrix(point(from), way, Vector3.yAxis) * LAID
	streak.b.CFrame = puddle.frame * CFrame.fromMatrix(point(to), way, Vector3.yAxis) * LAID
	local distance = (eye - point(0)).Magnitude
	local wave = 1 + 0.12 * math.noise(now * 1.7, mx, mz)
	local width = math.min((light.size * 0.9 + distance * 0.02) * wave, length, room)
	local beam = streak.beam
	beam.Width0, beam.Width1 = width, width
	local ripple = streak.ripple
	local wide = width * 1.25
	ripple.Width0, ripple.Width1 = wide, wide
	ripple.TextureLength = math.max(2, math.floor(length / 0.55))
	beam.Color = ColorSequence.new(light.colour)
	ripple.Color = beam.Color
	beam.Brightness = light.power * math.clamp(length / 2, 0.4, 1) * math.clamp(2 - distance / 70, 0, 1) * 1.8
	ripple.Brightness = beam.Brightness * 0.6
	if not streak.on then
		streak.on = true
		beam.Enabled = true
		beam:SetTextureOffset(0.45) -- (forgotten whenever a beam is switched off)
		ripple.Enabled = true
	end
end

------------------------------------------------------------------------------------------------

local function level(name: string): number
	local value = Lighting:GetAttribute(name)
	return if type(value) == "number" then math.clamp(value, 0, 1) else 0
end

-- Puts puddles down round the camera, a few squares at a time.
local ring: { { x: number, z: number } } = {}
local cursor = 1
local newRoads = false
local function scan(camPos: Vector3, range: number, most: number)
	local ox, oz = math.floor(camPos.X / CELL), math.floor(camPos.Z / CELL)
	for key, puddle in puddles do
		if puddle then
			if (puddle.frame.Position - camPos).Magnitude > range + CELL * 1.5 then
				remove(key)
			end
		elseif newRoads then
			puddles[key] = nil -- there may be a road by now
		else
			local x, z = string.match(key, "(%-?%d+),(%-?%d+)")
			if math.max(math.abs(tonumber(x) :: number - ox), math.abs(tonumber(z) :: number - oz)) > 9 then
				puddles[key] = nil
			end
		end
	end
	newRoads = false
	for _ = 1, 6 do
		if count >= most then
			return
		end
		local spot = ring[cursor]
		cursor = cursor % #ring + 1
		local x, z = ox + spot.x, oz + spot.z
		if math.sqrt(spot.x ^ 2 + spot.z ^ 2) * CELL > range then
			cursor = 1
			return
		end
		local key = `{x},{z}`
		if puddles[key] == nil then
			local puddle = place(x, z, camPos.Y + 3)
			puddles[key] = puddle
			if puddle then
				puddle.key = key
				count += 1
				return -- one at a time
			end
		end
	end
end

function Puddles.Start()
	home = Instance.new("Folder")
	home.Name = "Puddles"
	home.Parent = workspace
	holder = ghost("PuddleLights")
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.CFrame = CFrame.identity
	holder.Parent = home
	for x = -6, 6 do
		for z = -6, 6 do
			table.insert(ring, { x = x, z = z })
		end
	end
	table.sort(ring, function(a, b)
		return a.x ^ 2 + a.z ^ 2 < b.x ^ 2 + b.z ^ 2
	end)
	task.spawn(watchCity)
	CollectionService:GetInstanceAddedSignal("Road"):Connect(function()
		newRoads = true
	end)
	CollectionService:GetInstanceRemovedSignal("Road"):Connect(function(part)
		for key, puddle in puddles do
			if puddle and puddle.ground == part then
				remove(key)
			end
		end
	end)

	local sinceScan, sinceLights = 0, 0
	local all: { Light } = {}
	RunService:BindToRenderStep("AbdurPuddles", Enum.RenderPriority.Last.Value + 1, function(dt: number)
		local camera = workspace.CurrentCamera
		local camPos = camera.CFrame.Position
		local low = Quality.Get().low
		local night = Lighting:GetAttribute("IsNight") == true
		local rain = level("Rain")
		wet = if rain > wet then math.min(rain, wet + dt / FILL) else math.max(rain, wet - dt / DRY)
		local any = ready and (wet > 0.05 or night)
		sinceScan += dt
		sinceLights += dt
		if sinceScan > 0.1 then
			sinceScan = 0
			if any then
				scan(camPos, if low then RANGE_LOW else RANGE, if low then MOST_LOW else MOST)
			end
			for _, puddle in puddles do
				if puddle then
					local size = if wet > 0.05 then 0.4 + 0.6 * wet else 0
					if night and puddle.stays then
						size = math.max(size, NIGHT_SIZE)
					end
					show(puddle, size, night)
				end
			end
		end
		used = 0
		if any and night then
			if sinceLights > 0.5 then
				sinceLights = 0
				findLights(camPos)
				findCars(camPos)
			end
			table.clear(all)
			table.move(lights, 1, #lights, 1, all)
			for _, lamp in carLamps do
				if lamp.at.Parent and lamp.glow.Enabled then
					local colour = lamp.glow.Color.Keypoints[1].Value
					table.insert(all, { at = lamp.at.WorldPosition, colour = colour, size = 0.7, power = 0.9 })
				end
			end
			local now = os.clock()
			local most = if low then BEAMS_LOW else BEAMS
			for _, puddle in puddles do
				if puddle and puddle.shown > 0 then
					local to = puddle.frame.Position - camPos
					if to:Dot(camera.CFrame.LookVector) > -puddle.x then
						local eye = puddle.frame:PointToObjectSpace(camPos)
						for _, light in all do
							mirror(puddle, light, eye, puddle.frame:PointToObjectSpace(light.at), most, now)
						end
						if to.Magnitude < WINDOW_RANGE then
							local before = used
							for _, light in if eye.X < 0 then puddle.ahead else puddle.behind do
								if used - before >= WINDOWS_SEEN then
									break
								end
								mirror(puddle, light, eye, light.at, most, now)
							end
						end
					end
				end
			end
		end
		for i = used + 1, #streaks do
			local streak = streaks[i]
			if streak.on then
				streak.on = false
				streak.beam.Enabled = false
				streak.ripple.Enabled = false
			end
		end
	end)
end

return Puddles
