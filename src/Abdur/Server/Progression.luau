--!strict
-- Progression: the loop that brings players back.
--   * XP from banked runs, escapes, takedowns, drifts and near misses -> player levels,
--     with a cash reward on every level up.
--   * 3 daily missions (new set every UTC day, same on every server) with cash + XP.
--   * One-time achievements with cash, and lifetime records (shown in the profile).
-- The rules live in Shared/ProgressMath (Lune-tested). Saved in Nafis's Abdur save slot
-- (Contract.GetAbdurData / SaveAbdurData, contract v5); until that exists, progress lasts
-- for the session only and the client is told (state.saved = false).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local ProgressMath = require(AbdurShared.ProgressMath)
local ChaseRewards = require(AbdurShared.ChaseRewards)
local Police = require(script.Parent.Police)
local Scoring = require(script.Parent.Scoring)

local ProgressConfig = Config.Progress
local progressConfig: ProgressMath.ProgressConfig = ProgressConfig :: any

local remotes = AbdurShared:WaitForChild("Remotes")
local progressRemote = remotes:WaitForChild(Names.Remotes.Progress) :: RemoteEvent

local SAVE_KEY_VERSION = 1
local SAVE_DELAY = 4 -- seconds after the last change before saving
local LOAD_TRIES = 30 -- the save loads asynchronously; retry once a second
local SPEED_SAMPLE = 0.5
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local tierSeen: { [Player]: number } = {} -- highest car tier recorded this session

type Data = {
	Version: number,
	Xp: number,
	Lifetime: { [string]: number },
	Unlocked: { [string]: boolean },
	MissionDay: number,
	Missions: { ProgressMath.Mission },
	Bests: { [string]: number }, -- personal bests per run (RunSummary)
	BoxPity: { [string]: number }, -- mystery box pity counters (MysteryBox)
	Extra: { [string]: any }, -- other systems' saved tables (PaintShop: paints owned, equipped, crate pity)
}

type Session = {
	data: Data,
	saved: boolean, -- the save slot exists (otherwise session-only)
	loaded: boolean, -- the save was read (never write defaults over a save we didn't read)
	saveToken: number,
	topSpeed: number, -- best mph seen this session (sampling threshold)
	miles: number, -- distance not yet recorded (whole miles are recorded as "Miles")
}

local Progression = {}

local sessions: { [Player]: Session } = {}

local function freshData(): Data
	return {
		Version = SAVE_KEY_VERSION,
		Xp = 0,
		Lifetime = {},
		Unlocked = {},
		MissionDay = 0,
		Missions = {},
		Bests = {},
		BoxPity = {},
		Extra = {},
	}
end

local function saveSlot(): (((Player) -> any)?, ((Player, any) -> boolean)?)
	local get = (Contract :: any).GetAbdurData
	local save = (Contract :: any).SaveAbdurData
	if typeof(get) == "function" and typeof(save) == "function" then
		return get, save
	end
	return nil, nil
end

local function today(): number
	return ProgressMath.dayNumber(os.time())
end

-- New missions when the UTC day changes.
local function refreshMissions(player: Player, data: Data)
	local day = today()
	if data.MissionDay ~= day then
		data.MissionDay = day
		data.Missions = ProgressMath.missionsForDay(progressConfig, day, player.UserId)
	end
end

local function sendState(player: Player, session: Session)
	local data = session.data
	refreshMissions(player, data)
	local levelXp, levelNeed = ProgressMath.levelProgress(progressConfig, data.Xp)
	local missions = {}
	for _, mission in data.Missions do
		table.insert(missions, {
			Text = mission.Text,
			Progress = mission.Progress,
			Goal = mission.Goal,
			Done = mission.Done,
			Cash = mission.Cash,
			Xp = mission.Xp,
		})
	end
	local achievements = {}
	for _, achievement in progressConfig.Achievements do
		table.insert(achievements, {
			name = achievement.Name,
			unlocked = data.Unlocked[achievement.Id] == true,
			cash = achievement.Cash,
			progress = math.min(data.Lifetime[achievement.Stat] or 0, achievement.Goal),
			goal = achievement.Goal,
		})
	end
	-- Other systems (garage level lock, Nafis's Garage) read the level from here.
	local level = ProgressMath.levelForXp(progressConfig, data.Xp)
	if player:GetAttribute("AbdurLevel") ~= level then
		player:SetAttribute("AbdurLevel", level)
	end
	local payload: Names.ProgressState = {
		level = ProgressMath.levelForXp(progressConfig, data.Xp),
		xp = data.Xp,
		levelXp = levelXp,
		levelNeed = levelNeed,
		missions = missions,
		missionsResetIn = 86400 - os.time() % 86400,
		achievements = achievements,
		records = table.clone(data.Lifetime),
		saved = session.saved,
	}
	progressRemote:FireClient(player, payload)
end

local function queueSave(player: Player, session: Session)
	if not session.saved or not session.loaded then
		return
	end
	session.saveToken += 1
	local token = session.saveToken
	task.delay(SAVE_DELAY, function()
		if session.saveToken ~= token or sessions[player] ~= session then
			return
		end
		local _, save = saveSlot()
		if save then
			pcall(save, player, session.data)
		end
	end)
end

-- Stage this entire slot in PlayerData without yielding. Paid key redemptions call this
-- before CommitBoxKey so the reward and the debit go into the same DataStore snapshot.
function Progression.Flush(player: Player): boolean
	local session = sessions[player]
	if not session or not session.loaded or not session.saved then
		return false
	end
	local _, save = saveSlot()
	if not save then
		return false
	end
	local ok, staged = pcall(save, player, session.data)
	if ok and staged == true then
		session.saveToken += 1
		return true
	end
	return false
end

local function popup(player: Player, kind: Names.PopupKind, points: number, labels: { string })
	Scoring.ShowPopup(player, kind, points, labels)
end

local function addXp(player: Player, session: Session, amount: number)
	if amount <= 0 then
		return
	end
	local before = ProgressMath.levelForXp(progressConfig, session.data.Xp)
	session.data.Xp += math.floor(amount + 0.5)
	local after = ProgressMath.levelForXp(progressConfig, session.data.Xp)
	for level = before + 1, after do
		local cash = level * ProgressConfig.LevelUpCashPerLevel
		Contract.AwardCash(player, cash)
		popup(player, "LevelUp", cash, { `LEVEL {level}` })
	end
end

-- Feeds one game event into missions and achievements (and XP for missions done).
local function record(player: Player, stat: string, amount: number)
	local session = sessions[player]
	if not session or amount <= 0 then
		return
	end
	local data = session.data
	refreshMissions(player, data)
	for _, mission in data.Missions do
		if ProgressMath.advance(mission, stat, amount) then
			Contract.AwardCash(player, mission.Cash)
			addXp(player, session, mission.Xp)
			popup(player, "Mission", mission.Cash, { mission.Text })
		end
	end
	for _, achievement in ProgressMath.unlocks(progressConfig, data.Lifetime, data.Unlocked, stat, amount) do
		Contract.AwardCash(player, achievement.Cash)
		popup(player, "Achievement", achievement.Cash, { achievement.Name })
	end
	queueSave(player, session)
end

local function gain(player: Player, xp: number)
	local session = sessions[player]
	if session then
		addXp(player, session, xp)
		queueSave(player, session)
	end
end

local function changed(player: Player)
	local session = sessions[player]
	if session then
		sendState(player, session)
	end
end

local function onPlayerAdded(player: Player)
	local session: Session =
		{ data = freshData(), saved = false, loaded = false, saveToken = 0, topSpeed = 0, miles = 0 }
	sessions[player] = session
	sendState(player, session)
	task.spawn(function()
		for _ = 1, LOAD_TRIES do
			if sessions[player] ~= session then
				return
			end
			local get = saveSlot()
			if get then
				local ok, stored = pcall(get, player)
				if ok and typeof(stored) == "table" then
					-- Fill in anything missing (older saves, first time).
					local fresh = freshData()
					for key, value in fresh :: any do
						if (stored :: any)[key] == nil then
							(stored :: any)[key] = value
						end
					end
					-- Keep what was earned before the save loaded.
					local earned = session.data
					local data = stored :: Data
					data.Xp += earned.Xp
					for stat, value in earned.Lifetime do
						if ProgressMath.isMaxStat(stat) then
							data.Lifetime[stat] = math.max(data.Lifetime[stat] or 0, value)
						else
							data.Lifetime[stat] = (data.Lifetime[stat] or 0) + value
						end
					end
					for id in earned.Unlocked do
						data.Unlocked[id] = true
					end
					data.Bests = data.Bests or {}
					for stat, value in earned.Bests do
						data.Bests[stat] = math.max(data.Bests[stat] or 0, value)
					end
					if data.MissionDay == earned.MissionDay and #earned.Missions > 0 then
						data.Missions = earned.Missions
					end
					session.data = data
					session.saved = true
					session.loaded = true
					sendState(player, session)
					queueSave(player, session)
					return
				end
			end
			task.wait(1)
		end
	end)
end

-- Compares a finished run with the saved personal bests, saves the new ones and returns
-- which stats were beaten ({ [stat] = true }). Session-only until the save has loaded.
function Progression.RecordRunBests(player: Player, run: { [string]: number }): { [string]: boolean }
	local session = sessions[player]
	local beaten: { [string]: boolean } = {}
	if not session then
		return beaten
	end
	local bests = session.data.Bests or {}
	session.data.Bests = bests
	for stat, value in run do
		if value > 0 and value > (bests[stat] or 0) then
			bests[stat] = value
			beaten[stat] = true
		end
	end
	if next(beaten) then
		queueSave(player, session)
	end
	return beaten
end

-- Mystery box pity counters (a copy), or nil until the player's save has loaded (paid
-- results stored before that would be overwritten by the loaded copy).
function Progression.GetBoxPity(player: Player): { [string]: number }?
	local session = sessions[player]
	if not session or not session.loaded then
		return nil
	end
	return table.clone(session.data.BoxPity or {})
end

-- Stores new pity counters and saves them.
function Progression.SetBoxPity(player: Player, pity: { [string]: number })
	local session = sessions[player]
	if session then
		session.data.BoxPity = table.clone(pity)
		queueSave(player, session)
	end
end

-- A saved table other systems keep in the Abdur slot (a deep copy), or nil until the
-- player's save has loaded (so bought paints can't be overwritten by the load). Unknown
-- keys start empty.
function Progression.GetSaved(player: Player, key: string): { [string]: any }?
	local session = sessions[player]
	if not session or not session.loaded then
		return nil
	end
	local extra = session.data.Extra or {}
	session.data.Extra = extra
	local value = extra[key]
	return if typeof(value) == "table" then table.clone(value) else {}
end

function Progression.SetSaved(player: Player, key: string, value: { [string]: any })
	local session = sessions[player]
	if session then
		session.data.Extra = session.data.Extra or {}
		session.data.Extra[key] = table.clone(value)
		queueSave(player, session)
	end
end

-- Studio dev hook only (Server/DevHook "SetXp"): sets the saved XP directly, without the
-- level-up rewards in between. Returns false until the save has loaded.
-- XP from another system (Server/JobBoards deliveries); level-ups pay as usual.
function Progression.AddXp(player: Player, xp: number)
	if typeof(xp) == "number" and xp > 0 and xp == xp then
		gain(player, xp)
		changed(player)
	end
end

function Progression.DevSetXp(player: Player, xp: number): boolean
	local session = sessions[player]
	if not session or not session.loaded then
		return false
	end
	session.data.Xp = math.max(math.floor(xp), 0)
	queueSave(player, session)
	sendState(player, session)
	return true
end

function Progression.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		sessions[player] = nil
		tierSeen[player] = nil
		if session and session.saved and session.loaded then
			local _, save = saveSlot()
			if save then
				pcall(save, player, session.data)
			end
		end
	end)

	Scoring.NearMissScored:Connect(function(player)
		record(player, "NearMiss", 1)
		-- Roster mission: near misses in a Starter or Entry (Tier 1-2) car.
		local car = Contract.GetPlayerCar(player)
		local vehicleId = car and car:GetAttribute("VehicleId")
		local vehicle = typeof(vehicleId) == "string" and CarConfig.Vehicles[vehicleId]
		if vehicle and (vehicle.Tier or 1) <= 2 then
			record(player, "StarterNearMiss", 1)
		end
		gain(player, ProgressConfig.XpPerNearMiss)
		changed(player)
	end)
	Scoring.DriftScored:Connect(function(player, points)
		record(player, "DriftPoints", points)
		gain(player, points * ProgressConfig.XpPerDriftPoint)
		changed(player)
	end)
	Scoring.SmashScored:Connect(function(player)
		record(player, "Smashes", 1)
		gain(player, ProgressConfig.XpPerSmash)
		changed(player)
	end)
	Scoring.JumpScored:Connect(function(player, seconds)
		record(player, "Jumps", 1)
		record(player, "BestAir", math.floor(seconds * 10) / 10)
		gain(player, seconds * ProgressConfig.XpPerAirSecond)
		changed(player)
	end)
	Scoring.TakedownScored:Connect(function(player, _points, _kind, chain)
		record(player, "Takedowns", 1)
		if typeof(chain) == "number" then
			record(player, "TakedownChain", chain)
		end
		gain(player, ProgressConfig.XpPerTakedown)
		changed(player)
	end)
	Scoring.ComboCashed:Connect(function(player, _total, count)
		record(player, "ComboSize", count)
		changed(player)
	end)
	Scoring.Banked:Connect(function(player, cash, banked)
		record(player, "CashBanked", cash)
		gain(player, banked * ProgressConfig.XpPerBankedScore)
		changed(player)
	end)
	Police.StarsChanged:Connect(function(player, stars)
		record(player, "ReachStars", stars)
		changed(player)
	end)
	Police.ChaseEnded:Connect(function(player, result, stars, seconds)
		if result == "Escaped" then
			record(player, "Escapes", 1)
			record(player, "EscapeStars", stars)
			gain(player, ChaseRewards.escapeXp(Config.ChaseRewards :: any, stars, seconds))
		end
		-- Longest chase, escaped or busted (survival milestones also count mid-chase).
		if typeof(seconds) == "number" and seconds == seconds then
			record(player, "ChaseTime", math.floor(seconds))
		end
		changed(player)
	end)
	Scoring.SurviveScored:Connect(function(player, seconds)
		record(player, "ChaseTime", seconds)
		-- High wanted levels: XP to match the survival cash (Police).
		local stars = Police.GetStars(player)
		if stars >= Config.Police.SurvivalCashFromStars then
			gain(player, seconds * stars * ProgressConfig.XpPerSurvivalStarSecond)
		end
		changed(player)
	end)

	-- Top speed, sampled.
	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock < SPEED_SAMPLE then
			return
		end
		clock = 0
		for player, session in sessions do
			local car = Contract.GetPlayerCar(player)
			local speed = car and car:GetAttribute(Contract.Attributes.Speed)
			if typeof(speed) == "number" then
				-- Only on a new best for this session (5 mph steps), so the save timer
				-- isn't reset every sample and the HUD isn't spammed.
				local mph = math.floor(Contract.Units.StudsPerSecondToMph(speed))
				-- Distance (daily "Drive N miles"); sampled every SPEED_SAMPLE s, capped at 400 mph.
				session.miles += math.min(mph, 400) * SPEED_SAMPLE / 3600
				if session.miles >= 1 then
					local whole = math.floor(session.miles)
					session.miles -= whole
					record(player, "Miles", whole)
					changed(player)
				end
				if mph >= session.topSpeed + 5 then
					session.topSpeed = mph
					record(player, "TopSpeed", mph)
					changed(player)
				end
			end
			-- Highest car tier driven (tier achievements), once per new tier per session.
			local vehicleId = car and car:GetAttribute("VehicleId")
			local vehicle = typeof(vehicleId) == "string" and CarConfig.Vehicles[vehicleId]
			local tier = if vehicle then vehicle.Tier or 1 else 0
			if tier > (tierSeen[player] or 0) then
				tierSeen[player] = tier
				record(player, "CarTier", tier)
				changed(player)
			end
		end
	end)
end

return Progression
