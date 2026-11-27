--!strict
-- Blown tyres (spike strips) are repaired for cash. Client/TyreRepair shows the prompt while
-- your car has TyresBlown and is nearly stopped; this checks the car, takes
-- Config.Police.TyreRepairCost through Contract.SpendCash and clears the attribute, which
-- Nafis's CarController reads to bring the car back to normal handling.
--
-- Rules: own car, tyres actually blown, not wrecked, under TyreRepairMaxMph, enough cash.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)

local TyreRepair = {}

-- One repair at a time per player: a double press must not charge twice (the spend can yield).
local busy: { [Player]: boolean } = {}

local function repairOnce(player: Player): (boolean, string)
	local car = Contract.GetPlayerCar(player)
	if not car or not car:GetAttribute(Contract.Attributes.TyresBlown) then
		return false, "Your tyres are fine"
	end
	if car:GetAttribute(Contract.Attributes.Wrecked) then
		return false, "The car is wrecked"
	end
	local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
	if Contract.Units.StudsPerSecondToMph(math.abs(speed)) > Config.Police.TyreRepairMaxMph then
		return false, "Slow down to repair"
	end
	local cost = Config.Police.TyreRepairCost
	local called, spent = pcall(Contract.SpendCash, player, cost)
	if not called or spent ~= true then
		return false, `Repairs cost ${cost}`
	end
	car:SetAttribute(Contract.Attributes.TyresBlown, nil)
	return true, `Tyres repaired  -${cost}`
end

local function repair(player: Player): (boolean, string)
	if busy[player] then
		return false, "Already repairing"
	end
	busy[player] = true
	local ok, result, message = pcall(repairOnce, player)
	busy[player] = nil
	if not ok then
		warn(`[TyreRepair] repair failed for {player.Name}: {result}`)
		return false, "Something went wrong"
	end
	return result, message
end

function TyreRepair.Start()
	local remote = Instance.new("RemoteFunction")
	remote.Name = Names.Remotes.TyreRepair
	remote.OnServerInvoke = function(player: Player)
		return repair(player)
	end
	remote.Parent = AbdurShared:WaitForChild("Remotes")
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return TyreRepair
