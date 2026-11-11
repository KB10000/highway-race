--!strict
-- Contract v5: Abdur's free-form progression save (XP, missions, achievements...),
-- stored in PlayerData.Abdur and saved with everything else.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local PlayerData = require(script.Parent.PlayerData)

local MAX_BYTES = 4096

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

Contract.Implement("GetAbdurData", function(player: Player)
	local data = PlayerData.Get(player)
	return data and deepCopy(data.Abdur or {})
end)

Contract.Implement("SaveAbdurData", function(player: Player, incoming: { [string]: any })
	-- JSON round trip: rejects things a DataStore can't hold (Instances, functions,
	-- mixed tables) and measures the size.
	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, incoming)
	if not ok then
		warn(`[AbdurSave] can't save data for {player.Name}: {encoded}`)
		return false
	end
	if #encoded > MAX_BYTES then
		warn(`[AbdurSave] data for {player.Name} is {#encoded} bytes (max {MAX_BYTES})`)
		return false
	end
	local clean = HttpService:JSONDecode(encoded)
	return PlayerData.Update(player, function(data)
		data.Abdur = clean
	end)
end)
