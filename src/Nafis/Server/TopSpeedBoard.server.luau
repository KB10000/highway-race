--!strict
-- Top-speed leaderboard per car (overnight plan A27). Every second the server samples each
-- player's car speed and keeps their best per car this session; improved bests are written to
-- an OrderedDataStore per car ("TopSpeed_v1_<VehicleId>", key = UserId, value = mph) every
-- minute and when the player leaves. Remote Nafis_TopSpeed: Get(vehicleId) -> top 10
-- { { Name, Mph } }, cached 60 s per car. Speeds above what the car can reach (its top speed
-- x tune x nitro allowance) are ignored, so a spoofed Speed attribute can't top the board.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)

local STORE_PREFIX = "TopSpeed_v1_"
local SAMPLE = 1
local FLUSH = 60
local CACHE = 60
local TOP = 10
local NITRO_ALLOWANCE = 1.35 -- nitro / drafting headroom over the car's tuned top speed
local MIN_MPH = 30

type Entry = { Name: string, Mph: number }

local remote = Instance.new("RemoteFunction")
remote.Name = "Nafis_TopSpeed"
remote.Parent = ReplicatedStorage.Nafis:WaitForChild("Remotes")

local best: { [Player]: { [string]: number } } = {} -- session best per car
local dirty: { [Player]: { [string]: boolean } } = {}
local cache: { [string]: { at: number, rows: { Entry } } } = {}
local names: { [number]: string } = {}
local lastAsk: { [Player]: number } = {}

local function store(vehicleId: string): OrderedDataStore?
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(STORE_PREFIX .. vehicleId)
	end)
	return if ok then result else nil
end

local function flush(player: Player)
	local changed = dirty[player]
	if not changed or next(changed) == nil then
		return
	end
	dirty[player] = {}
	local userId = player.UserId
	for vehicleId in changed do
		local mph = (best[player] or {})[vehicleId]
		local ods = store(vehicleId)
		if mph and ods then
			local ok, err = pcall(function()
				ods:UpdateAsync(tostring(userId), function(old: number?)
					if old and old >= mph then
						return nil -- keep the existing record
					end
					return mph
				end)
			end)
			if ok then
				cache[vehicleId] = nil
			else
				warn(`[TopSpeedBoard] save {vehicleId} failed: {err}`)
			end
		end
	end
end

local function nameOf(userId: number): string
	local cached = names[userId]
	if cached then
		return cached
	end
	local player = Players:GetPlayerByUserId(userId)
	local name = if player then player.DisplayName else nil
	if not name then
		local ok, result = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		name = if ok and result then result else "Player"
	end
	names[userId] = name :: string
	return name :: string
end

local function top(vehicleId: string): { Entry }
	local hit = cache[vehicleId]
	if hit and os.clock() - hit.at < CACHE then
		return hit.rows
	end
	local rows: { Entry } = {}
	local ods = store(vehicleId)
	if ods then
		local ok, pages = pcall(function()
			return ods:GetSortedAsync(false, TOP)
		end)
		if ok and pages then
			for _, item in pages:GetCurrentPage() do
				local userId = tonumber(item.key)
				if userId then
					table.insert(rows, { Name = nameOf(userId), Mph = item.value })
				end
			end
		end
	end
	cache[vehicleId] = { at = os.clock(), rows = rows }
	return rows
end

remote.OnServerInvoke = function(player: Player, vehicleId: any)
	if typeof(vehicleId) ~= "string" or not CarConfig.Vehicles[vehicleId] then
		return nil
	end
	local now = os.clock()
	if now - (lastAsk[player] or 0) < 0.25 then
		return nil
	end
	lastAsk[player] = now
	local rows = table.clone(top(vehicleId))
	-- Show this session's unsaved best right away (the store is only written every minute).
	local mine = (best[player] or {})[vehicleId]
	if mine then
		local found = false
		for i, row in rows do
			if row.Name == player.DisplayName then
				found = true
				if mine > row.Mph then
					rows[i] = { Name = row.Name, Mph = mine }
				end
			end
		end
		if not found then
			table.insert(rows, { Name = player.DisplayName, Mph = mine })
		end
		table.sort(rows, function(a, b)
			return a.Mph > b.Mph
		end)
	end
	return rows
end

task.spawn(function()
	local sinceFlush = 0
	while true do
		task.wait(SAMPLE)
		sinceFlush += SAMPLE
		for _, player in Players:GetPlayers() do
			local car = Contract.GetPlayerCar(player)
			local vehicleId = car and car:GetAttribute("VehicleId")
			local speed = car and car:GetAttribute(Contract.Attributes.Speed)
			local vehicle = typeof(vehicleId) == "string" and CarConfig.Vehicles[vehicleId]
			if not vehicle or typeof(speed) ~= "number" then
				continue
			end
			local mph = math.floor(Contract.Units.StudsPerSecondToMph(speed))
			local tune = math.clamp(tonumber(car:GetAttribute("TuneSpeed")) or 1, 1, 2)
			local cap = CarConfig.GameTopMph(vehicle.MaxSpeedMph * tune) * NITRO_ALLOWANCE
			if mph < MIN_MPH or mph > cap then
				continue
			end
			local mine = best[player] or {}
			best[player] = mine
			if mph > (mine[vehicleId :: string] or 0) then
				mine[vehicleId :: string] = mph
				dirty[player] = dirty[player] or {}
				dirty[player][vehicleId :: string] = true
			end
		end
		if sinceFlush >= FLUSH then
			sinceFlush = 0
			for _, player in Players:GetPlayers() do
				task.spawn(flush, player)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	flush(player)
	best[player] = nil
	dirty[player] = nil
	lastAsk[player] = nil
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		flush(player)
	end
end)
