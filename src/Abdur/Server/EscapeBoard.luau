--!strict
-- Longest-escape leaderboard (play-test 2026-11-16: "leaderboard for most time escaped
-- from police / navy / army"). When a chase ends in an escape, its length in seconds is
-- kept as that player's best in an OrderedDataStore (all servers). The TOP panel asks for
-- the top 10 over Abdur_EscapeBoard (RemoteFunction), cached for a minute.
-- DataStores need a published place (in Studio: API access on); without them the board
-- is just empty.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local Police = require(script.Parent.Police)

local STORE_NAME = "AbdurLongestEscape_v1"
local CACHE_SECONDS = 60
local TOP = 10

local EscapeBoard = {}

local store: OrderedDataStore? = nil
local cache: { at: number, rows: { any } } = { at = -math.huge, rows = {} }
local names: { [number]: string } = {}

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		names[userId] = online.DisplayName
		return online.DisplayName
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	names[userId] = if ok and typeof(name) == "string" then name else "Player"
	return names[userId]
end

local function top(): { any }
	local now = os.clock()
	if now - cache.at < CACHE_SECONDS or not store then
		return cache.rows
	end
	cache.at = now
	local ok, pages = pcall(function()
		return (store :: OrderedDataStore):GetSortedAsync(false, TOP)
	end)
	if not ok then
		return cache.rows
	end
	local rows = {}
	for rank, entry in (pages :: DataStorePages):GetCurrentPage() do
		local userId = tonumber(entry.key)
		if userId then
			table.insert(rows, { Rank = rank, UserId = userId, Name = nameOf(userId), Seconds = entry.value })
		end
	end
	cache.rows = rows
	return rows
end

function EscapeBoard.Start()
	local ok, found = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, STORE_NAME)
	store = if ok then found else nil
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.EscapeBoard) :: RemoteFunction
	remote.OnServerInvoke = function()
		return top()
	end
	Police.ChaseEnded:Connect(function(player, result, _stars, seconds)
		if result ~= "Escaped" or typeof(seconds) ~= "number" or not store then
			return
		end
		local whole = math.floor(seconds)
		task.spawn(function()
			pcall(function()
				(store :: OrderedDataStore):UpdateAsync(tostring(player.UserId), function(old)
					return if typeof(old) == "number" and old >= whole then nil else whole
				end)
			end)
		end)
	end)
end

return EscapeBoard
