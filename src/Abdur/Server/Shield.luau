--!strict
-- SHIELD button while driving (Client/ShieldButton): pays ShieldMath.Price from the player's cash
-- and puts a new shield on the car. What a shield does to a hit: Shared/ShieldMath, asked by
-- Nafis's Server/CarDamage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local ShieldMath = require(AbdurShared:WaitForChild("ShieldMath"))

local Shield = {}
local busy: { [Player]: boolean } = {}

local function buy(player: Player): (boolean, string)
	local car = Contract.GetPlayerCar(player)
	if not car or player:GetAttribute("InMenu") or car:GetAttribute(Contract.Attributes.Wrecked) then
		return false, "NO CAR"
	end
	if (tonumber(car:GetAttribute("ShieldHits")) or 0) > 0 then
		return false, "SHIELD IS ON"
	end
	local called, spent = pcall(Contract.SpendCash, player, ShieldMath.Price)
	if not called or spent ~= true then
		return false, "NOT ENOUGH CASH"
	end
	ShieldMath.Fit(car)
	return true, "SHIELD ON"
end

function Shield.Start()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Abdur_Shield"
	remote.OnServerInvoke = function(player: Player)
		if busy[player] then
			return false, "WAIT"
		end
		busy[player] = true
		local ok, done, message = pcall(buy, player)
		task.delay(0.5, function()
			busy[player] = nil
		end)
		if not ok then
			warn(`[Shield] {player.Name}: {done}`)
			return false, "TRY AGAIN"
		end
		return done, message
	end
	remote.Parent = AbdurShared:WaitForChild("Remotes")
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return Shield
