--!strict
-- First Drive: a new player's four goals (Shared/FirstDriveGoals), each paid once, and the next car
-- to save for. No display here: Nafis draws both from the player attributes AbdurGoals and
-- AbdurNextCar (JSON). Saved in the Abdur slot (Progression "FirstDrive"): { [goal id] = steps }.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Config = require(AbdurShared.Config)
local Contract = require(ReplicatedStorage.Shared.Contract)
local FirstDriveGoals = require(AbdurShared.FirstDriveGoals)
local PlayerData = require(game:GetService("ServerScriptService").Nafis.PlayerData)
local ProgressMath = require(AbdurShared.ProgressMath)
local Police = require(script.Parent.Police)
local Progression = require(script.Parent.Progression)
local Scoring = require(script.Parent.Scoring)

local SAVE_KEY = "FirstDrive"

local FirstDrive = {}

local goalsOf: { [Player]: { [string]: any } } = {} -- only players who still have goals to do

local function show(player: Player, saved: { [string]: any })
	player:SetAttribute("AbdurGoals", HttpService:JSONEncode(FirstDriveGoals.state(saved)))
end

function FirstDrive.Count(player: Player, id: string)
	local saved = goalsOf[player]
	if not saved or player:GetAttribute("Prologue") then
		return -- Nafis's intro pays nothing
	end
	local before = saved[id]
	local finished = FirstDriveGoals.count(saved, id)
	if saved[id] == before then
		return
	end
	Progression.SetSaved(player, SAVE_KEY, saved) -- saved before it pays, so it can't pay twice
	show(player, saved)
	if finished then
		Contract.AwardCash(player, finished.Cash)
		if finished.Key then
			Contract.GrantBoxKeys(player, finished.Key, 1)
		end
		Scoring.ShowPopup(player, "Mission", finished.Cash, { finished.Text })
	end
end

local ranks: { string } = {}
for _, rank in Config.MysteryBox.Ranks do
	table.insert(ranks, rank.Id)
end

local function onData(player: Player, data: any)
	local id = FirstDriveGoals.nextCar(CarConfig.Vehicles, data.OwnedCars)
	local text: string? = nil
	if id then
		local vehicle = CarConfig.Vehicles[id] :: any
		local tiers = Config.MysteryBox.TierRarity
		local rarity = vehicle.Rarity or tiers[math.clamp(vehicle.Tier or 1, 1, #tiers)] -- as Nafis's Garage
		text = HttpService:JSONEncode({
			id = id,
			name = vehicle.DisplayName,
			price = vehicle.Price,
			level = ProgressMath.carLevelNeed(Config.Progress.CarLevelGates, ranks, rarity),
		})
	end
	player:SetAttribute("AbdurNextCar", text)
	if goalsOf[player] and FirstDriveGoals.hasUpgrade(data) then
		FirstDrive.Count(player, "upgrade")
	end
end

local function onPlayer(player: Player)
	local data = PlayerData.WaitForData(player)
	local saved = Progression.GetSaved(player, SAVE_KEY)
	while not saved and player.Parent do
		task.wait(1)
		saved = Progression.GetSaved(player, SAVE_KEY)
	end
	if not data or not saved or not player.Parent then
		return
	end
	if next(saved) == nil then
		-- First time here. Past level 1 is no new player, and a wheel spun before counts as done.
		if (player:GetAttribute("AbdurLevel") or 1) > 1 then
			saved.skip = true
		elseif next(Progression.GetSaved(player, "Wheel") or {}) then
			saved.wheel = 1
		end
		Progression.SetSaved(player, SAVE_KEY, saved)
	end
	if not saved.skip and FirstDriveGoals.state(saved).current then
		goalsOf[player] = saved
		show(player, saved)
	end
	onData(player, data)
end

function FirstDrive.Start()
	PlayerData.Changed:Connect(onData)
	Scoring.NearMissScored:Connect(function(player)
		FirstDrive.Count(player, "near_miss")
	end)
	Police.ChaseEnded:Connect(function(player, result)
		if result == "Escaped" then
			FirstDrive.Count(player, "escape")
		end
	end)
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		goalsOf[player] = nil
	end)
end

return FirstDrive
