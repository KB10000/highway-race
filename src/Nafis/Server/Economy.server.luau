--!strict
-- Implements Contract.AwardCash on top of saved PlayerData, and mirrors Cash
-- into leaderstats. Cash awarded before a player's save has loaded is held and
-- added once it loads, so nothing is lost on a slow DataStore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local PlayerData = require(script.Parent.PlayerData)

local pendingCash: { [Player]: number } = {}

local function getCashValue(player: Player): IntValue
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end
	local cash = leaderstats:FindFirstChild("Cash")
	if not cash or not cash:IsA("IntValue") then
		cash = Instance.new("IntValue")
		cash.Name = "Cash"
		cash.Parent = leaderstats
	end
	return cash :: IntValue
end

local function addCash(player: Player, amount: number)
	PlayerData.Update(player, function(data)
		data.Cash += amount
		data.TotalEarned += amount
	end)
end

Contract.Implement("AwardCash", function(player: Player, amount: number)
	if PlayerData.Get(player) then
		addCash(player, amount)
	else
		pendingCash[player] = (pendingCash[player] or 0) + amount
	end
end)

PlayerData.Loaded:Connect(function(player, data)
	getCashValue(player).Value = data.Cash
	local pending = pendingCash[player]
	if pending then
		pendingCash[player] = nil
		addCash(player, pending)
	end
end)

PlayerData.Changed:Connect(function(player, data)
	getCashValue(player).Value = data.Cash
end)

Players.PlayerAdded:Connect(getCashValue)
for _, player in Players:GetPlayers() do
	getCashValue(player)
end

Players.PlayerRemoving:Connect(function(player)
	pendingCash[player] = nil
end)
