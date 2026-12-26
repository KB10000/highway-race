--!strict
-- The night city outside the menu showroom's windows (Client/MenuShowroom). The showroom is a glass
-- penthouse garage, and this is its view: a skyline with lit windows, a highway sweeping past at
-- eye level with moving headlights and tail lights, a moon, search beams and now and then fireworks.
-- All local, all cheap parts that ignore the time of day (Neon in dark colours), no images needed.

local RunService = game:GetService("RunService")

local MenuCity = {}

local SKY_RADIUS = 235
local VIEW = math.rad(150) -- the city fills this much either side of the window's middle (+X)
local ROAD_RADIUS = 92
local ROAD_Y = -4.5
local LANES = {
	{ radius = -7.5, way = 1, speed = 0.40 },
	{ radius = -3.5, way = 1, speed = 0.52 },
	{ radius = 3.5, way = -1, speed = 0.48 },
	{ radius = 7.5, way = -1, speed = 0.38 },
}

local HEAD = Color3.fromRGB(235, 242, 255)
local TAIL = Color3.fromRGB(255, 38, 28)
local WARM = Color3.fromRGB(255, 206, 140)
local COOL = Color3.fromRGB(170, 205, 255)

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

-- A spot `radius` out at angle `theta`, its front face toward the room.
local function out(origin: Vector3, radius: number, theta: number, y: number): CFrame
	local at = origin + Vector3.new(math.cos(theta) * radius, y, math.sin(theta) * radius)
	return CFrame.lookAt(at, Vector3.new(origin.X, at.Y, origin.Z))
end

-- The colour of the sky `t` of the way up (0 = horizon, 1 = overhead): the last of the sunset.
local SUNSET = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 132, 74)),
	ColorSequenceKeypoint.new(0.14, Color3.fromRGB(232, 84, 104)),
	ColorSequenceKeypoint.new(0.32, Color3.fromRGB(138, 58, 138)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(44, 34, 96)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 14, 42)),
})

-- A closed ring of glowing panels, each with a smooth part of the sunset drawn on it.
local function sky(origin: Vector3, parent: Instance)
	local panels, tall = 24, 170
	local width = 2 * math.pi * SKY_RADIUS / panels * 1.02
	for i = 1, panels do
		local theta = i / panels * 2 * math.pi
		-- One panel up, and one upside down below the horizon: its reflection in the glass floor.
		for _, up in { 1, -1 } do
			local panel = part({
				Name = "Sky",
				Size = Vector3.new(width, tall, 1),
				Color = Color3.fromRGB(30, 24, 62),
				CFrame = out(origin, SKY_RADIUS, theta, up * (tall / 2 - 4)),
			}, parent)
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.LightInfluence = 0
			gui.MaxDistance = 0
			gui.CanvasSize = Vector2.new(64, 1024)
			local frame = Instance.new("Frame")
			frame.Size = UDim2.fromScale(1, 1)
			frame.BorderSizePixel = 0
			frame.BackgroundColor3 = Color3.new(1, 1, 1)
			local gradient = Instance.new("UIGradient")
			gradient.Color = SUNSET
			gradient.Rotation = -90 * up
			gradient.Parent = frame
			frame.Parent = gui
			gui.Parent = panel
		end
	end
	part({
		Name = "SkyTop",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, SKY_RADIUS * 2 + 8, SKY_RADIUS * 2 + 8),
		Color = Color3.fromRGB(12, 14, 42),
		CFrame = CFrame.new(origin + Vector3.new(0, 162, 0)) * CFrame.Angles(0, 0, math.pi / 2),
	}, parent)
end

-- Rows of small lit windows drawn as text: one label per tower instead of hundreds of parts.
local function windows(rng: Random, columns: number, rows: number): string
	local lines = table.create(rows)
	for row = 1, rows do
		local line = table.create(columns)
		local dark = rng:NextNumber() < 0.14
		for column = 1, columns do
			line[column] = if not dark and rng:NextNumber() < 0.56 then ":" else " "
		end
		lines[row] = table.concat(line)
	end
	return table.concat(lines, "\n")
end

type Screen = { gradient: UIGradient, bars: { Frame } }

-- An advertising screen near the top of a tower: two sliding colours and dancing bars.
local function screen(cf: CFrame, width: number, tall: number, high: number, parent: Instance): Screen
	local wide = width * 0.66
	local board = part({
		Name = "Screen",
		Size = Vector3.new(wide, high, 0.4),
		Color = Color3.fromRGB(20, 18, 34),
		CFrame = cf * CFrame.new(0, tall / 2 - high / 2 - 2, -width * 0.35 - 0.3),
	}, parent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.MaxDistance = 0
	gui.CanvasSize = Vector2.new(200, 200 * high / wide)
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, -10, 1, -10)
	back.Position = UDim2.fromOffset(5, 5)
	back.BorderSizePixel = 0
	back.BackgroundColor3 = Color3.new(1, 1, 1)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 60
	gradient.Parent = back
	local bars = {}
	for i = 1, 7 do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.fromScale((i - 0.5) / 7, 0.94)
		bar.Size = UDim2.fromScale(0.08, 0.3)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.BackgroundTransparency = 0.12
		bar.Parent = back
		bars[i] = bar
	end
	back.Parent = gui
	gui.Parent = board
	return { gradient = gradient, bars = bars }
end

local function tower(
	origin: Vector3,
	rng: Random,
	radius: number,
	theta: number,
	accent: Color3,
	screens: { Screen },
	parent: Instance
)
	local far = (radius - 118) / (SKY_RADIUS - 118)
	local width = rng:NextNumber(11, 21)
	-- Low enough that the menu's camera sees the roofs against the sunset; a few stand out.
	local height = rng:NextNumber(5, 22) + far * 15
	if rng:NextNumber() < 0.22 then
		height += rng:NextNumber(12, 24)
	end
	local base = -height -- as deep as it is tall: the lower half is its reflection in the floor
	local tall = height - base
	local shade = Color3.fromRGB(16, 15, 34):Lerp(Color3.fromRGB(92, 44, 96), far * 0.62)
	local cf = out(origin, radius, theta, base + tall / 2)
	local body =
		part({ Name = "Tower", Size = Vector3.new(width, tall, width * 0.7), Color = shade, CFrame = cf }, parent)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Windows"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2.4 - far * 0.9
	gui.MaxDistance = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 9
	local shown = tall - 3
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -10, 1, -16)
	label.Position = UDim2.fromOffset(5, 8)
	label.Font = Enum.Font.RobotoMono
	label.TextSize = 24
	label.LineHeight = 0.95
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextColor3 = if rng:NextNumber() < 0.62 then WARM else COOL
	label.TextTransparency = far * 0.35
	label.Text = windows(rng, math.floor((width * 9 - 10) / 14.5), math.floor(shown * 9 / 30))
	label.Parent = gui
	gui.Parent = body

	local top = cf * CFrame.new(0, tall / 2, 0)
	local style = rng:NextInteger(1, 5)
	if style == 1 then
		part({
			Name = "Crown",
			Size = Vector3.new(width + 0.4, 0.4, width * 0.7 + 0.4),
			Color = accent:Lerp(shade, 0.35 + far * 0.35),
			CFrame = top,
		}, parent)
	elseif style == 2 and height > 14 then
		table.insert(screens, screen(cf, width, tall, math.min(11, height * 0.5), parent))
	elseif style == 3 then
		part({
			Name = "Mast",
			Size = Vector3.new(0.5, 13, 0.5),
			Color = shade:Lerp(Color3.new(1, 1, 1), 0.15),
			CFrame = top * CFrame.new(0, 6.5, 0),
		}, parent)
		part({
			Name = "Beacon",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.3,
			Color = Color3.fromRGB(255, 50, 40),
			CFrame = top * CFrame.new(0, 13.4, 0),
		}, parent)
	end
end

local function skyline(origin: Vector3, accent: Color3, rich: boolean, parent: Instance): { Screen }
	local screens: { Screen } = {}
	local rng = Random.new(1912)
	local rows = if rich then { 122, 146, 172, 200 } else { 128, 172 }
	for index, radius in rows do
		local count = math.floor(2 * VIEW * radius / (if rich then 27 else 34))
		for i = 1, count do
			local theta = -VIEW + (i - 0.5 + rng:NextNumber(-0.25, 0.25)) / count * 2 * VIEW
			-- The front row leaves holes, so the city has depth.
			if index > 1 or rng:NextNumber() < 0.55 then
				tower(origin, rng, radius + rng:NextNumber(-6, 6), theta, accent, screens, parent)
			end
		end
	end
	return screens
end

type Mover = { theta: number, radius: number, speed: number, body: Part, lights: Part, way: number }

-- A streak of light behind a car's lamps, like a long exposure photo.
local function streak(lamps: Part, color: Color3)
	local trail = Instance.new("Trail")
	for index, y in { 0.42, -0.42 } do
		local point = Instance.new("Attachment")
		point.Position = Vector3.new(0, y, 0)
		point.Parent = lamps
		if index == 1 then
			trail.Attachment0 = point
		else
			trail.Attachment1 = point
		end
	end
	trail.Lifetime = 0.55
	trail.MinLength = 0.5
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Brightness = 3
	trail.Color = ColorSequence.new(color)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0.3)
	trail.Parent = lamps
end

local function highway(origin: Vector3, rich: boolean, parent: Instance): { Mover }
	local pieces = 44
	local step = 2 * VIEW / pieces
	for i = 1, pieces do
		local theta = -VIEW + (i - 0.5) * step
		local long = step * (ROAD_RADIUS + 11) + 0.5
		local cf = out(origin, ROAD_RADIUS, theta, ROAD_Y)
		part(
			{ Name = "Deck", Size = Vector3.new(long, 1.4, 22), Color = Color3.fromRGB(19, 20, 29), CFrame = cf },
			parent
		)
		for _, side in { -1, 1 } do
			part({
				Name = "Rail",
				Size = Vector3.new(step * (ROAD_RADIUS - side * 11) + 0.3, 0.22, 0.3),
				Color = Color3.fromRGB(70, 62, 92),
				CFrame = cf * CFrame.new(0, 1.3, side * 11),
			}, parent)
		end
		if i % 4 == 0 then
			part({
				Name = "Pier",
				Size = Vector3.new(3, 90, 5),
				Color = Color3.fromRGB(15, 16, 24),
				CFrame = cf * CFrame.new(0, -45.6, 0),
			}, parent)
			part({
				Name = "Pole",
				Size = Vector3.new(0.3, 9, 0.3),
				Color = Color3.fromRGB(30, 31, 42),
				CFrame = cf * CFrame.new(0, 5, 0),
			}, parent)
			part({
				Name = "StreetLight",
				Size = Vector3.new(0.7, 0.25, 6),
				Color = Color3.fromRGB(255, 214, 160),
				CFrame = cf * CFrame.new(0, 9.5, 0),
			}, parent)
		end
	end

	local movers: { Mover } = {}
	local rng = Random.new(63)
	local perLane = if rich then 9 else 5
	for _, lane in LANES do
		for i = 1, perLane do
			-- Traffic drives on the right: the near lanes show tail lights one way, the far lanes headlights.
			local color = if lane.way == 1 then TAIL else HEAD
			local body = part({
				Name = "Traffic",
				Size = Vector3.new(6.4, 1.5, 2.8),
				Color = Color3.fromRGB(26, 27, 38):Lerp(Color3.fromHSV(rng:NextNumber(), 0.6, 0.5), 0.35),
			}, parent)
			local lights = part({ Name = "Lamps", Size = Vector3.new(0.6, 0.8, 2.7), Color = color }, parent)
			streak(lights, color)
			table.insert(movers, {
				theta = -VIEW + (i - 1 + rng:NextNumber(0, 0.7)) / perLane * 2 * VIEW,
				radius = ROAD_RADIUS + lane.radius,
				speed = lane.speed * rng:NextNumber(0.92, 1.08),
				body = body,
				lights = lights,
				way = lane.way,
			})
		end
	end
	return movers
end

local function moon(origin: Vector3, parent: Instance)
	local cf = out(origin, SKY_RADIUS - 6, 0.3, 62)
	for _, layer in { { 19, 0, Color3.fromRGB(236, 238, 250) }, { 27, 0.86, Color3.fromRGB(190, 205, 255) } } do
		part({
			Name = "Moon",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.4, layer[1] :: number, layer[1] :: number),
			Color = layer[3],
			Transparency = layer[2],
			CFrame = cf * CFrame.new(0, 0, -(layer[2] :: number)) * CFrame.Angles(0, math.pi / 2, 0),
		}, parent)
	end
	local rng = Random.new(7)
	for _ = 1, 70 do
		local size = rng:NextNumber(0.3, 0.75)
		part({
			Name = "Star",
			Size = Vector3.one * size,
			Color = Color3.fromRGB(215, 225, 255),
			Transparency = rng:NextNumber(0, 0.5),
			CFrame = out(origin, SKY_RADIUS - 3, rng:NextNumber(-VIEW, VIEW), rng:NextNumber(60, 150)),
		}, parent)
	end
end

-- Two search beams that sweep over the roofs.
local function searchBeams(
	origin: Vector3,
	accent: Color3,
	parent: Instance
): { { root: CFrame, beam: Part, phase: number } }
	local list = {}
	for index, theta in { -0.95, 0.42, 1.25 } do
		local beam = part({
			Name = "SearchBeam",
			Size = Vector3.new(3.2, 210, 3.2),
			Color = if index == 2 then accent else COOL,
			Transparency = 0.88,
		}, parent)
		table.insert(list, { root = out(origin, 205, theta, -10), beam = beam, phase = index * 2.1 })
	end
	return list
end

local function fireworks(origin: Vector3, accent: Color3, parent: Instance): { ParticleEmitter }
	local list = {}
	for index, spot in { { -0.34, 52 }, { 0.16, 58 }, { 0.72, 50 }, { -0.80, 56 } } do
		local holder = part({
			Name = "Firework",
			Size = Vector3.one,
			Transparency = 1,
			CFrame = out(origin, 180, spot[1], spot[2]),
		}, parent)
		local color = if index % 2 == 0 then accent else Color3.fromHSV((index * 0.27) % 1, 0.65, 1)
		local burst = Instance.new("ParticleEmitter")
		burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		burst.Rate = 0
		burst.Lifetime = NumberRange.new(1.1, 1.9)
		burst.Speed = NumberRange.new(15, 21)
		burst.SpreadAngle = Vector2.new(180, 180)
		burst.Drag = 1.4
		burst.Acceleration = Vector3.new(0, -5, 0)
		burst.LightEmission = 1
		burst.LightInfluence = 0
		burst.Brightness = 4
		burst.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
		burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.7), NumberSequenceKeypoint.new(1, 0) })
		burst.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.65, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		burst.Parent = holder
		table.insert(list, burst)
	end
	return list
end

-- Builds the city round `origin` inside `parent` and returns the connection that keeps it moving.
-- `rich` is false on phones and low graphics: fewer towers and cars, no beams or fireworks.
function MenuCity.Build(origin: Vector3, accent: Color3, rich: boolean, parent: Instance): RBXScriptConnection
	local city = Instance.new("Model")
	city.Name = "City"
	sky(origin, city)
	moon(origin, city)
	local screens = skyline(origin, accent, rich, city)
	local movers = highway(origin, rich, city)
	local beams = if rich then searchBeams(origin, accent, city) else {}
	local bursts = if rich then fireworks(origin, accent, city) else {}
	city.Parent = parent

	local parts: { BasePart } = {}
	for _, mover in movers do
		table.insert(parts, mover.body)
		table.insert(parts, mover.lights)
	end
	local places: { CFrame } = table.create(#parts)
	local clock, nextBurst, nextFrame = 0, 4, 0
	local rng = Random.new()
	return RunService.Heartbeat:Connect(function(dt: number)
		if not city.Parent then
			return
		end
		clock += dt
		for index, mover in movers do
			local theta = mover.theta + mover.speed * mover.way * dt
			if theta > VIEW then
				theta -= 2 * VIEW
			elseif theta < -VIEW then
				theta += 2 * VIEW
			end
			mover.theta = theta
			local cf = out(origin, mover.radius, theta, ROAD_Y + 1.5)
			places[index * 2 - 1] = cf
			-- Seen from the room both ends of a car are side on, so its lamps sit at the end it shows.
			places[index * 2] = cf * CFrame.new(3.2, 0.1, 0)
		end
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		for _, search in beams do
			local swing = math.sin(clock * 0.23 + search.phase)
			search.beam.CFrame = search.root * CFrame.Angles(0, 0, swing * 0.55) * CFrame.new(0, 105, 0)
		end
		if clock > nextFrame then
			nextFrame = clock + 0.1
			for index, item in screens do
				local hue = clock * 0.03 + index * 0.37
				item.gradient.Color =
					ColorSequence.new(Color3.fromHSV(hue % 1, 0.75, 1), Color3.fromHSV((hue + 0.22) % 1, 0.8, 0.75))
				for i, bar in item.bars do
					local beat = math.abs(math.sin(clock * (1.7 + i * 0.31) + index + i * 1.3))
					bar.Size = UDim2.fromScale(0.08, 0.12 + 0.62 * beat)
				end
			end
		end
		if #bursts > 0 and clock > nextBurst then
			nextBurst = clock + rng:NextNumber(1.6, 5.5)
			bursts[rng:NextInteger(1, #bursts)]:Emit(70)
		end
	end)
end

return MenuCity
