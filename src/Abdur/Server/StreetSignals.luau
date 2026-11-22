--!strict
-- Traffic signals at the junctions of Abdur's streets (Shared/MapPlan, built by
-- Server/StreetBuilder): every junction where a street meets other roads with 3+ arms (street /
-- street crossings and T's, streets onto the rings and radials), except the old city's own (it
-- has Nafis's signals). Reuses the city's traffic-light model (a clone of one tagged
-- "TrafficLight" under Workspace.Nafis.City) and the cycle of Nafis/Server/Signals: two groups
-- per junction, "AS<n>_A" (one road's axis) and "AS<n>_X" (the cross traffic), "Green" |
-- "Yellow" | "Red" on ReplicatedStorage.RoadSignals; Nafis/Client/CitySigns lights the lamps.
-- One pole per arm on the far-right corner, its arm reaching over the approach lanes; the pole
-- stands clear of every road's asphalt at the junction.
-- AI traffic (Nafis/Server/CityTraffic) only drives the city's lanes, so nothing obeys these
-- yet but the player.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))

local StreetSignals = {}

-- Same timing as Nafis/Server/Signals.
local GREEN_A, GREEN_X, YELLOW, ALL_RED = 22, 16, 3, 1.5
local CYCLE = GREEN_A + YELLOW + ALL_RED + GREEN_X + YELLOW + ALL_RED

type Pt = { number }

local function asphaltHalf(road: any): number
	if road.kind == "street" or road.kind == "city" then
		return MapPlan.StreetRoad / 2
	elseif road.kind == "lane" then
		return MapPlan.LaneRoad / 2
	end
	return road.width / 2
end

-- Distance along a road's polyline to its closest point to (x, a), the total length, and the
-- distance off the line.
local function locate(road: any, x: number, a: number): (number, number, number)
	local line = road.line
	local acc, total = 0, 0
	local best, bestD = math.huge, 0
	for k = 1, #line - 1 do
		local p, q = line[k], line[k + 1]
		local dx, da = q[1] - p[1], q[2] - p[2]
		local len = math.sqrt(dx * dx + da * da)
		local t = math.clamp(((x - p[1]) * dx + (a - p[2]) * da) / math.max(len * len, 1e-9), 0, 1)
		local d = math.sqrt((p[1] + dx * t - x) ^ 2 + (p[2] + da * t - a) ^ 2)
		if d < best then
			best, bestD = d, acc + len * t
		end
		acc += len
	end
	total = acc
	return bestD, total, best
end

local function states(t: number): (string, string)
	if t < GREEN_A then
		return "Green", "Red"
	elseif t < GREEN_A + YELLOW then
		return "Yellow", "Red"
	elseif t < GREEN_A + YELLOW + ALL_RED then
		return "Red", "Red"
	elseif t < GREEN_A + YELLOW + ALL_RED + GREEN_X then
		return "Red", "Green"
	elseif t < CYCLE - ALL_RED then
		return "Red", "Yellow"
	end
	return "Red", "Red"
end

-- Builds the poles and starts the cycle. `parentFor(x, a)` gives the streaming chunk for a
-- plan point. Returns how many junctions got signals and how many poles.
function StreetSignals.Build(plan: any, parentFor: (number, number) -> Instance): (number, number)
	local template: Model? = nil
	local city = workspace:FindFirstChild("Nafis") and workspace.Nafis:FindFirstChild("City")
	for _, m in CollectionService:GetTagged("TrafficLight") do
		if m:IsA("Model") and city and m:IsDescendantOf(city) then
			template = m:Clone()
			break
		end
	end
	if not template then
		warn("[StreetSignals] no city TrafficLight to copy: no street signals")
		return 0, 0
	end
	local folder = ReplicatedStorage:FindFirstChild("RoadSignals")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "RoadSignals"
		folder.Parent = ReplicatedStorage
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	local ground = {}
	for _, n in { "Abdur", "Nafis" } do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(ground, f)
		end
	end
	table.insert(ground, workspace.Terrain)
	rp.FilterDescendantsInstances = ground

	local roads = plan.roads
	local groups: { { a: string, x: string, offset: number } } = {}
	local poles = 0
	for _, j in plan.junctions do
		local hasStreet, hasCity = false, false
		for _, r in j.roads do
			local k = roads[r].kind
			if k == "street" then
				hasStreet = true
			elseif k == "city" then
				hasCity = true
			end
		end
		if not hasStreet or hasCity then
			continue
		end
		-- arms: (unit direction out of the junction, road)
		local arms: { { u: Pt, road: any } } = {}
		local function addArm(u: Pt, road: any)
			for _, o in arms do
				if o.u[1] * u[1] + o.u[2] * u[2] > 0.9 then
					return -- the same way out (two plan roads on one line)
				end
			end
			table.insert(arms, { u = u, road = road })
		end
		for _, r in j.roads do
			local road = roads[r]
			local d, total = locate(road, j.x, j.a)
			local dir = MapPlan.DirAt(road, j.x, j.a)
			if road.closed or total - d > 40 then
				addArm(dir, road)
			end
			if road.closed or d > 40 then
				addArm({ -dir[1], -dir[2] }, road)
			end
		end
		if #arms < 3 then
			continue
		end
		-- the cross road's half asphalt for each arm: the widest road at the junction not along it
		local function clearOf(x: number, a: number): boolean
			for _, r in j.roads do
				local road = roads[r]
				local _, _, off = locate(road, x, a)
				if off < asphaltHalf(road) + 2 then
					return false
				end
			end
			return true
		end
		local id = `AS{#groups + 1}`
		local built = 0
		local axis = arms[1].u
		for _, arm in arms do
			local group = if math.abs(arm.u[1] * axis[1] + arm.u[2] * axis[2]) > 0.7 then `{id}_A` else `{id}_X`
			local dx, da = -arm.u[1], -arm.u[2] -- travel toward the junction
			local rx, ra = da, -dx -- the driver's right
			local across = 0
			for _, o in arms do
				if math.abs(o.u[1] * arm.u[1] + o.u[2] * arm.u[2]) < 0.7 then
					across = math.max(across, asphaltHalf(o.road))
				end
			end
			local lat = asphaltHalf(arm.road) + 4
			local pos: Vector3? = nil
			-- far-right corner first, then the near-right one; never on built asphalt (a road
			-- the plan merged into a neighbouring junction) nor off grade (under a bridge)
			for _, f in { across + 4, -(across + 4) } do
				local x, a = j.x + dx * f + rx * lat, j.a + da * f + ra * lat
				if clearOf(x, a) then
					local hit = workspace:Raycast(Vector3.new(x, 60, -a), Vector3.new(0, -100, 0), rp)
					local y = if hit then hit.Position.Y else 0.5
					local asphalt = hit and (hit.Instance.Name == "Road" or hit.Instance.Name == "Junction")
					if not asphalt and y < 3 and y > -2 then
						pos = Vector3.new(x, y, -a)
						break
					end
				end
			end
			if not pos then
				continue
			end
			local model = template:Clone()
			model.Name = "StreetSignal"
			-- the model's front (LookVector) faces the oncoming drivers
			model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(-dx, 0, da)))
			model:SetAttribute("SignalGroup", group)
			model.Parent = parentFor(j.x, j.a)
			built += 1
		end
		if built > 0 then
			poles += built
			table.insert(groups, { a = `{id}_A`, x = `{id}_X`, offset = (j.x * 0.0097 + j.a * 0.0071) % CYCLE })
		end
	end
	template:Destroy()

	task.spawn(function()
		while true do
			local now = workspace:GetServerTimeNow()
			for _, g in groups do
				local sa, sx = states((now + g.offset) % CYCLE)
				if folder:GetAttribute(g.a) ~= sa then
					folder:SetAttribute(g.a, sa)
				end
				if folder:GetAttribute(g.x) ~= sx then
					folder:SetAttribute(g.x, sx)
				end
			end
			task.wait(0.25)
		end
	end)
	return #groups, poles
end

return StreetSignals
