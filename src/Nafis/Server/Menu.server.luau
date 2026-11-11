--!strict
-- Main menu gate. Every player joins with the attribute "InMenu" = true: Client/MainMenu
-- shows the loading screen and the 3D menu, and Server/PlayerCars holds the car spawn
-- until the player presses PLAY (Nafis_Menu "Play"). The player can come back with
-- "Menu" (the car is removed and the menu shows again).
-- Studio tests: ServerStorage.NafisDevHook:Invoke("SkipMenu", player).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local menuRemote = Instance.new("RemoteEvent")
menuRemote.Name = "Nafis_Menu" -- client -> server: "Play" | "Menu"
menuRemote.Parent = remotes

local lastChange: { [Player]: number } = {}

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("InMenu", true)
end)
for _, player in Players:GetPlayers() do
	if player:GetAttribute("InMenu") == nil then
		player:SetAttribute("InMenu", true)
	end
end

menuRemote.OnServerEvent:Connect(function(player: Player, action: any)
	if typeof(action) ~= "string" then
		return
	end
	local now = os.clock()
	if lastChange[player] and now - lastChange[player] < 1 then
		return
	end
	lastChange[player] = now
	if action == "Play" and player:GetAttribute("InMenu") then
		player:SetAttribute("InMenu", nil)
	elseif action == "Menu" and not player:GetAttribute("InMenu") then
		if Contract.IsWanted(player) then
			return -- no hiding in the menu during a chase
		end
		player:SetAttribute("InMenu", true)
		player:LoadCharacter() -- drops the car; the new character waits in the menu
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastChange[player] = nil
end)
