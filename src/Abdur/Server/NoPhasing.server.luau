--!strict
-- Nothing on the map stands inside anything else (Abdur 2026-12-24: "NO PHASING AT ALL ... like a
-- sign going inside a post"). The builders place trees, lamps, carts and bridges on their own, so
-- now and then two of them want the same spot. This runs once, after the map is built, finds every
-- such pair and clears it: a tree top that only brushes a wall gets a smaller crown, anything
-- deeper goes. Saved models and the builders' scripts are not touched.

local CROWN_MIN = 0.72 -- a crown may shrink to this share; needing more than that, the tree goes
local CROWN_AIR = 0.05 -- space left between a crown and what it brushed

type Tree = { crown: BasePart, trunk: BasePart?, model: Model?, gone: boolean }

local counts: { [string]: number } = {
	shrunk = 0,
	trees = 0,
	lamps = 0,
	bridges = 0,
	carts = 0,
	cones = 0,
	raised = 0,
	pillars = 0,
	solid = 0,
	benches = 0,
	walls = 0,
	inroad = 0,
	flicker = 0,
}

local function visible(part: BasePart): boolean
	return part.Transparency < 0.95
end

-- How far apart two boxes are pushed into each other: the depth and the way out (from a to b).
local function depth(ca: CFrame, sa: Vector3, cb: CFrame, sb: Vector3): (number, Vector3)
	local d = cb.Position - ca.Position
	local a, b = { ca.RightVector, ca.UpVector, ca.LookVector }, { cb.RightVector, cb.UpVector, cb.LookVector }
	local ha, hb = { sa.X / 2, sa.Y / 2, sa.Z / 2 }, { sb.X / 2, sb.Y / 2, sb.Z / 2 }
	local best, way = math.huge, Vector3.zero
	local function apart(axis: Vector3): boolean
		local len = axis.Magnitude
		if len < 1e-3 then
			return false
		end
		axis /= len
		local reach = 0
		for i = 1, 3 do
			reach += ha[i] * math.abs(a[i]:Dot(axis)) + hb[i] * math.abs(b[i]:Dot(axis))
		end
		local over = reach - math.abs(d:Dot(axis))
		if over <= 0 then
			return true
		end
		if over < best then
			best, way = over, axis * (if d:Dot(axis) < 0 then -1 else 1)
		end
		return false
	end
	for i = 1, 3 do
		if apart(a[i]) or apart(b[i]) then
			return 0, Vector3.zero
		end
	end
	for i = 1, 3 do
		for j = 1, 3 do
			if apart(a[i]:Cross(b[j])) then
				return 0, Vector3.zero
			end
		end
	end
	return best, way
end

local function each(root: Instance?, act: (Instance) -> ())
	if not root then
		return
	end
	for i, d in root:GetDescendants() do
		act(d)
		if i % 8000 == 0 then
			task.wait()
		end
	end
end

local abdur = workspace:WaitForChild("Abdur")
while not (abdur:GetAttribute("MapReady") and abdur:GetAttribute("DistrictsReady")) do
	task.wait(1)
end
task.wait(2)
local nafis = workspace:WaitForChild("Nafis")

local nearby = OverlapParams.new()
nearby.FilterType = Enum.RaycastFilterType.Include
nearby.FilterDescendantsInstances = { abdur, nafis }
nearby.MaxParts = 60

-- 1. A bridge over a fuel station: its pillars came down through the roof and the forecourt. It
-- moves along the highway to the nearest spot clear of the station and of the lamps.
local map = nafis:FindFirstChild("Map")
local stations = nafis:FindFirstChild("FuelStations")
if map and stations then
	local rooms: { { at: CFrame, size: Vector3 } } = {}
	for _, station in stations:GetChildren() do
		if station:IsA("Model") then
			local at, size = station:GetBoundingBox()
			table.insert(rooms, { at = at, size = size })
		end
	end
	local function free(at: CFrame, size: Vector3): boolean
		for _, room in rooms do
			if depth(at, size, room.at, room.size) > 0 then
				return false
			end
		end
		local around = OverlapParams.new()
		around.FilterType = Enum.RaycastFilterType.Include
		around.FilterDescendantsInstances = { map :: Instance }
		for _, q in workspace:GetPartBoundsInBox(at, size, around) do
			if q.Name == "Pole" and visible(q) then
				return false
			end
		end
		return true
	end
	for _, tile in map:GetChildren() do
		local bridge = tile:FindFirstChild("Overpass")
		if not bridge or not bridge:IsA("Model") then
			continue
		end
		local at, size = bridge:GetBoundingBox()
		local clash = false
		for _, room in rooms do
			clash = clash or depth(at, size, room.at, room.size) > 1
		end
		if not clash then
			continue
		end
		-- (bridges cross the highway along X, so the highway runs along Z here)
		for step = 1, 40 do
			local moved = false
			for _, side in { 1, -1 } do
				local shift = Vector3.new(0, 0, side * step * 4)
				if free(at + shift, size) then
					bridge:PivotTo(bridge:GetPivot() + shift)
					counts.bridges += 1
					moved = true
					break
				end
			end
			if moved then
				break
			end
		end
	end
end

-- 1b. The highway bridges' inner pillars stood in the side barriers and out onto the shoulder. Each
-- bridge gets a little longer, so they come down behind the wall.
local BRIDGE_STRETCH = 1.065
for _, tile in if map then map:GetChildren() else {} do
	local bridge = tile:FindFirstChild("Overpass")
	local body = bridge and bridge:FindFirstChild("Structure")
	if bridge and body and body:IsA("BasePart") then
		local middle = body.CFrame
		for _, part in bridge:GetDescendants() do
			if part:IsA("BasePart") then
				part.Size *= Vector3.new(BRIDGE_STRETCH, 1, 1)
				local off = middle:ToObjectSpace(part.CFrame)
				part.CFrame = middle * (off + Vector3.new(off.X * (BRIDGE_STRETCH - 1), 0, 0))
			end
		end
		counts.pillars += 1
	end
end

-- 2. Trees.
local trees: { Tree } = {}
local byPart: { [Instance]: Tree } = {}
local loose: { [Instance]: { crowns: { BasePart }, trunks: { BasePart } } } = {}
local function gather(d: Instance)
	if not d:IsA("BasePart") or (d.Name ~= "Leaves" and d.Name ~= "Trunk") or not visible(d) then
		return
	end
	local parent = d.Parent :: Instance
	if parent.Name == "OakTree" or parent.Name == "PineTree" then
		if d.Name == "Leaves" then
			local trunk = parent:FindFirstChild("Trunk") :: BasePart?
			local tree: Tree = { crown = d, trunk = trunk, model = parent :: Model, gone = false }
			table.insert(trees, tree)
			byPart[d] = tree
			if trunk then
				byPart[trunk] = tree
			end
		end
		return
	end
	local group = loose[parent] or { crowns = {}, trunks = {} }
	loose[parent] = group
	table.insert(if d.Name == "Leaves" then group.crowns else group.trunks, d)
end
each(abdur, gather)
each(nafis, gather)
for _, group in loose do
	for _, crown in group.crowns do
		local tree: Tree = { crown = crown, trunk = nil, model = nil, gone = false }
		local near = 6
		for _, trunk in group.trunks do
			local off = ((trunk.Position - crown.Position) * Vector3.new(1, 0, 1)).Magnitude
			if off < near and not byPart[trunk] then
				near, tree.trunk = off, trunk
			end
		end
		if tree.trunk then
			byPart[tree.trunk] = tree
		end
		byPart[crown] = tree
		table.insert(trees, tree)
	end
end
local function fell(tree: Tree)
	if tree.gone then
		return
	end
	tree.gone = true
	counts.trees += 1
	if tree.model then
		tree.model:Destroy()
	else
		tree.crown:Destroy()
		if tree.trunk then
			tree.trunk:Destroy()
		end
	end
end
-- Share of the crown's size that still clears `part` (crowns are round: 1 = just touching).
local function clearance(crown: BasePart, part: BasePart): number
	local at = part.CFrame:PointToObjectSpace(crown.Position)
	local half = part.Size / 2
	local closest = part.CFrame
		* Vector3.new(
			math.clamp(at.X, -half.X, half.X),
			math.clamp(at.Y, -half.Y, half.Y),
			math.clamp(at.Z, -half.Z, half.Z)
		)
	return (crown.CFrame:PointToObjectSpace(closest) / (crown.Size / 2)).Magnitude
end
for i, tree in trees do
	if i % 400 == 0 then
		task.wait()
	end
	if tree.gone then
		continue
	end
	local crown = tree.crown
	local share = 1
	for _, q in workspace:GetPartBoundsInBox(crown.CFrame, crown.Size, nearby) do
		if q == crown or q == tree.trunk or not visible(q) then
			continue
		end
		local other = byPart[q]
		if other and not other.gone and q == other.crown then
			local mine = math.max(crown.Size.X, crown.Size.Z) / 2
			local theirs = math.max(q.Size.X, q.Size.Z) / 2
			local flat = ((q.Position - crown.Position) * Vector3.new(1, 0, 1)).Magnitude
			-- (this tree gives way: the other keeps its size)
			if flat < mine + theirs then
				share = math.min(share, (flat - theirs) / mine)
			end
		elseif not (other and other.gone) then
			share = math.min(share, clearance(crown, q))
		end
	end
	local trunk = tree.trunk
	if trunk and share >= CROWN_MIN then
		for _, q in workspace:GetPartBoundsInBox(trunk.CFrame * CFrame.new(0, 0.8, 0), trunk.Size, nearby) do
			if q ~= crown and q ~= trunk and visible(q) and not (byPart[q] and byPart[q].gone) then
				local into, way = depth(trunk.CFrame, trunk.Size, q.CFrame, q.Size)
				if into > 0.15 and math.abs(way.Y) < 0.8 then
					share = 0
					break
				end
			end
		end
	end
	if share < CROWN_MIN then
		fell(tree)
	elseif share < 1 then
		crown.Size *= share - CROWN_AIR
		counts.shrunk += 1
	end
end

-- 3. Highway lamps standing in a parked truck, a jump ramp, a wall or another road's deck. (Exact
-- shapes here: a lamp's box also holds its long arm.)
local ramps = nafis:FindFirstChild("JumpRamps")
local roadwork = nafis:FindFirstChild("Roadwork")
local obstacles: { Instance } = {}
for _, folder in { ramps, roadwork, nafis:FindFirstChild("Interchanges") } :: { any } do
	if folder then
		table.insert(obstacles, folder)
	end
end
if map and #obstacles > 0 then
	local beside = OverlapParams.new()
	beside.FilterType = Enum.RaycastFilterType.Include
	beside.FilterDescendantsInstances = obstacles
	each(map, function(d)
		if d.Name ~= "LightPole" or not d:IsA("Model") then
			return
		end
		local pole = d:FindFirstChild("Pole")
		if not pole or not pole:IsA("BasePart") then
			return
		end
		for _, q in workspace:GetPartsInPart(pole, beside) do
			local into, way = depth(pole.CFrame, pole.Size, q.CFrame, q.Size)
			local real = if q.Name == "Road" or q.Name == "Barrier"
				then into > 0.3 and math.abs(way.Y) < 0.7
				else q.Size.Y > 0.5 -- (not the thin paint and plates it stands on)
			if q.Parent and visible(q) and real then
				local small = q:FindFirstAncestor("TrafficBarrel")
					or q:FindFirstAncestor("TrafficCone")
					or q:FindFirstAncestor("RoadWorkSign")
				if small then
					small:Destroy()
					counts.cones += 1
				else
					d:Destroy()
					counts.lamps += 1
					return
				end
			end
		end
	end)
end

-- 4. Food carts whose umbrella reached into the wall behind them: a step towards the kerb.
local life = abdur:FindFirstChild("CityLife")
for _, cart in if life then life:GetChildren() else {} do
	local umbrella = cart:IsA("Model") and cart.Name == "FoodCart" and cart:FindFirstChild("Umbrella")
	if umbrella and umbrella:IsA("BasePart") then
		for _ = 1, 3 do
			local push = Vector3.zero
			for _, q in workspace:GetPartBoundsInBox(umbrella.CFrame, umbrella.Size, nearby) do
				if visible(q) and not q:IsDescendantOf(cart) then
					local into, way = depth(umbrella.CFrame, umbrella.Size, q.CFrame, q.Size)
					if into > 0.05 and math.abs(way.Y) < 0.5 and into > push.Magnitude then
						push = -way * (into + 0.15)
					end
				end
			end
			if push.Magnitude < 0.01 or push.Magnitude > 3 then
				break
			end
			(cart :: Model):PivotTo((cart :: Model):GetPivot() + push * Vector3.new(1, 0, 1))
			counts.carts += 1
		end
	end
end

-- 4b. Benches whose front edge touched a tree trunk (too little for step 2 to fell the tree): a small
-- step away from it. Exact shapes, and only where the new place is free as well.
for _, bench in if life then life:GetChildren() else {} do
	local legs = bench:IsA("Model") and bench.Name == "Bench" and bench:FindFirstChild("Legs")
	if not legs or not legs:IsA("BasePart") then
		continue
	end
	local function touched(): BasePart?
		for _, part in bench:GetChildren() do
			if part:IsA("BasePart") then
				for _, q in workspace:GetPartsInPart(part, nearby) do
					local top = q.Position.Y + q.Size.Y / 2
					if visible(q) and not q:IsDescendantOf(bench) and top > legs.Position.Y - legs.Size.Y / 2 + 0.7 then
						return q
					end
				end
			end
		end
		return nil
	end
	local hit = touched()
	if hit and hit.Name == "Trunk" then
		local home = (bench :: Model):GetPivot()
		local across = legs.CFrame.LookVector * Vector3.new(1, 0, 1)
		across *= if (legs.Position - hit.Position):Dot(across) < 0 then -1 else 1
		for step = 1, 10 do
			(bench :: Model):PivotTo(home + across * step * 0.1)
			if not touched() then
				break
			end
		end
		if touched() then
			(bench :: Model):PivotTo(home)
		else
			counts.benches += 1
		end
	end
end

-- 5. Freeway lamps: on a bridge they were sunk into its side wall, now they stand on top of it. One
-- whose post went through another road's deck goes.
local interchanges = nafis:FindFirstChild("Interchanges")
local freeway = abdur:FindFirstChild("FreewayLamps")
if interchanges and freeway then
	local decks = OverlapParams.new()
	decks.FilterType = Enum.RaycastFilterType.Include
	decks.FilterDescendantsInstances = { interchanges }
	for _, group in freeway:GetChildren() do
		local heads: { BasePart }, posts: { BasePart } = {}, {}
		for _, part in group:GetChildren() do
			if part.Name == "LampPole" and part:IsA("BasePart") then
				table.insert(posts, part)
			elseif part.Name == "LampHead" and part:IsA("BasePart") then
				table.insert(heads, part)
			end
		end
		for _, post in posts do
			local size = post.Size
			local foot = post.Position.Y - size.Y / 2
			local at = post.CFrame * CFrame.new(0, 0, size.Z / 2 - 0.75) -- (the arm reaches forward)
			local rise, blocked = 0, false
			for _, q in workspace:GetPartBoundsInBox(at, Vector3.new(1.3, size.Y - 0.6, 1.3), decks) do
				local top = q.Position.Y + q.Size.Y / 2 - foot
				if q.Name == "Road" then
					blocked = blocked or top > 2
				elseif q.Name == "Barrier" then
					if top < 5 then
						rise = math.max(rise, top)
					else
						blocked = true
					end
				end
			end
			if rise > 0 or blocked then
				local pair: { BasePart } = { post }
				for _, head in heads do
					local off = (head.Position - post.Position) * Vector3.new(1, 0, 1)
					if head.Parent and off.Magnitude < 4 then
						table.insert(pair, head)
					end
				end
				for _, part in pair do
					if blocked then
						part:Destroy()
					else
						part.CFrame += Vector3.new(0, rise, 0)
					end
				end
				counts[if blocked then "lamps" else "raised"] += 1
			end
		end
	end
end

-- 5b. Those lamps where a sound wall stands on the same barrier: their posts were a little inside the
-- panel. They step towards the road until they are clear of it.
local soundWalls = abdur:FindFirstChild("SoundWalls")
if soundWalls and freeway then
	local lampParts = OverlapParams.new()
	lampParts.FilterType = Enum.RaycastFilterType.Include
	lampParts.FilterDescendantsInstances = { freeway }
	local moved: { [BasePart]: boolean } = {}
	each(soundWalls, function(panel)
		if not panel:IsA("BasePart") then
			return
		end
		for _ = 1, 8 do
			local again = false
			for _, post in workspace:GetPartsInPart(panel, lampParts) do
				if post.Name ~= "LampPole" then
					continue
				end
				local side = panel.CFrame:PointToObjectSpace(post.Position).X
				local push = panel.CFrame.RightVector * (if side < 0 then -0.1 else 0.1)
				for _, part in (post.Parent :: Instance):GetChildren() do
					if part:IsA("BasePart") and (part == post or part.Name == "LampHead") then
						local off = (part.Position - post.Position) * Vector3.new(1, 0, 1)
						if part == post or off.Magnitude < 4 then
							part.CFrame += push
						end
					end
				end
				if not moved[post] then
					moved[post] = true
					counts.walls += 1
				end
				again = true
			end
			if not again then
				break
			end
		end
	end)
end

-- 5c. Lamp posts left standing in a lane where the ramps and freeways were reshaped (2026-12-29:
-- police, traffic and players drove through them). Post and lamp go.
do
	local PursuitGraph = require(script.Parent.PursuitGraph)
	local heads: { BasePart } = {}
	local posts: { BasePart } = {}
	each(freeway, function(d)
		if d:IsA("BasePart") then
			if d.Name == "LampPole" then
				table.insert(posts, d)
			elseif d.Name == "LampHead" then
				table.insert(heads, d)
			end
		end
	end)
	local nearby: { [string]: { BasePart } } = {}
	local function key(position: Vector3): string
		return `{position.X // 16},{position.Z // 16}`
	end
	for _, head in heads do
		local k = key(head.Position)
		nearby[k] = nearby[k] or {}
		table.insert(nearby[k], head)
	end
	for i, post in posts do
		if i % 400 == 0 then
			task.wait()
		end
		local foot = post.Position - Vector3.new(0, post.Size.Y / 2 - 2, 0)
		local road = PursuitGraph.Nearest(foot, 60)
		if
			post.Parent
			and road
			and road.kind ~= "street"
			and road.kind ~= "city"
			and math.abs(road.y - foot.Y + 2) < 5
			and road.distance < road.width / 2 - 5 -- (3 to 4.9 is the normal place, on the barrier)
		then
			for dx = -1, 1 do
				for dz = -1, 1 do
					for _, head in nearby[key(post.Position + Vector3.new(dx * 16, 0, dz * 16))] or {} do
						if head.Parent and ((head.Position - post.Position) * Vector3.new(1, 0, 1)).Magnitude < 9 then
							head:Destroy()
						end
					end
				end
			end
			post:Destroy()
			counts.inroad += 1
		end
	end
end

-- 5d. Two surfaces of different colour in exactly the same place flicker (z-fighting). The smaller
-- one comes forward a hair. A scan of the whole map (164,000 parts, 2026-12-29) found them only on
-- these builders' models, so only those are looked at.
local FLICKER = {
	"^Downtown", "^RuralBarn", "^HoodChurch", "^Hideout_Garage", "^Industrial", "^Trim$", "^Streets_", "^Ground$", "^Tile_",
}
local FACES = {
	{ axis = Vector3.xAxis, wide = "Z", tall = "Y" },
	{ axis = -Vector3.xAxis, wide = "Z", tall = "Y" },
	{ axis = Vector3.yAxis, wide = "X", tall = "Z" },
	{ axis = Vector3.zAxis, wide = "X", tall = "Y" },
	{ axis = -Vector3.zAxis, wide = "X", tall = "Y" },
}
do
	local near = OverlapParams.new()
	near.MaxParts = 40
	local function plain(d: Instance): boolean
		return d:IsA("Part") and d.Shape == Enum.PartType.Block and d.Anchored and visible(d)
	end
	local function reach(part: BasePart, way: Vector3): number
		local cf, size = part.CFrame, part.Size
		return (
			math.abs(cf.XVector:Dot(way)) * size.X
			+ math.abs(cf.YVector:Dot(way)) * size.Y
			+ math.abs(cf.ZVector:Dot(way)) * size.Z
		) / 2
	end
	local seen = 0
	for _, root in { abdur, nafis } do
		each(root, function(d)
			local parent = d.Parent
			if not plain(d) or not parent then
				return
			end
			local wanted = false
			for _, pattern in FLICKER do
				wanted = wanted or parent.Name:find(pattern) ~= nil
			end
			if not wanted then
				return
			end
			seen += 1
			if seen % 250 == 0 then
				task.wait()
			end
			local part = d :: Part
			for _, face in FACES do
				local wide, tall = (part.Size :: any)[face.wide], (part.Size :: any)[face.tall]
				if wide * tall < 25 or math.min(wide, tall) < 0.8 then
					continue
				end
				local out = part.CFrame:VectorToWorldSpace(face.axis)
				local deep = math.abs(face.axis:Dot(part.Size)) / 2
				local slab = if face.axis.X ~= 0
					then Vector3.new(0.05, tall * 0.96, wide * 0.96)
					elseif face.axis.Y ~= 0 then Vector3.new(wide * 0.96, 0.05, tall * 0.96)
					else Vector3.new(wide * 0.96, tall * 0.96, 0.05)
				near.FilterDescendantsInstances = { part }
				for _, other in workspace:GetPartBoundsInBox(part.CFrame * CFrame.new(face.axis * deep), slab, near) do
					if not plain(other) or (other.Color == part.Color and other.Material == part.Material) then
						continue
					end
					local turned = other.CFrame:VectorToObjectSpace(out)
					if math.max(math.abs(turned.X), math.abs(turned.Y), math.abs(turned.Z)) < 0.9995 then
						continue
					end
					local gap = (other.Position - part.Position):Dot(out) + reach(other, out) - deep
					if math.abs(gap) < 0.012 then
						local _, _, z = part.CFrame.XVector, part.CFrame.YVector, part.CFrame.ZVector
						local a = if face.wide == "X" then part.CFrame.XVector else z
						local b = if face.tall == "Z" then z else part.CFrame.YVector
						local small = if reach(other, a) * reach(other, b) < wide * tall / 4 then other else part
						counts.flicker += 1
						local base = if part.Name == "Base" then part elseif other.Name == "Base" then other else nil
						if base and face.axis.Y ~= 0 then
							base.CFrame -= out * 0.1 -- the ground under a park: a park raised would reach the road
							break
						end
						small.CFrame += out * (0.04 + counts.flicker % 3 * 0.015)
						if small == part then
							break
						end
					end
				end
			end
		end)
	end
end

-- Upright solid things (lamp posts, trunks, walls, piers) meet a car at the body you see. In the
-- Default group they only met its small chassis box, so a turning car's side went into them.
local SKIP = { Leaves = true, Lid = true, Girder = true, Fascia = true, Median = true }
for _, root in { abdur, nafis } do
	each(root, function(d)
		if
			d:IsA("BasePart")
			and d.Anchored
			and d.CanCollide
			and d.CollisionGroup == "Default"
			and not SKIP[d.Name]
			and math.min(d.Size.X, d.Size.Z) < 150
			and not d:HasTag("Road")
		then
			local cf, size = d.CFrame, d.Size
			local x, y, z = math.abs(cf.XVector.Y), math.abs(cf.YVector.Y), math.abs(cf.ZVector.Y)
			if math.max(x, y, z) > 0.999 and x * size.X + y * size.Y + z * size.Z >= 3.2 then
				d.CollisionGroup = "Barrier"
				counts.solid += 1
			end
		end
	end)
end

local words = {}
for what, n in counts do
	table.insert(words, `{what} {n}`)
end
table.sort(words)
print(`[NoPhasing] cleared: {table.concat(words, ", ")} (of {#trees} trees)`)
