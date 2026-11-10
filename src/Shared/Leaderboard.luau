--!strict
-- Client API for the global leaderboard and the daily reward. Part of the
-- shared contract: Nafis's server keeps the data; Abdur's UI shows it.
--
--   local Leaderboard = require(ReplicatedStorage.Shared.Leaderboard)
--   local top = Leaderboard.GetTop()   -- { {Rank, UserId, Name, TotalEarned} }, top 10, refreshed ~every 60 s
--   Leaderboard.DailyReward:Connect(function(reward) ... end) -- {Amount, Streak}, once per day on join
--
-- Daily reward state is also on the Player as attributes DailyRewardAmount
-- (0 if nothing was given this session) and DailyStreak (1..7).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Entry = { Rank: number, UserId: number, Name: string, TotalEarned: number }
export type DailyReward = { Amount: number, Streak: number }

local Leaderboard = {}

local function remotes(): Instance
	return ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Remotes")
end

function Leaderboard.GetTop(): { Entry }
	local remote = remotes():WaitForChild("Nafis_Leaderboard") :: RemoteFunction
	return remote:InvokeServer()
end

Leaderboard.DailyReward = {
	Connect = function(_self, handler: (DailyReward) -> ()): RBXScriptConnection
		local event = remotes():WaitForChild("Nafis_DailyReward") :: RemoteEvent
		return event.OnClientEvent:Connect(handler)
	end,
}

return Leaderboard
