--!strict
-- Main-menu backdrop (Client/MainMenu): while the menu is up the camera tours the map in slow
-- cinematic shots: the downtown skyline from the air, golden hour on the raised beltway, the
-- farmland round the farm station, your car in the showroom, inside the tunnel, down at street level in
-- the city and an interchange from above. Each shot dollies or orbits for a few seconds,
-- then dips through black (with a blur) into the next.
--
-- Every spot is computed from the map's own numbers (Abdur/MapPlan, Shared/Highway,
-- Shared/CityLayout) and checked with raycasts at runtime (ground height, nothing between the
-- camera and what it looks at), so the shots follow the map as it is rebuilt. A shot whose
-- place isn't there (no tunnel yet) is skipped. StreamingEnabled: Server/Menu moves the
-- player's ReplicationFocus to each shot ("Focus"), starting a little before the cut.
--
-- Mood per shot: a local ClockTime (only by day; at night the real night city is the shot)
-- and a colour grade on the camera. Ambient traffic is local: anchored copies of the traffic
-- models driven along the lanes (server traffic only runs round players' cars).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan")) :: any
local MenuShowroom = require(script.Parent:WaitForChild("MenuShowroom"))
local Highway = Contract.Highway

local player = Players.LocalPlayer

local MenuBackdrop = {}

local SHOT_SECONDS = 9
local DIP_IN, DIP_OUT = 0.55, 0.9 -- to black, from black
local RENDER_NAME = "NafisMenuBackdrop"

type Flow = {
	-- world CFrame (on the road, facing travel) at distance s along this flow's path
	path: (s: number) -> CFrame,
	count: number,
	speed: number, -- studs / s
	span: number, -- s range the cars cycle over (start at 0)
}
type Shot = {
	name: string, -- caption
	focus: Vector3, -- what it looks at (stream request + ground check)
	clock: number?, -- local ClockTime by day
	fov: number,
	tint: Color3,
	saturation: number,
	contrast: number,
	dof: boolean?,
	seconds: number?, -- how long the shot holds (default SHOT_SECONDS)
	-- camera at progress t (0..1) through the shot
	camera: (t: number) -> CFrame,
	-- field of view and focus distance at t, for shots that cut between takes
	lens: ((t: number) -> (number, number))?,
	flows: { Flow }?,
	prepare: (() -> boolean)?, -- runtime fix-ups (ground, clearance); false = skip shot
}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- Ground height under (x, z), or `default` when nothing is streamed in there yet.
local function groundY(x: number, z: number, default: number): number
	local hit = workspace:Raycast(Vector3.new(x, 2500, z), Vector3.new(0, -3000, 0), rayParams)
	return if hit then hit.Position.Y else default
end

-- Pull the eye toward the target if something solid stands between them.
local function clear(eye: Vector3, target: Vector3): Vector3
	local hit = workspace:Raycast(target, eye - target, rayParams)
	if hit and (hit.Position - target).Magnitude > 20 then
		return target + (eye - target).Unit * ((hit.Position - target).Magnitude - 6)
	end
	return eye
end

local function world(x: number, a: number, y: number): Vector3
	return Vector3.new(x, y, -a) -- MapPlan's frame: world X = x, world Z = -a
end

-- Beltway flows: both carriageways at `along0`, cars spread over `span` ahead and behind.
local function beltwayFlows(along0: number, span: number): { Flow }
	local flows = {}
	for lane = 1, Highway.LaneCount do
		local speed = 150 - lane * 18 -- left lane fastest, like the real traffic
		table.insert(flows, {
			count = 3,
			speed = speed,
			span = span,
			path = function(s: number): CFrame
				local along = along0 - span / 2 + s
				local p = Highway.GetLaneCenter(lane, along)
				return CFrame.lookAt(p, p + Highway.DirectionAt(along))
			end,
		})
		table.insert(flows, {
			count = 2,
			speed = speed,
			span = span,
			path = function(s: number): CFrame
				local along = along0 + span / 2 - s
				local p = Highway.GetSouthboundLaneCenter(lane, along)
				return CFrame.lookAt(p, p - Highway.DirectionAt(along))
			end,
		})
	end
	return flows
end

local function buildShots(showcase: () -> CFrame?): { Shot }
	local shots: { Shot } = {}
	local centre = MapPlan.Centre

	-- 1. Downtown skyline from the air: a slow orbit round the plaza.
	do
		local base = 0
		local c = world(centre.x, centre.a, 0)
		local shot: Shot
		shot = {
			name = "DOWNTOWN",
			focus = c,
			clock = 17.3,
			fov = 52,
			tint = Color3.fromRGB(255, 236, 214),
			saturation = 0.12,
			contrast = 0.08,
			camera = function(t)
				local angle = math.rad(205) + smooth(t) * math.rad(16)
				local target = c + Vector3.new(0, base + 90, 0)
				local eye = c + Vector3.new(math.cos(angle) * 780, base + 330 - t * 25, math.sin(angle) * 780)
				return CFrame.lookAt(eye, target)
			end,
			prepare = function()
				base = groundY(c.X, c.Z, 0)
				return true
			end,
		}
		table.insert(shots, shot)
	end

	-- 2. Golden hour on the raised beltway (straight A, between the a 3500 and 9000 exits):
	-- low beside the shoulder, looking up the road as traffic streams past.
	do
		local along = 5800
		local shot: Shot = {
			name = "THE BELTWAY",
			focus = Highway.Point(along + 300, 0),
			clock = 18.05,
			fov = 60,
			tint = Color3.fromRGB(255, 214, 180),
			saturation = 0.2,
			contrast = 0.1,
			flows = beltwayFlows(along + 200, 1400),
			camera = function(t)
				local a = along + smooth(t) * 120
				local eye = Highway.Point(a, 52) + Vector3.new(0, 11 + t * 4, 0)
				local target = Highway.Point(a + 520, -30) + Vector3.new(0, 6, 0)
				return CFrame.lookAt(eye, target)
			end,
		}
		table.insert(shots, shot)
	end

	-- 3. Farmland: a high sweep over the fields towards the farm station, the beltway and its
	-- traffic behind it.
	do
		local station = MapPlan.FarmStation
		local base = 0
		local target = world(station.x + 60, station.a, 0)
		local shot: Shot = {
			name = "FARMLAND",
			focus = world(station.x + 250, station.a, 0),
			clock = 8.4,
			fov = 55,
			tint = Color3.fromRGB(236, 255, 226),
			saturation = 0.18,
			contrast = 0.05,
			flows = beltwayFlows(station.a, 1600),
			camera = function(t)
				local a = station.a - 300 + smooth(t) * 220 -- a high sweep past the station
				local eye = world(station.x + 320, a, base + 105 - t * 12)
				return CFrame.lookAt(eye, target + Vector3.new(0, base + 10, 0))
			end,
			prepare = function()
				base = groundY(target.X + 400, target.Z, 0)
				return true
			end,
		}
		table.insert(shots, shot)
	end

	-- 4. Your car in the showroom (Client/MenuShowroom; MainMenu's showcase, the avatar beside
	-- it): cut like a car film. The whole room, a long hero shot against the city, then low, side, tail
	-- and headlamp shots, each a slow move of its own, and back to the start.
	do
		type Take = {
			seconds: number,
			fov: number,
			-- camera round the car, from -> to: angle (degrees), distance, height
			from: { number },
			to: { number },
			look: Vector3, -- what it looks at, in the car's own frame (nose = -Z)
		}
		local takes: { Take } = {
			-- the whole room first: car, guests and the city, coming down to the car
			{ seconds = 9, fov = 52, from = { 172, 46, 15 }, to = { 188, 31, 4.6 }, look = Vector3.new(0, 3.4, 0) },
			{ seconds = 15, fov = 38, from = { 188, 30, 4.4 }, to = { 218, 26, 3 }, look = Vector3.new(0, 1.9, 0) },
			{ seconds = 8, fov = 34, from = { 236, 25, 1.5 }, to = { 226, 20, 1.2 }, look = Vector3.new(0, 1.9, -1.5) },
			{ seconds = 8, fov = 32, from = { 277, 30, 2.4 }, to = { 303, 30, 2.4 }, look = Vector3.new(0, 1.9, 0) },
			{ seconds = 8, fov = 36, from = { 344, 28, 4.4 }, to = { 362, 25, 2.6 }, look = Vector3.new(0, 2, 1) },
			{ seconds = 6, fov = 30, from = { 214, 17, 2.7 }, to = { 224, 15, 2.3 }, look = Vector3.new(1.6, 2, -7) },
		}
		local total = 0
		for _, take in takes do
			total += take.seconds
		end
		-- The take on screen at progress t, and how far through it we are.
		local function takeAt(t: number): (Take, number)
			local clock = math.clamp(t, 0, 1) * total
			for _, take in takes do
				if clock < take.seconds then
					return take, clock / take.seconds
				end
				clock -= take.seconds
			end
			return takes[#takes], 1
		end
		local function aim(t: number): (Vector3, Vector3, number)
			local take, k = takeAt(t)
			local car = showcase() or MenuShowroom.CarCFrame()
			local function mix(i: number): number
				return take.from[i] + (take.to[i] - take.from[i]) * k
			end
			local angle, far = math.rad(mix(1)), mix(2)
			local base = car.Position
			return base + Vector3.new(math.cos(angle) * far, mix(3), math.sin(angle) * far), car * take.look, take.fov
		end
		local shot: Shot = {
			name = "YOUR RIDE",
			seconds = total, -- the car is the menu's hero: hold it, don't flash past in 9 s
			focus = MenuShowroom.Origin.Position,
			fov = takes[1].fov,
			tint = Color3.fromRGB(255, 252, 248),
			saturation = -0.15, -- soft on purpose: the day and mood grades sit on top of this one
			contrast = -0.14,
			dof = true,
			prepare = MenuShowroom.IsBuilt,
			camera = function(t)
				local eye, target = aim(t)
				return CFrame.lookAt(eye, target)
			end,
			lens = function(t)
				local eye, target, fov = aim(t)
				return fov, (eye - target).Magnitude
			end,
		}
		table.insert(shots, shot)
	end

	-- 5. Inside the tunnel (Server/Tunnel, MapPlan.Tunnel): down the northbound bore with
	-- traffic overtaking. Skipped until the tunnel is built.
	do
		local start, finish = MapPlan.Tunnel[1], MapPlan.Tunnel[2]
		local along = start + (finish - start) * 0.3
		local shot: Shot = {
			name = "THE TUNNEL",
			focus = Highway.Point(along + 200, 0),
			fov = 74,
			tint = Color3.fromRGB(214, 228, 255),
			saturation = -0.05,
			contrast = 0.16,
			flows = beltwayFlows(along + 300, 900),
			camera = function(t)
				local a = along + smooth(t) * 160
				local eye = Highway.Point(a, 4) + Vector3.new(0, 7.5, 0)
				return CFrame.lookAt(eye, Highway.Point(a + 300, -6) + Vector3.new(0, 5, 0))
			end,
			prepare = function()
				local nafis = workspace:FindFirstChild("Nafis")
				return nafis ~= nil and nafis:FindFirstChild("Tunnel") ~= nil
			end,
		}
		table.insert(shots, shot)
	end

	-- 6. Street level downtown: on East avenue 2 between cross streets, looking down the
	-- avenue at the towers, city traffic both ways.
	do
		local avenueX = CityLayout.AvenueX("E", 2)
		local along = CityLayout.StreetAlong(13) + 70
		local base = 0
		local forward = Highway.Direction
		local flows: { Flow } = {}
		for _, lane in { 6, 18, -6, -18 } do
			local north = lane > 0 -- right of the centre line drives along Direction
			table.insert(flows, {
				count = 3,
				speed = if math.abs(lane) == 6 then 55 else 45,
				span = 900,
				path = function(s: number): CFrame
					local a = if north then along - 300 + s else along + 600 - s
					local p = CityLayout.Point(avenueX + lane, a)
					p = Vector3.new(p.X, base, p.Z)
					return CFrame.lookAt(p, p + (if north then forward else -forward))
				end,
			})
		end
		local shot: Shot = {
			name = "DOWNTOWN STREETS",
			focus = CityLayout.Point(avenueX, along + 250),
			clock = 16.6,
			fov = 66,
			tint = Color3.fromRGB(255, 240, 225),
			saturation = 0.14,
			contrast = 0.1,
			dof = true,
			flows = flows,
			camera = function(t)
				local a = along + smooth(t) * 70
				local p = CityLayout.Point(avenueX - 12, a)
				local eye = Vector3.new(p.X, base + 5.5 + t * 1.5, p.Z)
				local look = CityLayout.Point(avenueX - 4, a + 420)
				return CFrame.lookAt(eye, Vector3.new(look.X, base + 40, look.Z))
			end,
			prepare = function()
				local p = CityLayout.Point(avenueX, along)
				base = groundY(p.X, p.Z, 0)
				return true
			end,
		}
		table.insert(shots, shot)
	end

	-- 7. An interchange from above at sunset: the a 15000 exit on straight B.
	do
		local exitA = MapPlan.ExitAlongs[3]
		local x = 2 * Highway.CurveRadius
		local c = world(x, exitA, 0)
		local alongB = Highway.Locate(c)
		local base = 0
		local shot: Shot = {
			name = "INTERCHANGE",
			focus = c,
			clock = 18.25,
			fov = 50,
			tint = Color3.fromRGB(255, 205, 190),
			saturation = 0.22,
			contrast = 0.12,
			flows = beltwayFlows(alongB, 1500),
			camera = function(t)
				local angle = math.rad(150) - smooth(t) * math.rad(22)
				local eye = c + Vector3.new(math.cos(angle) * 520, base + 240 - t * 30, math.sin(angle) * 520)
				return CFrame.lookAt(eye, c + Vector3.new(0, base, 0))
			end,
			prepare = function()
				base = groundY(c.X, c.Z, 0)
				return true
			end,
		}
		table.insert(shots, shot)
	end

	return shots
end

-- Ambient traffic --------------------------------------------------------------------

local TRAFFIC_SKINS = { "Sedan", "SUV", "Hatchback", "BoxTruck", "Sedan", "Hatchback" }
local TRAFFIC_PAINT = {
	Color3.fromRGB(235, 235, 235),
	Color3.fromRGB(30, 30, 34),
	Color3.fromRGB(150, 155, 162),
	Color3.fromRGB(150, 30, 34),
	Color3.fromRGB(28, 60, 120),
	Color3.fromRGB(245, 190, 20),
	Color3.fromRGB(70, 90, 70),
}

type Car = { model: Model, offset: CFrame, flow: Flow, s: number }

local function trafficTemplate(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local node = assets and assets:FindFirstChild("Nafis")
	node = node and node:FindFirstChild("Traffic")
	node = node and node:FindFirstChild(name)
	return if node and node:IsA("Model") then node else nil
end

local function spawnCars(flows: { Flow }, folder: Folder, random: Random): { Car }
	local cars: { Car } = {}
	for _, flow in flows do
		for i = 1, flow.count do
			local template = trafficTemplate(TRAFFIC_SKINS[random:NextInteger(1, #TRAFFIC_SKINS)])
			if not template then
				continue
			end
			local model = template:Clone()
			local paint = TRAFFIC_PAINT[random:NextInteger(1, #TRAFFIC_PAINT)]
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					if part.Name == "Body" or part.Name == "Roof" or part.Name == "Mirrors" then
						part.Color = paint
					elseif part.Name == "Headlights" or part.Name == "Taillights" then
						part.Material = Enum.Material.Neon
					end
				end
			end
			local box, size = model:GetBoundingBox()
			local bottom = box * CFrame.new(0, -size.Y / 2, 0)
			local offset = bottom:Inverse() * model:GetPivot()
			-- Spread evenly with a little jitter so lanes don't line up.
			local s = (i - 1 + random:NextNumber(0, 0.6)) / flow.count * flow.span
			model.Parent = folder
			table.insert(cars, { model = model, offset = offset, flow = flow, s = s })
		end
	end
	return cars
end

local function driveCars(cars: { Car }, dt: number)
	for _, car in cars do
		car.s = (car.s + car.flow.speed * dt) % car.flow.span
		car.model:PivotTo(car.flow.path(car.s) * car.offset)
	end
end

-- Runtime ----------------------------------------------------------------------------

local running = false
local token = 0
local gui: ScreenGui? = nil
local dip: Frame? = nil
local caption: TextLabel? = nil
local grade: ColorCorrectionEffect? = nil
local blur: BlurEffect? = nil
local dof: DepthOfFieldEffect? = nil
local folder: Folder? = nil

local function effects()
	local camera = workspace.CurrentCamera
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "MenuGrade"
	grade.Parent = camera
	blur = Instance.new("BlurEffect")
	blur.Name = "MenuBlur"
	blur.Size = 0
	blur.Parent = camera
	dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "MenuDof"
	dof.Enabled = false
	dof.FarIntensity = 0.35
	dof.FocusDistance = 60
	dof.InFocusRadius = 70
	dof.NearIntensity = 0
	dof.Parent = camera
end

local function buildGui(accent: Color3)
	local screen = Instance.new("ScreenGui")
	screen.Name = "MenuBackdrop"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 39 -- under Client/MainMenu's UI (40): the menu stays up through dips
	local black = Instance.new("Frame")
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 0
	black.BorderSizePixel = 0
	black.ZIndex = 5
	black.Parent = screen
	-- Soft vignette: dark edges keep the menu text readable over any shot.
	local vignette = Instance.new("Frame")
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.BackgroundColor3 = Color3.new(0, 0, 0)
	vignette.BorderSizePixel = 0
	vignette.Parent = screen
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.35, 0.85),
		NumberSequenceKeypoint.new(0.7, 1),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	fade.Parent = vignette
	-- Shot caption, bottom-left of the 16:9 canvas (Figma px 70, 980), under the buttons.
	local canvas = Instance.new("Frame")
	canvas.BackgroundTransparency = 1
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.Parent = screen
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 16 / 9
	ratio.Parent = canvas
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromScale(70 / 1920, 966 / 1080)
	bar.Size = UDim2.fromScale(6 / 1920, 34 / 1080)
	bar.BackgroundColor3 = accent
	bar.BorderSizePixel = 0
	bar.Parent = canvas
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromScale(88 / 1920, 966 / 1080)
	text.Size = UDim2.fromScale(600 / 1920, 34 / 1080)
	text.FontFace =
		Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold, Enum.FontStyle.Italic)
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextScaled = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Text = ""
	text.Parent = canvas
	local size = Instance.new("UITextSizeConstraint")
	size.MinTextSize = 11
	size.Parent = text
	screen.Parent = player:WaitForChild("PlayerGui")
	gui, dip, caption = screen, black, text
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	local t = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		goal
	)
	t:Play()
	return t
end

local function stream(position: Vector3)
	if workspace.StreamingEnabled then
		pcall(player.RequestStreamAroundAsync, player, position, 5)
	end
end

-- RequestStreamAroundAsync only promises StreamingMinRadius (64 studs), so the server also
-- moves this player's ReplicationFocus to the shot (Server/Menu "Focus"): the whole
-- target radius streams in round it, as it would round the character.
local menuRemote =
	ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Remotes"):WaitForChild("Nafis_Menu") :: RemoteEvent
local function focusOn(position: Vector3)
	if workspace.StreamingEnabled then
		menuRemote:FireServer("Focus", position)
	end
end

-- Stream in round `position` and wait (at most `seconds`) until parts stop arriving there.
local function streamWait(position: Vector3, seconds: number)
	if not workspace.StreamingEnabled then
		return
	end
	focusOn(position)
	local started = os.clock()
	task.spawn(stream, position)
	local last, steady = -1, 0
	while os.clock() - started < seconds do
		task.wait(0.2)
		local count = #workspace:GetPartBoundsInRadius(position, 400)
		steady = if count == last and count > 0 then steady + 1 else 0
		last = count
		if steady >= 2 then
			break
		end
	end
end

-- Starts the tour. `showcase` gives the menu car's CFrame (nil = not built).
function MenuBackdrop.Start(showcase: () -> CFrame?, accent: Color3)
	if running then
		return
	end
	running = true
	token += 1
	local mine = token
	effects()
	buildGui(accent)
	local f = Instance.new("Folder")
	f.Name = "MenuBackdropTraffic"
	f.Parent = workspace
	folder = f

	local shots = buildShots(showcase)
	local random = Random.new()
	local index = 0
	-- Open on the car when it can be shown, so the centre of the menu is never empty at first.
	for i, s in shots do
		if s.name == "YOUR RIDE" then
			index = i - 1
		end
	end
	local current: Shot? = nil
	local started = 0
	local cars: { Car } = {}
	local lifted: { [Shot]: boolean } = {}
	local camera = workspace.CurrentCamera
	-- The camera is ours: other scripts (orbit / car camera) must not pull it.
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 20, function(dt)
		local shot = current
		if not shot then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		driveCars(cars, dt)
		local t = (os.clock() - started) / (shot.seconds or SHOT_SECONDS)
		-- A touch of handheld drift on top of the move.
		local now = os.clock()
		local sway = CFrame.Angles(math.sin(now * 0.37) * 0.004, math.sin(now * 0.29) * 0.006, 0)
		camera.CFrame = shot.camera(t) * sway
		if shot.lens then
			local fov, far = shot.lens(t)
			camera.FieldOfView = fov
			if dof then
				dof.FocusDistance = far
			end
		end
		if shot.clock and not Lighting:GetAttribute("IsNight") then
			Lighting.ClockTime = shot.clock + t * 0.08 -- local only; the server's time returns after
		end
	end)

	task.spawn(function()
		while running and mine == token do
			-- Next shot that can run here. Its area is streamed in under black first (the
			-- character stands at the showcase, so everywhere else starts streamed out), then
			-- its ground / tunnel checks run on what arrived.
			local nextShot: Shot? = nil
			for _ = 1, #shots do
				index = index % #shots + 1
				local candidate = shots[index]
				streamWait(candidate.focus, 3)
				if not running or mine ~= token then
					return
				end
				if not candidate.prepare or candidate.prepare() then
					nextShot = candidate
					break
				end
			end
			if not nextShot then
				-- Nothing can be shown here (no shot passed its checks): lift the black so the
				-- menu isn't left over a black screen.
				if dip then
					tween(dip, DIP_OUT, { BackgroundTransparency = 1 })
				end
				break
			end
			-- Cut under black.
			for _, car in cars do
				car.model:Destroy()
			end
			cars = spawnCars(nextShot.flows or {}, f, random)
			current = nextShot
			started = os.clock()
			camera.FieldOfView = nextShot.fov
			if grade then
				grade.TintColor = nextShot.tint
				grade.Saturation = nextShot.saturation
				grade.Contrast = nextShot.contrast
			end
			if dof then
				dof.Enabled = nextShot.dof == true
				-- The car sharp and the wall behind it soft; the other shots keep the wide setting.
				local close = nextShot.lens ~= nil
				dof.FocusDistance = 60
				dof.InFocusRadius = if close then 13 else 70
				dof.FarIntensity = if close then 0.3 else 0.35
			end
			-- Clearance: an aerial eye inside a tower would show nothing, so lift it (once).
			if not nextShot.lens and nextShot.fov <= 55 and not lifted[nextShot] then
				local check = nextShot.camera(0.5)
				local cleared = clear(check.Position, nextShot.focus)
				if (cleared - check.Position).Magnitude > 1 then
					lifted[nextShot] = true
					local camFn = nextShot.camera
					local lift = Vector3.new(0, (check.Position - cleared).Magnitude * 0.6 + 30, 0)
					nextShot.camera = function(t)
						local cf = camFn(t)
						return CFrame.lookAt(cf.Position + lift, cf.Position + lift + cf.LookVector)
					end
				end
			end
			if caption then
				caption.Text = nextShot.name
				caption.TextTransparency = 1
				tween(caption, 1.2, { TextTransparency = 0 })
			end
			if blur then
				blur.Size = 18
				tween(blur, DIP_OUT, { Size = 0 })
			end
			if dip then
				tween(dip, DIP_OUT, { BackgroundTransparency = 1 })
			end
			-- Near the end of the shot, start streaming the next one (what's on screen
			-- isn't streamed out that fast), so the dip between them stays short.
			local upcoming = shots[index % #shots + 1]
			task.wait((nextShot.seconds or SHOT_SECONDS) - DIP_IN - 2.5)
			if not running or mine ~= token then
				break
			end
			focusOn(upcoming.focus)
			task.wait(2.5)
			if not running or mine ~= token then
				break
			end
			if caption then
				tween(caption, DIP_IN, { TextTransparency = 1 })
			end
			if blur then
				tween(blur, DIP_IN, { Size = 18 })
			end
			if dip then
				tween(dip, DIP_IN, { BackgroundTransparency = 0 }).Completed:Wait()
			end
		end
		for _, car in cars do
			car.model:Destroy()
		end
	end)
end

function MenuBackdrop.Stop()
	if not running then
		return
	end
	running = false
	token += 1
	RunService:UnbindFromRenderStep(RENDER_NAME)
	for _, effect in { grade, blur, dof } :: { Instance? } do
		if effect then
			effect:Destroy()
		end
	end
	grade, blur, dof = nil, nil, nil
	if folder then
		folder:Destroy()
		folder = nil
	end
	if gui then
		gui:Destroy()
		gui, dip, caption = nil, nil, nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = 70
	end
end

return MenuBackdrop
