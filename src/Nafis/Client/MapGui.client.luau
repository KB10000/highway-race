--!strict
-- GTA-style map (Nafis 2026-11-16: "a mini circle map, and M opens everything in detail: the roads,
-- the city, hotspots, cops, every player's tag ... like GTA 5").
--   Minimap: a circle in the map dock (Abdur Shared/HudDock) that turns with the camera (your
--     arrow points where you drive), zooms out with speed, glows red / blue while you're wanted,
--     shows cops, players, spike strips / roadblocks,
--     hotspots near you and the waypoint (held on the rim when it's off the circle).
--   Full map (M, a click on the minimap, or player attribute DevMap in Studio): the whole ground
--     rectangle with its forests and fields (Shared/Countryside), the zones inside the beltway
--     (Shared/ZonePlan), the city blocks and streets (Shared/CityLayout), the beltway and the
--     interchange network (workspace.Nafis.Interchanges.InterchangePathData). Drag to move,
--     scroll or +/- to zoom, click to drop a waypoint, F to fit, C to centre, M / Esc to close.
-- Map space: world X to the right, world -Z (north) up. Everything static is drawn once per map
-- as frames on a "world" canvas scaled with a UIScale; blips and labels sit on an overlay so
-- they keep their size.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Countryside = require(ReplicatedStorage.Shared.Countryside)
local ZonePlan = require(ReplicatedStorage.Nafis.ZonePlan)
local Districts = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Districts"))
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local HudDock = require(ReplicatedStorage.Abdur:WaitForChild("HudDock")) -- Abdur 2026-11-24: map dock + trap icons
local AbdurNames = require(ReplicatedStorage.Abdur:WaitForChild("Names"))
local Highway = Contract.Highway

local player = Players.LocalPlayer
local B = Countryside.Bounds
local SPAN = Vector2.new(B.x1 - B.x0, B.z1 - B.z0)

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local C = {
	Land = Color3.fromRGB(92, 120, 74),
	Forest = Color3.fromRGB(46, 78, 46),
	ForestEdge = Color3.fromRGB(58, 92, 54),
	Rural = Color3.fromRGB(104, 132, 80),
	Suburb = Color3.fromRGB(118, 134, 108),
	Hood = Color3.fromRGB(116, 108, 114),
	Ghetto = Color3.fromRGB(100, 84, 84),
	Skyscraper = Color3.fromRGB(86, 104, 132),
	Industrial = Color3.fromRGB(126, 118, 102),
	Downtown = Color3.fromRGB(96, 100, 112),
	Block = Color3.fromRGB(74, 78, 90),
	Street = Color3.fromRGB(206, 208, 214),
	Network = Color3.fromRGB(240, 240, 236),
	-- Detail pass (Nafis 2026-11-25: "not all the roads are drawn ... make it a realistic looking
	-- map with a lot of details"): every street / farm lane, blocks, parks, fields, farms, lots,
	-- building footprints, and map-style road casings.
	StreetCasing = Color3.fromRGB(52, 56, 64),
	Lane = Color3.fromRGB(196, 184, 156),
	LaneCasing = Color3.fromRGB(96, 88, 70),
	Freeway = Color3.fromRGB(244, 178, 74),
	FreewayCasing = Color3.fromRGB(122, 78, 24),
	Park = Color3.fromRGB(70, 128, 72),
	ParkEdge = Color3.fromRGB(54, 104, 58),
	FarmField = Color3.fromRGB(150, 156, 84),
	FarmField2 = Color3.fromRGB(122, 146, 74),
	Lot = Color3.fromRGB(88, 90, 96),
	Barn = Color3.fromRGB(150, 70, 56),
	Building = Color3.fromRGB(96, 98, 110), -- was 58,62,74: suburbs read as solid black
	Tower = Color3.fromRGB(70, 80, 102),
	Beltway = Color3.fromRGB(255, 196, 64),
	BeltwayEdge = Color3.fromRGB(120, 86, 20),
	Panel = Color3.fromRGB(16, 18, 22),
	Text = Color3.fromRGB(240, 240, 236),
	Muted = Color3.fromRGB(170, 176, 186),
	Police1 = Color3.fromRGB(255, 50, 60),
	Police2 = Color3.fromRGB(60, 120, 255),
	Waypoint = Color3.fromRGB(196, 72, 255),
}

-- Minimap ground is drawn darker and calmer than the full map so the roads and icons stand
-- out (Abdur 2026-11-24: "clearer road styling").
local MINI_DIM = Color3.fromRGB(18, 22, 28)
local function miniGround(color: Color3): Color3
	return color:Lerp(MINI_DIM, 0.38)
end
local MINI_LAND = miniGround(C.Land)

local MINI_SIZE = 230
local MINI_BASE = 0.05 -- px per stud before the speed zoom
local FULL_BASE = 0.04
local BUCKET = 1500 -- studs per culling bucket on the minimap

------------------------------------------------------------------------------------------------
-- Static map content, collected once (the network replicates in after the world builds)

type Shape = {
	kind: string,
	cx: number,
	cz: number,
	w: number,
	d: number,
	rot: number,
	color: Color3,
	z: number,
	round: boolean,
	fullOnly: boolean,
}
local shapes: { Shape } = {}
local collected = false

local function addRect(
	cx: number,
	cz: number,
	w: number,
	d: number,
	rot: number,
	color: Color3,
	z: number,
	round: boolean?,
	fullOnly: boolean?
)
	table.insert(shapes, {
		kind = "rect",
		cx = cx,
		cz = cz,
		w = w,
		d = d,
		rot = rot,
		color = color,
		z = z,
		round = round == true,
		fullOnly = fullOnly == true,
	})
end

local function addSeg(a: Vector2, b: Vector2, width: number, color: Color3, z: number, fullOnly: boolean?)
	local d = b - a
	local len = d.Magnitude
	if len < 1 then
		return
	end
	local mid = (a + b) / 2
	addRect(mid.X, mid.Y, len + width, width, math.deg(math.atan2(d.Y, d.X)), color, z, false, fullOnly)
end

-- `fullOnly`: drawn on the full map but not the minimap (keeps the minimap's frame count low
-- on phones: the detail pass put ~9,900 frames on it).
local function addLine(points: { Vector2 }, width: number, color: Color3, z: number, fullOnly: boolean?)
	for i = 2, #points do
		addSeg(points[i - 1], points[i], width, color, z, fullOnly)
	end
end

local function flat(p: Vector3): Vector2
	return Vector2.new(p.X, p.Z)
end

local ZONE_COLORS = {
	Rural = C.Rural,
	Suburb = C.Suburb,
	Hood = C.Hood,
	Ghetto = C.Ghetto,
	Industrial = C.Industrial,
	Skyscraper = C.Skyscraper,
	Downtown = C.Downtown,
}

local firstTry: number? = nil
local function collect(): boolean
	local root = workspace:FindFirstChild("Nafis")
	local folder = root and root:FindFirstChild("Interchanges")
	local holder = folder and folder:FindFirstChild("InterchangePathData")
	if not (holder and holder:IsA("StringValue")) then
		return false
	end
	-- Building footprints come from the server (Server/MapFootprints) a little after the map
	-- builds; wait up to 90 s for them, then draw without.
	firstTry = firstTry or os.clock()
	local footprints = ReplicatedStorage.Nafis:FindFirstChild("MapFootprints")
	if not footprints and os.clock() - (firstTry :: number) < 90 then
		return false
	end
	table.clear(shapes)
	-- Countryside: fields, then forests (three overlapping blobs each, so they look grown).
	local layout = Countryside.Layout()
	for _, f in layout.fields do
		addRect(f.x, f.z, f.w, f.d, math.deg(f.angle), rgb(Countryside.Crops[f.crop]), 1)
	end
	for _, f in layout.forests do
		addRect(f.x, f.z, f.rx * 2, f.rz * 2, 0, C.ForestEdge, 2, true, true) -- too big for the minimap rim
		addRect(f.x - f.rx * 0.25, f.z + f.rz * 0.2, f.rx * 1.3, f.rz * 1.3, 0, C.Forest, 3, true)
		addRect(f.x + f.rx * 0.3, f.z - f.rz * 0.25, f.rx * 1.1, f.rz * 1.2, 0, C.Forest, 3, true)
	end
	-- Inside the beltway: zone tints on a coarse grid (network x = world X, along = -world Z).
	local CELL = 600
	for x = CELL / 2, 12000, CELL do
		for z = -36000 + CELL / 2, 6000, CELL do
			if Countryside.BeltOutside(x, z) < -200 then
				local zone = Districts.ZoneAt(ZonePlan, x, -z) -- Abdur 2026-11-17: ghettos + skyscraper ends
				local color = if zone then ZONE_COLORS[zone] else C.Downtown
				if color then
					addRect(x, z, CELL + 4, CELL + 4, 0, color, 4)
				end
			end
		end
	end
	-- Abdur's map plan (network frame: world X = x, world Z = -a): blocks, parks, farm fields,
	-- roadside lots, farms, then every street and farm lane (the city's own grid is drawn below).
	local plan = MapPlan.Get()
	local function planRect(r: any, color: Color3, z: number, inset: number?, fullOnly: boolean?)
		local i = inset or 0
		local w, d = (r.x1 - r.x0) - i * 2, (r.a1 - r.a0) - i * 2
		if w > 2 and d > 2 then
			addRect((r.x0 + r.x1) / 2, -(r.a0 + r.a1) / 2, w, d, 0, color, z, false, fullOnly)
		end
	end
	for n, f in plan.fields do
		planRect(f, if n % 3 == 0 then C.FarmField2 else C.FarmField, 5, 6, true)
	end
	for _, b in plan.blocks do
		local tint = ZONE_COLORS[b.zone] or C.Downtown
		planRect(b, tint:Lerp(C.Block, 0.55), 5, 4)
	end
	for _, pk in plan.parks do
		planRect(pk, C.ParkEdge, 5, 0, true)
		planRect(pk, C.Park, 5, 10)
	end
	for _, lot in plan.lots do
		local face = lot.face or { 0, 1 }
		addRect(lot.x, -lot.a, 70, 46, math.deg(math.atan2(-face[2], face[1])), C.Lot, 5, false, true)
	end
	for _, farm in plan.farms do
		local face = farm.face or { 0, 1 }
		addRect(farm.x, -farm.a, 46, 30, math.deg(math.atan2(-face[2], face[1])), C.Barn, 6, false, true)
	end
	-- Building footprints (Server/MapFootprints): full map only, the minimap keeps the roads clear.
	if footprints and footprints:IsA("StringValue") then
		local okF, list = pcall(HttpService.JSONDecode, HttpService, footprints.Value)
		if okF and type(list) == "table" then
			for _, f in list do
				addRect(f[1], f[2], f[3], f[4], f[5], if f[6] == 2 then C.Tower else C.Building, 6, false, true)
			end
		end
	end
	for _, road in plan.roads do
		if road.kind == "street" or road.kind == "lane" then
			local pts: { Vector2 } = {}
			for _, q in road.line do
				table.insert(pts, Vector2.new(q[1], -q[2]))
			end
			if road.closed and #pts > 1 then
				table.insert(pts, pts[1])
			end
			if road.kind == "street" then
				addLine(pts, 58, C.StreetCasing, 7, true)
				addLine(pts, 44, C.Street, 8)
			else
				addLine(pts, 30, C.LaneCasing, 7, true)
				addLine(pts, 20, C.Lane, 8)
			end
		end
	end

	-- City: blocks, then streets.
	for _, side in { "E", "W" } :: { CityLayout.Side } do
		for k = 0, CityLayout.Avenues - 2 do
			local xa, xb = CityLayout.AvenueX(side, k), CityLayout.AvenueX(side, k + 1)
			for j = 0, CityLayout.Streets - 2 do
				local a = CityLayout.StreetAlong(j) + CityLayout.BlockAlong / 2
				local p = CityLayout.Point((xa + xb) / 2, a)
				addRect(
					p.X,
					p.Z,
					math.abs(xb - xa) - CityLayout.StreetWidth,
					CityLayout.BlockAlong - CityLayout.StreetWidth,
					0,
					C.Block,
					5
				)
			end
		end
		-- Avenues and cross streets one block at a time (short pieces clip cleanly at the
		-- minimap's rim).
		for k = 0, CityLayout.Avenues - 1 do
			local x = CityLayout.AvenueX(side, k)
			local pts = {}
			for j = 0, CityLayout.Streets - 1 do
				table.insert(pts, flat(CityLayout.Point(x, CityLayout.StreetAlong(j))))
			end
			addLine(pts, 58, C.StreetCasing, 7, true)
			addLine(pts, 46, C.Street, 8)
		end
		for j = 0, CityLayout.Streets - 1 do
			local a = CityLayout.StreetAlong(j)
			local pts = {}
			for k = 0, CityLayout.Avenues - 1 do
				table.insert(pts, flat(CityLayout.Point(CityLayout.AvenueX(side, k), a)))
			end
			addLine(pts, 52, C.StreetCasing, 7, true)
			addLine(pts, 40, C.Street, 8)
		end
	end
	-- Interchange network (radials, rings, links, ramps), thinned to ~180-stud steps.
	local ok, data = pcall(HttpService.JSONDecode, HttpService, holder.Value)
	if ok and type(data) == "table" and type(data.paths) == "table" then
		for _, path in data.paths do
			local pts: { Vector2 } = {}
			local lastP: Vector2? = nil
			local list = path.points or {}
			for i, q in list do
				local p = Vector2.new(q[1], q[3])
				if not lastP or (p - lastP).Magnitude >= 180 or i == #list then
					table.insert(pts, p)
					lastP = p
				end
			end
			local width = math.max(tonumber(path.width) or 40, 50)
			addLine(pts, width + 18, C.FreewayCasing, 9)
			addLine(pts, width, C.Freeway, 10)
		end
	end
	-- Beltway: a dark edge under a bright band (both carriageways).
	local mid = Highway.GetSouthboundOffset() / 2
	local loop: { Vector2 } = {}
	for along = 0, Highway.LoopLength, 400 do
		table.insert(loop, flat(Highway.Point(along, mid)))
	end
	table.insert(loop, flat(Highway.Point(0, mid)))
	addLine(loop, 260, C.BeltwayEdge, 11)
	addLine(loop, 190, C.Beltway, 12)
	collected = true
	return true
end

------------------------------------------------------------------------------------------------
-- Drawing helpers

local function make(className: string, props: { [string]: any }): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	inst.Parent = props.Parent
	return inst
end

-- Draws every shape onto `canvas` (sized to the ground rectangle at `scale`). Returns the
-- frames with their world centres and half extents (studs), for the minimap's culling.
type Item = { frame: Frame, at: Vector2, half: number }
-- `paced`: called with each piece as it is made, and spread over many frames (it is thousands of
-- pieces: in one go the picture stood still for a third of a second).
local function drawWorld(canvas: Frame, scale: number, forMini: boolean, paced: ((Item) -> ())?): { Item }
	for _, c in canvas:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	canvas.Size = UDim2.fromOffset(SPAN.X * scale, SPAN.Y * scale)
	if not forMini then -- the minimap's land is its round backdrop
		make("Frame", {
			Name = "Land",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.Land,
			BorderSizePixel = 0,
			ZIndex = 1,
			Parent = canvas,
		})
	end
	local out: { Item } = {}
	local began = os.clock()
	for _, s in shapes do
		if forMini and s.fullOnly then
			continue
		end
		local f = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset((s.cx - B.x0) * scale, (s.cz - B.z0) * scale),
			Size = UDim2.fromOffset(math.max(s.w * scale, 1), math.max(s.d * scale, 1)),
			Rotation = s.rot,
			BackgroundColor3 = if forMini and s.z <= 6 then miniGround(s.color) else s.color,
			BorderSizePixel = 0,
			ZIndex = 1 + s.z,
			Parent = if paced then nil else canvas, -- the minimap puts in only what it shows
		})
		if s.round then
			make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
		end
		local half = if s.round then math.max(s.w, s.d) / 2 else math.sqrt(s.w * s.w + s.d * s.d) / 2
		local item = { frame = f, at = Vector2.new(s.cx, s.cz), half = half }
		table.insert(out, item)
		if paced then
			paced(item)
			if os.clock() - began > 0.0015 then
				task.wait()
				began = os.clock()
			end
		end
	end
	return out
end

-- Blips: a small round chip with a glyph; police are squares that flash.
local function blip(parent: Instance, color: Color3, glyph: string, size: number, z: number, square: boolean?): Frame
	local f = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = parent,
	})
	make("UICorner", { CornerRadius = if square then UDim.new(0, 2) else UDim.new(1, 0), Parent = f })
	-- White pin edge on every icon (one look for hotspots, police and players).
	make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5, Transparency = 0.15, Parent = f })
	if glyph ~= "" then
		make("TextLabel", {
			Name = "Glyph",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			Text = glyph,
			TextSize = math.floor(size * 0.62),
			TextColor3 = Color3.new(1, 1, 1),
			ZIndex = z + 1,
			Parent = f,
		})
	end
	return f
end

-- Name tags sit on a dark pill (Abdur 2026-11-27: "make it easy to see instead of the words
-- being crumbed up"): readable over roads, water and city blocks alike.
local function tag(parent: Instance, text: string, z: number): TextLabel
	local t = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(0, 19),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		Text = text,
		TextSize = 13,
		TextColor3 = C.Text,
		TextStrokeTransparency = 0.75,
		Visible = text ~= "",
		ZIndex = z,
		Parent = parent,
	})
	make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = t })
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = t })
	return t
end

------------------------------------------------------------------------------------------------
-- Points of interest (found in the world; refreshed until they all exist)

type Hotspot = { name: string, kind: string, at: Vector2 }
local HOTSPOT_STYLE: { [string]: { color: Color3, glyph: string, legend: string } } = {
	Fuel = { color = Color3.fromRGB(255, 146, 40), glyph = "F", legend = "Fuel station" },
	Tuning = { color = Color3.fromRGB(30, 190, 170), glyph = "T", legend = "Tuning shop" },
	Safe = { color = Color3.fromRGB(70, 150, 255), glyph = "S", legend = "Spawn / safe zone" },
	-- Sky blue, not yellow: yellow is the spike-strip warning colour (Abdur 2026-11-24).
	Ramp = { color = Color3.fromRGB(90, 190, 255), glyph = "^", legend = "Jump ramp" },
	Tower = { color = Color3.fromRGB(170, 110, 255), glyph = "B", legend = "Landmark building" },
	Tunnel = { color = Color3.fromRGB(120, 124, 134), glyph = "U", legend = "Tunnel" },
	-- Abdur 2026-11-19: drive-in police hideouts (Abdur's Server/Hideouts lists them)
	Hideout = { color = Color3.fromRGB(40, 200, 90), glyph = "X", legend = "Police hideout" },
	-- Abdur 2026-11-24: tuning garages, one per car tier (Abdur's Server/TuneGarages lists them)
	Garage = { color = Color3.fromRGB(235, 60, 170), glyph = "G", legend = "Tuning garage (tier)" },
	-- Abdur 2026-11-27: hood job boards, package runs to a black van (Abdur's Server/JobBoards)
	Job = { color = Color3.fromRGB(176, 128, 74), glyph = "J", legend = "Job board (deliveries)" },
}
local hotspots: { Hotspot } = {}

local function findFolder(name: string): Instance?
	local root = workspace:FindFirstChild("Nafis")
	return (root and root:FindFirstChild(name)) or workspace:FindFirstChild(name)
end

local function pivotOf(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	local m = inst:FindFirstChildWhichIsA("Model", true)
	return m and m:GetPivot().Position
end

local function gatherHotspots()
	table.clear(hotspots)
	local function add(name: string, kind: string, p: Vector3?)
		if p then
			table.insert(hotspots, { name = name, kind = kind, at = flat(p) })
		end
	end
	-- Map accuracy (Nafis 2026-11-27: "the map is not accurate on where each station and
	-- everything is"): stations, spawns and the tunnel come from the same plan the server builds
	-- them from (MapPlan.FuelAlongs, Shared/SpawnPoints, MapPlan.Tunnel) instead of streamed
	-- models (a new Model's pivot can sit at the world origin) or the old straight-highway maths.
	local shoulderEdge = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth
	for index, along in MapPlan.FuelAlongs do
		if Highway.GetElevation(along) == 0 then -- Server/FuelStations skips raised stretches
			add(`Fuel station {index}`, "Fuel", Highway.Point(along, shoulderEdge + 26))
		end
	end
	local ramps = findFolder("JumpRamps")
	if ramps then
		for _, r in ramps:GetChildren() do
			add("Jump ramp", "Ramp", pivotOf(r))
		end
	end
	local shop = findFolder("TuningShop")
	if shop then
		local origin = shop:GetAttribute("Origin")
		add("Tuning shop", "Tuning", if typeof(origin) == "CFrame" then origin.Position else pivotOf(shop))
	end
	for name, label in { HeroTower = "Hero Tower", OfficeTower = "Office Tower", TechStore = "Tech Store" } do
		local f = findFolder(name)
		if f then
			add(label, "Tower", pivotOf(f))
		end
	end
	local spawns = require(ReplicatedStorage.Abdur:WaitForChild("SpawnPoints"))
	for _, id in { "City", "Outskirts" } do -- the two lobbies (Server/PlayerCars); safe zones
		local sp = spawns.Find(id)
		if sp then
			add(if id == "City" then "City spawn" else "Outskirts spawn", "Safe", sp.at)
		end
	end
	add("Tunnel", "Tunnel", Highway.Point((MapPlan.Tunnel[1] + MapPlan.Tunnel[2]) / 2, 0))
	local hideouts = ReplicatedStorage:FindFirstChild("Hideouts")
	if hideouts then
		for _, h in hideouts:GetChildren() do
			local at = h:GetAttribute("Position")
			add(h.Name, "Hideout", if typeof(at) == "Vector3" then at else nil)
		end
	end
	local garages = ReplicatedStorage:FindFirstChild("TuneGarages")
	if garages then
		for _, g in garages:GetChildren() do
			local at = g:GetAttribute("Position")
			add(`{g.Name} · T{g:GetAttribute("Tier")}`, "Garage", if typeof(at) == "Vector3" then at else nil)
		end
	end
	local jobBoards = ReplicatedStorage:FindFirstChild("JobBoards")
	if jobBoards then
		for _, j in jobBoards:GetChildren() do
			local at = j:GetAttribute("Position")
			add(j.Name, "Job", if typeof(at) == "Vector3" then at else nil)
		end
	end
end

-- District names (Nafis 2026-11-27: the map wasn't accurate). The old hand-placed list came
-- from the first zone plan and put e.g. SUBURBS on the skyscraper ends. Now each name sits at
-- the middle of a real patch of that zone: Abdur's MapPlan blocks inside the beltway
-- (Districts zones) and the Countryside forests / fields outside it, grouped per CELL and kept
-- only where the zone covers a fair share of the cell, one name per zone per LABEL_GAP.
-- { text, world (x, z), base text size }
local DISTRICTS: { { any } } = {}
local ZONE_NAMES: { [string]: { any } } = {
	Downtown = { "DOWNTOWN", 20 },

	Ghetto = { "THE GHETTO", 14 },
	Hood = { "THE HOODS", 14 },
	Industrial = { "INDUSTRIAL", 14 },
	Suburb = { "SUBURBS", 14 },
	Rural = { "FARMLAND", 14 },
	Fields = { "FARMLAND", 14 },
	Woods = { "WOODS", 15 },
}
local MAJOR_NAMES = { DOWNTOWN = true, ["THE BELTWAY"] = true } -- zoomed out: just these (seven WOODS crowded the beltway out)
local districtsBuilt = false
local function buildDistricts()
	districtsBuilt = true
	local CELL, LABEL_GAP, LABEL_GAP_OUTSIDE = 2400, 4500, 11000
	type Cell = { name: string, size: number, sx: number, sz: number, w: number }
	local cells: { [string]: Cell } = {}
	local function addArea(zone: string, x: number, z: number, area: number)
		local style = ZONE_NAMES[zone]
		if not style or area <= 0 then
			return
		end
		local key = `{style[1]}|{math.floor(x / CELL)}|{math.floor(z / CELL)}`
		local c = cells[key]
		if not c then
			c = { name = style[1], size = style[2], sx = 0, sz = 0, w = 0 }
			cells[key] = c
		end
		c.sx += x * area
		c.sz += z * area
		c.w += area
	end
	local ok, plan = pcall(MapPlan.Get)
	if ok and plan then
		for _, b in plan.blocks do
			addArea(b.zone, (b.x0 + b.x1) / 2, -(b.a0 + b.a1) / 2, (b.x1 - b.x0) * (b.a1 - b.a0))
		end
	end
	local layout = Countryside.Layout()
	for _, f in layout.forests do
		addArea("Woods", f.x, f.z, math.pi * f.rx * f.rz)
	end
	for _, f in layout.fields do
		addArea("Fields", f.x, f.z, f.w * f.d)
	end
	-- Countryside names (outside the beltway) need a denser patch and stand further apart.
	local OUTSIDE = { FARMLAND = true, WOODS = true }
	local list: { Cell } = {}
	for _, c in cells do
		if c.w >= CELL * CELL * (if OUTSIDE[c.name] then 0.3 else 0.12) then
			table.insert(list, c)
		end
	end
	table.sort(list, function(a, b)
		return a.w > b.w
	end)
	for _, c in list do
		local at = Vector2.new(c.sx / c.w, c.sz / c.w)
		local gap = if OUTSIDE[c.name] then LABEL_GAP_OUTSIDE else LABEL_GAP
		local near = false
		for _, d in DISTRICTS do
			if d[1] == c.name and ((d[2] :: Vector2) - at).Magnitude < gap then
				near = true
				break
			end
		end
		if not near then
			table.insert(DISTRICTS, { c.name, at, c.size })
		end
	end
	-- The beltway's name beside straight A, outside the loop (drawn turned to run along it).
	local belt = Highway.Point(6500, -170)
	table.insert(DISTRICTS, { "THE BELTWAY", Vector2.new(belt.X, belt.Z), 13 })
end

------------------------------------------------------------------------------------------------
-- GUI

local gui = make("ScreenGui", {
	Name = "MapGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	-- Layer by parent: the map's land and roads sit inside frames whose own backgrounds must
	-- stay underneath them (this place defaults ScreenGuis to Global).
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 3,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Minimap: a circle that turns with the camera, in the map dock (Abdur's Shared/HudDock:
-- bottom-left on desktop, top-left on touch, beside the police radar and trap chips).
-- Built at MINI_SIZE and scaled to the dock with a UIScale, so it is sharp on every screen.
-- The map is clipped to the circle by a CanvasGroup; pieces are still culled near the rim
-- (cullMini) so few frames draw, and on devices where the group can't clip the overhang
-- stays small. A slim dark bezel frames it; while wanted a thin red / blue ring glows on it
-- (Abdur 2026-11-24: "a subtle pulsing glow or thin coloured ring, not a thick red donut").
local BEZEL = 5 -- frame width outside the map circle (logical px)
local OVERHANG = 24 -- how far a culled piece may reach past the rim (logical px)
local miniHolder = make("Frame", {
	Name = "Minimap",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(18 + MINI_SIZE / 2, 300),
	Size = UDim2.fromOffset(MINI_SIZE, MINI_SIZE),
	BackgroundTransparency = 1,
	Parent = gui,
})
local miniUiScale = make("UIScale", { Parent = miniHolder })
local function disc(name: string, size: number, color: Color3, transparency: number, z: number): Frame
	local f = make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = miniHolder,
	})
	make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
	return f
end
local miniShadow = disc("Shadow", MINI_SIZE + BEZEL * 2 + 4, Color3.new(0, 0, 0), 0.6, 1)
miniShadow.Position = UDim2.new(0.5, 0, 0.5, 3)
local miniBezel = disc("Bezel", MINI_SIZE + BEZEL * 2, Color3.fromRGB(12, 19, 31), 0.02, 2)
make("UIStroke", { Color = Color3.fromRGB(202, 222, 248), Transparency = 0.48, Thickness = 1.4, Parent = miniBezel })
make("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 165)),
	Parent = miniBezel,
})
local mini = make("CanvasGroup", {
	Name = "Circle",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = MINI_LAND,
	BorderSizePixel = 0,
	ZIndex = 3,
	Parent = miniHolder,
})
make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = mini })
-- Thin inner rim (white hairline; red / blue while wanted) and the wanted glow outside it.
local miniRim = disc("Rim", MINI_SIZE, C.Panel, 1, 74)
local miniRimStroke =
	make("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1), Transparency = 0.75, Parent = miniRim })
local miniGlow = disc("Glow", MINI_SIZE + BEZEL * 2 + 2, C.Panel, 1, 73)
local miniGlowStroke = make("UIStroke", { Thickness = 5, Color = C.Police1, Transparency = 1, Parent = miniGlow })
local miniRot = make("Frame", {
	Name = "Turn",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	Parent = mini,
})
local miniWorld = make("Frame", { Name = "World", BackgroundTransparency = 1, Parent = miniRot })
local miniScale = make("UIScale", { Parent = miniWorld })
-- Police range (Abdur 2026-12-24): a light red zone round every unit hunting you. Leave the red
-- to get away. One group fades them together, so overlapping circles read as one area: rims
-- first, fills on top, which leaves a single outline round the whole zone.
local ZONE_RIM = Color3.fromRGB(255, 84, 84)
local ZONE_FILL = Color3.fromRGB(255, 140, 140)
local function zoneGroup(parent: Instance, z: number): any
	return make("CanvasGroup", {
		Name = "PoliceRange",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 0.52,
		Visible = false,
		ZIndex = z,
		Parent = parent,
	})
end
local miniZone = zoneGroup(mini, 40)
local miniBlips = make("Frame", {
	Name = "Blips",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 50,
	Parent = miniHolder,
})
local miniYou = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(26, 26),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "▲",
	TextSize = 22,
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeColor3 = Color3.fromRGB(10, 12, 16),
	TextStrokeTransparency = 0.1,
	ZIndex = 80,
	Parent = miniHolder,
})
local miniNorth = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(18, 18),
	BackgroundColor3 = C.Panel,
	Font = Enum.Font.GothamBlack,
	Text = "N",
	TextSize = 11,
	TextColor3 = C.Text,
	ZIndex = 85,
	Parent = miniHolder,
})
make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = miniNorth })
make("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.55, Thickness = 1, Parent = miniNorth })
-- Waypoint distance: a small pill on the bottom of the circle (the dock leaves no room
-- under the map on desktop).
local miniInfo = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.fromOffset(0, 18),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = C.Panel,
	BackgroundTransparency = 0.15,
	Font = Enum.Font.GothamBold,
	Text = "",
	TextSize = 12,
	TextColor3 = C.Text,
	Visible = false,
	ZIndex = 86,
	Parent = miniHolder,
})
make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = miniInfo })
make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = miniInfo })
local miniButton = make("TextButton", {
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Text = "",
	ZIndex = 90,
	Parent = miniHolder,
})

-- Dock placement (re-run when the screen changes size or turns).
local function placeMini()
	local size = gui.AbsoluteSize
	if size.X < 100 or size.Y < 100 then
		return
	end
	local inset = GuiService:GetGuiInset()
	local compact = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local box = HudDock.Layout(size.X, size.Y - inset.Y, compact).map
	miniUiScale.Scale = box.w / (MINI_SIZE + BEZEL * 2)
	miniHolder.Position = UDim2.fromOffset(box.x + box.w / 2, inset.Y + box.y + box.h / 2)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeMini)
placeMini()
-- Full map
local full = make("Frame", {
	Name = "FullMap",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(10, 12, 16),
	Visible = false,
	ZIndex = 100,
	Active = true,
	ClipsDescendants = true,
	Parent = gui,
})
local fullWorld = make("Frame", { Name = "World", BackgroundTransparency = 1, ZIndex = 101, Parent = full })
local fullScale = make("UIScale", { Parent = fullWorld })
local fullZone = zoneGroup(full, 250)
local fullOverlay = make(
	"Frame",
	{ Name = "Overlay", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 300, Parent = full }
)
local legend = make("Frame", {
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.fromOffset(20, 20),
	Size = UDim2.fromOffset(250, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C.Panel,
	BackgroundTransparency = 0.12,
	ZIndex = 400,
	Parent = full,
})
make("UICorner", { CornerRadius = UDim.new(0, 10), Parent = legend })
make("UIPadding", {
	PaddingTop = UDim.new(0, 12),
	PaddingBottom = UDim.new(0, 12),
	PaddingLeft = UDim.new(0, 14),
	PaddingRight = UDim.new(0, 14),
	Parent = legend,
})
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = legend })
-- The key scales down on short screens (placePanels) and folds up to its title: tap the title.
-- Phones start folded so the map isn't covered.
local TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local legendScale = make("UIScale", { Parent = legend })
local legendOpen = not TOUCH
local legendTitle = make("TextButton", {
	Size = UDim2.new(1, 0, 0, 26),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "",
	TextSize = 18,
	TextColor3 = C.Beltway,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 401,
	LayoutOrder = 0,
	Parent = legend,
})
local function legendRow(order: number, color: Color3, glyph: string, text: string, square: boolean?, icon: Frame?)
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		ZIndex = 401,
		LayoutOrder = order,
		Parent = legend,
	})
	local b = icon or blip(row, color, glyph, 16, 402, square)
	b.Position = UDim2.fromOffset(8, 10)
	b.Parent = row
	make("TextLabel", {
		Position = UDim2.fromOffset(24, 0),
		Size = UDim2.new(1, -24, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = text,
		TextSize = 16,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 402,
		Parent = row,
	})
end
legendRow(1, Color3.new(1, 1, 1), "", "You")
legendRow(2, Color3.fromRGB(80, 220, 120), "", "Other players")
legendRow(3, C.Police1, "", "Police", true)
legendRow(4, C.Police2, "H", "Police helicopter")
legendRow(4, ZONE_FILL, "", "Police range: get out of it")
legendRow(5, C.Waypoint, "", "Waypoint", true)
do
	local order = 6
	for _, kind in { "Fuel", "Tuning", "Garage", "Safe", "Ramp", "Tower", "Tunnel", "Hideout", "Job" } do
		local st = HOTSPOT_STYLE[kind]
		legendRow(order, st.color, st.glyph, st.legend)
		order += 1
	end
	-- Police traps (same badges as the minimap and the warning chips).
	for _, trap in { { "Spikes", "Spike strip" }, { "Roadblock", "Roadblock" } } do
		local icon = HudDock.TrapIcon(trap[1], 16)
		HudDock.SetIconZ(icon, 402)
		legendRow(order, C.Panel, "", trap[2], false, icon)
		order += 1
	end
end
make("TextLabel", {
	Size = UDim2.fromScale(1, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = if TOUCH
		then "Drag to move · + / − to zoom\nTap: set / clear waypoint"
		else "Drag to move · Scroll to zoom\nClick: set / clear waypoint\nF fit · C centre · M / Esc close",
	TextSize = 12,
	TextWrapped = true,
	TextColor3 = C.Muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 401,
	LayoutOrder = 50,
	Parent = legend,
})
local zoomBox = make("Frame", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -20, 1, -20),
	Size = UDim2.fromOffset(48, 168),
	BackgroundTransparency = 1,
	ZIndex = 400,
	Parent = full,
})
make("UIListLayout", { Padding = UDim.new(0, 12), Parent = zoomBox })
local function mapButton(text: string): TextButton
	local b = make("TextButton", {
		Size = UDim2.fromOffset(48, 48),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.1,
		Font = Enum.Font.GothamBlack,
		Text = text,
		TextSize = 20,
		TextColor3 = C.Text,
		ZIndex = 401,
		Parent = zoomBox,
	})
	make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = b })
	return b
end
local zoomIn, zoomOut, centreButton = mapButton("+"), mapButton("−"), mapButton("◎")
local closeButton = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -20, 0, 20),
	Size = UDim2.fromOffset(128, 44),
	BackgroundColor3 = C.Panel,
	BackgroundTransparency = 0.1,
	Font = Enum.Font.GothamBold,
	Text = "CLOSE  [M]",
	TextSize = 14,
	TextColor3 = C.Text,
	ZIndex = 401,
	Parent = full,
})
make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = closeButton })

local function setLegendOpen(open: boolean)
	legendOpen = open
	legendTitle.Text = if open then "MAP KEY   -" else "MAP KEY   +"
	for _, child in legend:GetChildren() do
		if child:IsA("GuiObject") and child ~= legendTitle then
			child.Visible = open
		end
	end
	legend.Size = UDim2.fromOffset(if open then 250 else 150, 0)
end
setLegendOpen(legendOpen)
legendTitle.Activated:Connect(function()
	setLegendOpen(not legendOpen)
end)

-- Spawn picker panel (Abdur 2026-11-27: spawn at any spawn point you've explored, chosen before
-- the car spawns). Client/MainMenu's PLAY sets the LocalPlayer attribute "SpawnPick"; the map
-- opens with every spawn point marked (locked ones grey: "explore to unlock") and this list on
-- the left. SPAWN answers with "SpawnPicked" = the point's id, BACK with "". Server/Menu checks
-- the id against the player's save before Server/PlayerCars uses it.
local SpawnPoints = require(ReplicatedStorage.Abdur:WaitForChild("SpawnPoints"))
local OPEN_COLOR = Color3.fromRGB(70, 150, 255)
local PICK_COLOR = Color3.fromRGB(60, 210, 110)
local LOCKED_COLOR = Color3.fromRGB(78, 82, 92)
local ROW_COLOR = Color3.fromRGB(34, 38, 48)
local pickPanel = make("Frame", {
	Name = "SpawnPicker",
	Position = UDim2.fromOffset(20, 20),
	Size = UDim2.fromOffset(380, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C.Panel,
	BackgroundTransparency = 0.06,
	Visible = false,
	ZIndex = 400,
	Parent = full,
})
make("UICorner", { CornerRadius = UDim.new(0, 12), Parent = pickPanel })
make("UIStroke", { Color = PICK_COLOR, Transparency = 0.5, Thickness = 1.5, Parent = pickPanel })
make("UIPadding", {
	PaddingTop = UDim.new(0, 20),
	PaddingBottom = UDim.new(0, 20),
	PaddingLeft = UDim.new(0, 20),
	PaddingRight = UDim.new(0, 20),
	Parent = pickPanel,
})
make("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pickPanel })
local pickScale = make("UIScale", { Parent = pickPanel })
make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 24),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "CHOOSE WHERE TO SPAWN",
	TextSize = 23,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 401,
	LayoutOrder = 1,
	Parent = pickPanel,
})
make("TextLabel", {
	Size = UDim2.fromScale(1, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	Text = "Drive near a spawn point to unlock it. Pick one here or on the map.",
	TextSize = 16,
	TextWrapped = true,
	TextColor3 = C.Muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 401,
	LayoutOrder = 2,
	Parent = pickPanel,
})
local pickList = make("ScrollingFrame", {
	Size = UDim2.new(1, 0, 0, 260),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.fromScale(0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 4,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 401,
	LayoutOrder = 3,
	Parent = pickPanel,
})
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pickList })
local function panelButton(text: string, color: Color3, height: number, order: number): TextButton
	local b = make("TextButton", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = color,
		Font = Enum.Font.GothamBlack,
		Text = text,
		TextSize = 18,
		TextColor3 = Color3.new(1, 1, 1),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 401,
		LayoutOrder = order,
		Parent = pickPanel,
	})
	make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = b })
	return b
end
local spawnButton = panelButton("SPAWN", PICK_COLOR, 54, 4)
spawnButton.Name = "SpawnButton"
local backButton = panelButton("BACK", ROW_COLOR, 46, 5)
backButton.Name = "BackButton"

-- Short toast in the middle of the screen (new spawn unlocked, locked spawn tapped).
local toast = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.16),
	Size = UDim2.fromOffset(0, 36),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = C.Panel,
	BackgroundTransparency = 0.08,
	Font = Enum.Font.GothamBold,
	Text = "",
	TextSize = 16,
	TextColor3 = C.Text,
	Visible = false,
	ZIndex = 500,
	Parent = gui,
})
make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = toast })
make("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), Parent = toast })
make("UIStroke", { Color = PICK_COLOR, Transparency = 0.3, Thickness = 1.5, Parent = toast })
local toastUntil = 0
local function showToast(text: string)
	toast.Text = text
	toast.Visible = true
	toastUntil = os.clock() + 4
end
player:GetAttributeChangedSignal("SpawnUnlockedNow"):Connect(function()
	local name = player:GetAttribute("SpawnUnlockedNow")
	if type(name) == "string" then
		showToast(`NEW SPAWN UNLOCKED · {name}`)
	end
end)

------------------------------------------------------------------------------------------------
-- State

local buckets: { [string]: { Item } } = {}
local shownBuckets: { [string]: boolean } = {}
local fullBuilt = false
local zoom = 1
local pan = Vector2.zero -- full map: screen offset of the world canvas's top-left corner
local waypoint: Vector2? = nil
-- A delivery job's van (Abdur's Server/JobBoards sets the player's "AbdurJobTarget"): the
-- waypoint goes there and a click can't clear or move it until the job ends.
local jobTarget: Vector2? = nil

------------------------------------------------------------------------------------------------
-- GPS route to the waypoint (Abdur 2026-11-26: "make the map follow a route like a gps would on
-- google maps" + "a measurement of distance until you reach your pinged area within the game").
-- Abdur's Shared/MapRoute finds the shortest drive over MapPlan's roads. The route is drawn on
-- both maps under the blips and re-planned when you leave it; the distance still to drive shows
-- on the minimap pill, by the waypoint on the full map, and on a beacon standing at the spot.

local MapRoute = require(ReplicatedStorage.Abdur:WaitForChild("MapRoute"))
local RoutePlan = require(ReplicatedStorage.Abdur:WaitForChild("MapPlan"))
local STUDS_TO_M = 0.28
local ROUTE_OFF = 90 -- studs off the route before it is planned again
local routeGraph: MapRoute.Graph? = nil
local routePts: { MapRoute.Pt } = {} -- plan space (x, a): world X = x, world Z = -a
local routeFor: Vector2? = nil
local routeSeg = 1
local routeLeft = 0 -- studs still to drive
local nextRouteCheck = 0

local function distanceText(studs: number): string
	local metres = studs * STUDS_TO_M
	return if metres >= 1000 then string.format("%.1f km", metres / 1000) else string.format("%d m", metres)
end

local function drawRoute(canvas: Frame, scale: number, width: number)
	local layer = canvas:FindFirstChild("GpsRoute")
	if not layer then
		layer = make("Frame", {
			Name = "GpsRoute",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 40, -- over the roads (their ZIndex stays under 20)
			Parent = canvas,
		})
	end
	(layer :: Frame):ClearAllChildren()
	local last: Vector2? = nil
	for i, q in routePts do
		local p = Vector2.new(q[1], -q[2])
		if not last then
			last = p
		elseif (p - last).Magnitude >= 40 or i == #routePts then
			local from = last :: Vector2
			local d = p - from
			local mid = (p + from) / 2
			make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset((mid.X - B.x0) * scale, (mid.Y - B.z0) * scale),
				Size = UDim2.fromOffset(math.max((d.Magnitude + width) * scale, 2), math.max(width * scale, 2)),
				Rotation = math.deg(math.atan2(d.Y, d.X)),
				BackgroundColor3 = C.Waypoint,
				BorderSizePixel = 0,
				ZIndex = 41,
				Parent = layer,
			})
			last = p
		end
	end
end

local function redrawRoute()
	drawRoute(miniWorld, MINI_BASE, 90)
	drawRoute(fullWorld, FULL_BASE, 70)
end

-- Plans (or re-plans) the route when the waypoint changes or you drive off it, and keeps the
-- distance left up to date. `me` is your world (X, Z).
local function updateRoute(me: Vector2, now: number)
	if not waypoint then
		if #routePts > 0 then
			routePts = {}
			redrawRoute()
		end
		routeFor = nil
		return
	end
	local off = math.huge
	if #routePts > 1 then
		off, routeSeg = MapRoute.Progress(routePts, me.X, -me.Y)
	end
	if routeFor ~= waypoint or (off > ROUTE_OFF and now >= nextRouteCheck) then
		nextRouteCheck = now + 1
		if not routeGraph then
			local plan = RoutePlan.Get()
			routeGraph = MapRoute.Build(plan.roads, plan.junctions)
		end
		local target = waypoint :: Vector2
		local r = MapRoute.Find(routeGraph :: MapRoute.Graph, me.X, -me.Y, target.X, -target.Y)
		routePts = if r then r.points else { { me.X, -me.Y }, { target.X, -target.Y } }
		routeFor = waypoint
		routeSeg = 1
		redrawRoute()
	elseif not fullWorld:FindFirstChild("GpsRoute") or not miniWorld:FindFirstChild("GpsRoute") then
		redrawRoute() -- a map was (re)drawn and took the route layer with it
	end
	routeLeft = MapRoute.Remaining(routePts, routeSeg, me.X, -me.Y)
end

-- The beacon at the waypoint in the world: a tall light with the distance on it (local only).
local beacon = make("Part", {
	Name = "WaypointBeacon",
	Anchored = true,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
	CastShadow = false,
	Material = Enum.Material.Neon,
	Color = C.Waypoint,
	Transparency = 0.45,
	Size = Vector3.new(2.5, 300, 2.5),
})
local beaconLabel = make("BillboardGui", {
	Size = UDim2.fromOffset(170, 44),
	StudsOffsetWorldSpace = Vector3.new(0, -130, 0),
	AlwaysOnTop = true,
	LightInfluence = 0,
	Parent = beacon,
})
-- No backing pill (Abdur 2026-11-27: "remove gray bar in the pinged system"): white text with
-- the waypoint-coloured outline reads on its own.
local beaconText = make("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextColor3 = C.Text,
	Text = "",
	Parent = beaconLabel,
})
make("UIStroke", { Color = C.Waypoint, Thickness = 2, Parent = beaconText })
local beaconFor: Vector2? = nil

local function updateBeacon()
	if not waypoint then
		beacon.Parent = nil
		beaconFor = nil
		return
	end
	if beaconFor ~= waypoint then
		beaconFor = waypoint
		local w = waypoint :: Vector2
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { beacon, player.Character :: Instance }
		local hit = workspace:Raycast(Vector3.new(w.X, 1500, w.Y), Vector3.new(0, -3000, 0), params)
		local y = if hit then hit.Position.Y else Highway.Origin.Y
		beacon.CFrame = CFrame.new(w.X, y + 150, w.Y)
		beacon.Parent = workspace
	end
	-- It fades as you get there (Abdur 2026-12-24): up close it was a solid pillar over the van.
	local camera = workspace.CurrentCamera
	local gap = if camera then (camera.CFrame.Position - beacon.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	local near = math.clamp((gap.Magnitude - 110) / 340, 0, 1)
	beacon.Transparency = 1 - 0.5 * near
	beaconLabel.Enabled = gap.Magnitude > 150
	beaconText.Text = if waypoint == jobTarget
		then `▼  VAN  {distanceText(routeLeft)}`
		else `▼  {distanceText(routeLeft)}`
end

local function bucketKey(x: number, z: number): string
	return `{math.floor(x / BUCKET)},{math.floor(z / BUCKET)}`
end

-- A hidden piece still costs layout time every frame the map moves (7,500 of them were 16 ms a
-- frame, profiled 2026-12-23), so out-of-range pieces leave the tree and come back when needed.
local function showMini(item: Item, on: boolean)
	local frame = item.frame
	if frame.Visible ~= on then
		frame.Visible = on
	end
	local parent = if on then miniWorld else nil
	if frame.Parent ~= parent then
		frame.Parent = parent
	end
end

local function buildMini()
	table.clear(buckets)
	table.clear(shownBuckets)
	task.spawn(function()
		drawWorld(miniWorld, MINI_BASE, true, function(item)
			local key = bucketKey(item.at.X, item.at.Y)
			buckets[key] = buckets[key] or {}
			table.insert(buckets[key], item)
			item.frame.Visible = false
		end)
	end)
end

-- Minimap culling: only pieces in buckets near the player are considered; a piece shows when
-- it reaches into the circle and its overhang past the rim stays under the ring.
local function cullMini(at: Vector2, studsToPx: number)
	local radius = MINI_SIZE / 2
	local reach = (radius + OVERHANG) / studsToPx
	local span = math.ceil(reach / BUCKET) + 1
	local want: { [string]: boolean } = {}
	local bx, bz = math.floor(at.X / BUCKET), math.floor(at.Y / BUCKET)
	for dx = -span, span do
		for dz = -span, span do
			want[`{bx + dx},{bz + dz}`] = true
		end
	end
	for key in shownBuckets do
		if not want[key] then
			for _, item in buckets[key] or {} do
				showMini(item, false)
			end
			shownBuckets[key] = nil
		end
	end
	for key in want do
		shownBuckets[key] = true
		for _, item in buckets[key] or {} do
			local d = (item.at - at).Magnitude * studsToPx
			local h = item.half * studsToPx
			showMini(item, d - h < radius and d + h < radius + OVERHANG)
		end
	end
end

local function viewSize(): Vector2
	local v = full.AbsoluteSize
	if v.X < 200 or v.Y < 200 then
		local camera = workspace.CurrentCamera
		v = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		if v.X < 200 or v.Y < 200 then
			v = Vector2.new(1280, 720)
		end
	end
	return v
end

-- Full map: world point -> screen point, and back.
local function toScreen(p: Vector2): Vector2
	return pan + (p - Vector2.new(B.x0, B.z0)) * FULL_BASE * zoom
end
local function toWorld(s: Vector2): Vector2
	return (s - pan) / (FULL_BASE * zoom) + Vector2.new(B.x0, B.z0)
end

local function applyFull()
	fullScale.Scale = zoom
	fullWorld.Position = UDim2.fromOffset(pan.X, pan.Y)
end

local function fitAll()
	local v = viewSize()
	zoom = math.min(v.X * 0.92 / (SPAN.X * FULL_BASE), v.Y * 0.92 / (SPAN.Y * FULL_BASE))
	local size = SPAN * FULL_BASE * zoom
	pan = (v - size) / 2
	applyFull()
end

local function focusPosition(): Vector3?
	local car = Contract.GetPlayerCar(player)
	if car and car.PrimaryPart then
		return car.PrimaryPart.Position
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function centreOn(p: Vector2, newZoom: number?)
	zoom = newZoom or zoom
	local v = viewSize()
	pan = v / 2 - (p - Vector2.new(B.x0, B.z0)) * FULL_BASE * zoom
	applyFull()
end

local function zoomAt(factor: number, screen: Vector2)
	local before = toWorld(screen)
	zoom = math.clamp(zoom * factor, 0.35, 8)
	pan = screen - (before - Vector2.new(B.x0, B.z0)) * FULL_BASE * zoom
	applyFull()
end

-- Spawn picker state (panel above).
local picking = false
local pickSel: string? = nil
local lastPick: string? = nil -- the last spawn picked this session (preselected next time)
local unlocked: { [string]: boolean } = {}
local finishPick: (id: string) -> ()

-- Key and picker scale to the screen height so they fit on phones; the picker's list takes
-- what's left under its title and above its buttons.
local function placePanels()
	local v = viewSize()
	-- Below Roblox's top bar (this ScreenGui ignores the inset, so the bar's buttons would cover
	-- the panels' titles).
	local top = GuiService:GetGuiInset().Y + 8
	local s = math.clamp((v.Y - top) / 760, 0.6, 1)
	legendScale.Scale = s
	pickScale.Scale = s
	legend.Position = UDim2.fromOffset(20, top)
	pickPanel.Position = UDim2.fromOffset(20, top)
	pickList.Size = UDim2.new(1, 0, 0, math.clamp((v.Y - top) / s - 300, 90, 440))
end
full:GetPropertyChangedSignal("AbsoluteSize"):Connect(placePanels)

local function setFull(on: boolean)
	if not on and picking then
		finishPick("") -- closing the map while picking = BACK (finishPick closes it)
		return
	end
	if on then
		placePanels()
	end
	if on and not collected then
		if not collect() then
			return
		end
		buildMini()
	end
	if on and not fullBuilt then
		drawWorld(fullWorld, FULL_BASE, false)
		fullBuilt = true
	end
	if on then
		gatherHotspots()
		local p = focusPosition()
		fitAll()
		if p then
			centreOn(flat(p), math.max(zoom, 1.6))
		end
	end
	full.Visible = on
	-- Over every other HUD while open (Abdur's buttons sit at DisplayOrder 5+).
	gui.DisplayOrder = if on then 60 else 3
end

local function refreshPick()
	for _, row in pickList:GetChildren() do
		if row:IsA("TextButton") then
			local sel = row:GetAttribute("SpawnId") == pickSel
			row.BackgroundColor3 = if sel then Color3.fromRGB(36, 92, 58) else ROW_COLOR
		end
	end
	local p = pickSel and SpawnPoints.Find(pickSel)
	spawnButton.Text = if p then `SPAWN · {string.upper(p.name)}` else "SPAWN"
	spawnButton.AutoButtonColor = p ~= nil
	spawnButton.BackgroundColor3 = if p then PICK_COLOR else LOCKED_COLOR
end

local function selectSpawn(id: string, centre: boolean)
	local p = SpawnPoints.Find(id)
	if not p then
		return
	end
	if centre then
		centreOn(flat(p.at), math.max(zoom, 1.2))
	end
	if unlocked[id] then
		pickSel = id
		refreshPick()
	else
		showToast(`{p.name}: drive near it to unlock this spawn`)
	end
end

local function buildPickRows()
	for _, child in pickList:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	for i, p in SpawnPoints.List() do
		local open = unlocked[p.id] == true
		local row = make("TextButton", {
			Size = UDim2.new(1, -12, 0, 46), -- clear of the scroll bar
			BackgroundColor3 = ROW_COLOR,
			AutoButtonColor = open,
			Text = "",
			LayoutOrder = i,
			ZIndex = 402,
			Parent = pickList,
		})
		row.Name = `Row_{p.id}`
		row:SetAttribute("SpawnId", p.id)
		make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = row })
		local dot = blip(row, if open then OPEN_COLOR else LOCKED_COLOR, if open then "S" else "", 22, 403)
		dot.Position = UDim2.new(0, 22, 0.5, 0)
		make("TextLabel", {
			Position = UDim2.fromOffset(44, 0),
			Size = UDim2.new(1, -184, 1, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			Text = p.name,
			TextSize = 17,
			TextColor3 = if open then C.Text else C.Muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 403,
			Parent = row,
		})
		make("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 0),
			Size = UDim2.new(0, 130, 1, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			Text = if open then "OPEN" else "explore to unlock",
			TextSize = 14,
			TextColor3 = if open then PICK_COLOR else C.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 403,
			Parent = row,
		})
		row.Activated:Connect(function()
			selectSpawn(p.id, true)
		end)
	end
	refreshPick()
end

local function openPicker()
	if picking then
		return
	end
	setFull(true)
	if not full.Visible then
		return -- the map data hasn't arrived: Client/MainMenu goes on to the default lobby
	end
	picking = true
	legend.Visible = false
	unlocked = SpawnPoints.UnlockedFrom(player:GetAttribute(SpawnPoints.Attribute))
	local last = lastPick
	pickSel = if last and unlocked[last] then last else SpawnPoints.Default
	buildPickRows()
	fitAll()
	pickPanel.Visible = true
	closeButton.Text = "BACK"
	player:SetAttribute("SpawnPickerOpen", true)
end

finishPick = function(id: string)
	if not picking then
		return
	end
	picking = false
	if id ~= "" then
		lastPick = id
	end
	pickPanel.Visible = false
	legend.Visible = true
	closeButton.Text = "CLOSE  [M]"
	setFull(false)
	player:SetAttribute("SpawnPickerOpen", nil)
	player:SetAttribute("SpawnPicked", id)
	player:SetAttribute("SpawnPick", nil)
end

spawnButton.Activated:Connect(function()
	if pickSel and unlocked[pickSel] then
		finishPick(pickSel)
	end
end)
backButton.Activated:Connect(function()
	finishPick("")
end)
player:GetAttributeChangedSignal("SpawnPick"):Connect(function()
	if player:GetAttribute("SpawnPick") then
		openPicker()
	elseif picking then
		finishPick("")
	end
end)

miniButton.Activated:Connect(function()
	setFull(true)
end)
closeButton.Activated:Connect(function()
	setFull(false)
end)
zoomIn.Activated:Connect(function()
	zoomAt(1.4, viewSize() / 2)
end)
zoomOut.Activated:Connect(function()
	zoomAt(1 / 1.4, viewSize() / 2)
end)
centreButton.Activated:Connect(function()
	local p = focusPosition()
	if p then
		centreOn(flat(p))
	end
end)

-- Drag to pan, wheel to zoom, a click (no drag) drops or clears the waypoint.
-- Input positions start below the top bar, but this ScreenGui ignores the inset: add it back,
-- or the waypoint lands one top-bar height above the cursor (Abdur 2026-11-26: "the ping goes
-- above the cursor instead of on it").
local function screenAt(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
end
local dragFrom: Vector2? = nil
local panFrom = Vector2.zero
local dragged = false
full.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragFrom = screenAt(input)
		panFrom = pan
		dragged = false
	end
end)
full.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		zoomAt(if input.Position.Z > 0 then 1.25 else 0.8, screenAt(input))
	elseif
		dragFrom
		and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
	then
		local now = screenAt(input)
		if (now - dragFrom).Magnitude > 6 then
			dragged = true
		end
		if dragged then
			pan = panFrom + (now - dragFrom)
			applyFull()
		end
	end
end)
full.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		-- picking: taps choose spawns instead; on a delivery the van stays the waypoint
		if dragFrom and not dragged and not picking and not jobTarget then
			local at = toWorld(screenAt(input))
			if waypoint and (toScreen(waypoint) - screenAt(input)).Magnitude < 18 then
				waypoint = nil
			else
				waypoint = at
			end
		end
		dragFrom = nil
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.M then
		setFull(not full.Visible)
	elseif full.Visible and input.KeyCode == Enum.KeyCode.Escape then
		setFull(false)
	elseif full.Visible and input.KeyCode == Enum.KeyCode.F then
		fitAll()
	elseif full.Visible and input.KeyCode == Enum.KeyCode.C then
		local p = focusPosition()
		if p then
			centreOn(flat(p))
		end
	end
end)

if RunService:IsStudio() then
	-- DevMap = true opens, false closes, "fit" opens it zoomed out to the whole rectangle.
	player:GetAttributeChangedSignal("DevMap"):Connect(function()
		local v = player:GetAttribute("DevMap")
		setFull(v == true or v == "fit")
		if v == "fit" and full.Visible then
			fitAll()
		end
	end)
end

------------------------------------------------------------------------------------------------
-- Blip pools

type Pool = { parent: Instance, make: () -> Frame, items: { Frame }, used: number }
local function pool(parent: Instance, maker: () -> Frame): Pool
	return { parent = parent, make = maker, items = {}, used = 0 }
end
local function take(p: Pool): Frame
	p.used += 1
	local f = p.items[p.used]
	if not f then
		f = p.make()
		p.items[p.used] = f
	end
	f.Visible = true
	return f
end
local function finish(p: Pool)
	for i = p.used + 1, #p.items do
		p.items[i].Visible = false
	end
	p.used = 0
end

local function playerColor(userId: number): Color3
	return Color3.fromHSV((userId * 0.618034) % 1, 0.65, 1)
end

local function withTag(parent: Instance, color: Color3, size: number, z: number): Frame
	local f = blip(parent, color, "", size, z)
	local t = tag(f, "", z + 2)
	t.Name = "Tag"
	t.Position = UDim2.new(0.5, 0, 0, -2)
	return f
end

local function zoneDisc(parent: Instance, color: Color3, z: number): () -> Frame
	return function()
		local f = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = z,
			Parent = parent,
		})
		make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
		return f
	end
end
local miniZoneRims = pool(miniZone, zoneDisc(miniZone, ZONE_RIM, 1))
local miniZoneFills = pool(miniZone, zoneDisc(miniZone, ZONE_FILL, 2))
local fullZoneRims = pool(fullZone, zoneDisc(fullZone, ZONE_RIM, 1))
local fullZoneFills = pool(fullZone, zoneDisc(fullZone, ZONE_FILL, 2))
local function placeZone(rims: Pool, fills: Pool, at: Vector2, radius: number)
	local rim, fill = take(rims), take(fills)
	local where = UDim2.fromOffset(at.X, at.Y)
	rim.Position, fill.Position = where, where
	rim.Size = UDim2.fromOffset(radius * 2, radius * 2)
	fill.Size = UDim2.fromOffset(radius * 2 - 4, radius * 2 - 4)
end

local miniPolice = pool(miniBlips, function()
	return blip(miniBlips, C.Police1, "", 10, 60, true)
end)
local miniHeli = pool(miniBlips, function()
	return blip(miniBlips, C.Police2, "H", 16, 60)
end)
local miniPlayers = pool(miniBlips, function()
	return withTag(miniBlips, Color3.new(1, 1, 1), 12, 62)
end)
local miniSpots = pool(miniBlips, function()
	return blip(miniBlips, Color3.new(1, 1, 1), "", 16, 58)
end)
local miniWaypoint = blip(miniBlips, C.Waypoint, "", 12, 70, true)
miniWaypoint.Rotation = 45
local function trapPool(kind: string): Pool
	return pool(miniBlips, function()
		local icon = HudDock.TrapIcon(kind, 16)
		HudDock.SetIconZ(icon, if kind == "Spikes" then 66 else 64) -- spikes over roadblocks
		icon.Parent = miniBlips
		return icon
	end)
end
local miniTraps = { Spikes = trapPool("Spikes"), Roadblock = trapPool("Roadblock") }

local fullPolice = pool(fullOverlay, function()
	return blip(fullOverlay, C.Police1, "", 11, 330, true)
end)
local fullHeli = pool(fullOverlay, function()
	return blip(fullOverlay, C.Police2, "H", 18, 330)
end)
local fullPlayers = pool(fullOverlay, function()
	return withTag(fullOverlay, Color3.new(1, 1, 1), 14, 340)
end)
local fullSpots = pool(fullOverlay, function()
	local f = blip(fullOverlay, Color3.new(1, 1, 1), "", 20, 320)
	local t = tag(f, "", 322)
	t.Name = "Tag"
	t.Position = UDim2.new(0.5, 0, 0, -2)
	return f
end)
local fullLabels = pool(fullOverlay, function()
	local l = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(220, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.Text,
		TextTransparency = 0.1,
		TextStrokeTransparency = 0.2,
		ZIndex = 310,
		Parent = fullOverlay,
	})
	return l :: any
end)
local fullYou = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(30, 30),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "▲",
	TextSize = 28,
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeTransparency = 0,
	ZIndex = 360,
	Parent = fullOverlay,
})
local fullWaypoint = blip(fullOverlay, C.Waypoint, "", 16, 350, true)
fullWaypoint.Rotation = 45
local fullRouteInfo = make("TextLabel", { -- distance along the route, over the waypoint
	AnchorPoint = Vector2.new(0.5, 1),
	Size = UDim2.fromOffset(0, 20),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = C.Panel,
	BackgroundTransparency = 0.15,
	Font = Enum.Font.GothamBold,
	Text = "",
	TextSize = 13,
	TextColor3 = C.Text,
	Visible = false,
	ZIndex = 352,
	Parent = fullOverlay,
})
make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = fullRouteInfo })
make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = fullRouteInfo })

local function setTag(f: Frame, text: string, size: number?): TextLabel?
	local t = f:FindFirstChild("Tag")
	if t and t:IsA("TextLabel") then
		t.Text = text
		t.Visible = text ~= ""
		if size and t.TextSize ~= size then
			t.TextSize = size
			t.Size = UDim2.fromOffset(0, size + 6)
		end
		return t
	end
	return nil
end

-- Spawn picker markers: a blip with a big invisible button over it.
local fullSpawns = pool(fullOverlay, function()
	local f = blip(fullOverlay, OPEN_COLOR, "S", 26, 370)
	local t = tag(f, "", 372)
	t.Name = "Tag"
	t.Position = UDim2.new(0.5, 0, 0, -3)
	local hit = make("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(44, 44),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 375,
		Parent = f,
	})
	hit.Activated:Connect(function()
		local id = f:GetAttribute("SpawnId")
		if type(id) == "string" then
			selectSpawn(id, false)
		end
	end)
	return f
end)

------------------------------------------------------------------------------------------------
-- Full-map label layout (Abdur 2026-11-27: "make it easy to see instead of the words being
-- crumbed up"). Every name offered in a frame is placed greedily by priority - spawn picks,
-- then player names, then district names, then hotspot names - and any label that would
-- overlap one already placed (or the key / picker panels) is hidden for that frame. Zooming in
-- spreads the blips apart, so more names fit; what shows at each zoom is also capped below.

local TextService = game:GetService("TextService")
local widthCache: { [string]: number } = {}
local function textWidth(text: string, size: number, font: Enum.Font): number
	local key = `{size}|{font.Name}|{text}`
	local w = widthCache[key]
	if not w then
		w = TextService:GetTextSize(text, size, font, Vector2.new(4000, 400)).X
		widthCache[key] = w
	end
	return w :: number
end

type Box = { x0: number, y0: number, x1: number, y1: number }
type Offer = { label: GuiObject, prio: number, order: number, box: Box }
local offers: { Offer } = {}
local function offer(label: GuiObject, prio: number, cx: number, cy: number, w: number, h: number)
	table.insert(offers, {
		label = label,
		prio = prio,
		order = #offers,
		box = { x0 = cx - w / 2, y0 = cy - h / 2, x1 = cx + w / 2, y1 = cy + h / 2 },
	})
end
-- A blip's tag pill, anchored on the blip's top edge at screen point `q`.
local function offerTag(t: TextLabel?, prio: number, q: Vector2, blipSize: number)
	if not t or t.Text == "" then
		return
	end
	local h = t.TextSize + 6
	offer(t, prio, q.X, q.Y - blipSize / 2 - 2 - h / 2, textWidth(t.Text, t.TextSize, t.Font) + 14, h)
end
local function overlaps(a: Box, b: Box): boolean
	return a.x0 < b.x1 + 4 and a.x1 > b.x0 - 4 and a.y0 < b.y1 + 2 and a.y1 > b.y0 - 2
end
local function layoutLabels(view: Vector2)
	table.sort(offers, function(a, b)
		if a.prio ~= b.prio then
			return a.prio < b.prio
		end
		return a.order < b.order
	end)
	local placed: { Box } = {}
	local origin = full.AbsolutePosition
	for _, panel in { legend, pickPanel, zoomBox, closeButton } :: { GuiObject } do
		if panel.Visible then
			local p, s = panel.AbsolutePosition - origin, panel.AbsoluteSize
			table.insert(placed, { x0 = p.X, y0 = p.Y, x1 = p.X + s.X, y1 = p.Y + s.Y })
		end
	end
	for _, o in offers do
		local b = o.box
		local ok = b.x1 > 0 and b.y1 > 0 and b.x0 < view.X and b.y0 < view.Y
		if ok then
			for _, other in placed do
				if overlaps(b, other) then
					ok = false
					break
				end
			end
		end
		o.label.Visible = ok
		if ok then
			table.insert(placed, b)
		end
	end
	table.clear(offers)
end

-- Hotspot names by zoom: the places you drive to first, then the rest, ramps last.
local KEY_SPOTS = { Safe = true, Garage = true, Tuning = true, Hideout = true }
local function spotNameShown(kind: string): boolean
	if picking then
		return false -- the picker's own markers carry the names
	elseif kind == "Ramp" then
		return zoom >= 2.2
	elseif KEY_SPOTS[kind] then
		return zoom >= 0.7
	end
	return zoom >= 1.3
end
local function spotTextSize(): number
	return math.clamp(math.floor(10 + 2 * zoom), 12, 16)
end

------------------------------------------------------------------------------------------------
-- Per-frame update

local nextTry, nextCull, nextSpots = 0, 0, 0
local miniZoom = 1
local shownRange = 0 -- the police range as drawn (eases to the real one)
local miniDrawn = { x = 1e9, y = 1e9, turn = 1e9, zoom = 0 } -- what the minimap last showed

RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	if not collected then
		miniHolder.Visible = false
		if now >= nextTry then
			nextTry = now + 3 -- the network data replicates in after the world builds
			if collect() then
				buildMini()
				gatherHotspots()
			end
		end
		return
	end
	if now >= nextSpots then
		nextSpots = now + 10
		gatherHotspots()
	end
	if toast.Visible and now > toastUntil then
		toast.Visible = false
	end
	local focus = focusPosition() or (if picking then Vector3.zero else nil)
	local hidden = player:GetAttribute("InMenu")
		or player:GetAttribute("DeathCameraActive")
		or player:GetAttribute("InTuning")
		or player:GetAttribute("AbdurPanelOpen") -- a big panel is up (Abdur's UiKit)
	miniHolder.Visible = not full.Visible and focus ~= nil and not hidden
	if not focus or (hidden and not full.Visible) then -- nothing on screen: nothing to work out
		return
	end
	local me = flat(focus)
	local flash = math.floor(now * 4) % 2 == 0

	-- Camera heading: the minimap turns so the view direction points up.
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
	local yaw = math.atan2(look.X, -look.Z)
	local cosY, sinY = math.cos(yaw), math.sin(yaw)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	local carLook = if body then body.CFrame.LookVector else look
	local carYaw = math.atan2(carLook.X, -carLook.Z)

	-- Minimap zooms out with speed.
	local speed = if body then body.AssemblyLinearVelocity.Magnitude else 0
	local target = math.clamp(1.15 - speed / 260, 0.5, 1.15)
	-- Wanted: zoom in until the police range is about half the map, so its edge is easy to read.
	local policeRange = tonumber(player:GetAttribute("AbdurPoliceRange")) or 0
	if policeRange > 0 then
		target = math.clamp(MINI_SIZE * 0.26 / (policeRange * MINI_BASE), 1.15, 2.8)
		shownRange = if shownRange > 0
			then shownRange + (policeRange - shownRange) * math.min(dt * 3, 1)
			else policeRange
	else
		shownRange = 0
	end
	miniZoom += (target - miniZoom) * math.min(dt * 2, 1)
	local s = MINI_BASE * miniZoom
	local rel = (me - Vector2.new(B.x0, B.z0)) * s
	-- Every write lays the whole map out again: only when it would move by something you can see.
	local turn = math.deg(yaw)
	if
		math.abs(rel.X - miniDrawn.x) + math.abs(rel.Y - miniDrawn.y) > 0.25
		or math.abs(turn - miniDrawn.turn) > 0.3
		or math.abs(miniZoom - miniDrawn.zoom) > 0.002
	then
		miniDrawn.x, miniDrawn.y, miniDrawn.turn, miniDrawn.zoom = rel.X, rel.Y, turn, miniZoom
		miniScale.Scale = miniZoom
		miniWorld.Position = UDim2.fromOffset(-rel.X, -rel.Y)
		miniRot.Rotation = -turn
	end
	miniYou.Rotation = math.deg(carYaw - yaw)
	local half = MINI_SIZE / 2
	local northAngle = -yaw -- screen direction of world north
	local northR = half + BEZEL / 2 -- sits on the bezel
	miniNorth.Position = UDim2.fromOffset(half + math.sin(northAngle) * northR, half - math.cos(northAngle) * northR)
	if now >= nextCull then
		nextCull = now + 0.15
		cullMini(me, s)
	end
	-- Wanted: the thin rim fades red <-> blue and a soft glow pulses outside the bezel,
	-- stronger with more stars.
	local stars = tonumber(player:GetAttribute("AbdurWanted")) or 0
	if stars > 0 then
		local mix = 0.5 + 0.5 * math.sin(now * math.pi * 2.4)
		local siren = C.Police1:Lerp(C.Police2, mix)
		local strength = math.clamp(stars / 7, 0.3, 1)
		miniRimStroke.Color = siren
		miniRimStroke.Transparency = 0.05
		miniGlowStroke.Color = siren
		miniGlowStroke.Transparency = 1 - strength * (0.35 + 0.35 * (0.5 + 0.5 * math.sin(now * math.pi * 3)))
	else
		miniRimStroke.Color = Color3.new(1, 1, 1)
		miniRimStroke.Transparency = 0.75
		miniGlowStroke.Transparency = 1
	end

	-- World offset -> minimap pixel (rotated so the view direction is up).
	local function miniAt(p: Vector2): (Vector2, number)
		local d = (p - me) * s
		local v = Vector2.new(d.X * cosY + d.Y * sinY, -d.X * sinY + d.Y * cosY)
		return Vector2.new(half, half) + v, v.Magnitude
	end
	local edge = half - 10

	-- Police cars and helicopters.
	for _, police in CollectionService:GetTagged("PoliceCar") do
		if police:IsA("Model") then
			local p, r = miniAt(flat(police:GetPivot().Position))
			if r < edge then
				local f = take(miniPolice)
				f.Position = UDim2.fromOffset(p.X, p.Y)
				f.BackgroundColor3 = if flash then C.Police1 else C.Police2
			end
			if full.Visible then
				local q = toScreen(flat(police:GetPivot().Position))
				local g = take(fullPolice)
				g.Position = UDim2.fromOffset(q.X, q.Y)
				g.BackgroundColor3 = if flash then C.Police1 else C.Police2
			end
		end
	end
	for _, heli in CollectionService:GetTagged("PoliceHelicopter") do
		if heli:IsA("Model") then
			local p, r = miniAt(flat(heli:GetPivot().Position))
			if r < edge then
				local f = take(miniHeli)
				f.Position = UDim2.fromOffset(p.X, p.Y)
				f.BackgroundColor3 = if flash then C.Police2 else C.Police1
			end
			if full.Visible then
				local q = toScreen(flat(heli:GetPivot().Position))
				local g = take(fullHeli)
				g.Position = UDim2.fromOffset(q.X, q.Y)
				g.BackgroundColor3 = if flash then C.Police2 else C.Police1
			end
		end
	end
	-- The police range round every unit hunting this player.
	local zones = 0
	if shownRange > 0 then
		for _, kind in { "PoliceCar", "PoliceHelicopter" } do
			for _, unit in CollectionService:GetTagged(kind) do
				if unit:IsA("Model") and unit:GetAttribute("Hunting") == player.UserId then
					zones += 1
					local at = flat(unit:GetPivot().Position)
					placeZone(miniZoneRims, miniZoneFills, (miniAt(at)), shownRange * s)
					if full.Visible then
						placeZone(fullZoneRims, fullZoneFills, toScreen(at), shownRange * FULL_BASE * zoom)
					end
				end
			end
		end
	end
	miniZone.Visible = zones > 0
	fullZone.Visible = zones > 0 and full.Visible
	finish(miniZoneRims)
	finish(miniZoneFills)
	finish(fullZoneRims)
	finish(fullZoneFills)
	finish(miniPolice)
	finish(miniHeli)
	finish(fullPolice)
	finish(fullHeli)

	-- Other players: a coloured blip with their name (held on the rim of the minimap). Far-away
	-- characters aren't streamed in, so fall back on the position Abdur's server publishes every
	-- second (player attribute "AbdurMapPos"; Abdur 2026-11-26: "show other players on the map").
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local published = other:GetAttribute("AbdurMapPos")
			local pos = if root and root:IsA("BasePart")
				then root.Position
				elseif typeof(published) == "Vector3" then published
				else nil
			if pos then
				local at = flat(pos)
				local color = playerColor(other.UserId)
				local p, r = miniAt(at)
				if r > edge then
					p = Vector2.new(half, half) + (p - Vector2.new(half, half)).Unit * edge
				end
				local f = take(miniPlayers)
				f.Position = UDim2.fromOffset(p.X, p.Y)
				f.BackgroundColor3 = color
				setTag(f, if r > edge then "" else other.DisplayName)
				if full.Visible then
					local q = toScreen(at)
					local g = take(fullPlayers)
					g.Position = UDim2.fromOffset(q.X, q.Y)
					g.BackgroundColor3 = color
					offerTag(setTag(g, other.DisplayName, 14), 1, q, 14)
				end
			end
		end
	end
	finish(miniPlayers)
	finish(fullPlayers)

	-- Hotspots.
	for _, h in hotspots do
		local st = HOTSPOT_STYLE[h.kind]
		local p, r = miniAt(h.at)
		if r < edge then
			local f = take(miniSpots)
			f.Position = UDim2.fromOffset(p.X, p.Y)
			f.BackgroundColor3 = st.color
			local g = f:FindFirstChild("Glyph")
			if not g then
				g = make("TextLabel", {
					Name = "Glyph",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.GothamBlack,
					TextSize = 10,
					TextColor3 = Color3.new(1, 1, 1),
					ZIndex = 59,
					Parent = f,
				})
			end
			(g :: TextLabel).Text = st.glyph
		end
		if full.Visible then
			local q = toScreen(h.at)
			local f = take(fullSpots)
			f.Position = UDim2.fromOffset(q.X, q.Y)
			f.BackgroundColor3 = st.color
			local g = f:FindFirstChild("Glyph")
			if not g then
				g = make("TextLabel", {
					Name = "Glyph",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.GothamBlack,
					TextSize = 12,
					TextColor3 = Color3.new(1, 1, 1),
					ZIndex = 321,
					Parent = f,
				})
			end
			(g :: TextLabel).Text = st.glyph
			offerTag(setTag(f, if spotNameShown(h.kind) then h.name else "", spotTextSize()), 3, q, 20)
		end
	end
	finish(miniSpots)
	finish(fullSpots)

	-- Police traps (Abdur's spike strips and roadblocks): one badge per trap, blinking.
	local police = workspace:FindFirstChild("Abdur")
	police = police and police:FindFirstChild("Police")
	-- A roadblock is many models across the lanes: one badge per kind within 120 studs.
	local placed: { [string]: { Vector2 } } = { Spikes = {}, Roadblock = {} }
	if police then
		for _, model in police:GetChildren() do
			if not model:IsA("Model") then
				continue
			end
			local kind = if model:GetAttribute(AbdurNames.Attributes.SpikeStrip)
				then "Spikes"
				elseif model:GetAttribute(AbdurNames.Attributes.Roadblock) then "Roadblock"
				else nil
			if not kind then
				continue
			end
			local at = flat(model:GetPivot().Position)
			local same = false
			for _, other in placed[kind] do
				if (other - at).Magnitude < 120 then
					same = true
					break
				end
			end
			if same then
				continue
			end
			table.insert(placed[kind], at)
			local p, r = miniAt(at)
			if r < edge then
				local f = take(miniTraps[kind])
				f.Position = UDim2.fromOffset(p.X, p.Y)
				f.BackgroundTransparency = if flash then 0 else 0.35
			end
		end
	end
	finish(miniTraps.Spikes)
	finish(miniTraps.Roadblock)

	-- Waypoint: on the circle, or held on its rim with the distance (along the GPS route) under
	-- the minimap.
	local job = player:GetAttribute("AbdurJobTarget")
	if typeof(job) == "Vector3" then
		local t = Vector2.new(job.X, job.Z)
		if jobTarget ~= t then
			jobTarget = t
			waypoint = t
		end
	elseif jobTarget then
		if waypoint == jobTarget then
			waypoint = nil -- delivered, cancelled or failed
		end
		jobTarget = nil
	end
	if waypoint and waypoint ~= jobTarget and (waypoint - me).Magnitude < 60 then
		waypoint = nil -- arrived
	end
	updateRoute(me, now)
	updateBeacon()
	if waypoint then
		local p, r = miniAt(waypoint)
		if r > edge then
			p = Vector2.new(half, half) + (p - Vector2.new(half, half)).Unit * edge
		end
		miniWaypoint.Visible = true
		miniWaypoint.Position = UDim2.fromOffset(p.X, p.Y)
		miniInfo.Text = if waypoint ~= jobTarget
			then `Waypoint  {distanceText(routeLeft)}`
			elseif player:GetAttribute("AbdurJobHeld") then `Van  {distanceText(routeLeft)}  ·  lose the cops`
			else `Van  {distanceText(routeLeft)}`
		miniInfo.Visible = true
	else
		miniWaypoint.Visible = false
		miniInfo.Text = ""
		miniInfo.Visible = false
	end

	-- Full map: you, the waypoint and the district names.
	if full.Visible then
		local q = toScreen(me)
		fullYou.Visible = not picking -- in the menu "you" are in the showroom
		fullYou.Position = UDim2.fromOffset(q.X, q.Y)
		fullYou.Rotation = math.deg(carYaw)
		fullWaypoint.Visible = waypoint ~= nil and not picking
		fullRouteInfo.Visible = waypoint ~= nil and not picking
		if waypoint then
			local w = toScreen(waypoint)
			fullWaypoint.Position = UDim2.fromOffset(w.X, w.Y)
			fullRouteInfo.Position = UDim2.fromOffset(w.X, w.Y - 14)
			fullRouteInfo.Text = if waypoint == jobTarget
				then `Van · {player:GetAttribute("AbdurJobArea") or ""} · {distanceText(routeLeft)}`
				else distanceText(routeLeft)
		end
		-- Zoomed out, only the big names stay (the rest would pile up on each other).
		if not districtsBuilt then
			buildDistricts()
		end
		for _, d in DISTRICTS do
			if zoom < 0.9 and not MAJOR_NAMES[d[1]] then
				continue
			end
			local l = take(fullLabels) :: any
			local p = toScreen(d[2])
			local belt = d[1] == "THE BELTWAY"
			local size = math.max(12, math.floor((d[3] :: number) * math.clamp(zoom, 0.75, 1.8)))
			local w, h = textWidth(d[1], size, Enum.Font.GothamBlack) + 10, size + 6
			l.Position = UDim2.fromOffset(p.X, p.Y)
			l.Size = UDim2.fromOffset(w, h)
			l.Text = d[1]
			l.TextSize = size
			l.TextColor3 = if belt then C.Beltway else C.Text
			l.Rotation = if belt then -90 else 0
			if belt then
				w, h = h, w
			end
			offer(l, 2, p.X, p.Y, w, h)
		end
		finish(fullLabels)

		-- Spawn picker: every spawn point, open ones blue (the chosen one green and larger),
		-- locked ones grey with "explore to unlock".
		if picking then
			for _, sp in SpawnPoints.List() do
				local sq = toScreen(flat(sp.at))
				local m = take(fullSpawns)
				local open = unlocked[sp.id] == true
				local chosen = sp.id == pickSel
				m:SetAttribute("SpawnId", sp.id)
				m.Position = UDim2.fromOffset(sq.X, sq.Y)
				m.Size = UDim2.fromOffset(if chosen then 32 else 26, if chosen then 32 else 26)
				m.BackgroundColor3 = if chosen then PICK_COLOR elseif open then OPEN_COLOR else LOCKED_COLOR
				local glyph = m:FindFirstChild("Glyph")
				if glyph and glyph:IsA("TextLabel") then
					glyph.Text = if open then "S" else "?"
				end
				local t = setTag(m, if open then sp.name else `{sp.name} · explore to unlock`, 14)
				if t then
					t.TextColor3 = if open then C.Text else C.Muted
				end
				offerTag(t, if chosen then 0 else 1, sq, if chosen then 32 else 26)
			end
		end
		finish(fullSpawns)
		layoutLabels(viewSize())
	end
end)
