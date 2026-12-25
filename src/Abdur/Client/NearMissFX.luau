--!strict
-- The rush of air when you just miss a car (Abdur 2026-12-25): soft wisps torn back along the side
-- the other car was on (the whoosh is Client/CarSounds). Listens to the same score message as the
-- NEAR MISS text, so it only shows on a real one. One emitter, moved to your car.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage:WaitForChild("Shared").Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared:WaitForChild("Names"))
local Quality = require(AbdurShared:WaitForChild("Quality"))

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local REACH = 60 -- studs: how far back the other car can be when the message arrives
local REST = 0.25

local NearMissFX = {}

local at: Attachment? = nil
local wisps: ParticleEmitter? = nil
local last = 0

local function build(): (Attachment, ParticleEmitter)
	local holder = Instance.new("Attachment")
	holder.Name = "NearMissAir"
	local e = Instance.new("ParticleEmitter")
	e.Name = "Wisps"
	e.Texture = SMOKE
	e.Color = ColorSequence.new(Color3.fromRGB(206, 226, 250))
	e.LightInfluence = 0.15
	e.LightEmission = 0.7
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Squash = NumberSequence.new(-2.4) -- long the way it flies
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(0.4, 1.3),
		NumberSequenceKeypoint.new(1, 2),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.25),
		NumberSequenceKeypoint.new(0.6, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.22, 0.42)
	e.Speed = NumberRange.new(55, 95)
	e.SpreadAngle = Vector2.new(5, 9)
	e.Rate = 0
	e.LockedToPart = true -- it rushes past the car, whatever speed the car does
	e.EmissionDirection = Enum.NormalId.Back
	e.Parent = holder
	return holder, e
end

local function ownCar(): Model?
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if car:IsA("Model") and car:GetAttribute(Contract.Attributes.OwnerUserId) == Players.LocalPlayer.UserId then
			return car
		end
	end
	return nil
end

-- -1 left, 1 right: the side of the nearest traffic beside or behind the car.
local function sideOf(body: BasePart): number
	local best, side = REACH, 1
	for _, other in CollectionService:GetTagged("TrafficCar") do
		local part = other:IsA("Model") and other.PrimaryPart
		if part then
			local spot = body.CFrame:PointToObjectSpace(part.Position)
			if spot.Magnitude < best then
				best, side = spot.Magnitude, if spot.X < 0 then -1 else 1
			end
		end
	end
	return side
end

function NearMissFX.Show(car: Model, side: number)
	local body = car.PrimaryPart
	if not body then
		return
	end
	local holder, e = at, wisps
	if not holder or not e or not holder.Parent then
		if holder then
			holder:Destroy() -- (went with the last car)
		end
		holder, e = build()
		at, wisps = holder, e
	end
	local half = body.Size / 2
	holder.Position = Vector3.new(side * (half.X + 1), 0.3, -half.Z * 0.55)
	holder.Parent = body
	e:Emit(if Quality.Get().low then 10 else 22)
end

function NearMissFX.Start()
	local remotes = AbdurShared:WaitForChild("Remotes", 30)
	local popup = remotes and remotes:WaitForChild(Names.Remotes.ScorePopup, 30)
	if not popup or not popup:IsA("RemoteEvent") then
		return
	end
	popup.OnClientEvent:Connect(function(message)
		if typeof(message) ~= "table" or message.kind ~= "NearMiss" or os.clock() - last < REST then
			return
		end
		local car = ownCar()
		local body = car and car.PrimaryPart
		if car and body then
			last = os.clock()
			NearMissFX.Show(car, sideOf(body))
		end
	end)
end

return NearMissFX
