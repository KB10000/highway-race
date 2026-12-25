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
	-- os.time, retained so a late retry cannot issue another grant), and mystery box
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
	revision: number,
	writing: boolean,
	closing: boolean,
	closed: boolean,
	confirmedReceipts: { [string]: number },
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
-- Retire the C63 sedan without charging existing owners for the coupe.
local function migrateCoupe(data: any)
	local old, new = "MercC63", "MercK63Coupe"
	local cars = data.OwnedCars
	if type(cars) == "table" then
		local has = table.find(cars, new) ~= nil
		for i = #cars, 1, -1 do
			if cars[i] == old then
				if has then table.remove(cars, i) else
					cars[i] = new
					has = true
				end
			end
		end
	end
	if data.SelectedCar == old then data.SelectedCar = new end
	local function transfer(map: any)
		if type(map) ~= "table" or map[old] == nil then return end
		if map[new] == nil then
			map[new] = map[old]
		elseif type(map[new]) == "table" and type(map[old]) == "table" then
			local function merge(dst: any, src: any, levels: boolean)
				for k, value in src do
					if dst[k] == nil then
						dst[k] = value
					elseif levels and type(value) == "number" and type(dst[k]) == "number" then
						dst[k] = math.max(dst[k], value)
					elseif type(value) == "table" and type(dst[k]) == "table" then
						merge(dst[k], value, k == "Stages")
					end
				end
			end
			merge(map[new], map[old], map == data.Upgrades)
		end
		map[old] = nil
	end
	transfer(data.Paint)
	transfer(data.Upgrades)
	transfer(data.Tune)
	local paints = type(data.Abdur) == "table" and data.Abdur.Paints
	if type(paints) == "table" then transfer(paints.equipped) end
end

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
	migrateCoupe(data)
	return data
end

-- Studio tests only: with the workspace attribute "DevProfile" set before play starts, no real save is
-- read or written. "" = a brand-new player; the text of "DevProfileSaved" (what this session last
-- saved) = that same player coming back. The place is shared, so one person can have their own:
-- "DevProfile_<UserId>" goes first, and "real" there means that person's real save, whatever DevProfile says.
local tested: { [string]: string | false } = {} -- settled once per player: it may not change under them

local function profileOf(key: string): string | false
	if tested[key] == nil then
		local own = workspace:GetAttribute("DevProfile_" .. string.sub(key, 3))
		local all = workspace:GetAttribute("DevProfile")
		tested[key] = if own == "real" then false elseif typeof(own) == "string" then own elseif typeof(all) == "string" then all else false
	end
	return tested[key]
end

if RunService:IsStudio() then
	local HttpService = game:GetService("HttpService")
	local real: any = store
	local kept: { [string]: any } = {}
	store = {
		UpdateAsync = function(_: any, key: string, change: (any) -> any): any
			local profile = profileOf(key)
			if profile == false then
				if not real then
					error("no DataStore in this session")
				end
				return real:UpdateAsync(key, change)
			end
			local old = kept[key]
			if old == nil then
				warn(`[PlayerData] TEST PROFILE for {key}: the real save is neither read nor written in this session.`)
				if profile ~= "" then
					old = HttpService:JSONDecode(profile :: string)
				end
			end
			local new = change(if old == nil then nil else deepCopy(old))
			if new == nil then
				return nil
			end
			kept[key] = deepCopy(new)
			workspace:SetAttribute("DevProfileSaved", HttpService:JSONEncode(new))
			return deepCopy(new)
		end,
	} :: any
end

-- True while this player is on a test profile: nothing earned there may reach a leaderboard.
function PlayerData.IsTestProfile(player: Player): boolean
	return RunService:IsStudio() and profileOf(`u_{player.UserId}`) ~= false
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

local function writeSnapshot(player: Player, session: Session, release: boolean?): boolean
	local revision = session.revision
	local snapshot: any = deepCopy(session.data)
	snapshot._lock = if release then nil else { job = JOB_ID, t = os.time() }
	local refused = false
	local ok = withRetries(`save {player.UserId}`, function()
		return store:UpdateAsync(keyFor(player), function(old)
			-- A stale server must not overwrite a newer holder, even after it released the lock.
			if type(old) ~= "table" or type(old._lock) ~= "table" or old._lock.job ~= JOB_ID then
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
		session.confirmedReceipts = snapshot.Receipts
		session.dirty = session.revision ~= revision
		return true
	end
	return false
end

-- Serialize snapshots per player. An old autosave cannot overtake a receipt, key redemption
-- or final release. Take the snapshot only after the preceding write has finished.
local function save(player: Player, release: boolean?): boolean
	local session = sessions[player]
	if not session or not session.canSave or not store then
		return false
	end
	if release then
		session.closing = true
	end
	while session.writing do
		task.wait()
	end
	if sessions[player] ~= session or not session.canSave or session.closed or (session.closing and not release) then
		return false
	end
	session.writing = true
	local ok, written = pcall(writeSnapshot, player, session, release)
	session.writing = false
	if release then
		session.closed = true
	end
	if not ok then
		warn(`[PlayerData] failed to write snapshot for {player.UserId}: {written}`)
	end
	return ok and written == true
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
	sessions[player] = {
		data = data,
		canSave = canSave,
		dirty = false,
		revision = 0,
		writing = false,
		closing = false,
		closed = false,
		confirmedReceipts = table.clone(data.Receipts),
	}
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

-- Receipt IDs in the mutable data may still be waiting on a failed or in-flight save.
function PlayerData.ReceiptSaved(player: Player, purchaseId: string): boolean
	local session = sessions[player]
	return session ~= nil and session.confirmedReceipts[purchaseId] ~= nil
end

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
	if not session or session.closing then
		return false
	end
	mutate(session.data)
	session.revision += 1
	session.dirty = true
	PlayerData.Changed:Fire(player, session.data)
	return true
end

-- Call immediately after staging the reward, without a yield since checking the key.
-- A false second return leaves both mutations paired in memory for autosave. Do not refund
-- or reroll an applied debit just because the DataStore is temporarily unavailable.
function PlayerData.CommitBoxKey(player: Player, boxId: string): (boolean, boolean)
	local session = sessions[player]
	if not session or session.closing or (session.data.BoxKeys[boxId] or 0) < 1 then
		return false, false
	end
	local applied = PlayerData.Update(player, function(data)
		data.BoxKeys[boxId] -= 1
	end)
	if not applied then
		return false, false
	end
	return true, save(player)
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
