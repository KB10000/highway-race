--!strict
-- Blown tyres (spike strips) are repaired for cash. Client/TyreRepair shows the prompt while
-- your car has TyresBlown and is nearly stopped; this checks the car, takes
-- Config.Police.TyreRepairCost through Contract.SpendCash and clears the attribute, which
-- Nafis's CarController reads to bring the car back to normal handling.
--
-- Rules: own car, tyres actually blown, not wrecked, under TyreRepairMaxMph, enough cash.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)

local TyreRepair = {}

local function repair(player: Player): (boolean, string)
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

function TyreRepair.Start()
	local remote = Instance.new("RemoteFunction")
	remote.Name = Names.Remotes.TyreRepair
	remote.OnServerInvoke = function(player: Player)
		return repair(player)
	end
	remote.Parent = AbdurShared:WaitForChild("Remotes")
end

return TyreRepair
