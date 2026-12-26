--!strict
-- Street lights along the rebuilt freeway network (Workspace.Nafis.Interchanges, built by
-- tools/roblox/BuildInterchanges: radials, both rings, cross links, exit bridges and ramps),
-- which had none: the beltway keeps its own (Nafis.Map "Lamp" parts). One pole every ~150 studs
-- along each road's deck, sides alternating, standing on the deck's very edge with its arm over
-- the lanes. Heads are tagged "StreetLamp": they glow (Neon) at night here and
-- Nafis/Client/NightLights gives the ones near the camera a SpotLight.
-- Workspace.Abdur.FreewayLamps, chunked into Models per 1,000-stud cell for streaming.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local PropKit = require(script.Parent.PropKit)

local FreewayLamps = {}

local SPACING = 150
local JUNCTION_GAP = 70 -- no pole this close to a plan junction
local ROAD_NAMES = { Road = true, RoadCollider = true, Junction = true, JunctionFill = true, Median = true }
local CHUNK = 1000
local HEIGHT = 24
local POLE = Color3.fromRGB(70, 72, 76)
local GLOW = Color3.fromRGB(255, 220, 170)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = POLE
	p.Material = Enum.Material.Metal
	p.CanCollide = false -- on the deck's edge: never a snag for a car scraping the barrier line
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function FreewayLamps.Build(): string
	local interchanges = workspace:FindFirstChild("Nafis") and workspace.Nafis:FindFirstChild("Interchanges")
	if not interchanges then
		return "no interchanges"
	end
	local abdur = workspace:FindFirstChild("Abdur") :: Folder
	local old = abdur:FindFirstChild("FreewayLamps")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "FreewayLamps"
	local chunks: { [string]: Model } = {}
	local function chunkFor(pos: Vector3): Model
		local k = `{math.floor(pos.X / CHUNK)}_{math.floor(-pos.Z / CHUNK)}`
		local m = chunks[k]
		if not m then
			m = Instance.new("Model")
			m.Name = `FreewayLamps_{k}`
			m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			m.Parent = root
			chunks[k] = m
		end
		return m
	end

	-- no pole where a street or another freeway joins: the deck's edge there is someone's lane
	local cells: { [string]: { any } } = {}
	for _, j in MapPlan.Get().junctions do
		local k = `{math.floor(j.x / 200)}_{math.floor(j.a / 200)}`
		cells[k] = cells[k] or {}
		table.insert(cells[k], j)
	end
	local function nearJunction(pos: Vector3): boolean
		local x, a = pos.X, -pos.Z
		local cx, ca = math.floor(x / 200), math.floor(a / 200)
		for i = cx - 1, cx + 1 do
			for k = ca - 1, ca + 1 do
				for _, j in cells[`{i}_{k}`] or {} do
					if (j.x - x) ^ 2 + (j.a - a) ^ 2 < JUNCTION_GAP * JUNCTION_GAP then
						return true
					end
				end
			end
		end
		return false
	end

	local near = OverlapParams.new()
	near.FilterType = Enum.RaycastFilterType.Include
	near.FilterDescendantsInstances = { interchanges }
	local heads: { BasePart } = {}
	for _, model in interchanges:GetChildren() do
		-- road decks in build order (they run along the road)
		local decks: { BasePart } = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Road" then
				table.insert(decks, d)
			end
		end
		local since = SPACING / 2
		local side = 1
		for _, deck in decks do
			since += deck.Size.Z
			if since < SPACING then
				continue
			end
			since = 0
			side = -side
			local cf = deck.CFrame
			-- level frame on the deck's top edge (decks on ramps are pitched)
			local edge = cf * CFrame.new(side * (deck.Size.X / 2 - 0.5), deck.Size.Y / 2, 0)
			local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
			if look.Magnitude < 0.1 then
				continue
			end
			-- another road's surface just past the edge (a ramp merging, a gore): its lanes
			local beyond = (cf * CFrame.new(side * (deck.Size.X / 2 + 3), deck.Size.Y / 2, 0)).Position
			local hit = workspace:Raycast(beyond + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0))
			local paved = hit ~= nil and hit.Instance ~= deck and ROAD_NAMES[hit.Instance.Name] == true
			if not paved then -- the ray stops at painted lines: look for another road's deck round the foot itself
				for _, q in workspace:GetPartBoundsInBox(CFrame.new(edge.Position), Vector3.new(3, 1.5, 3), near) do
					if ROAD_NAMES[q.Name] and q.Parent ~= deck.Parent then
						paved = true
						break
					end
				end
			end
			if paved or nearJunction(edge.Position) then
				since = SPACING - 20 -- try again just past it
				continue
			end
			local base = CFrame.lookAt(edge.Position, edge.Position + look.Unit)
			local inward = -side -- local X toward the deck's centre
			local m = chunkFor(base.Position)
			-- Blender lamp (Server/PropKit) once imported: its arm reaches along the frame's LookVector
			local head: BasePart? = PropKit.Lamp(m, base * CFrame.Angles(0, -inward * math.pi / 2, 0), "HighwayLamp")
			if not head then
				part(m, "LampPole", Vector3.new(0.8, HEIGHT, 0.8), base * CFrame.new(0, HEIGHT / 2, 0))
				part(m, "LampArm", Vector3.new(6, 0.5, 0.5), base * CFrame.new(inward * 3, HEIGHT - 0.4, 0))
				head = part(m, "LampHead", Vector3.new(4, 0.7, 1.6), base * CFrame.new(inward * 6.5, HEIGHT - 0.6, 0))
			end
			assert(head, "lamp head")
			head.Material = Enum.Material.SmoothPlastic
			CollectionService:AddTag(head, "StreetLamp")
			table.insert(heads, head)
		end
	end
	root.Parent = abdur

	-- yields every 800 lamps; a newer switch stops an older pass so they can't interleave
	local nightPass = 0
	local function setNight(night: boolean)
		nightPass += 1
		local mine = nightPass
		for k, head in heads do
			head.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
			head.Color = if night then GLOW else POLE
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
	return `{#heads} freeway lamps`
end

return FreewayLamps
