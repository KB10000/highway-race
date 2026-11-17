--!strict
-- Weapon hits on a player's car (officers' guns, tank shells, UFO lasers). Each hit adds
-- car Damage through Nafis's CarDamage (Fire on ServerStorage.NafisAddDamage, so his armour
-- and damage visuals apply). A weapon hit that takes the car to full damage destroys it:
-- the car blows up and the driver dies. Never inside a safe zone (spawn lobbies, garages).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local SafeZones = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("SafeZones"))

local Lethal = {}

local dying: { [Player]: boolean } = {}

local function damageOf(car: Model): number
	return tonumber(car:GetAttribute("Damage")) or 0
end

local function destroy(player: Player, car: Model, body: BasePart)
	if dying[player] then
		return
	end
	dying[player] = true
	Contract.Explode(body.Position, 22, 60000, nil)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0 -- PlayerCars removes the car when the driver dies
	elseif car.Parent then
		car:Destroy()
	end
	task.delay(3, function()
		dying[player] = nil
	end)
end

-- `amount` = car damage (0..1 is a fresh car to totalled; armour reduces it).
function Lethal.Hurt(player: Player, amount: number)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body or dying[player] or SafeZones.IsSafe(body.Position) then
		return
	end
	local event = ServerStorage:FindFirstChild("NafisAddDamage")
	if event and event:IsA("BindableEvent") then
		event:Fire(player, amount)
	else
		car:SetAttribute("Damage", math.clamp(damageOf(car) + amount, 0, 1))
	end
	-- Bindable handlers may run deferred: check once they have.
	task.delay(0.1, function()
		if car.Parent and body.Parent and damageOf(car) >= 0.999 then
			destroy(player, car, body)
		end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	dying[player] = nil
end)

return Lethal
