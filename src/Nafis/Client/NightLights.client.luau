-- Night lighting (Server/DayNight sets Lighting "IsNight"). Locally, near the camera:
--   * street lamps and highway light poles (parts named "Lamp") light up with a
--     downward SpotLight (so do Abdur's street / freeway / district lamp heads, tagged
--     "StreetLamp"); only the nearest MAX_LAMPS are lit,
--   * about 60% of building windows glow warm (picked per building, stable),
--   * cars (traffic, player, police) switch on headlights: a bright low-beam SpotLight at
--     the lamps, a visible light cone (Beam) on the road for cars close by, a red tail
--     glow; your own car also gets a far "throw" light down the road that turns into high
--     beams at speed,
--   * the nearest Abdur neon signs (tagged "NeonSign") cast a coloured pool on the street.
-- Light objects are only enabled near the camera to keep it fast.
-- 2026-11-19 (Abdur's AI): night-city pass, the old 55-stud headlight was far too dark.
-- 2026-11-20 (Abdur's AI): performance pass. Every light count comes from Abdur/Quality
-- (phones and low graphics get far fewer): headlight SpotLights only on your car + the
-- nearest few, cones / tail glows on the nearest handful, fewer lamps and neon pools.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))
Quality.Start()
local BrakeColour = require(ReplicatedStorage.Abdur:WaitForChild("BrakeColour"))

-- Light radius and how many lamps / headlights / cones / tails / neon pools are lit at
-- once come from Quality.Get() (high: 32 lamps, 8 headlights + yours; low: 10 and 2 + yours).
local UPDATE = 0.5
local WINDOW_SHARE = 0.6
local WARM = Color3.fromRGB(255, 214, 150)

-- Headlights. SpotLight.Range tops out at 60 studs, so your own car adds a second light
-- hung ahead of the bumper to throw light further down the road.
local HEAD_COLOR = Color3.fromRGB(255, 246, 228)
local HEAD_GLOW = Color3.fromRGB(255, 252, 240) -- the lamp lens itself at night
-- Brightness lowered 2026-11-24 (Nafis + Abdur screenshot: a bus next to the car blew out to
-- white): 9 / 4 / 6 over-exposed anything close; the reach (Range) is unchanged.
local LOW_BEAM = { range = 60, angle = 70, brightness = 2.2, pitch = -5 }
local THROW_LOW = { ahead = 34, height = 9, range = 60, angle = 85, brightness = 2.2 }
local THROW_HIGH = { ahead = 56, height = 12, range = 60, angle = 80, brightness = 3.5 }
local HIGH_BEAM_SPEED = 75 -- studs/s: faster than this, your car runs on high beams
local CONE_RADIUS = 200 -- cars this close also draw a visible light cone
local CONE_LENGTH = 38
local TAIL_RADIUS = 220
local TAIL_COLOR = Color3.fromRGB(255, 30, 24)

-- Neon sign pools.
local SIGN_RADIUS = 170

local lamps: { [BasePart]: SpotLight } = {}
local windows: { [BasePart]: { color: Color3, material: Enum.Material, transparency: number } } = {}

local function isNight(): boolean
	return Lighting:GetAttribute("IsNight") == true
end

local function hashLit(part: BasePart): boolean
	local p = part.Position
	local h = math.abs(math.floor(p.X * 7.13 + p.Z * 3.71)) % 100
	return h < WINDOW_SHARE * 100
end

local function addLamp(part: BasePart)
	if lamps[part] then
		return
	end
	local light = Instance.new("SpotLight")
	light.Name = "NightLamp"
	light.Face = Enum.NormalId.Bottom
	-- Highway lamps hang ~26 studs over the deck: wide, long, bright, warm pools.
	light.Angle = 140
	light.Range = 60
	light.Brightness = 3.5 -- was 6: lamp pools glared white under the softer night bloom too
	light.Color = Color3.fromRGB(255, 200, 140)
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	lamps[part] = light
end

local function addWindows(part: BasePart)
	if windows[part] then
		return
	end
	windows[part] = { color = part.Color, material = part.Material, transparency = part.Transparency }
end

local function consider(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	if instance.Name == "Lamp" then
		addLamp(instance)
	elseif instance.Name == "Windows" then
		local model = instance:FindFirstAncestorOfClass("Model")
		if model and not CollectionService:HasTag(model, "TrafficCar") then
			addWindows(instance)
		end
	end
end

local root = workspace:WaitForChild("Nafis")
for _, d in root:GetDescendants() do
	consider(d)
end
root.DescendantAdded:Connect(consider)
root.DescendantRemoving:Connect(function(d)
	if d:IsA("BasePart") then
		lamps[d] = nil
		windows[d] = nil
	end
end)

-- Abdur's streets and freeways (Workspace.Abdur, streamed in chunks): lamp heads tagged
-- "StreetLamp" get the same near-camera SpotLight.
local function addTagged(instance: Instance)
	if instance:IsA("BasePart") then
		addLamp(instance)
	end
end
CollectionService:GetInstanceAddedSignal("StreetLamp"):Connect(addTagged)
CollectionService:GetInstanceRemovedSignal("StreetLamp"):Connect(function(instance)
	if instance:IsA("BasePart") then
		lamps[instance] = nil
	end
end)
for _, instance in CollectionService:GetTagged("StreetLamp") do
	addTagged(instance)
end

local function setWindows(night: boolean)
	for part, original in windows do
		if not part.Parent then
			windows[part] = nil
		elseif night and hashLit(part) then
			part.Material = Enum.Material.Neon
			part.Color = WARM:Lerp(original.color, 0.55)
			part.Transparency = 0.25
		else
			part.Material = original.material
			part.Color = original.color
			part.Transparency = original.transparency
		end
	end
end

-- Lamps: light the nearest MAX_LAMPS within LIGHT_RADIUS.
-- Scratch entries are reused tick to tick (thousands of lamps: no new table per lamp).
local lampScratch: { { part: BasePart, d: number } } = {}
local function byDistance(a: { d: number }, b: { d: number }): boolean
	return a.d < b.d
end
local function updateLamps(night: boolean, camPos: Vector3)
	local budget = Quality.Get()
	local n = 0
	for part, light in lamps do
		if not part.Parent then
			lamps[part] = nil
			continue
		end
		local d = if night then (part.Position - camPos).Magnitude else math.huge
		if d < budget.lightRadius then
			n += 1
			local entry = lampScratch[n]
			if entry then
				entry.part, entry.d = part, d
			else
				lampScratch[n] = { part = part, d = d }
			end
		elseif light.Enabled then
			light.Enabled = false
		end
	end
	for i = #lampScratch, n + 1, -1 do
		lampScratch[i] = nil
	end
	table.sort(lampScratch, byDistance)
	for i, entry in lampScratch do
		local light = lamps[entry.part]
		local on = i <= budget.lamps
		if light.Enabled ~= on then
			light.Enabled = on
		end
	end
end

-- Per-car night rig, built once the first time a car is near at night.
type Rig = {
	low: SpotLight,
	throw: SpotLight?,
	throwAttachment: Attachment?,
	cone: Beam,
	tail: PointLight?,
	head: BasePart,
	headDay: Color3,
	forward: number, -- -1 when the car's front is -Z in its PrimaryPart frame, else 1
}
local rigs: { [Model]: Rig } = {}

local function attachmentAt(body: BasePart, name: string, position: Vector3, forward: number, pitch: number)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	-- Face Front (-Z) is the light direction: yaw round if the car faces +Z, then pitch down.
	local yaw = if forward < 0 then 0 else math.pi
	attachment.CFrame = CFrame.new(position) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(pitch), 0, 0)
	attachment.Parent = body
	return attachment
end

local function spot(parent: Instance, name: string): SpotLight
	local light = Instance.new("SpotLight")
	light.Name = name
	light.Face = Enum.NormalId.Front
	light.Color = HEAD_COLOR
	light.Shadows = false
	light.Enabled = false
	light.Parent = parent
	return light
end

local function buildRig(car: Model, body: BasePart, head: BasePart, isMine: boolean): Rig
	-- The K63 white-lamp mesh also contains rear lighting. Its centre is behind the axle midpoint.
	local isK63 = car:GetAttribute("VehicleId") == "MercK63Coupe"
	local lens = if isK63 then car:FindFirstChild("Lens") else nil
	local local_ = body.CFrame:PointToObjectSpace(head.Position)
	if isK63 then
		local_ = if lens and lens:IsA("BasePart")
			then body.CFrame:PointToObjectSpace(lens.Position)
			else Vector3.new(0, local_.Y, -8.09)
	end
	local forward = if local_.Z <= 0 then -1 else 1
	local lampPos = Vector3.new(0, local_.Y, local_.Z)

	local lowAttachment = attachmentAt(body, "NightHead", lampPos, forward, LOW_BEAM.pitch)
	local low = spot(lowAttachment, "NightBeam")
	low.Range, low.Angle, low.Brightness = LOW_BEAM.range, LOW_BEAM.angle, LOW_BEAM.brightness
	-- Realistic lighting shows beams at full strength: other cars' headlights whited out your bumper.
	if not isMine and Lighting.LightingStyle == Enum.LightingStyle.Realistic then
		low.Brightness *= 0.4
	end

	-- Visible cone: a camera-facing ribbon from the lamps to the road ahead.
	local roadY = -body.Size.Y / 2
	local coneEnd = Instance.new("Attachment")
	coneEnd.Name = "NightConeEnd"
	coneEnd.Position = Vector3.new(0, roadY + 0.4, local_.Z + forward * CONE_LENGTH)
	coneEnd.Parent = body
	local cone = Instance.new("Beam")
	cone.Name = "NightCone"
	cone.Attachment0 = lowAttachment
	cone.Attachment1 = coneEnd
	cone.FaceCamera = true
	cone.Width0 = math.max(2, head.Size.X * 0.7)
	cone.Width1 = 20
	cone.Color = ColorSequence.new(HEAD_COLOR)
	cone.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.6, 0.9),
		NumberSequenceKeypoint.new(1, 1),
	})
	cone.LightEmission = 1
	cone.LightInfluence = 0
	cone.Segments = 4
	cone.Enabled = false
	cone.Parent = body

	local throw, throwAttachment = nil, nil
	if isMine then
		throwAttachment = attachmentAt(
			body,
			"NightThrow",
			Vector3.new(0, local_.Y + THROW_LOW.height, local_.Z + forward * THROW_LOW.ahead),
			forward,
			-35
		)
		throw = spot(throwAttachment :: Attachment, "NightThrow")
	end

	local tail: PointLight? = nil
	local tailPart = car:FindFirstChild("Taillights")
	if tailPart and tailPart:IsA("BasePart") then
		local glow = Instance.new("PointLight")
		glow.Name = "NightTail"
		glow.Color = TAIL_COLOR
		local isRS3 = car:GetAttribute("VehicleId") == "AvdiRS3"
		glow.Range = if isK63 then 6 elseif isRS3 then 5.4 else 9
		glow.Brightness = if isK63 then 0.48 elseif isRS3 then 0.46 else 1.6
		glow.Shadows = false
		glow.Enabled = false
		glow.Parent = tailPart
		tail = glow
	end

	local rig: Rig = {
		low = low,
		throw = throw,
		throwAttachment = throwAttachment,
		cone = cone,
		tail = tail,
		head = head,
		headDay = head.Color,
		forward = forward,
	}
	rigs[car] = rig
	car.Destroying:Once(function()
		rigs[car] = nil
	end)
	return rig
end

local function setRig(rig: Rig, on: boolean, coneOn: boolean, tailOn: boolean)
	if rig.low.Enabled ~= on then
		rig.low.Enabled = on
	end
	if rig.cone.Enabled ~= coneOn then
		rig.cone.Enabled = coneOn
	end
	if rig.tail and rig.tail.Enabled ~= tailOn then
		rig.tail.Enabled = tailOn
	end
	if rig.throw and not on and rig.throw.Enabled then
		rig.throw.Enabled = false
	end
end

local function updateThrow(rig: Rig, body: BasePart)
	local throw, attachment = rig.throw, rig.throwAttachment
	if not throw or not attachment then
		return
	end
	local high = body.AssemblyLinearVelocity.Magnitude > HIGH_BEAM_SPEED
	local beam = if high then THROW_HIGH else THROW_LOW
	local base = rig.low.Parent :: Attachment
	local y, z = base.Position.Y, base.Position.Z
	attachment.Position = Vector3.new(0, y + beam.height, z + rig.forward * beam.ahead)
	throw.Range, throw.Angle, throw.Brightness = beam.range, beam.angle, beam.brightness
	throw.Enabled = true
end

-- Headlights near the camera: your car always gets its lights, then the nearest few
-- (Quality budget) get a SpotLight / cone / tail glow. Every car in range gets the white
-- lens (a colour change, free), so far cars still read as lit.
type CarEntry = { car: Model, head: BasePart, body: BasePart, d: number }
local carScratch: { CarEntry } = {}
local CAR_TAGS = { "TrafficCar", "PlayerCar", "PoliceCar" }
local lensDay: { [BasePart]: Color3 } = setmetatable({}, { __mode = "k" }) :: any
-- The colour this script last put on each lens. If the lens no longer has it, something else
-- (the server's cosmetics, the tuning preview) repainted it: that is the new daytime colour.
local lensWritten: { [BasePart]: Color3 } = setmetatable({}, { __mode = "k" }) :: any
local function sameColour(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 0.002 and math.abs(a.G - b.G) < 0.002 and math.abs(a.B - b.B) < 0.002
end
local function lensColour(head: BasePart): Color3
	local written = lensWritten[head]
	if not lensDay[head] or not written or not sameColour(head.Color, written) then
		lensDay[head] = head.Color
	end
	return lensDay[head]
end
-- Night lens: white, or a bright version of the LED colour when the lens isn't stock.
local function nightLens(head: BasePart, day: Color3): Color3
	local stock = head:GetAttribute("StockColor")
	if typeof(stock) == "Color3" and not sameColour(stock, day) then
		return day:Lerp(Color3.new(1, 1, 1), 0.2)
	end
	return HEAD_GLOW
end
-- The cone runs from the lamps in the car's forward direction. A camera out in front of the car
-- looks straight into it, and the translucent ribbon washes out the whole front, so skip it then.
local function cameraAhead(rig: Rig, body: BasePart, camPos: Vector3): boolean
	local beamDir = body.CFrame.LookVector * -rig.forward
	return (camPos - body.Position):Dot(beamDir) > 0
end

local function updateCars(night: boolean, camPos: Vector3)
	local budget = Quality.Get()
	local mine = Contract.GetPlayerCar(Players.LocalPlayer)
	local n = 0
	for _, tag in CAR_TAGS do
		for _, car in CollectionService:GetTagged(tag) do
			if not car:IsA("Model") then
				continue
			end
			local head = car:FindFirstChild("Headlights")
			local body = car.PrimaryPart
			if not (head and head:IsA("BasePart") and body) then
				continue
			end
			n += 1
			-- Your own car sorts first.
			local d = if car == mine then -1 else (head.Position - camPos).Magnitude
			local entry = carScratch[n]
			if entry then
				entry.car, entry.head, entry.body, entry.d = car, head, body, d
			else
				carScratch[n] = { car = car, head = head, body = body, d = d }
			end
		end
	end
	for i = #carScratch, n + 1, -1 do
		carScratch[i] = nil
	end
	table.sort(carScratch, byDistance)
	local beams = if mine then budget.carBeams + 1 else budget.carBeams
	for i, entry in carScratch do
		local car, head, body, d = entry.car, entry.head, entry.body, entry.d
		local near = d < budget.lightRadius
		local broken = car:GetAttribute("LightsBroken") == true
		-- Fog, rain and the tunnel need lamps by day too (Abdur/Client/CarLamps).
		local dark = night or car:GetAttribute("LampsOn") == true
		local lit = dark and near and not broken
		local rig = rigs[car]
		if not rig and lit and i <= beams then
			if not lensDay[head] then
				lensDay[head] = head.Color
			end
			rig = buildRig(car, body, head, car == mine)
			rig.headDay = lensDay[head]
		end
		if rig then
			local on = lit and i <= beams
			setRig(
				rig,
				on,
				lit and i <= budget.cones and d < CONE_RADIUS and not cameraAhead(rig, body, camPos),
				dark and not broken and i <= budget.tails and d < TAIL_RADIUS
			)
			if rig.tail then
				rig.tail.Color = BrakeColour.Of(car) or TAIL_COLOR
			end
			if on then
				updateThrow(rig, body)
			end
		end
		-- Lamp lenses shine white at night; Server/CarDamage darkens broken ones. A headlight LED
		-- colour (Shared/Tuning cosmetics, or the tuning shop's live preview) is kept: by day the
		-- lens shows it, at night it glows in that colour instead of plain white.
		if not broken then
			local day = lensColour(head)
			local want = if lit then nightLens(head, day) else day
			if not sameColour(head.Color, want) then
				head.Color = want
			end
			lensWritten[head] = head.Color
		end
	end
end

-- Neon signs: a coloured SurfaceLight on the nearest few.
local signLights: { [BasePart]: SurfaceLight } = {}
local signScratch: { { part: BasePart, d: number } } = {}
local function updateSigns(night: boolean, camPos: Vector3)
	table.clear(signScratch)
	if night then
		for _, part in CollectionService:GetTagged("NeonSign") do
			if part:IsA("BasePart") then
				local d = (part.Position - camPos).Magnitude
				if d < SIGN_RADIUS then
					table.insert(signScratch, { part = part, d = d })
				end
			end
		end
		table.sort(signScratch, byDistance)
	end
	local keep: { [BasePart]: boolean } = {}
	for i = 1, math.min(Quality.Get().signs, #signScratch) do
		local part = signScratch[i].part
		keep[part] = true
		if not signLights[part] then
			local light = Instance.new("SurfaceLight")
			light.Name = "NeonPool"
			light.Face = Enum.NormalId.Front
			light.Angle = 120
			light.Range = 18
			light.Brightness = 3
			light.Color = part.Color
			light.Shadows = false
			light.Parent = part
			signLights[part] = light
		end
	end
	for part, light in signLights do
		if not keep[part] then
			light:Destroy()
			signLights[part] = nil
		end
	end
end

local wasNight: boolean? = nil
while true do
	local night = isNight()
	if night ~= wasNight then
		wasNight = night
		setWindows(night)
	end
	local camera = workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else Vector3.zero
	updateLamps(night, camPos)
	updateCars(night, camPos)
	updateSigns(night, camPos)
	task.wait(UPDATE)
end

