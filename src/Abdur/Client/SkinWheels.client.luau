--!strict
-- Wheel motion for car skins that ship one mesh per corner: all four roll with the road and the
-- front pair steers. Visual only: the chassis, the hitbox and the server's welds stay as they are.
-- A skin opts in with attributes on each wheel part (set at import):
--   WheelCorner "FL" | "FR" | "RL" | "RR", HubOffset (part centre to hub), RollRadius, WheelRoll
--   (false on calipers: they steer but never roll).
-- First user: MercC3. Same method as ElantisWheels, but for any car with the attributes.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))
-- Police skins carry the same wheel attributes (2026-12-20), so their wheels turn too.
local TAGS = { Contract.Tags.PlayerCar, Names.Tags.PoliceCar }
local LOCK = math.rad(24) -- full steering lock
local TURN_RATE = 9 -- smoothing for other players' cars, per second
local FAR = 600 -- studs: a wheel is smaller than a pixel or two past this
local NEAR = 60 -- always turned this close (mirrors, shadows, a quick look back)

type Joint = { weld: Weld, fixed: WeldConstraint, front: boolean, roll: boolean, hub: CFrame, rest: CFrame }
type State = {
	joints: { [MeshPart]: Joint },
	body: BasePart?,
	radius: number,
	wheelbase: number,
	spin: number,
	yaw: number,
	added: RBXScriptConnection?,
	shownSpin: number?, -- what the wheels were last set to
	shownYaw: number?,
}

local active: { [Model]: State } = {}

local function drop(joint: Joint)
	if joint.fixed.Parent and joint.fixed.Part0 and joint.fixed.Part1 then
		joint.fixed.Enabled = true
	end
	joint.weld:Destroy()
end

local function release(car: Instance)
	local state = active[car :: Model]
	if not state then
		return
	end
	active[car :: Model] = nil
	if state.added then
		state.added:Disconnect()
	end
	for _, joint in state.joints do
		drop(joint)
	end
end

-- Take one wheel part over from its server weld. Ignores anything that isn't a ready wheel part.
local function take(state: State, part: Instance?)
	if not part or not part:IsA("MeshPart") or state.joints[part] then
		return
	end
	-- The original Avdi export has independent hubs with the older RS3Corner name.
	local rs3 = part:GetAttribute("RS3Corner")
	local corner = part:GetAttribute("WheelCorner") or rs3
	local offset = part:GetAttribute("HubOffset")
	local radius = part:GetAttribute("RollRadius")
	if typeof(corner) ~= "string" or typeof(offset) ~= "Vector3" or typeof(radius) ~= "number" then
		return
	end
	local fixed = part:FindFirstChildOfClass("WeldConstraint")
	local body = fixed and fixed.Part0
	if not fixed or not body or not fixed.Enabled or fixed.Part1 ~= part then
		return
	end
	local base = body.CFrame:ToObjectSpace(part.CFrame)
	local hub = base.Position + offset
	local weld = Instance.new("Weld")
	weld.Name = "SkinWheel"
	weld.Part0 = body
	weld.Part1 = part
	weld.C0 = base
	weld.Parent = part
	fixed.Enabled = false
	state.body = body
	state.shownSpin = nil -- a wheel that just streamed in has to be set
	state.radius = radius
	state.wheelbase = math.max(state.wheelbase, math.abs(hub.Z) * 2)
	state.joints[part] = {
		weld = weld,
		fixed = fixed,
		front = string.sub(corner, 1, 1) == "F",
		roll = part:GetAttribute("WheelRoll") ~= false and not (rs3 and part.Name == "Calipers"),
		hub = CFrame.new(hub),
		rest = CFrame.new(-offset) * base.Rotation,
	}
end

local function attach(car: Instance)
	if not car:IsA("Model") or active[car] then
		return
	end
	local state: State = { joints = {}, body = nil, radius = 1, wheelbase = 1, spin = 0, yaw = 0, added = nil }
	active[car] = state
	-- Parts can stream in, or get their weld, after the car is tagged.
	state.added = car.DescendantAdded:Connect(function(item)
		if item:IsA("MeshPart") or item:IsA("WeldConstraint") then
			task.defer(function()
				if active[car] == state then
					take(state, if item:IsA("WeldConstraint") then item.Parent else item)
				end
			end)
		end
	end)
	for _, part in car:GetChildren() do
		take(state, part)
	end
end

for _, tag in TAGS do
	CollectionService:GetInstanceAddedSignal(tag):Connect(attach)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(release)
	for _, car in CollectionService:GetTagged(tag) do
		attach(car)
	end
end

RunService:BindToRenderStep("AbdurSkinWheels", Enum.RenderPriority.Camera.Value - 2, function(dt)
	local camera = workspace.CurrentCamera
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	for car, state in active do
		local body = state.body
		if not body or not body.Parent or next(state.joints) == nil then
			continue
		end
		local speed = body.CFrame.LookVector:Dot(body.AssemblyLinearVelocity)
		local input = car:GetAttribute("SteerInput")
		if typeof(input) == "number" then
			state.yaw = -math.clamp(input, -1, 1) * LOCK -- already smoothed by CarController
		else
			-- Other players' cars: work the angle out from how the car is turning.
			local target = if math.abs(speed) > 2
				then math.clamp(math.atan(body.AssemblyAngularVelocity.Y * state.wheelbase / speed), -LOCK, LOCK)
				else 0
			state.yaw += (target - state.yaw) * math.min(dt * TURN_RATE, 1)
		end
		state.spin = (state.spin - speed * dt / state.radius) % (math.pi * 2)
		-- Nobody sees these turn: behind the camera, far off, or standing still as they are.
		local offset = body.Position - eye
		local distance = offset.Magnitude
		if distance > FAR or (distance > NEAR and offset:Dot(look) < 0) then
			continue
		end
		if
			state.shownSpin
			and math.abs(state.spin - state.shownSpin) < 0.002
			and math.abs(state.yaw - (state.shownYaw or 0)) < 0.002
		then
			continue
		end
		state.shownSpin, state.shownYaw = state.spin, state.yaw
		local steer = CFrame.Angles(0, state.yaw, 0)
		local roll = CFrame.Angles(state.spin, 0, 0)
		for part, joint in state.joints do
			if part.Parent ~= car or not joint.weld.Parent then
				drop(joint)
				state.joints[part] = nil
				continue
			end
			local pose = joint.hub
			if joint.front then
				pose *= steer
			end
			if joint.roll then
				pose *= roll
			end
			joint.weld.C0 = pose * joint.rest
		end
	end
end)

