-- Keeps shoes on the cabin floor. The normal sit pose hangs the shins straight down, through the bottom of the car.
-- Looks only: every client bends the legs of the people it can see in a car. Seats, cars and driving are not touched.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local NEAR = 150 -- studs from the camera
local SEATS = { DriverSeat = true, PassengerSeat = true }
local SIDES = { "Left", "Right" }

type Leg = {
	hip: any,
	knee: any,
	ankle: any,
	hip0: CFrame,
	hip1: CFrame,
	knee0: CFrame,
	knee1: CFrame,
	ankle0: CFrame,
	ankle1: CFrame,
	thigh: number,
	shin: number,
	sole: number,
	foot: number,
}
local rigs: { [Model]: { torso: BasePart, legs: { Leg }, size: number } } = {}
local floors: { [Instance]: { y: number, at: number } } = {}

-- old avatars use Motor6D, new ones AnimationConstraint: both take a Transform between two fixed frames
local function joint(part: Instance?, name: string): (any, CFrame, CFrame)
	local j: any = part and part:FindFirstChild(name)
	if not j then
		return nil, CFrame.identity, CFrame.identity
	elseif j:IsA("Motor6D") then
		return j, j.C0, j.C1
	elseif j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
		return j, j.Attachment0.CFrame, j.Attachment1.CFrame
	end
	return nil, CFrame.identity, CFrame.identity
end

local function measure(char: Model)
	local torso = char:FindFirstChild("LowerTorso") :: BasePart?
	if not torso then
		return nil
	end
	local rig = rigs[char]
	if rig and rig.torso == torso and rig.size == torso.Size.Y and rig.legs[1].ankle.Parent then
		return rig
	end
	local legs = {}
	for _, side in SIDES do
		local upper = char:FindFirstChild(side .. "UpperLeg")
		local lower = char:FindFirstChild(side .. "LowerLeg")
		local foot = char:FindFirstChild(side .. "Foot") :: BasePart?
		local hip, hip0, hip1 = joint(upper, side .. "Hip")
		local knee, knee0, knee1 = joint(lower, side .. "Knee")
		local ankle, ankle0, ankle1 = joint(foot, side .. "Ankle")
		if not (hip and knee and ankle and foot) then
			return nil
		end
		table.insert(legs, {
			hip = hip,
			knee = knee,
			ankle = ankle,
			hip0 = hip0,
			hip1 = hip1,
			knee0 = knee0,
			knee1 = knee1,
			ankle0 = ankle0,
			ankle1 = ankle1,
			thigh = (knee0.Position - hip1.Position).Magnitude,
			shin = (ankle0.Position - knee1.Position).Magnitude,
			sole = ankle1.Y + foot.Size.Y / 2,
			foot = foot.Size.Z / 2,
		})
	end
	rig = { torso = torso, legs = legs, size = torso.Size.Y }
	rigs[char] = rig
	return rig
end

-- height of the cabin floor in the seat's own space
local function floorOf(seat: BasePart): number
	local known = floors[seat]
	if known and os.clock() - known.at < 5 then
		return known.y
	end
	local y = seat.Size.Y / 2 - 0.05
	local car = seat:FindFirstAncestorWhichIsA("Model")
	local cabin = car and car:FindFirstChild("Interior", true)
	if cabin and cabin:IsA("BasePart") then
		local c, s = seat.CFrame:ToObjectSpace(cabin.CFrame), cabin.Size
		local low = c.Y
			- (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2
		if math.abs(low - y) < 0.6 then
			y = low + 0.06
		end
	end
	floors[seat] = { y = y, at = os.clock() }
	return y
end

local function pose(char: Model, seat: BasePart)
	local rig = measure(char)
	if not rig then
		return
	end
	local floor = floorOf(seat)
	local car = seat.Parent
	local front = car and car:FindFirstChild("DriverSeat", true) :: BasePart?
	local rear = front and front ~= seat and seat.CFrame:ToObjectSpace(front.CFrame).Z < -1
	local toes = if seat.Name == "DriverSeat" then math.rad(32) else math.rad(10)
	local torso = seat.CFrame:ToObjectSpace(rig.torso.CFrame)
	for _, leg in rig.legs do
		local hip = torso * leg.hip0
		local h = hip.Position
		local reach = (leg.thigh + leg.shin) * 0.95
		local short = reach < 2.4 -- too short to reach over the front of the seat: legs lie along the cushion
		local tilt = if short then math.rad(32) else toes
		local down = h.Y - (floor + leg.sole * math.cos(tilt) + leg.foot * math.sin(tilt))
		if short then
			down = math.min(down, -0.08)
		end
		local along = math.sqrt(math.max(reach * reach - down * down, 0.04))
		along = math.min(along, if rear then 1.5 else 2.9)
		-- two bones in one upright plane, knee up; angles are measured from straight ahead, up is positive
		local d = math.clamp(math.sqrt(along * along + down * down), math.abs(leg.thigh - leg.shin) + 0.01, reach)
		local aim = math.atan2(-down, along)
		local open = math.acos(math.clamp((leg.thigh ^ 2 + d * d - leg.shin ^ 2) / (2 * leg.thigh * d), -1, 1))
		local a = aim + open
		local ky, kz = h.Y + math.sin(a) * leg.thigh, h.Z - math.cos(a) * leg.thigh
		local ty, tz = h.Y + math.sin(aim) * d, h.Z - math.cos(aim) * d
		local b = math.atan2(ty - ky, kz - tz)
		-- a leg part hangs down its own -Y: turning it forward by 90 degrees points it straight ahead
		local upperTurn, lowerTurn = CFrame.Angles(math.pi / 2 + a, 0, 0), CFrame.Angles(math.pi / 2 + b, 0, 0)
		local upper = CFrame.new(h) * upperTurn * CFrame.new(-leg.hip1.Position)
		local knee = (upper * leg.knee0).Position
		local lower = CFrame.new(knee) * lowerTurn * CFrame.new(-leg.knee1.Position)
		local ankle = (lower * leg.ankle0).Position
		local foot = CFrame.new(ankle) * CFrame.Angles(tilt, 0, 0) * CFrame.new(-leg.ankle1.Position)
		leg.hip.Transform = hip:ToObjectSpace(upper * leg.hip1)
		leg.knee.Transform = (upper * leg.knee0):ToObjectSpace(lower * leg.knee1)
		leg.ankle.Transform = (lower * leg.ankle0):ToObjectSpace(foot * leg.ankle1)
	end
end

RunService.PreSimulation:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local human = char and char:FindFirstChildOfClass("Humanoid")
		local seat = human and human.SeatPart
		if char and seat and SEATS[seat.Name] and (seat.Position - eye).Magnitude < NEAR then
			pose(char, seat)
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(20)
		for char in rigs do
			if not char.Parent then
				rigs[char] = nil
			end
		end
		for seat in floors do
			if not seat.Parent then
				floors[seat] = nil
			end
		end
	end
end)
