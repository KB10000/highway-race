--!strict
-- Tuning garages (Abdur 2026-11-24: "tuning only inside a garage, a different garage per car
-- tier, fancier for the higher tiers"). Five drive-in workshops, one per car tier (CarConfig
-- Tier 1..5). A garage of tier N tunes cars of tier N and below:
--   1 Barn Garage          farmland spawn: beside the lane behind fuel station 1 (MapPlan.FarmStation)
--   2 Street Tune Shop     downtown, south of the city, near the city spawn
--   3 Performance Garage   downtown, south-west
--   4 Pro Tuning Studio    downtown, north-east
--   5 Elite Atelier        downtown, north-west
-- The downtown four each take a MapPlan block (the nearest free one to their target, never a
-- hideout or a Skyline supertall), built by DistrictBuilder with its part kit, the door facing the
-- city. While a player's car is inside a garage's bay the server sets player attributes
-- "GarageTier" (number) and "GarageName" (string); Nafis's TuningShop (server and client) only
-- tunes there, and only cars whose tier is at most GarageTier. Every garage is a safe zone and a
-- map blip (ReplicatedStorage.TuneGarages, read by Nafis/Client/MapGui).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local SafeZones = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("SafeZones"))

local TuneGarages = {}

type Block = { zone: string, x0: number, a0: number, x1: number, a1: number }
type Bay = { name: string, tier: number, cf: CFrame, half: Vector3 }

local M = Enum.Material
local GAP = 4 -- block edge to sidewalk (MapPlan blocks sit 44 from a street's centre line)
local WALK = 12 -- sidewalk width

TuneGarages.Names = {
	"Barn Garage",
	"Street Tune Shop",
	"Performance Garage",
	"Pro Tuning Studio",
	"Elite Atelier",
}
-- Downtown targets (MapPlan x, a) for tiers 2..5; each takes the nearest free block.
local TARGETS: { [number]: { number } } = {
	[2] = { 6285, 11850 },
	[3] = { 5455, 11850 },
	[4] = { 6545, 18150 },
	[5] = { 5455, 18150 },
}
-- Farm garage centre (beside MapPlan's FarmStationLane, a 12535, 30 wide), door south to the lane.
local FARM = { x = 470, a = 12588 }

-- Hall size (W across the door, L deep, H tall) by tier.
local SIZES: { [number]: Vector3 } = {
	[1] = Vector3.new(60, 20, 64),
	[2] = Vector3.new(64, 20, 76),
	[3] = Vector3.new(72, 22, 86),
	[4] = Vector3.new(80, 24, 92),
	[5] = Vector3.new(90, 30, 100),
}

local bays: { Bay } = {}
local markers: Folder? = nil

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Picks a block for each downtown garage: block index -> tier. `usable(i, b)` vetoes blocks
-- (hideouts, supertalls). Pure and deterministic: every server picks the same blocks.
function TuneGarages.Choose(blocks: { Block }, usable: (number, Block) -> boolean): { [number]: number }
	local chosen: { [number]: number } = {}
	for tier = 2, 5 do
		local target = TARGETS[tier]
		local best, bestD = nil, math.huge
		for i, b in blocks do
			if b.zone == "Downtown" and not chosen[i] and math.min(b.x1 - b.x0, b.a1 - b.a0) >= 150 then
				local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
				local d = math.sqrt((cx - target[1]) ^ 2 + (ca - target[2]) ^ 2)
				if d < bestD and usable(i, b) then
					best, bestD = i, d
				end
			end
		end
		if best then
			chosen[best] = tier
		end
	end
	return chosen
end

local function publish(name: string, tier: number, position: Vector3)
	if not markers then
		local folder = Instance.new("Folder")
		folder.Name = "TuneGarages"
		folder.Parent = ReplicatedStorage
		markers = folder
	end
	local entry = Instance.new("Configuration")
	entry.Name = name
	entry:SetAttribute("Tier", tier)
	entry:SetAttribute("Position", position)
	entry.Parent = markers
end

-- Small anchored props (lamps, trees, bins) standing in `size` around `cf`: removed at runtime so
-- the driveway and the hall are clear. Leaves the garage itself and big district parts alone.
local function clearArea(cf: CFrame, size: Vector3, keep: Instance)
	local roots = { workspace:FindFirstChild("Abdur"), workspace:FindFirstChild("Nafis") }
	local function ours(p: Instance): boolean
		for _, root in roots do
			if root and p:IsDescendantOf(root) then
				return true
			end
		end
		return false
	end
	for _, p in workspace:GetPartBoundsInBox(cf, size) do
		if
			p.Anchored
			and not p:IsDescendantOf(keep)
			and ours(p)
			and not p:HasTag("Road")
			and p.Position.Y - p.Size.Y / 2 > 0.9
			and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 30
		then
			local model = p:FindFirstAncestorOfClass("Model")
			if model and model ~= keep and not model:IsDescendantOf(keep) and model:GetExtentsSize().Magnitude < 60 then
				model:Destroy()
			else
				p:Destroy()
			end
		end
	end
end

-- The building, in its own frame: origin on the ground at the hall's centre, local -Z out of the
-- door. `K` is DistrictBuilder's part kit (box, wedge, sign, shaped, gable).
local function buildHall(K: any, model: Model, cf: CFrame, tier: number)
	local box, wedge, sign, shaped = K.box, K.wedge, K.sign, K.shaped
	local size = SIZES[tier]
	local W, H, L = size.X, size.Y, size.Z
	local O, OH = 30, 15 -- door opening
	local style = ({
		[1] = {
			wall = rgb(140, 48, 38),
			wallMat = M.WoodPlanks,
			floor = rgb(120, 118, 112),
			floorMat = M.Concrete,
			trim = rgb(235, 230, 220),
			accent = rgb(255, 196, 60),
		},
		[2] = {
			wall = rgb(150, 82, 60),
			wallMat = M.Brick,
			floor = rgb(70, 70, 74),
			floorMat = M.Concrete,
			trim = rgb(60, 60, 64),
			accent = rgb(255, 200, 40),
		},
		[3] = {
			wall = rgb(118, 124, 132),
			wallMat = M.DiamondPlate,
			floor = rgb(84, 86, 92),
			floorMat = M.DiamondPlate,
			trim = rgb(40, 60, 120),
			accent = rgb(40, 140, 255),
		},
		[4] = {
			wall = rgb(232, 232, 236),
			wallMat = M.SmoothPlastic,
			floor = rgb(40, 42, 48),
			floorMat = M.Marble,
			trim = rgb(30, 32, 36),
			accent = rgb(0, 230, 255),
		},
		[5] = {
			wall = rgb(18, 18, 22),
			wallMat = M.Glass,
			floor = rgb(235, 232, 226),
			floorMat = M.Marble,
			trim = rgb(212, 170, 70),
			accent = rgb(255, 196, 70),
		},
	} :: any)[tier]
	local function solid(s: Vector3, at: CFrame, colour: Color3?, mat: Enum.Material?): Part
		return box(model, s, cf * at, colour or style.wall, mat or style.wallMat, true)
	end

	-- floor, walls (door gap at the front), roof
	box(model, Vector3.new(W, 0.4, L), cf * CFrame.new(0, 0, 0), style.floor, style.floorMat).CanCollide = true
	for _, sx in { -1, 1 } do
		solid(Vector3.new(2, H, L), CFrame.new(sx * (W / 2 - 1), H / 2, 0))
	end
	solid(Vector3.new(W, H, 2), CFrame.new(0, H / 2, L / 2 - 1))
	local seg = (W - O) / 2
	for _, sx in { -1, 1 } do
		solid(Vector3.new(seg, H, 2), CFrame.new(sx * (O / 2 + seg / 2), H / 2, -L / 2 + 1))
	end
	solid(Vector3.new(O, H - OH, 2), CFrame.new(0, OH + (H - OH) / 2, -L / 2 + 1))
	-- door frame in the accent colour, a roller-door drum over it
	box(model, Vector3.new(O + 2, 1, 2.4), cf * CFrame.new(0, OH + 0.5, -L / 2 + 1), style.accent, M.Neon)
	for _, sx in { -1, 1 } do
		box(
			model,
			Vector3.new(1, OH, 2.4),
			cf * CFrame.new(sx * (O / 2 + 0.5), OH / 2, -L / 2 + 1),
			style.trim,
			M.Metal
		)
	end
	shaped(
		model,
		Enum.PartType.Cylinder,
		Vector3.new(O, 2.4, 2.4),
		cf * CFrame.new(0, OH + 2.4, -L / 2 + 2.6),
		style.trim,
		M.Metal
	)
	if tier == 1 then
		K.gable(model, cf, W, L, H, 12, rgb(70, 66, 62))
	else
		solid(Vector3.new(W + 2, 2, L + 2), CFrame.new(0, H + 1, 0), style.trim, M.Concrete)
	end

	-- the bay: a painted box where you park, tier number on the floor
	local bayW, bayL = 16, 28
	for _, sx in { -1, 1 } do
		box(model, Vector3.new(0.6, 0.1, bayL), cf * CFrame.new(sx * bayW / 2, 0.25, -2), style.accent, M.Neon)
	end
	box(model, Vector3.new(bayW, 0.1, 0.6), cf * CFrame.new(0, 0.25, -2 + bayL / 2), style.accent, M.Neon)
	-- ceiling lights
	for _, z in { -L / 4, L / 4 } do
		local strip =
			box(model, Vector3.new(W * 0.5, 0.4, 1.2), cf * CFrame.new(0, H - 0.4, z), rgb(255, 248, 230), M.Neon)
		local light = Instance.new("PointLight")
		light.Range = 40
		light.Brightness = 1.6
		light.Color = rgb(255, 244, 222)
		light.Parent = strip
	end

	-- sign over the door, facing out
	local title = string.upper(TuneGarages.Names[tier])
	sign(
		model,
		Vector3.new(math.min(W - 6, 44), 5, 0.6),
		cf * CFrame.new(0, OH + 5.2, -L / 2 - 0.4), -- Front face (-Z) points out of the door
		title,
		if tier >= 4 then rgb(10, 10, 14) else rgb(24, 24, 28),
		style.accent,
		true
	)
	sign(
		model,
		Vector3.new(12, 3, 0.4),
		cf * CFrame.new(W / 2 - 9, OH + 1.6, -L / 2 - 0.3),
		if tier == 1 then "TIER 1" else `TIER 1-{tier}`,
		rgb(20, 20, 24),
		rgb(255, 255, 255),
		true
	)

	-- Tier props (all along the side walls, out of the drive lane).
	local side = W / 2 - 6
	if tier == 1 then
		for i = 0, 3 do -- hay bales and oil drums
			solid(
				Vector3.new(6, 4, 4),
				CFrame.new(-side, 2.5 + (i % 2) * 4, 10 + math.floor(i / 2) * 5),
				rgb(205, 175, 90),
				M.Fabric
			)
		end
		for i = 0, 2 do
			shaped(
				model,
				Enum.PartType.Cylinder,
				Vector3.new(4.5, 3, 3),
				cf * CFrame.new(side, 2.7, 6 + i * 4) * CFrame.Angles(0, 0, math.pi / 2),
				rgb(40, 90, 150),
				M.Metal
			)
		end
	else
		-- workbench + tool chest
		solid(Vector3.new(4, 3.5, 14), CFrame.new(side, 2.2, L / 4), style.trim, M.Metal)
		solid(Vector3.new(4, 6, 5), CFrame.new(side, 3.4, L / 4 - 11), rgb(190, 30, 30), M.SmoothPlastic)
	end
	if tier == 2 then
		for i = 0, 2 do -- tyre stacks
			for k = 0, 2 do
				shaped(
					model,
					Enum.PartType.Cylinder,
					Vector3.new(1.6, 4.4, 4.4),
					cf * CFrame.new(-side, 1.3 + k * 1.7, 8 + i * 6) * CFrame.Angles(0, 0, math.pi / 2),
					rgb(22, 22, 24),
					M.Rubber
				)
			end
		end
	elseif tier == 3 then
		-- a two-post lift in the side bay
		for _, z in { 4, 22 } do
			solid(Vector3.new(1.6, 12, 1.6), CFrame.new(-side, 6.5, z), rgb(200, 40, 40), M.Metal)
		end
		box(model, Vector3.new(6, 0.6, 18), cf * CFrame.new(-side + 3, 5, 13), rgb(60, 60, 64), M.Metal)
	elseif tier >= 4 then
		-- turntable podium in the bay and accent strips along the floor edges
		shaped(
			model,
			Enum.PartType.Cylinder,
			Vector3.new(0.4, 26, 26),
			cf * CFrame.new(0, 0.6, -2) * CFrame.Angles(0, 0, math.pi / 2),
			style.trim,
			M.Metal
		)
		for _, sx in { -1, 1 } do
			box(model, Vector3.new(0.6, 0.6, L - 6), cf * CFrame.new(sx * (W / 2 - 2.4), 0.8, 0), style.accent, M.Neon)
		end
		-- glass shopfront beside the door
		for _, sx in { -1, 1 } do
			box(
				model,
				Vector3.new(seg - 4, H - 6, 0.6),
				cf * CFrame.new(sx * (O / 2 + seg / 2), H / 2, -L / 2 - 0.2),
				rgb(120, 170, 200),
				M.Glass
			).Transparency =
				0.4
		end
	end
	if tier == 5 then
		-- gold columns at the door, spotlights on the bay, a gold band round the roof
		for _, sx in { -1, 1 } do
			shaped(
				model,
				Enum.PartType.Cylinder,
				Vector3.new(H, 3, 3),
				cf * CFrame.new(sx * (O / 2 + 3), H / 2, -L / 2 - 2) * CFrame.Angles(0, 0, math.pi / 2),
				style.trim,
				M.Foil
			)
			local lamp = box(model, Vector3.new(2, 1, 2), cf * CFrame.new(sx * 12, H - 1, -2), style.trim, M.Neon)
			local spot = Instance.new("SpotLight")
			spot.Face = Enum.NormalId.Bottom
			spot.Angle = 50
			spot.Range = 40
			spot.Brightness = 3
			spot.Color = rgb(255, 236, 200)
			spot.Parent = lamp
		end
		box(model, Vector3.new(W + 3, 1.2, L + 3), cf * CFrame.new(0, H + 2.4, 0), style.trim, M.Foil)
		wedge(model, Vector3.new(W * 0.6, 6, 10), cf * CFrame.new(0, H + 5, -L / 2 + 6), rgb(18, 18, 22), M.Glass)
	end

	local bay: Bay = {
		name = TuneGarages.Names[tier],
		tier = tier,
		cf = cf * CFrame.new(0, H / 2, 0),
		half = Vector3.new(W / 2 - 2, H / 2, L / 2),
	}
	table.insert(bays, bay)
	SafeZones.Add(`TuneGarage_{tier}`, bay.cf, bay.half * 2 + Vector3.new(10, 10, 16))
	publish(bay.name, tier, (cf * CFrame.new(0, 0, -L / 2)).Position)
end

-- Builds the downtown garage `tier` on block `b` into `model`, door towards the city centre's
-- side of the block (the other end if that one has no street). Returns false if neither does.
function TuneGarages.Build(K: any, model: Model, b: Block, tier: number): boolean
	local cx, ca = (b.x0 + b.x1) / 2, (b.a0 + b.a1) / 2
	local d = b.a1 - b.a0
	local size = SIZES[tier]
	local towards = if ca < MapPlan.Centre.a then 1 else -1 -- +a = north (world -Z)
	for _, s in { towards, -towards } do
		local edgeA = ca + s * (d / 2 + GAP + WALK / 2)
		if MapPlan.RoadClearance(cx, edgeA, 60) < 10 then
			-- hall front at the block edge; local -Z = out of the door = world -Z * s
			local frontA = ca + s * (d / 2)
			local centreA = frontA - s * (size.Z / 2)
			local origin = Vector3.new(cx, 1, -centreA)
			local out = Vector3.new(0, 0, -s)
			local cf = CFrame.lookAt(origin, origin + out)
			buildHall(K, model, cf, tier)
			-- driveway over the gap and sidewalk, a ramp down the kerb
			K.box(
				model,
				Vector3.new(34, 1, GAP + 0.5),
				cf * CFrame.new(0, -0.4, -(size.Z / 2 + GAP / 2)),
				rgb(170, 168, 162),
				M.Concrete,
				true
			)
			K.wedge(
				model,
				Vector3.new(34, 0.6, 5),
				cf * CFrame.new(0, -0.2, -(size.Z / 2 + GAP + WALK + 2.5)),
				rgb(170, 168, 162),
				M.Concrete
			).CanCollide =
				true
			clearArea(cf * CFrame.new(0, 14, -(size.Z / 2 + GAP + WALK / 2)), Vector3.new(44, 26, GAP + WALK), model)
			return true
		end
	end
	return false
end

-- The farmland garage beside the lane behind fuel station 1 (no block out there).
function TuneGarages.BuildFarm(K: any, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "TuneGarage_1"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local size = SIZES[1]
	-- ground height: skip small things (trees, fences) on the way down
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	local y = 1
	for _ = 1, 12 do
		params.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(Vector3.new(FARM.x, 300, -FARM.a), Vector3.new(0, -600, 0), params)
		if not hit then
			break
		end
		local part = hit.Instance
		if part:IsA("BasePart") and math.max(part.Size.X, part.Size.Z) < 60 and part ~= workspace.Terrain then
			table.insert(skip, part)
		else
			y = hit.Position.Y
			break
		end
	end
	local origin = Vector3.new(FARM.x, y, -FARM.a)
	local cf = CFrame.lookAt(origin, origin + Vector3.new(0, 0, 1)) -- door south (a down) to the lane
	-- gravel yard from the lane to the door, under the whole barn
	local laneEdge = MapPlan.FarmStation.laneA + 15
	local yardFront = FARM.a - size.Z / 2
	K.box(
		model,
		Vector3.new(size.X + 16, 1, size.Z + (yardFront - laneEdge) + 6),
		CFrame.new(FARM.x, y - 0.45, -((laneEdge + FARM.a + size.Z / 2 + 6) / 2)),
		rgb(128, 120, 108),
		M.Pebble,
		true
	)
	buildHall(K, model, cf, 1)
	clearArea(CFrame.new(FARM.x, y + 15, -FARM.a), Vector3.new(size.X + 30, 30, size.Z + 30), model)
	-- The lane's fence (StreetBuilder "FenceRail", one long part per stretch) runs across the yard:
	-- cut a gap in it as wide as the yard so cars can drive in.
	local gapCentre = Vector3.new(FARM.x, y + 3, -(laneEdge + 1))
	local gapHalf = (size.X + 16) / 2
	for _, rail in workspace:GetPartBoundsInBox(CFrame.new(gapCentre), Vector3.new(size.X + 16, 10, 6)) do
		if rail.Name == "FenceRail" and rail:IsA("BasePart") and not rail:IsDescendantOf(model) then
			local length = rail.Size.Z
			local at = rail.CFrame:PointToObjectSpace(gapCentre).Z
			for _, piece in { { -length / 2, at - gapHalf }, { at + gapHalf, length / 2 } } do
				local from, to = piece[1], math.min(piece[2], length / 2)
				from = math.max(from, -length / 2)
				if to - from > 1 then
					local part = rail:Clone()
					part.Size = Vector3.new(rail.Size.X, rail.Size.Y, to - from)
					part.CFrame = rail.CFrame * CFrame.new(0, 0, (from + to) / 2)
					part.Parent = rail.Parent
				end
			end
			rail:Destroy()
		end
	end
	model.Parent = parent
end

-- The garage bay a position is in (nil outside every garage).
function TuneGarages.At(position: Vector3): Bay?
	for _, bay in bays do
		local p = bay.cf:PointToObjectSpace(position)
		if math.abs(p.X) <= bay.half.X and math.abs(p.Y) <= bay.half.Y and math.abs(p.Z) <= bay.half.Z then
			return bay
		end
	end
	return nil
end

-- Payday (Nafis's AI 2026-11-24, core loop): stunt score used to turn into cash only when you
-- escaped the police, so a player who just drives earned almost nothing. Now driving into a
-- garage while NOT wanted cashes the run out, plus a "ride bonus" that grows +10% for every
-- minute since you last banked (max +50%): keep riding to earn more, but a bust loses it all
-- and a crash loses the combo. Escaping a chase still banks the run + the escape bonus.
local RIDE_BONUS_PER_MIN = 0.10
local RIDE_BONUS_MAX = 0.50
local lastBankAt: { [Player]: number } = {}
local scoringModule: any = nil
local policeModule: any = nil
local function payday(player: Player)
	if not scoringModule then
		local ok, s = pcall(require, script.Parent:WaitForChild("Scoring"))
		local ok2, p = pcall(require, script.Parent:WaitForChild("Police"))
		if not ok or not ok2 then
			return
		end
		scoringModule, policeModule = s, p
		scoringModule.Banked:Connect(function(who: Player)
			lastBankAt[who] = os.clock()
		end)
	end
	if policeModule.GetStars(player) > 0 then
		return -- wanted: lose the cops first (that banks the run with the escape bonus)
	end
	local score = scoringModule.GetRunScore(player)
	if score <= 0 then
		return
	end
	local minutes = (os.clock() - (lastBankAt[player] or os.clock())) / 60
	local bonusPct = math.clamp(minutes * RIDE_BONUS_PER_MIN, 0, RIDE_BONUS_MAX)
	local base = math.floor(score / 9) -- Config ScorePerCash
	scoringModule.Bank(player, math.floor(base * bonusPct))
end

Players.PlayerAdded:Connect(function(player)
	lastBankAt[player] = os.clock()
end)
Players.PlayerRemoving:Connect(function(player)
	lastBankAt[player] = nil
end)

-- Player attributes GarageTier / GarageName while their car is in a garage.
function TuneGarages.Start()
	task.spawn(function()
		while true do
			task.wait(0.4)
			for _, player in Players:GetPlayers() do
				local car = Contract.GetPlayerCar(player)
				local bay = if car and #bays > 0 then TuneGarages.At(car:GetPivot().Position) else nil
				local tier = bay and bay.tier
				if player:GetAttribute("GarageTier") ~= tier then
					local entering = tier ~= nil and player:GetAttribute("GarageTier") == nil
					player:SetAttribute("GarageTier", tier)
					player:SetAttribute("GarageName", bay and bay.name)
					if entering then
						task.spawn(payday, player)
					end
				end
			end
		end
	end)
end

return TuneGarages
