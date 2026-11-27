--!strict
-- Main menu gate. Every player joins with the attribute "InMenu" = true: Client/MainMenu
-- shows the loading screen and the 3D menu, and Server/PlayerCars holds the car spawn
-- until the player presses PLAY (Nafis_Menu "Play"). The player can come back with
-- "Menu" (the car is removed and the menu shows again).
-- "Focus" (Client/MenuBackdrop) moves the player's ReplicationFocus to the menu shot.
-- Studio tests: ServerStorage.NafisDevHook:Invoke("SkipMenu", player).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local SpawnPoints = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("SpawnPoints"))
local PlayerData = require(script.Parent.PlayerData)

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local menuRemote = Instance.new("RemoteEvent")
menuRemote.Name = "Nafis_Menu" -- client -> server: "Play" (, spawn point id) | "Menu"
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

-- Menu backdrop streaming (Client/MenuBackdrop): while a player is in the menu their camera
-- tours spots far from their character, so their ReplicationFocus follows the current shot
-- ("Focus", position). Cleared on Play.
local MAX_COORD = 100000
local focusParts: { [Player]: BasePart } = {}
local lastFocus: { [Player]: number } = {}
local focusFolder = Instance.new("Folder")
focusFolder.Name = "MenuFocus"
focusFolder.Parent = workspace

local function clearFocus(player: Player)
	local part = focusParts[player]
	if part then
		part:Destroy()
		focusParts[player] = nil
	end
	if player.Parent then
		player.ReplicationFocus = nil
	end
end

local function setFocus(player: Player, position: any)
	if typeof(position) ~= "Vector3" or not player:GetAttribute("InMenu") then
		return
	end
	if position ~= position or position.Magnitude > MAX_COORD then
		return -- NaN or off the map
	end
	local now = os.clock()
	if lastFocus[player] and now - lastFocus[player] < 0.25 then
		return
	end
	lastFocus[player] = now
	local part = focusParts[player]
	if not part then
		local new = Instance.new("Part")
		new.Name = `Focus_{player.UserId}`
		new.Anchored = true
		new.CanCollide = false
		new.CanQuery = false
		new.CanTouch = false
		new.Transparency = 1
		new.Size = Vector3.one
		new.Parent = focusFolder
		focusParts[player] = new
		part = new
	end
	(part :: BasePart).Position = position
	player.ReplicationFocus = part
end

menuRemote.OnServerEvent:Connect(function(player: Player, action: any, position: any)
	if typeof(action) ~= "string" then
		return
	end
	if action == "Focus" then
		setFocus(player, position)
		return
	end
	local now = os.clock()
	if lastChange[player] and now - lastChange[player] < 1 then
		return
	end
	lastChange[player] = now
	if action == "Play" and player:GetAttribute("InMenu") then
		-- Spawn picker (Client/MapGui): the chosen spawn point, if the player has unlocked it
		-- (Abdur's Shared/SpawnPoints, Server/SpawnExplore). Anything else: the default lobby.
		local choice: string? = nil
		if type(position) == "string" and #position <= 40 then
			local data = PlayerData.Get(player)
			if SpawnPoints.IsUnlocked(data and data.Explored, position) then
				choice = position
			end
		end
		player:SetAttribute("SpawnChoice", choice) -- read by Server/PlayerCars before InMenu clears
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
	lastFocus[player] = nil
	clearFocus(player)
end)

-- However the menu ends (PLAY, a dev skip), streaming goes back to the character.
local function watchMenu(player: Player)
	player:GetAttributeChangedSignal("InMenu"):Connect(function()
		if not player:GetAttribute("InMenu") then
			clearFocus(player)
		end
	end)
end
Players.PlayerAdded:Connect(watchMenu)
for _, player in Players:GetPlayers() do
	watchMenu(player)
end
