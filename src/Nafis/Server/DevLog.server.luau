-- Studio-only: prints contract events to the Output window so both AIs can
-- check car/traffic behaviour in a playtest. Does nothing in live servers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local Contract = require(ReplicatedStorage.Shared.Contract)

Contract.NearMiss:Connect(function(player, trafficCar, distance)
	print(`[Contract] NearMiss {player.Name} {trafficCar.Name} gap={string.format("%.1f", distance)}`)
end)

Contract.Crash:Connect(function(player, hitPart)
	print(`[Contract] Crash {player.Name} hit {hitPart:GetFullName()}`)
end)

Contract.CarTeleported:Connect(function(player, offset)
	print(`[Contract] CarTeleported {player.Name} offset={offset}`)
end)
