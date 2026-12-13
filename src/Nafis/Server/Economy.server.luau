--!strict
-- Implements Contract.AwardCash on top of saved PlayerData, and mirrors Cash
-- into leaderstats. Cash awarded before a player's save has loaded is held and
-- added once it loads, so nothing is lost on a slow DataStore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Contract = require(ReplicatedStorage.Shared.Contract)
local PlayerData = require(script.Parent.PlayerData)
local Store = require(ReplicatedStorage.Nafis.Store)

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

-- Earned-cash multiplier from the VIP / 2x Cash passes (attributes set by Server/Purchases).
local function earnedMultiplier(player: Player): number
	local m = 1
	if player:GetAttribute("PassDoubleCash") == true then
		m += Store.DoubleCashBonus
	end
	if player:GetAttribute("PassVIP") == true then
		m += Store.VipCashBonus
	end
	return m
end

Contract.Implement("AwardCash", function(player: Player, amount: number, kind: string?)
	if kind == "earned" then
		amount = math.floor(amount * earnedMultiplier(player))
	end
	if PlayerData.Get(player) then
		addCash(player, amount)
	else
		pendingCash[player] = (pendingCash[player] or 0) + amount
	end
end)

-- v6: cash and cars for Abdur's crates / mystery boxes.
Contract.Implement("GetCash", function(player: Player): number
	local data = PlayerData.Get(player)
	return if data then data.Cash else 0
end)

Contract.Implement("SpendCash", function(player: Player, amount: number): boolean
	local data = PlayerData.Get(player)
	if not data or data.Cash < amount then
		return false
	end
	return PlayerData.Update(player, function(d)
		d.Cash -= amount
	end)
end)

Contract.Implement("OwnsCar", function(player: Player, vehicleId: string): boolean
	local data = PlayerData.Get(player)
	return data ~= nil and table.find(data.OwnedCars, vehicleId) ~= nil
end)

Contract.Implement("GrantCar", function(player: Player, vehicleId: string, _source: string): boolean
	local data = PlayerData.Get(player)
	if not data or not CarConfig.Vehicles[vehicleId] or table.find(data.OwnedCars, vehicleId) then
		return false
	end
	return PlayerData.Update(player, function(d)
		table.insert(d.OwnedCars, vehicleId)
	end)
end)

-- v7: mystery box keys bought with Robux.
Contract.Implement("GetBoxKeys", function(player: Player, boxId: string): number
	local data = PlayerData.Get(player)
	return if data then data.BoxKeys[boxId] or 0 else 0
end)

Contract.Implement("UseBoxKey", function(player: Player, boxId: string): boolean
	local data = PlayerData.Get(player)
	if not data or (data.BoxKeys[boxId] or 0) < 1 then
		return false
	end
	return PlayerData.Update(player, function(d)
		d.BoxKeys[boxId] -= 1
	end)
end)

Contract.Implement("GrantBoxKeys", function(player: Player, boxId: string, count: number)
	PlayerData.Update(player, function(d)
		d.BoxKeys[boxId] = (d.BoxKeys[boxId] or 0) + count
	end)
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
