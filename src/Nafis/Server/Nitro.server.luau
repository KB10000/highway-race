--!strict
-- Nitro tank (server-owned). Each PlayerCar carries a 'Nitro' attribute (0..1). The
-- driver holds N / the NITRO button (Client/CarController asks through Nafis_Nitro);
-- while it burns the tank drains and the client boosts. It refills slowly on its own,
-- and Abdur's scoring tops it up with Contract.AddNitro (near misses, drifts).
-- The Nitro upgrade (UpgNitro) makes refills bigger.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)

local DRAIN = 0.22 -- tank per second while burning (~4.5 s from full)
local REFILL = 0.015 -- tank per second on its own (~65 s from empty)
local START = 0.5 -- a fresh car starts half full
local TICK = 0.1

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local nitroRemote = Instance.new("RemoteEvent")
nitroRemote.Name = "Nafis_Nitro" -- client -> server: (burning: boolean)
nitroRemote.Parent = remotes

local burning: { [Player]: boolean } = {}

local function upgradeBonus(car: Model): number
	-- Garage Nitro upgrade + tuning shop Nitrous stage (TuneNitrous), each +12% per level.
	local nitrous = tonumber(car:GetAttribute("TuneNitrous")) or 0
	return 1 + (CarConfig.ReadUpgrades(car).Nitro + nitrous) * CarConfig.Upgrades.NitroPerLevel
end

local function setNitro(car: Model, value: number)
	local rounded = math.floor(math.clamp(value, 0, 1) * 1000 + 0.5) / 1000
	if car:GetAttribute("Nitro") ~= rounded then
		car:SetAttribute("Nitro", rounded)
	end
end

CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(function(car)
	if car:IsA("Model") and car:GetAttribute("Nitro") == nil then
		setNitro(car, START)
	end
end)

nitroRemote.OnServerEvent:Connect(function(player: Player, on: any)
	burning[player] = on == true
end)

Contract.Implement("AddNitro", function(player: Player, amount: number)
	local car = Contract.GetPlayerCar(player)
	if car then
		setNitro(car, (tonumber(car:GetAttribute("Nitro")) or 0) + amount * upgradeBonus(car))
	end
end)

-- The normal demolition system sweeps ahead above 55 mph. Cover close
-- contact while accelerating out of a jam, using its existing wreck handler.
local Units=Contract.Units
local lowSpeedLimit=Units.MphToStudsPerSecond(55)
local demolish:any=nil
task.defer(function()
 local folder=game.ServerScriptService:FindFirstChild("Abdur")
 local module=folder and folder:FindFirstChild("NitroDemolition")
 if module and module:IsA("ModuleScript") then
  demolish=(require(module)::any).Demolish
 end
end)
local function lowSpeedBlast(player:Player,car:Model)
 local body=car.PrimaryPart
 local seat=car:FindFirstChildOfClass("VehicleSeat")
 if not demolish or not body or not seat or not seat.Occupant or seat.Occupant.Parent~=player.Character then return end
 local speed=body.AssemblyLinearVelocity:Dot(body.CFrame.LookVector)
 if speed>=lowSpeedLimit or speed< -1 then return end
 local overlap=OverlapParams.new()
 overlap.FilterType=Enum.RaycastFilterType.Exclude
 overlap.FilterDescendantsInstances={car}
 local look=math.clamp(speed*.12,0,11)
 local area=body.Size+Vector3.new(.2,1.8,look+.6)
 local checked:{[Model]:boolean}={}
 for _,part in workspace:GetPartBoundsInBox(body.CFrame*CFrame.new(0,0,-look/2),area,overlap) do
  local object:Instance?=part.Parent
  while object and object~=workspace do
   if object:IsA("Model") then
    if checked[object] or object:HasTag(Contract.Tags.PlayerCar) or object:HasTag("LoanerCar") then break end
    if object:HasTag(Contract.Tags.TrafficCar) or object:HasTag("PoliceCar") then
     checked[object]=true
     if not object:GetAttribute("Demolished") and not object:GetAttribute(Contract.Attributes.Wrecked) then
      demolish(player,body,object)
     end
     break
    end
   end
   object=object.Parent
  end
 end
end

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < TICK then
		return
	end
	local step = elapsed
	elapsed = 0
	for _, car in CollectionService:GetTagged("LoanerCar") do
		setNitro(car, 1) -- the prologue's tank runs on its player's own client (Client/Prologue)
	end
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		local player = car:IsA("Model") and Contract.GetCarOwner(car)
		if not player then
			continue
		end
		local tank = tonumber(car:GetAttribute("Nitro")) or 0
		local wrecked = car:GetAttribute(Contract.Attributes.Wrecked)
		if burning[player] and tank > 0 and not wrecked then
			setNitro(car, tank - DRAIN * step)
 if tank>.01 then lowSpeedBlast(player,car) end
		else
			setNitro(car, tank + REFILL * upgradeBonus(car) * step)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	burning[player] = nil
end)
