--!strict
-- What a driver switches on in a detailed car (Client/CarRig) and other players should see:
-- indicators and the hatch. Client -> server only asks; the server checks it is the driver's own
-- car, that they are in its driver's seat and that the value is one of the allowed ones, then sets
-- the attribute, which replicates to everyone.
--   Nafis_CarRig ("Signal", -1 left | 0 off | 1 right | 2 hazards)   ("Hatch", open: boolean)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Rigs = require(ReplicatedStorage.Nafis.Rigs)

local COOLDOWN = 0.15
local HATCH_MAX_MPH = 5

local remote = Instance.new("RemoteEvent")
remote.Name = "Nafis_CarRig"
remote.Parent = ReplicatedStorage.Nafis:WaitForChild("Remotes")

local last: { [Player]: number } = {}

-- In the driver's seat of this very car, alive.
local function driving(player: Player, car: Model): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return humanoid ~= nil and humanoid.Health > 0 and seat ~= nil and seat:IsA("VehicleSeat") and seat:IsDescendantOf(car)
end

remote.OnServerEvent:Connect(function(player: Player, what: any, value: any)
	local now = os.clock()
	if now - (last[player] or 0) < COOLDOWN then
		return
	end
	last[player] = now
	local car = Contract.GetPlayerCar(player)
	if not car or not Rigs.Get(car) or not driving(player, car) then
		return
	end
	if what == "Signal" and (value == -1 or value == 0 or value == 1 or value == 2) then
		car:SetAttribute("RigSignal", value)
	elseif what == "Hatch" and typeof(value) == "boolean" then
		local mph = Contract.Units.StudsPerSecondToMph(tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0)
		car:SetAttribute("RigHatch", value and mph <= HATCH_MAX_MPH)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	last[player] = nil
end)
