--!strict
-- Streets and farm lanes of Abdur's map (Shared/MapPlan), built at server start after the
-- freeways (Server/MapRebuild). Every street: asphalt (2 lanes each way), a double yellow centre
-- line, raised sidewalks with kerbs both sides, street lights, trees in the leafy zones; every
-- street-street junction: an asphalt pad, sidewalk corners, zebra crossings on each arm and a
-- street-name sign. Farm lanes: narrow asphalt with white edge lines and fence posts. Where a
-- street meets a freeway it stops at the freeway's edge (BuildInterchanges opened the barrier).
-- Streets never rebuild what the city already has (MapPlan `skip` ranges, junctions with only
-- city streets). Anything of the city's in the way (trees, props, lamp posts) is removed.
-- Workspace.Abdur.Streets, chunked into Models per 1,000-stud cell for streaming.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local JunctionShape = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("JunctionShape"))
local JunctionParts = require(script.Parent.JunctionParts)
local PropKit = require(script.Parent.PropKit)
local StreetSignals = require(script.Parent.StreetSignals)

local StreetBuilder = {}

local Y = 0.5 -- road surface (Highway.Origin.Y), same as the freeways
local KERB = 0.6 -- sidewalk height above the road
local CHUNK = 1000
local M = Enum.Material

-- the freeways' and the beltway's one road colour (Abdur 2026-12-26; tools/roblox/BuildInterchanges)
local ASPHALT = Color3.fromRGB(31, 30, 30)
local ASPHALT_VARIANT = "HighwayAsphalt"
local LANE_ASPHALT = ASPHALT
local SIDEWALK = Color3.fromRGB(178, 174, 166)
local WHITE = Color3.fromRGB(232, 232, 226)
local YELLOW = Color3.fromRGB(230, 180, 40)
local POLE = Color3.fromRGB(70, 72, 76)

type Pt = { number }

local chunks: { [string]: Model } = {}
local root: Folder
local partCount = 0
local lampHeads: { BasePart } = {}

local function chunkFor(x: number, a: number): Model
	local k = `{math.floor(x / CHUNK)}_{math.floor(a / CHUNK)}`
	local m = chunks[k]
	if not m then
		m = Instance.new("Model")
		m.Name = `Streets_{k}`
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		m.Parent = root
		chunks[k] = m
	end
	return m
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if material == Enum.Material.Asphalt then
		p.MaterialVariant = ASPHALT_VARIANT
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if not solid then
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
	end
	p.Parent = parent
	partCount += 1
	return p
end

-- World CFrame at (x, a) on the road, facing along (dx, da), raised by h.
local function frame(x: number, a: number, dx: number, da: number, h: number): CFrame
	local pos = Vector3.new(x, Y + h, -a)
	return CFrame.lookAt(pos, pos + Vector3.new(dx, 0, -da))
end

local function lamp(parent: Instance, cf: CFrame)
	-- cf: base of the pole, LookVector out over the road (Blender model if imported, else blocks)
	local head: BasePart? = PropKit.Lamp(parent, cf)
	if head then
		PropKit.MaybeBin(parent, cf)
	else
		part(parent, "LampPole", Vector3.new(0.8, 18, 0.8), cf * CFrame.new(0, 9, 0), POLE, M.Metal, true)
		head = part(parent, "LampHead", Vector3.new(1.6, 0.7, 6), cf * CFrame.new(0, 17.8, -3), POLE, M.SmoothPlastic)
	end
	assert(head, "lamp head")
	CollectionService:AddTag(head, "StreetLamp")
	table.insert(lampHeads, head)
end

local function tree(parent: Instance, pos: Vector3, scale: number)
	if PropKit.Tree(parent, pos, scale) then
		return
	end
	part(
		parent,
		"Trunk",
		Vector3.new(1.4, 9, 1.4) * scale,
		CFrame.new(pos + Vector3.new(0, 4.5 * scale, 0)),
		Color3.fromRGB(95, 70, 50),
		M.Wood,
		true
	)
	local crown = part(
		parent,
		"Leaves",
		Vector3.new(11, 9, 11) * scale,
		CFrame.new(pos + Vector3.new(0, 12 * scale, 0)),
		Color3.fromRGB(60 + math.random(0, 30), 110 + math.random(0, 30), 50),
		M.Grass
	)
	crown.Shape = Enum.PartType.Ball
end

local LEAFY = { Suburb = true, Downtown = true, Hood = false, Ghetto = false, Industrial = false }

-- One straight street piece from p to q (centre line), `w` = full width incl. sidewalks.
-- One straight street piece from p to q (centre line), `w` = full width incl. sidewalks.
-- t0 / t1: how far the sidewalks (and lights, trees) stop short of p / q (junction corners);
-- h: surface height offset (streets sit a hair under the freeways so they can run beneath a
-- freeway's edge without flicker; the curved town boulevard a hair under the straight streets).
-- Is (world) `pos` clear of every road but the street's own (index `own`)? For lamps, trees and
-- signs, which once stood in a neighbouring road's lanes (map fix 2026-11-18).
local function offOtherRoads(pos: Vector3, own: number?): boolean
	return MapPlan.RoadClearance(pos.X, -pos.Z, 40, own) > 1.5
end

-- Is plan point (x, a) within `pad` of a freeway's surface? Kerbs (sidewalks, corners) must never
-- stand on a freeway: they stood 0.6 proud on the inner ring and the apex radials (2026-11-18).
-- Distance from plan point (x, a) to a road's centre line.
local function lineDist(road: any, x: number, a: number): number
	local best = math.huge
	local line = road.line
	for k = 1, #line - 1 do
		local p, q = line[k], line[k + 1]
		local dx, da = q[1] - p[1], q[2] - p[2]
		local t = math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / math.max(dx * dx + da * da, 1e-9), 0, 1)
		best = math.min(best, math.sqrt((p[1] + dx * t - x) ^ 2 + (p[2] + da * t - a) ^ 2))
	end
	return best
end
StreetBuilder.LineDist = lineDist

local function nearFreeway(x: number, a: number, pad: number): boolean
	return MapPlan.FreewayClearance(x, a, pad + 40) < pad -- (pad: from the kerb's centre line; the reach
	-- counts from the freeway's centre line, so it must cover its half width too)
end

-- A street's painted line, `lat` off its centre: it stops at a freeway's edge instead of running
-- across the freeway's lanes (Abdur 2026-12-26), and likewise at the edge of each road in `over`
-- (the through road of an angled street join), so two sets of lines never cross.
local function streetLine(
	m: Instance,
	name: string,
	cf: CFrame,
	lat: number,
	width: number,
	len: number,
	color: Color3,
	over: { any }?,
	l0: number?, -- lines start this far in from p / q (the stop lines)
	l1: number?
)
	local z0, z1 = -len / 2 + (l1 or 0), len / 2 - (l0 or 0)
	local function onFreeway(z: number): boolean
		local pos = (cf * CFrame.new(lat, 0, z)).Position
		for _, o in over or {} do
			local half = (if o.kind == "lane" then MapPlan.LaneRoad else MapPlan.StreetRoad) / 2
			if lineDist(o, pos.X, -pos.Z) < half + 0.5 then
				return true
			end
		end
		return MapPlan.FreewayClearance(pos.X, -pos.Z, 40) < 0.5
	end
	while z0 < z1 and onFreeway(z0) do
		z0 += 1
	end
	while z1 > z0 and onFreeway(z1) do
		z1 -= 1
	end
	if z1 - z0 > 1 then
		part(
			m,
			name,
			Vector3.new(width, 0.05, z1 - z0),
			cf * CFrame.new(lat, 0.03, (z0 + z1) / 2),
			color,
			M.SmoothPlastic
		)
	end
end

local function streetPiece(
	p: Pt,
	q: Pt,
	w: number,
	road: number,
	zone: string,
	t0: number,
	t1: number,
	h: number,
	own: number?,
	over: { any }?,
	l0: number?,
	l1: number?,
	walks: { [number]: { number } }?, -- per side (1 = right of p -> q): where its sidewalk starts / stops short
	lap: number? -- curved roads: 0 | 1, pieces overlap a little, every other one a hair lower
)
	local dx, da = q[1] - p[1], q[2] - p[2]
	local len = math.sqrt(dx * dx + da * da)
	if len < 1 then
		return
	end
	dx, da = dx / len, da / len
	local mx, ma = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
	local m = chunkFor(mx, ma)
	local cf = frame(mx, ma, dx, da, h)
	local asphalt =
		part(m, "Road", Vector3.new(road, 1, len + 0.4), cf * CFrame.new(0, -0.5, 0), ASPHALT, M.Asphalt, true)
	CollectionService:AddTag(asphalt, "Road")
	streetLine(m, "CentreLine", cf, -0.35, 0.3, len, YELLOW, over, l0, l1)
	streetLine(m, "CentreLine", cf, 0.35, 0.3, len, YELLOW, over, l0, l1)
	-- lane dividers: one long dashed-look strip per direction (single part, thin)
	for _, s in { -1, 1 } do
		streetLine(m, "LaneLine", cf, s * road / 4, 0.35, len, Color3.fromRGB(200, 200, 195), over, l0, l1)
	end
	local walk = (w - road) / 2
	local sl = len - t0 - t1
	local zc = (t1 - t0) / 2 -- p is at local z +len/2, q at -len/2
	if walk > 0 and (sl > 1 or walks) then
		local base = cf * CFrame.new(0, 0, zc)
		for _, s in { -1, 1 } do
			local off = s * (road / 2 + walk / 2)
			-- pull each end back off any freeway it runs onto (shallow meetings)
			local z0, z1 = -sl / 2, sl / 2
			if walks then -- (measured from the piece's own middle, base sits zc along)
				z0, z1 = -len / 2 + walks[s][2] - zc, len / 2 - walks[s][1] - zc
			end
			local function onFreeway(z: number): boolean
				local pos = (base * CFrame.new(off, 0, z)).Position
				-- (JunctionShape already ends it at the barrier)
				return nearFreeway(pos.X, -pos.Z, if walks then 3 else walk / 2 + 4)
			end
			while z0 < z1 and onFreeway(z0) do
				z0 += 4
			end
			while z1 > z0 and onFreeway(z1) do
				z1 -= 4
			end
			if z1 - z0 < 2 then
				continue
			end
			local drop = 0
			if lap then -- no wedge of grass between two slabs on the outside of a curve
				z0, z1, drop = z0 - 1.2, z1 + 1.2, 0.02 + 0.02 * lap
			end
			local sw = part(
				m,
				"Sidewalk",
				Vector3.new(walk, 1 + KERB, z1 - z0),
				base * CFrame.new(off, KERB / 2 - 0.5 - drop, (z0 + z1) / 2),
				SIDEWALK,
				M.Pavement,
				true
			)
			sw.CanQuery = true
			-- An invisible ramp up the sidewalk's back from the grass, so no patch of grass
			-- fenced by kerbs can trap a car (Abdur 2026-11-19). Not where the back meets
			-- another road.
			local depth = 6
			local lat = s * (road / 2 + walk + depth / 2)
			local function onRoad(z: number): boolean
				return not offOtherRoads((base * CFrame.new(lat, 0, z)).Position, own)
			end
			local r0, r1 = z0, z1
			while r0 < r1 and onRoad(r0) do
				r0 += 4
			end
			while r1 > r0 and onRoad(r1) do
				r1 -= 4
			end
			if r1 - r0 > 4 then
				local top = base.Position.Y + KERB
				local bottom = 0.3 -- just under the grass (MapRebuild lifts it to 0.34)
				local ramp = Instance.new("WedgePart")
				ramp.Name = "KerbRamp"
				ramp.Anchored = true
				ramp.CanTouch = false
				ramp.CastShadow = false
				ramp.Transparency = 1
				ramp.Size = Vector3.new(r1 - r0, top - bottom, depth)
				-- the wedge's high side (+Z) faces the sidewalk
				ramp.CFrame = base
					* CFrame.new(lat, (top + bottom) / 2 - base.Position.Y, (r0 + r1) / 2)
					* CFrame.Angles(0, -s * math.pi / 2, 0)
				ramp.Parent = m
			end
		end
		local k = 0
		for z = -sl / 2 + 30, sl / 2 - 30, 110 do
			k += 1
			local s = if k % 2 == 0 then 1 else -1
			local at = base * CFrame.new(s * (road / 2 + 2), KERB, z)
			if offOtherRoads(at.Position, own) then
				lamp(m, at * CFrame.Angles(0, if s > 0 then math.pi / 2 else -math.pi / 2, 0))
			end
		end
		if LEAFY[zone] then
			for z = -sl / 2 + 55, sl / 2 - 55, 165 do
				for _, s in { -1, 1 } do
					local pos = (base * CFrame.new(s * (road / 2 + walk - 3), KERB, z)).Position
					if offOtherRoads(pos, own) then
						tree(m, pos, 0.9)
					end
				end
			end
		end
	end
end

local function lanePiece(p: Pt, q: Pt, road: number, t0: number, t1: number, h: number, over: { any }?)
	local dx, da = q[1] - p[1], q[2] - p[2]
	local len = math.sqrt(dx * dx + da * da)
	if len < 1 then
		return
	end
	dx, da = dx / len, da / len
	local mx, ma = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
	local m = chunkFor(mx, ma)
	local cf = frame(mx, ma, dx, da, h)
	local fl = len - t0 - t1 -- fences stop short of the junctions
	local fence = cf * CFrame.new(0, 0, (t1 - t0) / 2)
	local asphalt =
		part(m, "Road", Vector3.new(road, 1, len + 0.4), cf * CFrame.new(0, -0.5, 0), LANE_ASPHALT, M.Asphalt, true)
	CollectionService:AddTag(asphalt, "Road")
	for _, s in { -1, 1 } do
		streetLine(m, "EdgeLine", cf, s * (road / 2 - 1), 0.35, len, WHITE, over)
		-- verge + post-and-rail fence (one rail part per side, posts every 40)
		if fl > 4 then
			part(
				m,
				"Verge",
				Vector3.new(3, 0.4, fl),
				fence * CFrame.new(s * (road / 2 + 1.5), -0.25, 0),
				Color3.fromRGB(150, 130, 95),
				M.Ground
			)
			part(
				m,
				"FenceRail",
				Vector3.new(0.4, 0.5, fl),
				fence * CFrame.new(s * (road / 2 + 4), 2.6, 0),
				Color3.fromRGB(120, 92, 62),
				M.Wood,
				true
			)
			for z = -fl / 2 + 2, fl / 2 - 2, 80 do
				part(
					m,
					"FencePost",
					Vector3.new(0.6, 3.4, 0.6),
					fence * CFrame.new(s * (road / 2 + 4), 1.2, z),
					Color3.fromRGB(110, 85, 58),
					M.Wood
				)
			end
		end
	end
	streetLine(m, "CentreLine", cf, 0, 0.3, len, YELLOW, over)
end

local function streetSign(m: Instance, x: number, a: number, name: string)
	local pos = Vector3.new(x, Y + KERB, -a)
	part(m, "SignPost", Vector3.new(0.5, 12, 0.5), CFrame.new(pos + Vector3.new(0, 6, 0)), POLE, M.Metal, true)
	local board = part(
		m,
		"StreetSign",
		Vector3.new(9, 1.6, 0.2),
		CFrame.new(pos + Vector3.new(0, 11.4, 0)),
		Color3.fromRGB(20, 110, 60),
		M.SmoothPlastic
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.MaxDistance = 140
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = name
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(245, 245, 240)
		label.FontFace = Font.new("rbxasset://fonts/families/Arimo.json", Enum.FontWeight.Bold)
		label.Parent = gui
		gui.Parent = board
	end
end

-- Friendly street names from MapPlan's road names.
local function displayName(name: string): string
	local x = string.match(name, "^GridX(%d+)")
	if x then
		return `{math.floor((tonumber(x) :: number) / 400) + 1} Avenue`
	end
	local a = string.match(name, "^GridA(%d+)")
	if a then
		return `{math.floor((tonumber(a) :: number) / 400) + 1} Street`
	end
	if string.find(name, "^Boulevard") then
		return "Central Blvd"
	end
	if string.find(name, "^TownBoulevard") then
		return "Town Blvd"
	end
	if string.find(name, "^Cap") or string.find(name, "^Downtown") or string.find(name, "^Strip") then
		return "Downtown"
	end
	return "Farm Rd"
end

-- Removes the city's (saved) trees, props and lamp posts that stand where a street now runs.
local function clearCity(plan: any)
	local nafis = workspace:FindFirstChild("Nafis")
	local city = nafis and nafis:FindFirstChild("City")
	if not city then
		return 0
	end
	local removed = 0
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local groups = {}
	for _, name in { "Trees", "Props", "Buildings", "Billboards" } do
		local f = city:FindFirstChild(name)
		if f then
			table.insert(groups, f)
		end
	end
	params.FilterDescendantsInstances = groups
	-- the beltway's roadside trees and poles (Nafis/Map tiles) where a lane or street runs
	local map = nafis and nafis:FindFirstChild("Map")
	local mapParams = OverlapParams.new()
	mapParams.FilterType = Enum.RaycastFilterType.Include
	mapParams.FilterDescendantsInstances = { map :: Instance }
	local SCENERY = { PineTree = true, OakTree = true, LightPole = true, Bush = true, Billboard = true }
	for _, road in plan.roads do
		if map and (road.kind == "street" or road.kind == "lane") then
			for k = 1, #road.line - 1 do
				local p, q = road.line[k], road.line[k + 1]
				local dx, da = q[1] - p[1], q[2] - p[2]
				local len = math.sqrt(dx * dx + da * da)
				local cf = frame((p[1] + q[1]) / 2, (p[2] + q[2]) / 2, dx, da, 20)
				for _, hit in workspace:GetPartBoundsInBox(cf, Vector3.new(road.width + 8, 60, len + 20), mapParams) do
					local node: Instance? = hit
					while node and node.Parent and node.Parent.Parent ~= map do
						node = node.Parent
					end
					if node and node.Parent and SCENERY[node.Name] then
						node:Destroy()
						removed += 1
					end
				end
			end
		end
	end
	for _, road in plan.roads do
		if road.kind == "street" then
			local line = road.line
			local spans = {}
			if road.skip and #line == 2 then
				-- only the stretches outside the city's own street
				local horizontal = math.abs(line[2][1] - line[1][1]) > math.abs(line[2][2] - line[1][2])
				local axis = if horizontal then 1 else 2
				local lo, hi = math.min(line[1][axis], line[2][axis]), math.max(line[1][axis], line[2][axis])
				local cuts = { lo }
				for _, s in road.skip do
					table.insert(cuts, s[1])
					table.insert(cuts, s[2])
				end
				table.insert(cuts, hi)
				table.sort(cuts)
				for k = 1, #cuts - 1, 2 do
					local c0, c1 = math.max(cuts[k], lo), math.min(cuts[k + 1], hi)
					if c1 > c0 then
						local p0, p1 = table.clone(line[1]), table.clone(line[1])
						p0[axis], p1[axis] = c0, c1
						table.insert(spans, { p0, p1 })
					end
				end
			else
				for k = 1, #line - 1 do
					table.insert(spans, { line[k], line[k + 1] })
				end
			end
			for _, span in spans do
				local p, q = span[1], span[2]
				local dx, da = q[1] - p[1], q[2] - p[2]
				local len = math.sqrt(dx * dx + da * da)
				local cf = frame((p[1] + q[1]) / 2, (p[2] + q[2]) / 2, dx, da, 20)
				for _, hit in workspace:GetPartBoundsInBox(cf, Vector3.new(road.width + 4, 60, len), params) do
					local node: Instance? = hit
					while node and node.Parent and not table.find(groups, node.Parent) do
						node = node.Parent
					end
					if node and node.Parent then
						node:Destroy()
						removed += 1
					end
				end
			end
		end
	end
	-- The city's raised park plates (City.Ground "Park", top 1.1) reach past the old grid edge:
	-- where a new street or lane crosses one it stood proud of the road (a kerb-high step across
	-- the lanes, map fix 2026-11-18). Flatten those plates to just under the road surface.
	local cityGround = city:FindFirstChild("Ground")
	if cityGround then
		local groundParams = OverlapParams.new()
		groundParams.FilterType = Enum.RaycastFilterType.Include
		groundParams.FilterDescendantsInstances = { cityGround }
		local flattened: { [BasePart]: boolean } = {}
		for _, road in plan.roads do
			if road.kind == "street" or road.kind == "lane" then
				for k = 1, #road.line - 1 do
					local p, q = road.line[k], road.line[k + 1]
					local dx, da = q[1] - p[1], q[2] - p[2]
					local len = math.sqrt(dx * dx + da * da)
					local cf = frame((p[1] + q[1]) / 2, (p[2] + q[2]) / 2, dx, da, 0)
					for _, hit in workspace:GetPartBoundsInBox(cf, Vector3.new(road.width, 4, len), groundParams) do
						if hit.Name == "Park" and not flattened[hit] and hit.Position.Y + hit.Size.Y / 2 > Y - 0.1 then
							flattened[hit] = true
							local top = Y - 0.1
							hit.Size = Vector3.new(hit.Size.X, 0.6, hit.Size.Z)
							hit.CFrame = hit.CFrame.Rotation + Vector3.new(hit.Position.X, top - 0.3, hit.Position.Z)
							removed += 1
						end
					end
				end
			end
		end
	end
	return removed
end

-- The city's own tiles: one asphalt colour with every other road, and where an avenue ended in a
-- stub of road on the grass (the grid's corner blocks) the sidewalk closes it (Abdur 2026-12-26).
local function finishCity(plan: any): number
	local nafis = workspace:FindFirstChild("Nafis")
	local city = nafis and nafis:FindFirstChild("City")
	local tiles = city and city:FindFirstChild("Streets")
	if not tiles then
		return 0
	end
	for _, d in tiles:GetDescendants() do
		if d.Name == "Road" and d:IsA("BasePart") then
			d.Color = ASPHALT
			d.MaterialVariant = ASPHALT_VARIANT
		end
	end
	local closed = 0
	local rect = MapPlan.CityRect
	for ri, road in plan.roads do
		if road.kind ~= "city" then
			continue
		end
		local line = road.line
		for _, ends in { { line[1], line[2] }, { line[#line], line[#line - 1] } } do
			local e, n = ends[1], ends[2]
			local dx, da = e[1] - n[1], e[2] - n[2]
			local len = math.max(math.sqrt(dx * dx + da * da), 1e-6)
			dx, da = dx / len, da / len
			local x, a = e[1] + dx * 30, e[2] + da * 30
			local outside = x < rect.x0 or x > rect.x1 or a < rect.a0 or a > rect.a1
			if outside and MapPlan.RoadClearance(x, a, 60, ri) > 0 then
				-- 48 of road between the tile's two 16-stud corner sidewalks, 16 deep, as high
				local slab = part(
					chunkFor(e[1], e[2]),
					"StreetEnd",
					Vector3.new(48, 1.6, 16),
					frame(e[1] - dx * 8, e[2] - da * 8, dx, da, -0.2),
					Color3.fromRGB(150, 148, 142),
					M.Concrete,
					true
				)
				slab.CanQuery = true
				closed += 1
			end
		end
	end
	return closed
end

-- Builds every street and lane. Returns a summary line.
function StreetBuilder.Build(plan: any): string
	local started = os.clock()
	local abdur = workspace:FindFirstChild("Abdur") or Instance.new("Folder")
	abdur.Name = "Abdur"
	abdur.Parent = workspace
	local old = abdur:FindFirstChild("Streets")
	if old then
		old:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Streets"
	root:SetAttribute("Owner", "Abdur")

	local removed = clearCity(plan)
	local closedEnds = finishCity(plan)
	local roads = plan.roads
	-- junctions per road, with the distance along the road
	local onRoad: { [number]: { { d: number, j: any, i: number } } } = {}
	local function along(road: any, x: number, a: number): number
		local line = road.line
		local best, bestD = math.huge, 0
		local acc = 0
		for k = 1, #line - 1 do
			local p, q = line[k], line[k + 1]
			local dx, da = q[1] - p[1], q[2] - p[2]
			local len = math.sqrt(dx * dx + da * da)
			local t = math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / math.max(len * len, 1e-9), 0, 1)
			local ex, ea = p[1] + dx * t - x, p[2] + da * t - a
			local dist = ex * ex + ea * ea
			if dist < best then
				best, bestD = dist, acc + len * t
			end
			acc += len
		end
		return bestD
	end
	for i, j in plan.junctions do
		for _, r in j.roads do
			local road = roads[r]
			if road.kind == "street" or road.kind == "lane" then
				onRoad[r] = onRoad[r] or {}
				table.insert(onRoad[r], { d = along(road, j.x, j.a), j = j, i = i })
			end
		end
	end

	local function inSkip(road: any, x: number, a: number): boolean
		if not road.skip then
			return false
		end
		local horizontal = math.abs(road.line[2][1] - road.line[1][1]) > math.abs(road.line[2][2] - road.line[1][2])
		local v = if horizontal then x else a
		for _, s in road.skip do
			if v >= s[1] - 1 and v <= s[2] + 1 then
				return true
			end
		end
		return false
	end

	-- A junction is "square" when every street / lane in it is straight and they cross at right
	-- angles: those get an asphalt pad, sidewalk corners and zebras.
	local function square(j: any): boolean
		local list = {}
		for _, r in j.roads do
			local road = roads[r]
			if road.kind == "street" or road.kind == "lane" or road.kind == "city" then
				if #road.line ~= 2 then
					return false
				end
				table.insert(list, road)
			end
		end
		for x = 1, #list do
			for y = x + 1, #list do
				local sn = MapPlan.SinAt(list[x], list[y], j.x, j.a)
				if sn > 0.05 and sn < 0.9 then
					return false
				end
			end
		end
		return true
	end
	-- How far `road` stops short of junction j: its asphalt (0 = runs on under the other road,
	-- which sits a hair higher) and its sidewalks / fences (clear of the other road's edge
	-- whatever the angle).
	local function trimAt(road: any, j: any, ri: number): (number, number)
		local asphalt, walk = 0, 0
		local sq = square(j)
		local underFreeway, besideCity = nil :: any, false
		for _, o in j.roads do
			if o ~= ri then
				local other = roads[o]
				local raw = MapPlan.SinAt(road, other, j.x, j.a)
				local sn = math.max(raw, 0.25)
				if other.kind == "freeway" or other.kind == "apron" then
					underFreeway = if other.kind == "freeway" or not underFreeway then other else underFreeway
				end
				besideCity = besideCity or other.kind == "city"
				if raw > 0.06 then -- (near 0: the same line carrying on, no trim)
					local cs = math.sqrt(1 - sn * sn)
					local oh = other.width / 2
					walk = math.max(
						walk,
						(oh + (if other.kind == "freeway" then 3 else 0)) / sn + road.width / 2 * cs / sn
					)
					if other.kind == "city" then
						-- clear of the city's own intersection pad, measured from the city road's
						-- centre line: a junction merged with a city street's end 40 off its avenue
						-- left a 28-stud strip of bare ground at 106 street ends (2026-11-19)
						asphalt = math.max(asphalt, 28 - lineDist(other, j.x, j.a))
					elseif sq and (other.kind == "street" or other.kind == "lane") then
						asphalt = math.max(
							asphalt,
							(if road.kind == "lane" and other.kind == "lane" then 12 else 28)
								- lineDist(other, j.x, j.a)
						)
					end
				end
			end
		end
		if underFreeway and not besideCity then
			-- run in under the freeway to its centre line, wherever the junction point lies: no gap
			-- at shallow joins, and nothing showing past its far edge
			asphalt = -12
			local line = road.line
			local first = (line[1][1] - j.x) ^ 2 + (line[1][2] - j.a) ^ 2
			local last = (line[#line][1] - j.x) ^ 2 + (line[#line][2] - j.a) ^ 2
			if not road.closed and math.min(first, last) < 40 * 40 then
				local e, n = line[1], line[2]
				if last < first then
					e, n = line[#line], line[#line - 1]
				end
				local dx, da = e[1] - n[1], e[2] - n[2]
				local len = math.max(math.sqrt(dx * dx + da * da), 1e-6)
				local best = math.huge
				for t = -40, 60, 2 do
					local off = lineDist(underFreeway, e[1] + dx / len * t, e[2] + da / len * t)
					if off < best - 0.01 then
						best, asphalt = off, -t
					end
				end
			end
		end
		return asphalt, walk
	end
	MapPlan._square = square

	-- How far road `ri` runs on past junction j on its shorter side: the through road has most.
	local function reach(ri: number, j: any): number
		local road = roads[ri]
		if road.closed then
			return math.huge
		end
		local p, q = road.line[1], road.line[#road.line]
		return math.min(math.sqrt((p[1] - j.x) ^ 2 + (p[2] - j.a) ^ 2), math.sqrt((q[1] - j.x) ^ 2 + (q[2] - j.a) ^ 2))
	end
	-- The streets / lanes whose lines carry on across road `ri` at an angled join.
	local function linesOver(ri: number, j: any, list: { any })
		-- (a square junction has a pad and its streets stop at it; beside a freeway they run on in, so
		-- there their lines must give way too: four city corners had them crossed)
		local freeway = false
		for _, r in j.roads do
			freeway = freeway or roads[r].kind == "freeway"
		end
		if square(j) and not freeway then
			return
		end
		local own = reach(ri, j)
		for _, o in j.roads do
			local other = roads[o]
			if o ~= ri and (other.kind == "street" or other.kind == "lane") and not table.find(list, other) then
				local theirs = reach(o, j)
				if theirs > own + 1 or (theirs > own - 1 and o < ri) then
					if MapPlan.SinAt(roads[ri], other, j.x, j.a) > 0.06 then
						table.insert(list, other)
					end
				end
			end
		end
	end

	local function gives(ri: number, j: any): boolean -- its surface dips under another street here
		local list = {}
		linesOver(ri, j, list)
		return #list > 0
	end

	local built = 0
	for ri, road in roads do
		if road.kind ~= "street" and road.kind ~= "lane" then
			continue
		end
		local line = road.line
		-- cumulative distances
		local cum = { 0 }
		for k = 2, #line do
			cum[k] = cum[k - 1] + math.sqrt((line[k][1] - line[k - 1][1]) ^ 2 + (line[k][2] - line[k - 1][2]) ^ 2)
		end
		local total = cum[#line]
		local function pointAt(d: number): Pt
			local k = 1
			while k < #line - 1 and cum[k + 1] < d do
				k += 1
			end
			local t = (d - cum[k]) / math.max(cum[k + 1] - cum[k], 1e-9)
			return { line[k][1] + (line[k + 1][1] - line[k][1]) * t, line[k][2] + (line[k + 1][2] - line[k][2]) * t }
		end
		local stops = onRoad[ri] or {}
		table.sort(stops, function(p, q)
			return p.d < q.d
		end)
		-- intervals between consecutive stops (closed roads wrap round)
		local intervals = {}
		if road.closed then
			for k = 1, #stops do
				local s0 = stops[k]
				local s1 = stops[k % #stops + 1]
				local d1 = if k == #stops then s1.d + total else s1.d
				table.insert(intervals, { s0, s1, s0.d, d1 })
			end
		else
			for k = 1, #stops - 1 do
				table.insert(intervals, { stops[k], stops[k + 1], stops[k].d, stops[k + 1].d })
			end
		end
		local zoneOf = function(p: Pt): string
			return MapPlan.ZoneAt(p[1], p[2]) or "Suburb"
		end
		for _, iv in intervals do
			local s0, s1, d0, d1 = iv[1], iv[2], iv[3], iv[4]
			local a0, w0 = trimAt(road, s0.j, ri)
			local a1, w1 = trimAt(road, s1.j, ri)
			local mid = pointAt(if road.closed then ((d0 + d1) / 2) % total else (d0 + d1) / 2)
			if inSkip(road, mid[1], mid[2]) then
				continue
			end
			local arm0 = JunctionShape.Arm(plan, s0.i, ri, 1)
			local arm1 = JunctionShape.Arm(plan, s1.i, ri, -1)
			if arm0 and arm0.bend then
				a0 = arm0.line -- (the curve is one piece, JunctionParts)
			end
			if arm1 and arm1.bend then
				a1 = arm1.line
			end
			-- slanted into a freeway: the whole width has to start underneath it, both corners
			local function under(arm: any, trim: number): number
				local r, l = arm and arm.sides[1], arm and arm.sides[-1]
				if r and l and r.kind == "freeway" and l.kind == "freeway" then
					return math.min(trim, r.p - 4, l.p - 4)
				end
				return trim
			end
			a0, a1 = under(arm0, a0), under(arm1, a1)
			local from, to = d0 + a0, d1 - a1
			if to - from < 2 then
				continue
			end
			-- split along the polyline's own corners (the town boulevard) and at 400 studs
			local cuts = { from }
			for k = 2, #line - 1 do
				for _, off in { 0, total } do
					local c = cum[k] + off
					if c > from + 1 and c < to - 1 then
						table.insert(cuts, c)
					end
				end
			end
			table.sort(cuts)
			local over: { any } = {}
			if not arm0 then
				linesOver(ri, s0.j, over)
			end
			if not arm1 then
				linesOver(ri, s1.j, over)
			end
			local pieces = {}
			for k = 1, #cuts do
				local c0 = cuts[k]
				local c1 = if k < #cuts then cuts[k + 1] else to
				local n = math.max(1, math.ceil((c1 - c0) / 400))
				for i = 0, n - 1 do
					table.insert(pieces, { c0 + (c1 - c0) * i / n, c0 + (c1 - c0) * (i + 1) / n })
				end
			end
			local zone = zoneOf(mid)
			-- surface heights, all under the freeways and no two alike where they cross: a freeway tucked
			-- under another 0.03 (twice: 0.06), straight streets 0.04, one that gives way to another 0.05,
			-- curved ones 0.075, the fills under angled joins 0.09
			local h = if #line > 2 then -0.075 elseif gives(ri, s0.j) or gives(ri, s1.j) then -0.05 else -0.04
			-- sidewalks stop short of each end by the trim, across as many pieces as it takes (the
			-- curved boulevard's pieces are ~33 long: its sidewalks ran out onto the apex radials)
			local walkFrom, walkTo = from + math.max(w0 - a0, 0), to - math.max(w1 - a1, 0)
			-- each side has its own ends: round the corner, up to a barrier, or straight on past a T
			local sides: { [number]: { number } }? = nil
			if road.kind == "street" and arm0 and arm1 then
				local new: { [number]: { number } } = {}
				for _, s in { 1, -1 } do
					local first, last = arm0.sides[s], arm1.sides[-s]
					new[s] = { if first then d0 + first.f else walkFrom, if last then d1 - last.f else walkTo }
				end
				sides = new
				walkFrom, walkTo = math.max(new[1][1], new[-1][1]), math.min(new[1][2], new[-1][2])
				for _, s in { 1, -1 } do
					if new[s][2] - new[s][1] > 2 then
						JunctionParts.Tip(chunkFor, road, arm0, s)
						JunctionParts.Tip(chunkFor, road, arm1, -s)
					end
				end
			end
			local lineFrom = if arm0 then d0 + arm0.line else from
			local lineTo = if arm1 then d1 - arm1.line else to
			if arm0 and arm0.bare then
				lineTo = lineFrom - 1
			end
			for k, pc in pieces do
				local p = pointAt(if road.closed then pc[1] % total else pc[1])
				local q = pointAt(if road.closed then pc[2] % total else pc[2])
				local plen = pc[2] - pc[1]
				local t0 = math.clamp(walkFrom - pc[1], 0, plen)
				local t1 = math.clamp(pc[2] - walkTo, 0, plen - t0)
				local l0, l1 = math.max(lineFrom - pc[1], 0), math.max(pc[2] - lineTo, 0)
				local walks: { [number]: { number } }? = nil
				if sides then
					walks = {}
					-- (below 0 at the first and last piece: past a T the sidewalk runs on where the asphalt
					-- hands over to the junction's own)
					local first, last = if k == 1 then -math.huge else 0, if k == #pieces then -math.huge else 0
					for _, s in { 1, -1 } do
						(walks :: any)[s] =
							{ math.max(sides[s][1] - pc[1], first), math.max(pc[2] - sides[s][2], last) }
					end
				end
				if road.kind == "lane" then
					lanePiece(p, q, MapPlan.LaneRoad, t0, t1, h, over)
				else
					local lap = if #line > 2 then k % 2 else nil
					local w = road.width
					streetPiece(p, q, w, MapPlan.StreetRoad, zone, t0, t1, h, ri, over, l0, l1, walks, lap)
				end
			end
			built += 1
		end
		if ri % 10 == 0 then
			task.wait()
		end
	end

	-- Junction pads (street / lane meetings the city or a freeway don't already cover).
	local pads = 0
	for i, j in plan.junctions do
		local freeway, cityOnly, streets = false, true, {}
		local cityRoad = false -- the city built its own intersection here (corners, signs)
		for _, r in j.roads do
			local road = roads[r]
			if road.kind == "city" then
				cityRoad = true
			end
			if road.kind == "freeway" or road.kind == "apron" then
				freeway = true
			end
			if road.kind == "street" or road.kind == "lane" then
				if not inSkip(road, j.x, j.a) then
					cityOnly = false
				end
				table.insert(streets, road)
			end
		end
		if not cityOnly and #streets > 0 and (if freeway then cityRoad else not square(j)) then
			-- angled joins: a low asphalt patch under everything fills the corners. It lies square to
			-- the road that runs through, so it never shows past that road's far edge (it was 64 wide
			-- and turned 45 degrees at every other junction: dark corners on the grass). Streets run
			-- in under a freeway themselves, so those joins need none.
			local through, most = streets[1], -1
			for _, road in streets do
				local p, q = road.line[1], road.line[#road.line]
				local reach = math.min(
					math.sqrt((p[1] - j.x) ^ 2 + (p[2] - j.a) ^ 2),
					math.sqrt((q[1] - j.x) ^ 2 + (q[2] - j.a) ^ 2)
				)
				reach = if road.closed then math.huge else reach
				if reach > most then
					through, most = road, reach
				end
			end
			local dir = MapPlan.DirAt(through, j.x, j.a)
			local fill = part(
				chunkFor(j.x, j.a),
				"JunctionFill",
				Vector3.new(MapPlan.StreetRoad, 1, MapPlan.StreetRoad),
				frame(j.x, j.a, dir[1], dir[2], -0.59),
				ASPHALT,
				M.Asphalt,
				true
			)
			CollectionService:AddTag(fill, "Road")
		end
		if #streets > 0 and not cityRoad then
			JunctionParts.Finish(chunkFor, plan, i, not freeway and square(j))
		end
		if freeway or cityOnly or cityRoad or #streets == 0 or not square(j) then
			if i % 50 == 0 then
				task.wait()
			end
			continue
		end
		local isLane = true
		for _, s in streets do
			if s.kind == "street" then
				isLane = false
			end
		end
		local arms = JunctionShape.Arms(plan, i)
		if not (arms[1] and arms[1].bend) then
			local m = chunkFor(j.x, j.a)
			local size = if isLane then 24 else 56
			local pad = part(
				m,
				"Junction",
				Vector3.new(size, 1, size),
				CFrame.new(j.x, Y - 0.52, -j.a),
				if isLane then LANE_ASPHALT else ASPHALT,
				M.Asphalt,
				true
			)
			CollectionService:AddTag(pad, "Road")
			pads += 1
		end
		if not isLane and i % 2 == 0 then
			-- just off the corner, clear of every road
			local spot = Vector3.new(j.x + 44, 0, -(j.a + 44))
			if offOtherRoads(spot, nil) then
				streetSign(chunkFor(j.x, j.a), j.x + 44, j.a + 44, displayName(streets[1].name))
			end
		end
		if i % 50 == 0 then
			task.wait()
		end
	end

	for i, j in plan.junctions do -- freeways meeting on the ground: the one that ends stops
		local street = false
		for _, r in j.roads do
			street = street or roads[r].kind == "street"
		end
		if not street then
			JunctionParts.Finish(chunkFor, plan, i, false)
		end
	end
	local cityPaint = JunctionParts.City(chunkFor)
	partCount += JunctionParts.Count()

	root.Parent = abdur
	local okSignals, signalJunctions, signalPoles = pcall(StreetSignals.Build, plan, chunkFor)
	if not okSignals then
		warn("[StreetBuilder] signals failed:", signalJunctions)
		signalJunctions, signalPoles = 0, 0
	end
	-- night: lamp heads glow; the light itself is the client's, near the camera only
	-- (Nafis/Client/NightLights lights every part tagged "StreetLamp")
	-- yields every 800 lamps; a newer switch stops an older pass so they can't interleave
	local nightPass = 0
	local function setNight(night: boolean)
		nightPass += 1
		local mine = nightPass
		for k, head in lampHeads do
			head.Material = if night then M.Neon else M.SmoothPlastic
			head.Color = if night then Color3.fromRGB(255, 220, 170) else POLE
			if k % 800 == 0 then
				task.wait()
				if mine ~= nightPass then
					return
				end
			end
		end
	end
	Lighting:GetAttributeChangedSignal("IsNight"):Connect(function()
		setNight(Lighting:GetAttribute("IsNight") == true)
	end)
	if Lighting:GetAttribute("IsNight") == true then
		task.spawn(setNight, true)
	end
	return `{built} street stretches, {pads} junctions, {partCount} parts, {#lampHeads} lamps, {signalJunctions} signalled junctions ({signalPoles} poles), cleared {removed} city items, {closedEnds} street ends closed, {cityPaint} downtown crossings painted in {math.floor(
		(os.clock() - started) * 10
	) / 10} s`
end

return StreetBuilder
