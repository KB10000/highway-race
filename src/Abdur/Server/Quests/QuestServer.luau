--!strict
-- Quest Board, the server side: Cash Runs (Abdur's Quest Board spec 2026-12-22, Phase 1).
-- One mission per player: Accepted (drive to the seller) > Pickup (hold to load) > Chase (lose the
-- cops) > Clean (drop-off open) > Dropoff (in the zone) > Done | Failed. This script decides all of
-- it; the client only asks ("Accept", "Load", "Abandon") and draws. Numbers: Shared/Quests/
-- QuestConfig. Maths: QuestMath. Modifiers: Scenarios.
--   * Police: the normal system (Police.SetStars / SetSpawnRing / SetFloor / CopNear).
--   * GPS: the player attributes the hood jobs use (AbdurJobTarget / Area / Held), which
--     Nafis/Client/MapGui already routes to. "AbdurQuest" (mission id) marks them as ours.
--   * The vans are real and solid for everyone (Quests/QuestVan); each client adds its own seller,
--     signs and zone (Client/Quests). The bags on the car are server parts too.
--   * Saved: the streak only (Progression "Quests").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Highway = Contract.Highway
local Jobs = require(AbdurShared.Jobs)
local MapPlan = require(AbdurShared.MapPlan)
local MapRoute = require(AbdurShared.MapRoute)
local Names = require(AbdurShared.Names)
local QuestConfig = require(AbdurShared.Quests.QuestConfig)
local QuestMath = require(AbdurShared.Quests.QuestMath)
local Scenarios = require(AbdurShared.Quests.Scenarios)
local Abdur = script.Parent.Parent
local Hideouts = require(Abdur.Hideouts)
local JobBoards = require(Abdur.JobBoards)
local Police = require(Abdur.Police)
local Progression = require(Abdur.Progression)
local Scoring = require(Abdur.Scoring)
local QuestVan = require(script.Parent.QuestVan)

local QuestServer = {}

local TICK = QuestConfig.Server.Tick
local SPEEDING_FOR = 0.5 -- seconds over the limit before a patrol reacts (Clean Pickup)
local SAVE_KEY = "Quests"
local BOARD_TAG = "QuestBoard"
local toMph = Contract.Units.StudsPerSecondToMph

type Place = QuestVan.Place -- ground point, heading along the kerb, toward the block
type Mission = {
	id: string,
	card: QuestMath.Card,
	scenario: Scenarios.Scenario,
	phase: string,
	pickup: Place,
	drop: Place,
	base: number, -- full-load base payout, fixed at the accept
	bags: number,
	holding: boolean,
	loadFrom: number, -- os.clock() when the current bag's loading started
	tipped: boolean, -- the cops were called on this loading
	pickedAt: number?,
	deadline: number,
	late: boolean,
	cleanFor: number,
	cleanAt: number?, -- first time clean
	bonusEnds: number,
	bonusWindow: number,
	quietUntil: number, -- nothing makes the player wanted before this (they just lost the cops)
	unspotted: boolean,
	everWanted: boolean,
	jammed: number, -- seconds in a jammer zone
	tracker: boolean,
	inZone: boolean,
	entryMph: number,
	stopped: number,
	lostFor: number,
	lastPos: Vector3?,
	lastAt: number,
	lockUntil: number, -- teleport debt: nothing is handed over before this
	damageFrom: number,
	damage: number,
	chaseMisses: number,
	misses: number,
	topMph: number,
	peak: number,
	watched: boolean,
	fastFor: number, -- seconds over the limit near a watched drop-off
	van: Model?, -- the one parked for this step
	bagModel: Model?,
	sentKey: string,
	noteAt: number,
}
type Session = {
	cards: { QuestMath.Card },
	used: { [string]: string }, -- card id -> "Done" | "Failed" | "Abandoned"
	madeAt: number,
	cooldownUntil: number,
	streak: number, -- until the save is readable
	mission: Mission?,
	tokens: number,
	tokensAt: number,
	dry: boolean?, -- Studio tests: pay and save nothing
}

local sessions: { [Player]: Session } = {}
local requestRemote: RemoteEvent
local updateRemote: RemoteEvent
local completeRemote: RemoteEvent

------------------------------------------------------------------------------------------------
-- Player helpers

local function getSession(player: Player): Session
	local s = sessions[player]
	if not s then
		s = {
			cards = {},
			used = {},
			madeAt = -math.huge,
			cooldownUntil = 0,
			streak = 0,
			tokens = QuestConfig.Server.RemoteBurst,
			tokensAt = os.clock(),
		}
		sessions[player] = s
	end
	return s
end

local function carBody(player: Player): (Model?, BasePart?)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if car and body and car:IsDescendantOf(workspace) then
		return car, body
	end
	return nil, nil
end

local function playerPos(player: Player): Vector3?
	local _, body = carBody(player)
	if body then
		return body.Position
	end
	local root = player.Character and player.Character.PrimaryPart
	return root and root.Position
end

local function carTier(player: Player): number
	local car = carBody(player)
	local ok, vehicle = pcall(function()
		return CarConfig.GetVehicle(car and car:GetAttribute("VehicleId"))
	end)
	return if ok and vehicle then math.clamp(vehicle.Tier or 1, 1, 5) else 1
end

local function level(player: Player): number
	return tonumber(player:GetAttribute("AbdurLevel")) or 1
end

local function getStreak(player: Player, session: Session): number
	local saved = not session.dry and Progression.GetSaved(player, SAVE_KEY)
	if saved then
		return if typeof(saved.streak) == "number" then math.max(0, math.floor(saved.streak)) else 0
	end
	return session.streak
end

local function setStreak(player: Player, session: Session, streak: number)
	session.streak = streak
	local saved = not session.dry and Progression.GetSaved(player, SAVE_KEY)
	if saved then
		saved.streak = streak
		saved.best = math.max(tonumber(saved.best) or 0, streak)
		Progression.SetSaved(player, SAVE_KEY, saved)
	end
end

local function note(player: Player, text: string, tone: string?)
	updateRemote:FireClient(player, "Note", text, tone)
end

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

------------------------------------------------------------------------------------------------
-- The board

local function avoidPoints(): { { number } }
	local out = {}
	for _, name in { "Hideouts", "TuneGarages" } do
		local folder = ReplicatedStorage:FindFirstChild(name)
		for _, m in if folder then folder:GetChildren() else {} do
			local at = m:GetAttribute("Position")
			if typeof(at) == "Vector3" then
				table.insert(out, { at.X, -at.Z })
			end
		end
	end
	return out
end

local function refreshBoard(player: Player, session: Session)
	local now = os.clock()
	if session.mission or now - session.madeAt < QuestConfig.Board.RefreshSeconds then
		return
	end
	local graph = JobBoards.Graph()
	local at = playerPos(player)
	if not graph or not at then
		return
	end
	local seed = (player.UserId * 31 + math.floor(os.time() / 7)) % 2147483646
	local cards = QuestMath.board(QuestConfig, Scenarios, Jobs, MapPlan.Get(), function(fx, fa, tx, ta)
		return MapRoute.Find(graph, fx, fa, tx, ta)
	end, at.X, -at.Z, level(player), seed, avoidPoints())
	session.cards, session.used, session.madeAt = cards, {}, now
end

local function basePay(card: QuestMath.Card, scenario: Scenarios.Scenario, tier: number): number
	return QuestMath.base(QuestConfig.Pay, tier, card.risk, card.length, scenario.pay)
end

local function sendBoard(player: Player, open: boolean)
	local session = getSession(player)
	refreshBoard(player, session)
	local now = os.clock()
	local tier, lvl = carTier(player), level(player)
	local streak = getStreak(player, session)
	local bonus = QuestMath.streakBonus(QuestConfig.Pay, streak + 1)
	local cards = {}
	for i, card in session.cards do
		local scenario = Scenarios.Get(card.scenario)
		local low, high = 0, 0
		if scenario then
			local pay = basePay(card, scenario, tier)
			low, high = QuestMath.range(QuestConfig.Pay, pay, scenario.stealth or 0)
		end
		local pickup, drop = card.pickup, card.drop
		cards[i] = {
			id = card.id,
			kind = card.kind,
			title = card.title,
			giver = QuestConfig.Givers[card.giver].name,
			scenario = card.scenario,
			risk = card.risk,
			from = pickup and pickup.area,
			to = drop and drop.area,
			length = card.length,
			time = card.time,
			level = card.level,
			low = low * (1 + bonus),
			high = high * (1 + bonus),
			state = if card.locked
				then "Soon"
				elseif session.used[card.id] then session.used[card.id]
				elseif session.mission and session.mission.id == card.id then "Active"
				elseif lvl < card.level then "Level"
				else "Open",
		}
	end
	updateRemote:FireClient(player, "Board", {
		cards = cards,
		streak = streak,
		refreshIn = math.max(0, session.madeAt + QuestConfig.Board.RefreshSeconds - now),
		cooldown = math.max(0, session.cooldownUntil - now),
	}, open)
end

------------------------------------------------------------------------------------------------
-- Spots: a clear parking place by the kerb (Quests/QuestVan)

local BEIGE, BLACK = Color3.fromRGB(196, 190, 176), Color3.fromRGB(14, 14, 16)

local function settle(spot: QuestMath.Spot): Place
	local dir = Vector3.new(spot.dir[1], 0, -spot.dir[2]).Unit
	local side = Vector3.new(spot.side[1], 0, -spot.side[2]).Unit
	return (QuestVan.Settle(Vector3.new(spot.x, 0, -spot.a), dir, side))
end

------------------------------------------------------------------------------------------------
-- Bags on the car: 3 parts each (at most 12), welded to the roof, no physics of their own

local BAG = Vector3.new(1.35, 1.1, 2.4) -- a duffel: width, height, length
local ROLL = CFrame.Angles(0, math.rad(90), 0) -- a cylinder lies along its X axis
local SLOTS =
	{ Vector3.new(-0.95, 0, 0), Vector3.new(0.95, 0, 0), Vector3.new(-0.95, 0, 2.6), Vector3.new(0.95, 0, 2.6) }

local function plainPart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = name, size, color, material
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

local function showBags(player: Player, mission: Mission)
	local car, body = carBody(player)
	local old = mission.bagModel
	if not car or not body then
		return
	end
	if old and old.Parent == car and old:GetAttribute("Bags") == mission.bags then
		return
	end
	if old then
		old:Destroy()
		mission.bagModel = nil
	end
	if mission.bags <= 0 then
		return
	end
	local model = Instance.new("Model")
	model.Name = "QuestBags"
	model:SetAttribute("Bags", mission.bags)
	local pivot = car:GetPivot()
	local _, size = car:GetBoundingBox()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { car }
	-- The bodywork is in its own collision group; a default ray falls through to the floor pan.
	local skin = car:FindFirstChild("Hitbox") or car:FindFirstChild("Body")
	if skin and skin:IsA("BasePart") then
		params.CollisionGroup = skin.CollisionGroup
	end
	for i = 1, math.min(mission.bags, #SLOTS) do
		local slot = SLOTS[i]
		-- Sit on the bodywork under this spot (the roof, or the boot behind it).
		local above = pivot * CFrame.new(slot.X, size.Y + 4, slot.Z)
		local hit = workspace:Raycast(above.Position, -pivot.UpVector * (size.Y + 8), params)
		local top = if hit then pivot:PointToObjectSpace(hit.Position).Y else size.Y / 2
		local bag = plainPart("Bag", Vector3.new(BAG.Z, BAG.Y, BAG.X), Color3.fromRGB(52, 58, 46), Enum.Material.Fabric)
		bag.Shape = Enum.PartType.Cylinder
		bag.CFrame = pivot * CFrame.new(slot.X, top + BAG.Y / 2 + 0.02, slot.Z) * ROLL
		weld(body, bag)
		for _, x in { -0.6, 0.6 } do
			local strap = plainPart(
				"Strap",
				Vector3.new(0.2, BAG.Y + 0.08, BAG.X + 0.08),
				Color3.fromRGB(26, 26, 28),
				Enum.Material.Fabric
			)
			strap.Shape = Enum.PartType.Cylinder
			strap.CFrame = bag.CFrame * CFrame.new(x, 0, 0)
			weld(bag, strap)
			strap.Parent = model
		end
		bag.Parent = model
	end
	model.Parent = car
	mission.bagModel = model
end

-- Handed over: the bags fly from the roof to the van's back doors, one after another.
local function throwBags(mission: Mission)
	local strapped = mission.bagModel
	if not strapped then
		return
	end
	mission.bagModel = nil
	-- Loose copies fly, never the strapped ones: the driver's machine can still have the weld when
	-- the bag moves, and then the whole car is dragged along (it went under the map, 2026-12-24).
	local model = strapped:Clone()
	strapped:Destroy()
	local place = mission.drop
	local doors = place.at - place.dir * 11.5 + Vector3.new(0, 4, 0)
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	model.Parent = workspace
	local bags = {}
	for _, d in model:GetChildren() do
		if d.Name == "Bag" and d:IsA("BasePart") then
			table.insert(bags, { part = d, from = d.Position })
		end
	end
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			-- A strap flies with the bag it is round (the nearest one), in the same arc.
			local order, from = 1, d.Position
			local near = math.huge
			for i, bag in bags do
				local gap = (d.Position - bag.from).Magnitude
				if gap < near then
					near, order, from = gap, i, bag.from
				end
			end
			local offset = d.Position - from
			local first = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, order * 0.1)
			local top = from:Lerp(doors, 0.45) + Vector3.new(0, 5, 0)
			local up = TweenService:Create(d, first, { Position = top + offset })
			up.Completed:Once(function()
				TweenService:Create(d, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Position = doors + offset * 0.4,
					Size = d.Size * 0.4,
				}):Play()
			end)
			up:Play()
		end
	end
	task.delay(1.2, function()
		model:Destroy()
	end)
end

------------------------------------------------------------------------------------------------
-- What the client sees

local function jamSpot(position: Vector3): (Vector3?, string)
	local best, bestD, name = nil, math.huge, "hideout"
	local folder = ReplicatedStorage:FindFirstChild("Hideouts")
	for _, m in if folder then folder:GetChildren() else {} do
		local at = m:GetAttribute("Position")
		if typeof(at) == "Vector3" and flat(at, position) < bestD then
			best, bestD, name = at, flat(at, position), m.Name
		end
	end
	return best, name
end

local function inJammer(position: Vector3): boolean
	if Hideouts.Contains(position) then
		return true
	end
	local along = Highway.GetDistanceAlong(position)
	return along > MapPlan.Tunnel[1]
		and along < MapPlan.Tunnel[2]
		and math.abs(Highway.GetLateralOffset(position)) < 160
end

local function send(player: Player, mission: Mission, force: boolean?)
	local now = os.clock()
	local scenario = mission.scenario
	local phase = mission.phase
	local target: Vector3?, area = nil, ""
	local card = mission.card
	if phase == "Accepted" or phase == "Pickup" then
		target, area = mission.pickup.at, (card.pickup :: any).area
	elseif phase == "Clean" or phase == "Dropoff" then
		target, area = mission.drop.at, (card.drop :: any).area
	elseif mission.tracker then
		local at = playerPos(player)
		if at then
			target, area = jamSpot(at)
		end
	end
	local load = 0
	if phase == "Pickup" and mission.holding then
		local need = scenario.perBag or QuestConfig.Pickup.LoadSeconds
		load = math.clamp((now - mission.loadFrom) / need, 0, 1)
	end
	local hand = if phase == "Dropoff" then math.clamp(mission.stopped / QuestConfig.Dropoff.StopSeconds, 0, 1) else 0
	local jam = if mission.tracker then math.clamp(mission.jammed / (scenario.jamSeconds or 5), 0, 1) else 0
	local wanted = phase == "Accepted" and Police.GetStars(player) > 0
	local gps = target and Vector3.new(target.X, 0, target.Z)
	if player:GetAttribute("AbdurJobTarget") ~= gps then
		player:SetAttribute("AbdurJobArea", area)
		player:SetAttribute("AbdurJobTarget", gps)
	end
	local key = table.concat({
		phase,
		mission.bags,
		math.floor(load * 20),
		math.floor(hand * 20),
		math.floor(jam * 20),
		tostring(mission.late),
		tostring(mission.tracker),
		tostring(mission.watched),
		tostring(wanted),
		tostring(gps),
		mission.chaseMisses,
	}, "|")
	if key == mission.sentKey and not force then
		return
	end
	mission.sentKey = key
	local clock = workspace:GetServerTimeNow() - now
	local atRisk = QuestMath.payout(QuestConfig.Pay, mission.base, 0, {
		bags = mission.bags,
		bagsTotal = card.bags,
		late = mission.late,
		timeLeft = 0,
		unspotted = false,
		neverWanted = false,
		nearMisses = 0,
		damage = 0,
		streak = 0,
	})
	updateRemote:FireClient(player, "Mission", {
		id = mission.id,
		phase = phase,
		title = card.title,
		giver = card.giver,
		scenario = scenario.id,
		area = area,
		target = target,
		pickup = mission.pickup,
		drop = if phase == "Clean" or phase == "Dropoff" then mission.drop else nil,
		bags = mission.bags,
		bagsTotal = card.bags,
		atRisk = atRisk,
		tracker = mission.tracker,
		watched = mission.watched,
		wanted = wanted,
		loading = load,
		handing = hand,
		jamming = jam,
		holdSeconds = (scenario.perBag or QuestConfig.Pickup.LoadSeconds)
			* (if scenario.perBag then card.bags - mission.bags else 1),
		late = mission.late,
		ends = if mission.pickedAt then mission.deadline + clock else nil,
		quietEnds = if mission.quietUntil > now then mission.quietUntil + clock else nil,
		bonusEnds = if mission.cleanAt and not mission.late then mission.bonusEnds + clock else nil,
	})
end

------------------------------------------------------------------------------------------------
-- Mission life

local FAIL_TEXT = {
	Busted = "Busted. The cops took every bag.",
	Lost = "The car is gone, and the bags with it.",
	Late = "Too late. The buyer left town.",
	Abandoned = "Mission abandoned.",
}

local function clearMission(player: Player, session: Session)
	local mission = session.mission
	if not mission then
		return
	end
	session.mission = nil
	if mission.bagModel then
		mission.bagModel:Destroy()
	end
	QuestVan.Retire(mission.van, player)
	mission.van = nil
	Police.SetFloor(player, nil)
	Police.SetEase(player, nil)
	if os.clock() < mission.quietUntil then
		Police.SetCalm(player, 0)
	end
	for _, name in { "AbdurJobTarget", "AbdurJobArea", "AbdurJobHeld", "AbdurQuest" } do
		player:SetAttribute(name, nil)
	end
	if player.Parent then
		updateRemote:FireClient(player, "Mission", nil)
	end
end

local function summary(mission: Mission): { [string]: any }
	local now = os.clock()
	return {
		title = mission.card.title,
		giver = mission.card.giver,
		scenario = mission.scenario.name,
		seconds = if mission.pickedAt then now - mission.pickedAt else 0,
		topMph = math.floor(mission.topMph),
		nearMisses = mission.misses,
		wanted = mission.peak,
	}
end

local function fail(player: Player, reason: string)
	local session = sessions[player]
	local mission = session and session.mission
	if not session or not mission then
		return
	end
	mission.phase = "Failed"
	session.used[mission.id] = if reason == "Abandoned" then "Abandoned" else "Failed"
	clearMission(player, session)
	if reason == "Abandoned" then
		session.cooldownUntil = os.clock() + QuestConfig.Board.AbandonCooldown
	elseif player.Parent then
		setStreak(player, session, 0)
	end
	if player.Parent then
		local payload = summary(mission)
		payload.ok = false
		payload.reason = reason
		payload.text = FAIL_TEXT[reason] or reason
		payload.streak = getStreak(player, session)
		completeRemote:FireClient(player, payload)
	end
end

local function complete(player: Player, session: Session, mission: Mission)
	local now = os.clock()
	local streak = getStreak(player, session)
	local total, rows = QuestMath.payout(QuestConfig.Pay, mission.base, mission.scenario.stealth or 0, {
		bags = mission.bags,
		bagsTotal = mission.card.bags,
		late = mission.late,
		timeLeft = (mission.bonusEnds - now) / mission.bonusWindow,
		unspotted = mission.unspotted,
		neverWanted = not mission.everWanted,
		nearMisses = mission.chaseMisses,
		damage = mission.damage,
		streak = streak,
	})
	local xp = QuestConfig.Pay.XpBase + QuestConfig.Pay.XpPerRisk * mission.card.risk
	if mission.late then
		xp = math.floor(xp / 2)
	end
	-- Closed before anything is paid: it can't pay twice.
	mission.phase = "Done"
	session.used[mission.id] = "Done"
	throwBags(mission)
	clearMission(player, session)
	setStreak(player, session, streak + 1)
	if not session.dry then
		Contract.AwardCash(player, total, "earned")
		Progression.AddXp(player, xp)
	end
	local payload = summary(mission)
	payload.ok = true
	payload.rows = rows
	payload.total = total
	payload.xp = xp
	payload.streak = streak + 1
	-- The card waits for the bags to land in the van.
	task.delay(1.1, function()
		if player.Parent then
			completeRemote:FireClient(player, payload)
		end
	end)
end

local function setPhase(mission: Mission, phase: string): boolean
	if mission.phase == phase or not QuestMath.canMove(mission.phase, phase) then
		return false
	end
	mission.phase = phase
	return true
end

local function callCops(player: Player, mission: Mission)
	local chase = QuestConfig.Chase
	local stars = math.clamp(mission.card.risk, 2, 4)
	local ease = QuestConfig.Ease
	Police.SetCalm(player, 0)
	Police.SetSpawnRing(player, chase.SpawnMin, chase.SpawnMax, chase.SpawnWindow)
	Police.SetEase(player, {
		escape = ease.escape,
		arrive = ease.arrive,
		drain = ease.drain,
		sight = ease.sight,
		speed = ease.speed,
		lose = ease.lose,
		cruisers = ease.cruisers,
		airStars = ease.airStars,
		maxStars = stars + ease.ExtraStars,
	})
	Police.SetStars(player, stars)
	mission.everWanted = true
end

local function becomeClean(player: Player, mission: Mission, now: number)
	if not setPhase(mission, "Clean") then
		return
	end
	local quiet = QuestConfig.Chase.QuietAgain
	if not mission.cleanAt then
		mission.cleanAt = now
		-- The buyer parks now, so nobody has seen the van before.
		if not mission.van then
			mission.drop = settle(mission.card.drop :: QuestMath.Spot)
			mission.van = QuestVan.Park(mission.drop, BLACK)
		end
		local at = playerPos(player) or mission.pickup.at
		local graph = JobBoards.Graph()
		local route = graph and MapRoute.Find(graph, at.X, -at.Z, mission.drop.at.X, -mission.drop.at.Z)
		local length = if route then route.length else flat(at, mission.drop.at) * 1.3
		mission.bonusWindow = QuestConfig.Time.BonusBase + length / QuestConfig.Time.BonusSpeed
		mission.bonusEnds = now + mission.bonusWindow
		quiet = mission.bonusWindow
	end
	if mission.everWanted then
		mission.quietUntil = now + quiet
		Police.SetCalm(player, quiet)
		note(player, `You lost them! Cops are off you for {math.floor(quiet)} s: drop it off`, "Good")
	end
end

-- Loading is over (full, or the player drove off with part of it).
local function leavePickup(player: Player, mission: Mission, now: number)
	mission.holding = false
	mission.pickedAt = now
	mission.deadline = now + mission.card.time
	QuestVan.Retire(mission.van, player)
	mission.van = nil
	local car = carBody(player)
	mission.damageFrom = if car then tonumber(car:GetAttribute("Damage")) or 0 else 0
	local scenario = mission.scenario
	if scenario.heat == "Pickup" then
		callCops(player, mission)
		if scenario.tracker then
			mission.tracker = true
			Police.SetFloor(player, scenario.tracker)
		end
	end
	if scenario.heat == "Approach" then
		note(player, "Nobody saw you. Keep it that way.", "Good")
		becomeClean(player, mission, now)
	else
		setPhase(mission, "Chase")
		note(player, "DISPATCH: cash bags on the move, all units respond", "Radio")
	end
end

local function accept(player: Player, id: string)
	local session = getSession(player)
	local now = os.clock()
	if session.mission then
		note(player, "One mission at a time", "Bad")
		return
	end
	if player:GetAttribute("AbdurJobEnds") then
		note(player, "Finish your delivery job first", "Bad")
		return
	end
	if now < session.cooldownUntil then
		note(player, `Next mission in {math.ceil(session.cooldownUntil - now)} s`, "Bad")
		return
	end
	local card: QuestMath.Card? = nil
	for _, c in session.cards do
		if c.id == id then
			card = c
		end
	end
	local scenario = card and Scenarios.Get(card.scenario)
	local pickup, drop = card and card.pickup, card and card.drop
	if not card or not scenario or not pickup or not drop or card.locked or session.used[id] then
		return
	end
	if level(player) < card.level then
		note(player, `Reach level {card.level} first`, "Bad")
		return
	end
	if not carBody(player) then
		note(player, "Get in your car first", "Bad")
		return
	end
	local mission: Mission = {
		id = id,
		card = card,
		scenario = scenario,
		phase = "Accepted",
		pickup = settle(pickup),
		drop = settle(drop),
		base = basePay(card, scenario, carTier(player)),
		bags = 0,
		holding = false,
		loadFrom = 0,
		tipped = false,
		deadline = math.huge,
		late = false,
		cleanFor = 0,
		bonusEnds = 0,
		bonusWindow = 1,
		quietUntil = 0,
		unspotted = true,
		everWanted = false,
		jammed = 0,
		tracker = false,
		inZone = false,
		entryMph = 0,
		stopped = 0,
		lostFor = 0,
		lastAt = now,
		lockUntil = 0,
		damageFrom = 0,
		damage = 0,
		chaseMisses = 0,
		misses = 0,
		topMph = 0,
		peak = 0,
		watched = false,
		fastFor = 0,
		sentKey = "",
		noteAt = 0,
	}
	session.mission = mission
	mission.van = QuestVan.Park(mission.pickup, BEIGE)
	player:SetAttribute("AbdurQuest", id)
	send(player, mission, true)
	sendBoard(player, false)
end

local function load(player: Player, mission: Mission, holding: boolean)
	local now = os.clock()
	if mission.phase ~= "Accepted" and mission.phase ~= "Pickup" then
		return
	end
	if not holding then
		-- A hold that ran its full time but whose last tick hasn't come yet still counts.
		local need = mission.scenario.perBag or QuestConfig.Pickup.LoadSeconds
		local full = mission.holding and now - mission.loadFrom >= need - QuestConfig.Pickup.Slack
		mission.holding = false
		if full then
			mission.bags = if mission.scenario.perBag then mission.bags + 1 else mission.card.bags
			if mission.bags >= mission.card.bags then
				leavePickup(player, mission, now)
			end
		elseif mission.bags == 0 then
			setPhase(mission, "Accepted")
		end
		send(player, mission)
		return
	end
	local _, body = carBody(player)
	if not body or flat(body.Position, mission.pickup.at) > QuestConfig.Pickup.Range then
		return
	end
	if now < mission.lockUntil then
		note(player, "The seller is still setting up. Wait a moment.", "Bad")
		return
	end
	if toMph(body.AssemblyLinearVelocity.Magnitude) > QuestConfig.Pickup.MaxMph then
		note(player, "Stop the car to load", "Bad")
		return
	end
	if Police.GetStars(player) > 0 and not mission.tipped then
		note(player, "Lose the cops first: the seller won't open up", "Bad")
		return
	end
	setPhase(mission, "Pickup")
	mission.holding = true
	mission.loadFrom = now
	if mission.scenario.heat == "Loading" and not mission.tipped then
		mission.tipped = true
		callCops(player, mission)
		note(player, "DISPATCH: tip-off at the pickup, units en route", "Radio")
	end
	send(player, mission)
end

local function stepPickup(player: Player, mission: Mission, at: Vector3, mph: number, now: number)
	local away = flat(at, mission.pickup.at) > QuestConfig.Pickup.Range
	if mph > QuestConfig.Pickup.MaxMph or away then
		if mission.bags > 0 then
			note(player, `Left with {mission.bags} of {mission.card.bags} bags`)
			leavePickup(player, mission, now)
		else
			mission.holding = false
			setPhase(mission, "Accepted")
			note(player, "Loading cancelled: stay still", "Bad")
		end
		return
	end
	if not mission.holding then
		return
	end
	local perBag = mission.scenario.perBag
	if perBag then
		if now - mission.loadFrom >= perBag then
			mission.bags += 1
			mission.loadFrom += perBag
		end
	elseif now - mission.loadFrom >= QuestConfig.Pickup.LoadSeconds then
		mission.bags = mission.card.bags
	end
	if mission.bags >= mission.card.bags then
		leavePickup(player, mission, now)
	end
end

local function stepRun(player: Player, session: Session, mission: Mission, at: Vector3, mph: number, now: number)
	local scenario = mission.scenario
	local stars = Police.GetStars(player)
	local chaseCfg, drop = QuestConfig.Chase, QuestConfig.Dropoff

	if mission.tracker then
		if inJammer(at) then
			mission.jammed += TICK
			if mission.jammed >= (scenario.jamSeconds or 5) then
				mission.tracker = false
				Police.SetFloor(player, nil)
				note(player, "Tracker jammed. Now lose them.", "Good")
			end
		else
			mission.jammed = 0
			Police.SetStars(player, scenario.tracker or 1)
		end
	end

	if stars > 0 then
		mission.everWanted = true
		mission.cleanFor = 0
		mission.watched = false
		mission.inZone = false
		if mission.phase ~= "Chase" then
			if mission.cleanAt then
				mission.unspotted = false
			end
			setPhase(mission, "Chase")
			note(player, "They spotted you: lose them again", "Bad")
		end
		return
	end

	if mission.phase == "Chase" then
		-- The stars are gone, so say it at once. A cop still in sight keeps the drop-off shut.
		mission.cleanFor += TICK
		if mission.cleanFor >= chaseCfg.CleanSeconds then
			becomeClean(player, mission, now)
		end
		return
	end

	-- Clean / Dropoff. Clean Pickup: patrols watch the streets round the drop-off for speeders.
	local gap = flat(at, mission.drop.at)
	local range, limit = scenario.approachRange, scenario.approachMph
	if range and limit and gap < range and not mission.everWanted then
		-- One reading can be a network stutter, so it takes a few in a row.
		mission.fastFor = if mph > limit then mission.fastFor + TICK else 0
		if mission.fastFor >= SPEEDING_FOR then
			callCops(player, mission)
			return
		elseif now - mission.noteAt > 40 then
			mission.noteAt = now
			note(player, `Patrols ahead: stay under {limit} mph`)
		end
	end
	mission.watched = gap < 400 and Police.CopNear(player, chaseCfg.LockRange, true)
	local inside = gap <= drop.Range and math.abs(at.Y - mission.drop.at.Y) < 20
	if not inside or now < mission.lockUntil or not QuestMath.dropOpen(mission.phase, stars, mission.watched) then
		-- (A teleport into the zone never registers an entry: drive out and in again.)
		if inside and now < mission.lockUntil and now - mission.noteAt > 4 then
			mission.noteAt = now
			note(player, "The buyer didn't see you drive up. Come round again.", "Bad")
		end
		mission.inZone = inside and now < mission.lockUntil
		mission.stopped = 0
		setPhase(mission, "Clean")
		return
	end
	if mission.phase == "Clean" then
		if mission.inZone then
			return -- teleported in: wait until it has left the zone
		end
		mission.inZone = true
		mission.entryMph = mph
		mission.stopped = 0
		setPhase(mission, "Dropoff")
	end
	mission.stopped = if mph < drop.StopMph then mission.stopped + TICK else 0
	if QuestMath.handedOver(drop, mission.entryMph, mission.stopped) then
		complete(player, session, mission)
	end
end

local function step(player: Player, session: Session, mission: Mission, now: number)
	local car, body = carBody(player)
	local flipped = body ~= nil and body.CFrame.UpVector.Y < 0.3
	local loaded = mission.pickedAt ~= nil or mission.bags > 0
	if car and car:GetAttribute(Contract.Attributes.Wrecked) and loaded then
		fail(player, "Lost")
		return
	end
	mission.lostFor = if not body or flipped then mission.lostFor + TICK else 0
	if mission.lostFor >= QuestConfig.Time.LostSeconds and (loaded or not body) then
		fail(player, "Lost")
		return
	end
	if not car or not body then
		mission.lastPos = nil
		return
	end

	-- Speed is the worst of what the car says and how far it really went; an impossible jump
	-- costs the time the drive would have taken before anything is loaded or handed over.
	local at = body.Position
	local dt = math.max(now - mission.lastAt, 0.05)
	local moved = if mission.lastPos then flat(at, mission.lastPos) else 0
	mission.lastPos, mission.lastAt = at, now
	local mph = toMph(body.AssemblyLinearVelocity.Magnitude)
	local debt = QuestMath.jumpDebt(QuestConfig.Time, moved, dt)
	if debt > 0 then
		mission.lockUntil = math.max(mission.lockUntil, now) + debt
	else
		mph = math.max(mph, math.min(toMph(moved / dt), 230))
	end

	mission.peak = math.max(mission.peak, Police.GetStars(player))
	if mission.pickedAt then
		mission.topMph = math.max(mission.topMph, math.min(toMph(body.AssemblyLinearVelocity.Magnitude), 230))
		local damage = (tonumber(car:GetAttribute("Damage")) or 0) - mission.damageFrom
		mission.damage = math.max(mission.damage, damage)
		if not mission.late and now > mission.deadline then
			mission.late = true
			note(player, "Time's up: they called it off. The bags are still worth 25%.", "Bad")
		elseif mission.late and now > mission.deadline + QuestConfig.Time.LateGrace then
			fail(player, "Late")
			return
		end
	end
	if loaded then
		showBags(player, mission)
	end
	if mission.phase == "Pickup" then
		stepPickup(player, mission, at, mph, now)
	elseif mission.phase ~= "Accepted" then
		stepRun(player, session, mission, at, mph, now)
	end
	if session.mission == mission then
		send(player, mission)
	end
end

------------------------------------------------------------------------------------------------
-- Boards in the world: real boards standing on the sidewalk near garages and hideouts and on the
-- fuel stations' forecourts (Abdur 2026-12-22: the prompt used to hang on the tune shop's wall)

local function boardPart(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	p.CanTouch = false
	p.CanQuery = false
	p.CanCollide = false
	p.Parent = parent
	return p
end

local function boardText(gui: Instance, text: string, y: number, h: number, color: Color3)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromScale(0.04, y)
	t.Size = UDim2.fromScale(0.92, h)
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.Parent = gui
end

-- One quest board: `cf` on the ground, LookVector out to the reader. Two posts, a dark panel with
-- a neon rim, three pinned mission cards.
local function buildQuestBoard(parent: Instance, cf: CFrame, index: number)
	local steel, dark = Color3.fromRGB(38, 40, 48), Color3.fromRGB(20, 22, 32)
	local hot, gold = Color3.fromRGB(255, 92, 40), Color3.fromRGB(255, 206, 60)
	local M = Enum.Material
	local model = Instance.new("Model")
	model.Name = `QuestBoard{index}`
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for _, s in { -1, 1 } do
		boardPart(model, Vector3.new(0.6, 9.6, 0.6), cf * CFrame.new(s * 4.6, 4.8, 0), steel, M.Metal).CanCollide = true
		boardPart(model, Vector3.new(0.16, 5.4, 0.16), cf * CFrame.new(s * 4.15, 6.3, -0.36), hot, M.Neon)
	end
	local panel = boardPart(model, Vector3.new(8.5, 5.6, 0.5), cf * CFrame.new(0, 6.3, 0), dark, M.SmoothPlastic)
	panel.Name = "Panel"
	panel.CanCollide = true
	panel.CanQuery = true
	boardPart(model, Vector3.new(8.46, 0.16, 0.16), cf * CFrame.new(0, 9.08, -0.36), hot, M.Neon)
	boardPart(model, Vector3.new(8.46, 0.16, 0.16), cf * CFrame.new(0, 3.52, -0.36), hot, M.Neon)
	boardPart(model, Vector3.new(10, 0.35, 1.8), cf * CFrame.new(0, 9.8, -0.1), steel, M.Metal)
	local cards = { { "CASH RUN", gold }, { "GETAWAY", Color3.fromRGB(110, 210, 255) }, { "WILDCARD", hot } }
	for i, card in cards do
		local paper = boardPart(
			model,
			Vector3.new(2.3, 2.3, 0.08),
			cf * CFrame.new((i - 2) * -2.55, 5, -0.31) * CFrame.Angles(0, 0, math.rad((i - 2) * 3)),
			Color3.fromRGB(238, 232, 214),
			M.SmoothPlastic
		)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.LightInfluence = 0.4
		gui.MaxDistance = 90
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = card[2] :: Color3
		bar.Size = UDim2.fromScale(1, 0.34)
		bar.Parent = gui
		boardText(gui, card[1] :: string, 0.05, 0.24, Color3.fromRGB(20, 22, 32))
		for line = 0, 2 do
			local rule = Instance.new("Frame")
			rule.BorderSizePixel = 0
			rule.BackgroundColor3 = Color3.fromRGB(150, 145, 130)
			rule.Position = UDim2.fromScale(0.1, 0.46 + line * 0.15)
			rule.Size = UDim2.fromScale(if line == 2 then 0.45 else 0.8, 0.06)
			rule.Parent = gui
		end
		gui.Parent = paper
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Brightness = 1.3
		if face == Enum.NormalId.Front then
			boardText(gui, "QUEST BOARD", 0.05, 0.27, gold)
		else
			boardText(gui, "QUESTS", 0.3, 0.4, gold)
		end
		gui.Parent = panel
	end
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Front
	light.Color = Color3.fromRGB(255, 190, 120)
	light.Brightness = 1.2
	light.Range = 12
	light.Parent = panel
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenQuestBoard"
	prompt.ActionText = "Open"
	prompt.ObjectText = "Quest Board"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = QuestConfig.Board.PromptRange
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		sendBoard(player, true)
	end)
	prompt.Parent = panel
	model.PrimaryPart = panel
	CollectionService:AddTag(panel, BOARD_TAG)
	model.Parent = parent
end

local BOARD_BOX = Vector3.new(11, 8, 3)
-- Is there open, level ground for a board at (x, z)? Returns its height.
local function boardGround(x: number, z: number, look: Vector3): number?
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = CollectionService:GetTagged(Contract.Tags.TrafficCar)
	local hit = workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -80, 0), rp)
	if not hit or hit.Position.Y > 2.5 or hit.Position.Y < -1 then
		return nil
	end
	local y = hit.Position.Y
	local at = Vector3.new(x, y + 5.2, z)
	for _, p in workspace:GetPartBoundsInBox(CFrame.lookAt(at, at + look), BOARD_BOX) do
		if p.Transparency < 1 or p.CanCollide then
			return nil
		end
	end
	return y
end

-- On the sidewalk of the nearest street, a little way along from `at` (a door or driveway), facing
-- the street. Nil when nothing fits.
local function sidewalkSpot(at: Vector3, taken: { Vector3 }): CFrame?
	local plan = MapPlan.Get()
	local px, pa = at.X, -at.Z
	local options = {}
	for i, road in plan.roads do
		if road.kind == "street" or road.kind == "city" then
			for k = 1, #road.line - 1 do
				local p, q = road.line[k], road.line[k + 1]
				local d = MapPlan.SegDist({ px, pa }, p, q)
				if d < 320 then
					table.insert(options, { d = d, road = i, p = p, q = q })
				end
			end
		end
	end
	table.sort(options, function(a, b)
		return a.d < b.d
	end)
	for n = 1, math.min(#options, 6) do
		local o = options[n]
		local dx, da = o.q[1] - o.p[1], o.q[2] - o.p[2]
		local len = math.sqrt(dx * dx + da * da)
		if len < 1 then
			continue
		end
		dx, da = dx / len, da / len
		local mid = (px - o.p[1]) * dx + (pa - o.p[2]) * da
		for _, off in { 46, -46, 58, -58, 72, -72, 90, -90, 115, -115, 145, -145 } do
			local s = mid + off
			if s < 60 or s > len - 60 then
				continue
			end
			local cx, ca = o.p[1] + dx * s, o.p[2] + da * s
			-- the place's side of the street first
			local side = if (px - cx) * -da + (pa - ca) * dx >= 0 then 1 else -1
			for _, w in { side, -side } do
				local x, a = cx - da * 38 * w, ca + dx * 38 * w
				local look = Vector3.new(da * w, 0, dx * w)
				local clear = MapPlan.RoadClearance(x, a, 60, o.road) > 12
				for _, t in taken do
					clear = clear and (t - Vector3.new(x, t.Y, -a)).Magnitude > 60
				end
				for _, folderName in { "Hideouts", "TuneGarages", "JobBoards" } do
					local folder = ReplicatedStorage:FindFirstChild(folderName)
					for _, m in if folder then folder:GetChildren() else {} do
						local spot = m:GetAttribute("Position")
						if typeof(spot) == "Vector3" then
							clear = clear and (spot - Vector3.new(x, spot.Y, -a)).Magnitude > 34
						end
					end
				end
				local y = if clear then boardGround(x, -a, look) else nil
				if y then
					local pos = Vector3.new(x, y, -a)
					return CFrame.lookAt(pos, pos + look)
				end
			end
		end
	end
	return nil
end

local function placeBoards()
	local abdur = workspace:WaitForChild("Abdur", 120)
	if not abdur then
		return
	end
	for _, name in { "Hideouts", "TuneGarages" } do
		ReplicatedStorage:WaitForChild(name, 180)
	end
	if not abdur:GetAttribute("StreetsReady") then
		abdur:GetAttributeChangedSignal("StreetsReady"):Wait()
	end
	task.wait(5) -- the last district models
	local folder = Instance.new("Folder")
	folder.Name = "QuestBoards"
	folder:SetAttribute("Owner", "Abdur")
	folder.Parent = abdur
	local taken: { Vector3 } = {}
	local count = 0
	local function stand(cf: CFrame?)
		if cf then
			count += 1
			table.insert(taken, cf.Position)
			buildQuestBoard(folder, cf, count)
		end
	end
	for _, name in { "TuneGarages", "Hideouts" } do
		for _, marker in ReplicatedStorage[name]:GetChildren() do
			local at = marker:GetAttribute("Position")
			if typeof(at) == "Vector3" then
				stand(sidewalkSpot(at, taken))
			end
		end
	end
	-- Fuel stations: at the edge of the forecourt nearest the highway, facing the highway.
	local nafis = workspace:FindFirstChild("Nafis")
	local stations = nafis and nafis:FindFirstChild("FuelStations")
	for _, holder in if stations then stations:GetChildren() else {} do
		local station = holder:FindFirstChild("Station")
		if station and station:IsA("Model") then
			local middle = station:GetPivot().Position
			local found: CFrame?, nearest = nil, math.huge
			for _, reach in { 36, 42, 48, 30, 54 } do
				for step = 0, 15 do
					local angle = step / 16 * math.pi * 2 + math.pi / 2
					local x, z = middle.X + math.cos(angle) * reach * 0.6, middle.Z + math.sin(angle) * reach
					local along, lateral = Contract.Highway.Locate(Vector3.new(x, middle.Y, z))
					local across = (Contract.Highway.Point(along, 0) - Vector3.new(x, 0, z)) * Vector3.new(1, 0, 1)
					if math.abs(lateral) >= nearest - 1 or across.Magnitude < 1 then
						continue
					end
					local look = across.Unit
					local y = boardGround(x, z, look)
					if y and math.abs(y - middle.Y) < 1.2 and MapPlan.BeltDepth(x, -z) > 40 then
						nearest = math.abs(lateral)
						found = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z) + look)
					end
				end
			end
			stand(found)
		end
	end
	print(`[Quests] {#CollectionService:GetTagged(BOARD_TAG)} quest boards`)
end

------------------------------------------------------------------------------------------------

local function allowed(session: Session): boolean
	local cfg = QuestConfig.Server
	local now = os.clock()
	session.tokens = math.min(cfg.RemoteBurst, session.tokens + (now - session.tokensAt) / cfg.RemoteGap)
	session.tokensAt = now
	if session.tokens < 1 then
		return false
	end
	session.tokens -= 1
	return true
end

local function onRequest(player: Player, action: any, id: any, holding: any)
	local session = getSession(player)
	if not allowed(session) or typeof(action) ~= "string" then
		return
	end
	if action == "Board" then
		sendBoard(player, true)
		return
	end
	if typeof(id) ~= "string" or #id > 40 then
		return
	end
	if action == "Accept" then
		accept(player, id)
		return
	end
	local mission = session.mission
	if not mission or mission.id ~= id then
		return
	end
	if action == "Load" then
		load(player, mission, holding == true)
	elseif action == "Abandon" then
		fail(player, "Abandoned")
		sendBoard(player, false)
	end
end

local function makeRemote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	return r
end

function QuestServer.Start()
	requestRemote = makeRemote(Names.Remotes.QuestRequest)
	updateRemote = makeRemote(Names.Remotes.QuestUpdate)
	completeRemote = makeRemote(Names.Remotes.QuestComplete)
	requestRemote.OnServerEvent:Connect(onRequest)
	local remotes = AbdurShared:WaitForChild("Remotes")
	for _, r in { requestRemote, updateRemote, completeRemote } do
		r.Parent = remotes
	end

	Police.ChaseEnded:Connect(function(player, result)
		local session = sessions[player]
		local mission = session and session.mission
		if result == "Busted" and mission and (mission.bags > 0 or mission.tipped) then
			fail(player, "Busted")
		end
	end)
	Scoring.NearMissScored:Connect(function(player)
		local session = sessions[player]
		local mission = session and session.mission
		if mission and mission.pickedAt then
			mission.misses += 1
			if mission.phase == "Chase" then
				mission.chaseMisses += 1
			end
		end
	end)
	local function watch(player: Player)
		local function onCharacter(char: Model)
			local humanoid = char:WaitForChild("Humanoid", 10) :: Humanoid?
			if humanoid then
				humanoid.Died:Connect(function()
					local session = sessions[player]
					local mission = session and session.mission
					if mission and mission.bags > 0 then
						fail(player, "Lost")
					end
				end)
			end
		end
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			task.spawn(onCharacter, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			clearMission(player, session)
			sessions[player] = nil
		end
	end)

	task.spawn(placeBoards)
	task.spawn(function()
		while true do
			task.wait(TICK)
			local now = os.clock()
			for player, session in sessions do
				local mission = session.mission
				if mission then
					local ok, err = pcall(step, player, session, mission, now)
					if not ok then
						warn(`[Quests] {player.Name}: {err}`)
					end
				end
			end
		end
	end)
end

-- Studio play-tests only (Server/DevHook "Quest").
function QuestServer.Dev(player: Player, what: string, value: any): any
	local session = getSession(player)
	local mission = session.mission
	if what == "Dry" then
		session.dry = value == true
		return session.dry
	elseif what == "Streak" then
		if value then
			setStreak(player, session, value)
		end
		return getStreak(player, session)
	elseif what == "Accept" then
		session.madeAt = -math.huge
		session.cooldownUntil = 0
		refreshBoard(player, session)
		for _, card in session.cards do
			if card.scenario == value then
				card.level = 1
				accept(player, card.id)
				return card.id
			end
		end
		return nil
	elseif what == "Expire" and mission then
		mission.deadline = os.clock() - 0.1
		return true
	elseif what == "State" then
		if not mission then
			return { phase = "None", cooldown = math.max(0, session.cooldownUntil - os.clock()), used = session.used }
		end
		return {
			phase = mission.phase,
			scenario = mission.scenario.id,
			risk = mission.card.risk,
			bags = mission.bags,
			pickup = mission.pickup,
			drop = mission.drop,
			base = mission.base,
			late = mission.late,
			tracker = mission.tracker,
			jammed = mission.jammed,
			watched = mission.watched,
			lock = mission.lockUntil - os.clock(),
			stars = Police.GetStars(player),
			misses = mission.chaseMisses,
			cleanFor = mission.cleanFor,
			quiet = mission.quietUntil - os.clock(),
		}
	end
	return nil
end

return QuestServer
