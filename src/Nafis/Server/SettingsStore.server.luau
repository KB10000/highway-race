--!strict
-- Saves each player's settings (volumes, default camera view, default gearbox,
-- keybinds) in PlayerData.Settings. Abdur's settings menu talks to it through
-- Shared/PlayerSettings (RemoteFunction Nafis_Settings). Everything sent by the
-- client is validated; unknown keys and bad values are ignored.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent.PlayerData)
local Keybinds = require(ReplicatedStorage.Shared.Keybinds)

local MIN_INTERVAL = 0.5 -- seconds between saves per player
local VOLUME_KEYS = { "Master", "Engine", "Siren", "Effects", "Environment", "Menus" }
local CAMERA_MODES = { "Chase", "Outside", "Dashboard", "FirstPerson" }
local DRIVER_VOICES = { "Male", "Female", "Other" } -- the opening's driver (Client/Cinema/Voice)
local TRANSMISSIONS = { "Auto", "Manual" }

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local settingsRemote = Instance.new("RemoteFunction")
settingsRemote.Name = "Nafis_Settings"
settingsRemote.Parent = remotes

local lastSet: { [Player]: number } = {}

local function current(player: Player)
	local data = PlayerData.Get(player)
	return data and table.clone(data.Settings)
end

local function apply(player: Player, incoming: any)
	if typeof(incoming) ~= "table" then
		return
	end
	PlayerData.Update(player, function(data)
		local settings = data.Settings
		for _, key in VOLUME_KEYS do
			local value = incoming[key]
			if typeof(value) == "number" and value == value then
				settings[key] = math.clamp(math.floor(value * 100 + 0.5) / 100, 0, 1)
			end
		end
		if table.find(CAMERA_MODES, incoming.CameraMode) then
			settings.CameraMode = incoming.CameraMode
		end
		if table.find(TRANSMISSIONS, incoming.Transmission) then
			settings.Transmission = incoming.Transmission
		end
		if table.find(DRIVER_VOICES, incoming.DriverVoice) then
			settings.DriverVoice = incoming.DriverVoice
			player:SetAttribute("DriverVoice", incoming.DriverVoice)
			player:SetAttribute("AskDriver", false)
		end
		if typeof(incoming.SeenTutorial) == "boolean" then
			settings.SeenTutorial = incoming.SeenTutorial
		end
		if typeof(incoming.ScreenLights) == "boolean" then
			settings.ScreenLights = incoming.ScreenLights
		end
		if typeof(incoming.Keybinds) == "table" then
			local keybinds = settings.Keybinds or {}
			for _, action in Keybinds.Actions do
				local value = incoming.Keybinds[action]
				if Keybinds.IsValidKeyName(value) then
					keybinds[action] = value
				end
			end
			settings.Keybinds = keybinds
		end
	end)
end

settingsRemote.OnServerInvoke = function(player: Player, action: any, incoming: any)
	if action == "Get" then
		return current(player)
	elseif action == "Set" then
		local now = os.clock()
		if not (lastSet[player] and now - lastSet[player] < MIN_INTERVAL) then
			lastSet[player] = now
			apply(player, incoming)
		end
		return current(player)
	end
	return nil
end

-- Everyone starts every session in the automatic gearbox (Nafis 2026-12-13), whatever was
-- saved last time. Players can still switch to Manual in Settings or with the toggle key;
-- the next session (and every car spawn, Client/CarController) starts in Auto again.
local function startInAuto(player: Player)
	PlayerData.Update(player, function(data)
		if data.Settings then
			data.Settings.Transmission = "Auto"
		end
	end)
end
PlayerData.Loaded:Connect(startInAuto)

-- Who is behind the wheel in the opening: a new player is asked before anything else
-- (ReplicatedFirst/DriverChoice), once; everybody else if they ever watch it again.
local function driver(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local kind = (data.Settings :: any).DriverVoice
	if table.find(DRIVER_VOICES, kind) then
		player:SetAttribute("DriverVoice", kind)
		player:SetAttribute("AskDriver", false)
	else
		player:SetAttribute("AskDriver", #data.OwnedCars == 0 and not data.Settings.SeenTutorial)
	end
end
PlayerData.Loaded:Connect(driver)
for _, player in Players:GetPlayers() do
	if PlayerData.Get(player) then
		startInAuto(player)
		driver(player)
	end
end

Players.PlayerRemoving:Connect(function(player)
	lastSet[player] = nil
end)
