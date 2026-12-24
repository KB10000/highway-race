--!strict
-- The speedometer for every car (Abdur 2026-12-22). One look, each car's own numbers: its gears,
-- redline and dial come from Shared/Gearboxes, its speed dial from its own top speed.
--   left    the gear in a big ring; the ring runs on as a line along the top = the rev counter
--   middle  shift lights, RPM, gearbox mode (Auto / Sport / Manual)
--   right   speed ring with MPH
--   below   ABS light, nitro tank, traction control light
-- A thin arc inside the gear ring shows damage. Everything is drawn here (Path2D and frames, no
-- images) and only redrawn when it changes. Used by Client/Hud, which owns when it is shown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Gearboxes = require(AbdurShared:WaitForChild("Gearboxes"))
local Names = require(AbdurShared:WaitForChild("Names"))
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))

-- Everything below is laid out on a 400 x 150 sheet and scaled to the screen.
local W, H = 400, 150
local ASPECT = W / H
local FONT = Font.new("rbxasset://fonts/families/Michroma.json")

local INK = Color3.fromRGB(9, 11, 18)
local WHITE = Color3.new(1, 1, 1)
local MUTED = Color3.fromRGB(150, 156, 176)
local TRACK = Color3.fromRGB(58, 62, 78)
local REV = Color3.fromRGB(255, 72, 112)
local HOT = Color3.fromRGB(255, 44, 44)
local SPEED = Color3.fromRGB(184, 108, 255)
local GREEN = Color3.fromRGB(72, 226, 120)
local AMBER = Color3.fromRGB(255, 184, 40)
local ORANGE = Color3.fromRGB(255, 128, 36)
local NITRO = Color3.fromRGB(60, 200, 255)

local GEAR = Vector2.new(66, 64) -- centre of the gear ring
local GEAR_R = 48
local REV_FROM, REV_TO = 100, 270 -- degrees, clockwise on screen (90 = bottom, 270 = top)
local LINE_END = 268 -- the rev line along the top ends here
local DIAL = Vector2.new(326, 66) -- centre of the speed ring
local DIAL_R = 45
local DIAL_FROM, DIAL_SWEEP = 130, 280
local DAMAGE_R = 40
local LIGHTS = 10
local LIGHTS_FROM = 0.55 -- share of the redline where the first shift light comes on
local HALO, GLOW = 0.13, 0.34 -- strength of the two soft lines under a lit one
local SHIFT_POP = 0.2 -- seconds the new gear takes to slide in

export type Speedo = {
	frame: Frame,
	update: (car: Model, mph: number, now: number, dt: number) -> (),
}

local Speedo = {}

local function at(x: number, y: number): UDim2
	return UDim2.fromScale(x / W, y / H)
end

local function onCircle(centre: Vector2, radius: number, degrees: number): Vector2
	local a = math.rad(degrees)
	return centre + Vector2.new(math.cos(a), math.sin(a)) * radius
end

-- Bezier points along an arc (clockwise), appended to `points`.
local function addArc(points: { Path2DControlPoint }, centre: Vector2, radius: number, from: number, to: number)
	local pieces = math.max(math.ceil((to - from) / 60), 1)
	local step = (to - from) / pieces
	local reach = 4 / 3 * math.tan(math.rad(step) / 4) * radius
	for i = 0, pieces do
		local degrees = from + step * i
		local p = onCircle(centre, radius, degrees)
		local a = math.rad(degrees)
		local tangent = Vector2.new(-math.sin(a), math.cos(a)) * reach
		table.insert(points, Path2DControlPoint.new(at(p.X, p.Y), at(-tangent.X, -tangent.Y), at(tangent.X, tangent.Y)))
	end
end

local ARC_LENGTH = math.rad(REV_TO - REV_FROM) * GEAR_R
local REV_LENGTH = ARC_LENGTH + LINE_END - GEAR.X
local TOP = GEAR.Y - GEAR_R

-- The rev counter between two shares of the dial: round the gear ring, then along the top.
local function revPoints(from: number, to: number): { Path2DControlPoint }
	local points: { Path2DControlPoint } = {}
	local a, b = from * REV_LENGTH, to * REV_LENGTH
	if a < ARC_LENGTH then
		local function degrees(length: number): number
			return REV_FROM + (REV_TO - REV_FROM) * math.min(length / ARC_LENGTH, 1)
		end
		addArc(points, GEAR, GEAR_R, degrees(a), degrees(b))
	else
		table.insert(points, Path2DControlPoint.new(at(GEAR.X + a - ARC_LENGTH, TOP)))
	end
	if b > ARC_LENGTH then
		-- Straight on: the last arc point must not pull the line into a curve.
		if a < ARC_LENGTH then
			local last = points[#points]
			points[#points] = Path2DControlPoint.new(last.Position, last.LeftTangent, UDim2.new())
		end
		table.insert(points, Path2DControlPoint.new(at(GEAR.X + b - ARC_LENGTH, TOP)))
	end
	return points
end

-- Where the needle stands on the rev counter, and which way the counter runs there.
local function revSpot(share: number): (Vector2, number)
	local length = share * REV_LENGTH
	if length < ARC_LENGTH then
		local degrees = REV_FROM + (REV_TO - REV_FROM) * length / ARC_LENGTH
		return onCircle(GEAR, GEAR_R, degrees), degrees + 90
	end
	return Vector2.new(GEAR.X + length - ARC_LENGTH, TOP), 0
end

local function smooth(shown: number, target: number, rate: number, dt: number, snap: number): number
	shown += (target - shown) * (1 - math.exp(-rate * dt))
	return if math.abs(target - shown) < snap then target else shown
end

function Speedo.new(parent: Instance): Speedo
	local frame = Instance.new("Frame")
	frame.Name = "Speedometer"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.BackgroundTransparency = 1
	frame.Visible = false

	local function round(target: GuiObject, share: number?)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(share or 0.5, 0)
		corner.Parent = target
	end
	local function box(name: string, x: number, y: number, w: number, h: number, color: Color3, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.Position = at(x, y)
		f.Size = at(w, h)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = frame
		return f
	end
	local function dot(name: string, x: number, y: number, d: number, color: Color3, z: number): Frame
		local f = box(name, x - d / 2, y - d / 2, d, d, color, z)
		round(f)
		return f
	end
	local function text(name: string, x: number, y: number, w: number, h: number, color: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.Position = at(x, y)
		t.Size = at(w, h)
		t.BackgroundTransparency = 1
		t.FontFace = FONT
		t.Text = ""
		t.TextColor3 = color
		t.TextScaled = true
		t.ZIndex = 6
		t.Parent = frame
		return t
	end
	-- (Scripts may not make a Path2D see-through: a faint line is one mixed into the panel colour.)
	local paths: { { path: Path2D, thickness: number } } = {}
	local function path(name: string, color: Color3, thickness: number, strength: number, z: number): Path2D
		local p = Instance.new("Path2D")
		p.Name = name
		p.Color3 = INK:Lerp(color, strength)
		p.Thickness = thickness
		p.ZIndex = z
		p.Parent = frame
		table.insert(paths, { path = p, thickness = thickness })
		return p
	end
	-- A lit line: the line itself with two soft, wider ones under it.
	local function lit(name: string, color: Color3, thickness: number, z: number): { Path2D }
		return {
			path(name .. "Halo", color, thickness * 3, HALO, z),
			path(name .. "Glow", color, thickness * 1.8, GLOW, z + 1),
			path(name, color, thickness, 1, z + 2),
		}
	end
	local function draw(list: { Path2D }, points: { Path2DControlPoint }?)
		for _, p in list do
			p.Visible = points ~= nil
			if points then
				p:SetControlPoints(points)
			end
		end
	end
	local function paint(list: { Path2D }, color: Color3)
		list[1].Color3 = INK:Lerp(color, HALO)
		list[2].Color3 = INK:Lerp(color, GLOW)
		list[3].Color3 = color
	end

	-- Body: a dark glass pill and the small one under it.
	local function glass(target: Frame, transparency: number)
		target.BackgroundTransparency = transparency
		round(target)
		local edge = Instance.new("UIStroke")
		edge.Color = Color3.fromRGB(196, 206, 240)
		edge.Transparency = 0.82
		edge.Thickness = 1
		edge.Parent = target
		local sheen = Instance.new("UIGradient")
		sheen.Rotation = 90
		sheen.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 170))
		sheen.Parent = target
	end
	glass(box("Body", 6, 5, 382, 118, INK, 1), 0.2)
	glass(box("Foot", 106, 126, 178, 21, INK, 1), 0.2)

	-- Dots that fade in towards the edge of the gear ring.
	for ring = 0, 3 do
		local radius = 36 - ring * 5.5
		local size = 3.6 - ring * 0.8
		for step = 0, 9 - ring do
			local degrees = 102 + ring * 5 + step * (150 / (9 - ring))
			local p = onCircle(GEAR, radius, degrees)
			local d = dot("Dot", p.X, p.Y, size, REV, 2)
			d.BackgroundTransparency = 0.45 + ring * 0.13
		end
	end

	-- Rev counter.
	path("RevTrack", TRACK, 3, 0.8, 2):SetControlPoints(revPoints(0, 1))
	local redZone = path("RevRed", HOT, 3, 0.65, 3)
	local revs = lit("Rev", REV, 5, 3)
	local needle = box("Needle", 0, 0, 3, 16, WHITE, 7)
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	round(needle)

	-- Gear: the new one slides in while the old one slides out.
	local gear = text("Gear", GEAR.X - 32, GEAR.Y - 27, 64, 54, WHITE)
	gear.Text = "N"
	local ghost = text("GearOut", GEAR.X - 32, GEAR.Y - 27, 64, 54, WHITE)
	ghost.TextTransparency = 1

	-- Shift lights.
	local lights: { Frame } = {}
	for i = 1, LIGHTS do
		lights[i] = dot("Shift" .. i, 134 + (i - 1) * 13.4, 32, 6.4, TRACK, 4)
	end

	local rpmUnit = text("RpmUnit", 128, 41, 60, 10, MUTED)
	rpmUnit.Text = "RPM"
	rpmUnit.TextXAlignment = Enum.TextXAlignment.Left
	local rpmText = text("Rpm", 128, 51, 130, 32, WHITE)
	rpmText.TextXAlignment = Enum.TextXAlignment.Left

	-- Gearbox mode.
	local modes: { [string]: { chip: Frame, label: TextLabel } } = {}
	for i, mode in { "Auto", "Sport", "Manual" } do
		local x = 128 + (i - 1) * 26
		local chip = box("Mode" .. mode, x, 91, 21, 21, REV, 4)
		round(chip, 0.3)
		local letter = text("Letter" .. mode, x + 3, 95, 15, 13, MUTED)
		letter.Text = mode:sub(1, 1)
		modes[mode] = { chip = chip, label = letter }
	end

	-- Speed ring.
	local ringTrack: { Path2DControlPoint } = {}
	addArc(ringTrack, DIAL, DIAL_R, DIAL_FROM, DIAL_FROM + DIAL_SWEEP)
	path("SpeedTrack", TRACK, 4, 0.8, 2):SetControlPoints(ringTrack)
	local ring = lit("SpeedArc", SPEED, 5, 3)
	local unit = text("Unit", DIAL.X - 22, DIAL.Y - 26, 44, 11, MUTED)
	unit.Text = "MPH"
	-- "Value" is also read by the K63 and RS3 cabin displays: keep the name and plain digits.
	local value = text("Value", DIAL.X - 34, DIAL.Y - 14, 68, 32, WHITE)
	value.Text = "0"

	-- ABS, nitro, traction control.
	local function word(name: string, x: number, w: number)
		text(name, x, 131, w, 11, MUTED).Text = name
	end
	word("ABS", 116, 30)
	word("TC", 256, 20)
	local absLight = dot("AbsLight", 153, 136.5, 7, GREEN, 6)
	local tcLight = dot("TcLight", 247, 136.5, 7, GREEN, 6)
	local tank = box("Nitro", 164, 133, 72, 7, TRACK, 4)
	round(tank)
	local tankFill = Instance.new("Frame")
	tankFill.Name = "Fill"
	tankFill.BorderSizePixel = 0
	tankFill.BackgroundColor3 = NITRO
	tankFill.Size = UDim2.fromScale(0, 1)
	tankFill.Parent = tank
	round(tankFill)

	-- Damage: a thin arc just inside the gear ring, hidden on a car without a scratch.
	local hurt = path("Damage", AMBER, 3, 1, 4)
	hurt.Visible = false

	-- Fit the screen. Lines do not scale by themselves, so their widths follow here.
	local function fit()
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		-- (view.X - 484 keeps clear of the touch buttons on small phones; see HudLayout.spec.)
		local wanted = if view.X < 500 then view.X * 0.44 else math.min(view.X * 0.22, view.Y * 0.48, view.X - 484)
		local width = math.floor(math.clamp(wanted, 150, 344))
		frame.Size = UDim2.fromOffset(width, math.floor(width / ASPECT))
		for _, p in paths do
			p.path.Thickness = math.max(p.thickness * width / W, 1)
		end
	end
	fit()
	local watching: RBXScriptConnection? = nil
	local function watchCamera()
		if watching then
			watching:Disconnect()
		end
		local camera = workspace.CurrentCamera
		watching = if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) else nil
		fit()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()
	frame.Parent = parent

	-- What is on the dial now, so nothing is redrawn for no reason.
	local vehicle: any = nil
	local redline, dialRpm, dialMph = 7000, 8000, 160
	local shownRpm, shownNitro, shownDamage = 0, 0, 0
	local drawnRev, drawnMph, drawnDamage = -1, -1, -1
	local drawnMode: any = nil
	local lastGear, order = "N", 0
	local poppedAt, popFrom = -1, 1
	local gearOrder = { R = -1, N = 0 }

	local function newCar(id: any)
		vehicle = id
		local gearbox = Gearboxes.Get(id)
		redline = gearbox.Redline
		dialRpm = math.floor(redline / 1000 + 1) * 1000
		local config = (CarConfig.Vehicles :: any)[id]
		local top = if config then config.MaxSpeedMph else 160
		dialMph = math.ceil((top + 5) / 20) * 20
		redZone:SetControlPoints(revPoints(redline / dialRpm, 1))
		shownRpm, drawnRev, drawnMph = gearbox.Idle, -1, -1
	end

	local function update(car: Model, mph: number, now: number, dt: number)
		local id = car:GetAttribute("VehicleId")
		if id ~= vehicle or drawnRev < 0 then
			newCar(id)
		end

		-- Revs.
		local share = tonumber(car:GetAttribute("RpmFraction")) or 0
		shownRpm = smooth(shownRpm, math.clamp(share, 0, 1) * redline, 26, dt, 4)
		local atRed = shownRpm >= redline * 0.965
		-- (Lights stay on instead of blinking when screen flashes are off in Settings.)
		local still = Players.LocalPlayer:GetAttribute(Names.Attributes.ScreenLights) == false
		local flash = still or now * 6 % 1 < 0.5
		local rev = math.clamp(shownRpm / dialRpm, 0, 1)
		if math.abs(rev - drawnRev) > 0.0015 or drawnRev < 0 then
			drawnRev = rev
			draw(revs, if rev > 0.004 then revPoints(0, rev) else nil)
			local spot, turn = revSpot(rev)
			needle.Position = at(spot.X, spot.Y)
			needle.Rotation = turn
			rpmText.Text = tostring(math.floor(shownRpm / 50 + 0.5) * 50)
			paint(revs, if atRed then HOT else REV)
		end
		local lit01 = (shownRpm / redline - LIGHTS_FROM) / (0.965 - LIGHTS_FROM)
		for i, light in lights do
			local on = lit01 * LIGHTS >= i and (not atRed or flash)
			light.BackgroundColor3 = if not on
				then TRACK
				elseif atRed or i > 8 then HOT
				elseif i > 5 then AMBER
				else GREEN
		end

		-- Speed.
		local whole = tostring(math.floor(math.abs(mph) + 0.5))
		if value.Text ~= whole then
			value.Text = whole
		end
		local turn = math.clamp(math.abs(mph) / dialMph, 0, 1)
		if math.abs(turn - drawnMph) > 0.001 or drawnMph < 0 then
			drawnMph = turn
			local points: { Path2DControlPoint } = {}
			addArc(points, DIAL, DIAL_R, DIAL_FROM, DIAL_FROM + math.max(DIAL_SWEEP * turn, 1))
			draw(ring, if turn > 0.004 then points else nil)
		end

		-- Gear.
		local shownGear = tostring(car:GetAttribute("Gear") or "N")
		if shownGear ~= lastGear then
			local newOrder = tonumber(shownGear) or (gearOrder :: any)[shownGear] or 0
			popFrom = if newOrder >= order then 1 else -1
			order = newOrder
			ghost.Text = lastGear
			gear.Text = shownGear
			lastGear = shownGear
			poppedAt = now
		end
		local pop = math.clamp((now - poppedAt) / SHIFT_POP, 0, 1)
		if poppedAt > 0 then
			local ease = 1 - (1 - pop) ^ 3
			gear.Position = at(GEAR.X - 32, GEAR.Y - 27 + 16 * popFrom * (1 - ease))
			gear.TextTransparency = 1 - ease
			ghost.Position = at(GEAR.X - 32, GEAR.Y - 27 - 16 * popFrom * ease)
			ghost.TextTransparency = math.min(0.35 + ease * 0.9, 1)
			gear.TextColor3 = REV:Lerp(WHITE, ease)
			if pop >= 1 then
				poppedAt = -1
			end
		end

		local mode = car:GetAttribute("Transmission") or "Auto"
		if mode ~= drawnMode then
			drawnMode = mode
			for name, m in modes do
				m.chip.BackgroundTransparency = if name == mode then 0 else 1
				m.label.TextColor3 = if name == mode then WHITE else MUTED
			end
		end

		-- ABS and traction control: green = ready, blinking amber = working. Traction control is
		-- off (a dark light) while you hold a drift.
		local absOn = car:GetAttribute("AbsActive") == true
		absLight.BackgroundColor3 = if absOn then (if flash then AMBER else TRACK) else GREEN
		local drifting = math.abs(tonumber(car:GetAttribute("DriftAngle")) or 0) > 0.05
		local throttle = tonumber(car:GetAttribute("Throttle")) or 0
		local slipping = car:GetAttribute("Skidding") == true and throttle > 0.1
		tcLight.BackgroundColor3 = if drifting
			then TRACK
			elseif slipping then (if flash then AMBER else TRACK)
			else GREEN

		-- Nitro.
		local nitro = car:GetAttribute(Names.ReadAttributes.Nitro)
		tank.Visible = typeof(nitro) == "number"
		if typeof(nitro) == "number" then
			shownNitro = smooth(shownNitro, math.clamp(nitro, 0, 1), 10, dt, 0.002)
			tankFill.Size = UDim2.fromScale(shownNitro, 1)
			tankFill.Visible = shownNitro > 0.02
			tankFill.BackgroundColor3 = if car:GetAttribute("NitroActive") == true or nitro >= 0.999
				then NITRO:Lerp(WHITE, 0.4 + 0.4 * math.sin(now * (if nitro >= 0.999 then 6 else 16)))
				else NITRO
		end

		-- Damage.
		local damage = math.clamp(tonumber(car:GetAttribute(Names.ReadAttributes.Damage)) or 0, 0, 1)
		shownDamage = smooth(shownDamage, damage, 8, dt, 0.002)
		hurt.Visible = damage >= 0.02
		if hurt.Visible and math.abs(shownDamage - drawnDamage) > 0.001 then
			drawnDamage = shownDamage
			local points: { Path2DControlPoint } = {}
			addArc(points, GEAR, DAMAGE_R, REV_FROM, REV_FROM + math.max(320 * shownDamage, 4))
			hurt:SetControlPoints(points)
			hurt.Color3 = if damage >= 0.6 then HOT elseif damage >= 0.3 then ORANGE else AMBER
		end
	end

	return { frame = frame, update = update }
end

return Speedo
