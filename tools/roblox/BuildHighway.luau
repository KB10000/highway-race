-- Edit-time map builder. Run its contents in Studio's Edit DataModel (Studio MCP
-- execute_luau or the command bar). Not synced by Rojo.
-- Rebuilds Workspace.Nafis.Map from Shared.Highway, so the road always matches the
-- lane helpers. Uses the Blender pieces in ReplicatedStorage/Assets/Nafis/Highway when
-- they're imported, otherwise builds the block version.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Require a clone: in Edit mode `require` caches the first result, so a module
-- updated by Rojo since then would return stale numbers.
local Highway = require(ReplicatedStorage.Shared.Highway:Clone())

local SEGMENT_LENGTH = 2048
local DASH_LENGTH = 12
local DASH_SPACING = 40
local GRASS_WIDTH = 400
local BARRIER_SIZE = Vector3.new(2, 4, 0)

local root = workspace:FindFirstChild("Nafis")
if root and root:GetAttribute("Owner") ~= "Nafis" then
	error("Workspace.Nafis exists but is not owned by Nafis; not touching it")
end
if not root then
	root = Instance.new("Folder")
	root.Name = "Nafis"
	root:SetAttribute("Owner", "Nafis")
	root.Parent = workspace
end

local old = root:FindFirstChild("Map")
if old then
	old:Destroy()
end

local map = Instance.new("Folder")
map.Name = "Map"
map:SetAttribute("Owner", "Nafis")
map.Parent = root

local roadWidth = Highway.GetRoadWidth()
local fullWidth = roadWidth + 2 * Highway.ShoulderWidth
local surface = Highway.Origin.Y
local CURVE_PIECES = 295 -- per half circle; must match tools/blender/roadkit.py
-- The import keeps Blender X as Roblox X (measured 2026-11-15 on HwDeckCurveN), so the curve
-- pieces from roadkit.py bend the wrong way as placed; turned 180 degrees they bend right.
local TURN = CFrame.Angles(0, math.pi, 0)
-- The beltway loop (docs/design-beltway.md): along 0 .. LoopLength, closed.
local startAlong = 0
local endAlong = Highway.LoopLength

-- `south` = face the southbound direction of travel (against the loop's direction).
local function placeAt(lateral: number, along: number, y: number, south: boolean?): CFrame
	local flat = Highway.Point(along, lateral)
	local position = Vector3.new(flat.X, y, flat.Z)
	local direction = Highway.DirectionAt(along)
	local facing = if south then -direction else direction
	return CFrame.lookAt(position, position + facing)
end

-- Road pieces round the loop: { centre along, length }. 256 tiles on the straights (straight
-- A keeps its old tile edges at -200 + 256n, which the viaduct grades line up with), ~64 on
-- the curves so the tangent pieces meet without visible gaps.
local function pieceList(): { { along: number, len: number } }
	local list = {}
	local function span(from: number, to: number, target: number)
		local n = math.max(1, math.floor((to - from) / target + 0.5))
		local len = (to - from) / n
		for i = 0, n - 1 do
			table.insert(list, { along = from + len * (i + 0.5), len = len })
		end
	end
	local first = 56 -- -200 + 256
	local last = first + math.floor((Highway.StraightLength - first) / 256) * 256
	span(0, first, 64)
	span(first, last, 256)
	span(last, Highway.StraightLength, 256)
	-- Curves: exactly CURVE_PIECES each, matching the HD curve meshes (tools/blender/roadkit.py).
	span(Highway.Curve1Start, Highway.StraightBStart, Highway.CurveRadius * math.pi / CURVE_PIECES)
	span(Highway.StraightBStart, Highway.Curve2Start, 256)
	span(Highway.Curve2Start, Highway.LoopLength, Highway.CurveRadius * math.pi / CURVE_PIECES)
	return list
end

local function onCurve(along: number): boolean
	return (along > Highway.Curve1Start and along < Highway.StraightBStart) or along > Highway.Curve2Start
end

-- Stretches a placed piece along the road (`frame`'s look direction) by `k`, about `frame`.
local function stretchAlong(model: Instance, frame: CFrame, k: number)
	if math.abs(k - 1) < 1e-4 then
		return
	end
	local look = frame.LookVector
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local l = frame:ToObjectSpace(part.CFrame)
			local p = l.Position
			local cf = part.CFrame
			local ax = math.abs(cf.RightVector:Dot(look))
			local ay = math.abs(cf.UpVector:Dot(look))
			local az = math.abs(cf.LookVector:Dot(look))
			local s = part.Size
			if az >= ax and az >= ay then
				part.Size = Vector3.new(s.X, s.Y, s.Z * k)
			elseif ax >= ay then
				part.Size = Vector3.new(s.X * k, s.Y, s.Z)
			else
				part.Size = Vector3.new(s.X, s.Y * k, s.Z)
			end
			part.CFrame = frame * CFrame.new(p.X, p.Y, p.Z * k) * l.Rotation
		end
	end
end

-- Like placeAt, but on the highway: raised by Highway.GetElevation and pitched to the
-- grade (viaduct climbs), so tiles, barriers, poles and gantries follow the road.
local function hwAt(lateral: number, along: number, y: number, south: boolean?): CFrame
	local elevation = if Highway.GetElevation then Highway.GetElevation(along) else 0
	local grade = if Highway.GetGrade then Highway.GetGrade(along) else 0
	local pitch = math.atan(if south then -grade else grade)
	return placeAt(lateral, along, y + elevation, south) * CFrame.Angles(pitch, 0, 0)
end

-- Light poles stand upright on the road surface (raised, not pitched).
local function poleAt(lateral: number, along: number, south: boolean): CFrame
	local elevation = if Highway.GetElevation then Highway.GetElevation(along) else 0
	return placeAt(lateral, along, surface + elevation, south)
end

-- Southbound carriageway centre (lateral) and the outer edges of the whole road.
local southCentre = if Highway.GetSouthboundOffset then Highway.GetSouthboundOffset() else nil
local leftEdge = if southCentre then southCentre - fullWidth / 2 else -fullWidth / 2

local function makePart(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function decal(part: Part)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- Blender pieces (docs/art-pipeline.md), once imported to ReplicatedStorage/Assets/Nafis/Highway.
local highwayAssets = ReplicatedStorage:FindFirstChild("Assets")
highwayAssets = highwayAssets and highwayAssets:FindFirstChild("Nafis")
highwayAssets = highwayAssets and highwayAssets:FindFirstChild("Highway")
local function template(name: string): Model?
	local found = highwayAssets and highwayAssets:FindFirstChild(name)
	return if found and found:IsA("Model") then found else nil
end
local pieces = {
	road = template("RoadTile"),
	barrier = template("Barrier"),
	pole = template("LightPole"),
	gantry = template("SignGantry"),
	viaductDeck = nil :: Model?,
	viaductPier = nil :: Model?,
}
-- Viaduct pieces live with the city kit (Assets/Nafis/City).
do
	local cityKit = ReplicatedStorage:FindFirstChild("Assets")
	cityKit = cityKit and cityKit:FindFirstChild("Nafis")
	cityKit = cityKit and cityKit:FindFirstChild("City")
	local deck = cityKit and cityKit:FindFirstChild("ViaductDeck")
	local pier = cityKit and cityKit:FindFirstChild("ViaductPier")
	pieces.viaductDeck = if deck and deck:IsA("Model") then deck else nil
	pieces.viaductPier = if pier and pier:IsA("Model") then pier else nil
end

-- Roadside scenery (Blender), in ReplicatedStorage/Assets/Nafis/Scenery. Optional.
local sceneryAssets = ReplicatedStorage:FindFirstChild("Assets")
sceneryAssets = sceneryAssets and sceneryAssets:FindFirstChild("Nafis")
sceneryAssets = sceneryAssets and sceneryAssets:FindFirstChild("Scenery")
local function sceneryTemplate(name: string): Model?
	local found = sceneryAssets and sceneryAssets:FindFirstChild(name)
	return if found and found:IsA("Model") then found else nil
end
local scenery = {
	trees = {} :: { Model },
	buildings = {} :: { Model },
	overpass = sceneryTemplate("Overpass"),
}
for _, name in { "PineTree", "OakTree" } do
	local found = sceneryTemplate(name)
	if found then
		table.insert(scenery.trees, found)
	end
end
for _, name in { "OfficeTower", "OfficeBlock" } do
	local found = sceneryTemplate(name)
	if found then
		table.insert(scenery.buildings, found)
	end
end

-- Clones `piece` so its bottom centre sits at `cframe` (facing the direction of travel).
-- With `rightInset`, the point `rightInset` studs in from the piece's right (+X) edge
-- goes to `cframe` instead of its centre (light poles: the post, not the post + arm).
-- The FBX import mirrors X, so a pole whose arm points +X in Blender points -X here.
local function place(piece: Model, parent: Instance, cframe: CFrame, rightInset: number?): Model
	local model = piece:Clone()
	local box, size = model:GetBoundingBox()
	local anchorX = if rightInset then size.X / 2 - rightInset else 0
	local bottomCentre = box * CFrame.new(anchorX, -size.Y / 2, 0)
	model:PivotTo(cframe * bottomCentre:Inverse() * model:GetPivot())
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = parent
	return model
end

local function setup(model: Model, apply: (BasePart) -> ())
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			apply(part)
		end
	end
end

-- HD kit (Assets/Nafis/HighwayHD), when imported.
local hdFolder = ReplicatedStorage:FindFirstChild("Assets")
hdFolder = hdFolder and hdFolder:FindFirstChild("Nafis")
hdFolder = hdFolder and hdFolder:FindFirstChild("HighwayHD")
local function hdModel(name: string): Model?
	local found = hdFolder and hdFolder:FindFirstChild(name)
	return if found and found:IsA("Model") then found else nil
end
local hdKit = {
	deck = hdModel("HwDeck"),
	deckN = hdModel("HwDeckCurveN"),
	deckS = hdModel("HwDeckCurveS"),
	barrier = hdModel("HwBarrier"),
	median = hdModel("HwMedianCurve"),
	barrierCurve = {} :: { [number]: Model? },
}
for _, rc in { 5961, 6039, 6043, 6121 } do
	hdKit.barrierCurve[rc] = hdModel(`HwBarrierCurve_{rc}`)
end
if not (hdKit.deck and hdKit.deckN and hdKit.deckS and hdKit.barrier) then
	hdKit.deck = nil -- incomplete import: use the old tile kit everywhere
	hdKit.barrier = nil
end

-- A visual-only clone of an HD piece: its pivot (the Blender origin, bottom centre) goes to
-- `frame`; straight pieces stretch to the piece length.
local function visual(template: Model, parent: Instance, frame: CFrame, k: number): Model
	local model = template:Clone()
	model:PivotTo(frame)
	stretchAlong(model, frame, k)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	model.Parent = parent
	return model
end

local function collider(parent: Instance, name: string, size: Vector3, cframe: CFrame, tag: string?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Transparency = 1
	part.CastShadow = false
	part.Size = size
	part.CFrame = cframe
	if tag then
		CollectionService:AddTag(part, tag)
	end
	part.Parent = parent
	return part
end

local function buildFromMeshes()
	local TILE = 256
	local POLE_SPACING = 128
	local GANTRY_SPACING = 2048
	local OVERPASS_SPACING = 4096
	local TREES_PER_SIDE = 6 -- per tile
	local BUILDING_CHANCE = 0.35 -- per tile side
	local rng = Random.new(20261110) -- fixed seed: the same map every rebuild
	local tiles = 0
	for _, entry in pieceList() do
		local along, len = entry.along, entry.len
		local curved = onCurve(along)
		-- Old tile kit only: curve pieces overlap their neighbours slightly so joints never gap.
		local k = (if curved then len + 1.5 else len) / TILE
		tiles += 1
		local chunk = Instance.new("Folder")
		chunk.Name = `Tile_{tiles}`

		-- HD kit (Blender, tools/blender/roadkit.py): exact-arc pieces on the curves, visuals
		-- only, with invisible box colliders carrying the Road / Barrier tags.
		local function roadPieceHD(centre: number, south: boolean?)
			local frame = hwAt(centre, along, surface - 1, south)
			local template = if curved then (if south then hdKit.deckS else hdKit.deckN) else hdKit.deck
			visual(template :: Model, chunk, if curved then frame * TURN else frame, if curved then 1 else len / TILE)
			collider(
				chunk,
				"RoadCollider",
				Vector3.new(fullWidth, 1, len + (if curved then 1.5 else 0.05)),
				frame * CFrame.new(0, 0.5, 0),
				"Road"
			)
		end

		-- A road piece for one carriageway. On short pieces the tile's own markings would
		-- squash, so they are replaced by lines placed here.
		local function roadPiece(centre: number, south: boolean?)
			if hdKit.deck then
				roadPieceHD(centre, south)
				return
			end
			local frame = hwAt(centre, along, surface - 1, south)
			local road = place(pieces.road :: Model, chunk, frame)
			stretchAlong(road, frame, k)
			setup(road, function(part)
				if part.Name == "Markings" then
					if curved then
						part:Destroy()
					else
						decal(part :: any)
					end
				else
					part.CanCollide = true
					CollectionService:AddTag(part, "Road")
				end
			end)
			if curved then
				local white = Color3.fromRGB(232, 232, 226)
				for _, x in { -roadWidth / 2 + 0.6, roadWidth / 2 - 0.6 } do
					decal(
						makePart(
							chunk,
							"EdgeLine",
							Vector3.new(0.5, 0.05, len + 1.5),
							hwAt(centre + x, along, surface + 0.03, south),
							white,
							Enum.Material.SmoothPlastic
						)
					)
				end
				for lane = 1, Highway.LaneCount - 1 do
					decal(
						makePart(
							chunk,
							"LaneDash",
							Vector3.new(0.45, 0.05, DASH_LENGTH),
							hwAt(centre - roadWidth / 2 + lane * Highway.LaneWidth, along, surface + 0.03, south),
							white,
							Enum.Material.SmoothPlastic
						)
					)
				end
			end
		end

		roadPiece(0)
		-- Southbound carriageway: same road tile, turned to face south, across the median.
		local carriageways = { 0 }
		if southCentre then
			table.insert(carriageways, southCentre)
			roadPiece(southCentre, true)
			-- Median floor between the two inner barriers.
			local medianWidth = -(southCentre + fullWidth)
			local medianLateral = -fullWidth / 2 - medianWidth / 2
			if curved and hdKit.median then
				visual(hdKit.median, chunk, hwAt(medianLateral, along, surface - 1) * TURN, 1)
				collider(
					chunk,
					"MedianCollider",
					Vector3.new(medianWidth, 1, len + 1.5),
					hwAt(medianLateral, along, surface - 0.5),
					nil
				)
			else
				makePart(
					chunk,
					"Median",
					Vector3.new(medianWidth, 1, TILE * k),
					hwAt(medianLateral, along, surface - 0.5),
					Color3.fromRGB(150, 150, 145),
					Enum.Material.Concrete
				)
			end
		end
		for _, centre in carriageways do
			for _, side in { -1, 1 } do
				local lateral = centre + side * (fullWidth / 2 + 1)
				local barrierFrame = hwAt(lateral, along, surface)
				if hdKit.barrier then
					-- A "Barrier" model (visual + collider) so the interchange builder and the
					-- fuel stations can still cut openings by name.
					local holder = Instance.new("Model")
					holder.Name = "Barrier"
					local template = if curved
						then hdKit.barrierCurve[math.floor(Highway.CurveRadius - lateral + 0.5)]
						else hdKit.barrier
					visual(
						template :: Model,
						holder,
						if curved then barrierFrame * TURN else barrierFrame,
						if curved then 1 else len / TILE
					)
					collider(
						holder,
						"BarrierCollider",
						Vector3.new(2, 3.4, len + (if curved then 1 else 0.05)),
						barrierFrame * CFrame.new(0, 1.7, 0),
						"Barrier"
					)
					holder.Parent = chunk
				else
					local barrier = place(pieces.barrier :: Model, chunk, barrierFrame)
					stretchAlong(barrier, barrierFrame, k)
					setup(barrier, function(part)
						CollectionService:AddTag(part, "Barrier")
					end)
				end
			end
		end
		for _, side in { -1, 1 } do
			local edge = if side < 0 then leftEdge else fullWidth / 2
			local grass = makePart(
				chunk,
				"Grass",
				Vector3.new(GRASS_WIDTH, 1, TILE * k),
				placeAt(edge + side * (BARRIER_SIZE.X + GRASS_WIDTH / 2), along, surface - 0.6),
				Color3.fromRGB(70, 120, 55),
				Enum.Material.Grass
			)
			grass.Name = "Ground"
		end
		local elevated = Highway.GetElevation ~= nil and Highway.GetElevation(along) > 0.5
		if elevated and southCentre then
			-- Viaduct: a box-girder deck under both carriageways, on hammerhead piers.
			local deckCentre = southCentre / 2
			-- Ground under it (where the at-grade road used to be).
			makePart(
				chunk,
				"UnderViaduct",
				Vector3.new(170, 1, len),
				placeAt(deckCentre, along, surface - 0.6),
				Color3.fromRGB(96, 94, 88),
				Enum.Material.Concrete
			)
			if pieces.viaductDeck then
				-- The deck's bounding box bottom is 5.0 under the road surface.
				local deck = place(pieces.viaductDeck, chunk, hwAt(deckCentre, along, surface - 5.0))
				setup(deck, function(part)
					part.CanCollide = true
				end)
			else
				makePart(
					chunk,
					"ViaductDeck",
					Vector3.new(166, 4, len),
					hwAt(deckCentre, along, surface - 3),
					Color3.fromRGB(150, 148, 142),
					Enum.Material.Concrete
				)
			end
			for _, offset in { -TILE / 2, 0 } do
				local pierAlong = along + offset
				local height = Highway.GetElevation(pierAlong) - 5.0 -- ground to the deck's underside
				if height >= 6 then
					local base = placeAt(deckCentre, pierAlong, surface - 0.1)
					if pieces.viaductPier then
						local pier = place(pieces.viaductPier, chunk, base)
						-- Stretch the 20-tall pier to this height (scales up from its base).
						local scale = height / 20
						for _, part in pier:GetDescendants() do
							if part:IsA("BasePart") then
								local l = base:ToObjectSpace(part.CFrame)
								part.Size = Vector3.new(part.Size.X, part.Size.Y * scale, part.Size.Z)
								part.CFrame = base * CFrame.new(l.X, l.Y * scale, l.Z) * l.Rotation
							end
						end
					else
						makePart(
							chunk,
							"ViaductPier",
							Vector3.new(142, 3, 7),
							base * CFrame.new(0, height - 1.5, 0),
							Color3.fromRGB(158, 156, 150),
							Enum.Material.Concrete
						)
						for _, x in { -58, 0, 58 } do
							makePart(
								chunk,
								"ViaductPier",
								Vector3.new(5, height - 3, 5),
								base * CFrame.new(x, (height - 3) / 2, 0),
								Color3.fromRGB(158, 156, 150),
								Enum.Material.Concrete
							)
						end
					end
				end
			end
		end
		-- No overpasses over the viaduct (it's already up in the air).
		local hasOverpass = scenery.overpass ~= nil
			and not elevated
			and not curved
			and along > 300
			and along % OVERPASS_SPACING < len
		if hasOverpass then
			-- Two-way: centre it over the median and stretch it sideways (not up) so its
			-- piers clear both carriageways.
			local centre = if southCentre then southCentre / 2 else 0
			local overpass = place(scenery.overpass :: Model, chunk, placeAt(centre, along, surface))
			if southCentre then
				local stretch = 1.8
				local pivot = overpass:GetPivot()
				for _, part in overpass:GetDescendants() do
					if part:IsA("BasePart") then
						local localCFrame = pivot:ToObjectSpace(part.CFrame)
						local p = localCFrame.Position
						part.Size = Vector3.new(part.Size.X * stretch, part.Size.Y, part.Size.Z)
						part.CFrame = pivot * (CFrame.new(p.X * stretch, p.Y, p.Z) * localCFrame.Rotation)
					end
				end
			end
			-- Paint the street on top: double yellow centre line and white edge lines
			-- (the deck mesh is plain asphalt).
			local deckRoad = overpass:FindFirstChild("DeckRoad", true)
			if deckRoad and deckRoad:IsA("BasePart") then
				local top = deckRoad.CFrame * CFrame.new(0, deckRoad.Size.Y / 2 + 0.03, 0)
				local span = deckRoad.Size.X - 4
				local function line(z: number, color: Color3)
					local mark = Instance.new("Part")
					mark.Name = "LaneLine"
					mark.Anchored = true
					mark.Size = Vector3.new(span, 0.05, 0.45)
					mark.CFrame = top * CFrame.new(0, 0, z)
					mark.Color = color
					mark.Material = Enum.Material.SmoothPlastic
					mark.CanCollide = false
					mark.CanQuery = false
					mark.CanTouch = false
					mark.CastShadow = false
					mark.Parent = overpass
				end
				local yellow, white = Color3.fromRGB(230, 180, 40), Color3.fromRGB(232, 232, 226)
				line(-0.4, yellow)
				line(0.4, yellow)
				local edge = deckRoad.Size.Z / 2 - 1.2
				line(-edge, white)
				line(edge, white)
			end
		end
		for _, side in { -1, 1 } do
			for _ = 1, if #scenery.trees > 0 then math.floor(TREES_PER_SIDE * len / TILE + rng:NextNumber()) else 0 do
				local tree = scenery.trees[rng:NextInteger(1, #scenery.trees)]
				local edge = if side < 0 then -leftEdge else fullWidth / 2
				local lateral = side * rng:NextNumber(edge + 14, edge + 190)
				local spot = placeAt(lateral, along + rng:NextNumber(-len / 2, len / 2), surface - 0.1) -- on the grass
				place(tree, chunk, spot * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			end
			if #scenery.buildings > 0 and rng:NextNumber() < BUILDING_CHANCE * len / TILE then
				local building = scenery.buildings[rng:NextInteger(1, #scenery.buildings)]
				local edge = if side < 0 then -leftEdge else fullWidth / 2
				local lateral = side * rng:NextNumber(edge + 230, edge + 380)
				place(building, chunk, placeAt(lateral, along + rng:NextNumber(-60, 60), surface - 0.1))
			end
		end
		local hasGantry = pieces.gantry ~= nil and not curved and along % GANTRY_SPACING < len
		if pieces.pole and not hasOverpass and not hasGantry then
			for offset = -len / 2, len / 2 - 1, if curved then len * 2 else POLE_SPACING do
				-- Right side; after the import's X mirror the arm points -X, over the road.
				-- 0.9 = the base plate radius: the post's centre is 0.9 in from the right edge.
				place(pieces.pole, chunk, poleAt(fullWidth / 2 + 4, along + offset, false), 0.9)
				if southCentre then
					-- Southbound poles on that carriageway's right (world left), facing south.
					place(pieces.pole, chunk, poleAt(leftEdge - 4, along + offset, true), 0.9)
				end
			end
		end
		if hasGantry then
			place(pieces.gantry :: Model, chunk, hwAt(0, along, surface))
			if southCentre then
				place(pieces.gantry :: Model, chunk, hwAt(southCentre, along, surface, true))
			end
		end

		chunk.Parent = map
		if tiles % 4 == 0 then
			task.wait()
		end
	end
	return tiles
end

if pieces.road and pieces.barrier then
	local tiles = buildFromMeshes()
	-- Open ground under and around the whole loop (the loop is closed: no start wall).
	-- 2048 squares, a little under the grass strips, from 3,000 outside the loop.
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	local margin = 3000
	local x0, x1 = -margin - 600, 2 * Highway.CurveRadius + margin
	local a0, a1 = -Highway.CurveRadius - margin, Highway.StraightLength + Highway.CurveRadius + margin
	local cells = 0
	for gx = x0, x1, 2048 do
		for ga = a0, a1, 2048 do
			local centre = Highway.Origin + Highway.Direction * (ga + 1024) + Highway.GetRight() * (gx + 1024)
			local cell = makePart(
				ground,
				"GroundCell",
				Vector3.new(2048, 1, 2048),
				CFrame.new(centre.X, surface - 1.25, centre.Z),
				Color3.fromRGB(70, 120, 55),
				Enum.Material.Grass
			)
			cell.CastShadow = false
			cells += 1
		end
		task.wait()
	end
	ground.Parent = map
	return `Built {tiles} pieces round the loop, {cells} ground cells, {#map:GetDescendants()} instances`
end

-- Fallback: block map (until the Blender pieces are imported).
local segmentIndex = 0
local segmentStart = startAlong
while segmentStart < endAlong do
	segmentIndex += 1
	local length = math.min(SEGMENT_LENGTH, endAlong - segmentStart)
	local mid = segmentStart + length / 2
	local segment = Instance.new("Folder")
	segment.Name = `Segment_{segmentIndex}`

	local road = makePart(
		segment,
		"Road",
		Vector3.new(fullWidth, 1, length),
		placeAt(0, mid, surface - 0.5),
		Color3.fromRGB(48, 48, 52),
		Enum.Material.Asphalt
	)
	CollectionService:AddTag(road, "Road")

	for _, side in { -1, 1 } do
		local edge = makePart(
			segment,
			"EdgeLine",
			Vector3.new(0.6, 0.05, length),
			placeAt(side * roadWidth / 2, mid, surface + 0.025),
			Color3.fromRGB(240, 240, 240),
			Enum.Material.SmoothPlastic
		)
		decal(edge)

		local barrier = makePart(
			segment,
			"Barrier",
			Vector3.new(BARRIER_SIZE.X, BARRIER_SIZE.Y, length),
			placeAt(side * (fullWidth / 2 + BARRIER_SIZE.X / 2), mid, surface + BARRIER_SIZE.Y / 2),
			Color3.fromRGB(170, 170, 165),
			Enum.Material.Concrete
		)
		CollectionService:AddTag(barrier, "Barrier")

		makePart(
			segment,
			"Grass",
			Vector3.new(GRASS_WIDTH, 1, length),
			placeAt(side * (fullWidth / 2 + BARRIER_SIZE.X + GRASS_WIDTH / 2), mid, surface - 0.6),
			Color3.fromRGB(70, 120, 55),
			Enum.Material.Grass
		)
	end

	for lane = 1, Highway.LaneCount - 1 do
		local lateral = -roadWidth / 2 + lane * Highway.LaneWidth
		local along = segmentStart + 5
		while along + DASH_LENGTH < segmentStart + length do
			local dash = makePart(
				segment,
				"LaneDash",
				Vector3.new(0.5, 0.05, DASH_LENGTH),
				placeAt(lateral, along + DASH_LENGTH / 2, surface + 0.025),
				Color3.fromRGB(240, 240, 240),
				Enum.Material.SmoothPlastic
			)
			decal(dash)
			along += DASH_SPACING
		end
	end

	segment.Parent = map
	segmentStart += length
	task.wait()
end

local startWall = makePart(
	map,
	"StartWall",
	Vector3.new(fullWidth + 2 * BARRIER_SIZE.X, 6, 2),
	placeAt(0, startAlong - 1, surface + 3),
	Color3.fromRGB(170, 170, 165),
	Enum.Material.Concrete
)
CollectionService:AddTag(startWall, "Barrier")

return `Built {segmentIndex} segments, {#map:GetDescendants()} instances`
