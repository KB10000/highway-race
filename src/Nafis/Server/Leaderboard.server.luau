--!strict
-- Global leaderboard: top players by total cash ever earned (PlayerData.TotalEarned),
-- kept in an OrderedDataStore across all servers. Scores are written every
-- WRITE_INTERVAL seconds (only when they changed) and when a player leaves; the
-- top list is re-read every READ_INTERVAL seconds and served to clients through
-- Nafis_Leaderboard (see Shared/Leaderboard).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent.PlayerData)

local STORE_NAME = "TopEarned_v1"
local TOP_COUNT = 10
local WRITE_INTERVAL = 120
local READ_INTERVAL = 60

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local topRemote = Instance.new("RemoteFunction")
topRemote.Name = "Nafis_Leaderboard"
topRemote.Parent = remotes

local storeOk, store = pcall(function()
	return DataStoreService:GetOrderedDataStore(STORE_NAME)
end)
if not storeOk then
	warn(`[Leaderboard] OrderedDataStore unavailable ({store}); leaderboard disabled this session.`)
	store = nil
end

type Entry = { Rank: number, UserId: number, Name: string, TotalEarned: number }

local top: { Entry } = {}
local written: { [Player]: number } = {}
local names: { [number]: string } = {}

local function nameFor(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		names[userId] = online.Name
		return online.Name
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	names[userId] = if ok and name then name else `Player {userId}`
	return names[userId]
end

local function writeScore(player: Player)
	local data = PlayerData.Get(player)
	if not store or PlayerData.IsTestProfile(player) or not data or data.TotalEarned <= 0 or written[player] == data.TotalEarned then
		return
	end
	local value = math.floor(data.TotalEarned)
	local ok, err = pcall(function()
		store:SetAsync(tostring(player.UserId), value)
	end)
	if ok then
		written[player] = value
	else
		warn(`[Leaderboard] write failed for {player.UserId}: {err}`)
	end
end

local function refreshTop()
	if not store then
		return
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, TOP_COUNT)
	end)
	if not ok then
		warn(`[Leaderboard] read failed: {pages}`)
		return
	end
	local entries = {}
	for rank, item in pages:GetCurrentPage() do
		local userId = tonumber(item.key)
		if userId then
			table.insert(entries, { Rank = rank, UserId = userId, Name = nameFor(userId), TotalEarned = item.value })
		end
	end
	top = entries
end

topRemote.OnServerInvoke = function()
	return top
end

Players.PlayerRemoving:Connect(function(player)
	writeScore(player)
	written[player] = nil
end)

task.spawn(function()
	refreshTop()
	local sinceWrite = 0
	while true do
		task.wait(READ_INTERVAL)
		sinceWrite += READ_INTERVAL
		if sinceWrite >= WRITE_INTERVAL then
			sinceWrite = 0
			for _, player in Players:GetPlayers() do
				task.spawn(writeScore, player)
			end
		end
		refreshTop()
	end
end)
