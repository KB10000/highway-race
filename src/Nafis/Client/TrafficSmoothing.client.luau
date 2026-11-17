-- Smooths city traffic (CityTraffic.server). The server moves each city car's anchored
-- root (and its Hitbox) a few times a second; anchored parts are not interpolated, so
-- cars would step. Here every new server pose goes in a short buffer and the car is
-- drawn a little in the past, lerped between poses (Shared/TrafficInterp). The Hitbox
-- follows so what you see is what you hit. Wrecked cars (unanchored) are left to physics.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local TrafficInterp = require(ReplicatedStorage.Nafis.TrafficInterp)

local STEP = TrafficInterp.STEP
local DELAY = TrafficInterp.DELAY

type Tracked = {
	buffer: { TrafficInterp.Sample },
	written: CFrame?, -- last root pose we set; any other value is a new server pose
	hitOffset: CFrame?, -- Hitbox relative to the root
}

local tracked: { [Model]: Tracked } = {}

local function track(model: Instance)
	if model:IsA("Model") and model:GetAttribute("City") then
		tracked[model] = { buffer = {} }
	end
end

CollectionService:GetInstanceAddedSignal(Contract.Tags.TrafficCar):Connect(track)
CollectionService:GetInstanceRemovedSignal(Contract.Tags.TrafficCar):Connect(function(model)
	tracked[model :: Model] = nil
end)
for _, model in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
	track(model)
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local function update()
	local now = os.clock()
	table.clear(parts)
	table.clear(cframes)
	for model, state in tracked do
		local root = model.PrimaryPart
		if not root then
			continue -- streamed out for now
		end
		if not root.Anchored or model:GetAttribute(Contract.Attributes.Wrecked) then
			tracked[model] = nil -- crash physics owns it
			continue
		end
		local hitbox = model:FindFirstChild("Hitbox") :: BasePart?
		local current = root.CFrame
		if current ~= state.written then
			TrafficInterp.Push(state.buffer, now, current, STEP)
			if hitbox and hitbox.Anchored and not state.hitOffset then
				state.hitOffset = current:ToObjectSpace(hitbox.CFrame)
			end
		end
		local a, b, alpha = TrafficInterp.Sample(state.buffer, now - DELAY)
		if not a then
			continue
		end
		local cf = (a :: CFrame):Lerp(b :: CFrame, alpha)
		state.written = cf
		table.insert(parts, root)
		table.insert(cframes, cf)
		if hitbox and hitbox.Anchored and state.hitOffset then
			table.insert(parts, hitbox)
			table.insert(cframes, cf * state.hitOffset)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Before rendering (what you see) and again before physics (what you hit), in case a
-- server pose replicated in between.
RunService.PreRender:Connect(update)
RunService.PreSimulation:Connect(update)
