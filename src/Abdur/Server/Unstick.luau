--!strict
-- "Stuck? Press R" (play-test 2026-11-17: a car wedged against a traffic-light pole on the
-- sidewalk stayed stuck). Client/Unstick spots a stuck or tipped car and asks here; the
-- server checks it and puts the car back on the nearest road lane, upright, facing the
-- lane's traffic direction, at a standstill. Far from any road it falls back to
-- Contract.ResetCar (Nafis's respawn).
--
-- Rules: own seated car, not wrecked (the wreck recovery handles that) or parked, nearly
-- still, once per COOLDOWN seconds, and never while the police are closing in for a bust.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Roads = require(ReplicatedStorage.Shared.Roads)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local Police = require(script.Parent.Police)

local Unstick = {}

local COOLDOWN = 8 -- seconds between resets
local MAX_MPH = 8 -- a stuck car is (nearly) standing still
local LANE_REACH = 60 -- studs to look for a lane
local TRY_OFFSETS = { 0, 14, 28, -14, 42 } -- along the lane, until the spot is clear

local lastUse: { [Player]: number } = {}

local function groundAt(position: Vector3, exclude: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(position + Vector3.new(0, 8, 0), Vector3.new(0, -24, 0), params)
	return if hit then hit.Position.Y else position.Y
end

-- Body CFrame on the lane at `along`, or nil if something solid is in the way there.
local function spotOnLane(lane: Roads.Lane, along: number, car: Model, body: BasePart, exclude: { Instance }): CFrame?
	local point, direction = Roads.GetPointAt(lane, along)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	local y = groundAt(point, exclude) + body.Size.Y / 2 + 0.6
	local position = Vector3.new(point.X, y, point.Z)
	local cframe = CFrame.lookAt(position, position + flat.Unit)
	local extents = car:GetExtentsSize()
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = exclude
	overlap.RespectCanCollide = true
	-- A slightly smaller box raised off the road, so the road surface itself doesn't count.
	local box = Vector3.new(extents.X * 0.9, math.max(extents.Y - 1.5, 1), extents.Z * 0.9)
	local hits = workspace:GetPartBoundsInBox(cframe + Vector3.new(0, 0.75, 0), box, overlap)
	return if #hits == 0 then cframe else nil
end

local function unstick(player: Player): (boolean, string)
	local now = os.clock()
	if now - (lastUse[player] or -math.huge) < COOLDOWN then
		return false, "Wait"
	end
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	local seat = car and car:FindFirstChildOfClass("VehicleSeat")
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not car or not body or not seat or not character or not humanoid or seat.Occupant ~= humanoid then
		return false, "NoCar"
	end
	if car:GetAttribute(Contract.Attributes.Wrecked) or car:GetAttribute("Parked") or body.Anchored then
		return false, "Busy"
	end
	if character:GetAttribute("Fitting") then
		return false, "Busy"
	end
	if Police.GetBustProgress(player) > 0 then
		return false, "Bust" -- no dodging a bust with a reset
	end
	if Contract.Units.StudsPerSecondToMph(body.AssemblyLinearVelocity.Magnitude) > MAX_MPH then
		return false, "Moving"
	end
	lastUse[player] = now

	local exclude: { Instance } = { car, character }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	local target: CFrame? = nil
	local lane, along = Roads.FindNearestLane(body.Position, LANE_REACH)
	if lane then
		for _, offset in TRY_OFFSETS do
			target = spotOnLane(lane, along + offset, car, body, exclude)
			if target then
				break
			end
		end
	end
	if not target then
		Contract.ResetCar(player) -- no clear lane nearby: respawn
		return true, "Respawn"
	end

	local pivotOffset = body.CFrame:ToObjectSpace(car:GetPivot())
	car:PivotTo((target :: CFrame) * pivotOffset)
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
	car:SetAttribute(Contract.Attributes.Speed, 0)
	return true, "Lane"
end

function Unstick.Start()
	Roads.Init()
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Unstick) :: RemoteFunction
	-- lihfolk-ignore: remote-unvalidated-args (takes no arguments)
	remote.OnServerInvoke = function(player: Player)
		return unstick(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
end

return Unstick
