-- City pedestrians, local to this player: their friends' avatars (rigs handed over by
-- Server/PedestrianTemplates via PlayerGui.NafisPedestrians) walk the sidewalks of the
-- Shared.CityLayout grid, cross at crosswalks, and stop in pairs to chat (bubble chat).
-- Only spawned while the player is near the city; ~30 at a time around the camera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Highway = require(ReplicatedStorage.Shared.Highway)

local player = Players.LocalPlayer
local MAX_PEDS = 30
local SPAWN_RADIUS = 260
local DESPAWN_RADIUS = 420
local WALK_SPEED = 5.5
local CHAT_CHANCE = 0.35 -- when two pedestrians meet
local WALK_ANIM = "rbxassetid://507777826" -- Roblox default R15 walk
local IDLE_ANIM = "rbxassetid://507766388" -- Roblox default R15 idle

local ROAD = 4 * CityLayout.LaneWidth
local R = ROAD / 2 + 6 -- walking line: 6 studs past the kerb (sidewalks are 16 wide)
local SIDEWALK_Y = Highway.Origin.Y + 0.6

local LINES = {
	"You heading uptown?",
	"This traffic is unreal today.",
	"Did you see that car fly by?",
	"Coffee first, then work.",
	"I'm so late, my train was stuck.",
	"Best pizza is two blocks down.",
	"Sirens again... every night.",
	"Are those cops chasing someone?",
	"Meet you at the plaza later?",
	"That billboard changed again.",
	"It's freezing out here.",
	"Did you catch the game last night?",
	"Watch it, that cab almost hit me!",
	"Rent went up again, can you believe it?",
	"I swear that car was doing 150.",
	"See you at the subway.",
	"Long day. Real long day.",
	"Hey! Haven't seen you in forever!",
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
	chattingUntil: number,
	ignoreUntil: number, -- just passed someone without chatting
	partner: Ped?,
}

local peds: { Ped } = {}
local random = Random.new()
local folder = Instance.new("Folder")
folder.Name = "NafisPedestrians"
folder.Parent = workspace

local function cornerPosition(c: Corner): Vector3
	local x = CityLayout.AvenueX(c.side :: any, c.k)
	local along = CityLayout.StreetAlong(c.j)
	local p = CityLayout.Point(x + c.sx * R, along + c.sy * R)
	return Vector3.new(p.X, SIDEWALK_Y, p.Z)
end

local function valid(c: Corner): boolean
	return c.k >= 0 and c.k < CityLayout.Avenues and c.j >= 0 and c.j < CityLayout.Streets
end

-- Neighbouring corners: along the avenue, along the cross street, or across a crosswalk.
local function neighbours(c: Corner): { Corner }
	local list = {
		{ side = c.side, k = c.k, j = c.j + c.sy, sx = c.sx, sy = -c.sy }, -- down the avenue
		{ side = c.side, k = c.k + c.sx * (if c.side == "E" then 1 else -1), j = c.j, sx = -c.sx, sy = c.sy }, -- down the street
		{ side = c.side, k = c.k, j = c.j, sx = -c.sx, sy = c.sy }, -- crosswalk
		{ side = c.side, k = c.k, j = c.j, sx = c.sx, sy = -c.sy }, -- crosswalk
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

local function spawnPed(near: Vector3)
	local pool = templates()
	if #pool == 0 then
		return
	end
	local start =
		nearestCorner(near + Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * SPAWN_RADIUS)
	if not start then
		return
	end
	local options = neighbours(start)
	if #options == 0 then
		return
	end
	local target = options[random:NextInteger(1, #options)]
	local model = pool[random:NextInteger(1, #pool)]:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	if not humanoid or not root then
		model:Destroy()
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.WalkSpeed = WALK_SPEED * random:NextNumber(0.85, 1.15)
	local a, b = cornerPosition(start), cornerPosition(target)
	local t = random:NextNumber(0, 0.9)
	local spot = a:Lerp(b, t) + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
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
		chattingUntil = 0,
		ignoreUntil = 0,
		partner = nil,
	}
	ped.walk:Play()
	humanoid:MoveTo(b)
	humanoid.MoveToFinished:Connect(function(reached)
		if ped.chattingUntil > os.clock() or not model.Parent then
			return
		end
		if not reached then
			humanoid:MoveTo(cornerPosition(ped.to)) -- MoveTo times out after 8 s: keep going
			return
		end
		local nextOptions = neighbours(ped.to)
		-- Don't turn straight back unless it's a dead end.
		local filtered = {}
		for _, n in nextOptions do
			if not (n.k == ped.from.k and n.j == ped.from.j and n.sx == ped.from.sx and n.sy == ped.from.sy) then
				table.insert(filtered, n)
			end
		end
		local choices = if #filtered > 0 then filtered else nextOptions
		ped.from = ped.to
		ped.to = choices[random:NextInteger(1, #choices)]
		humanoid:MoveTo(cornerPosition(ped.to))
	end)
	table.insert(peds, ped)
end

local function startChat(a: Ped, b: Ped)
	local duration = random:NextNumber(5, 9)
	local untilTime = os.clock() + duration
	for _, ped in { a, b } do
		ped.chattingUntil = untilTime
		ped.humanoid:MoveTo(ped.root.Position)
		ped.walk:Stop(0.3)
		ped.idle:Play(0.3)
	end
	a.partner, b.partner = b, a
	a.root.CFrame = CFrame.lookAt(a.root.Position, Vector3.new(b.root.Position.X, a.root.Position.Y, b.root.Position.Z))
	b.root.CFrame = CFrame.lookAt(b.root.Position, Vector3.new(a.root.Position.X, b.root.Position.Y, a.root.Position.Z))
	task.spawn(function()
		local speaker = a
		while os.clock() < untilTime - 1 and a.model.Parent and b.model.Parent do
			local head = speaker.model:FindFirstChild("Head")
			if head then
				pcall(TextChatService.DisplayBubble, TextChatService, head, LINES[random:NextInteger(1, #LINES)])
			end
			speaker = if speaker == a then b else a
			task.wait(random:NextNumber(1.8, 2.8))
		end
	end)
end

local function finishChat(ped: Ped)
	ped.partner = nil
	ped.chattingUntil = 0
	ped.idle:Stop(0.3)
	ped.walk:Play(0.3)
	ped.humanoid:MoveTo(cornerPosition(ped.to))
end

local timer = 0
RunService.Heartbeat:Connect(function(dt)
	timer += dt
	if timer < 0.5 then
		return
	end
	timer = 0
	local camera = workspace.CurrentCamera
	local focus = camera and camera.Focus.Position or Vector3.zero
	local inCity = nearestCorner(focus) ~= nil
	for i = #peds, 1, -1 do
		local ped = peds[i]
		if not ped.model.Parent or not inCity or (ped.root.Position - focus).Magnitude > DESPAWN_RADIUS then
			ped.model:Destroy()
			table.remove(peds, i)
		elseif ped.chattingUntil > 0 and os.clock() > ped.chattingUntil then
			finishChat(ped)
		end
	end
	if inCity then
		local attempts = 0
		while #peds < MAX_PEDS and attempts < 4 do
			attempts += 1
			spawnPed(focus)
		end
		-- Meetings: two walking pedestrians close together may stop and chat.
		for i, a in peds do
			if a.chattingUntil == 0 and os.clock() > a.ignoreUntil then
				for j = i + 1, #peds do
					local b = peds[j]
					if
						b.chattingUntil == 0
						and os.clock() > b.ignoreUntil
						and (a.root.Position - b.root.Position).Magnitude < 5
					then
						if random:NextNumber() < CHAT_CHANCE then
							startChat(a, b)
						else
							a.ignoreUntil, b.ignoreUntil = os.clock() + 4, os.clock() + 4 -- passed by
						end
						break
					end
				end
			end
		end
	end
end)
