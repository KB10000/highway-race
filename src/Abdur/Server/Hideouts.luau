--!strict
-- Drive-in police hideouts (Abdur 2026-11-19: "make only a few accessible, like places where
-- players can run from the police force"). A handful of district blocks, spread across the
-- map, get a building with a covered hall you can drive (or run) into from the street:
--   Garage     multi-storey car park (downtown)
--   Warehouse  loading hall under a sawtooth roof (industrial)
--   Mall       delivery bay under a shopping centre (suburbs)
--   Underpass  a covered cut-through under a little park (the hoods)
--   Lobby      residents' car port under an apartment slab (ghetto / hoods)
-- Each hall runs street to street (open at the ends that face a street) with an island wall in
-- the middle, so a cop at one entrance can't see down the hall. The walls and roof are solid,
-- so they break police line of sight (Police.policeCanSee no longer ignores Districts), and
-- Police counts you as hiding anywhere inside a hall (Hideouts.Contains), at any speed, with a
-- faster escape timer (Config.Police.HideoutEscapeRate). Green "HIDEOUT" style signs mark the
-- entrances and every hideout is a blip on the map (ReplicatedStorage.Hideouts, read by MapGui).
-- DistrictBuilder chooses the blocks (Hideouts.Choose) and builds them (Hideouts.Build) with
-- its part kit, so they stream and light up like every other district model.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))

local Hideouts = {}

type Block = { zone: string, x0: number, a0: number, x1: number, a1: number }
type Volume = { cf: CFrame, half: Vector3 }

local M = Enum.Material
local MAX = 16 -- hideouts on the map
local MIN_SPACING = 900 -- studs between any two
local GAP = 4 -- block edge to sidewalk (MapPlan blocks sit 44 from a street's centre line)
local WALK = 12 -- sidewalk width (80-wide street, 56 of asphalt)

-- Kind by zone, taken in turn so neighbouring zones don't all get the same one.
local ZONE_KINDS: { [string]: { string } } = {
	Downtown = { "Garage", "Garage", "Mall" },
	Industrial = { "Warehouse", "Warehouse", "Garage" },
	Hood = { "Underpass", "Lobby", "Garage" },
	Ghetto = { "Lobby", "Underpass", "Warehouse" },
	Suburb = { "Mall", "Underpass" },
}
local LABELS: { [string]: { string } } = {
	Garage = { "Central Car Park", "Metro Parking", "Skyline Garage", "Park & Hide" },
	Warehouse = { "Dock 9 Warehouse", "Old Freight Shed", "Steel Co Loading Bay" },
	Mall = { "Mall Delivery Bay", "Outlet Loading Dock" },
	Underpass = { "Hood Underpass", "Park Tunnel", "Rail Cut Underpass" },
	Lobby = { "Tower Block Car Port", "Residents' Car Port" },
}
local ENTRANCE_TEXT: { [string]: string } = {
	Garage = "P  PARKING",
	Warehouse = "LOADING BAY",
	Mall = "DELIVERIES",
	Underpass = "UNDERPASS",
	Lobby = "RESIDENTS",
}

local volumes: { Volume } = {}
local markers: Folder? = nil
local usedLabels: { [string]: number } = {}

-- Is `position` inside one of the hideout halls?
function Hideouts.Contains(position: Vector3): boolean
	for _, v in volumes do
		local p = v.cf:PointToObjectSpace(position)
		if math.abs(p.X) <= v.half.X and math.abs(p.Y) <= v.half.Y and math.abs(p.Z) <= v.half.Z then
			return true
		end
	end
	return false
end

function Hideouts.Count(): number
	return #volumes
end

-- Picks up to MAX blocks far apart (seeded, so every server picks the same ones).
-- `usable(index, block)` lets the caller veto blocks (e.g. where a Skyline tower stands).
-- Returns block index -> kind.
function Hideouts.Choose(blocks: { Block }, seed: number, usable: (number, Block) -> boolean): { [number]: string }
	local rng = Random.new(seed)
	local candidates: { number } = {}
	for i, b in blocks do
		local w, d = b.x1 - b.x0, b.a1 - b.a0
		if ZONE_KINDS[b.zone] and math.min(w, d) >= 70 and math.max(w, d) >= 90 and usable(i, b) then
			table.insert(candidates, i)
		end
	end
	local chosen: { [number]: string } = {}
	if #candidates == 0 then
		return chosen
	end
	local function centre(i: number): Vector2
		local b = blocks[i]
		return Vector2.new((b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2)
	end
	local picked: { Vector2 } = {}
	local turn: { [string]: number } = {}
	local function take(i: number)
		local zone = blocks[i].zone
		turn[zone] = (turn[zone] or 0) + 1
		local kinds = ZONE_KINDS[zone]
		chosen[i] = kinds[1 + (turn[zone] - 1) % #kinds]
		table.insert(picked, centre(i))
	end
	take(candidates[rng:NextInteger(1, #candidates)])
	while #picked < MAX do
		-- farthest-point: the candidate whose nearest chosen hideout is farthest away
		local best, bestD = nil, 0
		for _, i in candidates do
			if not chosen[i] then
				local c = centre(i)
				local near = math.huge
				for _, p in picked do
					near = math.min(near, (p - c).Magnitude)
				end
				near += rng:NextNumber(0, 60) -- a little jitter so it isn't a perfect lattice
				if near > bestD then
					best, bestD = i, near
				end
			end
		end
		if not best or bestD < MIN_SPACING then
			break
		end
		take(best)
	end
	return chosen
end

local function publish(label: string, kind: string, position: Vector3)
	if not markers then
		local folder = Instance.new("Folder")
		folder.Name = "Hideouts"
		folder.Parent = ReplicatedStorage
		markers = folder
	end
	local entry = Instance.new("Configuration")
	entry.Name = label
	entry:SetAttribute("Kind", kind)
	entry:SetAttribute("Position", position)
	entry.Parent = markers
end

-- Streets' lamps and trees standing in front of an entrance (the sidewalk is Abdur's
-- StreetBuilder's; this only removes small anchored props from the driveway, at runtime).
local function clearDriveway(cf: CFrame, size: Vector3, keep: Instance)
	local abdur = workspace:FindFirstChild("Abdur")
	if not abdur then
		return
	end
	local districts = abdur:FindFirstChild("Districts")
	for _, p in workspace:GetPartBoundsInBox(cf, size) do
		if
			p.Anchored
			and p:IsDescendantOf(abdur)
			and not p:IsDescendantOf(keep)
			and not (districts and p:IsDescendantOf(districts))
			and p.Position.Y - p.Size.Y / 2 > 0.9
			and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 30
		then
			p:Destroy()
		end
	end
end

-- Builds the hideout `kind` on block `b` into `model` with DistrictBuilder's kit. `index`
-- names it. Returns false if no side of the block faces a street.
function Hideouts.Build(K: any, model: Model, b: Block, kind: string, index: number): boolean
	local random: Random = K.random
	local rgb = K.rgb
	local box, wedge, sign, lit = K.box, K.wedge, K.sign, K.lit
	local w, d = b.x1 - b.x0, b.a1 - b.a0
	local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
	-- Drive across the short side of the block, street to street.
	local alongX = w <= d
	local L = if alongX then w else d
	local W = math.min(if alongX then d else w, 150)
	local origin = Vector3.new(cx, 1, -ca)
	local axis = if alongX then Vector3.new(1, 0, 0) else Vector3.new(0, 0, -1)
	-- local Z runs along the drive (an end at each street), local X across
	local cf = CFrame.lookAt(origin, origin - axis)
	-- which ends face a street?
	local open: { number } = {}
	for _, s in { -1, 1 } do
		local edge = origin + axis * s * (L / 2 + GAP + WALK / 2)
		-- a street, never a freeway: the entrance ramp would stand in its outer lane (deck scan
		-- 2026-11-25: a Mall on Exit 12's radial and a Warehouse on Exit 8's)
		if MapPlan.RoadClearance(edge.X, -edge.Z, 60) < 10 and MapPlan.FreewayClearance(edge.X, -edge.Z, 60) > 10 then
			table.insert(open, s)
		end
	end
	if #open == 0 then
		return false
	end

	local H = ({ Garage = 14, Warehouse = 26, Mall = 16, Underpass = 14, Lobby = 16 } :: any)[kind] or 16
	local O = math.min(32, W - 24) -- entrance width
	local OH = math.min(H - 2, 15) -- entrance height
	local wallColour = ({
		Garage = rgb(150, 150, 148),
		Warehouse = K.pick({ rgb(120, 130, 140), rgb(150, 110, 80), rgb(110, 120, 105) }),
		Mall = rgb(215, 205, 190),
		Underpass = rgb(140, 138, 132),
		Lobby = rgb(165, 150, 130),
	} :: any)[kind]
	local wallMat = if kind == "Warehouse" then M.CorrodedMetal else M.Concrete
	local function solid(size: Vector3, at: CFrame, colour: Color3, mat: Enum.Material): Part
		return box(model, size, cf * at, colour, mat, true)
	end

	-- Hall: floor, side walls, ends (open where a street is), roof, island, lights.
	box(model, Vector3.new(W - 2, 0.2, L), cf * CFrame.new(0, 0.2, 0), rgb(62, 62, 66), M.Asphalt)
	for _, sx in { -1, 1 } do
		solid(Vector3.new(2, H, L), CFrame.new(sx * (W / 2 - 1), H / 2, 0), wallColour, wallMat)
	end
	for _, s in { -1, 1 } do
		local z = s * (L / 2 - 1)
		if table.find(open, s) then
			local seg = (W - O) / 2
			for _, sx in { -1, 1 } do
				solid(Vector3.new(seg, H, 2), CFrame.new(sx * (O / 2 + seg / 2), H / 2, z), wallColour, wallMat)
			end
			solid(Vector3.new(O, H - OH, 2), CFrame.new(0, OH + (H - OH) / 2, z), wallColour, wallMat)
			-- yellow/black entrance edge and a driveway over the verge, sidewalk and kerb
			box(model, Vector3.new(O, 0.6, 2.2), cf * CFrame.new(0, OH + 0.1, z), rgb(240, 190, 30), M.SmoothPlastic)
			box(
				model,
				Vector3.new(O + 4, 1, GAP + 0.5),
				cf * CFrame.new(0, -0.4, s * (L / 2 + GAP / 2)),
				rgb(170, 168, 162),
				M.Concrete
			).CanCollide =
				true
			local ramp = wedge(
				model,
				Vector3.new(O + 4, 0.6, 5),
				cf
					* CFrame.new(0, -0.2, s * (L / 2 + GAP + WALK + 2.5))
					* CFrame.Angles(0, if s > 0 then math.pi else 0, 0),
				rgb(170, 168, 162),
				M.Concrete
			)
			ramp.CanCollide = true
			-- the sign over the entrance, facing the street
			local face = if s > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
			sign(
				model,
				Vector3.new(math.min(O, 26), 4, 0.6),
				cf * CFrame.new(0, OH + 2.6, s * (L / 2 + 0.4)) * face,
				ENTRANCE_TEXT[kind],
				rgb(14, 30, 18),
				rgb(70, 255, 120),
				true
			)
			clearDriveway(
				cf * CFrame.new(0, 14, s * (L / 2 + GAP + WALK / 2)),
				Vector3.new(O + 12, 26, GAP + WALK),
				model
			)
		else
			solid(Vector3.new(W, H, 2), CFrame.new(0, H / 2, z), wallColour, wallMat)
		end
	end
	solid(Vector3.new(W, 2, L), CFrame.new(0, H + 1, 0), wallColour:Lerp(Color3.new(0, 0, 0), 0.15), M.Concrete)
	-- island in the middle: blocks the view straight through, lanes either side
	local islandW = math.min(W * 0.4, 44)
	solid(Vector3.new(islandW, H, math.max(L * 0.3, 16)), CFrame.new(0, H / 2, 0), wallColour, wallMat)
	-- pillars along the walls (out of the lanes) and ceiling lights
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			solid(
				Vector3.new(2.5, H, 2.5),
				CFrame.new(sx * (W / 2 - 3.5), H / 2, sz * L * 0.32),
				rgb(120, 120, 118),
				M.Concrete
			)
		end
		local strip = box(
			model,
			Vector3.new(1.2, 0.3, L * 0.7),
			cf * CFrame.new(sx * (islandW / 2 + 8), H - 0.2, 0),
			rgb(255, 245, 215),
			M.Neon
		)
		local light = Instance.new("PointLight")
		light.Range = 36
		light.Brightness = 1.4
		light.Shadows = true -- (keeps the light inside the hall, off the roof)
		light.Color = rgb(255, 236, 200)
		light.Parent = strip
	end

	-- What sits on top, by kind.
	local top = H + 2
	if kind == "Garage" then
		local decks = random:NextInteger(2, 4)
		for k = 1, decks do
			local y = top + k * 11
			solid(Vector3.new(W, 1.5, L), CFrame.new(0, y, 0), rgb(150, 150, 148), M.Concrete)
			for _, sx in { -1, 1 } do
				box(
					model,
					Vector3.new(1, 3.5, L),
					cf * CFrame.new(sx * (W / 2 - 0.5), y + 2.5, 0),
					rgb(170, 170, 168),
					M.Concrete
				)
				box(
					model,
					Vector3.new(W, 3.5, 1),
					cf * CFrame.new(0, y + 2.5, sx * (L / 2 - 0.5)),
					rgb(170, 170, 168),
					M.Concrete
				)
			end
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				solid(
					Vector3.new(3, decks * 11, 3),
					CFrame.new(sx * (W / 2 - 1.5), top + decks * 5.5, sz * (L / 2 - 1.5)),
					rgb(130, 130, 128),
					M.Concrete
				)
			end
		end
		-- stair tower and a big blue P
		solid(
			Vector3.new(12, decks * 11 + 8, 12),
			CFrame.new(W / 2 - 8, top + (decks * 11 + 8) / 2, 0),
			rgb(120, 125, 135),
			M.Concrete
		)
		sign(
			model,
			Vector3.new(10, 10, 1),
			cf * CFrame.new(W / 2 - 8, top + decks * 11 + 2, -6.6),
			"P",
			rgb(30, 80, 200),
			rgb(255, 255, 255),
			true
		)
	elseif kind == "Warehouse" then
		local teeth = math.max(3, math.floor(L / 24))
		for k = 0, teeth - 1 do
			local z = -L / 2 + L / teeth * (k + 0.5)
			wedge(
				model,
				Vector3.new(W, 9, L / teeth),
				cf * CFrame.new(0, top + 4.5, z),
				wallColour:Lerp(Color3.new(1, 1, 1), 0.1),
				M.CorrodedMetal
			)
			lit(
				box(
					model,
					Vector3.new(W - 4, 6, 0.4),
					cf * CFrame.new(0, top + 3.5, z + L / teeth / 2 - 0.3),
					rgb(150, 175, 190),
					M.Glass
				),
				0.5
			)
		end
		if (W - islandW) / 2 >= 26 then
			-- crate stacks against the walls (lanes stay clear)
			for _ = 1, 4 do
				solid(
					Vector3.new(6, 5, 6),
					CFrame.new(K.pick({ -1, 1 }) * (W / 2 - 5), 2.5, random:NextNumber(-L * 0.2, L * 0.2)),
					rgb(150, 115, 70),
					M.WoodPlanks
				)
			end
		end
	elseif kind == "Mall" then
		local h = 24
		solid(Vector3.new(W, h, L), CFrame.new(0, top + h / 2, 0), rgb(225, 218, 205), M.Plaster)
		for _, y in { top + 5, top + 15 } do
			lit(box(model, Vector3.new(W - 6, 5, L + 0.3), cf * CFrame.new(0, y, 0), rgb(120, 160, 190), M.Glass), 0.9)
		end
		box(model, Vector3.new(W + 1.5, 2, L + 1.5), cf * CFrame.new(0, top + h + 1, 0), K.pick(K.NEON), M.Neon)
		sign(
			model,
			Vector3.new(math.min(W * 0.6, 60), 7, 1),
			cf * CFrame.new(0, top + h + 6, -L / 2 + 2),
			K.pick({ "GALLERIA", "OUTLET MALL", "PLAZA MALL", "SHOP CITY" }),
			rgb(15, 15, 20),
			K.pick(K.NEON),
			true
		)
	elseif kind == "Underpass" then
		-- a little park on the lid: grass, low walls, trees, a bench
		box(model, Vector3.new(W, 1, L), cf * CFrame.new(0, top + 0.5, 0), rgb(90, 140, 70), M.Grass)
		for _, sx in { -1, 1 } do
			box(
				model,
				Vector3.new(1, 3, L),
				cf * CFrame.new(sx * (W / 2 - 0.5), top + 2.5, 0),
				rgb(150, 145, 135),
				M.Concrete
			)
		end
		for _ = 1, 4 do
			K.tree(
				model,
				(cf * CFrame.new(random:NextNumber(-W / 3, W / 3), top + 1, random:NextNumber(-L / 3, L / 3))).Position,
				0.8
			)
		end
		-- chevrons on the portal walls, either side of the opening
		for _, s in open do
			for _, k in { -3, -2, -1, 1, 2, 3 } do
				box(
					model,
					Vector3.new(1.6, OH - 2, 0.3),
					cf * CFrame.new(math.sign(k) * (O / 2 + 1.5 + (math.abs(k) - 1) * 3.5), OH / 2, s * (L / 2 + 0.2)),
					if k % 2 == 0 then rgb(240, 190, 30) else rgb(25, 25, 25),
					M.SmoothPlastic
				)
			end
		end
	elseif kind == "Lobby" then
		local floors = random:NextInteger(5, 9)
		local fh = 10
		local sw, sl = W * 0.8, math.min(L * 0.7, 60)
		local wall = K.pick(K.BRICK):Lerp(rgb(150, 140, 130), 0.3)
		solid(Vector3.new(sw, floors * fh, sl), CFrame.new(0, top + floors * fh / 2, 0), wall, M.Brick)
		for f = 0, floors - 1 do
			local y = top + f * fh + fh * 0.55
			lit(box(model, Vector3.new(sw - 4, fh * 0.4, sl + 0.3), cf * CFrame.new(0, y, 0), rgb(70, 85, 95), M.Glass))
			if f % 2 == 1 then
				box(
					model,
					Vector3.new(sw * 0.7, 3, 4),
					cf * CFrame.new(0, top + f * fh + 1.5, -sl / 2 - 2),
					rgb(200, 195, 185),
					M.Concrete
				)
			end
		end
		box(
			model,
			Vector3.new(sw + 1.4, 2, sl + 1.4),
			cf * CFrame.new(0, top + floors * fh + 1, 0),
			rgb(190, 185, 175),
			M.Concrete
		)
	end

	-- Register: the hall (a little past the entrances) and the map blip.
	local labels = LABELS[kind]
	local label = labels[1 + index % #labels]
	usedLabels[label] = (usedLabels[label] or 0) + 1
	if usedLabels[label] > 1 then
		label = `{label} {usedLabels[label]}` -- (map names stay unique)
	end
	model.Name = `Hideout_{kind}`
	model:SetAttribute("Hideout", label)
	table.insert(volumes, { cf = cf * CFrame.new(0, H / 2, 0), half = Vector3.new(W / 2, H / 2 + 2, L / 2 + 1) })
	publish(label, kind, origin)
	return true
end

return Hideouts
