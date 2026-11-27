--!strict
-- Explored spawn points (Abdur 2026-11-27: "allow players to spawn anywhere the game has spawn
-- points at once they have explored that area"). Once a second, every player out driving who
-- comes within SpawnPoints.UnlockRadius of a spawn point they haven't found yet unlocks it:
-- saved in PlayerData.Explored, published as the player attribute "SpawnsUnlocked" (comma-
-- separated ids, read by Client/MapGui's spawn picker), and announced with
-- "SpawnUnlockedNow" (the point's name; Client/MapGui shows a toast).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local SpawnPoints = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("SpawnPoints"))
local PlayerData = require(script.Parent.PlayerData)

local function publish(player: Player, data: PlayerData.Data)
	local ids = {}
	for id, on in data.Explored or {} do
		if on == true then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	player:SetAttribute(SpawnPoints.Attribute, table.concat(ids, ","))
end

PlayerData.Loaded:Connect(publish)
for _, player in Players:GetPlayers() do
	local data = PlayerData.Get(player)
	if data then
		publish(player, data)
	end
end

local function positionOf(player: Player): Vector3?
	local car = Contract.GetPlayerCar(player)
	if car and car.PrimaryPart then
		return car.PrimaryPart.Position
	end
	return nil -- only driving counts (the menu avatar stands far off in the showroom)
end

task.spawn(function()
	while true do
		task.wait(1)
		local points = SpawnPoints.List()
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("InMenu") then
				continue
			end
			local data = PlayerData.Get(player)
			local at = data and positionOf(player)
			if not data or not at then
				continue
			end
			local explored = data.Explored or {}
			for _, p in points do
				if p.default or explored[p.id] then
					continue
				end
				local d = Vector3.new(at.X - p.at.X, 0, at.Z - p.at.Z).Magnitude
				if d < SpawnPoints.UnlockRadius then
					PlayerData.Update(player, function(saved)
						saved.Explored = saved.Explored or {}
						saved.Explored[p.id] = true
					end)
					publish(player, data)
					player:SetAttribute("SpawnUnlockedNow", p.name)
				end
			end
		end
	end
end)
