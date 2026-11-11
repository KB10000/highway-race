--!strict
-- City life (P1): law-abiding pedestrians, local to this player. Takes over from Nafis's
-- Client/Pedestrians (same idea, same rig hand-over), and adds:
--   * Crossings obey the walk signals (Shared/CityTraffic): walkers wait at the kerb on
--     DON'T WALK / flashing, step off on a steady WALK, and cross a little brisker.
--     They never cross mid-block (the sidewalk graph only crosses at crosswalks).
--   * Waiting walkers idle or check their phone instead of standing frozen.
--   * Crowd size by device and time of day (fewer late at night; phones get fewer).
--   * Pairs that meet may stop to chat (bubble lines).
-- Rigs: the friends-list avatars + townsfolk Nafis's Server/PedestrianTemplates hands to
-- this player (PlayerGui.NafisPedestrians). Animations: Roblox's stock R15 walk / idle.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local CityTraffic = require(ReplicatedStorage.Shared.CityTraffic)
local Highway = require(ReplicatedStorage.Shared.Highway)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)
local CityAudio = require(script.Parent.CityAudio)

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

type Corner = { side: string, k: number, j: number, sx: number, sy: number }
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
	partner: Ped?,
}

local peds: { Ped } = {}
local doors: { Attachment } = {}
local doorsAt = -math.huge
local random = Random.new()
local folder: Folder

local function cornerPosition(c: Corner): Vector3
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

local function neighbours(c: Corner): { Corner }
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
			table.insert(result, n)
		end
	end
	return result
end

local function nearestCorner(position: Vector3): Corner?
	local lateral = Highway.GetLateralOffset(position)
	local along = Highway.GetDistanceAlong(position)
	if along < CityLayout.Start - 200 or along > CityLayout.End + 200 then
		return nil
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
	return math.floor(base * factor)
end

-- Starts the next leg: sidewalk legs walk straight away; crossings wait for WALK.
local function startLeg(ped: Ped)
	local id, axis = crossing(ped.from, ped.to)
	if id and axis then
		if CityTraffic.CanWalk(id, axis) then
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

local function chooseNext(ped: Ped)
	local options = neighbours(ped.to)
	local filtered = {}
	for _, n in options do
		if not (n.k == ped.from.k and n.j == ped.from.j and n.sx == ped.from.sx and n.sy == ped.from.sy) then
			table.insert(filtered, n)
		end
	end
	local choices = if #filtered > 0 then filtered else options
	ped.from = ped.to
	ped.to = choices[random:NextInteger(1, #choices)]
end

-- `door`: come out of this doorway (a "Door" attachment from Server/CityDressing).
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
	local a, b = cornerPosition(start), cornerPosition(target)
	local spot = a:Lerp(b, random:NextNumber(0, 0.9)) + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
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

function CityLife.Start()
	folder = Instance.new("Folder")
	folder.Name = "AbdurPedestrians"
	folder.Parent = workspace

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
			if not ped.model.Parent or not inCity or (ped.root.Position - focus).Magnitude > DESPAWN_RADIUS then
				ped.model:Destroy()
				table.remove(peds, i)
			elseif ped.state == "chatting" and now > ped.chattingUntil then
				finishChat(ped)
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
				if id and axis and CityTraffic.CanWalk(id, axis) then
					startLeg(ped)
				end
			end
		end
		if not inCity then
			return
		end
		-- Doors near the camera (cached every 2 s): people come out of them and go into them.
		if now - doorsAt > 2 then
			doorsAt = now
			table.clear(doors)
			local abdur = workspace:FindFirstChild("Abdur")
			local cityLife = abdur and abdur:FindFirstChild("CityLife")
			if cityLife then
				for _, d in cityLife:GetDescendants() do
					if d:IsA("Attachment") and d.Name == "Door" and (d.WorldPosition - focus).Magnitude < 160 then
						table.insert(doors, d)
					end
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
		local wanted = crowdSize()
		local attempts = 0
		while #peds < wanted and attempts < 3 do
			attempts += 1
			local door = if #doors > 0 and random:NextNumber() < DOOR_EXIT_SHARE
				then doors[random:NextInteger(1, #doors)]
				else nil
			spawnPed(focus, door)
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
