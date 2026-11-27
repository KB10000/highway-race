--!strict
-- Early-access test perks (Nafis 2026-11-27: "only for this testrun"). Players listed here get
-- every car and enough cash to max every mod, paint and kit, in Studio (Team Test) only. Their
-- session is never saved (PlayerData.MarkTestSession), so none of it sticks to their real save.
-- Empty TESTERS (or delete this file) after the test run.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local PlayerData = require(script.Parent.PlayerData)

local TESTERS = {
	pbdmv2005 = true, -- Nafis's friend, early access test run
}
local TEST_CASH = 500_000_000

-- On PlayerData.Loaded, so the perks are in before the car spawns or the garage reads them.
local function grant(player: Player)
	if not RunService:IsStudio() or not TESTERS[string.lower(player.Name)] then
		return
	end
	PlayerData.MarkTestSession(player)
	PlayerData.Update(player, function(d: any)
		local all = {}
		for id in CarConfig.Vehicles do
			table.insert(all, id)
		end
		table.sort(all)
		d.OwnedCars = all
		d.Cash = math.max(tonumber(d.Cash) or 0, TEST_CASH)
		if not CarConfig.Vehicles[d.SelectedCar] then
			d.SelectedCar = "Stallion"
		end
	end)
	player:SetAttribute("NeedsCar", nil)
	player:SetAttribute("TestAccount", true)
	print(`[TestPerks] {player.Name}: every car, ${TEST_CASH}, session not saved`)
end

PlayerData.Loaded:Connect(function(player: Player)
	grant(player)
end)
for _, player in Players:GetPlayers() do
	if PlayerData.Get(player) then
		task.spawn(grant, player)
	end
end
