--!strict
-- The speedometer for every car (Abdur 2026-12-22, own look per car 2026-12-24). The numbers come
-- from Shared/Gearboxes (gears, redline, rev dial) and the car's top speed. The look and colours come
-- from Shared/GaugeStyles: where each thing sits, the kind of rev counter, fonts and plates.
-- Every look shows the same things: gear, revs, shift lights, RPM, gearbox mode (Auto / Sport /
-- Manual), speed, damage (hidden without a scratch), ABS light, nitro tank, traction control light.
-- Everything is drawn here (Path2D and frames, no images) and only redrawn when it changes. The
-- parts are kept when you change car; only plates and dial marks are made again. Used by Client/Hud,
-- which owns when it is shown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Gearboxes = require(AbdurShared:WaitForChild("Gearboxes"))
local GaugeStyles = require(AbdurShared:WaitForChild("GaugeStyles"))
local Names = require(AbdurShared:WaitForChild("Names"))
local ShieldMath = require(AbdurShared:WaitForChild("ShieldMath"))
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))

-- Everything below is laid out on a 400 x 150 sheet and scaled to the screen.
local W, H = 400, 150
local ASPECT = W / H

local INK = Color3.fromRGB(9, 11, 18)
local WHITE = Color3.new(1, 1, 1)
local MUTED = Color3.fromRGB(150, 156, 176)
local TRACK = Color3.fromRGB(58, 62, 78)
local HOT = Color3.fromRGB(255, 44, 44)
local GREEN = Color3.fromRGB(72, 226, 120)
local AMBER = Color3.fromRGB(255, 184, 40)
local ORANGE = Color3.fromRGB(255, 128, 36)
local NITRO = Color3.fromRGB(60, 200, 255)

local LIGHTS = 10
local LIGHTS_FROM = 0.55 -- share of the redline where the first shift light comes on
local HALO, GLOW = 0.13, 0.34 -- strength of the two soft lines under a lit one
local SHIFT_POP = 0.2 -- seconds the new gear takes to slide in
local MAX_PLATES = ShieldMath.Hits
local PLATE = Color3.fromRGB(196, 222, 244)
local PLATE_W, PLATE_STEP = 19, 23
local PLATE_FLASH = 0.45 -- seconds a broken plate flares
local NUMBERS_FROM = 250 -- px: a gauge narrower than this leaves out the small dial numbers
local PLATES_UP = 1.7 -- the shield plates are drawn this much bigger on such a small gauge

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
	local pieces = math.max(math.ceil(math.abs(to - from) / 60), 1)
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

-- A track: arcs and lines, one after the other, that a dial runs along.
type Leg = { piece: GaugeStyles.Piece, length: number }
type Track = { legs: { Leg }, length: number }

local function newTrack(pieces: { GaugeStyles.Piece }): Track
	local track: Track = { legs = {}, length = 0 }
	for _, piece in pieces do
		local length = if piece.Kind == "Arc"
			then math.rad(math.abs(piece.To - piece.From)) * piece.R
			else math.sqrt((piece.ToX - piece.X) ^ 2 + (piece.ToY - piece.Y) ^ 2)
		table.insert(track.legs, { piece = piece, length = length })
		track.length += length
	end
	return track
end

-- The control points between two shares of the track.
local function trackPoints(track: Track, from: number, to: number): { Path2DControlPoint }
	local points: { Path2DControlPoint } = {}
	local a, b = from * track.length, to * track.length
	local start = 0
	for _, leg in track.legs do
		local first = math.clamp((a - start) / leg.length, 0, 1)
		local last = math.clamp((b - start) / leg.length, 0, 1)
		start += leg.length
		if last > first then
			local piece = leg.piece
			local added: { Path2DControlPoint } = {}
			if piece.Kind == "Arc" then
				local sweep = piece.To - piece.From
				addArc(
					added,
					Vector2.new(piece.X, piece.Y),
					piece.R,
					piece.From + sweep * first,
					piece.From + sweep * last
				)
			else
				local dx, dy = piece.ToX - piece.X, piece.ToY - piece.Y
				table.insert(added, Path2DControlPoint.new(at(piece.X + dx * first, piece.Y + dy * first)))
				table.insert(added, Path2DControlPoint.new(at(piece.X + dx * last, piece.Y + dy * last)))
			end
			-- Where two pieces meet there is one point: it comes in like the old one and leaves
			-- like the new one.
			if #points > 0 then
				local old, new = points[#points], added[1]
				points[#points] = Path2DControlPoint.new(new.Position, old.LeftTangent, new.RightTangent)
				table.remove(added, 1)
			end
			table.move(added, 1, #added, #points + 1, points)
		end
	end
	return points
end

-- Where a share of the track is, `inset` inside it, and which way the track runs there.
local function trackSpot(track: Track, share: number, inset: number): (Vector2, number)
	local along = math.clamp(share, 0, 1) * track.length
	for i, leg in track.legs do
		if along <= leg.length or i == #track.legs then
			local part = math.min(along / leg.length, 1)
			local piece = leg.piece
			if piece.Kind == "Arc" then
				local degrees = piece.From + (piece.To - piece.From) * part
				return onCircle(Vector2.new(piece.X, piece.Y), piece.R - inset, degrees), degrees + 90
			end
			local dx, dy = piece.ToX - piece.X, piece.ToY - piece.Y
			local side = Vector2.new(-dy, dx).Unit * inset
			return Vector2.new(piece.X + dx * part, piece.Y + dy * part) + side, math.deg(math.atan2(dy, dx))
		end
		along -= leg.length
	end
	return Vector2.zero, 0
end

-- Dark letters read better on this colour than white ones.
local function bright(color: Color3): boolean
	return color.R * 0.3 + color.G * 0.59 + color.B * 0.11 > 0.6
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
	local function text(name: string, color: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Text = ""
		t.TextColor3 = color
		t.TextScaled = true
		t.ZIndex = 6
		t.Parent = frame
		return t
	end
	local function place(target: GuiObject, spot: GaugeStyles.Box)
		target.Position = at(spot.X, spot.Y)
		target.Size = at(spot.W, spot.H)
	end
	-- (Scripts may not make a Path2D see-through: a faint line is one mixed into the panel colour.)
	local widths: { [Path2D]: number } = {}
	local function path(name: string, color: Color3, thickness: number, strength: number, z: number): Path2D
		local p = Instance.new("Path2D")
		p.Name = name
		p.Color3 = INK:Lerp(color, strength)
		p.ZIndex = z
		p.Parent = frame
		widths[p] = thickness
		return p
	end
	-- A lit line: the line itself with two soft, wider ones under it.
	local function lit(name: string, z: number): { Path2D }
		return {
			path(name .. "Halo", WHITE, 1, HALO, z),
			path(name .. "Glow", WHITE, 1, GLOW, z + 1),
			path(name, WHITE, 1, 1, z + 2),
		}
	end
	local function widen(list: { Path2D }, thickness: number)
		widths[list[1]] = math.min(thickness * 3, thickness + 10)
		widths[list[2]] = math.min(thickness * 1.8, thickness + 4)
		widths[list[3]] = thickness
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

	-- Plates and dial marks: made again for each car. The numbers are apart, so small screens can
	-- leave them out.
	local back = box("Back", 0, 0, W, H, INK, 1)
	back.BackgroundTransparency = 1
	local face = box("Face", 0, 0, W, H, INK, 3)
	face.BackgroundTransparency = 1
	local numbers = box("Numbers", 0, 0, W, H, INK, 3)
	numbers.BackgroundTransparency = 1

	local revTrackPath = path("RevTrack", TRACK, 3, 0.8, 2)
	local redZone = path("RevRed", HOT, 3, 0.65, 3)
	local revs = lit("Rev", 3)
	local speedTrackPath = path("SpeedTrack", TRACK, 4, 0.8, 2)
	local ring = lit("SpeedArc", 3)
	local function newNeedle(name: string): Frame
		local n = box(name, 0, 0, 3, 16, WHITE, 7)
		n.AnchorPoint = Vector2.new(0.5, 0.5)
		round(n)
		return n
	end
	local needle = newNeedle("Needle")
	local speedNeedle = newNeedle("SpeedNeedle")

	-- Gear: the new one slides in while the old one slides out.
	local gear = text("Gear", WHITE)
	gear.Text = "N"
	local ghost = text("GearOut", WHITE)
	ghost.TextTransparency = 1

	local lights: { Frame } = {}
	for i = 1, LIGHTS do
		lights[i] = box("Shift" .. i, 0, 0, 6, 6, TRACK, 4)
		round(lights[i])
	end

	local rpmUnit = text("RpmUnit", MUTED)
	rpmUnit.Text = "RPM"
	local rpmText = text("Rpm", WHITE)

	-- Gearbox mode.
	local modes: { [string]: { chip: Frame, label: TextLabel } } = {}
	for _, mode in { "Auto", "Sport", "Manual" } do
		local chip = box("Mode" .. mode, 0, 0, 21, 21, WHITE, 4)
		round(chip, 0.3)
		local letter = text("Letter" .. mode, MUTED)
		letter.Text = mode:sub(1, 1)
		modes[mode] = { chip = chip, label = letter }
	end

	local unit = text("Unit", MUTED)
	unit.Text = "MPH"
	-- "Value" is also read by the K63 and RS3 cabin displays: keep the name and plain digits.
	local value = text("Value", WHITE)
	value.Text = "0"

	-- ABS, nitro, traction control.
	local words = { text("ABS", MUTED), text("TC", MUTED) }
	words[1].Text, words[2].Text = "ABS", "TC"
	place(words[1], { X = 116, Y = 131, W = 30, H = 11 })
	place(words[2], { X = 256, Y = 131, W = 20, H = 11 })
	local absLight = box("AbsLight", 149.5, 133, 7, 7, GREEN, 6)
	round(absLight)
	local tcLight = box("TcLight", 243.5, 133, 7, 7, GREEN, 6)
	round(tcLight)
	local tank = box("Nitro", 164, 133, 72, 7, TRACK, 4)
	round(tank)
	local tankFill = Instance.new("Frame")
	tankFill.Name = "Fill"
	tankFill.BorderSizePixel = 0
	tankFill.BackgroundColor3 = NITRO
	tankFill.Size = UDim2.fromScale(0, 1)
	tankFill.Parent = tank
	round(tankFill)

	-- Damage: a thin line, hidden on a car without a scratch.
	local hurt = path("Damage", AMBER, 3, 1, 4)
	hurt.Visible = false

	-- Shield plates left (hidden without a shield, then Client/ShieldButton is there): a row of slanted plates over the gauge.
	local rack = box("Armor", 100, -21, 200, 17, INK, 1)
	rack.BackgroundTransparency = 0.2
	rack.Visible = false
	round(rack)
	local plates: { Frame } = {}
	for i = 1, MAX_PLATES do
		local plate = box(`Plate{i}`, 0, 0, PLATE_W, 9, PLATE, 3)
		plate.AnchorPoint = Vector2.new(0.5, 0.5)
		local shine = Instance.new("UIGradient")
		shine.Rotation = 65
		shine.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(170, 184, 204)),
			ColorSequenceKeypoint.new(0.5, WHITE),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 164, 186)),
		})
		shine.Parent = plate
		round(plate, 0.25)
		plates[i] = plate
	end

	local plateScale = 1
	-- Fit the screen. Lines do not scale by themselves, so their widths follow here.
	local function fit()
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		-- (view.X - 484 keeps clear of the touch buttons on small phones; see HudLayout.spec.)
		local wanted = if view.X < 500 then view.X * 0.44 else math.min(view.X * 0.22, view.Y * 0.48, view.X - 484)
		local width = math.floor(math.clamp(wanted, 150, 344))
		frame.Size = UDim2.fromOffset(width, math.floor(width / ASPECT))
		for p, thickness in widths do
			p.Thickness = math.max(thickness * width / W, 1)
		end
		numbers.Visible = width >= NUMBERS_FROM
		plateScale = if width >= NUMBERS_FROM then 1 else PLATES_UP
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
	local vehicle: any = false
	local look, colours = GaugeStyles.Get(nil)
	local revTrack, speedTrack, damageTrack = newTrack({}), newTrack({}), newTrack({})
	local blocks: { Frame } = {}
	local onFace = WHITE
	local redline, dialRpm, dialMph = 7000, 8000, 160
	local shownRpm, shownNitro, shownDamage = 0, 0, 0
	local drawnRev, drawnMph, drawnDamage = -1, -1, -1
	local drawnBlocks, drawnHot = -1, false
	local drawnMode: any = nil
	local platesLeft, platesTotal, drawnPlates, plateLostAt = -1, -1, -1, -math.huge
	local platesAt = 0 -- the scale the row was laid out for
	local lastGear, order = "N", 0
	local poppedAt, popFrom = -1, 1
	local gearOrder = { R = -1, N = 0 }

	-- Marks and numbers along a dial: `steps` big ones with a small one between each.
	local function mark(
		dial: GaugeStyles.Dial,
		track: Track,
		top: number,
		step: number,
		unitSize: number,
		color: Color3,
		hot: number
	)
		local marks = dial.Marks
		if not marks then
			return
		end
		for half = 0, math.floor(top / step * 2 + 0.01) do
			local amount = half * step / 2
			local big = half % 2 == 0
			local shade = if amount >= hot then HOT else color
			local long = if big then marks.Length else marks.Length * 0.55
			local spot, turn = trackSpot(track, amount / top, marks.In - (marks.Length - long) / 2)
			local tick = box("Mark", spot.X, spot.Y, if big then 2 else 1.3, long, shade, 1)
			tick.AnchorPoint = Vector2.new(0.5, 0.5)
			tick.Rotation = turn
			tick.BackgroundTransparency = if big then 0 else 0.35
			tick.Parent = face
			if big and marks.Numbers and marks.Size then
				local middle = trackSpot(track, amount / top, marks.Numbers)
				local number = text("Number", shade)
				place(number, {
					X = middle.X - marks.Size,
					Y = middle.Y - marks.Size / 2,
					W = marks.Size * 2,
					H = marks.Size,
				})
				number.FontFace = look.Font
				number.Text = tostring(math.floor(amount / unitSize + 0.5))
				number.Parent = numbers
			end
		end
	end

	local function dress()
		back:ClearAllChildren()
		face:ClearAllChildren()
		numbers:ClearAllChildren()
		table.clear(blocks)
		onFace = colours.OnFace or WHITE

		for i, plate in look.Plates do
			local p = box("Plate", plate.X, plate.Y, plate.W, plate.H, INK, i)
			p.Rotation = plate.Turn or 0
			p.BackgroundTransparency = plate.Clear
			p.BackgroundColor3 = if plate.Face then colours.Face or INK else INK
			round(p, plate.Round)
			local edge = Instance.new("UIStroke")
			edge.Color = if plate.Edge then colours.Rev else Color3.fromRGB(196, 206, 240)
			edge.Transparency = if plate.Edge then 0.25 else 0.82
			edge.Thickness = if plate.Edge then 1.5 else 1
			edge.Parent = p
			local sheen = Instance.new("UIGradient")
			sheen.Rotation = 90 - p.Rotation
			sheen.Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 150, 170))
			sheen.Parent = p
			p.Parent = back
		end
		if look.Dots then
			-- Dots that fade in towards the edge of the gear ring.
			local middle = Vector2.new(look.Gear.X + look.Gear.W / 2, look.Gear.Y + look.Gear.H / 2)
			for ringNumber = 0, 3 do
				local size = 3.6 - ringNumber * 0.8
				for step = 0, 9 - ringNumber do
					local degrees = 102 + ringNumber * 5 + step * (150 / (9 - ringNumber))
					local p = onCircle(middle, 36 - ringNumber * 5.5, degrees)
					local d = box("Dot", p.X - size / 2, p.Y - size / 2, size, size, colours.Rev, 1)
					round(d)
					d.BackgroundTransparency = 0.45 + ringNumber * 0.13
					d.Parent = face
				end
			end
		end

		revTrack, speedTrack = newTrack(look.Rev.Track), newTrack(look.Speed.Track)
		damageTrack = newTrack(look.Damage)
		local count = look.Rev.Blocks or 0
		for i = 1, count do
			local spot, turn = trackSpot(revTrack, (i - 0.5) / count, 0)
			local size = revTrack.length / count * 0.66
			local block = box("Block", spot.X, spot.Y, size, 15, TRACK, 1)
			block.AnchorPoint = Vector2.new(0.5, 0.5)
			block.Rotation = turn + 14
			round(block, 0.2)
			block.Parent = face
			blocks[i] = block
		end
		-- Bars keep their full width as a track; dials get a thin one.
		local function base(p: Path2D, dial: GaugeStyles.Dial, track: Track, from: number)
			widths[p] = if dial.Fill then math.max(dial.Width * 0.7, 3) else dial.Width
			p:SetControlPoints(trackPoints(track, from, 1))
		end
		revTrackPath.Visible = count == 0
		redZone.Visible = count == 0
		base(revTrackPath, look.Rev, revTrack, 0)
		base(redZone, look.Rev, revTrack, redline / dialRpm)
		base(speedTrackPath, look.Speed, speedTrack, 0)
		local dialLine = if colours.Face then INK:Lerp(onFace, 0.75) else INK:Lerp(TRACK, 0.8)
		revTrackPath.Color3 = dialLine
		widen(revs, look.Rev.Width)
		widen(ring, look.Speed.Width)
		draw(revs, nil)
		draw(ring, nil)
		paint(revs, colours.Rev)
		paint(ring, colours.Speed)
		mark(look.Rev, revTrack, dialRpm, 1000, 1000, onFace, redline - 1)
		mark(look.Speed, speedTrack, dialMph, if dialMph > 300 then 100 else 20, 1, WHITE, math.huge)

		for target, spec in
			{ [needle] = look.Rev.Needle or false, [speedNeedle] = look.Speed.Needle or false } :: { [Frame]: any }
		do
			target.Visible = spec ~= false
			if spec then
				target.Size = at(spec.W, spec.H)
			end
		end
		needle.BackgroundColor3 = if look.Rev.Fill then WHITE else colours.Rev
		speedNeedle.BackgroundColor3 = colours.Speed

		for _, label in { gear, ghost, rpmUnit, rpmText, unit, value, words[1], words[2] } do
			label.FontFace = look.Font
		end
		place(gear, look.Gear)
		place(ghost, look.Gear)
		place(rpmUnit, look.RpmUnit)
		place(rpmText, look.Rpm)
		place(value, look.Value)
		place(unit, look.Unit)
		gear.TextColor3, ghost.TextColor3 = onFace, onFace
		gear.TextTransparency, ghost.TextTransparency, poppedAt = 0, 1, -1
		local side = if look.Centred then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		rpmUnit.TextXAlignment = side
		rpmText.TextXAlignment = side
		for i, light in lights do
			place(light, {
				X = look.Lights.X + (i - 1) * look.Lights.Step - look.Lights.W / 2,
				Y = look.Lights.Y - look.Lights.H / 2,
				W = look.Lights.W,
				H = look.Lights.H,
			})
		end
		for i, name in { "Auto", "Sport", "Manual" } do
			local x = look.Modes.X + (i - 1) * look.Modes.Step
			place(modes[name].chip, { X = x, Y = look.Modes.Y, W = 21, H = 21 })
			place(modes[name].label, { X = x + 3, Y = look.Modes.Y + 3.5, W = 15, H = 14 })
			modes[name].label.FontFace = look.Font
			modes[name].chip.BackgroundColor3 = colours.Rev
		end
		drawnRev, drawnMph, drawnDamage, drawnBlocks, drawnMode = -1, -1, -1, -1, nil
		fit()
	end

	local function newCar(id: any)
		vehicle = id
		local gearbox = Gearboxes.Get(id)
		redline = gearbox.Redline
		dialRpm = math.floor(redline / 1000 + 1) * 1000
		local config = (CarConfig.Vehicles :: any)[id]
		local top = if config then config.MaxSpeedMph else 160
		dialMph = math.ceil((top + 5) / 20) * 20
		look, colours = GaugeStyles.Get(id)
		dress()
		shownRpm = gearbox.Idle
	end

	local function update(car: Model, mph: number, now: number, dt: number)
		local id = car:GetAttribute("VehicleId")
		if id ~= vehicle then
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
		if math.abs(rev - drawnRev) > 0.0015 or drawnRev < 0 or atRed ~= drawnHot then
			drawnRev, drawnHot = rev, atRed
			local color = if atRed then HOT else colours.Rev
			if look.Rev.Fill then
				draw(revs, if rev > 0.004 then trackPoints(revTrack, 0, rev) else nil)
				paint(revs, color)
			end
			local pin = look.Rev.Needle
			if pin then
				local spot, turn = trackSpot(revTrack, rev, pin.In)
				needle.Position = at(spot.X, spot.Y)
				needle.Rotation = turn
			end
			local on = math.floor(rev * #blocks + 0.5) + (if atRed then 1000 else 0)
			if on ~= drawnBlocks then
				drawnBlocks = on
				for i, block in blocks do
					local shining = i <= on % 1000
					local red = (i - 0.5) / #blocks >= redline / dialRpm * 0.965
					block.BackgroundColor3 = if shining
						then (if red then HOT else color)
						else (if red then HOT else TRACK)
					block.BackgroundTransparency = if shining then 0 else 0.55
				end
			end
			rpmText.Text = tostring(math.floor(shownRpm / 50 + 0.5) * 50)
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
			if look.Speed.Fill then
				draw(ring, if turn > 0.004 then trackPoints(speedTrack, 0, turn) else nil)
			end
			local pin = look.Speed.Needle
			if pin then
				local spot, way = trackSpot(speedTrack, turn, pin.In)
				speedNeedle.Position = at(spot.X, spot.Y)
				speedNeedle.Rotation = way
			end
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
			gear.Position = at(look.Gear.X, look.Gear.Y + 16 * popFrom * (1 - ease))
			gear.TextTransparency = 1 - ease
			ghost.Position = at(look.Gear.X, look.Gear.Y - 16 * popFrom * ease)
			ghost.TextTransparency = math.min(0.35 + ease * 0.9, 1)
			gear.TextColor3 = colours.Rev:Lerp(onFace, ease)
			if pop >= 1 then
				poppedAt = -1
			end
		end

		local mode = car:GetAttribute("Transmission") or "Auto"
		if mode ~= drawnMode then
			drawnMode = mode
			for name, m in modes do
				m.chip.BackgroundTransparency = if name == mode then 0 else 1
				m.label.TextColor3 = if name ~= mode then MUTED elseif bright(colours.Rev) then INK else WHITE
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
			hurt:SetControlPoints(trackPoints(damageTrack, 0, math.max(shownDamage, 0.03)))
			hurt.Color3 = if damage >= 0.6 then HOT elseif damage >= 0.3 then ORANGE else AMBER
		end

		-- Shield plates: one for each hit it still takes.
		local left, showing = ShieldMath.Read(car)
		local total = if showing then ShieldMath.Hits else 0
		if total ~= platesTotal or plateScale ~= platesAt then
			platesTotal, platesLeft, platesAt = total, left, plateScale
			rack.Visible = total > 0
			local wide = total * PLATE_STEP + 12
			rack.Position = at(W / 2 - wide / 2 * plateScale, -4 - 17 * plateScale)
			rack.Size = at(wide * plateScale, 17 * plateScale)
			for i, plate in plates do
				plate.Visible = i <= total
				plate.Position = at(W / 2 + (i - (total + 1) / 2) * PLATE_STEP * plateScale, -4 - 8.5 * plateScale)
			end
			plateLostAt = -math.huge
			for i, plate in plates do
				plate.BackgroundColor3 = if i <= left then PLATE else TRACK
				plate.Size = at(PLATE_W * plateScale, 9 * plateScale)
			end
		elseif left ~= platesLeft then
			if left < platesLeft then
				plateLostAt = now
			end
			platesLeft = left
		end
		if total > 0 and now - plateLostAt < PLATE_FLASH + 0.2 or left ~= drawnPlates then
			drawnPlates = left
			local flash = 1 - math.clamp((now - plateLostAt) / PLATE_FLASH, 0, 1)
			for i, plate in plates do
				local have = i <= left
				local rest = if not have then TRACK elseif left == 1 then ORANGE else PLATE
				-- The plate that just broke flares up and shrinks away.
				local broke = i == left + 1 and flash > 0
				plate.BackgroundColor3 = if broke then TRACK:Lerp(WHITE, flash) else rest
				local grow = if broke then 1 + 0.55 * flash else 1
				plate.Size = at(PLATE_W * grow * plateScale, 9 * grow * plateScale)
			end
		end
	end

	return { frame = frame, update = update }
end

return Speedo
