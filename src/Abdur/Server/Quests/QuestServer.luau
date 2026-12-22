--!strict
-- Quest Board, the server side: Cash Runs (Abdur's Quest Board spec 2026-12-22, Phase 1).
-- One mission per player: Accepted (drive to the seller) > Pickup (hold to load) > Chase (lose the
-- cops) > Clean (drop-off open) > Dropoff (in the zone) > Done | Failed. This script decides all of
-- it; the client only asks ("Accept", "Load", "Abandon") and draws. Numbers: Shared/Quests/
-- QuestConfig. Maths: QuestMath. Modifiers: Scenarios.
--   * Police: the normal system (Police.SetStars / SetSpawnRing / SetFloor / CopNear).
--   * GPS: the player attributes the hood jobs use (AbdurJobTarget / Area / Held), which
--     Nafis/Client/MapGui already routes to. "AbdurQuest" (mission id) marks them as ours.
--   * The seller, vans and zone are built by each client (Client/Quests); only the bags on the
--     car are real server parts, removed when the mission ends or the player leaves.
--   * Saved: the streak only (Progression "Quests").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local QuestServer = {}

local TICK = QuestConfig.Server.Tick
local SAVE_KEY = "Quests"
local BOARD_TAG = "QuestBoard"
local toMph = Contract.Units.StudsPerSecondToMph

type Place = { at: Vector3, dir: Vector3, side: Vector3 } -- ground point, along the kerb, toward the block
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
-- Spots: slide along the kerb until nothing solid stands where the van (and the seller) go

local function skipParams(): { Instance }
	local skip: { Instance } = {}
	for _, tag in { Contract.Tags.TrafficCar, Contract.Tags.PlayerCar, Names.Tags.PoliceCar } do
		for _, car in CollectionService:GetTagged(tag) do
			table.insert(skip, car)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	return skip
end

local function groundAt(at: Vector3, skip: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.IgnoreWater = true
	local hit = workspace:Raycast(Vector3.new(at.X, 120, at.Z), Vector3.new(0, -240, 0), params)
	return if hit and hit.Position.Y < 12 then hit.Position.Y else 1
end

local function settle(spot: QuestMath.Spot, withSeller: boolean): Place
	local dir = Vector3.new(spot.dir[1], 0, -spot.dir[2]).Unit
	local side = Vector3.new(spot.side[1], 0, -spot.side[2]).Unit
	local origin = Vector3.new(spot.x, 0, -spot.a)
	local skip = skipParams()
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = skip
	overlap.MaxParts = 1
	local out = QuestConfig.Route.StandLateral - QuestConfig.Route.CurbLateral
	for _, slide in { 0, 14, -14, 28, -28, 42, -42, 56, -56, 70, -70 } do
		local p = origin + dir * slide
		local at = Vector3.new(p.X, groundAt(p, skip), p.Z)
		local van = CFrame.lookAt(at, at + dir) * CFrame.new(0, 7, 0)
		local clear = #workspace:GetPartBoundsInBox(van, Vector3.new(11.5, 11, 24), overlap) == 0
		if clear and withSeller then
			local stand = at + side * out
			clear = #workspace:GetPartBoundsInBox(
				CFrame.new(stand) * CFrame.new(0, 5, 0),
				Vector3.new(4, 6, 4),
				overlap
			) == 0
		end
		if clear then
			return { at = at, dir = dir, side = side }
		end
	end
	return { at = Vector3.new(origin.X, groundAt(origin, skip), origin.Z), dir = dir, side = side }
end

------------------------------------------------------------------------------------------------
-- Bags on the car: 2 parts each (at most 8), welded to the roof, no physics of their own

local BAG = Vector3.new(1.5, 1.05, 2.3)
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
		local bag = plainPart("Bag", BAG, Color3.fromRGB(60, 74, 52), Enum.Material.Fabric)
		bag.CFrame = pivot * CFrame.new(slot.X, top + BAG.Y / 2 + 0.03, slot.Z)
		local band = plainPart(
			"Band",
			Vector3.new(BAG.X + 0.06, BAG.Y + 0.06, 0.5),
			Color3.fromRGB(124, 255, 79),
			Enum.Material.SmoothPlastic
		)
		band.CFrame = bag.CFrame
		weld(body, bag)
		weld(bag, band)
		bag.Parent = model
		band.Parent = model
	end
	model.Parent = car
	mission.bagModel = model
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
	completeRemote:FireClient(player, payload)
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
		pickup = settle(pickup, true),
		drop = settle(drop, false),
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
		sentKey = "",
		noteAt = 0,
	}
	session.mission = mission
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
		if Police.CopNear(player, chaseCfg.CleanRange, false) then
			mission.cleanFor = 0
		else
			mission.cleanFor += TICK
			if mission.cleanFor >= chaseCfg.CleanSeconds then
				becomeClean(player, mission, now)
			end
		end
		return
	end

	-- Clean / Dropoff. Clean Pickup: patrols watch the streets round the drop-off for speeders.
	local gap = flat(at, mission.drop.at)
	local range, limit = scenario.approachRange, scenario.approachMph
	if range and limit and gap < range and not mission.everWanted then
		if mph > limit then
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
-- Boards in the world: existing garage, hideout and fuel-station parts get the tag and a prompt

local function addBoard(model: Instance, ideal: Vector3)
	local best: BasePart?, bestAt, bestD = nil, ideal, math.huge
	for _, p in model:GetDescendants() do
		if
			p:IsA("BasePart")
			and p.Transparency < 0.9
			and p.Size.Y >= 3
			and not p:FindFirstAncestor("FuelPump") -- pumps blow up
		then
			local half = p.Size / 2
			local q = p.CFrame:PointToObjectSpace(ideal)
			local near = p.CFrame
				* Vector3.new(
					math.clamp(q.X, -half.X, half.X),
					math.clamp(q.Y, -half.Y, half.Y),
					math.clamp(q.Z, -half.Z, half.Z)
				)
			local d = (near - ideal).Magnitude
			if d < bestD then
				best, bestAt, bestD = p, near, d
			end
		end
	end
	if not best or bestD > 60 then
		return
	end
	CollectionService:AddTag(best, BOARD_TAG)
	local spot = Instance.new("Attachment")
	spot.Name = "QuestBoardSpot"
	spot.Parent = best
	spot.WorldPosition = bestAt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenQuestBoard"
	prompt.ActionText = "Open"
	prompt.ObjectText = "Quest Board"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = QuestConfig.Board.PromptRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	prompt.Triggered:Connect(function(player)
		sendBoard(player, true)
	end)
end

local function placeBoards()
	local abdur = workspace:WaitForChild("Abdur", 120)
	if not abdur then
		return
	end
	for _, name in { "Hideouts", "TuneGarages" } do
		ReplicatedStorage:WaitForChild(name, 180)
	end
	task.wait(5) -- the last district models
	for _, m in abdur:GetDescendants() do
		if m:IsA("Model") and m:GetAttribute("Hideout") then
			local marker = ReplicatedStorage.Hideouts:FindFirstChild(m:GetAttribute("Hideout"))
			local at = marker and marker:GetAttribute("Position")
			if typeof(at) == "Vector3" then
				addBoard(m, at + Vector3.new(0, 5, 0))
			end
		end
	end
	for _, marker in ReplicatedStorage.TuneGarages:GetChildren() do
		local at = marker:GetAttribute("Position")
		if typeof(at) == "Vector3" then
			-- The shop's own model: whatever solid thing stands closest to its door.
			local hits = workspace:GetPartBoundsInRadius(at, 40)
			local model: Instance? = nil
			for _, p in hits do
				local shop = p.Parent
				while shop and shop ~= abdur and not string.find(shop.Name, "^TuneGarage_") do
					shop = shop.Parent
				end
				if shop and shop ~= abdur then
					model = shop
					break
				end
			end
			if model then
				addBoard(model, at + Vector3.new(0, 5, 0))
			end
		end
	end
	local nafis = workspace:FindFirstChild("Nafis")
	local stations = nafis and nafis:FindFirstChild("FuelStations")
	for _, holder in if stations then stations:GetChildren() else {} do
		local station = holder:FindFirstChild("Station")
		if station and station:IsA("Model") then
			addBoard(station, station:GetPivot().Position + Vector3.new(0, 5, 0))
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
