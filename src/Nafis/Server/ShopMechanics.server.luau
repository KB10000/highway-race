--!strict
-- Mechanics working in the tuning shop (overnight plan B7 + B8). When the warehouse is placed
-- (Server/TuningShopBuilding -> workspace.TuningShop with an "Origin" CFrame attribute), a
-- few NPC mechanics in work overalls walk between work spots - the car lifts, the exhaust
-- rig, the benches along the back wall - and stop at each to work for a while (idle, now and
-- then pointing at the job). They never stand in the drive-in lane, and the shop is a safe
-- zone, so nothing can hurt them. Stock Roblox R15 animations; server-side so everyone sees
-- the same people.

local Players = game:GetService("Players")

local COUNT = 5
local WALK_ANIM = "rbxassetid://507777826" -- Roblox stock R15 walk
local IDLE_ANIM = "rbxassetid://507766388" -- Roblox stock R15 idle
local POINT_ANIM = "rbxassetid://507770453" -- Roblox stock R15 point
-- Generated for this game (Studio animation generator, owned by Nafis, 2026-11-12).
local CROUCH_WORK_ANIM = "rbxassetid://110436436490392" -- crouched at a wheel with a wrench
local BENCH_WORK_ANIM = "rbxassetid://95275627783050" -- standing at a bench, tools in both hands
local LANE_HALF = 9 -- keep this far from the centre line (the drive-in / dyno lane)

-- Work spots in the shop's local frame (Blender X, Y; door at -Y), matching tuningshop.py.
local SPOTS: { Vector2 } = {}
-- What each spot looks at, and whether the job there is low (crouched at a car) or at a bench.
local FACE: { Vector2 } = {}
local LOW: { boolean } = {}
local function spotAt(at: Vector2, face: Vector2, low: boolean)
	table.insert(SPOTS, at)
	table.insert(FACE, face)
	table.insert(LOW, low)
end
for _, x in { -52, -26, 26, 52 } do -- either side of each car lift, and in front of it
	spotAt(Vector2.new(x - 5, -6), Vector2.new(x, -6), true)
	spotAt(Vector2.new(x + 5, -6), Vector2.new(x, -6), true)
	spotAt(Vector2.new(x, -15), Vector2.new(x, -6), true)
end
spotAt(Vector2.new(-27, 26), Vector2.new(-30, 26), false) -- exhaust rig
spotAt(Vector2.new(-33, 26), Vector2.new(-30, 26), false)
for _, x in { -60, -40, -20, 20, 40, 60 } do -- benches / tool walls along the back
	spotAt(Vector2.new(x, 52), Vector2.new(x, 60), false)
end

local OVERALLS = {
	Color3.fromRGB(30, 50, 95), -- navy
	Color3.fromRGB(205, 95, 20), -- shop orange
	Color3.fromRGB(45, 45, 50), -- charcoal
}
local SKIN = {
	Color3.fromRGB(255, 220, 190),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 94),
	Color3.fromRGB(141, 85, 54),
	Color3.fromRGB(94, 60, 40),
}

local random = Random.new()

local shop = workspace:WaitForChild("TuningShop", math.huge) :: Instance
local origin = shop:GetAttribute("Origin")
if typeof(origin) ~= "CFrame" then
	warn("[ShopMechanics] TuningShop has no Origin attribute; no mechanics")
	return
end
local shopOrigin: CFrame = origin

local function world(spot: Vector2): Vector3
	return (shopOrigin * CFrame.new(spot.X, 3, -spot.Y)).Position
end

local function makeMechanic(index: number): Model?
	local description = Instance.new("HumanoidDescription")
	local skin = SKIN[random:NextInteger(1, #SKIN)]
	local overalls = OVERALLS[(index - 1) % #OVERALLS + 1]
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.TorsoColor = overalls
	description.LeftLegColor = overalls
	description.RightLegColor = overalls
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[ShopMechanics] could not build a mechanic:", model)
		return nil
	end
	model.Name = "Mechanic"
	model:SetAttribute("Owner", "Nafis")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.WalkSpeed = 7
		humanoid.BreakJointsOnDeath = false
	end
	return model
end

local function loadTrack(humanoid: Humanoid, id: string): AnimationTrack
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	return (animator :: Animator):LoadAnimation(animation)
end

local taken: { [number]: boolean } = {}

local function pickSpot(current: number?): number
	for _ = 1, 20 do
		local i = random:NextInteger(1, #SPOTS)
		if i ~= current and not taken[i] and math.abs(SPOTS[i].X) > LANE_HALF then
			return i
		end
	end
	return current or 1
end

local function run(model: Model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	local walk = loadTrack(humanoid, WALK_ANIM)
	local idle = loadTrack(humanoid, IDLE_ANIM)
	local point = loadTrack(humanoid, POINT_ANIM)
	local crouchWork = loadTrack(humanoid, CROUCH_WORK_ANIM)
	local benchWork = loadTrack(humanoid, BENCH_WORK_ANIM)
	idle.Looped = true
	walk.Looped = true
	crouchWork.Looped = true
	benchWork.Looped = true
	local spot = pickSpot(nil)
	taken[spot] = true
	model:PivotTo(CFrame.new(world(SPOTS[spot])))
	model.Parent = shop
	root:SetNetworkOwner(nil)
	while model.Parent do
		-- Face the job and work on it for a while (crouched at a car, or at a bench / the rig).
		walk:Stop(0.2)
		local here = world(SPOTS[spot])
		local face = world(FACE[spot])
		model:PivotTo(CFrame.lookAt(here, Vector3.new(face.X, here.Y, face.Z)))
		local job = if LOW[spot] then crouchWork else benchWork
		job:Play(0.3)
		local workFor = random:NextNumber(6, 14)
		task.wait(workFor * 0.6)
		if random:NextNumber() < 0.35 then -- straighten up, point something out, carry on
			job:Stop(0.3)
			idle:Play(0.3)
			point:Play(0.15)
			task.wait(2)
			idle:Stop(0.3)
			job:Play(0.3)
		end
		task.wait(workFor * 0.4)
		job:Stop(0.3)
		-- Walk to another free spot.
		local nextSpot = pickSpot(spot)
		taken[spot] = nil
		taken[nextSpot] = true
		spot = nextSpot
		idle:Stop(0.2)
		walk:Play(0.2)
		humanoid:MoveTo(world(SPOTS[spot]))
		local arrived = false
		local conn = humanoid.MoveToFinished:Once(function()
			arrived = true
		end)
		local started = os.clock()
		while not arrived and os.clock() - started < 15 and model.Parent do
			task.wait(0.25)
		end
		conn:Disconnect()
		if not arrived and model.Parent then
			model:PivotTo(CFrame.new(world(SPOTS[spot]))) -- stuck: step there
		end
	end
end

for i = 1, COUNT do
	local mechanic = makeMechanic(i)
	if mechanic then
		task.spawn(run, mechanic)
	end
	task.wait(0.2)
end
