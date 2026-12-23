--!strict
-- STUDIO PLAY-TESTS ONLY (does nothing on live servers). The command bar gets its own
-- copy of every module, so it can't reach the running Police/Scoring state directly;
-- this hook calls the server's copy instead:
--   ServerStorage.AbdurDevHook:Invoke("SetStars", player, 4)   --> stars (jump straight to a level)
--   ServerStorage.AbdurDevHook:Invoke("AddHeat", player, 120)  --> stars
--   ServerStorage.AbdurDevHook:Invoke("Stars", player)         --> stars
--   ServerStorage.AbdurDevHook:Invoke("Heat", player)          --> heat
--   ServerStorage.AbdurDevHook:Invoke("EndChase", player)      (no bank, no bust)
--   ServerStorage.AbdurDevHook:Invoke("Bank", player)          --> cash
--   ServerStorage.AbdurDevHook:Invoke("RunScore", player)      --> unbanked score
--   ServerStorage.AbdurDevHook:Invoke("SetXp", player, 560000)    (no level-up rewards)
--   ServerStorage.AbdurDevHook:Invoke("SetCash", player, 99999999999) --> cash (saved; TotalEarned untouched)
--   ServerStorage.AbdurDevHook:Invoke("OwnAllPaints", player)  (every paint + boost colour)
--   ServerStorage.AbdurDevHook:Invoke("Witnessed", player)     (a crash / walker hit while wanted)
--   ServerStorage.AbdurDevHook:Invoke("PoliceConfig", player, "SightDistance", 0) --> old value
--     (changes the server's Config.Police for this play session only; put it back after)
--   ServerStorage.AbdurDevHook:Invoke("Quest", player, "Dry", true)  (missions pay and save nothing)
--     also "State", "Expire", "Streak" n, "Accept" scenarioId (Server/Quests/QuestServer.Dev)
-- Example (command bar, during Play): local p = game.Players:GetPlayers()[1]
--   game.ServerStorage.AbdurDevHook:Invoke("SetStars", p, 5)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

if not RunService:IsStudio() then
	return
end

local Police = require(script.Parent:WaitForChild("Police"))
local Scoring = require(script.Parent:WaitForChild("Scoring"))
local Escalation = require(script.Parent:WaitForChild("Escalation"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local NitroShop = require(script.Parent:WaitForChild("NitroShop"))
local QuestServer = require(script.Parent:WaitForChild("Quests"):WaitForChild("QuestServer"))
-- Nafis's save (Cash lives in PlayerData; Server/Economy mirrors it into leaderstats).
local PlayerData = require(script.Parent.Parent:WaitForChild("Nafis"):WaitForChild("PlayerData"))

local hook = Instance.new("BindableFunction")
hook.Name = "AbdurDevHook"
hook:SetAttribute("Owner", "Abdur")

local commands: { [string]: (Player, ...any) -> any } = {
	SetStars = function(player, stars)
		return Police.SetStars(player, stars)
	end,
	AddHeat = function(player, amount)
		Police.AddHeat(player, amount)
		return Police.GetStars(player)
	end,
	Stars = function(player)
		return Police.GetStars(player)
	end,
	Heat = function(player)
		return Police.GetHeat(player)
	end,
	EndChase = function(player)
		Police.EndChase(player)
		return true
	end,
	Bank = function(player)
		return Scoring.Bank(player)
	end,
	RunScore = function(player)
		return Scoring.GetRunScore(player)
	end,
	-- Abdur 2026-11-25: test runs without running out of money. Only Cash changes, so the
	-- TOP leaderboard (TotalEarned) stays honest.
	SetCash = function(player, amount)
		local value = math.floor(tonumber(amount) or 0)
		PlayerData.Update(player, function(data)
			data.Cash = value
		end)
		local data = PlayerData.Get(player)
		return data and data.Cash
	end,
	SetXp = function(player, xp)
		return Progression.DevSetXp(player, tonumber(xp) or 0)
	end,
	-- Abdur 2026-12-23: from here on this session is never written to the save, so a test can
	-- spend cash and buy things on a real account.
	TestSession = function(player)
		PlayerData.MarkTestSession(player)
		return true
	end,
	Saved = function(player, key)
		return Progression.GetSaved(player, key)
	end,
	SetSaved = function(player, key, value)
		Progression.SetSaved(player, key, value)
		return true
	end,
	-- Abdur 2026-12-23: a paid box key without paying, in a TestSession only (never saved).
	GiveKey = function(player, boxId)
		if not PlayerData.IsUnsavedSession(player) then
			return "run TestSession first"
		end
		PlayerData.Update(player, function(data)
			data.BoxKeys[boxId] = (data.BoxKeys[boxId] or 0) + 1
		end)
		local data = PlayerData.Get(player)
		return data and data.BoxKeys[boxId]
	end,
	-- What the daily wheel does on its NITRO slice: the name won, or nil.
	WheelNitro = function(player)
		return NitroShop.GrantRandom(player)
	end,
	OwnAllPaints = function(player)
		local config = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config")) :: any
		local paints = Progression.GetSaved(player, "Paints")
		local boost = Progression.GetSaved(player, "Boost")
		if not paints or not boost then
			return false
		end
		paints.owned = if typeof(paints.owned) == "table" then paints.owned else {}
		for _, paint in config.Paints do
			paints.owned[paint.Id] = true
		end
		boost.owned = if typeof(boost.owned) == "table" then boost.owned else {}
		for _, color in config.BoostColors do
			boost.owned[color.Id] = true
		end
		Progression.SetSaved(player, "Paints", paints)
		Progression.SetSaved(player, "Boost", boost)
		return true
	end,
	Witnessed = function(player)
		Police.Witnessed(player)
		return true
	end,
	PoliceConfig = function(_player, key, value)
		local policeConfig = (require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config")) :: any).Police
		local old = policeConfig[key]
		if value ~= nil then
			policeConfig[key] = value
		end
		return old
	end,
	Quest = function(player, what, ...)
		return QuestServer.Dev(player, what, ...)
	end,
	-- Max stars and skip the wait: the alien saucer arrives on the next tick.
	Ufo = function(player)
		Police.SetStars(player, math.huge)
		Escalation.SkipToInvasion(player)
		return Police.GetStars(player)
	end,
}

hook.OnInvoke = function(command: string, player: Player, ...: any)
	local fn = commands[command]
	if not fn then
		error(`AbdurDevHook: unknown command {command}`)
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		error("AbdurDevHook: second argument must be a Player")
	end
	return fn(player, ...)
end

hook.Parent = ServerStorage
