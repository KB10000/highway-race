--!strict
-- City life (P1): law-abiding pedestrians, local to this player. Takes over from Nafis's
-- Client/Pedestrians (same idea, same rig hand-over), and adds:
--   * Crossings obey the walk signals (Shared/CityTraffic): walkers wait at the kerb on
--     DON'T WALK / flashing, step off on a steady WALK, and cross a little brisker.
--     They never cross mid-block (the sidewalk graph only crosses at crosswalks).
--   * They keep to the sidewalks: no route, jump or step aside goes over a road, a ramp or a
--     freeway, only painted crosswalks do (Abdur 2026-12-24).
--   * Waiting walkers idle or check their phone instead of standing frozen.
--   * Crowd size by device and time of day (fewer late at night; phones get fewer).
--   * Pairs that meet may stop to chat (bubble lines).
--   * A car tearing past close (40+ mph) makes people jump aside, shout and point after
--     it; police driving by make standing people turn and look.
--   * Loud cars (Shared/NoiseEvents from Nafis's CarSounds: pops, bangs, limiter, screaming
--     revs, neutral revs included) terrorise the street: haters flinch, back off and shout,
--     fans turn, cheer and hype it up. Louder exhausts carry further (Nafis 2026-11-26).
-- Rigs: the friends-list avatars + townsfolk Nafis's Server/PedestrianTemplates hands to
-- this player (PlayerGui.NafisPedestrians). Animations: Roblox's stock R15 walk / idle.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local CarBoxes = require(ReplicatedStorage.Abdur.CarBoxes)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Contract = require(ReplicatedStorage.Shared.Contract)
local CityTraffic = require(ReplicatedStorage.Shared.CityTraffic)
local Highway = require(ReplicatedStorage.Shared.Highway)
local CityHangouts = require(script.Parent.CityHangouts)
local CombatMath = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("CombatMath"))
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))
local Townsfolk = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur"):WaitForChild("Townsfolk"))
-- Sidewalks of every street outside the old downtown grid (Abdur 2026-12-22: life all over the map).
local StreetNet = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("StreetNet"))
local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))
local UiKit = require(script.Parent.UiKit)
local CityAudio = require(script.Parent.CityAudio)
local NoiseEvents = require(ReplicatedStorage.Shared.NoiseEvents)

local CityLife = {}

local player = Players.LocalPlayer
local MAX_PEDS_DESKTOP = 40
local MAX_PEDS_TOUCH = 25
local SPAWN_RADIUS = 260
local DESPAWN_RADIUS = 420
local WALK_SPEED = 5.5
local CROSS_SPEED_BOOST = 1.25 -- walkers hurry a bit on the crosswalk
local CHAT_CHANCE = 0.35
local WALK_ANIM = "rbxassetid://507777826" -- Roblox stock R15 walk
local IDLE_ANIM = "rbxassetid://507766388" -- Roblox stock R15 idle
-- Roblox stock R15 emotes (from the default Animate script) for gestures.
local GESTURES = {
	Wave = "rbxassetid://507770239",
	Point = "rbxassetid://507770453",
	Laugh = "rbxassetid://507770818",
	Cheer = "rbxassetid://507770677",
}
local LOITER_CHANCE = 0.25 -- share of new people who stand around for a while first
local DOOR_EXIT_SHARE = 0.3 -- share of new people who walk out of a nearby door (cafe, club)
local DOOR_ENTER_CHANCE = 0.35 -- a walker passing a door goes in

local ROAD = 4 * CityLayout.LaneWidth
local R = ROAD / 2 + 6 -- walking line: 6 studs past the kerb (sidewalks are 16 wide)
local SIDEWALK_Y = Highway.Origin.Y + 0.6

local LINES = {
	"You heading uptown?",
	"This traffic is unreal today.",
	"Did you see that car fly by?",
	"Coffee first, then work.",
	"My train was stuck again.",
	"Best pizza is two blocks down.",
	"Sirens again... every night.",
	"Are those cops chasing someone?",
	"Meet you at the plaza later?",
	"That billboard changed again.",
	"Did you catch the game last night?",
	"Watch it, that cab almost hit me!",
	"I swear that car was doing 150.",
	"See you at the subway.",
	"Long day. Real long day.",
	"Hey! Haven't seen you in forever!",
	"Wait for the light, it's quick.",
	"Did you hear an explosion just now?",
}

-- Reactions to the action on the street: a car tearing past close makes people jump
-- aside (and shout); police going by makes them turn and point.
local DODGE_RADIUS = 16 -- a fast car this close (and heading their way) startles people
local DODGE_LOOKAHEAD = 0.6 -- seconds ahead along the car's path that count as "close"
local DODGE_MIN_SPEED = Contract.Units.MphToStudsPerSecond(40)
local DODGE_STEP = 6 -- studs they hop away from the car's path
local DODGE_SPEED = 18
local DODGE_SECONDS = 1.4
local WATCH_RADIUS = 45 -- police this close make people look
local WATCH_CHANCE = 0.5
local SHOUT_CHANCE = 0.45
local SHOUTS = {
	"WHOA!",
	"Are you crazy?!",
	"Slow down!",
	"Hey! Watch it!",
	"That was close!",
	"Somebody call the cops!",
	"My coffee!",
}

-- side "E" / "W": a corner of the downtown grid; "N": one of StreetNet's
type Corner = { side: string, k: number, j: number, sx: number, sy: number, cross: boolean? }
type Ped = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	from: Corner,
	to: Corner,
	walk: AnimationTrack,
	idle: AnimationTrack,
	baseSpeed: number,
	state: string, -- "walking" | "waiting" | "crossing" | "chatting" | "loitering"
	loiterUntil: number,
	nextGesture: number,
	gestures: { [string]: AnimationTrack },
	chattingUntil: number,
	ignoreUntil: number,
	reactUntil: number, -- no new reaction (dodge / watch) before this
	startledUntil: number, -- dodging a fast car until this
	mood: string, -- reaction to loud cars: "hater" | "fan" | "meh"
	partner: Ped?,
	roadSince: number?, -- on the asphalt outside a crossing since then
	held: boolean?, -- letting a car pass
	round: { model: Model, sign: number, at: number, since: number }?, -- the car they walk round, which way
}

local peds: { Ped } = {}
local doors: { Attachment } = {}
local doorsAt = -math.huge
local random = Random.new()
local folder: Folder

local function cornerPosition(c: Corner): Vector3
	if c.side == "N" then
		return StreetNet.CornerPosition(c)
	end
	local x = CityLayout.AvenueX(c.side :: any, c.k)
	local along = CityLayout.StreetAlong(c.j)
	local p = CityLayout.Point(x + c.sx * R, along + c.sy * R)
	return Vector3.new(p.X, SIDEWALK_Y, p.Z)
end

local function valid(c: Corner): boolean
	return c.k >= 0 and c.k < CityLayout.Avenues and c.j >= 0 and c.j < CityLayout.Streets
end

-- Which crossing a leg from `a` to `b` is: nil (sidewalk), or (junction id, axis).
-- Crossing the avenue (sx flips) walks across the highway axis: "EW"; crossing the cross
-- street (sy flips) walks along it: "NS".
local function crossing(a: Corner, b: Corner): (string?, string?)
	if b.side == "N" then
		if b.cross then
			return "N", "N"
		end
		return nil, nil
	end
	if a.side ~= b.side or a.k ~= b.k or a.j ~= b.j then
		return nil, nil
	end
	local id = `{a.side}{a.k}_{a.j}`
	if a.sx ~= b.sx then
		return id, "EW"
	elseif a.sy ~= b.sy then
		return id, "NS"
	end
	return nil, nil
end

-- May someone step off the kerb towards corner `to` now?
local function canWalk(id: string, axis: string, to: Corner): boolean
	if id == "N" then
		return StreetNet.CanCross(to)
	end
	return CityTraffic.CanWalk(id, axis :: any)
end

local function neighbours(c: Corner): { Corner }
	if c.side == "N" then
		return StreetNet.Neighbours(c)
	end
	local list = {
		{ side = c.side, k = c.k, j = c.j + c.sy, sx = c.sx, sy = -c.sy }, -- down the avenue
		{ side = c.side, k = c.k + c.sx * (if c.side == "E" then 1 else -1), j = c.j, sx = -c.sx, sy = c.sy }, -- down the street
		{ side = c.side, k = c.k, j = c.j, sx = -c.sx, sy = c.sy }, -- crosswalk over the avenue
		{ side = c.side, k = c.k, j = c.j, sx = c.sx, sy = -c.sy }, -- crosswalk over the street
	}
	local result = {}
	for _, n in list do
		-- The frontage avenue's highway-side sidewalk backs onto the barrier: skip it.
		local towardHighway = (c.side == "E" and n.sx < 0) or (c.side == "W" and n.sx > 0)
		if valid(n) and not (n.k == 0 and towardHighway) then
			-- Never over a freeway or a ramp; asphalt only on the crosswalks.
			local from, to = cornerPosition(c), cornerPosition(n)
			if
				if crossing(c, n)
					then not StreetNet.OnRoad(from) and not StreetNet.OnRoad(to)
					else StreetNet.ClearWalk(from, to)
			then
				table.insert(result, n)
			end
		end
	end
	return result
end

local function nearestCorner(position: Vector3): Corner?
	local lateral, along = CityLayout.ToLocal(position) -- city coordinates (Nafis 2026-11-15: the city can move)
	-- outside the downtown grid: the nearest street with sidewalks
	local half = CityLayout.AvenueX("E", CityLayout.Avenues - 1)
	if
		along < CityLayout.Start - 60
		or along > CityLayout.End + 60
		or lateral > half + 60
		or lateral < CityLayout.AvenueX("W", CityLayout.Avenues - 1) - 60
	then
		return StreetNet.NearestCorner(position)
	end
	local side = if lateral > 0 then "E" else "W"
	local bestK, bestDx = 0, math.huge
	for k = 0, CityLayout.Avenues - 1 do
		local dx = math.abs(CityLayout.AvenueX(side :: any, k) - lateral)
		if dx < bestDx then
			bestK, bestDx = k, dx
		end
	end
	local j = math.clamp(math.round((along - CityLayout.Start) / CityLayout.BlockAlong), 0, CityLayout.Streets - 1)
	return { side = side, k = bestK, j = j, sx = if random:NextNumber() < 0.5 then -1 else 1, sy = 1 }
end

local function templates(): { Model }
	local gui = player:FindFirstChild("PlayerGui")
	local source = gui and gui:FindFirstChild("NafisPedestrians")
	return if source then source:GetChildren() :: { Model } else {}
end

local function loadTrack(humanoid: Humanoid, id: string): AnimationTrack
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	return (animator :: Animator):LoadAnimation(animation)
end

-- Fewer people late at night (Nafis's DayNight drives Lighting.ClockTime).
local function crowdSize(): number
	local base = if UiKit.IsCompact() then MAX_PEDS_TOUCH else MAX_PEDS_DESKTOP
	local t = Lighting.ClockTime
	local factor = if t >= 1 and t < 5.5 then 0.45 elseif t >= 22 or t < 1 then 0.75 else 1
	local camera = workspace.CurrentCamera
	local place = if camera then StreetNet.PeopleShare(camera.Focus.Position) else 1
	return math.floor(base * factor * place * Quality.Get().crowd)
end

-- Starts the next leg: sidewalk legs walk straight away; crossings wait for WALK.
local function startLeg(ped: Ped)
	local id, axis = crossing(ped.from, ped.to)
	if id and axis then
		if canWalk(id, axis, ped.to) then
			ped.state = "crossing"
			ped.humanoid.WalkSpeed = ped.baseSpeed * CROSS_SPEED_BOOST
			ped.walk:Play(0.2)
			ped.idle:Stop(0.2)
			ped.humanoid:MoveTo(cornerPosition(ped.to))
		else
			ped.state = "waiting"
			ped.humanoid:MoveTo(ped.root.Position)
			ped.walk:Stop(0.3)
			ped.idle:Play(0.3)
			-- Face the crossing while waiting at the kerb.
			local target = cornerPosition(ped.to)
			ped.root.CFrame = CFrame.lookAt(ped.root.Position, Vector3.new(target.X, ped.root.Position.Y, target.Z))
		end
	else
		ped.state = "walking"
		ped.humanoid.WalkSpeed = ped.baseSpeed
		ped.walk:Play(0.2)
		ped.idle:Stop(0.2)
		ped.humanoid:MoveTo(cornerPosition(ped.to))
	end
end

-- A mission van stands across the walking line (Server/Quests/QuestVan): go round it on the house
-- side instead of walking into it.
local VAN_AHEAD = 20 -- studs from the van's middle where people start round it
local function roundVans(now: number)
	local vans = CollectionService:GetTagged("QuestVan")
	if #vans == 0 then
		return
	end
	for _, ped in peds do
		if ped.state ~= "walking" or ped.partner then
			continue
		end
		local goal = cornerPosition(ped.to)
		for _, van in vans do
			if not van:IsA("Model") then
				continue
			end
			local pivot = van:GetPivot()
			local here, there = pivot:PointToObjectSpace(ped.root.Position), pivot:PointToObjectSpace(goal)
			-- Coming up to it, close beside its line, and the way on lies past it.
			if
				math.abs(here.X) < 6.5
				and math.abs(here.Z) < VAN_AHEAD
				and math.abs(here.Z) > 9
				and here.Z * there.Z < 0
			then
				local front = if here.Z > 0 then 1 else -1
				local first = pivot:PointToWorldSpace(Vector3.new(7.3, 0, front * 12.5))
				local second = pivot:PointToWorldSpace(Vector3.new(7.3, 0, -front * 13))
				local speed = math.max(ped.baseSpeed, 1)
				local toFirst = (first - ped.root.Position).Magnitude / speed
				ped.state = "startled" -- (left alone by the walk logic until it is past)
				ped.startledUntil = now + toFirst + 25.5 / speed
				ped.humanoid.WalkSpeed = ped.baseSpeed
				ped.humanoid:MoveTo(Vector3.new(first.X, ped.root.Position.Y, first.Z))
				task.delay(toFirst, function()
					if ped.model.Parent and ped.state == "startled" then
						ped.humanoid:MoveTo(Vector3.new(second.X, ped.root.Position.Y, second.Z))
					end
				end)
				break
			end
		end
	end
end

local function chooseNext(ped: Ped)
	local options = neighbours(ped.to)
	local filtered = {}
	for _, n in options do
		if
			not (
				n.side == ped.from.side
				and n.k == ped.from.k
				and n.j == ped.from.j
				and n.sx == ped.from.sx
				and n.sy == ped.from.sy
			)
		then
			table.insert(filtered, n)
		end
	end
	local choices = if #filtered > 0 then filtered else options
	if #choices == 0 then
		ped.from, ped.to = ped.to, ped.from -- nowhere on: back the way they came
		return
	end
	ped.from = ped.to
	ped.to = choices[random:NextInteger(1, #choices)]
end

-- A step of `distance` away from something that doesn't land on the road: else to either side,
-- else stay put.
local function safeStep(ped: Ped, away: Vector3, distance: number): Vector3
	local position = ped.root.Position
	local across = away:Cross(Vector3.yAxis)
	for _, dir in { away, across, -across, -away } do
		if StreetNet.ClearWalk(position, position + dir * distance) then
			return position + dir * distance
		end
	end
	return position
end

-- Anyone who still ends up on the asphalt outside a crossing hurries back to the sidewalk; if
-- they can't get off it, they go.
local OFF_ROAD_SECONDS = 4
local function keepOffRoad(ped: Ped, now: number): boolean
	if ped.state == "crossing" or ped.state == "hit" or not StreetNet.OnRoad(ped.root.Position) then
		ped.roadSince = nil
		return true
	end
	local since = ped.roadSince
	if since then
		return now - since < OFF_ROAD_SECONDS
	end
	ped.roadSince = now
	if ped.partner then
		ped.partner.partner = nil
		ped.partner = nil
	end
	local a, b = cornerPosition(ped.from), cornerPosition(ped.to)
	local flat = (b - a) * Vector3.new(1, 0, 1)
	local offset = (ped.root.Position - a) * Vector3.new(1, 0, 1)
	local share = math.clamp(offset:Dot(flat) / math.max(flat:Dot(flat), 1), 0, 1)
	if crossing(ped.from, ped.to) then
		share = math.round(share)
	end
	ped.state = "startled"
	ped.startledUntil = now + OFF_ROAD_SECONDS - 0.5
	ped.idle:Stop(0.1)
	ped.walk:Play(0.1)
	ped.humanoid.WalkSpeed = DODGE_SPEED
	ped.humanoid:MoveTo(a:Lerp(b, share))
	return true
end

-- `door`: come out of this doorway (a "Door" attachment from Server/CityDressing).
-- Each person's attitude to loud cars (Nafis 2026-11-26: "some bad and some good").
local function moodRoll(): string
	local r = random:NextNumber()
	return if r < 0.45 then "hater" elseif r < 0.8 then "fan" else "meh"
end

local function spawnPed(near: Vector3, door: Attachment?)
	local pool = templates()
	if #pool == 0 then
		return
	end
	local start = if door
		then nearestCorner(door.WorldPosition)
		else nearestCorner(
			near + Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * SPAWN_RADIUS
		)
	if not start then
		return
	end
	local options = neighbours(start)
	if #options == 0 then
		return
	end
	-- Spawn on sidewalk legs only (never mid-crosswalk).
	local sidewalk = {}
	for _, n in options do
		if not crossing(start, n) then
			table.insert(sidewalk, n)
		end
	end
	if #sidewalk == 0 then
		return
	end
	local target = sidewalk[random:NextInteger(1, #sidewalk)]
	local model = pool[random:NextInteger(1, #pool)]:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		model:Destroy()
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model:SetAttribute("Owner", Names.Owner)
	-- Solid to the ground only: a walker against the bumper held a slow car still.
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "CarChassis" -- Shared/CollisionGroups
		end
	end
	Townsfolk.Style(model, Quality.Get().low, nil)
	local a, b = cornerPosition(start), cornerPosition(target)
	if door and not StreetNet.ClearWalk(door.WorldPosition, b) then
		model:Destroy() -- that corner is over the street from the door
		return
	end
	-- somewhere along the way, but near enough to be seen (the outer blocks are 400 long)
	local share = random:NextNumber(0, 0.9)
	for _ = 1, 4 do
		if (a:Lerp(b, share) - near).Magnitude < DESPAWN_RADIUS * 0.75 then
			break
		end
		share = random:NextNumber(0, 0.9)
	end
	local spot = a:Lerp(b, share) + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	if door then
		-- Step out of the doorway and head for the corner.
		CityAudio.DoorUsed(door)
		local at = door.WorldPosition
		spot = Vector3.new(at.X, SIDEWALK_Y + humanoid.HipHeight + root.Size.Y / 2, at.Z)
	end
	model:PivotTo(CFrame.lookAt(spot, spot + (b - a) * Vector3.new(1, 0, 1)))
	model.Parent = folder
	local ped: Ped = {
		model = model,
		humanoid = humanoid,
		root = root,
		from = start,
		to = target,
		walk = loadTrack(humanoid, WALK_ANIM),
		idle = loadTrack(humanoid, IDLE_ANIM),
		baseSpeed = WALK_SPEED * random:NextNumber(0.85, 1.15),
		state = "walking",
		loiterUntil = 0,
		nextGesture = 0,
		gestures = {},
		chattingUntil = 0,
		ignoreUntil = 0,
		reactUntil = 0,
		mood = moodRoll(),
		startledUntil = 0,
		partner = nil,
	}
	humanoid.WalkSpeed = ped.baseSpeed
	if not door and random:NextNumber() < LOITER_CHANCE then
		-- Hang around for a bit (turned towards the street or the shops), then walk on.
		ped.state = "loitering"
		ped.loiterUntil = os.clock() + random:NextNumber(15, 35)
		ped.nextGesture = os.clock() + random:NextNumber(3, 8)
		local side = (b - a):Cross(Vector3.yAxis) * (if random:NextNumber() < 0.5 then 1 else -1)
		model:PivotTo(CFrame.lookAt(spot, spot + side))
		ped.idle:Play()
	else
		ped.walk:Play()
		humanoid:MoveTo(b)
	end
	humanoid.MoveToFinished:Connect(function(reached)
		if
			ped.state == "chatting"
			or ped.state == "waiting"
			or ped.state == "loitering"
			or ped.state == "entering"
			or ped.state == "startled"
			or not model.Parent
		then
			return
		end
		if not reached then
			humanoid:MoveTo(cornerPosition(ped.to)) -- MoveTo times out after 8 s: keep going
			return
		end
		chooseNext(ped)
		startLeg(ped)
	end)
	table.insert(peds, ped)
end

-- One-shot gesture (wave, point, laugh, cheer); tracks are loaded once per person.
local function gesture(ped: Ped, name: string)
	local track = ped.gestures[name]
	if not track then
		local id = GESTURES[name]
		if not id then
			return
		end
		track = loadTrack(ped.humanoid, id)
		track.Looped = false
		ped.gestures[name] = track
	end
	track:Play(0.2)
end

local GESTURE_NAMES = { "Point", "Laugh", "Cheer", "Wave" }

local function startChat(a: Ped, b: Ped)
	local untilTime = os.clock() + random:NextNumber(5, 9)
	for _, ped in { a, b } do
		ped.state = "chatting"
		ped.chattingUntil = untilTime
		ped.humanoid:MoveTo(ped.root.Position)
		ped.walk:Stop(0.3)
		ped.idle:Play(0.3)
	end
	a.partner, b.partner = b, a
	a.root.CFrame = CFrame.lookAt(a.root.Position, Vector3.new(b.root.Position.X, a.root.Position.Y, b.root.Position.Z))
	b.root.CFrame = CFrame.lookAt(b.root.Position, Vector3.new(a.root.Position.X, b.root.Position.Y, a.root.Position.Z))
	gesture(a, "Wave") -- "hey!"
	task.spawn(function()
		local speaker = a
		while os.clock() < untilTime - 1 and a.model.Parent and b.model.Parent do
			local head = speaker.model:FindFirstChild("Head")
			if head then
				pcall(TextChatService.DisplayBubble, TextChatService, head, LINES[random:NextInteger(1, #LINES)])
			end
			if random:NextNumber() < 0.35 then
				gesture(speaker, if random:NextNumber() < 0.5 then "Point" else "Laugh")
			end
			speaker = if speaker == a then b else a
			task.wait(random:NextNumber(1.8, 2.8))
		end
	end)
end

local function finishChat(ped: Ped)
	ped.partner = nil
	ped.chattingUntil = 0
	ped.ignoreUntil = os.clock() + 6
	startLeg(ped) -- resumes the current leg (waits again if it's a crossing on DON'T WALK)
end

local function say(ped: Ped, line: string)
	local head = ped.model:FindFirstChild("Head")
	if head then
		pcall(TextChatService.DisplayBubble, TextChatService, head, line)
	end
end

-- Fast cars near people: the player's car, and police (lights on or not).
type Mover = { position: Vector3, velocity: Vector3, police: boolean }
local function movers(): { Mover }
	local list: { Mover } = {}
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if body then
		table.insert(list, { position = body.Position, velocity = body.AssemblyLinearVelocity, police = false })
	end
	for _, cop in CollectionService:GetTagged(Names.Tags.PoliceCar) do
		local copBody = cop:IsA("Model") and cop.PrimaryPart
		if copBody then
			table.insert(
				list,
				{ position = copBody.Position, velocity = copBody.AssemblyLinearVelocity, police = true }
			)
		end
	end
	return list
end

-- Jump aside from a car tearing past, maybe shout, then point after it.
local function startle(ped: Ped, mover: Mover, now: number)
	if ped.state == "crossing" then
		-- Halfway over: run for the far kerb, don't stop or jump about on the road.
		ped.reactUntil = now + 5
		ped.humanoid.WalkSpeed = DODGE_SPEED
		if random:NextNumber() < SHOUT_CHANCE then
			say(ped, SHOUTS[random:NextInteger(1, #SHOUTS)])
		end
		return
	end
	local flat = Vector3.new(mover.velocity.X, 0, mover.velocity.Z)
	local across = flat.Unit:Cross(Vector3.yAxis)
	local side = (ped.root.Position - mover.position):Dot(across)
	local away = across * (if side >= 0 then 1 else -1)
	if ped.partner then
		local partner = ped.partner
		ped.partner = nil
		partner.partner = nil
		partner.ignoreUntil = now + 4
	end
	ped.state = "startled"
	ped.startledUntil = now + DODGE_SECONDS
	ped.reactUntil = now + 5
	ped.idle:Stop(0.1)
	ped.walk:Play(0.1)
	ped.humanoid.WalkSpeed = DODGE_SPEED
	ped.humanoid.Jump = true
	ped.humanoid:MoveTo(safeStep(ped, away, DODGE_STEP))
	if random:NextNumber() < SHOUT_CHANCE then
		say(ped, SHOUTS[random:NextInteger(1, #SHOUTS)])
	end
	task.delay(0.6, function()
		if ped.model.Parent and ped.state == "startled" then
			gesture(ped, "Point")
		end
	end)
end

-- Loud cars: haters flinch, back off and complain; fans turn, cheer and hype it up.
local NOISE_RADIUS = 25 -- studs a quiet pop reaches; loudness adds up to NOISE_RADIUS_LOUD more
local NOISE_RADIUS_LOUD = 75
local HATER_LINES = {
	"TURN IT DOWN!",
	"Some of us live here!",
	"My ears!!",
	"It's the middle of the day, buddy!",
	"I'm calling the cops!",
	"Get a real car!",
	"You scared my dog!",
	"Ugh, not this guy again.",
	"Grow up!",
}
local FAN_LINES = {
	"YOOO!",
	"SEND IT!",
	"Do it again!!",
	"That sounds INSANE!",
	"Bro I got that on video!",
	"Listen to that thing!",
	"Let it eat!!",
	"Now THAT'S a car!",
	"Rev it!! REV IT!",
}

local function reactToNoise(noise: NoiseEvents.Noise)
	local now = os.clock()
	local boom = noise.kind == "bang" or noise.kind == "limiter"
	local radius = (NOISE_RADIUS + NOISE_RADIUS_LOUD * noise.loudness) * (if boom then 1.25 else 1)
	for _, ped in peds do
		if
			now >= ped.reactUntil
			and ped.state ~= "entering"
			and ped.state ~= "startled"
			and ped.state ~= "crossing" -- (nobody stops on a crosswalk)
			and ped.mood ~= "meh"
		then
			local offset = ped.root.Position - noise.position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local dist = flat.Magnitude
			-- Closer and louder = more likely to react; not everyone turns at once.
			if dist < radius and random:NextNumber() < 0.35 + 0.5 * (1 - dist / radius) then
				ped.reactUntil = now + random:NextNumber(4, 7)
				local look = Vector3.new(noise.position.X, ped.root.Position.Y, noise.position.Z)
				if ped.partner then
					local partner = ped.partner
					ped.partner = nil
					partner.partner = nil
					partner.ignoreUntil = now + 4
				end
				if ped.mood == "hater" then
					if dist < 18 or (boom and dist < 35) then
						-- Flinch and back away from the car.
						local away = if dist > 0.1 then flat.Unit else Vector3.xAxis
						ped.state = "startled"
						ped.startledUntil = now + DODGE_SECONDS
						ped.idle:Stop(0.1)
						ped.walk:Play(0.1)
						ped.humanoid.WalkSpeed = DODGE_SPEED
						ped.humanoid:MoveTo(safeStep(ped, away, DODGE_STEP * 1.5))
						ped.humanoid.Jump = boom
					elseif ped.state ~= "walking" and ped.state ~= "crossing" then
						ped.root.CFrame = CFrame.lookAt(ped.root.Position, look)
					end
					if random:NextNumber() < 0.6 then
						say(ped, HATER_LINES[random:NextInteger(1, #HATER_LINES)])
					end
					task.delay(0.7, function()
						if ped.model.Parent then
							gesture(ped, "Point")
						end
					end)
				else
					-- Fans stop to watch, turn to the car and hype it up, then walk on.
					local wasMoving = ped.state == "walking" or ped.state == "crossing"
					if wasMoving then
						ped.humanoid:MoveTo(ped.root.Position)
					end
					ped.root.CFrame = CFrame.lookAt(ped.root.Position, look)
					local roll = random:NextNumber()
					gesture(ped, if roll < 0.6 then "Cheer" elseif roll < 0.8 then "Wave" else "Point")
					if random:NextNumber() < 0.6 then
						say(ped, FAN_LINES[random:NextInteger(1, #FAN_LINES)])
					end
					if wasMoving then
						task.delay(2.5, function()
							if ped.model.Parent and ped.state ~= "startled" then
								startLeg(ped)
							end
						end)
					end
				end
			end
		end
	end
end

-- Turn to watch a police car go by (sometimes pointing).
local function watch(ped: Ped, mover: Mover, now: number)
	ped.reactUntil = now + 6
	if ped.state == "walking" or ped.state == "crossing" then
		return -- busy getting somewhere: no time to stare
	end
	local at = Vector3.new(mover.position.X, ped.root.Position.Y, mover.position.Z)
	ped.root.CFrame = CFrame.lookAt(ped.root.Position, at)
	if random:NextNumber() < 0.5 then
		gesture(ped, "Point")
	end
end

local function reactToCars(now: number)
	local list = movers()
	if #list == 0 then
		return
	end
	for _, ped in peds do
		if now >= ped.reactUntil and ped.state ~= "entering" and ped.state ~= "startled" then
			local position = ped.root.Position
			for _, mover in list do
				local speed = Vector3.new(mover.velocity.X, 0, mover.velocity.Z).Magnitude
				if speed >= DODGE_MIN_SPEED then
					-- Closest the car comes to this person over the next moment.
					local ahead = mover.position + mover.velocity * DODGE_LOOKAHEAD
					local nearNow = (Vector3.new(position.X - mover.position.X, 0, position.Z - mover.position.Z)).Magnitude
					local nearSoon = (Vector3.new(position.X - ahead.X, 0, position.Z - ahead.Z)).Magnitude
					if math.min(nearNow, nearSoon) < DODGE_RADIUS then
						startle(ped, mover, now)
						break
					elseif mover.police and nearNow < WATCH_RADIUS and random:NextNumber() < WATCH_CHANCE then
						watch(ped, mover, now)
						break
					end
				end
			end
		end
	end
end

-- Hits (play-test 2026-11-15: "make it so you can hit the people walking around").
-- Cartoon only: the person tumbles through the air, bounces once, lies still for a moment
-- and vanishes in a puff. No blood, no gore. Scripted flight (not physics), so a flying
-- body never pushes the car around. The server scores it and adds police heat.
local HIT_MIN_SPEED = Contract.Units.MphToStudsPerSecond(12)
local HIT_MARGIN = 1.5 -- studs around the car's box that still count as a hit
local HIT_LAUNCH = 0.75 -- share of the car's speed the body flies off with
local HIT_LIFT = 38 -- studs/s upwards
local HIT_MAX_SPEED = 140
local GRAVITY = 196.2
local LIE_SECONDS = 2.2
local SCREAMS = { "AAAH!", "WHOA!", "MY HAT!", "NOT AGAIN!", "OOF!" }
local PANIC_RADIUS = 30 -- people this close to a hit run off

type Flyer = {
	model: Model,
	position: Vector3,
	velocity: Vector3,
	rotation: CFrame,
	spinAxis: Vector3,
	spinRate: number,
	bounced: boolean,
	landedAt: number?,
	groundY: number,
	height: number,
}
local flyers: { Flyer } = {}
local pedHitRemote: RemoteEvent? = nil

local function puff(position: Vector3)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(235, 235, 240))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(0.6, 0.9)
	smoke.Speed = NumberRange.new(6, 12)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Rate = 0
	smoke.Parent = part
	part.Parent = folder
	smoke:Emit(18)
	task.delay(1.5, function()
		part:Destroy()
	end)
end

-- `velocity`: of whatever hit them, coming from `from`. `report`: it was this player's doing.
local function knockFlying(ped: Ped, from: Vector3, velocity: Vector3, report: boolean)
	local index = table.find(peds, ped)
	if index then
		table.remove(peds, index)
	end
	if ped.partner then
		ped.partner.partner = nil
		ped.partner = nil
	end
	ped.state = "hit"
	for _, track in ped.humanoid:GetPlayingAnimationTracks() do
		track:Stop(0)
	end
	ped.humanoid.PlatformStand = true
	ped.root.Anchored = true
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	-- Thrown along its path, a little off to the side they were on.
	local right = flat.Unit:Cross(Vector3.yAxis)
	local side = (ped.root.Position - from):Dot(right)
	local sideways = right * (if side >= 0 then 1 else -1) * flat.Magnitude * 0.18
	local launch = flat * HIT_LAUNCH + sideways
	if launch.Magnitude > HIT_MAX_SPEED then
		launch = launch.Unit * HIT_MAX_SPEED
	end
	local pivot = ped.model:GetPivot()
	local _, size = ped.model:GetBoundingBox()
	table.insert(flyers, {
		model = ped.model,
		position = pivot.Position,
		velocity = launch + Vector3.new(0, HIT_LIFT + flat.Magnitude * 0.12, 0),
		rotation = pivot.Rotation,
		spinAxis = (flat.Unit:Cross(Vector3.yAxis) + Vector3.new(0, random:NextNumber(-0.4, 0.4), 0)).Unit,
		spinRate = random:NextNumber(8, 14),
		bounced = false,
		groundY = pivot.Position.Y,
		height = size.Y,
	})
	say(ped, SCREAMS[random:NextInteger(1, #SCREAMS)])
	-- Everyone nearby runs for it.
	for _, other in peds do
		if (other.root.Position - ped.root.Position).Magnitude < PANIC_RADIUS and other.state ~= "entering" then
			startle(other, { position = from, velocity = velocity, police = false }, os.clock())
		end
	end
	if report and pedHitRemote then
		pedHitRemote:FireServer(ped.root.Position)
	end
end

-- The same for people sitting or queueing (Client/CityHangouts).
local function knockSeated(a: Vector3, b: Vector3, radius: number, from: Vector3, velocity: Vector3, report: boolean)
	for _, model in CityHangouts.TakeHit(a, b, radius) do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart")
		if humanoid and root then
			knockFlying({ model = model, humanoid = humanoid, root = root } :: any, from, velocity, report)
		end
	end
end

-- A shot along `a`-`b` (Server/Combat tells us about our own), or a blast (a == b).
local SHOT_PUSH = 45 -- studs/s
local function hitAlong(a: Vector3, b: Vector3, radius: number, report: boolean)
	for i = #peds, 1, -1 do
		local ped = peds[i]
		local position = ped.root.Position
		if CombatMath.segmentDistance(position, a, b) <= radius then
			local way = if (b - a).Magnitude > 1 then b - a else position - a
			way = Vector3.new(way.X, 0, way.Z)
			if way.Magnitude < 0.1 then
				way = -ped.root.CFrame.LookVector
			end
			knockFlying(ped, a, way.Unit * SHOT_PUSH, report)
		end
	end
	local along = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local push = if along.Magnitude > 1 then along.Unit else Vector3.xAxis
	knockSeated(a, b, radius, a, push * SHOT_PUSH, report)
end

-- Every frame: does the player's car overlap anyone?
local function checkHits()
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body then
		return
	end
	local velocity = body.AssemblyLinearVelocity
	if Vector3.new(velocity.X, 0, velocity.Z).Magnitude < HIT_MIN_SPEED then
		return
	end
	local box, size = car:GetBoundingBox()
	local half = size / 2 + Vector3.new(HIT_MARGIN, HIT_MARGIN, HIT_MARGIN)
	-- Look a little ahead so a fast car can't skip over someone between frames.
	local lead = velocity * (1 / 60)
	local nose = box.LookVector * half.Z
	knockSeated(box.Position - nose, box.Position + nose, half.X, body.Position, velocity, true)
	for i = #peds, 1, -1 do
		local ped = peds[i]
		local position = ped.root.Position
		for _, offset in { Vector3.zero, lead } do
			local localPoint = box:PointToObjectSpace(position - offset)
			if
				math.abs(localPoint.X) < half.X
				and math.abs(localPoint.Y) < half.Y + 2
				and math.abs(localPoint.Z) < half.Z
			then
				knockFlying(ped, body.Position, velocity, true)
				break
			end
		end
	end
end

-- Nobody walks over, through or into a car (Abdur 2026-12-24): people let a moving car go by, walk
-- round a standing one, and are nudged aside when one rolls up to them.
local BODY_RADIUS = 1.4
local NUDGE_SPEED = 14 -- studs/s, plus the car's own speed
local HOLD_SECONDS = 0.9 -- a car this close in time is let past
local BLOCKED_SECONDS = 5 -- trying to get round a car this long: back the way they came
local PERSONAL_SPACE = 2.6 -- studs between two people (middle to middle)
local PASS_SPEED = 4 -- studs/s they swerve past each other

-- Nor through each other: two people about to touch swerve to their own right.
local spots: { Vector3 } = {} -- where everyone stands this frame (read once, not once per pair)
local function keepApart(dt: number)
	table.clear(spots)
	for i, ped in peds do
		spots[i] = ped.root.Position
	end
	for i, a in peds do
		local at = spots[i]
		for j = i + 1, #peds do
			local other = spots[j]
			if math.abs(at.X - other.X) >= PERSONAL_SPACE or math.abs(at.Z - other.Z) >= PERSONAL_SPACE then
				continue -- (almost every pair)
			end
			local b = peds[j]
			local offset = at - other
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local distance = flat.Magnitude
			if
				distance >= PERSONAL_SPACE
				or math.abs(offset.Y) > 4
				or a.state == "entering"
				or b.state == "entering"
			then
				continue
			end
			local away = if distance > 0.05 then flat / distance else Vector3.xAxis
			local push = away * math.min((PERSONAL_SPACE - distance) / 2, NUDGE_SPEED * dt)
			local swerve = away:Cross(Vector3.yAxis) * PASS_SPEED * dt
			a.root.CFrame += push + (if a.state == "walking" or a.state == "crossing" then swerve else Vector3.zero)
			b.root.CFrame -= push + (if b.state == "walking" or b.state == "crossing" then swerve else Vector3.zero)
			at = a.root.Position
			spots[j] = b.root.Position
		end
	end
end

local function keepClearOfCars(dt: number)
	-- Only the cars within 60 studs of the patch the people stand on (the check below is 60 studs too).
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, ped in peds do
		local at = ped.root.Position
		minX, maxX = math.min(minX, at.X), math.max(maxX, at.X)
		minZ, maxZ = math.min(minZ, at.Z), math.max(maxZ, at.Z)
	end
	local boxes: { CarBoxes.Box } = {}
	for _, box in CarBoxes.List() do
		local at = box.position
		if at.X > minX - 60 and at.X < maxX + 60 and at.Z > minZ - 60 and at.Z < maxZ + 60 then
			table.insert(boxes, box)
		end
	end
	local own = Contract.GetPlayerCar(player)
	local now = os.clock()
	for _, ped in peds do
		local position = ped.root.Position
		local toGoal: Vector3? = nil -- worked out only when a car is near
		local moving = ped.state == "walking" or ped.state == "crossing"
		local hold = false
		for _, box in boxes do
			local dx, dz = position.X - box.position.X, position.Z - box.position.Z
			if dx * dx + dz * dz > 3600 or math.abs(position.Y - box.position.Y) > 9 then
				continue
			end
			local goal = toGoal
			if not goal then
				local flat = (cornerPosition(ped.to) - position) * Vector3.new(1, 0, 1)
				goal = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
				toGoal = goal
			end
			local out, way = CarBoxes.WayOut(position, BODY_RADIUS, box)
			if out then
				if box.model == own and box.velocity.Magnitude >= HIT_MIN_SPEED then
					continue -- (that is a hit: checkHits)
				end
				local most = (NUDGE_SPEED + box.velocity.Magnitude) * dt
				local shift = if out.Magnitude > most then out.Unit * most else out
				if (moving or ped.state == "entering") and goal:Dot(way) < -0.2 then
					-- The way on is through the car: along its side, then on.
					local side = way:Cross(Vector3.yAxis)
					local round = ped.round
					if not round or round.model ~= box.model or now - round.at > 0.6 then
						local bias = goal:Dot(side)
						if math.abs(bias) < 0.35 then
							bias = Vector3.new(dx, 0, dz):Dot(side)
						end
						round = { model = box.model, sign = if bias < 0 then -1 else 1, at = now, since = now }
						ped.round = round
					end
					local around = round :: any
					around.at = now
					shift += side * around.sign * ped.baseSpeed * dt
					if now - around.since > BLOCKED_SECONDS and ped.state == "walking" then
						-- No way past (a car right across the pavement): turn round.
						ped.round = nil
						ped.from, ped.to = ped.to, ped.from
						startLeg(ped)
					end
				end
				position += shift
				ped.root.CFrame += shift
			elseif moving and box.speed > 4 then
				local ahead = math.min(box.speed * HOLD_SECONDS, 45)
				local longer = table.clone(box)
				longer.position += box.look * (ahead / 2)
				longer.halfLength += ahead / 2
				-- About to step into its way (already in it: keep going, out of there).
				if
					not CarBoxes.WayOut(position, BODY_RADIUS, longer)
					and CarBoxes.WayOut(position + goal * 2.5, BODY_RADIUS, longer)
				then
					hold = true
				end
			end
		end
		if hold and not ped.held then
			ped.held = true
			ped.humanoid.WalkSpeed = 0
			ped.walk:Stop(0.2)
			ped.idle:Play(0.2)
		elseif ped.held and not hold then
			ped.held = nil
			if moving then
				ped.humanoid.WalkSpeed = ped.baseSpeed * (if ped.state == "crossing" then CROSS_SPEED_BOOST else 1)
				ped.idle:Stop(0.2)
				ped.walk:Play(0.2)
			end
		end
	end
end

local function updateFlyers(dt: number)
	local now = os.clock()
	for i = #flyers, 1, -1 do
		local f = flyers[i]
		if f.landedAt then
			if now - f.landedAt > LIE_SECONDS then
				puff(f.position)
				f.model:Destroy()
				table.remove(flyers, i)
			end
		else
			f.velocity -= Vector3.new(0, GRAVITY * dt, 0)
			f.position += f.velocity * dt
			f.rotation = CFrame.fromAxisAngle(f.spinAxis, f.spinRate * dt) * f.rotation
			if f.position.Y <= f.groundY and f.velocity.Y < 0 then
				f.position = Vector3.new(f.position.X, f.groundY, f.position.Z)
				if not f.bounced and f.velocity.Magnitude > 25 then
					f.bounced = true
					f.velocity = Vector3.new(f.velocity.X * 0.45, -f.velocity.Y * 0.35, f.velocity.Z * 0.45)
					f.spinRate *= 0.5
				else
					-- Lie flat, face up, where they landed.
					f.landedAt = now
					local flatForward = Vector3.new(f.rotation.LookVector.X, 0, f.rotation.LookVector.Z)
					if flatForward.Magnitude < 0.1 then
						flatForward = Vector3.zAxis
					end
					f.rotation = CFrame.lookAt(Vector3.zero, Vector3.yAxis, flatForward.Unit).Rotation
					f.position = Vector3.new(f.position.X, f.groundY - f.height / 2 + 0.6, f.position.Z)
				end
			end
			if f.model.Parent then
				f.model:PivotTo(CFrame.new(f.position) * f.rotation)
			end
		end
	end
end

-- Every doorway in the city that is streamed in, kept as they come and go (searching the whole
-- city folder every 2 s was a visible hitch).
local allDoors: { [Attachment]: boolean } = {}
local doorsFrom: Instance? = nil

local function watchDoors()
	local abdur = workspace:FindFirstChild("Abdur")
	local cityLife = abdur and abdur:FindFirstChild("CityLife")
	if not cityLife or cityLife == doorsFrom then
		return
	end
	doorsFrom = cityLife
	table.clear(allDoors)
	local function add(d: Instance)
		if d:IsA("Attachment") and d.Name == "Door" then
			allDoors[d] = true
		end
	end
	cityLife.DescendantAdded:Connect(add)
	cityLife.DescendantRemoving:Connect(function(d)
		allDoors[d :: any] = nil
	end)
	for _, d in cityLife:GetDescendants() do
		add(d)
	end
end

function CityLife.Start()
	NoiseEvents.Connect(function(noise)
		if #peds > 0 then
			reactToNoise(noise)
		end
	end)
	folder = Instance.new("Folder")
	folder.Name = "AbdurPedestrians"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Remotes")
	pedHitRemote = remotes:WaitForChild(Names.Remotes.PedHit, 10) :: RemoteEvent?
	if pedHitRemote then
		pedHitRemote.OnClientEvent:Connect(function(a: Vector3, b: Vector3, radius: number)
			hitAlong(a, b, radius, true)
		end)
	end
	workspace.ChildAdded:Connect(function(blast)
		if blast:IsA("Explosion") and blast.BlastRadius > 0 then
			hitAlong(blast.Position, blast.Position, blast.BlastRadius, false)
		end
	end)
	-- A police officer who is hit shouts like everybody else (Server/PoliceNpcs).
	task.spawn(function()
		workspace:WaitForChild("PoliceBodies").ChildAdded:Connect(function(body)
			if not body:GetAttribute("Burnt") then
				say({ model = body } :: any, SCREAMS[random:NextInteger(1, #SCREAMS)])
			end
		end)
	end)
	RunService.Heartbeat:Connect(function(dt)
		if #peds > 0 then
			checkHits()
			keepApart(dt)
			keepClearOfCars(dt)
		end
		if #flyers > 0 then
			updateFlyers(dt)
		end
	end)

	local timer = 0
	RunService.Heartbeat:Connect(function(dt)
		timer += dt
		if timer < 0.25 then
			return
		end
		timer = 0
		local camera = workspace.CurrentCamera
		local focus = camera and camera.Focus.Position or Vector3.zero
		local inCity = nearestCorner(focus) ~= nil
		local now = os.clock()
		for i = #peds, 1, -1 do
			local ped = peds[i]
			if
				not ped.model.Parent
				or not inCity
				or (ped.root.Position - focus).Magnitude > DESPAWN_RADIUS
				or not keepOffRoad(ped, now)
			then
				ped.model:Destroy()
				table.remove(peds, i)
			elseif ped.state == "chatting" and now > ped.chattingUntil then
				finishChat(ped)
			elseif ped.state == "startled" and now > ped.startledUntil then
				ped.ignoreUntil = now + 4
				startLeg(ped) -- shake it off and carry on (waits at the kerb if DON'T WALK)
			elseif ped.state == "loitering" then
				if now > ped.loiterUntil then
					startLeg(ped) -- walk on
				elseif now > ped.nextGesture then
					ped.nextGesture = now + random:NextNumber(6, 12)
					gesture(ped, GESTURE_NAMES[random:NextInteger(1, #GESTURE_NAMES)])
				end
			elseif ped.state == "waiting" then
				-- Step off the kerb on a steady WALK only.
				local id, axis = crossing(ped.from, ped.to)
				if id and axis and canWalk(id, axis, ped.to) then
					startLeg(ped)
				end
			end
		end
		if not inCity then
			return
		end
		reactToCars(now)
		roundVans(now)
		-- Doors near the camera (cached every 2 s): people come out of them and go into them.
		if now - doorsAt > 2 then
			doorsAt = now
			table.clear(doors)
			watchDoors()
			for d in allDoors do
				if (d.WorldPosition - focus).Magnitude < 160 then
					table.insert(doors, d)
				end
			end
		end
		for i = #peds, 1, -1 do
			local ped = peds[i]
			if ped.state == "walking" and now > ped.ignoreUntil then
				for _, door in doors do
					if (door.WorldPosition - ped.root.Position).Magnitude < 12 then -- doors sit ~10 off the walking line
						if random:NextNumber() < DOOR_ENTER_CHANCE then
							-- Pop inside: walk to the door, then gone.
							ped.state = "entering"
							CityAudio.DoorUsed(door)
							ped.humanoid:MoveTo(door.WorldPosition)
							local model = ped.model
							task.delay(2.5, function()
								model:Destroy()
							end)
						end
						ped.ignoreUntil = now + 8
						break
					end
				end
			end
		end
		-- One new person in a frame at most: three at once made the picture hitch.
		local wanted = crowdSize()
		if #peds < wanted then
			task.spawn(function()
				for i = 1, 3 do
					if i > 1 then
						task.wait(0.07)
					end
					if #peds >= wanted then
						return
					end
					local door = if #doors > 0 and random:NextNumber() < DOOR_EXIT_SHARE
						then doors[random:NextInteger(1, #doors)]
						else nil
					spawnPed(focus, door)
				end
			end)
		end
		-- Meetings: two walkers (on sidewalks, not crossings) close together may chat.
		for i, a in peds do
			if a.state == "walking" and now > a.ignoreUntil then
				for j = i + 1, #peds do
					local b = peds[j]
					if
						b.state == "walking"
						and now > b.ignoreUntil
						and (a.root.Position - b.root.Position).Magnitude < 5
					then
						if random:NextNumber() < CHAT_CHANCE then
							startChat(a, b)
						else
							a.ignoreUntil, b.ignoreUntil = now + 4, now + 4 -- passed by
						end
						break
					end
				end
			end
		end
	end)
end

return CityLife
