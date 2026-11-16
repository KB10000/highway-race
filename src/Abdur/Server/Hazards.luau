--!strict
-- Dangerous traffic (play-test 2026-11-16: "oil truck: if you go through it, it explodes
-- along with you in it"). When a player's car crashes into a traffic vehicle marked
-- explosive (attribute Hazard = "Explosive", or its Skin is one of EXPLOSIVE_SKINS), the
-- tanker goes up in a huge fireball that wrecks the player's car too (and anything else
-- close), and the player gets a KABOOM popup (heat-boosted points, like a takedown).
-- Nitro demolition and the Terrorizer don't trigger it: they blast through first.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Scoring = require(script.Parent.Scoring)

local EXPLOSIVE_SKINS = { OilTanker = true, FuelTanker = true, Tanker = true }
local BLAST_RADIUS = 46
local BLAST_POWER = 140000
local COOLDOWN = 1.5

local Hazards = {}

local lastBlast: { [Player]: number } = {}

local function trafficModel(part: Instance): Model?
	local node: Instance? = part
	while node and node ~= workspace do
		if node:IsA("Model") and node:HasTag(Contract.Tags.TrafficCar) then
			return node
		end
		node = node.Parent
	end
	return nil
end

local function isExplosive(model: Model): boolean
	if model:GetAttribute("Hazard") == "Explosive" then
		return true
	end
	local skin = model:GetAttribute("Skin")
	return typeof(skin) == "string" and EXPLOSIVE_SKINS[skin] == true
end

function Hazards.Start()
	Contract.Crash:Connect(function(player: Player, hit: BasePart)
		local model = trafficModel(hit)
		if not model or not isExplosive(model) or model:GetAttribute("Demolished") then
			return
		end
		local now = os.clock()
		if now - (lastBlast[player] or -math.huge) < COOLDOWN then
			return
		end
		lastBlast[player] = now
		model:SetAttribute("Hazard", "Spent")
		local position = model:GetPivot().Position
		pcall(Contract.WreckCar, model, Vector3.new(0, 120, 0))
		Contract.Explode(position, BLAST_RADIUS, BLAST_POWER, player)
		-- You were in it: your car is wrecked too.
		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		if car and body then
			local away = (body.Position - position) * Vector3.new(1, 0, 1)
			local push = if away.Magnitude > 0.1 then away.Unit * 90 else Vector3.zero
			pcall(Contract.WreckCar, car, push + Vector3.new(0, 110, 0))
		end
		Scoring.ShowPopup(player, "Boom", 0, { "KABOOM", "OIL TANKER" })
	end)
end

return Hazards
