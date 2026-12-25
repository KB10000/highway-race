--!strict
-- How many armour plates a car has and how many are left (Client/HitShield, Client/Speedo).
-- One plate = 10% less crash and blast damage: the car's own armour plus the garage upgrades.
-- Plates wear with the car's health and come back when it is repaired. The last one goes with the
-- car, so a running car always has the protection its plates promise. Damage itself is unchanged.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))

local ArmorPlates = {}

function ArmorPlates.Read(car: Instance): (number, number) -- left, total
	local id = car:GetAttribute("VehicleId")
	if id == nil then
		return 0, 0
	end
	local cut = 1 - CarConfig.DamageTaken(id, CarConfig.ReadUpgrades(car).Armor)
	local total = math.floor(cut * 10 + 0.5)
	local damage = math.clamp(tonumber(car:GetAttribute("Damage")) or 0, 0, 1)
	return math.clamp(math.ceil(total * (1 - damage) - 1e-6), 0, total), total
end

return ArmorPlates
