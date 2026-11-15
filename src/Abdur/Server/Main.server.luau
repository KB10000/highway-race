--!strict
-- Bootstraps Abdur's server systems.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Police = require(script.Parent.Police)
local Scoring = require(script.Parent.Scoring)
local Progression = require(script.Parent.Progression)
local CityDressing = require(script.Parent.CityDressing)
local RunSummary = require(script.Parent.RunSummary)
local MysteryBox = require(script.Parent.MysteryBox)

Scoring.Start()
Police.Start()
Progression.Start() -- after Police and Scoring (listens to their signals)
CityDressing.Start() -- cafes, clubs, benches, bus shelters, food carts for city life
RunSummary.Start() -- end-of-run results card + personal bests
MysteryBox.Start() -- car spins by rarity (after Progression: pity counters live in its save)

-- The live coach (Client/Tutorial) asks for a short 1-star chase to teach escaping. Only
-- when the player isn't wanted already, at most once every 30 s per player.
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local tutorialRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Tutorial) :: RemoteEvent
local lastWanted: { [Player]: number } = {}
tutorialRemote.OnServerEvent:Connect(function(player: Player, action: any)
	if action ~= "Wanted" then
		return
	end
	local now = os.clock()
	if now - (lastWanted[player] or -math.huge) < 30 or Police.GetStars(player) > 0 then
		return
	end
	lastWanted[player] = now
	Police.SetStars(player, 1)
end)
Players.PlayerRemoving:Connect(function(player)
	lastWanted[player] = nil
end)
