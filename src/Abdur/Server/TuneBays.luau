--!strict
-- The private tuning bays, one look per shop tier (Abdur 2026-12-24, from his garage reference
-- photos: "the background of every tune shop depending on the tier, better the higher the tier"):
--   1 Barak Tunes         rusty shed: brick and tin walls, timber trusses, string bulbs, oil stains
--   2 Manny & Sons Auto   family workshop: painted block walls, checker mat, two-post lift, tube lights
--   3 Redline Motorworks  pitched panel ceiling, wood slats, tiled floor, dyno, neon rev counter
--   4 VANTABLACK          black hall: mezzanine lounge over a glass office, neon sculptures, bikes
--   5 EVENT HORIZON       huge dark dome of stars, a black hole with a turning disc, turntable, laser arch
-- Rooms are wide enough for the camera to go right round the car (attributes CamCentre / CamHalf,
-- read by Client/TuneCamera). The car stands in the middle. Server/TuneGarages places one per
-- visiting player; Client/TuneBay animates LiftArm, Roller, Turntable, LaserArch, the screens and
-- every Model with a "SpinSpeed". The street shops stay in Server/TuneShops.
-- Props come from Assets/Abdur/TuneKit (own Blender meshes) when it is there, else from Nafis's
-- InteriorKit or a plain part version. Nothing may overlap: tests walk every "Prop" pair.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TuneBays = {}

local M = Enum.Material
local F = Enum.Font

-- W (x), H, L (z) per tier; the roller door is at -Z, the car faces +Z.
TuneBays.Sizes = {
	Vector3.new(56, 16, 60),
	Vector3.new(66, 18, 70),
	Vector3.new(84, 22, 88),
	Vector3.new(104, 28, 108),
	Vector3.new(136, 44, 136),
} :: { Vector3 }
-- Room the camera may use: centre z, half width, top, half length.
local CAMERA: { { number } } = {
	{ 0, 21, 14, 23 },
	{ 0, 26, 16, 28 },
	{ 0, 33, 18, 35 },
	{ -5, 41, 24, 38 },
	{ -12, 55, 21, 42 },
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function kitFolder(owner: string, name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local mine = assets and assets:FindFirstChild(owner)
	return mine and mine:FindFirstChild(name)
end

function TuneBays.Build(tier: number, name: string, cf: CFrame): (Model, CFrame)
	local size = TuneBays.Sizes[tier]
	local W, H, L = size.X, size.Y, size.Z
	local model = Instance.new("Model")
	model.Name = `Bay{tier}`
	model:SetAttribute("Tier", tier)
	local room = Instance.new("Folder")
	room.Name = "Room"
	room.Parent = model
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = model
	local tuneKit, interiorKit = kitFolder("Abdur", "TuneKit"), kitFolder("Nafis", "InteriorKit")

	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	local function box(parent: Instance, s: Vector3, c: CFrame, colour: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = s
		p.CFrame = c
		p.Color = colour
		p.Material = mat
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end
	local function solid(parent: Instance, s: Vector3, c: CFrame, colour: Color3, mat: Enum.Material): Part
		local p = box(parent, s, c, colour, mat)
		p.CanCollide, p.CanQuery = true, true
		return p
	end
	-- round bar between two points, in bay coordinates
	local function bar(parent: Instance, a: Vector3, b: Vector3, d: number, colour: Color3, mat: Enum.Material): Part
		local dir = (b - a).Unit
		local up = if math.abs(dir.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
		local c = cf * CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.pi / 2, 0)
		local p = box(parent, Vector3.new((b - a).Magnitude, d, d), c, colour, mat)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	-- a bent neon tube through points, a ball on each corner so the bends read as one tube
	local function neon(points: { Vector3 }, d: number, colour: Color3, round: boolean?)
		for i = 1, #points - 1 do
			bar(room, points[i], points[i + 1], d, colour, M.Neon)
		end
		if round then
			return -- a circle: its joints are too shallow to show
		end
		for i = 2, #points - 1 do
			local ball = box(room, Vector3.one * d, cf * CFrame.new(points[i]), colour, M.Neon)
			ball.Shape = Enum.PartType.Ball
		end
	end
	local function disc(
		parent: Instance,
		x: number,
		y: number,
		z: number,
		d: number,
		h: number,
		colour: Color3,
		mat: Enum.Material
	): Part
		local p = box(parent, Vector3.new(h, d, d), at(x, y, z) * CFrame.Angles(0, 0, math.pi / 2), colour, mat)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local function text(
		p: BasePart,
		words: string,
		colour: Color3,
		font: Enum.Font,
		glow: boolean,
		back: boolean?
	): TextLabel
		local gui = Instance.new("SurfaceGui")
		gui.Face = if back then Enum.NormalId.Back else Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = if glow then 0 else 1
		gui.Brightness = if glow then 1.5 else 1
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(0.94, 0.86)
		label.Position = UDim2.fromScale(0.03, 0.07)
		label.Text = words
		label.TextScaled = true
		label.Font = font
		label.TextColor3 = colour
		label.Parent = gui
		gui.Parent = p
		return label
	end
	-- a screen facing `c`'s -Z; Client/TuneBay writes the car's numbers on it
	local function screen(c: CFrame, s: Vector2, kind: string, words: string, colour: Color3)
		local frame =
			box(room, Vector3.new(s.X + 0.4, s.Y + 0.4, 0.3), c * CFrame.new(0, 0, 0.2), rgb(26, 28, 32), M.Metal)
		frame.Name = "ScreenFrame"
		local p = box(room, Vector3.new(s.X, s.Y, 0.1), c, rgb(8, 10, 14), M.SmoothPlastic)
		p.Name = kind
		text(p, words, colour, F.Code, true)
	end
	-- the game's daylight already fills the room, so lamps only shape it; dark halls need more
	local lamp = ({ 0.45, 0.32, 0.32, 0.5, 0.32 })[tier]
	local function light(p: BasePart, range: number, brightness: number, colour: Color3)
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color, l.Shadows = math.min(range, 60), brightness * lamp, colour, false
		l.Parent = p
	end
	-- hanging tube light: housing, tube, two wires up to `top`
	local function tubeLight(
		x: number,
		y: number,
		z: number,
		length: number,
		alongZ: boolean,
		top: number,
		colour: Color3,
		lit: boolean
	)
		local axis = if alongZ then Vector3.zAxis else Vector3.xAxis
		local p = Vector3.new(x, y, z)
		local s = axis * length + (Vector3.one - axis)
		box(room, s * Vector3.new(1, 0.3, 1), at(x, y + 0.35, z), rgb(210, 212, 216), M.Metal)
		local tube = box(room, axis * (length - 0.6) + (Vector3.one - axis) * 0.4, at(x, y, z), colour, M.Neon)
		for _, e in { -0.38, 0.38 } do
			local a = p + axis * length * e
			bar(room, a + Vector3.new(0, 0.5, 0), Vector3.new(a.X, top, a.Z), 0.1, rgb(40, 42, 46), M.Metal)
		end
		if lit then
			light(tube, 46, 1.1, colour)
		end
	end

	-- Props -------------------------------------------------------------------------------------
	local function group(kind: string): Model
		local m = Instance.new("Model")
		m.Name = kind
		m:SetAttribute("Prop", true)
		m.Parent = props
		return m
	end
	type Maker = (Instance, (number, number, number) -> CFrame, Color3) -> ()
	local PLAIN: { [string]: Maker } = {
		ToolChest = function(m, p, colour)
			box(m, Vector3.new(4, 3.2, 2), p(0, 2.1, 0), colour, M.SmoothPlastic)
			box(m, Vector3.new(4.2, 0.2, 2.2), p(0, 3.8, 0), rgb(24, 24, 26), M.SmoothPlastic)
			box(m, Vector3.new(3.7, 0.5, 1.7), p(0, 0.25, 0), rgb(24, 24, 26), M.SmoothPlastic)
			for i = 0, 4 do
				box(m, Vector3.new(3.4, 0.12, 0.1), p(0, 1 + i * 0.6, -1.05), rgb(200, 202, 206), M.Metal)
			end
		end,
		LiftPost = function(m, p, colour)
			box(m, Vector3.new(2.2, 0.2, 2.8), p(-0.3, 0.1, 0), rgb(40, 42, 46), M.Metal)
			box(m, Vector3.new(1.1, 12.8, 1.7), p(-0.2, 6.6, 0), rgb(46, 48, 54), M.Metal)
			for _, s in { -1, 1 } do
				box(m, Vector3.new(0.3, 7.6, 0.12), p(-0.2, 8.8, s * 0.91), colour, M.Neon)
			end
		end,
		ShelfRack = function(m, p, _)
			for _, x in { -3.9, 3.9 } do
				box(m, Vector3.new(0.2, 8, 2.4), p(x, 4, 0), rgb(40, 42, 46), M.Metal)
			end
			local crates = { rgb(168, 128, 84), rgb(170, 34, 30), rgb(36, 84, 160), rgb(214, 170, 30) }
			for i = 0, 3 do
				box(m, Vector3.new(7.6, 0.2, 2.4), p(0, 0.6 + i * 2.1, 0), rgb(196, 78, 24), M.Metal)
				for k = 0, 3 do
					local c = crates[(i * 3 + k) % 4 + 1]
					local h = 0.9 + ((i + k) % 3) * 0.3
					box(m, Vector3.new(1.5, h, 1.7), p(-2.8 + k * 1.86, 0.7 + i * 2.1 + h / 2, 0), c, M.SmoothPlastic)
				end
			end
		end,
		TyreStack = function(m, p, _)
			for i = 0, 3 do
				local t = box(
					m,
					Vector3.new(0.94, 2.7, 2.7),
					p(0, 0.48 + i * 0.96, 0) * CFrame.Angles(0, 0, math.pi / 2),
					rgb(26, 26, 28),
					M.Rubber
				)
				t.Shape = Enum.PartType.Cylinder
			end
			local hole = box(
				m,
				Vector3.new(0.06, 1.7, 1.7),
				p(0, 3.87, 0) * CFrame.Angles(0, 0, math.pi / 2),
				rgb(10, 10, 11),
				M.Rubber
			)
			hole.Shape = Enum.PartType.Cylinder
		end,
		WheelWall = function(m, p, colour)
			-- tyre, rim lip, dark barrel, hub: depth, diameter, colour, distance from the wall
			for i, r in
				{
					{ 0.9, 2.7, rgb(26, 26, 28), 0.5 },
					{ 0.06, 1.95, colour, 0.96 },
					{ 0.06, 1.7, rgb(22, 22, 26), 0.98 },
					{ 0.16, 0.44, colour, 1.02 },
				} :: { { any } }
			do
				local w = box(
					m,
					Vector3.new(r[1], r[2], r[2]),
					p(0, 0, -r[4]) * CFrame.Angles(0, math.pi / 2, 0),
					r[3],
					if i == 1 then M.Rubber else M.Metal
				)
				w.Shape = Enum.PartType.Cylinder
			end
			for k = 0, 4 do
				local spoke = p(0, 0, -1.03) * CFrame.Angles(0, 0, math.rad(72 * k)) * CFrame.new(0, 0.5, 0)
				box(m, Vector3.new(0.24, 0.76, 0.08), spoke, colour, M.Metal)
			end
		end,
		OilDrum = function(m, p, colour)
			local d = box(m, Vector3.new(3, 2, 2), p(0, 1.5, 0) * CFrame.Angles(0, 0, math.pi / 2), colour, M.Metal)
			d.Shape = Enum.PartType.Cylinder
		end,
		Stairs = function(m, p, _)
			for i = 1, 13 do
				box(
					m,
					Vector3.new(4, 0.14, 0.95),
					p(0, 10 * i / 13 - 0.07, 0.45 + (i - 1) * 0.9),
					rgb(120, 124, 130),
					M.Metal
				)
			end
			for _, s in { -1, 1 } do
				local a, b = p(s * 2.1, 3.1, 0.2).Position, p(s * 2.1, 13, 11.7).Position
				local rail = box(
					m,
					Vector3.new(0.15, 0.15, (b - a).Magnitude),
					CFrame.lookAt((a + b) / 2, b),
					rgb(200, 204, 210),
					M.Metal
				)
				rail.Name = "Rail"
			end
		end,
	}
	local INSTEAD: { [string]: string } = { TuneBench = "Workbench", Bonsai = "Planter", Stool = "BarStool" }
	-- `kind` standing at x, z (base at y), turned `yaw` degrees (0 = its front towards the door).
	local function put(kind: string, x: number, y: number, z: number, yaw: number, colour: Color3?): Model?
		local base = at(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
		local mine = tuneKit and tuneKit:FindFirstChild(kind)
		local source = mine or (interiorKit and interiorKit:FindFirstChild(INSTEAD[kind] or kind))
		if source and source:IsA("Model") then
			local m = source:Clone()
			m:SetAttribute("Prop", true)
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
					if mine and colour and p:GetAttribute("Tint") then
						p.Color = colour
					end
				end
			end
			m:PivotTo(base)
			m.Parent = props
			return m
		end
		local plain = PLAIN[kind]
		if not plain then
			return nil -- only exists as a mesh; the room reads fine without it
		end
		local m = group(kind)
		plain(m, function(px, py, pz)
			return base * CFrame.new(px, py, pz)
		end, colour or rgb(200, 202, 206))
		return m
	end
	local G = 0.2 -- floor top

	-- Shell -------------------------------------------------------------------------------------
	local STYLE: { { any } } = {
		{ rgb(92, 90, 86), M.Concrete, rgb(112, 84, 72), M.Brick },
		{ rgb(112, 114, 118), M.Concrete, rgb(168, 168, 164), M.Concrete },
		{ rgb(142, 142, 144), M.CeramicTiles, rgb(52, 55, 62), M.SmoothPlastic },
		{ rgb(36, 38, 46), M.Rubber, rgb(24, 25, 30), M.SmoothPlastic },
		{ rgb(20, 22, 34), M.Rubber, rgb(16, 17, 26), M.SmoothPlastic }, -- glossy floors mirror the blue sky
	}
	local style = STYLE[tier]
	local floor = solid(model, Vector3.new(W, 0.4, L), at(0, 0, 0), style[1], style[2])
	floor.Name = "Floor"
	model.PrimaryPart = floor
	for _, s in { -1, 1 } do
		-- walls and roof cast shadows, or the sun lights the room from outside
		solid(room, Vector3.new(1, H, L), at(s * (W / 2 + 0.5), H / 2, 0), style[3], style[4]).CastShadow = true
		solid(room, Vector3.new(W + 2, H, 1), at(0, H / 2, s * (L / 2 + 0.5)), style[3], style[4]).CastShadow = true
	end
	local IN, BACK, FRONT = W / 2, L / 2, -L / 2
	-- the roller door the car came in by, on the front wall
	local function rollerDoor(x: number, w: number, h: number, colour: Color3, trimColour: Color3)
		box(room, Vector3.new(w, h, 0.3), at(x, h / 2, FRONT + 0.15), colour, M.Metal)
		local n = math.floor(h / 1.4)
		for i = 1, n - 1 do
			box(
				room,
				Vector3.new(w, 0.12, 0.12),
				at(x, i * h / n, FRONT + 0.36),
				colour:Lerp(Color3.new(), 0.45),
				M.Metal
			)
		end
		for _, s in { -1, 1 } do
			box(
				room,
				Vector3.new(0.7, h + 0.7, 0.7),
				at(x + s * (w / 2 + 0.35), (h + 0.7) / 2, FRONT + 0.35),
				trimColour,
				M.Metal
			)
		end
		box(room, Vector3.new(w, 0.7, 0.7), at(x, h + 0.35, FRONT + 0.35), trimColour, M.Metal)
	end
	-- neon outline on the floor round the car
	local function floorMark(w: number, l: number, colour: Color3, mat: Enum.Material)
		for _, s in { -1, 1 } do
			box(room, Vector3.new(0.4, 0.06, l), at(s * w / 2, G + 0.03, 0), colour, mat)
			box(room, Vector3.new(w - 0.4, 0.06, 0.4), at(0, G + 0.03, s * (l / 2 - 0.2)), colour, mat)
		end
	end
	local spotY = G

	if tier == 1 then
		local wood, tin = rgb(104, 82, 62), rgb(112, 96, 86)
		-- tin sheets over the brick, timber posts between them
		for _, s in { -1, 1 } do
			for i = 0, 4 do
				box(room, Vector3.new(0.7, H, 0.9), at(s * (IN - 0.35), H / 2, -26 + i * 13), wood, M.Wood)
			end
			for i = 0, 3 do
				box(
					room,
					Vector3.new(0.2, 8, 12.1),
					at(s * (IN - 0.1), 12, -19.5 + i * 13),
					tin:Lerp(rgb(90, 96, 100), i / 5),
					M.CorrodedMetal
				)
			end
		end
		box(room, Vector3.new(W, 0.6, L), at(0, H + 0.3, 0), rgb(92, 66, 50), M.CorrodedMetal).CastShadow = true
		for i = 0, 3 do -- trusses
			local z = -21 + i * 14
			box(room, Vector3.new(W, 0.8, 0.8), at(0, H - 0.4, z), wood, M.Wood)
			box(room, Vector3.new(W - 14, 0.6, 0.6), at(0, H - 2.6, z), wood, M.Wood)
			for _, x in { -14, 0, 14 } do
				box(room, Vector3.new(0.5, 1.5, 0.5), at(x, H - 1.55, z), wood, M.Wood)
			end
		end
		rollerDoor(0, 18, 12, rgb(140, 98, 74), wood)
		for i, o in { { -9, 9, 5 }, { 8, -10, 3.4 }, { 12, 6, 2.6 }, { -13, -8, 3.8 }, { 2, 14, 2.4 } } do -- oil stains
			disc(room, o[1], G + 0.01 + i * 0.002, o[2], o[3], 0.03, rgb(58, 52, 46), M.SmoothPlastic)
		end
		floorMark(13, 24, rgb(176, 140, 50), M.SmoothPlastic)
		-- hand-painted board on the back wall
		local board = box(room, Vector3.new(24, 5, 0.4), at(0, 9.4, BACK - 0.2), rgb(74, 50, 34), M.WoodPlanks)
		text(board, name, rgb(250, 214, 130), F.PermanentMarker, false)
		for _, s in { -1, 1 } do
			box(room, Vector3.new(24.8, 0.4, 0.6), at(0, 9.4 + s * 2.7, BACK - 0.3), wood, M.Wood)
		end
		local slogan = box(room, Vector3.new(13, 1.6, 0.2), at(0, 5.1, BACK - 0.1), rgb(196, 190, 172), M.WoodPlanks)
		text(slogan, "CASH ONLY · NO REFUNDS", rgb(150, 30, 26), F.PermanentMarker, false)
		-- string bulbs in a sag from wall to wall, two warm shaded lamps
		for _, z in { -14, 14 } do
			local last: Vector3? = nil
			for i = 0, 10 do
				local u = i / 10
				local p = Vector3.new(-IN + 1 + (W - 2) * u, 12.4 - 6 * u * (1 - u), z)
				if last then
					bar(room, last, p, 0.08, rgb(20, 20, 20), M.SmoothPlastic)
				end
				if i > 0 and i < 10 then
					local bulb = box(room, Vector3.one * 0.5, at(p.X, p.Y - 0.3, z), rgb(255, 206, 120), M.Neon)
					bulb.Shape = Enum.PartType.Ball
				end
				last = p
			end
		end
		for _, x in { -13, 13 } do
			bar(room, Vector3.new(x, 11.6, 0), Vector3.new(x, H, 0), 0.12, rgb(24, 24, 24), M.Metal)
			disc(room, x, 11.4, 0, 3, 0.4, rgb(44, 74, 58), M.Metal)
			local bulb = disc(room, x, 11.12, 0, 1.6, 0.16, rgb(255, 220, 160), M.Neon)
			light(bulb, 44, 1.3, rgb(255, 230, 200))
		end
		for _, z in { -21, 21 } do
			local glow = box(room, Vector3.new(1, 0.5, 0.4), at(0, 12.6, z), rgb(255, 214, 160), M.Neon)
			glow.Transparency = 1
			light(glow, 32, 0.7, rgb(255, 220, 180))
		end
		put("TuneBench", 10, G, BACK - 1.7, 0)
		put("ToolChest", 19, G, BACK - 1.4, 0, rgb(170, 34, 28))
		put("TyreStack", -20, G, BACK - 1.7, 0)
		put("TyreStack", -23.2, G, BACK - 1.7, 0)
		put("OilDrum", -14.5, G, BACK - 1.6, 0, rgb(40, 84, 140))
		put("OilDrum", -11.8, G, BACK - 1.6, 0, rgb(168, 60, 34))
		put("ShelfRack", -IN + 2, G, 6, -90)
		put("Compressor", -IN + 1.8, G, -7, -90)
		put("BoxCart", -IN + 3.4, G, -17, 0)
		put("EngineStand", IN - 3.4, G, 7, 90)
		put("OilDrum", IN - 1.9, G, -5, 0, rgb(168, 60, 34))
		put("TyreStack", IN - 2.4, G, -12, 0)
		put("Extinguisher", 12, G, FRONT + 1.2, 180)
		put("FloorJack", 16.5, G, FRONT + 4.4, 0, rgb(196, 40, 32))
		put("Stool", -8, G, BACK - 3, 0)
		for i = 0, 2 do
			put("WheelWall", IN - 0.8, 8.6, 13.4 + i * 3.4, 90, rgb(170, 172, 176))
		end
	elseif tier == 2 then
		local red, blue, white = rgb(196, 36, 36), rgb(34, 66, 128), rgb(232, 234, 236)
		for _, s in { -1, 1 } do -- painted dado and stripe
			box(room, Vector3.new(0.15, 5, L), at(s * (IN - 0.08), 2.5, 0), blue, M.SmoothPlastic)
			box(room, Vector3.new(0.2, 0.7, L), at(s * (IN - 0.1), 5.35, 0), red, M.SmoothPlastic)
			box(room, Vector3.new(W - 0.4, 0.7, 0.2), at(0, 5.35, BACK - 0.1), red, M.SmoothPlastic)
			box(room, Vector3.new(W - 0.4, 5, 0.15), at(0, 2.5, BACK - 0.08), blue, M.SmoothPlastic)
			local side = s * (IN / 2 + 5)
			box(room, Vector3.new(IN - 10.8, 5, 0.15), at(side, 2.5, FRONT + 0.08), blue, M.SmoothPlastic)
			box(room, Vector3.new(IN - 10.8, 0.7, 0.2), at(side, 5.35, FRONT + 0.1), red, M.SmoothPlastic)
		end
		box(room, Vector3.new(W, 0.6, L), at(0, H + 0.3, 0), rgb(120, 122, 128), M.Metal).CastShadow = true
		for i = 0, 4 do -- steel joists
			box(room, Vector3.new(W, 1, 0.5), at(0, H - 0.5, -28 + i * 14), rgb(110, 114, 120), M.Metal)
		end
		rollerDoor(0, 18, 13, rgb(196, 198, 202), rgb(110, 114, 120))
		-- checker mat under the car
		for ix = 0, 4 do
			for iz = 0, 8 do
				if (ix + iz) % 2 == 0 then
					box(room, Vector3.new(3, 0.05, 3), at(-6 + ix * 3, G + 0.06, -12 + iz * 3), white, M.SmoothPlastic)
				end
			end
		end
		box(room, Vector3.new(15.6, 0.05, 27.6), at(0, G + 0.01, 0), rgb(28, 30, 34), M.SmoothPlastic)
		put("LiftPost", -9.2, G, 0, 0, rgb(80, 220, 255))
		put("LiftPost", 9.2, G, 0, 180, rgb(80, 220, 255))
		bar(room, Vector3.new(-9.4, 13.6, 0), Vector3.new(9.4, 13.6, 0), 0.7, rgb(46, 48, 54), M.Metal)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local arm =
					box(room, Vector3.new(5, 0.35, 0.8), at(sx * 5.9, G + 0.32, sz * 3), rgb(214, 170, 30), M.Metal)
				arm.Name = "LiftArm"
			end
		end
		local board = box(room, Vector3.new(30, 4.6, 0.5), at(0, 11.4, BACK - 0.25), rgb(30, 34, 44), M.SmoothPlastic)
		text(board, name, rgb(255, 240, 214), F.Bangers, true)
		neon({
			Vector3.new(-15.5, 8.7, BACK - 0.4),
			Vector3.new(-15.5, 14.1, BACK - 0.4),
			Vector3.new(15.5, 14.1, BACK - 0.4),
			Vector3.new(15.5, 8.7, BACK - 0.4),
			Vector3.new(-15.5, 8.7, BACK - 0.4),
		}, 0.28, rgb(255, 60, 60))
		local est = box(room, Vector3.new(10, 1.4, 0.2), at(0, 7.2, BACK - 0.1), white, M.SmoothPlastic)
		text(est, "FAMILY RUN SINCE 1987", blue, F.GothamBlack, false)
		for _, x in { -18, 0, 18 } do
			for _, z in { -21, 7 } do
				tubeLight(x, 15.6, z, 10, true, H - 0.1, rgb(240, 248, 255), x ~= 0 or z > 0)
			end
		end
		for i = 0, 2 do
			put("ToolChest", -14 + i * 4.6, G, BACK - 1.5, 0, if i == 1 then rgb(40, 42, 48) else red)
		end
		put("TuneBench", 9, G, BACK - 1.8, 0)
		put("ShelfRack", 20, G, BACK - 1.6, 0)
		put("ShelfRack", 28, G, BACK - 1.6, 0)
		put("TyreStack", -20, G, BACK - 2, 0)
		put("TyreStack", -23.4, G, BACK - 2, 0)
		put("TyreStack", -26.8, G, BACK - 2, 0)
		put("VendingMachine", -IN + 1.9, G, 16, -90)
		put("WaterCooler", -IN + 1.2, G, 11, -90)
		put("Armchair", -IN + 2.2, G, 5, -90)
		put("Armchair", -IN + 2.2, G, 0.4, -90)
		put("Plant", -IN + 2, G, -4.4, 0)
		put("BoxCart", -IN + 3.2, G, -14, 0)
		put("EngineStand", IN - 3.4, G, 12, 90)
		put("Compressor", IN - 1.8, G, 2, 90)
		put("OilDrum", IN - 1.8, G, -5, 0, blue)
		put("OilDrum", IN - 1.8, G, -8, 0, red)
		put("FloorJack", IN - 4.2, G, -17, 90, red)
		put("Extinguisher", 12, G, FRONT + 1, 180)
		put("SportBike", -22, G, FRONT + 2.6, 90, blue)
		for i = 0, 3 do
			put("WheelWall", IN - 0.3, 10, -9 + i * 5, 90, rgb(200, 202, 206))
		end
	elseif tier == 3 then
		local orange, amber = rgb(255, 84, 12), rgb(255, 164, 84)
		local wood, slat = rgb(196, 156, 108), rgb(120, 62, 40)
		-- pitched dark panel ceiling with ribs
		local rise, halfW = 5, IN
		local slope = math.atan2(rise, halfW)
		for _, s in { -1, 1 } do
			local c = at(s * halfW / 2, H + rise / 2, 0) * CFrame.Angles(0, 0, -s * slope)
			box(room, Vector3.new(halfW / math.cos(slope) + 0.4, 0.6, L), c, rgb(38, 40, 46), M.SmoothPlastic).CastShadow =
				true
			for i = 0, 7 do
				box(
					room,
					Vector3.new(halfW / math.cos(slope), 0.5, 0.4),
					c * CFrame.new(0, -0.5, -38.5 + i * 11),
					rgb(58, 61, 68),
					M.Metal
				)
			end
			box(room, Vector3.new(W, rise, 1), at(0, H + rise / 2, s * (L / 2 + 0.5)), rgb(52, 55, 62), M.SmoothPlastic).CastShadow =
				true
		end
		box(room, Vector3.new(1, 0.8, L), at(0, H + rise - 0.9, 0), rgb(58, 61, 68), M.Metal)
		for _, z in { -28, -9.5, 9.5, 28 } do
			for _, x in { -21, 21 } do
				tubeLight(x, H - 3.6, z, 14, false, H + rise / 2 - 0.4, rgb(255, 250, 240), math.abs(z) < 12 or x > 0)
			end
		end
		-- side walls: wood panels, red-brown slats and yellow light strips
		for _, s in { -1, 1 } do
			for i = 0, 3 do
				local z = -31.5 + i * 21
				box(room, Vector3.new(0.4, 17, 13), at(s * (IN - 0.2), 9.2, z), wood, M.Wood)
				for k = -2, 2 do
					box(room, Vector3.new(0.5, 17, 0.7), at(s * (IN - 0.65), 9.2, z + k * 1.6), slat, M.Wood)
				end
				for _, e in { -1, 1 } do
					box(room, Vector3.new(0.3, 17, 0.25), at(s * (IN - 0.15), 9.2, z + e * 6.9), amber, M.Neon)
				end
			end
			box(room, Vector3.new(0.5, 0.7, L), at(s * (IN - 0.25), 0.55, 0), rgb(30, 32, 36), M.SmoothPlastic)
		end
		for _, x in { -20, 20 } do
			rollerDoor(x, 20, 14, rgb(84, 88, 96), orange)
		end
		-- bay outline, dyno bed and rollers
		floorMark(16, 30, orange, M.Neon)
		box(room, Vector3.new(11, 0.08, 16), at(0, G + 0.02, 0), rgb(34, 35, 40), M.DiamondPlate)
		for _, dz in { -5, 5 } do
			for _, dx in { -0.9, 0.9 } do
				local roller = bar(
					room,
					Vector3.new(-4.5, -0.42, dz + dx),
					Vector3.new(4.5, -0.42, dz + dx),
					1.45,
					rgb(150, 154, 160),
					M.DiamondPlate
				)
				roller.Name = "Roller"
			end
		end
		-- back wall: brick panel, neon rev counter round the dyno screen, the name over it
		box(room, Vector3.new(44, 20, 0.4), at(0, 10.3, BACK - 0.2), rgb(74, 48, 42), M.Brick)
		local cz = BACK - 0.7
		local function onDial(a: number, r: number): Vector3
			return Vector3.new(-math.cos(a) * r, 9.5 + math.sin(a) * r, cz)
		end
		local arc: { Vector3 } = {}
		local hot: { Vector3 } = {}
		for i = 0, 18 do
			local a = math.rad(-25 + 230 * i / 18)
			-- dial runs right to left seen from the wall, left to right from the car
			local p = onDial(math.pi - a, 7.4)
			if i <= 13 then
				table.insert(arc, p)
			end
			if i >= 13 then
				table.insert(hot, p)
			end
			if i % 2 == 0 then
				bar(
					room,
					onDial(math.pi - a, 6.7),
					onDial(math.pi - a, 5.9),
					0.2,
					if i > 13 then rgb(255, 40, 40) else rgb(255, 255, 255),
					M.Neon
				)
			end
		end
		neon(arc, 0.36, orange)
		neon(hot, 0.36, rgb(255, 40, 40))
		screen(at(0, 8.6, BACK - 0.75), Vector2.new(9, 5), "DynoScreen", "DYNO\n--- HP", rgb(255, 150, 40))
		local board = box(room, Vector3.new(40, 3.2, 0.5), at(0, 18.6, BACK - 0.65), rgb(20, 22, 26), M.SmoothPlastic)
		text(board, name, rgb(255, 70, 40), F.GothamBlack, true)
		neon({ Vector3.new(-20, 16.7, cz), Vector3.new(20, 16.7, cz) }, 0.24, orange)
		-- zig-zag neon over the doors
		local zig: { Vector3 } = {}
		for i = 0, 8 do
			table.insert(zig, Vector3.new(-32 + i * 8, if i % 2 == 0 then 16.6 else 19.6, FRONT + 0.5))
		end
		neon(zig, 0.34, rgb(60, 220, 255))
		put("TuneBench", -27, G, BACK - 1.6, 0)
		put("TuneBench", 27, G, BACK - 1.6, 0)
		put("Stool", -27, G, BACK - 4.4, 0)
		put("Stool", 27, G, BACK - 4.4, 0)
		for i, x in { -18.8, -14.2, 14.2, 18.8 } do
			put("ToolChest", x, G, BACK - 1.7, 0, if i % 2 == 0 then rgb(34, 36, 42) else rgb(190, 30, 28))
		end
		put("ShelfRack", IN - 2.3, G, 26, 90)
		put("ShelfRack", IN - 2.3, G, 17.6, 90)
		put("EngineStand", IN - 3.8, G, 7, 90)
		put("TyreStack", IN - 2.6, G, -1, 0)
		put("TyreStack", IN - 2.6, G, -4.4, 0)
		put("SportBike", IN - 4.8, G, -13, 90, rgb(255, 118, 24))
		put("SportBike", IN - 4.8, G, -18, 90, rgb(36, 38, 44))
		put("BoxCart", IN - 3.4, G, -28, 0)
		put("Sofa", -IN + 2.6, G, 20, -90)
		put("CoffeeTable", -IN + 6.4, G, 20, -90)
		put("Plant", -IN + 2.6, G, 26.6, 0)
		put("Plant", -IN + 2.6, G, 13.4, 0)
		put("VendingMachine", -IN + 2.6, G, 4, -90)
		put("ArcadeCabinet", -IN + 2.9, G, 0, -90)
		put("Compressor", -IN + 2.2, G, -11, -90)
		put("FloorJack", -IN + 4.6, G, -19, -90, rgb(190, 30, 28))
		put("OilDrum", -IN + 2.2, G, -27, 0, orange)
		put("OilDrum", -IN + 2.2, G, -30, 0, rgb(36, 38, 44))
		put("Extinguisher", 0, G, FRONT + 1, 180)
		for i = 0, 3 do
			put("WheelWall", -4.8 + i * 3.2, 5.6, FRONT, 180, if i % 2 == 0 then amber else rgb(200, 202, 206))
		end
	elseif tier == 4 then
		local violet, ice, magenta = rgb(150, 70, 255), rgb(190, 236, 255), rgb(255, 60, 170)
		local matte, gloss, wood = rgb(18, 19, 23), rgb(34, 35, 42), rgb(140, 92, 60)
		box(room, Vector3.new(W, 0.6, L), at(0, H + 0.3, 0), rgb(14, 15, 18), M.SmoothPlastic).CastShadow = true
		for i = 0, 7 do -- ceiling fins
			box(room, Vector3.new(W, 1.4, 0.5), at(0, H - 0.7, -47 + i * 13), gloss, M.Metal)
		end
		-- hexagon ceiling lights over the car
		for _, h in { { 0, 0 }, { 0, -20 }, { -17.4, -10 }, { 17.4, -10 }, { -17.4, 10 }, { 17.4, 10 } } do
			local pts: { Vector3 } = {}
			for k = 0, 6 do
				local a = math.rad(60 * k)
				table.insert(pts, Vector3.new(h[1] + math.cos(a) * 8.6, H - 2.2, h[2] + math.sin(a) * 8.6))
			end
			neon(pts, 0.42, rgb(236, 246, 255))
			local glow = box(room, Vector3.one * 0.4, at(h[1], H - 3, h[2]), Color3.new(1, 1, 1), M.Neon)
			glow.Transparency = 1
			light(glow, 48, 0.95, rgb(226, 238, 255))
		end
		-- walls: gloss pillars, wood panels between them, light slots at the floor
		for _, s in { -1, 1 } do
			for i = 0, 6 do
				box(room, Vector3.new(1.6, H, 2.4), at(s * (IN - 0.8), H / 2, -48 + i * 13), gloss, M.SmoothPlastic)
			end
			for i = 0, 5 do
				local z = -41.5 + i * 13
				box(
					room,
					Vector3.new(0.4, H - 6, 9.4),
					at(s * (IN - 0.2), H / 2 + 1, z),
					if i % 2 == 0 then wood else matte,
					if i % 2 == 0 then M.Wood else M.Slate
				)
				box(room, Vector3.new(0.3, 0.3, 9.4), at(s * (IN - 0.15), 2.6, z), violet, M.Neon)
			end
		end
		rollerDoor(0, 26, 16, rgb(30, 31, 36), violet)
		-- neon sculptures on the front wall, either side of the door
		for _, s in { -1, 1 } do
			local wing: { Vector3 } = {}
			for _, p in { { 17, 5 }, { 30, 19 }, { 47, 23 }, { 38, 15 }, { 45, 12 }, { 33, 8 }, { 17, 5 } } do
				table.insert(wing, Vector3.new(s * p[1], p[2], FRONT + 0.6))
			end
			neon(wing, 0.5, if s < 0 then magenta else rgb(60, 220, 255))
			local inner: { Vector3 } = {}
			for _, p in { { 21, 7 }, { 32, 17 }, { 41, 20 } } do
				table.insert(inner, Vector3.new(s * p[1], p[2], FRONT + 0.6))
			end
			neon(inner, 0.36, rgb(255, 170, 60))
		end
		local sign = box(room, Vector3.new(24, 4, 0.4), at(0, 20.4, FRONT + 0.2), matte, M.SmoothPlastic)
		text(sign, name, rgb(246, 240, 255), F.Michroma, true, true)
		-- alignment pad
		box(room, Vector3.new(15, 0.1, 28), at(0, G + 0.03, 0), rgb(10, 10, 12), M.SmoothPlastic)
		for _, s in { -1, 1 } do
			box(room, Vector3.new(0.3, 0.12, 28), at(s * 7.65, G + 0.06, 0), violet, M.Neon)
			box(room, Vector3.new(15.6, 0.12, 0.3), at(0, G + 0.06, s * 14.15), violet, M.Neon)
			for _, z in { -5, 5 } do
				box(room, Vector3.new(2.8, 0.06, 3.4), at(s * 3.4, G + 0.11, z), rgb(120, 124, 132), M.DiamondPlate)
			end
		end
		-- back: glass office under a mezzanine lounge with a neon-edged deck
		local mz = 38 -- front edge of the deck
		solid(room, Vector3.new(W, 0.8, BACK - mz), at(0, 10.6, (BACK + mz) / 2), matte, M.SmoothPlastic)
		box(room, Vector3.new(W, 0.35, 0.2), at(0, 10.6, mz - 0.1), violet, M.Neon)
		for i = 0, 5 do
			local x = -40 + i * 16
			box(room, Vector3.new(0.8, 10, 0.8), at(x, 5.2, mz + 1), gloss, M.Metal)
			if i < 5 then
				local g = box(room, Vector3.new(15.2, 10, 0.2), at(x + 8, 5.2, mz + 1), rgb(120, 160, 190), M.Glass)
				g.Transparency = 0.82
			end
		end
		-- railing: a gap at the left for the stairs
		local railFrom = -41
		bar(room, Vector3.new(railFrom, 14.2, mz + 0.6), Vector3.new(IN - 1.6, 14.2, mz + 0.6), 0.24, ice, M.Metal)
		for i = 0, 11 do
			local x = railFrom + 0.2 + i * 8.3
			if x < IN - 2 then
				bar(room, Vector3.new(x, 11, mz + 0.6), Vector3.new(x, 14.1, mz + 0.6), 0.16, ice, M.Metal)
			end
		end
		put("Stairs", -44.6, G, mz - 12.2, 0)
		local office = box(room, Vector3.new(80, 0.3, 0.6), at(0, 9.9, 46), rgb(255, 236, 214), M.Neon)
		light(office, 30, 0.9, rgb(255, 226, 196))
		for i = -1, 1 do
			screen(at(i * 13, 6, BACK - 0.6), Vector2.new(11, 5.4), "TelemetryScreen", "TELEMETRY", rgb(190, 150, 255))
			put("TuneBench", i * 13, G, BACK - 3.4, 0)
			put("Stool", i * 13, G, BACK - 6.4, 0)
		end
		put("ServerRack", 24, G, BACK - 2.2, 0)
		put("ServerRack", 27, G, BACK - 2.2, 0)
		put("ServerRack", 30, G, BACK - 2.2, 0)
		put("Bonsai", 40, G, BACK - 4, 0)
		put("ShelfRack", -26, G, BACK - 1.8, 0)
		-- lounge up on the deck
		local U = 11
		put("Sofa", -8, U, BACK - 2.4, 0)
		put("Sofa", 8, U, BACK - 2.4, 0)
		put("CoffeeTable", 0, U, BACK - 4, 0)
		put("Plant", -15, U, BACK - 2.4, 0)
		put("Plant", 15, U, BACK - 2.4, 0)
		put("PoolTable", 27, U, BACK - 6.5, 0)
		put("ArcadeCabinet", 38, U, BACK - 2.6, 0)
		put("ArcadeCabinet", 41.4, U, BACK - 2.6, 0)
		put("BarCounter", -26, U, BACK - 3.8, 0)
		neon({
			Vector3.new(-13, 19, BACK - 0.5),
			Vector3.new(-6, 24, BACK - 0.5),
			Vector3.new(1, 19, BACK - 0.5),
			Vector3.new(8, 24, BACK - 0.5),
			Vector3.new(15, 19, BACK - 0.5),
		}, 0.45, rgb(255, 214, 60))
		-- side walls: bikes and planters left, engines and tools right
		put("SportBike", -IN + 5.4, G, -34, -90, magenta)
		put("SportBike", -IN + 5.4, G, -28.6, -90, rgb(236, 238, 244))
		put("SportBike", -IN + 5.4, G, -23.2, -90, violet)
		put("Bonsai", -IN + 3.2, G, -14, -90)
		put("IndoorTree", -IN + 6, G, -3, 0)
		put("Bonsai", -IN + 3.2, G, 8, -90)
		put("EngineStand", IN - 4.6, G, -30, 90)
		put("EngineStand", IN - 4.6, G, -24, 90)
		for i = 0, 2 do
			put("ToolChest", IN - 2.9, G, -14 + i * 4.6, 90, if i == 1 then violet else rgb(30, 31, 36))
		end
		put("TyreStack", IN - 3.2, G, 4, 0)
		put("TyreStack", IN - 3.2, G, 7.4, 0)
		put("Bonsai", IN - 3.2, G, 16, 90)
		for i = 0, 5 do
			put(
				"WheelWall",
				IN - 0.4,
				9 + (i % 2) * 4,
				6.8 + (i // 2) * 3.7,
				90,
				if i % 2 == 0 then ice else rgb(200, 160, 90)
			)
		end
	else
		local cyan, gold, hotWhite = rgb(70, 220, 255), rgb(255, 160, 60), rgb(255, 236, 206)
		local dark, frame = rgb(20, 21, 32), rgb(40, 43, 58)
		box(room, Vector3.new(W, 0.6, L), at(0, H + 0.3, 0), rgb(6, 7, 14), M.SmoothPlastic).CastShadow = true
		-- sky: small stars on the ceiling and high on the walls (same every visit)
		local rng = Random.new(5)
		for i = 1, 90 do
			local s = rng:NextNumber(0.14, 0.42)
			local tint = if i % 5 == 0
				then rgb(150, 200, 255)
				elseif i % 7 == 0 then rgb(255, 210, 160)
				else rgb(255, 255, 255)
			local p: CFrame
			if i <= 54 then
				p = at(rng:NextNumber(-62, 62), H - 0.1, rng:NextNumber(-62, 62))
			else
				local side = if i % 2 == 0 then 1 else -1
				p = at(side * (IN - 0.1), rng:NextNumber(26, 42), rng:NextNumber(-60, 40))
			end
			box(room, Vector3.one * s, p, tint, M.Neon).Shape = Enum.PartType.Ball
		end
		-- leaning monoliths with light seams down the sides
		for _, s in { -1, 1 } do
			for i = 0, 6 do
				local z = -54 + i * 18
				local lean = CFrame.Angles(0, 0, math.rad(s * 7))
				box(room, Vector3.new(3, 25, 11), at(s * (IN - 5), 12.4, z) * lean, dark, M.SmoothPlastic)
				box(
					room,
					Vector3.new(0.2, 24, 0.4),
					at(s * (IN - 6.63), 12.6, z) * lean,
					if i % 2 == 0 then cyan else gold,
					M.Neon
				)
			end
			box(room, Vector3.new(0.5, 0.4, L - 10), at(s * 57.6, G + 0.2, 0), cyan, M.Neon)
		end
		-- gate at the front: three nested neon hexagons round the energy door
		local field = box(room, Vector3.new(26, 18, 0.3), at(0, 9.2, FRONT + 0.4), rgb(80, 160, 255), M.ForceField)
		field.Transparency = 0.3
		for k = 0, 2 do
			local pts: { Vector3 } = {}
			local r = 16 + k * 4.4
			for a = 0, 6 do
				local t = math.rad(60 * a)
				table.insert(
					pts,
					Vector3.new(math.cos(t) * r, math.max(14 + math.sin(t) * r * 0.9, 0.5), FRONT + 0.7 + k * 0.6)
				)
			end
			neon(pts, 0.6 - k * 0.12, if k == 1 then gold else cyan)
		end
		-- the black hole over the back wall
		local hole = Vector3.new(0, 23, 45)
		box(room, Vector3.new(W, H, 0.2), at(0, H / 2, BACK - 0.1), rgb(4, 4, 9), M.SmoothPlastic)
		local core = box(room, Vector3.one * 23, cf * CFrame.new(hole), rgb(0, 0, 0), M.SmoothPlastic)
		core.Shape = Enum.PartType.Ball
		local function ring(
			r: number,
			n: number,
			w: number,
			thick: number,
			tilt: CFrame,
			speed: number,
			c1: Color3,
			c2: Color3,
			gap: number
		)
			local m = Instance.new("Model")
			m.Name = "Accretion"
			local pivot = cf * CFrame.new(hole) * tilt
			for i = 0, n - 1 do
				local a = 2 * math.pi * i / n
				local length = 2 * r * math.tan(math.pi / n) * gap
				local seg = box(
					m,
					Vector3.new(length, w, thick),
					pivot * CFrame.Angles(0, 0, a) * CFrame.new(0, r, 0),
					c1:Lerp(c2, 0.5 + 0.5 * math.sin(a * 2)),
					M.Neon
				)
				seg.Name = "Seg"
			end
			m.WorldPivot = pivot
			m:SetAttribute("SpinSpeed", speed)
			m.Parent = room
		end
		ring(12.2, 30, 0.7, 0.4, CFrame.identity, 0.12, hotWhite, gold, 1.03) -- light bent over the top
		local flat = CFrame.Angles(math.rad(-78), 0, 0)
		ring(15.4, 30, 2.1, 0.2, flat, 0.5, hotWhite, gold, 1.03)
		ring(18.8, 32, 1.7, 0.2, flat, 0.36, gold, rgb(255, 90, 40), 0.9)
		ring(22, 34, 1, 0.18, flat, 0.24, rgb(255, 90, 40), rgb(150, 50, 160), 0.7)
		local glow = box(room, Vector3.one * 0.4, at(0, 14, 28), gold, M.Neon)
		glow.Transparency = 1
		light(glow, 60, 2, rgb(255, 180, 110))
		local sign = box(room, Vector3.new(44, 5, 0.4), at(0, 8.6, BACK - 0.5), rgb(4, 4, 9), M.SmoothPlastic)
		text(sign, name, hotWhite, F.Michroma, true)
		-- floating light rings over the car
		for k, r in { 13, 19, 25 } do
			local pts: { Vector3 } = {}
			for a = 0, 20 do
				local t = 2 * math.pi * a / 20
				table.insert(pts, Vector3.new(math.cos(t) * r, 36 - k * 1.6, math.sin(t) * r))
			end
			neon(pts, 0.5, if k == 2 then gold else rgb(214, 240, 255), true)
		end
		for _, p in { { 0, 0 }, { -26, -22 }, { 26, -22 }, { -26, 20 }, { 26, 20 } } do
			local lit = box(room, Vector3.one * 0.4, at(p[1], 27, p[2]), Color3.new(1, 1, 1), M.Neon)
			lit.Transparency = 1
			light(lit, 58, 1.25, rgb(214, 232, 255))
		end
		-- floor: rings of light set in the glass, the turntable in the middle
		for k, r in { 24, 34 } do
			for a = 0, 23 do
				local t = 2 * math.pi * a / 24
				local length = 2 * r * math.tan(math.pi / 24) * 0.7
				box(
					room,
					Vector3.new(length, 0.05, 0.3),
					at(0, G + 0.03, 0) * CFrame.Angles(0, t, 0) * CFrame.new(0, 0, r),
					if k == 1 then cyan else gold,
					M.Neon
				)
			end
		end
		disc(room, 0, G + 0.2, 0, 31, 0.4, cyan, M.Neon)
		local turn = disc(room, 0, G + 0.25, 0, 30, 0.5, rgb(26, 28, 38), M.Metal)
		turn.Name = "Turntable"
		turn.CanCollide, turn.CanQuery = true, true
		turn.Reflectance = 0.1
		spotY = G + 0.5
		local arch = Instance.new("Model")
		arch.Name = "LaserArch"
		arch.Parent = room
		for _, s in { -1, 1 } do
			box(arch, Vector3.new(1.4, 15, 1.4), at(s * 17, 7.9, 0), frame, M.Metal)
			box(arch, Vector3.new(0.3, 13.4, 0.3), at(s * 16.1, 7.8, 0), rgb(255, 60, 90), M.Neon)
		end
		box(arch, Vector3.new(35.4, 1.4, 1.4), at(0, 16.1, 0), frame, M.Metal)
		local beam = box(arch, Vector3.new(31.8, 13.4, 0.08), at(0, 7.8, 0), rgb(255, 60, 90), M.Neon)
		beam.Name = "LaserBeam"
		beam.Transparency = 0.93
		arch.PrimaryPart = beam
		-- holographic screens on slim stands, side stations
		for _, s in { -1, 1 } do
			for i = 0, 1 do
				local z = -14 + i * 28
				local c = at(s * 50, 8.4, z) * CFrame.Angles(0, s * math.pi / 2, 0) * CFrame.Angles(math.rad(-8), 0, 0)
				screen(c, Vector2.new(12, 6.4), "TelemetryScreen", "AERO SCAN", if i == 0 then cyan else gold)
				box(room, Vector3.new(0.5, 5, 0.5), at(s * 50.8, 2.7, z), frame, M.Metal)
				box(room, Vector3.new(4, 0.3, 6), at(s * 50.8, G + 0.15, z), frame, M.Metal)
			end
		end
		put("ServerRack", -50, G, 44, -90)
		put("ServerRack", -50, G, 47, -90)
		put("ServerRack", -50, G, 50, -90)
		put("ServerRack", 50, G, 44, 90)
		put("ServerRack", 50, G, 47, 90)
		put("ServerRack", 50, G, 50, 90)
		put("TuneBench", -36, G, 48, 0)
		put("TuneBench", 36, G, 48, 0)
		put("Stool", -36, G, 45, 0)
		put("Stool", 36, G, 45, 0)
		put("EngineStand", -50, G, 32, -90)
		put("EngineStand", 50, G, 32, 90)
		put("SportBike", -49, G, -40, -60, cyan)
		put("SportBike", 49, G, -40, 60, gold)
		put("Bonsai", -50, G, 0, -90)
		put("Bonsai", 50, G, 0, 90)
		put("ToolChest", -26, G, 48.4, 0, rgb(30, 32, 44))
		put("ToolChest", 26, G, 48.4, 0, rgb(30, 32, 44))
	end

	local c = CAMERA[tier]
	model:SetAttribute("CamCentre", (cf * CFrame.new(0, c[3] / 2 + 0.6, c[1])).Position)
	model:SetAttribute("CamHalf", Vector3.new(c[2], c[3] / 2, c[4]))
	local spot = at(0, spotY, 0) * CFrame.Angles(0, math.pi, 0)
	model:SetAttribute("Spot", spot)
	return model, spot
end

return TuneBays
