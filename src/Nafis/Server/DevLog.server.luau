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

-- Test hook: Studio's command bar / MCP runs in a separate context and gets its
-- own copy of Contract, so it can't call the game's functions directly. This
-- BindableFunction lets a test call them: Invoke("AwardCash", player, 100),
-- Invoke("ResetCar", player).
local devHook = Instance.new("BindableFunction")
devHook.Name = "NafisDevHook"
devHook.OnInvoke = function(action: string, player: Player, ...: any)
	if action == "AwardCash" then
		Contract.AwardCash(player, ...)
	elseif action == "ResetCar" then
		Contract.ResetCar(player)
	elseif action == "SlowCar" then
		Contract.SlowCar(player, ...)
	else
		error(`unknown action {action}`)
	end
	return true
end
devHook.Parent = game:GetService("ServerStorage")
