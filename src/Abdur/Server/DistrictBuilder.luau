--!strict
-- Builds the districts inside the beltway at runtime (Shared/Districts neighbourhoods): each
-- neighbourhood is a paved / grass base, a street through the middle with lamp posts, and rows
-- of buildings made from parts, each district with its own look:
--   Downtown    mid-rises and glass towers past the ends of the city grid, plazas, neon signs
--   Skyscraper  glass supertalls with setbacks, neon crowns and logo signs (rounded ends)
--   Industrial  corrugated warehouses, factories with stacks, container depots
--   Hood        brick walk-ups with fire escapes and murals, corner stores, basketball courts
--   Ghetto      projects slabs, boarded-up shops, graffiti, fenced empty lots
--   Suburb      houses with yards, fences and trees, duplexes, main-street shops, malls, gas
--   Rural       farmhouse + red barn + silo with crop fields
-- A model under ReplicatedStorage.Assets.Nafis.ZoneKit named like the site kind replaces the
-- part-built one. Neighbourhoods that would overlap anything already in the world (city,
-- Skyline towers, interchanges, Nafis's ZoneBuildings) are skipped. Windows glow and lamps
-- light up while Lighting's "IsNight" attribute is set. One neighbourhood per frame.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local DistrictKinds = require(script.Parent.DistrictKinds)
local BuildingDoors = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("BuildingDoors"))
local Hideouts = require(script.Parent.Hideouts)
local TuneGarages = require(script.Parent.TuneGarages)
local Interiors = require(script.Parent.Interiors)
local PropKit = require(script.Parent.PropKit)

local DistrictBuilder = {}

local SEED = 20261117
local M = Enum.Material

local random = Random.new(SEED)
local windowsLit: { { part: BasePart, day: Color3 } } = {}
local lampHeads: { BasePart } = {}
local partCount: { [string]: number } = {}
local currentZone = "?"
local doors = 0 -- street doors into Server/Interiors rooms

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local function pick<T>(list: { T }): T
	return list[random:NextInteger(1, #list)]
end

-- One anchored block. Only `solid` parts collide and cast shadows (walls the car can reach).
local function box(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	p.CanTouch = false
	p.CastShadow = solid == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	partCount[currentZone] = (partCount[currentZone] or 0) + 1
	return p
end

local function shaped(
	parent: Instance,
	shape: Enum.PartType,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material
): Part
	local p = box(parent, size, cf, color, mat)
	p.Shape = shape
	return p
end

local function wedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p.Parent = parent
	partCount[currentZone] = (partCount[currentZone] or 0) + 1
	return p
end

local function lit(p: BasePart, chance: number?)
	if random:NextNumber() < (chance or 0.65) then
		table.insert(windowsLit, { part = p, day = p.Color })
	end
end

-- Text on the front face of a block; neon signs ignore lighting so they glow at night.
local function sign(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	text: string,
	bg: Color3,
	fg: Color3,
	neon: boolean,
	font: Enum.Font?
): Part
	local p = box(parent, size, cf, bg, if neon then M.Neon else M.SmoothPlastic)
	if neon then
		-- Nafis/Client/NightLights casts a coloured pool from the nearest few at night.
		CollectionService:AddTag(p, "NeonSign")
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 16
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.LightInfluence = if neon then 0 else 1
	gui.Brightness = if neon then 1.4 else 1 -- neon was 2: blew out under the night bloom (2026-11-24)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = fg
	label.Font = font or Enum.Font.GothamBlack
	label.Parent = gui
	gui.Parent = p
	return p
end

-- Window strips: per floor on low buildings, a glass skin + floor bands on tall ones.
local function windows(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	floors: number,
	glass: Color3,
	trim: Color3,
	base: number
)
	if floors <= 6 then
		local fh = h / floors
		for f = 0, floors - 1 do
			local y = base + fh * f + fh * 0.55
			-- A single pane wraps the four sides of a floor. Piers remain in front.
			lit(box(parent, Vector3.new(w + 0.28, fh * 0.42, d + 0.28), cf * CFrame.new(0, y, 0), glass, M.Glass))
			random:NextNumber() -- keep the next lot independent of this detail
		end
	else
		lit(box(parent, Vector3.new(w - 5, h - 6, d + 0.3), cf * CFrame.new(0, base + h / 2, 0), glass, M.Glass), 0.8)
		lit(box(parent, Vector3.new(w + 0.3, h - 6, d - 5), cf * CFrame.new(0, base + h / 2, 0), glass, M.Glass), 0.8)
		local bands = math.min(8, math.floor(floors / 3))
		for b = 1, bands do
			local y = base + h * b / (bands + 1)
			box(parent, Vector3.new(w + 0.9, 1.6, d + 0.9), cf * CFrame.new(0, y, 0), trim, M.Concrete)
		end
	end
end

-- Core block + windows + parapet. Returns the core.
local function building(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	floors: number,
	wall: Color3,
	mat: Enum.Material,
	glass: Color3,
	trim: Color3
): Part
	local core = box(parent, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, mat, true)
	windows(parent, cf, w, d, h, floors, glass, trim, 0)
	box(parent, Vector3.new(w + 1.4, 2, d + 1.4), cf * CFrame.new(0, h + 1, 0), trim, M.Concrete)
	return core
end

local function gable(parent: Instance, cf: CFrame, w: number, d: number, h: number, rh: number, color: Color3)
	wedge(parent, Vector3.new(w + 2, rh, d / 2 + 1), cf * CFrame.new(0, h + rh / 2, -d / 4 - 0.5), color, M.Slate)
	wedge(
		parent,
		Vector3.new(w + 2, rh, d / 2 + 1),
		cf * CFrame.new(0, h + rh / 2, d / 4 + 0.5) * CFrame.Angles(0, math.pi, 0),
		color,
		M.Slate
	)
end

local function tree(parent: Instance, pos: Vector3, scale: number?)
	local s = scale or random:NextNumber(0.8, 1.3)
	if PropKit.Tree(parent, pos, s * 1.1) then -- Blender tree (Server/PropKit) once imported
		return
	end
	shaped(
		parent,
		Enum.PartType.Cylinder,
		Vector3.new(10 * s, 1.6 * s, 1.6 * s),
		CFrame.new(pos + Vector3.new(0, 5 * s, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		rgb(95, 70, 50),
		M.Wood
	)
	local green = pick({ rgb(70, 120, 60), rgb(85, 135, 65), rgb(60, 105, 55), rgb(105, 140, 70) })
	shaped(
		parent,
		Enum.PartType.Ball,
		Vector3.one * 12 * s,
		CFrame.new(pos + Vector3.new(0, 13 * s, 0)),
		green,
		M.Grass
	)
end

local function lamp(parent: Instance, cf: CFrame)
	local head: BasePart? = PropKit.Lamp(parent, cf) -- Blender lamp (Server/PropKit) once imported
	if head then
		PropKit.MaybeBin(parent, cf)
	else
		box(parent, Vector3.new(0.8, 18, 0.8), cf * CFrame.new(0, 9, 0), rgb(45, 48, 52), M.Metal)
		box(parent, Vector3.new(0.6, 0.6, 5), cf * CFrame.new(0, 17.7, -2.4), rgb(45, 48, 52), M.Metal)
		head =
			box(parent, Vector3.new(1.6, 0.8, 2.4), cf * CFrame.new(0, 17.2, -4.4), rgb(235, 225, 200), M.SmoothPlastic)
	end
	assert(head, "lamp head")
	-- No server SpotLight per lamp (every one lit map-wide at night): NightLights adds one to
	-- StreetLamp heads near the camera only.
	CollectionService:AddTag(head, "StreetLamp")
	table.insert(lampHeads, head)
end

-- A real opening keeps the court, yard and building entrance reachable.
local function chainLink(parent: Instance, cf: CFrame, length: number, height: number, closed: boolean?)
	local function panel(width: number, x: number)
		local origin = cf * CFrame.new(x, 0, 0)
		local mesh = box(
			parent,
			Vector3.new(width, height, 0.35),
			origin * CFrame.new(0, height / 2, 0),
			rgb(150, 155, 160),
			M.DiamondPlate,
			true
		)
		mesh.Transparency = 0.45
		mesh.CastShadow = false
		box(parent, Vector3.new(width, 0.4, 0.5), origin * CFrame.new(0, height, 0), rgb(120, 125, 130), M.Metal)
	end
	if closed then
		panel(length, 0)
		return
	end
	local gap = math.min(14, length * 0.55)
	for _, side in { -1, 1 } do
		panel((length - gap) / 2, side * (length + gap) / 4)
		box(
			parent,
			Vector3.new(0.46, height + 0.5, 0.5),
			cf * CFrame.new(side * (gap + 0.45) / 2, height / 2, 0),
			rgb(79, 87, 93),
			M.Metal
		)
	end
end

local function graffiti(parent: Instance, cf: CFrame, width: number)
	local colors = {
		rgb(255, 60, 140),
		rgb(60, 220, 255),
		rgb(255, 210, 40),
		rgb(120, 255, 90),
		rgb(190, 90, 255),
		rgb(255, 120, 40),
	}
	local w = math.min(width - 2, random:NextNumber(10, 18))
	sign(
		parent,
		Vector3.new(w, w * 0.4, 0.2),
		cf,
		pick({ "UH!", "ZOOM", "N7", "WILD", "RUSH", "KRWN", "SKRT", "ESCAPE", "TURBO", "BLOCK" }),
		pick(colors),
		pick(colors),
		false,
		Enum.Font.Bangers
	)
end

-------------------------------------------------------------------------------------------------
-- Kinds. `cf` = ground at the lot centre, LookVector toward the street; `lot` = lot size.
-- front(d, setback) = local z of a building of depth d whose front sits `setback` from the street.

type Ctx = { cf: CFrame, lot: number, depth: number, frontage: number, front: (number, number) -> number }

local BRICK = { rgb(140, 70, 55), rgb(120, 60, 48), rgb(160, 90, 65), rgb(110, 75, 60), rgb(150, 110, 85) }
local GLASS = { rgb(90, 130, 160), rgb(70, 110, 130), rgb(120, 150, 170), rgb(140, 120, 90), rgb(80, 95, 110) }
local PASTEL = {
	rgb(235, 225, 205),
	rgb(200, 220, 230),
	rgb(230, 215, 180),
	rgb(210, 230, 205),
	rgb(240, 240, 240),
	rgb(225, 200, 190),
}
local NEON =
	{ rgb(255, 60, 150), rgb(40, 230, 255), rgb(255, 200, 40), rgb(120, 255, 120), rgb(255, 90, 50), rgb(170, 90, 255) }

local Kinds: { [string]: (Instance, Ctx) -> () } = {}

function Kinds.Tower(m, c)
	local w, d = random:NextNumber(55, 90), random:NextNumber(55, 90)
	local h = random:NextNumber(260, 620)
	local cf = c.cf
	box(m, Vector3.new(w + 24, 22, d + 24), cf * CFrame.new(0, 11, 0), rgb(200, 195, 185), M.Concrete, true)
	lit(box(m, Vector3.new(w + 24.4, 12, d + 6), cf * CFrame.new(0, 8, 0), rgb(150, 180, 200), M.Glass), 1)
	local glass, trim = pick(GLASS), pick({ rgb(220, 220, 225), rgb(60, 62, 68), rgb(180, 170, 150) })
	local lower = if random:NextNumber() < 0.6 then h * random:NextNumber(0.55, 0.7) else h
	building(
		m,
		cf * CFrame.new(0, 22, 0),
		w,
		d,
		lower,
		math.floor(lower / 12),
		glass,
		M.Glass,
		glass:Lerp(Color3.new(0, 0, 0), 0.25),
		trim
	)
	local top = 22 + lower
	if lower < h then
		local w2, d2 = w * 0.7, d * 0.7
		building(
			m,
			cf * CFrame.new(0, top + 2, 0),
			w2,
			d2,
			h - lower,
			math.floor((h - lower) / 12),
			glass,
			M.Glass,
			glass:Lerp(Color3.new(0, 0, 0), 0.25),
			trim
		)
		top += 2 + h - lower
		w, d = w2, d2
	end
	local crown = pick(NEON)
	box(m, Vector3.new(w + 2.5, 2, d + 2.5), cf * CFrame.new(0, top + 3, 0), crown, M.Neon)
	box(m, Vector3.new(1.5, 50, 1.5), cf * CFrame.new(0, top + 29, 0), rgb(200, 200, 205), M.Metal)
	box(m, Vector3.new(2.5, 2.5, 2.5), cf * CFrame.new(0, top + 55, 0), rgb(255, 30, 30), M.Neon)
	if random:NextNumber() < 0.5 then
		sign(
			m,
			Vector3.new(w * 0.8, 12, 1),
			cf * CFrame.new(0, top - 12, -d / 2 - 1),
			pick({ "NOVA", "APEX", "KAITO", "HELIX", "ORBIT", "VANTA", "ZENITH", "LUMA", "ATLAS" }),
			rgb(10, 10, 14),
			crown,
			true
		)
	end
end

function Kinds.TowerSlim(m, c)
	local w = random:NextNumber(40, 55)
	local h = random:NextNumber(350, 700)
	local glass = pick(GLASS)
	box(m, Vector3.new(w + 16, 16, w + 16), c.cf * CFrame.new(0, 8, 0), rgb(190, 190, 195), M.Concrete, true)
	building(
		m,
		c.cf * CFrame.new(0, 16, 0),
		w,
		w,
		h,
		math.floor(h / 12),
		glass,
		M.Glass,
		glass:Lerp(Color3.new(1, 1, 1), 0.2),
		rgb(230, 230, 235)
	)
	wedge(m, Vector3.new(w, 60, w / 2), c.cf * CFrame.new(0, 16 + h + 30, -w / 4), glass, M.Glass)
	box(m, Vector3.new(w + 2, 1.5, w + 2), c.cf * CFrame.new(0, 16 + h + 1.5, 0), pick(NEON), M.Neon)
end

local function plaza(m: Instance, c: Ctx, size: number)
	local cf = c.cf
	box(m, Vector3.new(size, 1, size), cf * CFrame.new(0, 0.5, 0), rgb(205, 200, 190), M.Pavement, true)
	local basin = shaped(
		m,
		Enum.PartType.Cylinder,
		Vector3.new(2, 28, 28),
		cf * CFrame.new(0, 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		rgb(180, 180, 185),
		M.Marble
	)
	basin.CanCollide, basin.CanQuery = true, true
	shaped(
		m,
		Enum.PartType.Cylinder,
		Vector3.new(0.4, 24, 24),
		cf * CFrame.new(0, 3.1, 0) * CFrame.Angles(0, 0, math.pi / 2),
		rgb(80, 170, 220),
		M.Glass
	)
	box(m, Vector3.new(2, 10, 2), cf * CFrame.new(0, 7, 0), rgb(180, 180, 185), M.Marble, true)
	for _, k in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
		tree(m, (cf * CFrame.new(k[1] * size * 0.35, 1, k[2] * size * 0.35)).Position)
		box(
			m,
			Vector3.new(8, 1.2, 2.5),
			cf * CFrame.new(k[1] * size * 0.2, 2, k[2] * size * 0.35),
			rgb(110, 80, 60),
			M.Wood
		)
	end
	local color = pick(NEON)
	box(m, Vector3.new(1.5, 24, 1.5), cf * CFrame.new(-size * 0.4, 12, -size * 0.45), rgb(40, 40, 45), M.Metal)
	sign(
		m,
		Vector3.new(14, 7, 1),
		cf * CFrame.new(-size * 0.4, 26, -size * 0.45),
		pick({ "PLAZA", "UPTOWN", "METRO", "CENTRAL", "SQUARE" }),
		rgb(12, 12, 16),
		color,
		true
	)
end

function Kinds.TowerPlaza(m, c)
	plaza(m, c, c.lot - 20)
end
Kinds.DowntownPlaza = Kinds.TowerPlaza

function Kinds.DowntownMidrise(m, c)
	local w, d = random:NextNumber(50, 75), random:NextNumber(45, 70)
	local floors = random:NextInteger(8, 16)
	local h = floors * 12
	local cf = c.cf * CFrame.new(0, 0, c.front(d, 4))
	local wall =
		pick({ rgb(200, 190, 175), rgb(170, 160, 150), rgb(120, 115, 110), rgb(215, 210, 200), table.unpack(BRICK) })
	building(m, cf, w, d, h, floors, wall, pick({ M.Concrete, M.Brick, M.Limestone }), pick(GLASS), rgb(230, 228, 220))
	-- Lit storefront and a neon sign on the street side.
	local col = pick(NEON)
	lit(box(m, Vector3.new(w - 6, 9, 0.4), cf * CFrame.new(0, 5, -d / 2 - 0.3), rgb(255, 230, 180), M.Glass), 1)
	sign(
		m,
		Vector3.new(math.min(w * 0.6, 30), 5, 1),
		cf * CFrame.new(0, 12.5, -d / 2 - 0.8),
		pick({ "CAFE", "HOTEL", "BAR", "SUSHI", "CLUB", "BANK", "GYM", "CINEMA", "NOODLES" }),
		rgb(12, 12, 16),
		col,
		true
	)
	if random:NextNumber() < 0.5 then
		local side = pick({ -1, 1 })
		sign(m, Vector3.new(1, 26, 7), cf * CFrame.new(side * (w / 2 + 0.8), h * 0.6, -d / 2 + 6), "", col, col, true)
	end
end

Kinds.DowntownTower = Kinds.Tower

function Kinds.IndustrialWarehouse(m, c)
	local w = math.min(c.frontage - 10, random:NextNumber(94, 118))
	local d, h = math.min(c.depth - 18, random:NextNumber(65, 97)), random:NextNumber(26, 36)
	local cf = c.cf * CFrame.new(0, 0, c.front(d, 14))
	local wall = pick({ rgb(150, 155, 160), rgb(90, 110, 130), rgb(170, 160, 140), rgb(120, 125, 120) })
	box(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, M.CorrodedMetal, true)
	box(m, Vector3.new(w + 1, 2, d + 1), cf * CFrame.new(0, h + 1, 0), wall:Lerp(Color3.new(0, 0, 0), 0.3), M.Metal)
	for i = -1, 1 do
		box(m, Vector3.new(16, 18, 0.24), cf * CFrame.new(i * w * 0.3, 9, -d / 2 - 0.14), rgb(70, 72, 76), M.Metal)
	end
	lit(box(m, Vector3.new(w - 10, 3, 0.4), cf * CFrame.new(0, h - 5, -d / 2 - 0.3), rgb(150, 170, 180), M.Glass), 0.5)
	sign(
		m,
		Vector3.new(26, 5, 1),
		cf * CFrame.new(-w * 0.25, h - 4, -d / 2 - 1),
		pick({ "LOGISTICS", "STEEL CO", "AUTO PARTS", "FREIGHT", "TUNING" }),
		rgb(240, 240, 235),
		rgb(30, 30, 35),
		false
	)
	for _ = 1, 3 do
		box(
			m,
			Vector3.new(6, 4, 6),
			cf * CFrame.new(random:NextNumber(-w / 3, w / 3), h + 4, random:NextNumber(-d / 3, d / 3)),
			rgb(160, 160, 165),
			M.Metal
		)
	end
end

function Kinds.IndustrialFactory(m, c)
	local w = math.min(c.frontage - 12, random:NextNumber(86, 105))
	local d, h = math.min(c.depth - 18, random:NextNumber(58, 86)), random:NextNumber(30, 44)
	local cf = c.cf * CFrame.new(0, 0, c.front(d, 14))
	building(m, cf, w, d, h, 3, rgb(155, 85, 65), M.Brick, rgb(110, 125, 120), rgb(90, 90, 90))
	for i = 1, random:NextInteger(1, 3) do
		local sh = random:NextNumber(60, 95)
		local p = cf * CFrame.new(w / 2 - 10 * i, h + sh / 2, d / 4)
		shaped(
			m,
			Enum.PartType.Cylinder,
			Vector3.new(sh, 7, 7),
			p * CFrame.Angles(0, 0, math.pi / 2),
			rgb(130, 75, 60),
			M.Brick
		)
		box(m, Vector3.new(7.4, 3, 7.4), p * CFrame.new(0, sh / 2 - 6, 0), rgb(235, 235, 235), M.SmoothPlastic)
	end
end

function Kinds.IndustrialDepot(m, c)
	local cf = c.cf
	box(m, Vector3.new(c.lot - 10, 0.6, c.lot - 10), cf * CFrame.new(0, 0.3, 0), rgb(110, 110, 105), M.Asphalt)
	local colors = { rgb(190, 60, 45), rgb(40, 90, 160), rgb(220, 160, 40), rgb(60, 130, 80), rgb(200, 200, 200) }
	for row = -1, 1 do
		local stack = random:NextInteger(1, 3)
		for s = 0, stack - 1 do
			box(
				m,
				Vector3.new(40, 8.5, 8),
				cf * CFrame.new(random:NextNumber(-4, 4), 4.25 + s * 8.6, row * 18),
				pick(colors),
				M.CorrodedMetal,
				true
			)
		end
	end
	box(m, Vector3.new(2, 40, 2), cf * CFrame.new(-28, 20, -30), rgb(230, 180, 30), M.Metal, true)
	box(m, Vector3.new(2, 40, 2), cf * CFrame.new(-28, 20, 30), rgb(230, 180, 30), M.Metal, true)
	box(m, Vector3.new(3, 3, 62), cf * CFrame.new(-28, 41, 0), rgb(230, 180, 30), M.Metal, true)
end

function Kinds.HoodWalkUp(m, c)
	local w = math.min(c.frontage - 6, c.frontage * random:NextNumber(0.81, 0.91), 86)
	local d = math.min(c.depth - 10, random:NextNumber(40, 52))
	local floors = random:NextInteger(3, 5)
	local h = floors * 11
	local cf = c.cf * CFrame.new(0, 0, c.front(d, 6))
	local wall = pick(BRICK)
	building(m, cf, w, d, h, floors, wall, M.Brick, rgb(70, 80, 90), rgb(200, 190, 175))
	box(m, Vector3.new(8, 1.5, 5), cf * CFrame.new(0, 0.75, -d / 2 - 2.5), rgb(170, 165, 160), M.Concrete)
	-- The interactive door is added by Interiors. Masonry piers split up the glazing.
	for _, side in { -1, 1 } do
		box(m, Vector3.new(1.6, h, 0.74), cf * CFrame.new(side * w * 0.17, h / 2, -d / 2), wall, M.Brick)
	end
	local esc = box(
		m,
		Vector3.new(math.min(w * 0.20, 13), h - 10, 3),
		cf * CFrame.new(w * 0.31, h / 2 + 4, -d / 2 - 1.65),
		rgb(35, 35, 38),
		M.DiamondPlate
	)
	esc.Transparency = 0.25
	if random:NextNumber() < 0.4 then
		-- Mural on a side wall: a base colour and two shapes.
		local side = pick({ -1, 1 })
		local wcf = cf * CFrame.new(side * (w / 2 + 0.2), h * 0.45, 0) * CFrame.Angles(0, side * math.pi / 2, 0)
		box(m, Vector3.new(d - 6, h * 0.6, 0.2), wcf, pick(NEON):Lerp(rgb(40, 40, 60), 0.3), M.SmoothPlastic)
		shaped(
			m,
			Enum.PartType.Cylinder,
			Vector3.new(0.3, h * 0.35, h * 0.35),
			wcf * CFrame.new(-d * 0.15, 0, -0.1) * CFrame.Angles(0, math.pi / 2, 0),
			pick(NEON),
			M.SmoothPlastic
		)
		box(
			m,
			Vector3.new(d * 0.3, h * 0.1, 0.3),
			wcf * CFrame.new(d * 0.15, -h * 0.1, -0.15),
			pick(NEON),
			M.SmoothPlastic
		)
	end
	if random:NextNumber() < 0.25 then
		graffiti(m, cf * CFrame.new(random:NextNumber(-w / 4, -2), 6, -d / 2 - 0.5), w / 2)
	end
end

function Kinds.HoodCornerStore(m, c)
	local w = math.min(c.frontage - 8, c.frontage * random:NextNumber(0.74, 0.86), 72)
	local d, h = math.min(c.depth - 9, random:NextNumber(32, 42)), random:NextNumber(14, 22)
	local cf = c.cf * CFrame.new(0, 0, c.front(d, 5))
	building(m, cf, w, d, h, if h > 18 then 2 else 1, pick(BRICK), M.Brick, rgb(70, 80, 90), rgb(190, 185, 175))
	lit(box(m, Vector3.new(w - 8, 7, 0.4), cf * CFrame.new(0, 4.5, -d / 2 - 0.3), rgb(255, 235, 190), M.Glass), 1)
	local awning = pick({ rgb(200, 40, 40), rgb(30, 120, 60), rgb(240, 180, 30), rgb(30, 80, 170) })
	box(
		m,
		Vector3.new(w - 2, 0.6, 6),
		cf * CFrame.new(0, 9.5, -d / 2 - 3) * CFrame.Angles(math.rad(-15), 0, 0),
		awning,
		M.Fabric
	)
	sign(
		m,
		Vector3.new(w * 0.7, 4, 1),
		cf * CFrame.new(0, 12.5, -d / 2 - 0.8),
		pick({ "DELI", "24/7", "BODEGA", "GROCERY", "PIZZA", "CHICKEN", "PHONES" }),
		rgb(15, 15, 20),
		pick(NEON),
		true
	)
end

function Kinds.HoodCourt(m, c)
	local cf = c.cf
	local L, W = math.min(c.lot - 8, 64), math.min(c.lot - 12, 36)
	box(m, Vector3.new(W, 0.6, L), cf * CFrame.new(0, 0.3, 0), rgb(60, 95, 140), M.Asphalt)
	for _, z in { -L / 2 + 1, 0, L / 2 - 1 } do
		box(m, Vector3.new(W - 2, 0.1, 0.6), cf * CFrame.new(0, 0.65, z), rgb(240, 240, 240), M.SmoothPlastic)
	end
	shaped(
		m,
		Enum.PartType.Cylinder,
		Vector3.new(0.1, 12, 12),
		cf * CFrame.new(0, 0.65, 0) * CFrame.Angles(0, 0, math.pi / 2),
		rgb(220, 110, 40),
		M.SmoothPlastic
	)
	for _, s in { -1, 1 } do
		box(m, Vector3.new(0.8, 13, 0.8), cf * CFrame.new(0, 6.5, s * (L / 2 - 1)), rgb(60, 60, 65), M.Metal)
		box(m, Vector3.new(6, 4, 0.3), cf * CFrame.new(0, 12, s * (L / 2 - 2)), rgb(245, 245, 245), M.SmoothPlastic)
		box(m, Vector3.new(2, 0.3, 2), cf * CFrame.new(0, 10.2, s * (L / 2 - 3.4)), rgb(230, 90, 30), M.Metal)
	end
	chainLink(m, cf * CFrame.new(0, 0, -L / 2 - 2), W + 4, 12)
	chainLink(m, cf * CFrame.new(0, 0, L / 2 + 2), W + 4, 12, true)
	chainLink(m, cf * CFrame.new(-W / 2 - 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), L + 4, 12, true)
	chainLink(m, cf * CFrame.new(W / 2 + 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), L + 4, 12, true)
	lamp(m, cf * CFrame.new(W / 2 + 4, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0))
end

function Kinds.GhettoProjects(m, c)
	local w = math.min(c.frontage - 8, c.frontage * random:NextNumber(0.8, 0.91), 122)
	local d = math.min(c.depth - 14, random:NextNumber(34, 44))
	local floors = random:NextInteger(7, 11)
	local h = floors * 10
	local cf = c.cf * CFrame.new(0, 0, c.front(d, 10))
	building(
		m,
		cf,
		w,
		d,
		h,
		floors,
		pick({ rgb(135, 100, 80), rgb(120, 110, 100), rgb(150, 120, 95) }),
		M.Brick,
		rgb(55, 60, 65),
		rgb(160, 155, 145)
	)
	box(m, Vector3.new(12, 10, 5.1), cf * CFrame.new(0, 5, -d / 2 - 1.45), rgb(130, 130, 125), M.Concrete, true)
	graffiti(m, cf * CFrame.new(-w / 4, 5, -d / 2 - 0.5), w / 2)
	graffiti(m, cf * CFrame.new(w / 3, 4, -d / 2 - 0.5), w / 3)
	chainLink(m, cf * CFrame.new(0, 0, -d / 2 - 10), w, 8)
end

function Kinds.GhettoBoarded(m, c)
	local w = math.min(c.frontage - 8, c.frontage * random:NextNumber(0.7, 0.82), 95)
	local d, h = math.min(c.depth - 9, random:NextNumber(30, 40)), random:NextNumber(12, 22)
	local cf = c.cf * CFrame.new(0, 0, c.front(d, 5))
	local wall = pick(BRICK):Lerp(rgb(80, 75, 70), 0.45)
	box(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, M.Brick, true)
	box(m, Vector3.new(w + 1, 1.5, d + 1), cf * CFrame.new(0, h + 0.75, 0), rgb(110, 105, 100), M.Concrete)
	for i = -1, 1 do
		local plank = box(
			m,
			Vector3.new(w / 3 - 2, 8, 0.4),
			cf * CFrame.new(i * w / 3, 4.5, -d / 2 - 0.3) * CFrame.Angles(0, 0, math.rad(random:NextNumber(-4, 4))),
			rgb(180, 150, 105),
			M.Wood
		)
		plank.Color = plank.Color:Lerp(rgb(120, 100, 80), random:NextNumber(0, 0.5))
	end
	sign(
		m,
		Vector3.new(w * 0.6, 3.5, 0.6),
		cf * CFrame.new(0, 11, -d / 2 - 0.5),
		pick({ "CLOSED", "FOR LEASE", "NO VACANCY", "CASH 4 GOLD" }),
		rgb(200, 190, 160),
		rgb(120, 30, 30),
		false
	)
	graffiti(m, cf * CFrame.new(random:NextNumber(-w / 4, w / 4), 3, -d / 2 - 0.7), w / 2)
end

function Kinds.GhettoLot(m, c)
	local cf = c.cf
	local s = c.lot - 12
	box(m, Vector3.new(s, 0.5, s), cf * CFrame.new(0, 0.25, 0), rgb(120, 100, 75), M.Ground)
	chainLink(m, cf * CFrame.new(0, 0, -s / 2), s, 9)
	chainLink(m, cf * CFrame.new(-s / 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), s, 9)
	for _ = 1, 4 do
		local r = box(
			m,
			Vector3.new(random:NextNumber(3, 8), random:NextNumber(1, 3), random:NextNumber(3, 7)),
			cf
				* CFrame.new(random:NextNumber(-s / 3, s / 3), 1, random:NextNumber(-s / 3, s / 3))
				* CFrame.Angles(0, random:NextNumber(0, 3), math.rad(10)),
			rgb(140, 138, 132),
			M.Concrete
		)
		r.CanCollide = false
	end
	for _ = 1, 3 do
		shaped(
			m,
			Enum.PartType.Cylinder,
			Vector3.new(2, 5, 5),
			cf
				* CFrame.new(random:NextNumber(-s / 3, s / 3), 2.5, random:NextNumber(-s / 3, s / 3))
				* CFrame.Angles(0, random:NextNumber(0, 3), 0),
			rgb(25, 25, 25),
			M.Rubber
		)
	end
	-- Burnt-out car shell.
	local car = cf * CFrame.new(s / 5, 0, s / 6) * CFrame.Angles(0, random:NextNumber(0, 3), 0)
	box(m, Vector3.new(7, 3, 15), car * CFrame.new(0, 2.5, 0), rgb(50, 40, 35), M.CorrodedMetal, true)
	box(m, Vector3.new(6, 2.4, 7), car * CFrame.new(0, 5.2, 1), rgb(40, 35, 30), M.CorrodedMetal)
end

local function house(m: Instance, c: Ctx, duplex: boolean)
	local w, d = if duplex then random:NextNumber(40, 48) else random:NextNumber(26, 34), random:NextNumber(22, 28)
	local floors = if duplex or random:NextNumber() < 0.5 then 2 else 1
	local h = floors * 10
	local cf = c.cf * CFrame.new(if duplex then 0 else -6, 0, c.front(d, 20))
	local wall = pick(PASTEL)
	building(m, cf, w, d, h, floors, wall, M.WoodPlanks, rgb(120, 150, 170), rgb(250, 250, 250))
	gable(m, cf, w, d, h, 8, pick({ rgb(70, 60, 55), rgb(90, 50, 45), rgb(60, 70, 80), rgb(110, 105, 100) }))
	for _, x in (if duplex then { -w / 4, w / 4 } else { 0 }) do
		box(
			m,
			Vector3.new(4, 7.5, 0.4),
			cf * CFrame.new(x, 3.75, -d / 2 - 0.3),
			pick({ rgb(150, 40, 40), rgb(40, 70, 120), rgb(60, 50, 40) }),
			M.Wood
		)
	end
	if not duplex then
		box(
			m,
			Vector3.new(13, 10, d * 0.8),
			cf * CFrame.new(w / 2 + 6.5, 5, d * 0.1),
			wall:Lerp(Color3.new(1, 1, 1), 0.2),
			M.WoodPlanks,
			true
		)
		box(
			m,
			Vector3.new(11, 8, 0.4),
			cf * CFrame.new(w / 2 + 6.5, 4, -d * 0.3 - 0.3),
			rgb(235, 235, 235),
			M.SmoothPlastic
		)
		-- Driveway from the garage to the kerb.
		local garageFront = c.front(d, 20) - d * 0.3
		local kerb = -c.depth / 2
		box(
			m,
			Vector3.new(11, 0.3, garageFront - kerb),
			c.cf * CFrame.new(w / 2, 0.2, (garageFront + kerb) / 2),
			rgb(180, 178, 172),
			M.Concrete
		)
	end
	-- Yard: picket fence along the front with a gap for the path, a tree or two.
	local fz = -(c.depth / 2 - 10)
	local half = c.lot / 2 - 2
	box(m, Vector3.new(half - 11, 3, 0.5), c.cf * CFrame.new(-half / 2 - 5.5, 1.5, fz), rgb(245, 245, 240), M.Wood)
	box(
		m,
		Vector3.new(0.5, 3, c.lot - 18),
		c.cf * CFrame.new(-half, 1.5, fz + (c.lot - 18) / 2),
		rgb(245, 245, 240),
		M.Wood
	)
	tree(m, (c.cf * CFrame.new(-half + 8, 0, fz + 8)).Position)
	if random:NextNumber() < 0.5 then
		tree(m, (c.cf * CFrame.new(half - 6, 0, c.lot / 2 - 8)).Position)
	end
end

function Kinds.SuburbHouse(m, c)
	house(m, c, false)
end

function Kinds.SuburbDuplex(m, c)
	house(m, c, true)
end

function Kinds.SuburbShop(m, c)
	local w, d, h = c.lot - 6, random:NextNumber(30, 40), random:NextNumber(14, 22)
	local cf = c.cf * CFrame.new(0, 0, c.front(d, 6))
	building(
		m,
		cf,
		w,
		d,
		h,
		if h > 18 then 2 else 1,
		pick({ rgb(170, 95, 70), rgb(225, 215, 190), rgb(150, 160, 150), rgb(200, 170, 130) }),
		pick({ M.Brick, M.Plaster }),
		rgb(90, 110, 120),
		rgb(240, 235, 225)
	)
	lit(box(m, Vector3.new(w - 8, 8, 0.4), cf * CFrame.new(0, 5, -d / 2 - 0.3), rgb(255, 235, 200), M.Glass), 1)
	box(
		m,
		Vector3.new(w - 2, 0.6, 5),
		cf * CFrame.new(0, 10, -d / 2 - 2.5) * CFrame.Angles(math.rad(-12), 0, 0),
		pick({ rgb(180, 50, 50), rgb(40, 110, 80), rgb(40, 70, 140), rgb(230, 200, 80) }),
		M.Fabric
	)
	sign(
		m,
		Vector3.new(w * 0.6, 4, 1),
		cf * CFrame.new(0, 13, -d / 2 - 0.8),
		pick({ "DINER", "BAKERY", "HARDWARE", "BARBER", "PHARMACY", "BOOKS", "TACOS", "ARCADE", "ICE CREAM" }),
		rgb(250, 245, 230),
		rgb(40, 40, 50),
		false
	)
	lamp(m, c.cf * CFrame.new(w / 2, 0, -(c.lot / 2 - 15)) * CFrame.Angles(0, math.pi, 0))
end

function Kinds.SuburbMall(m, c)
	local cf = c.cf
	local s = c.lot - 20
	box(m, Vector3.new(s, 0.4, s), cf * CFrame.new(0, 0.2, 0), rgb(60, 62, 66), M.Asphalt)
	local w, d, h = s * 0.8, s * 0.45, 30
	local mcf = cf * CFrame.new(0, 0, s * 0.22)
	building(m, mcf, w, d, h, 2, rgb(225, 220, 210), M.Plaster, rgb(110, 150, 180), rgb(200, 90, 60))
	lit(box(m, Vector3.new(30, 20, 30), mcf * CFrame.new(0, 10, -d / 2), rgb(140, 190, 220), M.Glass, true), 1)
	sign(
		m,
		Vector3.new(60, 8, 1.5),
		mcf * CFrame.new(0, h + 6, -d / 2),
		"UNTITLED MALL",
		rgb(15, 15, 20),
		pick(NEON),
		true
	)
	for i = -2, 2 do
		for j = 0, 1 do
			box(
				m,
				Vector3.new(0.4, 0.1, 16),
				cf * CFrame.new(i * 18, 0.45, -s * 0.12 - j * 30),
				rgb(240, 240, 240),
				M.SmoothPlastic
			)
		end
	end
	for _, x in { -s / 3, 0, s / 3 } do
		lamp(m, cf * CFrame.new(x, 0, -s * 0.27))
	end
	for _ = 1, 4 do
		box(
			m,
			Vector3.new(8, 5, 8),
			mcf * CFrame.new(random:NextNumber(-w / 3, w / 3), h + 2.5, random:NextNumber(-d / 4, d / 4)),
			rgb(170, 170, 175),
			M.Metal
		)
	end
end

function Kinds.SuburbGas(m, c)
	local cf = c.cf
	box(m, Vector3.new(c.lot - 4, 0.4, c.lot - 4), cf * CFrame.new(0, 0.2, 0), rgb(150, 150, 148), M.Concrete)
	local brand = pick(NEON)
	box(m, Vector3.new(36, 2.5, 22), cf * CFrame.new(0, 16, -6), rgb(240, 240, 240), M.SmoothPlastic)
	box(m, Vector3.new(36.4, 1, 22.4), cf * CFrame.new(0, 15, -6), brand, M.Neon)
	for _, k in { { -14, -14 }, { 14, -14 }, { -14, 2 }, { 14, 2 } } do
		box(m, Vector3.new(1.2, 15, 1.2), cf * CFrame.new(k[1], 7.5, k[2]), rgb(220, 220, 220), M.Metal, true)
	end
	for _, x in { -7, 7 } do
		box(m, Vector3.new(3, 6, 2), cf * CFrame.new(x, 3, -6), rgb(200, 40, 40), M.SmoothPlastic, true)
	end
	building(
		m,
		cf * CFrame.new(0, 0, c.lot / 2 - 16),
		26,
		14,
		12,
		1,
		rgb(235, 235, 230),
		M.Plaster,
		rgb(140, 180, 200),
		brand
	)
	box(m, Vector3.new(1.5, 26, 1.5), cf * CFrame.new(c.lot / 2 - 6, 13, -c.lot / 2 + 8), rgb(60, 60, 65), M.Metal)
	sign(
		m,
		Vector3.new(10, 8, 1),
		cf * CFrame.new(c.lot / 2 - 6, 28, -c.lot / 2 + 8),
		"GAS",
		rgb(15, 15, 20),
		brand,
		true
	)
end

local function fields(m: Instance, c: Ctx)
	local crops = { rgb(200, 180, 90), rgb(110, 150, 70), rgb(140, 110, 70), rgb(160, 175, 80) }
	local crop = pick(crops)
	box(
		m,
		Vector3.new(c.lot - 10, 0.16, c.depth * 0.44),
		c.cf * CFrame.new(0, -0.04, c.depth * 0.225),
		crop,
		if crop == crops[3] then M.Ground else M.Grass
	)
end

function Kinds.RuralFarmhouse(m, c)
	local cf = c.cf * CFrame.new(0, 0, c.front(26, 20))
	building(m, cf, 34, 26, 18, 2, rgb(240, 238, 230), M.WoodPlanks, rgb(110, 140, 160), rgb(250, 250, 250))
	gable(m, cf, 34, 26, 18, 9, rgb(80, 60, 55))
	box(m, Vector3.new(34, 0.8, 8), cf * CFrame.new(0, 1, -17), rgb(150, 120, 90), M.WoodPlanks)
	box(m, Vector3.new(34, 0.6, 8), cf * CFrame.new(0, 10, -17), rgb(240, 238, 230), M.WoodPlanks)
	tree(m, (cf * CFrame.new(-26, 0, -6)).Position, 1.4)
	fields(m, c)
end

function Kinds.RuralBarn(m, c)
	local cf = c.cf * CFrame.new(0, 0, c.front(46, 18))
	local red = rgb(155, 40, 35)
	box(m, Vector3.new(36, 22, 46), cf * CFrame.new(0, 11, 0), red, M.WoodPlanks, true)
	-- Gambrel-ish roof: two steep wedges and a shallow cap, ridge along the barn's length.
	local rcf = cf * CFrame.Angles(0, math.pi / 2, 0)
	wedge(m, Vector3.new(47, 10, 10), rcf * CFrame.new(0, 27, -13), rgb(70, 70, 75), M.Metal)
	wedge(
		m,
		Vector3.new(47, 10, 10),
		rcf * CFrame.new(0, 27, 13) * CFrame.Angles(0, math.pi, 0),
		rgb(70, 70, 75),
		M.Metal
	)
	gable(m, rcf * CFrame.new(0, 10, 0), 45, 16, 22, 6, rgb(70, 70, 75))
	box(m, Vector3.new(16, 16, 0.5), cf * CFrame.new(0, 8, -23.3), rgb(130, 32, 30), M.WoodPlanks)
	box(m, Vector3.new(17, 1, 0.6), cf * CFrame.new(0, 16.3, -23.4), rgb(245, 245, 240), M.Wood)
	box(
		m,
		Vector3.new(21, 1, 0.6),
		cf * CFrame.new(0, 8, -23.4) * CFrame.Angles(0, 0, math.rad(45)),
		rgb(245, 245, 240),
		M.Wood
	)
	box(
		m,
		Vector3.new(21, 1, 0.6),
		cf * CFrame.new(0, 8, -23.4) * CFrame.Angles(0, 0, math.rad(-45)),
		rgb(245, 245, 240),
		M.Wood
	)
	fields(m, c)
end

function Kinds.RuralSilo(m, c)
	local cf = c.cf * CFrame.new(0, 0, c.front(16, 20))
	for i, x in { -9, 10 } do
		local h = if i == 1 then 52 else 40
		shaped(
			m,
			Enum.PartType.Cylinder,
			Vector3.new(h, 15, 15),
			cf * CFrame.new(x, h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
			rgb(200, 200, 205),
			M.Metal
		).CanCollide =
			true
		shaped(m, Enum.PartType.Ball, Vector3.one * 15, cf * CFrame.new(x, h, 0), rgb(170, 175, 180), M.Metal)
	end
	box(m, Vector3.new(50, 3.5, 0.5), cf * CFrame.new(0, 1.75, -16), rgb(130, 100, 70), M.Wood)
	fields(m, c)
end

-------------------------------------------------------------------------------------------------
-- The part kit, for the extra kinds (Server/DistrictKinds) and the hideouts (Server/Hideouts).

local KIT = {
	random = random,
	rgb = rgb,
	pick = pick,
	box = box,
	shaped = shaped,
	wedge = wedge,
	lit = lit,
	sign = sign,
	gable = gable,
	tree = tree,
	lamp = lamp,
	chainLink = chainLink,
	graffiti = graffiti,
	BRICK = BRICK,
	GLASS = GLASS,
	PASTEL = PASTEL,
	NEON = NEON,
}
DistrictKinds.Register(Kinds :: any, KIT)

local function kitTemplate(kind: string): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for _, step in { "Nafis", "ZoneKit", kind } do
		node = node and node:FindFirstChild(step)
	end
	return if node and node:IsA("Model") then node else nil
end

local GROUND: { [string]: { Color3 | Enum.Material } } = {
	Downtown = { rgb(190, 185, 178), M.Pavement },
	Skyscraper = { rgb(185, 182, 176), M.Pavement },
	Industrial = { rgb(120, 118, 112), M.Concrete },
	Hood = { rgb(160, 155, 148), M.Concrete },
	Ghetto = { rgb(130, 122, 110), M.Concrete },
	Suburb = { rgb(95, 140, 70), M.Grass },
}

-- Night windows (2026-11-19 night-city pass): small window strips glow warm (homes, shops,
-- bars); the big glass skins on towers glow a deeper office blue / dim amber so the skyline
-- reads as lit floors without turning into white slabs under bloom.
local WARM_WINDOWS = { rgb(235, 170, 95), rgb(215, 185, 135), rgb(250, 150, 80), rgb(190, 200, 215) }
local TOWER_WINDOWS = { rgb(70, 105, 160), rgb(95, 125, 165), rgb(55, 85, 130), rgb(150, 115, 70) }
local TALL_WINDOW = 30 -- studs: taller than this is a tower's glass skin

-- Yields every 500 parts; a newer IsNight switch stops an older pass so they can't interleave.
local nightPass = 0
local function setNight(night: boolean)
	nightPass += 1
	local mine = nightPass
	for i, w in windowsLit do
		local part = w.part
		if part.Parent then
			part.Material = if night then M.Neon else M.Glass
			local palette = if part.Size.Y > TALL_WINDOW then TOWER_WINDOWS else WARM_WINDOWS
			part.Color = if night then palette[1 + i % #palette] else w.day
		end
		if i % 500 == 0 then
			task.wait()
			if mine ~= nightPass then
				return
			end
		end
	end
	-- Lamp heads glow; Nafis/Client/NightLights lights the ones near the camera (tag StreetLamp).
	for i, head in lampHeads do
		head.Material = if night then M.Neon else M.SmoothPlastic
		head.Color = if night then rgb(255, 214, 160) else rgb(235, 225, 200)
		if i % 500 == 0 then
			task.wait()
			if mine ~= nightPass then
				return
			end
		end
	end
end

-- Lot layout per zone: lot width along the street, kinds with weights (two back-to-back rows
-- per block). Lots pick at random (seeded), never the same kind twice in a row.
local LOTS: { [string]: { width: number, kinds: { [string]: number } } } = {
	Industrial = {
		width = 150,
		kinds = {
			IndustrialWarehouse = 3,
			IndustrialFactory = 2,
			IndustrialDepot = 1,
			IndustrialSawtooth = 2,
			IndustrialTanks = 1,
			IndustrialHangar = 1,
			IndustrialScrap = 1,
			IndustrialCold = 2,
			IndustrialAuto = 2,
			IndustrialOffice = 1,
		},
	},
	Hood = {
		width = 78,
		kinds = {
			HoodWalkUp = 3,
			HoodCornerStore = 2,
			HoodCourt = 1,
			HoodBrownstones = 3,
			HoodMixed = 3,
			HoodBar = 1,
			HoodChurch = 0.5,
			HoodGarden = 0.7,
		},
	},
	Ghetto = {
		width = 80,
		kinds = {
			GhettoProjects = 2,
			GhettoBoarded = 2,
			GhettoLot = 1,
			GhettoMotel = 1,
			GhettoLiquor = 2,
			GhettoTenement = 3,
			GhettoBurnt = 1,
		},
	},
	Suburb = {
		width = 76,
		kinds = {
			SuburbHouse = 3,
			SuburbDuplex = 1,
			SuburbRanch = 2,
			SuburbColonial = 2,
			SuburbModern = 2,
			SuburbBungalow = 2,
			SuburbTownhouses = 1,
			SuburbCottage = 1,
			SuburbChurch = 0.3,
			SuburbDiner = 0.4,
		},
	},
}
local DOWNTOWN: { [string]: number } = {
	Tower = 2,
	TowerSlim = 1,
	TowerPlaza = 0.6,
	DowntownMidrise = 2,
	DowntownStepped = 1.5,
	DowntownTwin = 1,
	DowntownRound = 1,
	DowntownHotel = 1.2,
	DowntownOffice = 1.5,
	DowntownPrewar = 1.5,
	DowntownLShape = 1,
}
local FRONTAGE: { [string]: number } = {
	SuburbHouse = 3,
	SuburbDuplex = 1,
	SuburbShop = 1.5,
	SuburbRanch = 1,
	SuburbColonial = 1,
	SuburbModern = 1,
	SuburbBungalow = 1,
	SuburbDiner = 0.5,
}

-- The same land-use rule applies to primary picks, corners and fallbacks.
local FALLBACK: { [string]: string } =
	{ Hood = "HoodWalkUp", Ghetto = "GhettoTenement", Suburb = "SuburbHouse", Industrial = "IndustrialWarehouse" }
local HOOD_ROW = { HoodWalkUp = 4, HoodBrownstones = 4, HoodMixed = 1 }
local HOOD_END = { HoodGarden = 1, HoodCourt = 1, HoodChurch = 1, HoodWalkUp = 2, HoodBrownstones = 2 }
local HOOD_SHOPS = { HoodCornerStore = 4, HoodMixed = 4, HoodBar = 1 }
local EAST_SHOPS = { GhettoLiquor = 2, GhettoMotel = 1, GhettoTenement = 3, GhettoProjects = 1 }
local EAST_END = { GhettoTenement = 4, GhettoProjects = 2, GhettoLot = 1, GhettoMotel = 2 }
local EAST_ROW = { GhettoProjects = 3, GhettoTenement = 5, GhettoBoarded = 1, GhettoBurnt = 0.5 }
local SUBURB_GARDEN = { SuburbCottage = 2, SuburbRanch = 3, SuburbHouse = 3, SuburbColonial = 2, SuburbBungalow = 2 }
local SUBURB_FAMILY = { SuburbDuplex = 3, SuburbTownhouses = 2, SuburbHouse = 2, SuburbModern = 3, SuburbColonial = 1 }
local WORKSHOPS = { IndustrialWarehouse = 3, IndustrialAuto = 2, IndustrialFactory = 1, IndustrialOffice = 1 }
local FREIGHT =
	{ IndustrialCold = 3, IndustrialDepot = 2, IndustrialHangar = 1, IndustrialWarehouse = 4, IndustrialAuto = 1 }
local MIDRISE = { DowntownPrewar = 3, DowntownMidrise = 4, DowntownOffice = 2, DowntownHotel = 1, DowntownLShape = 2 }
local orderedKeys: { [any]: { string } } = {}

-- Weighted random kind (keys sorted so every server draws the same), never `avoid`.
local function choose(weights: { [string]: number }, avoid: string?): string
	local keys = orderedKeys[weights]
	if not keys then
		keys = {}
		for k in weights do
			table.insert(keys, k)
		end
		table.sort(keys)
		orderedKeys[weights] = keys
	end
	local total = 0
	for _, k in keys do
		if k ~= avoid then
			total += weights[k]
		end
	end
	local r = random:NextNumber(0, total)
	for _, k in keys do
		if k == avoid then
			continue
		end
		r -= weights[k]
		if r <= 0 then
			return k
		end
	end
	return keys[#keys]
end

-- World CFrame for (x, a) facing (fx, fa), on the ground.
local function at(x: number, a: number, fx: number, fa: number): CFrame
	local pos = Vector3.new(x, 1, -a)
	return CFrame.lookAt(pos, pos + Vector3.new(fx, 0, -fa))
end

-- Does every part of `model` stay inside the (x, a) rect `bounds` {x0, a0, x1, a1} (+ slack)?
-- Kinds size themselves from the lot, but a tower's podium could still spill over a small
-- downtown block onto the street and sidewalk (map fix 2026-11-18).
local function fits(model: Instance, bounds: { number }): boolean
	local slack = 1
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local r = p.CFrame
			local hx = math.abs(r.XVector.X) * p.Size.X / 2
				+ math.abs(r.YVector.X) * p.Size.Y / 2
				+ math.abs(r.ZVector.X) * p.Size.Z / 2
			local hz = math.abs(r.XVector.Z) * p.Size.X / 2
				+ math.abs(r.YVector.Z) * p.Size.Y / 2
				+ math.abs(r.ZVector.Z) * p.Size.Z / 2
			local x, a = p.Position.X, -p.Position.Z
			if x - hx < bounds[1] - slack or x + hx > bounds[3] + slack then
				return false
			end
			if a - hz < bounds[2] - slack or a + hz > bounds[4] + slack then
				return false
			end
		end
	end
	return true
end

-- A door on the street face of the lot's building (Abdur 2026-11-20: ~90% of buildings
-- enterable). Shared/BuildingDoors picks the room by kind and finds the face from the lot's
-- solid blocks (the only parts that collide), measured in the lot frame.
local function addDoor(lotModel: Model, kind: string, cf: CFrame, depth: number)
	local seed = math.floor(math.abs(cf.X) * 7 + math.abs(cf.Z) * 13)
	local room = BuildingDoors.RoomFor(kind, seed)
	if not room then
		return
	end
	local boxes = {}
	for _, p in lotModel:GetDescendants() do
		-- A tree trunk can have a building-sized mesh bounding box. Never mount a door on it.
		if p:IsA("BasePart") and p.CanCollide and p.Name ~= "Trunk" then
			local r = cf:ToObjectSpace(p.CFrame)
			local hx, hy, hz = BuildingDoors.HalfExtents(
				{ p.Size.X, p.Size.Y, p.Size.Z },
				{ r.XVector.X, r.XVector.Y, r.XVector.Z },
				{ r.YVector.X, r.YVector.Y, r.YVector.Z },
				{ r.ZVector.X, r.ZVector.Y, r.ZVector.Z }
			)
			table.insert(boxes, { x = r.X, y = r.Y, z = r.Z, hx = hx, hy = hy, hz = hz })
		end
	end
	local x, z = BuildingDoors.FrontDoor(boxes)
	if x and z and Interiors.AddDoor(lotModel, cf * CFrame.new(x, 0, z), room) then
		-- Match the actual entry, including homes with offset bays.
		if currentZone == "Suburb" and kind ~= "SuburbGas" and kind ~= "SuburbMall" and kind ~= "SuburbDiner" then
			local walk = z + depth * 0.5
			if walk > 5 then
				box(
					lotModel,
					Vector3.new(5, 0.11, walk - 0.55),
					cf * CFrame.new(x, 0.116, z - walk * 0.5 - 0.275),
					rgb(173, 170, 157),
					M.Concrete
				)
			end
		end
		doors += 1
		partCount[currentZone] = (partCount[currentZone] or 0) + 3
	end
end

-- Builds one lot; returns whether the building was kept. With `bounds`, a building that won't
-- fit inside them is removed again (the caller puts something smaller or trees there).
local function buildLot(
	parent: Instance,
	kind: string,
	cf: CFrame,
	lot: number,
	depth: number,
	bounds: { number }?,
	frontage: number?
): boolean
	local lotModel = Instance.new("Model")
	lotModel.Name = kind
	local ctx: Ctx = {
		cf = cf,
		lot = lot,
		frontage = frontage or lot,
		depth = depth,
		front = function(d: number, setback: number): number
			return -(depth / 2 - setback - d / 2)
		end,
	}
	local beforeWindows, beforeLamps, beforeParts = #windowsLit, #lampHeads, partCount[currentZone] or 0
	local kit = kitTemplate(kind)
	if kit then
		local clone = kit:Clone()
		clone:PivotTo(cf)
		clone.Parent = lotModel
	else
		local build = Kinds[kind]
		if build then
			build(lotModel, ctx)
		end
	end
	if not lotModel:FindFirstChildWhichIsA("BasePart", true) or (bounds and not fits(lotModel, bounds)) then
		-- Rejected lots must not remain in the night update lists.
		for i = #windowsLit, beforeWindows + 1, -1 do
			table.remove(windowsLit)
		end
		for i = #lampHeads, beforeLamps + 1, -1 do
			table.remove(lampHeads)
		end
		partCount[currentZone] = beforeParts
		lotModel:Destroy()
		return false
	end
	addDoor(lotModel, kind, cf, depth)
	lotModel.Parent = parent
	return true
end

function DistrictBuilder.Start()
	task.spawn(function()
		-- after the streets (Server/MapRebuild) and the supertalls (Nafis/Skyline)
		local abdur = workspace:WaitForChild("Abdur", 120) :: Folder
		if not abdur:GetAttribute("StreetsReady") then
			abdur:GetAttributeChangedSignal("StreetsReady"):Wait()
		end
		local nafis = workspace:FindFirstChild("Nafis")
		local skylineDeadline = os.clock() + 30
		while nafis and not nafis:GetAttribute("SkylineDone") and os.clock() < skylineDeadline do
			task.wait(0.5)
		end
		local t0 = os.clock()
		local root = Instance.new("Folder")
		root.Name = "Districts"
		root:SetAttribute("Owner", "Abdur")
		root.Parent = abdur

		local plan = MapPlan.Get()
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Include
		local skyline = nafis and nafis:FindFirstChild("Skyline")
		overlap.FilterDescendantsInstances = { skyline or root }

		local folders: { [string]: Folder } = {}
		local function zoneFolder(zone: string): Folder
			local folder = folders[zone]
			if not folder then
				folder = Instance.new("Folder")
				folder.Name = zone
				folder.Parent = root
				folders[zone] = folder
			end
			return folder
		end

		local buildings, hideouts, built = 0, 0, 0
		if skyline then
			buildings += #skyline:GetChildren()
		end
		-- A few blocks, far apart, become drive-in police hideouts (Server/Hideouts); downtown
		-- ones only where no Skyline supertall stands.
		local hideoutAt = Hideouts.Choose(plan.blocks, SEED, function(_, b)
			if b.zone ~= "Downtown" then
				return true
			end
			local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
			return #workspace:GetPartBoundsInBox(
				CFrame.new(cx, 50, -ca),
				Vector3.new(b.x1 - b.x0, 80, b.a1 - b.a0),
				overlap
			) == 0
		end)
		-- The four downtown tuning garages (Server/TuneGarages): free blocks only, no supertall.
		local garageAt = TuneGarages.Choose(plan.blocks, function(i, b)
			if hideoutAt[i] then
				return false
			end
			local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
			return #workspace:GetPartBoundsInBox(
				CFrame.new(cx, 50, -ca),
				Vector3.new(b.x1 - b.x0, 80, b.a1 - b.a0),
				overlap
			) == 0
		end)
		for bi, b in plan.blocks do
			currentZone = b.zone
			local w, d = b.x1 - b.x0, b.a1 - b.a0
			local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
			local model = Instance.new("Model")
			model.Name = `{b.zone}Block`
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			local ground = GROUND[b.zone]
			if ground then
				box(
					model,
					Vector3.new(w, 1, d),
					CFrame.new(cx, 0.6, -ca),
					ground[1] :: Color3,
					ground[2] :: Enum.Material
				)
			end
			local bounds = { b.x0, b.a0, b.x1, b.a1 }
			local hideKind = hideoutAt[bi]
			local garageTier = garageAt[bi]
			if garageTier and TuneGarages.Build(KIT, model, b, garageTier) then
				buildings += 1
				model.Name = `TuneGarage_{garageTier}`
				-- The tuning shed's gables are separate from its walls.
				-- Seal the roof for airborne cars without closing the drive-in bay.
				if garageTier == 1 then
					for _, part in model:GetDescendants() do
						if part:IsA("WedgePart") and (part.Parent.Name == "Walls" or part.Parent.Name == "Roof") then
							part.CanCollide = true
							part.CanQuery = true
						end
					end
				end
			elseif hideKind and Hideouts.Build(KIT, model, b, hideKind, bi) then
				hideouts += 1
				buildings += 1
				-- the rest of a wide block: trees along the hall
				local across = math.max(w, d) - 150
				if across > 30 then
					for _, s in { -1, 1 } do
						local off = s * (75 + across / 4)
						local p = if w <= d then Vector3.new(cx, 1.1, -(ca + off)) else Vector3.new(cx + off, 1.1, -ca)
						tree(model, p, 1)
					end
				end
			elseif b.zone == "Downtown" then
				-- one building per block (a plaza where a Skyline supertall already stands)
				local blocked = #workspace:GetPartBoundsInBox(
						CFrame.new(cx, 50, -ca),
						Vector3.new(w, 80, d),
						overlap
					) > 0
				if not blocked then
					local face = if w > d
						then { 0, if ca > 15000 then 1 else -1 }
						else { if cx > 6000 then 1 else -1, 0 }
					-- a random kind first, then slimmer ones until one fits the block
					local edge = math.abs(cx - 6000) > 1430 or math.abs(ca - 15000) > 4940
					local tries =
						{ choose(if edge then MIDRISE else DOWNTOWN), choose(DOWNTOWN), "TowerSlim", "DowntownMidrise" }
					local kept = false
					for _, kind in tries do
						if
							buildLot(
								model,
								kind,
								at(cx, ca, face[1], face[2]),
								math.min(w, d),
								if face[1] ~= 0 then w else d,
								bounds
							)
						then
							kept = true
							if kind ~= "TowerPlaza" then
								buildings += 1 -- (a plaza isn't a building)
							end
							break
						end
					end
					if not kept then
						for _ = 1, 3 do
							tree(
								model,
								Vector3.new(
									cx + random:NextNumber(-w / 3, w / 3),
									1.1,
									-(ca + random:NextNumber(-d / 3, d / 3))
								),
								0.9
							)
						end
					end
				else
					for _ = 1, 4 do
						tree(
							model,
							Vector3.new(
								cx + random:NextNumber(-w / 2 + 8, w / 2 - 8),
								1.1,
								-(ca + random:NextNumber(-d / 2 + 8, d / 2 - 8))
							),
							1
						)
					end
				end
			elseif b.zone == "Suburb" and bi % 23 == 0 then
				-- a mall or a gas station takes the whole block
				local kind = if bi % 2 == 0 then "SuburbMall" else "SuburbGas"
				if buildLot(model, kind, at(cx, ca, 0, -1), math.min(w, d), d, bounds) then
					buildings += 1
				end
			else
				local spec = LOTS[b.zone]
				if not spec then
					warn("No lot palette for " .. b.zone)
					model.Parent = zoneFolder(b.zone)
					continue
				end
				local alongX = w >= d
				local length = if alongX then w else d
				local breadth = if alongX then d else w
				local urban = b.zone == "Hood" or b.zone == "Ghetto"
				local residential = urban or b.zone == "Suburb"
				local total = math.max(1, math.floor(length / spec.width))
				-- Rotate one home from each long row onto the end streets. These
				-- lots enclose a yard and leave both shorter streets with entrances.
				local wrap = residential and total >= 3 and breadth >= 280
				local depth = if wrap then math.min(98, breadth * 0.315) else breadth / 2
				local n = if wrap then total - 1 else total
				local lotW = length / n
				local last: string? = nil
				local style = math.floor(cx / 800) + math.floor(ca / 800)
				local function fill(
					x: number,
					a: number,
					fx: number,
					fa: number,
					width: number,
					corner: boolean,
					endLot: boolean
				)
					local palette = spec.kinds
					if b.zone == "Hood" then
						if corner then
							palette = HOOD_SHOPS
						elseif endLot then
							palette = HOOD_END
						elseif style % 2 == 0 then
							palette = HOOD_ROW
						end
					elseif b.zone == "Ghetto" then
						if corner then
							palette = EAST_SHOPS
						elseif endLot then
							palette = EAST_END
						else
							palette = EAST_ROW
						end
					elseif b.zone == "Suburb" and not corner then
						palette = if style % 2 == 0 then SUBURB_GARDEN else SUBURB_FAMILY
					elseif b.zone == "Industrial" then
						palette = if depth < 100 then WORKSHOPS elseif style % 2 == 0 then FREIGHT else spec.kinds
					end
					local kind = choose(palette, last)
					if b.zone == "Suburb" and corner and bi % 3 == 0 then
						kind = "SuburbShop"
					end
					local facing = at(x, a, fx, fa)
					local hx = if fx == 0 then width / 2 else depth / 2
					local ha = if fa == 0 then width / 2 else depth / 2
					-- Validate against this lot, not just the entire block.
					local lotBounds = { x - hx, a - ha, x + hx, a + ha }
					local ok = buildLot(model, kind, facing, math.min(width, depth), depth, lotBounds, width)
					if not ok then
						kind = FALLBACK[b.zone]
						ok = buildLot(model, kind, facing, math.min(width, depth), depth, lotBounds, width)
					end
					if ok then
						last = kind
						if kind ~= "HoodCourt" and kind ~= "GhettoLot" and kind ~= "HoodGarden" then
							buildings += 1
						end
					else
						tree(model, Vector3.new(x, 1.1, -a), 1)
					end
				end
				for row = -1, 1, 2 do
					for k = 0, n - 1 do
						local t = -length / 2 + lotW * (k + 0.5)
						local outer = row * (breadth - depth) / 2
						-- One opposing pair of retail corners, with residential midblocks.
						local corner = k == (if (row == 1) == (bi % 2 == 0) then 0 else n - 1)
						if alongX then
							fill(cx + t, ca + outer, 0, row, lotW, corner, false)
						else
							fill(cx + outer, ca + t, row, 0, lotW, corner, false)
						end
					end
					if wrap then
						local edge = row * (length - depth) / 2
						if alongX then
							fill(cx + edge, ca, row, 0, breadth - depth * 2, false, true)
						else
							fill(cx, ca + edge, 0, row, breadth - depth * 2, false, true)
						end
					end
				end
				if wrap then
					local gx, gz = w - depth * 2 - 6, d - depth * 2 - 6
					local court = CFrame.new(cx, 1.105, -ca)
					if urban then
						box(model, Vector3.new(gx, 0.08, gz), court, rgb(100, 133, 83), M.Grass)
						box(
							model,
							Vector3.new(gx + 0.2, 0.08, 7),
							court * CFrame.new(0, 0.07, 0),
							rgb(177, 167, 143),
							M.Pavement
						)
					end
					tree(model, Vector3.new(cx - gx * 0.26, 1.12, -ca + gz * 0.24), 1.16)
					tree(model, Vector3.new(cx + gx * 0.26, 1.12, -ca - gz * 0.24), 1.03)
				end
			end
			model.Parent = zoneFolder(b.zone)
			built += 1
			if bi % 6 == 0 then
				task.wait()
			end
		end

		-- Parks where a block won't fit: trees and benches.
		currentZone = "Parks"
		local parksFolder = zoneFolder("Parks")
		for pi, p in plan.parks do
			local model = Instance.new("Model")
			model.Name = "Park"
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			local placed = 0
			for k = 1, 10 do
				local x = random:NextNumber(p.x0, p.x1)
				local a = random:NextNumber(p.a0, p.a1)
				local zone = MapPlan.ZoneAt(x, a)
				local inside = zone ~= nil and zone ~= "Rural" and (p.zone == "Downtown") == (zone == "Downtown")
				if inside and MapPlan.RoadClearance(x, a, 60) > 14 then
					tree(model, Vector3.new(x, 0.5, -a))
					placed += 1
					if k % 4 == 0 then
						box(model, Vector3.new(6, 1.2, 2), CFrame.new(x + 9, 1.6, -a), rgb(120, 85, 55), M.Wood, true)
					end
				end
			end
			if placed > 0 then
				model.Parent = parksFolder
			end
			if pi % 20 == 0 then
				task.wait()
			end
		end

		-- Houses and shops facing the middle ring along the sides (the towns band beyond the grid).
		currentZone = "Suburb"
		local frontage = zoneFolder("Frontage")
		for li, lot in plan.lots do
			local model = Instance.new("Model")
			model.Name = "FrontageLot"
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			local kind = choose(FRONTAGE)
			buildLot(model, kind, at(lot.x, lot.a, lot.face[1], lot.face[2]), 70, 80)
			buildings += 1
			model.Parent = frontage
			if li % 15 == 0 then
				task.wait()
			end
		end

		-- Rural: farms on the lanes, then crop fields with hedges.
		currentZone = "Rural"
		local ruralFolder = zoneFolder("Rural")
		for fi, farm in plan.farms do
			local model = Instance.new("Model")
			model.Name = "Farm"
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			box(model, Vector3.new(166, 0.8, 166), CFrame.new(farm.x, 0.6, -farm.a), rgb(120, 140, 80), M.Grass)
			local placed = buildLot(
				model,
				farm.kind,
				at(farm.x, farm.a, farm.face[1], farm.face[2]),
				120,
				170,
				{ farm.x - 90, farm.a - 90, farm.x + 90, farm.a + 90 }
			)
			if placed then
				buildings += 1
			end
			model.Parent = ruralFolder
			if fi % 10 == 0 then
				task.wait()
			end
		end
		local CROPS: { { any } } = {
			{ rgb(196, 170, 84), M.Grass }, -- wheat
			{ rgb(92, 140, 60), M.Grass }, -- green crop
			{ rgb(118, 92, 62), M.Ground }, -- ploughed
			{ rgb(140, 160, 70), M.LeafyGrass }, -- young crop
			{ rgb(170, 150, 70), M.Grass },
		}
		for i, f in plan.fields do
			local w, d = f.x1 - f.x0, f.a1 - f.a0
			local cx, ca = (f.x0 + f.x1) / 2, (f.a0 + f.a1) / 2
			local crop = CROPS[1 + (i * 7) % #CROPS]
			local colour, mat = crop[1] :: Color3, crop[2] :: Enum.Material
			local model = Instance.new("Model")
			model.Name = "Field"
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			box(model, Vector3.new(w, 0.5, d), CFrame.new(cx, 0.45, -ca), colour, mat)
			do
				-- One wide planting band gives each field two tones at highway speed.
				box(
					model,
					Vector3.new(w - 18, 0.10, d * 0.4),
					CFrame.new(cx, 0.72, -(ca + d * 0.20)),
					colour:Lerp(rgb(60, 50, 30), 0.25),
					mat
				)
			end
			box(model, Vector3.new(w, 4, 3), CFrame.new(cx, 2.5, -(f.a0 + 1.5)), rgb(55, 95, 45), M.LeafyGrass, true)
			box(model, Vector3.new(3, 4, d), CFrame.new(f.x0 + 1.5, 2.5, -ca), rgb(55, 95, 45), M.LeafyGrass, true)
			model.Parent = ruralFolder
			if i % 40 == 0 then
				task.wait()
			end
		end

		-- The farmland spawn's tier-1 garage, beside the lane behind fuel station 1.
		currentZone = "Rural"
		TuneGarages.BuildFarm(KIT, ruralFolder)

		local summary = {}
		local total = 0
		for zone, n in partCount do
			table.insert(summary, `{zone} {n}`)
			total += n
		end
		table.sort(summary)
		print(
			`[Districts] {built} blocks, {buildings} buildings ({hideouts} hideouts, {doors} doors),{#plan.parks} parks, {#plan.farms} farms, {#plan.fields} fields; {total} parts ({table.concat(
				summary,
				", "
			)}) in {math.floor((os.clock() - t0) * 10) / 10} s`
		)
		abdur:SetAttribute("DistrictBuildings", buildings)
		abdur:SetAttribute("DistrictHideouts", hideouts)
		abdur:SetAttribute("DistrictDoors", doors)
		abdur:SetAttribute("DistrictsReady", true)

		Lighting:GetAttributeChangedSignal("IsNight"):Connect(function()
			setNight(Lighting:GetAttribute("IsNight") == true)
		end)
		if Lighting:GetAttribute("IsNight") == true then
			setNight(true)
		end
	end)
end

return DistrictBuilder