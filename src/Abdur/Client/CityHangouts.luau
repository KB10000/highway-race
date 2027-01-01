--!strict
-- City life (P2b/P3): people who stay put. Fills the spots Server/CityDressing marks on
-- Nafis's street-life models near the camera:
--   cafe chairs (day + evening, chatting in pairs), benches, bus shelters (waiting),
--   food-cart queues (day), and at night club queues along the rope with a bouncer.
-- Local to this player, like the walkers (Client/CityLife), with its own small budget.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local UiKit = require(script.Parent.UiKit)
local Townsfolk = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur"):WaitForChild("Townsfolk"))
local Quality = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur"):WaitForChild("Quality"))
local CombatMath = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur"):WaitForChild("CombatMath"))
local StreetNet = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur"):WaitForChild("StreetNet"))

local CityHangouts = {}

local MAX_DESKTOP, MAX_TOUCH = 26, 12
-- Spots this close to the camera get filled: Abdur/Quality (150 studs; 100 on low graphics).
local IDLE_ANIM = "rbxassetid://507766388" -- Roblox stock R15 idle
local SIT_ANIM = "rbxassetid://2506281703" -- Roblox stock R15 sit
local GESTURES = { "rbxassetid://507770239", "rbxassetid://507770453", "rbxassetid://507770818" } -- wave, point, laugh

local CAFE_LINES = {
	"This latte is way too hot.",
	"Did you see the sirens earlier?",
	"I'm telling you, that car flew.",
	"Same time tomorrow?",
	"I need a vacation.",
	"They redid the menu again.",
	"Let's get the window table next time.",
}
local CLUB_LINES = {
	"How long is this line?",
	"I heard the DJ is amazing tonight.",
	"Is the bouncer letting anyone in?",
	"My feet are freezing.",
	"Last time we waited an hour.",
}

type Sitter = { model: Model, spot: Attachment, kind: string, nextLine: number, gesture: AnimationTrack? }

local sitters: { [Attachment]: Sitter } = {}
local EMPTY_SECONDS = 90 -- a spot stays empty this long after its person was hit
local emptyUntil: { [Attachment]: number } = setmetatable({}, { __mode = "k" }) :: any
local random = Random.new()
local folder: Folder

local function templates(): { Model }
	local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local source = gui and gui:FindFirstChild("NafisPedestrians")
	return if source then source:GetChildren() :: { Model } else {}
end

local function play(humanoid: Humanoid, id: string, looped: boolean): AnimationTrack
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = (animator :: Animator):LoadAnimation(animation)
	track.Looped = looped
	track:Play(0.2)
	return track
end

-- How many of each kind of spot should be taken right now (0..1), by time of day.
local function fill(kind: string): number
	local t = Lighting.ClockTime
	local night = t >= 20 or t < 4
	local day = t >= 7 and t < 19
	if kind == "Club" or kind == "Bouncer" then
		return if night then 0.85 else 0
	elseif kind == "Cafe" then
		return if day then 0.55 elseif t >= 19 and t < 23 then 0.7 else 0.1
	elseif kind == "Cart" then
		return if day then 0.5 else 0.1
	elseif kind == "Shelter" then
		return if t >= 6 and t < 23 then 0.4 else 0.15
	elseif kind == "Bench" then
		return if day then 0.35 else 0.15
	end
	return 0.3
end

-- Same answer for a spot for a while, so people don't pop in and out every check.
local function chosen(spot: Attachment, kind: string): boolean
	local slot = math.floor(os.clock() / 90)
	local p = spot.WorldPosition
	-- Well-mixed 0..1 per spot (neighbouring seats differ), reshuffled every 90 s.
	local n = math.sin(p.X * 12.9898 + p.Z * 78.233 + p.Y * 37.719 + slot * 0.6180339) * 43758.5453
	return n - math.floor(n) < fill(kind)
end

local function seat(spot: Attachment, kind: string, budget: number): boolean
	local pool = templates()
	if #pool == 0 or budget <= 0 then
		return false
	end
	local model = pool[random:NextInteger(1, #pool)]:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		model:Destroy()
		return false
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.PlatformStand = true
	root.Anchored = true
	local sitting = spot.Name == "Seat"
	local standHeight = humanoid.HipHeight + root.Size.Y / 2
	local cframe = if sitting
		then spot.WorldCFrame * CFrame.new(0, 0.55, 0.15)
		else spot.WorldCFrame + Vector3.new(0, standHeight, 0)
	model:PivotTo(cframe)
	model.Parent = folder
	play(humanoid, if sitting then SIT_ANIM else IDLE_ANIM, true)
	if spot.Name == "Bouncer" then
		-- A broader doorman (R15 body scale values live under the Humanoid).
		for name, value in { BodyDepthScale = 1.15, BodyWidthScale = 1.2 } do
			local scale = humanoid:FindFirstChild(name)
			if scale and scale:IsA("NumberValue") then
				scale.Value = value
			end
		end
	end
	Townsfolk.Style(model, Quality.Get().low, spot.Name)
	sitters[spot] = { model = model, spot = spot, kind = kind, nextLine = os.clock() + random:NextNumber(2, 8) }
	return true
end

local function release(spot: Attachment)
	local sitter = sitters[spot]
	if sitter then
		sitter.model:Destroy()
		sitters[spot] = nil
	end
end

-- Everyone within `radius` of the line `a`-`b` gives up their spot; the caller (Client/CityLife) gets
-- the models and throws them like the walkers.
function CityHangouts.TakeHit(a: Vector3, b: Vector3, radius: number): { Model }
	local hit = {}
	for spot, sitter in sitters do
		if CombatMath.segmentDistance(sitter.model:GetPivot().Position, a, b) <= radius then
			table.insert(hit, sitter.model)
			sitters[spot] = nil
			emptyUntil[spot] = os.clock() + EMPTY_SECONDS
		end
	end
	return hit
end

function CityHangouts.Start()
	folder = Instance.new("Folder")
	folder.Name = "AbdurHangouts"
	folder.Parent = workspace
	local maxPeople = if UiKit.IsCompact() then MAX_TOUCH else MAX_DESKTOP

	local timer = 0
	RunService.Heartbeat:Connect(function(dt)
		timer += dt
		if timer < 1 then
			return
		end
		timer = 0
		local abdur = workspace:FindFirstChild("Abdur")
		local cityLife = abdur and abdur:FindFirstChild("CityLife")
		local camera = workspace.CurrentCamera
		if not cityLife or not camera then
			return
		end
		local focus = camera.Focus.Position
		local budget = Quality.Get()
		local radius = budget.hangoutRadius
		local budgetMax = math.floor(maxPeople * budget.crowd)
		local now = os.clock()

		-- Release far or no-longer-wanted spots.
		local count = 0
		for spot, sitter in sitters do
			if
				not spot.Parent
				or (spot.WorldPosition - focus).Magnitude > radius + 30
				or not chosen(spot, sitter.kind)
			then
				release(spot)
			else
				count += 1
			end
		end

		-- Fill near spots, nearest first, up to the budget.
		local candidates = {}
		for _, spot in cityLife:GetDescendants() do
			if spot:IsA("Attachment") and not sitters[spot] and now >= (emptyUntil[spot] or 0) then
				local distance = (spot.WorldPosition - focus).Magnitude
				if distance <= radius then
					local kind = if spot.Name == "Bouncer" then "Bouncer" else spot:GetAttribute("Spot") or "Bench"
					if spot.Name ~= "Door" and chosen(spot, kind) and not StreetNet.OnRoad(spot.WorldPosition) then
						table.insert(candidates, { spot = spot, kind = kind, distance = distance })
					end
				end
			end
		end
		table.sort(candidates, function(a, b)
			return a.distance < b.distance
		end)
		for _, candidate in candidates do
			if count >= budgetMax then
				break
			end
			if seat(candidate.spot, candidate.kind, budgetMax - count) then
				count += 1
			end
		end

		-- Talk and fidget: cafe pairs chat, club queues grumble, people gesture now and then.
		for _, sitter in sitters do
			if now >= sitter.nextLine then
				sitter.nextLine = now + random:NextNumber(4, 10)
				local head = sitter.model:FindFirstChild("Head")
				local lines = if sitter.kind == "Cafe"
					then CAFE_LINES
					elseif sitter.kind == "Club" then CLUB_LINES
					else nil
				if head and lines and random:NextNumber() < 0.6 then
					pcall(TextChatService.DisplayBubble, TextChatService, head, lines[random:NextInteger(1, #lines)])
				end
				local humanoid = sitter.model:FindFirstChildOfClass("Humanoid")
				if humanoid and sitter.spot.Name ~= "Seat" and random:NextNumber() < 0.3 then
					play(humanoid, GESTURES[random:NextInteger(1, #GESTURES)], false)
				end
			end
		end
	end)
end

return CityHangouts
