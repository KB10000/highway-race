--!strict
-- Hood job boards (Abdur 2026-11-27: "add job boards in the hood areas that let you pick a job
-- that lets you deliver packages to areas of the map to a black van. make it similar to the gps
-- mechanic we added").
-- Boards stand on hood / ghetto sidewalks (Shared/Jobs.BoardSites). "Pick a job" (a
-- ProximityPrompt: E on PC, tap on phone, reachable from a car at the curb) offers 2-3
-- deliveries; picking one puts a package on your car roof and parks a black van at a curb in the
-- target area. Drive up to the van and stop to deliver: cash (Contract.AwardCash) + XP
-- (Progression.AddXp) and a "Mission" popup.
--
-- Player attributes for the client (Client/JobBoard builds the van and the panel; Nafis/Client/
-- MapGui routes to it like a waypoint that a click can't clear):
--   AbdurJobTarget  Vector3   the van (plan point; Y = 0)
--   AbdurJobVanDir  Vector3   the van's heading (world, flat)
--   AbdurJobArea    string    destination area name
--   AbdurJobPay     number    cash on delivery
--   AbdurJobEnds    number    workspace:GetServerTimeNow() deadline
--   AbdurJobHeld    boolean   true while wanted: the van won't meet you
-- Board markers for the map: ReplicatedStorage.JobBoards.<name> with a Position attribute.
--
-- Rules (server-checked):
--   * Pick: not wanted, no job running, past the cooldown, under Config.PerHour paid deliveries
--     in the last hour, offer from this board shown in the last 90 s, still near the board.
--   * Wanted during a job: the job carries on and the clock keeps running, but the van won't take
--     the package until you lose the cops ("AbdurJobHeld").
--   * Busted, dying, leaving, cancelling or running out of time ends it without pay; then a
--     cooldown (Config.Cooldown, Config.CancelCooldown for a cancel).
--   * Deliver: within DeliverRange of the van, under DeliverMph, and no faster than the straight
--     line at MaxSpeed (a teleport is not a delivery: no pay).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local Jobs = require(AbdurShared.Jobs)
local MapPlan = require(AbdurShared.MapPlan)
local MapRoute = require(AbdurShared.MapRoute)
local QuestConfig = require(AbdurShared.Quests.QuestConfig)
local Police = require(script.Parent.Police)
local Progression = require(script.Parent.Progression)
local QuestVan = require(script.Parent.Quests.QuestVan)
local Scoring = require(script.Parent.Scoring)

local JobBoards = {}

local cfg = Jobs.Config
local OFFER_TTL = 90
local BOARD_REACH = 45 -- studs from the board when picking (the panel may be open a while)

type Job = {
	offer: Jobs.Offer,
	started: number, -- os.clock()
	deadline: number, -- os.clock()
	package: BasePart?,
	lastNote: number,
	at: Vector3, -- where the van really parked
	van: Model?,
}
type Pending = { board: number, offers: { Jobs.Offer }, at: number }

local boards: { Jobs.Spot } = {}
local boardWorld: { Vector3 } = {}
local jobs: { [Player]: Job } = {}
local pending: { [Player]: Pending } = {}
local cooldownUntil: { [Player]: number } = {}
local paidAt: { [Player]: { number } } = {}
local remote: RemoteEvent
local graph: MapRoute.Graph? = nil
local random = Random.new()

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function groundY(x: number, z: number, ignore: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local hit = workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -240, 0), params)
	-- Over 12 studs is a lamp, tree or awning: fall back to street level.
	return if hit and hit.Position.Y < 12 then hit.Position.Y else 1
end

local function setLabel(face: BasePart, faceSide: Enum.NormalId, lines: { { string | number | Color3 } })
	local gui = Instance.new("SurfaceGui")
	gui.Face = faceSide
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.Parent = gui
	for i, l in lines do
		local t = Instance.new("TextLabel")
		t.LayoutOrder = i
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -20, 0, l[2] :: number)
		t.TextScaled = true
		t.Font = Enum.Font.GothamBlack
		t.Text = l[1] :: string
		t.TextColor3 = l[3] :: Color3
		t.Parent = gui
	end
	gui.Parent = face
end

-- A street job board: two steel posts, a lit panel facing the street, a roof, a few flyers.
-- `cf` stands on the sidewalk with its LookVector toward the street.
local function buildBoard(index: number, spot: Jobs.Spot, folder: Folder)
	local look = Vector3.new(spot.dir[1], 0, -spot.dir[2])
	local x, z = spot.x, -spot.a
	local y = groundY(x, z, { folder })
	local cf = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z) + look)
	local model = Instance.new("Model")
	model.Name = `JobBoard{index}`
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local steel, M = rgb(40, 42, 48), Enum.Material
	for _, side in { -1, 1 } do
		part(model, Vector3.new(0.6, 9, 0.6), cf * CFrame.new(side * 4.2, 4.5, 0), steel, M.Metal)
	end
	local panel = part(model, Vector3.new(8.4, 4.6, 0.5), cf * CFrame.new(0, 6.2, 0), rgb(24, 26, 30), M.SmoothPlastic)
	panel.Name = "Panel"
	local face = part(model, Vector3.new(8, 4.2, 0.1), cf * CFrame.new(0, 6.2, -0.3), rgb(255, 196, 40), M.Neon)
	face.Name = "Face"
	face.Transparency = 0.05
	setLabel(face, Enum.NormalId.Front, {
		{ "JOBS", 72, rgb(20, 20, 24) },
		{ "PACKAGE RUNS · CASH ON DROP", 26, rgb(40, 36, 20) },
	})
	setLabel(panel, Enum.NormalId.Back, { { "JOBS", 80, rgb(255, 196, 40) } })
	part(model, Vector3.new(9.4, 0.4, 2.2), cf * CFrame.new(0, 8.8, -0.2), steel, M.Metal)
	-- flyers taped to the posts
	for i, c in { rgb(240, 240, 235), rgb(120, 200, 255), rgb(255, 120, 140) } do
		local f = part(
			model,
			Vector3.new(0.9, 1.2, 0.05),
			cf * CFrame.new(-4.2 + (i - 2) * 0.05, 2.6 + i * 0.4, -0.35) * CFrame.Angles(0, 0, math.rad(i * 7 - 14)),
			c,
			M.SmoothPlastic
		)
		f.CanCollide = false
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = d.Size.Y > 2 -- posts and panel only
			d.CanQuery = d == panel
		end
	end
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Front
	light.Color = rgb(255, 210, 110)
	light.Brightness = 1.2
	light.Range = 12
	light.Parent = face

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickJob"
	prompt.ActionText = "Pick a job"
	prompt.ObjectText = "Job board"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 32 -- reaches a car stopped in the curb lane (seat ~27 studs off)
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt:SetAttribute("JobBoard", index)
	prompt.Parent = panel

	model.PrimaryPart = panel
	model.Parent = folder
	boardWorld[index] = Vector3.new(x, y, z)
	return prompt
end

local function playerPos(player: Player): Vector3?
	local car = Contract.GetPlayerCar(player)
	if car then
		return car:GetPivot().Position
	end
	local root = player.Character and player.Character.PrimaryPart
	return root and root.Position
end

local function flatDist(a: Vector3, x: number, z: number): number
	return math.sqrt((a.X - x) ^ 2 + (a.Z - z) ^ 2)
end

local function note(player: Player, text: string)
	remote:FireClient(player, "Note", text)
end

local ATTRS = { "AbdurJobTarget", "AbdurJobVanDir", "AbdurJobArea", "AbdurJobPay", "AbdurJobEnds", "AbdurJobHeld" }

local function endJob(player: Player, reason: string, pay: number?)
	local job = jobs[player]
	if not job then
		return
	end
	jobs[player] = nil
	if job.package then
		job.package:Destroy()
	end
	QuestVan.Retire(job.van, player)
	for _, a in ATTRS do
		player:SetAttribute(a, nil)
	end
	local wait = if reason == "Cancelled" then cfg.CancelCooldown else cfg.Cooldown
	cooldownUntil[player] = os.clock() + wait
	if player.Parent then
		remote:FireClient(player, "Ended", reason, pay or 0)
	end
end

-- The package: a taped cardboard box strapped to the car roof (or carried on foot).
local function attachPackage(player: Player, job: Job)
	local car = Contract.GetPlayerCar(player)
	local holder: BasePart? = nil
	local offset = CFrame.new(0, 0.2, -1.4)
	if car then
		holder = car.PrimaryPart or car:FindFirstChildWhichIsA("BasePart", true)
		if holder then
			local _, size = car:GetBoundingBox()
			offset = holder.CFrame:ToObjectSpace(car:GetPivot() * CFrame.new(0, size.Y / 2 + 0.9, 0.8))
		end
	else
		local char = player.Character
		-- lihfolk-ignore: findfirstchild-chain (nil-checked below: `if not holder then return`)
		holder = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		offset = CFrame.new(0, 0.2, -1.4)
	end
	local box = job.package
	if not holder then
		return
	end
	if box and box:GetAttribute("Holder") == holder:GetFullName() and box.Parent then
		return
	end
	if box then
		box:Destroy()
	end
	local newBox = Instance.new("Part")
	newBox.Name = "JobPackage"
	newBox.Size = Vector3.new(2.6, 1.8, 2.2)
	newBox.Color = rgb(176, 128, 74)
	newBox.Material = Enum.Material.Cardboard
	newBox.CanCollide = false
	newBox.CanQuery = false
	newBox.CanTouch = false
	newBox.Massless = true
	newBox.Anchored = false
	newBox.CFrame = holder.CFrame * offset
	local tape = Instance.new("Part")
	tape.Name = "Tape"
	tape.Size = Vector3.new(2.65, 1.85, 0.4)
	tape.Color = rgb(214, 190, 120)
	tape.Material = Enum.Material.SmoothPlastic
	tape.CanCollide, tape.CanQuery, tape.CanTouch, tape.Massless = false, false, false, true
	tape.CFrame = newBox.CFrame
	tape.Parent = newBox
	local w2 = Instance.new("WeldConstraint")
	w2.Part0, w2.Part1 = newBox, tape
	w2.Parent = tape
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = holder, newBox
	weld.Parent = newBox
	newBox:SetAttribute("Holder", holder:GetFullName())
	newBox.Parent = car or player.Character
	job.package = newBox
end

local function startJob(player: Player, offerIndex: any)
	local p = pending[player]
	if typeof(offerIndex) ~= "number" or not p then
		return
	end
	pending[player] = nil
	local offer = p.offers[math.floor(offerIndex)]
	if not offer or os.clock() - p.at > OFFER_TTL or jobs[player] then
		return
	end
	if Police.GetStars(player) > 0 or player:GetAttribute("AbdurQuest") then
		note(player, if Police.GetStars(player) > 0 then "Lose the cops first" else "Finish your mission first")
		return
	end
	if player:GetAttribute("AbdurRace") then
		note(player, "Finish the race first")
		return
	end
	local at = playerPos(player)
	local board = boardWorld[p.board]
	if not at or not board or flatDist(at, board.X, board.Z) > BOARD_REACH then
		note(player, "Too far from the job board")
		return
	end
	local now = os.clock()
	-- A real, solid van with two wheels on the sidewalk (Quests/QuestVan), out of the traffic lane.
	local spot = Vector3.new(offer.x, 0, -offer.a)
	local along = Vector3.new(offer.dir[1], 0, -offer.dir[2]).Unit
	local side = if offer.side then Vector3.new(offer.side[1], 0, -offer.side[2]).Unit else along:Cross(Vector3.yAxis)
	local place = QuestVan.Settle(spot + side * (QuestConfig.Route.CurbLateral - cfg.CurbLane), along, side)
	local job: Job = {
		offer = offer,
		started = now,
		deadline = now + offer.time,
		lastNote = 0,
		at = place.at,
		van = QuestVan.Park(place, rgb(14, 14, 16)),
	}
	jobs[player] = job
	player:SetAttribute("AbdurJobTarget", Vector3.new(place.at.X, 0, place.at.Z))
	player:SetAttribute("AbdurJobVanDir", place.dir)
	player:SetAttribute("AbdurJobArea", offer.area)
	player:SetAttribute("AbdurJobPay", offer.pay)
	player:SetAttribute("AbdurJobEnds", workspace:GetServerTimeNow() + offer.time)
	attachPackage(player, job)
	remote:FireClient(player, "Started", { area = offer.area, pay = offer.pay, time = offer.time })
end

local function recentPaid(player: Player): number
	local list = paidAt[player]
	if not list then
		return 0
	end
	local now = os.clock()
	for i = #list, 1, -1 do
		if now - list[i] > 3600 then
			table.remove(list, i)
		end
	end
	return #list
end

-- The road graph (nil until the map is built); Server/Quests/QuestServer plans its runs on it.
function JobBoards.Graph(): MapRoute.Graph?
	return graph
end

local function openBoard(player: Player, index: number)
	if player:GetAttribute("AbdurQuest") then
		note(player, "Finish your mission first")
		return
	end
	if jobs[player] then
		note(player, `You're already on a run to {jobs[player].offer.area}`)
		return
	end
	if Police.GetStars(player) > 0 then
		note(player, "Lose the cops first")
		return
	end
	local wait = (cooldownUntil[player] or 0) - os.clock()
	if wait > 0 then
		note(player, `No work right now. Come back in {math.ceil(wait)} s`)
		return
	end
	if recentPaid(player) >= cfg.PerHour then
		note(player, "That's enough runs for this hour")
		return
	end
	local spot = boards[index]
	if not spot or not graph then
		return
	end
	local g = graph :: MapRoute.Graph
	local roll = function()
		return random:NextNumber()
	end
	-- Keep vans out of hideout / tuning garage driveways (their map markers, plan space).
	local avoid = {}
	for _, name in { "Hideouts", "TuneGarages" } do
		local folder = ReplicatedStorage:FindFirstChild(name)
		for _, m in if folder then folder:GetChildren() else {} do
			local at = m:GetAttribute("Position")
			if typeof(at) == "Vector3" then
				table.insert(avoid, { at.X, -at.Z })
			end
		end
	end
	local offers = Jobs.Offers(MapPlan.Get(), function(fx, fa, tx, ta)
		return MapRoute.Find(g, fx, fa, tx, ta)
	end, spot.x, spot.a, spot.area, roll, avoid)
	if #offers == 0 then
		note(player, "No work on this board")
		return
	end
	pending[player] = { board = index, offers = offers, at = os.clock() }
	local list = {}
	for i, o in offers do
		list[i] = { area = o.area, length = o.length, pay = o.pay, xp = o.xp, time = o.time }
	end
	remote:FireClient(player, "Offers", spot.area, list)
end

local function tick()
	local now = os.clock()
	for player, job in jobs do
		if not player.Parent then
			QuestVan.Retire(job.van, player)
			jobs[player] = nil
			continue
		end
		if now > job.deadline then
			endJob(player, "Out of time")
			continue
		end
		attachPackage(player, job) -- after a car swap or a respawn
		local wanted = Police.GetStars(player) > 0
		if player:GetAttribute("AbdurJobHeld") ~= (wanted or nil) then
			player:SetAttribute("AbdurJobHeld", wanted or nil)
		end
		local at = playerPos(player)
		local o = job.offer
		if at and flatDist(at, job.at.X, job.at.Z) <= cfg.DeliverRange then
			local car = Contract.GetPlayerCar(player)
			local speed = if car then math.abs(tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0) else 0
			local mph = Contract.Units.StudsPerSecondToMph(speed)
			if wanted then
				if now - job.lastNote > 4 then
					job.lastNote = now
					note(player, "The van won't meet you with cops on you")
				end
			elseif mph > cfg.DeliverMph then
				if now - job.lastNote > 4 then
					job.lastNote = now
					note(player, "Stop by the van to hand over the package")
				end
			elseif now - job.started < Jobs.MinTime(o.straight) then
				endJob(player, "Rejected")
			else
				local list = paidAt[player] or {}
				paidAt[player] = list
				table.insert(list, now)
				endJob(player, "Delivered", o.pay)
				Contract.AwardCash(player, o.pay, "earned")
				Progression.AddXp(player, o.xp)
				Scoring.ShowPopup(player, "Mission", o.pay, { "DELIVERED", string.upper(o.area) })
			end
		end
	end
end

function JobBoards.Start()
	remote = Instance.new("RemoteEvent")
	remote.Name = Names.Remotes.Jobs
	local lastCall: { [Player]: number } = {}
	remote.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if typeof(action) ~= "string" then
			return
		end
		local now = os.clock()
		if now - (lastCall[player] or 0) < 0.3 then -- rate limit
			return
		end
		lastCall[player] = now
		if action == "Pick" then
			if typeof(arg) ~= "number" or arg ~= arg or arg < 1 or arg > cfg.Offers then
				return
			end
			startJob(player, arg)
		elseif action == "Cancel" then
			pending[player] = nil
			endJob(player, "Cancelled")
		end
	end)
	remote.Parent = AbdurShared:WaitForChild("Remotes")

	Police.ChaseEnded:Connect(function(player, result)
		if result == "Busted" then
			endJob(player, "Busted")
		end
	end)
	local function watchCharacter(player: Player)
		player.CharacterAdded:Connect(function(char)
			local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
			if hum then
				hum.Died:Connect(function()
					endJob(player, "Died")
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(watchCharacter)
	for _, p in Players:GetPlayers() do
		watchCharacter(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		endJob(player, "Left")
		jobs[player], pending[player], cooldownUntil[player], paidAt[player] = nil, nil, nil, nil
	end)

	task.spawn(function()
		-- after the streets (Server/MapRebuild), so the boards stand on the sidewalk
		local abdur = workspace:WaitForChild("Abdur", 120) :: Folder
		if not abdur:GetAttribute("StreetsReady") then
			abdur:GetAttributeChangedSignal("StreetsReady"):Wait()
		end
		local plan = MapPlan.Get()
		graph = MapRoute.Build(plan.roads, plan.junctions)
		boards = Jobs.BoardSites(plan)
		local folder = Instance.new("Folder")
		folder.Name = "JobBoards"
		folder:SetAttribute("Owner", "Abdur")
		folder.Parent = abdur
		local markers = Instance.new("Folder")
		markers.Name = "JobBoards"
		for i, spot in boards do
			local prompt = buildBoard(i, spot, folder)
			prompt.Triggered:Connect(function(player)
				openBoard(player, i)
			end)
			local m = Instance.new("Configuration")
			m.Name = `Job board · {spot.area}`
			m:SetAttribute("Position", boardWorld[i])
			m.Parent = markers
		end
		markers.Parent = ReplicatedStorage
		while true do
			task.wait(0.25)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[JobBoards] {err}`)
			end
		end
	end)
end

return JobBoards
