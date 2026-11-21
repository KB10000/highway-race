--!strict
-- Sound walls along the city freeways where they pass the towns (Abdur's play-test 2026-11-21:
-- "why is there no fence or anything blocking the sides like in real life?"). Every jersey
-- barrier piece of a radial, ring or cross link (Workspace.Nafis.Interchanges, built by
-- tools/roblox/BuildInterchanges) that runs beside a town block or frontage lot of the plan gets a
-- tall concrete panel on top of it. Walls only sit on existing barrier pieces, so every opening
-- the builders left (street junctions, ramp mouths) stays open. Run after StreetBuilder, which
-- cuts the barriers where streets join. Workspace.Abdur.SoundWalls, chunked per 1,000 studs.

local CollectionService = game:GetService("CollectionService")

local SoundWalls = {}

local REACH = 150 -- a block this close to the barrier (studs) makes it a built-up stretch
local HEIGHT = 11 -- panel above the barrier's top
local THICK = 1
local CHUNK = 1000
local CELL = 200
local PANEL = Color3.fromRGB(176, 166, 148)
local POST = Color3.fromRGB(82, 84, 88)
local POST_SPACING = 32

type Rect = { x0: number, z0: number, x1: number, z1: number }

-- MapPlan's (x, a) frame: world X = x, world Z = -a (Highway.Direction is -Z, its right is +X).
local function rectsOf(plan: any): { [string]: { Rect } }
	local hash: { [string]: { Rect } } = {}
	local function add(x0: number, a0: number, x1: number, a1: number)
		local r = {
			x0 = math.min(x0, x1) - REACH,
			x1 = math.max(x0, x1) + REACH,
			z0 = -math.max(a0, a1) - REACH,
			z1 = -math.min(a0, a1) + REACH,
		}
		for cx = math.floor(r.x0 / CELL), math.floor(r.x1 / CELL) do
			for cz = math.floor(r.z0 / CELL), math.floor(r.z1 / CELL) do
				local k = `{cx},{cz}`
				hash[k] = hash[k] or {}
				table.insert(hash[k], r)
			end
		end
	end
	for _, b in plan.blocks do
		if b.zone ~= "Rural" then
			add(b.x0, b.a0, b.x1, b.a1)
		end
	end
	for _, l in plan.lots or {} do
		add(l.x - 50, l.a - 50, l.x + 50, l.a + 50)
	end
	return hash
end

local function builtUp(hash: { [string]: { Rect } }, p: Vector3): boolean
	for _, r in hash[`{math.floor(p.X / CELL)},{math.floor(p.Z / CELL)}`] or {} do
		if p.X >= r.x0 and p.X <= r.x1 and p.Z >= r.z0 and p.Z <= r.z1 then
			return true
		end
	end
	return false
end

local function isFreeway(name: string): boolean
	return string.find(name, "Radial") ~= nil or string.find(name, "Ring") ~= nil or string.find(name, "^Link") ~= nil
end

function SoundWalls.Build(plan: any): string
	local nafis = workspace:FindFirstChild("Nafis")
	local interchanges = nafis and nafis:FindFirstChild("Interchanges")
	local abdur = workspace:FindFirstChild("Abdur")
	if not (interchanges and abdur) then
		return "no interchanges"
	end
	local old = abdur:FindFirstChild("SoundWalls")
	if old then
		old:Destroy()
	end
	local hash = rectsOf(plan)
	local root = Instance.new("Folder")
	root.Name = "SoundWalls"
	local chunks: { [string]: Model } = {}
	local count, length = 0, 0
	for _, folder in interchanges:GetChildren() do
		if not (folder:IsA("Folder") and isFreeway(folder.Name)) then
			continue
		end
		for _, barrier in folder:GetChildren() do
			if
				not (barrier:IsA("BasePart") and barrier.Name == "Barrier" and barrier.CanCollide)
				or not builtUp(hash, barrier.Position)
			then
				continue
			end
			local len = barrier.Size.Z
			local top = barrier.CFrame * CFrame.new(0, barrier.Size.Y / 2, 0)
			local wall = Instance.new("Part")
			wall.Name = "SoundWall"
			wall.Anchored = true
			wall.Size = Vector3.new(THICK, HEIGHT, len)
			wall.CFrame = top * CFrame.new(0, HEIGHT / 2, 0)
			wall.Color = PANEL
			wall.Material = Enum.Material.Concrete
			wall.CanTouch = false
			wall.TopSurface = Enum.SurfaceType.Smooth
			wall.BottomSurface = Enum.SurfaceType.Smooth
			CollectionService:AddTag(wall, "Barrier") -- scraping it keeps speed like the barrier
			local k = `{math.floor(wall.Position.X / CHUNK)}_{math.floor(wall.Position.Z / CHUNK)}`
			local chunk = chunks[k]
			if not chunk then
				chunk = Instance.new("Model")
				chunk.Name = `Walls_{k}`
				chunk.Parent = root
				chunks[k] = chunk
			end
			wall.Parent = chunk
			-- Steel posts between the panels (inside the barrier's footprint: never a snag).
			local posts = math.max(1, math.floor(len / POST_SPACING + 0.5))
			for i = 0, posts - 1 do
				local post = Instance.new("Part")
				post.Name = "SoundWallPost"
				post.Anchored = true
				post.Size = Vector3.new(THICK + 0.4, HEIGHT + 0.5, 0.9)
				post.CFrame = top * CFrame.new(0, (HEIGHT + 0.5) / 2, -len / 2 + i * len / posts)
				post.Color = POST
				post.Material = Enum.Material.Metal
				post.CanCollide = false
				post.CanQuery = false
				post.CanTouch = false
				post.CastShadow = false
				post.Parent = chunk
			end
			count += 1
			length += len
		end
	end
	root.Parent = abdur
	return `{count} panels, {math.floor(length)} studs`
end

return SoundWalls
