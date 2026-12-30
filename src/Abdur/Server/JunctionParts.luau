--!strict
-- What stands and lies at a junction, from the one shape in Shared/JunctionShape: rounded kerb
-- corners, crosswalks, stop lines, curved bends, the asphalt under them, and downtown's crossings.
-- The odd shapes are cut once per server and copied. Used by Server/StreetBuilder.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Abdur = ReplicatedStorage:WaitForChild("Abdur")
local MapPlan = require(Abdur:WaitForChild("MapPlan"))
local JunctionShape = require(Abdur:WaitForChild("JunctionShape"))

local JunctionParts = {}

local Y = 0.5 -- road surface
local KERB = 0.6
local WALK = 12
local HALF = 28
local ASPHALT = Color3.fromRGB(31, 30, 30)
local SIDEWALK = Color3.fromRGB(178, 174, 166)
local WHITE = Color3.fromRGB(232, 232, 226)
local LANE = Color3.fromRGB(200, 200, 195)
local YELLOW = Color3.fromRGB(230, 180, 40)
local M = Enum.Material

type Chunk = (number, number) -> Instance

local count = 0
function JunctionParts.Count(): number
	return count
end

local function dress(p: any, name: string, color: Color3, material: Enum.Material, solid: boolean)
	p.Name = name
	p.Anchored = true
	p.Color = color
	p.Material = material
	p.MaterialVariant = if material == M.Asphalt then "HighwayAsphalt" else ""
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = solid, solid, solid, solid
end

local function put(p: BasePart, parent: Instance)
	p.Parent = parent
	count += 1
	if p.Name == "Junction" or p.Name == "JunctionFill" then
		CollectionService:AddTag(p, "Road")
	end
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	solid: boolean
)
	local p = Instance.new("Part")
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame = size, cf
	dress(p, name, color, material, solid)
	put(p, parent)
end

-- World vector of a plan direction, and the frame at a plan point looking along it.
local function way(dx: number, da: number): Vector3
	return Vector3.new(dx, 0, -da)
end
local function frame(x: number, a: number, dx: number, da: number, h: number): CFrame
	local pos = Vector3.new(x, Y + h, -a)
	return CFrame.lookAt(pos, pos + way(dx, da))
end

-- A flat right triangle: square corner at `corner`, legs along `u` and `n`. `top` = its surface.
local function triangle(
	parent: Instance,
	name: string,
	corner: Vector3,
	u: Vector3,
	lu: number,
	n: Vector3,
	ln: number,
	top: number,
	high: number,
	color: Color3,
	material: Enum.Material
)
	if lu < 0.3 or ln < 0.3 then
		return
	end
	local p = Instance.new("WedgePart")
	p.Size = Vector3.new(high, ln, lu)
	local at = Vector3.new(corner.X, top - high / 2, corner.Z) + u * lu / 2 + n * ln / 2
	p.CFrame = CFrame.fromMatrix(at, n:Cross(-u), n, -u)
	dress(p, name, color, material, true)
	put(p, parent)
end

-------------------------------------------------------------------------------------------------
-- cut shapes

local cuts: { [string]: BasePart | false } = {}
local function cylinder(r: number, h: number): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(h, r * 2, r * 2)
	p.CFrame = CFrame.Angles(0, 0, math.pi / 2)
	p.Anchored = true
	return p
end

-- A curved strip from many short blocks: far rounder than a cut cylinder's 24 sides.
local function strip(outer: number, inner: number, deg: number, h: number): any
	local n = math.ceil(deg / 3.75)
	local step = math.rad(deg / n)
	local blocks: { BasePart } = {}
	for k = 1, n do
		local b = Instance.new("Part")
		b.Size = Vector3.new(outer - inner, h, 2 * outer * math.tan(step / 2) + 0.02)
		b.CFrame = CFrame.Angles(0, (k - 0.5) * step - math.rad(deg / 2), 0) * CFrame.new((outer + inner) / 2, 0, 0)
		b.Anchored = true
		table.insert(blocks, b)
	end
	local first = table.remove(blocks, 1) :: any
	first.Parent = ServerStorage
	local ok, made = pcall(function(): any
		return first:UnionAsync(blocks, Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.RenderFidelity.Precise)
	end)
	first:Destroy()
	return if ok then made else nil
end

-- A slice of a ring round the origin, `deg` wide and centred on +X (inner 0 = a pie slice).
local function slice(outer: number, inner: number, deg: number, h: number): BasePart?
	local key = `{outer}_{inner}_{deg}_{h}`
	local known = cuts[key]
	if known ~= nil then
		return known or nil
	end
	if inner > 0 then
		local made = strip(outer, inner, deg, h)
		if made then
			made.UsePartColor = true
		end
		cuts[key] = made or false
		return made
	end
	local away: { BasePart } = {}
	local big = outer * 3
	for _, s in { 1, -1 } do
		local b = Instance.new("Part")
		b.Size = Vector3.new(big, h * 3, big)
		local turn = CFrame.Angles(0, s * math.rad(deg / 2), 0)
		b.CFrame = turn * CFrame.new(0, 0, -s * big / 2)
		b.Anchored = true
		table.insert(away, b)
	end
	local base = cylinder(outer, h)
	base.Parent = ServerStorage -- (cutting only works on a part that is in the game)
	local ok, made = pcall(function(): any
		return (base :: any):SubtractAsync(away, Enum.CollisionFidelity.Hull, Enum.RenderFidelity.Precise)
	end)
	base:Destroy()
	if not ok then
		warn("[JunctionParts] cut failed:", key, made)
		cuts[key] = false
		return nil
	end
	made.UsePartColor = true
	cuts[key] = made
	return made
end

local function placeSlice(
	parent: Instance,
	name: string,
	outer: number,
	inner: number,
	deg: number,
	h: number,
	centre: Vector3,
	toward: Vector3,
	top: number,
	color: Color3,
	material: Enum.Material,
	solid: boolean
)
	local from = slice(outer, inner, deg, h)
	if not from then
		return
	end
	local p = from:Clone()
	-- (a cut part's centre is its box's, not the circle's: carry the offset over)
	local x = toward.Unit
	p.CFrame = CFrame.fromMatrix(Vector3.new(centre.X, top - h / 2, centre.Z), x, Vector3.yAxis, x:Cross(Vector3.yAxis))
		* from.CFrame
	dress(p, name, color, material, solid)
	put(p, parent)
end

local stripes: BasePart?
local function zebra(parent: Instance, cf: CFrame, road: number)
	if not stripes then
		local bars: { BasePart } = {}
		for k = -24, 24, 6 do
			local b = Instance.new("Part")
			b.Size, b.CFrame, b.Anchored = Vector3.new(3, 0.06, 7), CFrame.new(k, 0, 0), true
			table.insert(bars, b)
		end
		local first = table.remove(bars, 1) :: any
		first.Parent = ServerStorage
		local ok, made = pcall(function(): any
			return first:UnionAsync(bars, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
		end)
		first:Destroy()
		if ok then
			made.UsePartColor = true
			stripes = made
		else
			warn("[JunctionParts] stripes failed:", made)
		end
	end
	if stripes then
		local p = stripes:Clone()
		p.Size *= Vector3.new(road / 56, 1, 1)
		p.CFrame = cf * CFrame.new(0, 0.04, 0)
		dress(p, "Zebra", WHITE, M.SmoothPlastic, false)
		put(p, parent)
	else
		for k = -24, 24, 6 do
			block(
				parent,
				"Zebra",
				Vector3.new(3, 0.06, 7),
				cf * CFrame.new(k * road / 56, 0.04, 0),
				WHITE,
				M.SmoothPlastic,
				false
			)
		end
	end
end

-- Across the arriving half only: looking outward, cars come in on the left.
local function stopLine(parent: Instance, cf: CFrame, half: number)
	block(
		parent,
		"StopLine",
		Vector3.new(half - 2, 0.06, 1.2),
		cf * CFrame.new(-half / 2, 0.04, 0),
		WHITE,
		M.SmoothPlastic,
		false
	)
end

-------------------------------------------------------------------------------------------------

local function out(road: any, arm: any, d: number): (number, number, number, number)
	local x, a, ux, ua = JunctionShape.At(road, arm.d + arm.sign * d)
	return x, a, ux * arm.sign, ua * arm.sign
end

-- The slanted end of a sidewalk where it meets a freeway's barrier.
function JunctionParts.Tip(chunk: Chunk, road: any, arm: any, s: number)
	local side = arm.sides[s]
	if not side or not side.pin then
		return
	end
	local x, a, ux, ua = out(road, arm, side.f)
	local u, n = way(ux, ua), way(ua * s, -ux * s)
	local at = Vector3.new(x, 0, -a)
	local gap = side.pout - side.pin
	if gap > 0 then
		triangle(chunk(x, a), "Sidewalk", at + n * HALF, -u, gap, n, WALK, Y + KERB, 1 + KERB, SIDEWALK, M.Pavement)
	else
		triangle(
			chunk(x, a),
			"Sidewalk",
			at + n * (HALF + WALK),
			-u,
			-gap,
			-n,
			WALK,
			Y + KERB,
			1 + KERB,
			SIDEWALK,
			M.Pavement
		)
	end
end

local function bend(parent: Instance, plan: any, arms: { any })
	-- everything turns round the inner corner, where the two sidewalks' backs meet
	local x1, a1, u1, v1 = out(plan.roads[arms[1].road], arms[1], 0)
	local _, _, u2, v2 = out(plan.roads[arms[2].road], arms[2], 0)
	local d1, d2 = way(u1, v1), way(u2, v2)
	local inside = HALF + WALK
	local centre = Vector3.new(x1, 0, -a1) + (d1 + d2) * inside
	local toward = -(d1 + d2)
	local function lay(
		name: string,
		outer: number,
		inner: number,
		h: number,
		top: number,
		color: Color3,
		material: Enum.Material
	)
		placeSlice(parent, name, outer, inner, 90, h, centre, toward, top, color, material, h >= 1)
	end
	lay("Junction", inside + HALF + 6, 0, 1, Y - 0.05, ASPHALT, M.Asphalt)
	lay("SidewalkCorner", WALK, 0, 1 + KERB, Y + KERB, SIDEWALK, M.Pavement)
	lay("SidewalkCorner", inside + HALF + WALK, inside + HALF, 1 + KERB, Y + KERB, SIDEWALK, M.Pavement)
	for _, r in { inside - 0.35, inside + 0.35 } do
		lay("CentreLine", r + 0.15, r - 0.15, 0.05, Y + 0.02, YELLOW, M.SmoothPlastic)
	end
	for _, r in { inside - HALF / 2, inside + HALF / 2 } do
		lay("LaneLine", r + 0.175, r - 0.175, 0.05, Y + 0.02, LANE, M.SmoothPlastic)
	end
end

-- Everything at junction `j`. `square` = plain streets crossing at right angles.
function JunctionParts.Finish(chunk: Chunk, plan: any, j: number, square: boolean)
	local arms: { any } = JunctionShape.Arms(plan, j)
	if #arms == 0 then
		return
	end
	local spot = plan.junctions[j]
	local parent = chunk(spot.x, spot.a)
	if arms[1].bend then
		bend(parent, plan, arms)
		return
	end
	if square then -- the asphalt inside the rounded corners
		local dir = MapPlan.DirAt(plan.roads[arms[1].road], spot.x, spot.a)
		local wide = Vector3.new((HALF + WALK) * 2, 1, (HALF + WALK) * 2)
		block(parent, "JunctionFill", wide, frame(spot.x, spot.a, dir[1], dir[2], -0.59), ASPHALT, M.Asphalt, true)
	end
	local street = false
	for _, arm in arms do
		street = street or arm.kind == "street"
	end
	local corners: { Vector3 } = {}
	for _, arm in arms do
		local road = plan.roads[arm.road]
		if arm.z then
			local x, a, ux, ua = out(road, arm, arm.z)
			zebra(parent, frame(x, a, ux, ua, 0), HALF * 2)
		end
		if arm.stop then
			local x, a, ux, ua = out(road, arm, arm.stop)
			stopLine(parent, frame(x, a, ux, ua, 0), HALF)
		end
		if arm.kind == "freeway" then
			if street then
				-- its lines stop too: a thin skin of road over them, up to the stop line
				local far = math.min(arm.line - 1, arm.len / 2)
				local n = math.max(1, math.ceil(far / 30))
				for k = 0, n - 1 do
					local x, a, ux, ua = out(road, arm, (k + 0.5) * far / n)
					local size = Vector3.new(54, 0.05, far / n + 0.1)
					block(parent, "JunctionSkin", size, frame(x, a, ux, ua, 0.05), ASPHALT, M.Asphalt, false)
				end
			end
			continue
		end
		for _, s in { 1, -1 } do
			local side = arm.sides[s]
			if not side or side.kind ~= "street" or side.f >= arm.len then
				continue
			end
			local x, a, ux, ua = out(road, arm, side.p)
			local u, n = way(ux, ua), way(ua * s, -ux * s)
			local v = way(side.v[1], side.v[2])
			local reach = side.f - side.p
			local tip = Vector3.new(x, 0, -a) + n * HALF -- where the two kerb lines would meet
			local foot = tip + u * reach
			local centre = foot + n * WALK
			local deg = math.round(180 - side.angle)
			local twice = false -- the other arm finds the same corner
			for _, c in corners do
				twice = twice or (c - centre).Magnitude < 4
			end
			if twice or deg < 3 or MapPlan.FreewayClearance(centre.X, -centre.Z, 60) < 4 then
				continue
			end
			table.insert(corners, centre)
			local function corner(name: string, high: number, top: number, color: Color3, material: Enum.Material)
				placeSlice(parent, name, WALK, 0, deg, high, centre, tip - centre, top, color, material, true)
			end
			corner("SidewalkCorner", 1 + KERB, Y + KERB, SIDEWALK, M.Pavement)
			if not square then
				local other = tip + v * reach
				local back = (centre - other).Unit
				triangle(parent, "JunctionFill", foot, -u, reach, n, WALK, Y - 0.1, 1, ASPHALT, M.Asphalt)
				triangle(parent, "JunctionFill", other, -v, reach, back, WALK, Y - 0.1, 1, ASPHALT, M.Asphalt)
			end
		end
	end
end

-- Downtown's own crossings: their stop lines are baked into one mesh on the wrong side of the
-- stripes, so the mesh is hidden while the game runs and ours lie there. The tiles stay as they are.
function JunctionParts.City(chunk: Chunk): number
	local nafis = workspace:FindFirstChild("Nafis")
	local city = nafis and nafis:FindFirstChild("City")
	local tiles = city and city:FindFirstChild("Streets")
	local done = 0
	for _, tile in if tiles then tiles:GetChildren() else {} do
		local paint = tile.Name == "Intersection" and tile:FindFirstChild("Markings")
		if not paint or not paint:IsA("BasePart") then
			continue
		end
		if RunService:IsRunning() then
			paint.Transparency = 1
		end
		local x, a = paint.Position.X, -paint.Position.Z
		local parent = chunk(x, a)
		for _, dir in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			if MapPlan.RoadClearance(x + dir[1] * 70, a + dir[2] * 70, 60) < -10 then
				zebra(parent, frame(x + dir[1] * 32, a + dir[2] * 32, dir[1], dir[2], 0.03), 48)
				stopLine(parent, frame(x + dir[1] * 41, a + dir[2] * 41, dir[1], dir[2], 0.03), 24)
			end
		end
		done += 1
		if done % 60 == 0 then
			task.wait()
		end
	end
	return done
end

return JunctionParts
