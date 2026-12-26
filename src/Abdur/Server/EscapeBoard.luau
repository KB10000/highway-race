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
local PlayerData = require(game:GetService("ServerScriptService").Nafis.PlayerData)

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

-- Best escape of a player in this server: read once from the store, then kept up to date.
local best: { [Player]: number } = {}
local function bestOf(player: Player): number
	local known = best[player]
	if known then
		return known
	end
	local found = 0
	if store then
		best[player] = 0 -- asked once, also when a second request comes in meanwhile
		local ok, saved = pcall(function()
			return (store :: OrderedDataStore):GetAsync(tostring(player.UserId))
		end)
		found = if ok and typeof(saved) == "number" then saved else 0
	end
	best[player] = math.max(found, best[player] or 0)
	return best[player]
end

-- Everyone in this server, by total cash earned or by longest escape.
local function here(board: string): { any }
	local rows = {}
	for _, player in Players:GetPlayers() do
		local data = PlayerData.Get(player)
		if data then
			table.insert(rows, {
				Rank = 0,
				UserId = player.UserId,
				Name = player.DisplayName,
				TotalEarned = data.TotalEarned,
				Seconds = if board == "Escapes" then bestOf(player) else 0,
			})
		end
	end
	local key = if board == "Escapes" then "Seconds" else "TotalEarned"
	table.sort(rows, function(a, b)
		if a[key] ~= b[key] then
			return a[key] > b[key]
		end
		return a.Name < b.Name
	end)
	for rank, row in rows do
		row.Rank = rank
	end
	return rows
end

function EscapeBoard.Start()
	local ok, found = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, STORE_NAME)
	store = if ok then found else nil
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.EscapeBoard) :: RemoteFunction
	-- (scope "Server", board "Cash" | "Escapes") ranks this server; anything else is the global top.
	remote.OnServerInvoke = function(_player, scope: unknown, board: unknown)
		if scope == "Server" then
			return here(if board == "Escapes" then "Escapes" else "Cash")
		end
		return top()
	end
	Players.PlayerRemoving:Connect(function(player)
		best[player] = nil
	end)
	Police.ChaseEnded:Connect(function(player, result, _stars, seconds)
		if result ~= "Escaped" or typeof(seconds) ~= "number" then
			return
		end
		local whole = math.floor(seconds)
		best[player] = math.max(whole, bestOf(player))
		if not store then
			return
		end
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
