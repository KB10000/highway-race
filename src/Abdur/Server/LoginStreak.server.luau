--!strict
-- Login streak key (Abdur 2026-12-25): every 7th day in a row a player logs in, they get one chest
-- key on top of the daily cash. Its kind changes every week (nitro, car box, paint crate, canister)
-- and it is one of three, at 80 / 15 / 5 % (Shared/LoginMath).
-- Nafis's Server/DailyReward still pays the cash and counts its streak up to 7; this keeps its own
-- count, so the week starts again after a key. A day counts when the player joins, as it does there.
-- For the WELCOME BACK screen (Client/LoginBonus), on the Player:
--   LoginRun (number)  days in a row, today included
--   LoginDay (number)  today's UTC day number, set before LoginRun
--   LoginKey (string)  the box id of the key won today, set before LoginRun; missing when none
-- Saved in the Abdur slot (Progression "Login"): { day, run }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Contract = require(ReplicatedStorage.Shared.Contract)
local LoginMath = require(AbdurShared:WaitForChild("LoginMath"))
local Progression = require(script.Parent.Progression)

local SAVE_KEY = "Login"
local PATIENCE = 60 -- seconds to wait for both saves

local random = Random.new()

local function onJoin(player: Player)
	-- DailyRewardAmount is set once Nafis's save has loaded, and DailyStreak is final with it.
	local waited = 0
	local saved = nil
	while player.Parent and waited < PATIENCE do
		saved = if player:GetAttribute("DailyRewardAmount") ~= nil then Progression.GetSaved(player, SAVE_KEY) else nil
		if saved then
			break
		end
		waited += task.wait(0.25)
	end
	if not saved or not player.Parent then
		return
	end
	local today = math.floor(os.time() / 86400)
	local known = player:GetAttribute("DailyStreak")
	local lastDay = if typeof(saved.day) == "number" then saved.day else nil
	local lastRun = if typeof(saved.run) == "number" then saved.run else nil
	local run = LoginMath.run(today, lastDay, lastRun, if typeof(known) == "number" then known else 1)
	if lastDay ~= today then
		-- Saved before the key is handed over, so a day can never pay twice.
		Progression.SetSaved(player, SAVE_KEY, { day = today, run = run })
		if LoginMath.earnsKey(run) then
			local key = LoginMath.pick(LoginMath.weekOf(today).Keys, random:NextNumber())
			Contract.GrantBoxKeys(player, key.Box, 1)
			player:SetAttribute("LoginKey", key.Box)
		end
	end
	player:SetAttribute("LoginDay", today)
	player:SetAttribute("LoginRun", run)
end

Players.PlayerAdded:Connect(onJoin)
for _, player in Players:GetPlayers() do
	task.spawn(onJoin, player)
end
