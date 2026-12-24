--!strict
-- The opening for new players (Client/Prologue): a police chase that teaches cutting up, on the
-- real beltway and into the city. The traffic and police in it live on their own client, and
-- nobody else sees their car (Opening/Alone); the server only hands out the loaner car and a free stretch, and takes
-- them back to the menu afterwards. It pays nothing, so there is nothing to cheat for.
--   attributes on the player: PrologueOffer (brand new: play it instead of opening the menu),
--   Prologue (in it now), PrologueAt (CFrame of the start), PrologueOver (just finished),
--   Onboarding (a brand new player, until their first real drive is behind them: nothing should
--   open by itself on their screen while it is set).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local PlayerData = require(script.Parent.PlayerData)
local PrologueRoute = require(script.Parent.PrologueRoute)

local SPACING = 60 -- studs between two players starting at the same time
local MAX_SECONDS = 20 * 60
if game:GetService("RunService"):IsStudio() and typeof(workspace:GetAttribute("DevPrologueLimit")) == "number" then
	MAX_SECONDS = workspace:GetAttribute("DevPrologueLimit") -- tests
end

local remote = Instance.new("RemoteEvent")
remote.Name = "Nafis_Prologue" -- client -> server: "Start" | "Done"
remote.Parent = ReplicatedStorage.Nafis:WaitForChild("Remotes")

local slots: { [number]: Player } = {}
local slotOf: { [Player]: number } = {}
local lastCall: { [Player]: number } = {}
local runOf: { [Player]: {} } = {} -- this very run: a replay takes the same slot, and an old timer must not end it

local function release(player: Player)
	local slot = slotOf[player]
	if slot then
		slots[slot] = nil
		slotOf[player] = nil
	end
	runOf[player] = nil
	player:SetAttribute("Prologue", nil)
	player:SetAttribute("PrologueAt", nil)
end

local function start(player: Player)
	-- From the menu only (that is also where a new player starts), never out of a chase.
	if slotOf[player] or not player:GetAttribute("InMenu") or Contract.IsWanted(player) or not PlayerData.Get(player) then
		return
	end
	local slot = 1
	while slots[slot] do
		slot += 1
	end
	local run = {}
	slots[slot], slotOf[player], runOf[player] = player, slot, run
	local at = PrologueRoute.Start - slot * SPACING
	player:SetAttribute("PrologueAt", Contract.Highway.FrameAt(at, 0) * CFrame.new(0, 3, 0))
	task.spawn(function()
		remote:FireClient(player, "Route", PrologueRoute.Get())
	end)
	pcall(function()
		player:RequestStreamAroundAsync(Contract.Highway.Point(PrologueRoute.Start + 300, 0), 4)
	end)
	if runOf[player] ~= run then
		return
	end
	player:SetAttribute("PrologueOffer", nil)
	player:SetAttribute("PrologueOver", nil)
	player:SetAttribute("Prologue", true)
	player:SetAttribute("InMenu", nil) -- Server/PlayerCars now spawns the loaner at PrologueAt
	task.delay(MAX_SECONDS, function()
		if runOf[player] == run and player.Parent then
			release(player)
			player:SetAttribute("InMenu", true)
			player:LoadCharacter()
		end
	end)
end

local function done(player: Player)
	if not slotOf[player] then
		return
	end
	release(player)
	PlayerData.Update(player, function(data)
		data.Settings.SeenTutorial = true
	end)
	player:SetAttribute("PrologueOver", true) -- the menu opens on the garage: they need a first car
	player:SetAttribute("InMenu", true)
	player:LoadCharacter() -- the loaner goes with the old character
end

remote.OnServerEvent:Connect(function(player: Player, action: any)
	local now = os.clock()
	if lastCall[player] and now - lastCall[player] < 1 then
		return
	end
	lastCall[player] = now
	if action == "Start" then
		start(player)
	elseif action == "Done" then
		done(player)
	end
end)

-- Their first drive is over after ten minutes at the wheel of their own car, or when they go back to
-- the menu having driven for a minute.
local FIRST_DRIVE, SHORT_DRIVE = 600, 60
local function onboard(player: Player)
	player:SetAttribute("Onboarding", true)
	local driven = 0
	while player.Parent and driven < FIRST_DRIVE do
		task.wait(1)
		if player:GetAttribute("InMenu") then
			if driven >= SHORT_DRIVE then
				break
			end
		elseif not player:GetAttribute("Prologue") then
			local car = Contract.GetPlayerCar(player) -- (the loaner does not count)
			if car and car.PrimaryPart and car.PrimaryPart.AssemblyLinearVelocity.Magnitude > 15 then
				driven += 1
			end
		end
	end
	player:SetAttribute("Onboarding", nil)
end

local function offer(player: Player)
	local data = PlayerData.WaitForData(player)
	if data and #data.OwnedCars == 0 and not data.Settings.SeenTutorial then
		task.spawn(onboard, player)
		player:SetAttribute("PrologueOffer", true)
	end
	if player.Parent then
		player:SetAttribute("PrologueChecked", true)
	end
end
Players.PlayerAdded:Connect(offer)
for _, player in Players:GetPlayers() do
	task.spawn(offer, player)
end

Players.PlayerRemoving:Connect(function(player)
	release(player)
	lastCall[player] = nil
end)

-- Worked out while nobody is waiting for it (it reads the finished map).
task.delay(25, PrologueRoute.Get)
