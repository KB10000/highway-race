--!strict
-- Tuning garages (Abdur 2026-11-24: "tuning only inside a garage, a different garage per car
-- tier, fancier for the higher tiers"). Five drive-in shops, one per car tier (CarConfig
-- Tier 1..5), built by Server/TuneShops from Abdur's tier reference sheet (2026-11-26). A garage
-- of tier N tunes cars of tier N and below:
--   1 Barak Tunes         the west hood, between the farmland spawn and downtown (Abdur 2026-11-26:
--                         "closer but not too close to the city ... in a small hood area")
--   2 Manny & Sons Auto   downtown, south of the city, near the city spawn
--   3 Redline Motorworks  downtown, south-west
--   4 VANTABLACK          downtown, north-east
--   5 EVENT HORIZON       downtown, north-west
-- Each takes a MapPlan block (the nearest free one of its zone to its target, never a
-- hideout or a Skyline supertall), built by DistrictBuilder, the door facing the city. Every
-- garage is a safe zone and a map blip (ReplicatedStorage.TuneGarages, read by Nafis/Client/MapGui).
--
-- Private bays (Abdur 2026-11-26: "when you go into garage you get your own area where you cannot
-- hear other player cars"): a car that drives into a shop's TuneZone (just inside the door) is
-- moved, with its driver, into a bay of that tier (Server/TuneBays) built for that player alone, far above
-- the map. The car is parked (anchored) there; the server sets the player attributes
-- "GarageTier" / "GarageName" (Nafis's TuningShop only tunes while they're set, and only cars of
-- that tier and below) and "TuneBay". Client/TuneBay mutes other cars, animates the bay and sends
-- "Leave" (closing tuning, or the LEAVE button); the car comes back out of the door it went in by.
-- A wanted car, or one above the shop's tier, isn't let in: "TuneZoneMsg" says why.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Config = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config"))
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))
local CarBoxes = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("CarBoxes"))
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local SafeZones = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("SafeZones"))
local TuneBays = require(script.Parent.TuneBays)
local TuneShops = require(script.Parent.TuneShops)

local TuneGarages = {}

type Block = { zone: string, x0: number, a0: number, x1: number, a1: number }
type Garage = { name: string, tier: number, cf: CFrame, size: Vector3, doors: { TuneShops.Door }, zone: BasePart }
type Visit = { garage: Garage, car: Model, bay: Model, slot: number, exit: CFrame, lift: number }

local M = Enum.Material
local GAP = 4 -- block edge to sidewalk (MapPlan blocks sit 44 from a street's centre line)
local WALK = 12 -- sidewalk width
local BAY_BASE = Vector3.new(-6000, 1600, 6000) -- private bays: far off the map, high up
local BAY_SPACING = 400
local DOOR_SECS = 1.1 -- the door shuts behind the car before it goes to its bay (Client/TuneBay)

TuneGarages.Names = TuneShops.Names
-- Targets (MapPlan x, a): tier 1 in a hood block, 2..5 downtown; each takes the nearest free block.
local TARGETS: { [number]: { number } } = {
	[1] = { 2800, 12600 },
	[2] = { 6285, 11850 },
	[3] = { 5455, 11850 },
	[4] = { 6545, 18150 },
	[5] = { 5455, 18150 },
}
-- Farm garage centre (beside MapPlan's FarmStationLane, a 12535, 30 wide), door south to the lane.
local FARM = { x = 470, a = 12588 }

-- Hall size (W across the door, H tall, L deep) by tier.
local SIZES = TuneShops.Sizes

local garages: { Garage } = {}
local standingIn: { [Player]: Garage } = {} -- car in a shop or at its door (even one it can't be tuned at)
local markers: Folder? = nil

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Picks a block for each downtown garage: block index -> tier. `usable(i, b)` vetoes blocks
-- (hideouts, supertalls). Pure and deterministic: every server picks the same blocks.
function TuneGarages.Choose(blocks: { Block }, usable: (number, Block) -> boolean): { [number]: number }
	local chosen: { [number]: number } = {}
	for tier = 1, 5 do
		local zone = if tier == 1 then "Hood" else "Downtown"
		local target = TARGETS[tier]
		local best, bestD = nil, math.huge
		for i, b in blocks do
			if b.zone == zone and not chosen[i] and math.min(b.x1 - b.x0, b.a1 - b.a0) >= 150 then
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

local function publish(name: string, tier: number, position: Vector3, facing: Vector3)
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
	entry:SetAttribute("Facing", facing) -- out of the door (Shared/SpawnPoints parks spawns there)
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

-- The street shop of `tier` at `cf` (origin on the ground at the hall's centre, local -Z out of
-- the door), inside `model`. `_K` (DistrictBuilder's part kit) is unused: TuneShops has its own.
local function buildHall(_K: any, model: Model, cf: CFrame, tier: number)
	local info = TuneShops.Build(tier, cf, false)
	info.model.Parent = model
	local size = info.size
	local garage: Garage = {
		name = TuneGarages.Names[tier],
		tier = tier,
		cf = cf,
		size = size,
		doors = info.doors,
		zone = info.zone :: BasePart,
	}
	table.insert(garages, garage)
	SafeZones.Add(`TuneGarage_{tier}`, cf * CFrame.new(0, size.Y / 2, -6), size + Vector3.new(10, 10, 28))
	publish(garage.name, tier, (cf * CFrame.new(info.doors[1].x, 0, -size.Z / 2)).Position, cf.LookVector)
end

-- The span of a shop's door(s) across its front: centre x and width.
local function doorSpan(tier: number): (number, number)
	local x0, x1 = math.huge, -math.huge
	for _, d in TuneShops.Doors[tier] do
		x0, x1 = math.min(x0, d.x - d.w / 2), math.max(x1, d.x + d.w / 2)
	end
	return (x0 + x1) / 2, x1 - x0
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
			-- driveway over the gap and sidewalk in front of the door(s), a ramp down the kerb
			local dx, dw = doorSpan(tier)
			dw += 8
			K.box(
				model,
				Vector3.new(dw, 1, GAP + 0.5),
				cf * CFrame.new(dx, -0.4, -(size.Z / 2 + GAP / 2)),
				rgb(170, 168, 162),
				M.Concrete,
				true
			)
			K.wedge(
				model,
				Vector3.new(dw, 0.6, 5),
				cf * CFrame.new(dx, -0.2, -(size.Z / 2 + GAP + WALK + 2.5)),
				rgb(170, 168, 162),
				M.Concrete
			).CanCollide =
				true
			clearArea(
				cf * CFrame.new(dx, 14, -(size.Z / 2 + GAP + WALK / 2)),
				Vector3.new(dw + 10, 26, GAP + WALK),
				model
			)
			return true
		end
	end
	return false
end

-- Fallback only: the tier-1 garage on the farmland lane behind fuel station 1, when no hood
-- block took it (it lives in the west hood since 2026-11-26).
function TuneGarages.BuildFarm(K: any, parent: Instance)
	for _, g in garages do
		if g.tier == 1 then
			return
		end
	end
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
	local base = math.floor(score / Config.Scoring.ScorePerCash)
	scoringModule.Bank(player, math.floor(base * bonusPct))
end

Players.PlayerAdded:Connect(function(player)
	lastBankAt[player] = os.clock()
end)
Players.PlayerRemoving:Connect(function(player)
	lastBankAt[player] = nil
end)

------------------------------------------------------------------------------------------------
-- Private bays

local visits: { [Player]: Visit } = {}
local slotsUsed: { [number]: boolean } = {}
local leaving: { [Player]: number } = {} -- since when: put back inside a shop's door, not driven out of it yet
local entering: { [Player]: boolean } = {}
local bayFolder: Folder? = nil

-- The car pivot's height above the car's lowest point (so it can be set down on a floor).
local function pivotHeight(car: Model): number
	local boxCf, boxSize = car:GetBoundingBox()
	local rel = car:GetPivot():ToObjectSpace(boxCf)
	return math.clamp(boxSize.Y / 2 - rel.Y, 0, 12)
end

local function setDown(car: Model, at: CFrame, lift: number)
	car:PivotTo(at * CFrame.new(0, lift + 0.15, 0))
end

local function leave(player: Player)
	local visit = visits[player]
	if not visit then
		return
	end
	visits[player] = nil
	leaving[player] = os.clock()
	-- Attributes first: Client/TuneBay stops animating the car before it is moved out.
	player:SetAttribute("TuneBay", nil)
	player:SetAttribute("GarageTier", nil)
	player:SetAttribute("GarageName", nil)
	local car = visit.car
	if car.Parent and Contract.GetPlayerCar(player) == car then
		pcall(player.RequestStreamAroundAsync, player, visit.exit.Position, 5)
		task.wait(0.15)
	end
	if car.Parent then
		-- Inside the shut door, facing out: it opens for you. Outside it if somebody stands there.
		local exit = visit.exit
		local half = car:GetExtentsSize() / 2
		local deep = math.max(half.X, half.Z)
		local inside = exit * CFrame.new(0, 0, 14 + 4 + deep)
		for _, box in CarBoxes.List() do
			if
				box.model ~= car
				and (box.position - inside.Position).Magnitude < 60
				and CarBoxes.Overlaps(inside.Position, inside.LookVector, 5, deep + 2, box)
			then
				inside = exit
				break
			end
		end
		setDown(car, inside, visit.lift)
		local body = car.PrimaryPart
		if body and not car:GetAttribute("Parked") then
			body.AssemblyLinearVelocity = Vector3.zero
			body.AssemblyAngularVelocity = Vector3.zero
			body.Anchored = false
			pcall(body.SetNetworkOwner, body, player)
		end
		-- On foot in the bay (got out of the car): out you come too, beside the car.
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local seat = car:FindFirstChildOfClass("VehicleSeat")
		if character and humanoid and seat and humanoid.SeatPart ~= seat then
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - visit.bay:GetPivot().Position).Magnitude < 200 then
				character:PivotTo(visit.exit * CFrame.new(-car:GetExtentsSize().X / 2 - 4, 3, 0))
			end
		end
	end
	visit.bay:Destroy()
	slotsUsed[visit.slot] = nil
end

-- Why `player` can't go into `garage` with `car` right now, or nil.
local function refused(player: Player, car: Model, garage: Garage): string?
	if Contract.IsWanted(player) then
		return "Lose the cops before you tune"
	end
	local id = car:GetAttribute("VehicleId")
	local vehicle = if typeof(id) == "string" then CarConfig.Vehicles[id] else nil
	local carTier = vehicle and (vehicle :: any).Tier or 1
	if carTier > garage.tier then
		return `Your car needs a tier {carTier} shop (this one is tier {garage.tier})`
	end
	return nil
end

local function enter(player: Player, car: Model, garage: Garage)
	local body = car.PrimaryPart
	if not body then
		return
	end
	-- Stop, let the door shut behind the car, then go to the bay.
	body.AssemblyLinearVelocity = Vector3.zero
	body.AssemblyAngularVelocity = Vector3.zero
	body.Anchored = true
	car:SetAttribute(Contract.Attributes.Speed, 0)
	player:SetAttribute("TuneZoneMsg", nil)
	player:SetAttribute("TuneEntering", true)
	task.wait(DOOR_SECS)
	player:SetAttribute("TuneEntering", nil)
	if not car.Parent or not player.Parent or Contract.GetPlayerCar(player) ~= car then
		return
	end
	local slot = 1
	while slotsUsed[slot] do
		slot += 1
	end
	slotsUsed[slot] = true
	if not bayFolder then
		local f = Instance.new("Folder")
		f.Name = "TuneBays"
		f.Parent = workspace
		bayFolder = f
	end
	local bay, spot =
		TuneBays.Build(garage.tier, garage.name, CFrame.new(BAY_BASE + Vector3.new(slot * BAY_SPACING, 0, 0)))
	bay.Name = `Bay_{player.UserId}`
	bay.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	bay:SetAttribute("Owner", player.UserId)
	bay.Parent = bayFolder
	-- Out again by the door nearest to where the car came in, facing the street.
	local here = garage.cf:PointToObjectSpace(car:GetPivot().Position)
	local door = garage.doors[1]
	for _, d in garage.doors do
		if math.abs(d.x - here.X) < math.abs(door.x - here.X) then
			door = d
		end
	end
	local visit: Visit = {
		garage = garage,
		car = car,
		bay = bay,
		slot = slot,
		exit = garage.cf * CFrame.new(door.x, 0, -(garage.size.Z / 2 + 14)),
		lift = pivotHeight(car),
	}
	visits[player] = visit
	pcall(player.RequestStreamAroundAsync, player, spot.Position, 5)
	if visits[player] ~= visit or not car.Parent then
		return
	end
	setDown(car, spot, visit.lift)
	player:SetAttribute("GarageTier", garage.tier)
	player:SetAttribute("GarageName", garage.name)
	player:SetAttribute("TuneBay", true)
	task.spawn(payday, player)
end

-- Server side of the bays: the TuneZone check (4 times a second),
-- leaving, and cleaning up after cars that vanish.
function TuneGarages.Start()
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Abdur_TuneBay"
	remote.Parent = ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Remotes")
	remote.OnServerEvent:Connect(function(player: Player, action: any)
		if action == "Leave" and visits[player] then
			task.spawn(leave, player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = nil
		task.spawn(leave, player)
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			-- cars that left their bay some other way (reset, wreck, despawn)
			for player, visit in visits do
				if not visit.car.Parent or Contract.GetPlayerCar(player) ~= visit.car then
					task.spawn(leave, player)
				end
			end
			if #garages == 0 then
				continue
			end
			-- Which TuneZone each car's pivot is in (a box test per shop; the car body may not
			-- take part in spatial queries, so no GetPartBoundsInBox).
			-- `atDoor` reaches 18 studs out in front of the doors: the doors stay shut for a car that
			-- isn't let in, so that is where it hears why.
			local inZone: { [Player]: Garage } = {}
			local atDoor: { [Player]: Garage } = {}
			for _, player in Players:GetPlayers() do
				local car = Contract.GetPlayerCar(player)
				if car and not visits[player] then
					local pos = car:GetPivot().Position
					for _, garage in garages do
						local zone = garage.zone
						local p = zone.CFrame:PointToObjectSpace(pos)
						local half = zone.Size / 2
						if math.abs(p.X) <= half.X + 2 and math.abs(p.Y) <= half.Y and p.Z <= half.Z and p.Z >= -half.Z - 20 then
							atDoor[player] = garage
						end
						if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
							inZone[player] = garage
							break
						end
					end
				end
			end
			standingIn = atDoor
			for _, player in Players:GetPlayers() do
				local garage = atDoor[player]
				player:SetAttribute("TuneWanted", Contract.IsWanted(player) or nil) -- keeps the doors shut (Client/TuneBay)
				local at = visits[player] ~= nil or garage ~= nil
				if not garage and os.clock() - (leaving[player] or 0) > 6 then -- (6 s: the move out of the bay)
					leaving[player] = nil
				end
				if (player:GetAttribute("AtTuneShop") == true) ~= at then
					player:SetAttribute("AtTuneShop", at or nil) -- Client/CarRepair: REPAIR CAR button
				end
				local car = Contract.GetPlayerCar(player)
				if garage and car and not leaving[player] and not entering[player] then
					local why = refused(player, car, garage)
					player:SetAttribute("TuneZoneMsg", why)
					local past = garage.cf:PointToObjectSpace(car:GetPivot().Position).Z + garage.size.Z / 2
					local body = car.PrimaryPart
					-- Right through the door, or stopped with its nose in.
					local isIn = inZone[player] and (past > 12 or past > 6 and body ~= nil and body.AssemblyLinearVelocity.Magnitude < 2)
					if not why and isIn and not car:GetAttribute(Contract.Attributes.Wrecked) then
						entering[player] = true
						task.spawn(function()
							local ok, problem = pcall(enter, player, car, garage)
							entering[player] = nil
							if not ok then
								warn(`[TuneGarages] {problem}`)
							end
						end)
					end
				elseif not garage and player:GetAttribute("TuneZoneMsg") ~= nil then
					player:SetAttribute("TuneZoneMsg", nil)
				end
			end
		end
	end)
end

-- Is the player's car in a tune shop (its private bay, or a shop's drive-in zone)? Every shop
-- repairs every car, whatever tier it tunes (Server/CarRepair).
function TuneGarages.AtShop(player: Player): boolean
	return visits[player] ~= nil or standingIn[player] ~= nil
end

-- Studio / tests: the player's current bay model, if any.
function TuneGarages.BayOf(player: Player): Model?
	local visit = visits[player]
	return visit and visit.bay
end

return TuneGarages
