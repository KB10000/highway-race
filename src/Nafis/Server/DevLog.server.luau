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
	elseif action == "GetData" then
		-- Snapshot of the player's save, so a test can put it back afterwards.
		local PlayerData = require(script.Parent.PlayerData) :: any
		local data = PlayerData.Get(player)
		return data
			and table.clone(data)
			and {
				Cash = data.Cash,
				OwnedCars = table.clone(data.OwnedCars),
				SelectedCar = data.SelectedCar,
			}
	elseif action == "SetData" then
		local PlayerData = require(script.Parent.PlayerData) :: any
		local snapshot = ...
		PlayerData.Update(player, function(data)
			data.Cash = snapshot.Cash
			data.OwnedCars = table.clone(snapshot.OwnedCars)
			data.SelectedCar = snapshot.SelectedCar
		end)
	else
		error(`unknown action {action}`)
	end
	return true
end
devHook.Parent = game:GetService("ServerStorage")
