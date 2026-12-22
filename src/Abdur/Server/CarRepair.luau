--!strict
-- Crash damage is repaired at a tune shop (Abdur 2026-12-22: "either you need to die with the car
-- to have it reset the looks or go to a mechanic / tune shop to get it repaired"). Client/CarRepair
-- shows REPAIR CAR while your damaged car is in a shop; this checks the car and the place, takes
-- CarConfig.RecallCost (the old call-back repair prices, by tier and damage) and has Nafis's
-- CarDamage put the car right.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))
local TuneGarages = require(script.Parent.TuneGarages)

local CarRepair = {}

local MAX_MPH = 5
local busy: { [Player]: boolean } = {}

local function repairOnce(player: Player): (boolean, string)
	local car = Contract.GetPlayerCar(player)
	local fix = ServerStorage:FindFirstChild("NafisRepairCar")
	if not car or not fix or not fix:IsA("BindableFunction") then
		return false, "No car to repair"
	end
	if not TuneGarages.AtShop(player) then
		return false, "Drive into a tune shop"
	end
	if Contract.IsWanted(player) then
		return false, "Lose the cops first"
	end
	if car:GetAttribute(Contract.Attributes.Wrecked) then
		return false, "Wait for it to stop"
	end
	local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
	if Contract.Units.StudsPerSecondToMph(math.abs(speed)) > MAX_MPH then
		return false, "Stop the car first"
	end
	local damage = tonumber(car:GetAttribute("Damage")) or 0
	if damage < 0.005 and not car:GetAttribute("Dents") then
		return false, "Nothing to repair"
	end
	local cost = CarConfig.RecallCost(car:GetAttribute("VehicleId"), math.max(damage, 0.02))
	local called, spent = pcall(Contract.SpendCash, player, cost)
	if not called or spent ~= true then
		return false, `Need ${cost}`
	end
	local ok, fixed = pcall(fix.Invoke, fix, car)
	if not ok or fixed ~= true then
		warn(`[CarRepair] repair failed for {player.Name}: {fixed}`)
		pcall(Contract.AwardCash, player, cost, "Repair refund")
		return false, "Repair failed, money back"
	end
	return true, `Repaired  -${cost}`
end

function CarRepair.Start()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Abdur_CarRepair"
	remote.OnServerInvoke = function(player: Player)
		if busy[player] then
			return false, "Already repairing"
		end
		busy[player] = true
		local ok, done, message = pcall(repairOnce, player)
		busy[player] = nil
		if not ok then
			warn(`[CarRepair] {player.Name}: {done}`)
			return false, "Something went wrong"
		end
		return done, message
	end
	remote.Parent = ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Remotes")
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return CarRepair
