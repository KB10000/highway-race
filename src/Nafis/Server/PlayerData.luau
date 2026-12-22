-- Saved player data (DataStore). Server-only ModuleScript.
--
-- Loads on join (with retries), autosaves every AUTOSAVE_INTERVAL seconds,
-- saves on leave and on server shutdown. If a load fails in a live server the
-- player is kicked rather than risk overwriting their save with defaults. In
-- Studio without API access it falls back to in-memory data that is never saved.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Signal = require(ReplicatedStorage.Shared.Signal)
local Keybinds = require(ReplicatedStorage.Shared.Keybinds)

local STORE_NAME = "PlayerData_v1"
local AUTOSAVE_INTERVAL = 60
local RETRIES = 3
-- Session lock (2026-11-27, top finding of the LihFolk vault study: a quick rejoin onto a
-- second server could load the save before the first server's last write, then both servers
-- save and cash / cars are lost or duplicated). The save carries _lock = { job, t }: the
-- server holding it refreshes t on every autosave and clears it when the player leaves. A
-- server that finds someone else's lock fresher than LOCK_TTL waits for it (LOCK_WAIT_TRIES x
-- LOCK_WAIT seconds), then takes over a stale lock; it never overwrites a newer holder's save.
local LOCK_TTL = AUTOSAVE_INTERVAL * 2 + 30 -- a live holder refreshes well inside this
local LOCK_WAIT = 6
local LOCK_WAIT_TRIES = 10
local JOB_ID = if game.JobId ~= "" then game.JobId else "studio"

export type Data = {
	Version: number,
	Cash: number,
	OwnedCars: { string },
	SelectedCar: string,
	TotalEarned: number, -- all cash ever awarded (leaderboard)
	LastDailyDay: number, -- UTC day number of the last daily reward (0 = never)
	DailyStreak: number,
	Settings: {
		Master: number, -- volumes 0..1
		Engine: number,
		Siren: number,
		Effects: number,
		Environment: number,
		Menus: number,
		CameraMode: string, -- "Chase" | "Outside" | "Dashboard" | "FirstPerson"
		Transmission: string, -- "Auto" | "Manual"
		SeenTutorial: boolean, -- the how-to-play cards were shown once
		ScreenLights: boolean, -- red/blue police glow at the screen edges (Abdur's ScreenLights)
		Keybinds: { [string]: string }, -- action name -> Enum.KeyCode name (Shared/Keybinds)
	},
	Abdur: { [string]: any }, -- Abdur's progression save (Contract.Get/SaveAbdurData), max ~4 KB
	-- Per car id: upgrade levels (0..5) and paint (palette index, 0 = factory colour).
	Upgrades: { [string]: { Engine: number?, Grip: number?, Armor: number?, Nitro: number? } },
	Paint: { [string]: number },
	-- Tuning shop per car id (Shared/Tuning): part stages 0..4, owned exhaust options,
	-- and the player's sound sliders (0..1).
	Tune: { [string]: any }, -- Shared/Tuning.CarTune per car (read through Tuning.Migrate)
	-- Spawn points the player has explored (Abdur's Shared/SpawnPoints ids -> true; Server/SpawnExplore).
	Explored: { [string]: boolean },
	-- Robux store (Server/Purchases): developer-product receipts already granted (PurchaseId ->
	-- os.time, newest ~200 kept so a retried receipt is never granted twice), and mystery box
	-- keys bought with Robux (box id -> count; Abdur's MysteryBox uses one instead of cash).
	Receipts: { [string]: number },
	BoxKeys: { [string]: number },
}

local DEFAULT_DATA: Data = {
	Version = 2,
	Cash = 15000, -- CarConfig.StartingCash: new players buy their first car
	OwnedCars = {},
	SelectedCar = "",
	TotalEarned = 0,
	LastDailyDay = 0,
	DailyStreak = 0,
	Settings = {
		Master = 1,
		Engine = 1,
		Siren = 1,
		Effects = 1,
		Environment = 1,
		Menus = 1,
		CameraMode = "Chase",
		Transmission = "Auto",
		SeenTutorial = false,
		ScreenLights = true,
		Keybinds = table.clone(Keybinds.Defaults),
	},
	Abdur = {},
	Upgrades = {},
	Paint = {},
	Tune = {},
	Explored = {},
	Receipts = {},
	BoxKeys = {},
}

type Session = {
	data: Data,
	canSave: boolean,
	dirty: boolean,
}

local PlayerData = {}

PlayerData.Loaded = Signal.new() :: Signal.Signal<Player, Data>
PlayerData.Changed = Signal.new() :: Signal.Signal<Player, Data>

local sessions: { [Player]: Session } = {}

local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeOk then
	warn(`[PlayerData] DataStore unavailable ({store}). Data will not be saved this session.`)
	store = nil
end

local function deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value :: any do
		copy[key] = deepCopy(item)
	end
	return copy :: any
end

-- Fill in any fields added since the save was written (one level into tables
-- like Settings too, so new settings get their defaults in old saves).
local function reconcile(saved: any): Data
	local data = if type(saved) == "table" then saved else {}
	-- Version 1 -> 2 (2026-11-12): the whole car roster was replaced. Refund every old car
	-- at its old price, add the new starting cash, and clear old per-car upgrades and paint.
	if next(data) ~= nil and (tonumber(data.Version) or 1) < 2 then
		local oldPrices = {
			Starter = 0,
			HotHatch = 8000,
			SportSedan = 12000,
			Rally = 15000,
			Pickup = 18000,
			Muscle = 25000,
			Coupe = 40000,
			Armored = 55000,
			Supercar = 75000,
			GT = 110000,
			Hypercar = 150000,
		}
		local refund = 0
		for _, id in (if type(data.OwnedCars) == "table" then data.OwnedCars else {}) do
			refund += oldPrices[id] or 0
		end
		data.Cash = (tonumber(data.Cash) or 0) + refund + 15000
		data.OwnedCars = {}
		data.SelectedCar = ""
		data.Upgrades = {}
		data.Paint = {}
		data.Version = 2
	end
	for key, default in DEFAULT_DATA :: any do
		if data[key] == nil then
			data[key] = deepCopy(default)
		elseif type(default) == "table" and type(data[key]) == "table" and #default == 0 then
			for subKey, subDefault in default do
				if data[key][subKey] == nil then
					data[key][subKey] = deepCopy(subDefault)
				end
			end
		end
	end
	return data
end

local function keyFor(player: Player): string
	return `u_{player.UserId}`
end

local function withRetries<T>(label: string, fn: () -> T): (boolean, T | string)
	local lastError
	for attempt = 1, RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastError = result
		warn(`[PlayerData] {label} failed (attempt {attempt}/{RETRIES}): {result}`)
		if string.find(tostring(result), "Studio access to APIs is not allowed", 1, true) then
			break -- retrying can't help; the setting is off
		end
		if attempt < RETRIES then
			task.wait(attempt * 2)
		end
	end
	return false, lastError
end

local function lockedByOther(saved: any): boolean
	local lock = type(saved) == "table" and saved._lock
	return type(lock) == "table" and lock.job ~= JOB_ID and type(lock.t) == "number" and os.time() - lock.t < LOCK_TTL
end

-- `release`: the player is leaving, so the lock is cleared for the next server.
-- Returns true when the save reached the DataStore.
local function save(player: Player, release: boolean?): boolean
	local session = sessions[player]
	if not session or not session.canSave or not store then
		return false
	end
	local snapshot: any = deepCopy(session.data)
	snapshot._lock = if release then nil else { job = JOB_ID, t = os.time() }
	local refused = false
	local ok = withRetries(`save {player.UserId}`, function()
		return store:UpdateAsync(keyFor(player), function(old)
			if lockedByOther(old) then
				refused = true
				return nil -- another server took over this save: never overwrite it
			end
			return snapshot
		end)
	end)
	if refused then
		warn(`[PlayerData] {player.UserId}'s save is held by another server; this server stops saving it`)
		session.canSave = false
		return false
	elseif ok then
		session.dirty = false
		return true
	end
	return false
end

local function load(player: Player)
	local data: Data
	local canSave = false

	if store then
		-- Claim the session lock while reading (UpdateAsync), waiting out another server's
		-- fresh lock; a lock older than LOCK_TTL is a crashed server's and is taken over.
		local ok, result
		for _ = 1, LOCK_WAIT_TRIES do
			local busy = false
			ok, result = withRetries(`load {player.UserId}`, function()
				return store:UpdateAsync(keyFor(player), function(old)
					if lockedByOther(old) then
						busy = true
						return nil
					end
					local claimed = if type(old) == "table" then old else {}
					claimed._lock = { job = JOB_ID, t = os.time() }
					return claimed
				end)
			end)
			if not ok or not busy then
				break
			end
			if not player.Parent then
				return
			end
			task.wait(LOCK_WAIT)
			ok = false
		end
		if ok and type(result) == "table" then
			result._lock = nil -- the lock lives in the store, not in the session's data
		end
		if ok then
			data = reconcile(result)
			canSave = true
		elseif RunService:IsStudio() then
			warn("[PlayerData] Load failed in Studio; using unsaved data. Enable Studio API access to test saving.")
			data = deepCopy(DEFAULT_DATA)
		else
			player:Kick("Couldn't load your save. Please rejoin.")
			return
		end
	else
		data = deepCopy(DEFAULT_DATA)
	end

	if not player.Parent then
		return -- left while loading
	end
	sessions[player] = { data = data, canSave = canSave, dirty = false }
	PlayerData.Loaded:Fire(player, data)
end

-- The player's data, or nil if it hasn't loaded yet. Treat it as read-only;
-- change it with PlayerData.Update.
function PlayerData.Get(player: Player): Data?
	local session = sessions[player]
	return session and session.data
end

-- Yields until the player's data is loaded. Returns nil if they leave first.
function PlayerData.WaitForData(player: Player): Data?
	while player.Parent and not sessions[player] do
		task.wait(0.1)
	end
	return PlayerData.Get(player)
end

-- Test account (for a test-only perks script): this session's data is never written back, so test-only
-- perks (cars, cash) don't stick to the player's real save.
function PlayerData.MarkTestSession(player: Player)
	local session = sessions[player]
	if session then
		session.canSave = false
	end
end

-- Change the player's data. `mutate` edits the table in place. Returns false
-- if the data isn't loaded.
-- Write the player's save right now (Robux purchases: grant, then confirm only once saved).
-- Returns true if it reached the DataStore; false if it couldn't (no store, held by another
-- server, or every retry failed).
function PlayerData.SaveNow(player: Player): boolean
	return save(player)
end

-- True when this session can't save (Studio without API access): purchases are then granted
-- without a stored receipt, which is only acceptable in Studio test purchases.
function PlayerData.IsUnsavedSession(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and (not session.canSave or store == nil)
end

function PlayerData.Update(player: Player, mutate: (Data) -> ()): boolean
	local session = sessions[player]
	if not session then
		return false
	end
	mutate(session.data)
	session.dirty = true
	PlayerData.Changed:Fire(player, session.data)
	return true
end

Players.PlayerAdded:Connect(load)
-- Deferred so scripts that require this module can connect to Loaded first.
for _, player in Players:GetPlayers() do
	task.defer(load, player)
end

-- Deferred so other scripts' PlayerRemoving handlers (Abdur's last SaveAbdurData) write
-- into the data before the final snapshot is taken.
Players.PlayerRemoving:Connect(function(player)
	task.defer(function()
		save(player, true)
		sessions[player] = nil
	end)
end)

game:BindToClose(function()
	local pending = 0
	for player in sessions do
		pending += 1
		task.spawn(function()
			save(player, true)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for player, session in sessions do
			-- Saved every interval even when unchanged, so the session lock stays fresh.
			if session.dirty or session.canSave then
				task.spawn(save, player)
			end
		end
	end
end)

return PlayerData
