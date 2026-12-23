--!strict
-- Daily login reward. Once per UTC day, on join, the player gets cash. Coming
-- back on consecutive days grows a streak (up to MAX_STREAK days), which raises
-- the reward; missing a day resets it to 1.
--
-- For the HUD (Abdur's UI), the result is put on the Player as attributes:
--   DailyRewardAmount (number, 0 when nothing was given this session)
--   DailyStreak (number)
-- and Nafis_DailyReward (RemoteEvent) fires { Amount, Streak } a moment after it's given.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent.PlayerData)
local Store = require(game:GetService("ReplicatedStorage").Nafis.Store)

local BASE_REWARD = 250
local MAX_STREAK = 7
local SECONDS_PER_DAY = 86400

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local rewardRemote = Instance.new("RemoteEvent")
rewardRemote.Name = "Nafis_DailyReward"
rewardRemote.Parent = remotes

local function today(): number
	return math.floor(os.time() / SECONDS_PER_DAY)
end

local function onLoaded(player: Player)
	-- Wait (briefly) for Server/Purchases to check the VIP pass, so VIPs get their double reward.
	local waited = 0
	while player.Parent and player:GetAttribute("PassesChecked") ~= true and waited < 10 do
		waited += task.wait(0.25)
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local day = today()
	player:SetAttribute("DailyStreak", data.DailyStreak)
	player:SetAttribute("DailyRewardAmount", 0)
	if data.LastDailyDay == day then
		return -- already claimed today
	end

	-- The very first visit is day 1 without a present: they have their starting cash and the opening
	-- ahead of them, and a "WELCOME BACK" card on top of a first car made no sense. Day 2 pays as ever.
	if data.LastDailyDay == 0 and data.TotalEarned == 0 and #data.OwnedCars == 0 then
		PlayerData.Update(player, function(d)
			d.LastDailyDay = day
			d.DailyStreak = 1
		end)
		player:SetAttribute("DailyStreak", 1)
		return
	end

	local streak = if data.LastDailyDay == day - 1 then math.min(data.DailyStreak + 1, MAX_STREAK) else 1
	local amount = BASE_REWARD * streak
	if player:GetAttribute("PassVIP") == true then
		amount *= Store.VipDailyMultiplier -- VIP pass (Server/Purchases)
	end
	PlayerData.Update(player, function(d)
		d.LastDailyDay = day
		d.DailyStreak = streak
		d.Cash += amount
		d.TotalEarned += amount
	end)
	player:SetAttribute("DailyStreak", streak)
	player:SetAttribute("DailyRewardAmount", amount)

	-- Give the client's UI a moment to load before announcing it.
	task.delay(4, function()
		if player.Parent then
			rewardRemote:FireClient(player, { Amount = amount, Streak = streak })
		end
	end)
end

PlayerData.Loaded:Connect(onLoaded)
for _, player in Players:GetPlayers() do
	if PlayerData.Get(player) then
		task.spawn(onLoaded, player)
	end
end
