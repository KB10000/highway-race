--!strict
-- The opening for new players (Client/Prologue): a police chase that teaches cutting up, on the
-- real beltway and into the city. The traffic and police in it live on their own client, and
-- nobody else sees their car (Opening/Alone); the server only hands out the loaner car and a free stretch, and takes
-- them back to the menu afterwards. It pays nothing, so there is nothing to cheat for.
-- New players play it on a server of their own and come back to the main game afterwards, for good
-- (Server/PrologueTravel); if they cannot be moved it plays right here, the same.
--   attributes on the player: PrologueOffer (brand new: play it instead of opening the menu),
--   Prologue (in it now), PrologueAt (CFrame of the start), PrologueOver (just finished),
--   Onboarding (a brand new player, until their first real drive is behind them: nothing should
--   open by itself on their screen while it is set), PrologueServer (they are on the opening's own
--   server), PrologueGarage (came back wanting to see every car: the menu opens on the garage).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Contract = require(ReplicatedStorage.Shared.Contract)
local PlayerData = require(script.Parent.PlayerData)
local PrologueRoute = require(script.Parent.PrologueRoute)
local Travel = require(script.Parent.PrologueTravel)

local SPACING = 60 -- studs between two players starting at the same time
local MAX_SECONDS = 20 * 60
if game:GetService("RunService"):IsStudio() and typeof(workspace:GetAttribute("DevPrologueLimit")) == "number" then
	MAX_SECONDS = workspace:GetAttribute("DevPrologueLimit") -- tests
end

local remote = Instance.new("RemoteEvent")
remote.Name = "Nafis_Prologue" -- client -> server: "Start" | "Done" | "Home" (, "garage")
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
	player:SetAttribute("PrologueOwn", nil)
end

-- The loaner does not wait around for the next car: it goes when they do.
local function scrap(player: Player)
	for _, car in CollectionService:GetTagged("LoanerCar") do
		if car:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId then
			car:Destroy()
		end
	end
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
	-- A replay is played in their own car (Server/PlayerCars); the first time it is the golden Zed.
	local data = PlayerData.Get(player)
	local asNew = game:GetService("RunService"):IsStudio() and workspace:GetAttribute("DevNewPlayer") == true -- tests
	local own = not asNew and data ~= nil and data.Settings.SeenTutorial == true and CarConfig.Vehicles[data.SelectedCar] ~= nil and table.find(data.OwnedCars, data.SelectedCar) ~= nil
	player:SetAttribute("PrologueOwn", if own and data then data.SelectedCar else nil)
	player:SetAttribute("Prologue", true)
	player:SetAttribute("InMenu", nil) -- Server/PlayerCars now spawns the loaner at PrologueAt
	task.delay(MAX_SECONDS, function()
		if runOf[player] == run and player.Parent then
			release(player)
			player:SetAttribute("InMenu", true)
			player:LoadCharacter()
			scrap(player)
		end
	end)
end

local function done(player: Player)
	if not slotOf[player] then
		return
	end
	local own = player:GetAttribute("PrologueOwn") ~= nil
	release(player)
	PlayerData.Update(player, function(data)
		data.Settings.SeenTutorial = true
	end)
	player:SetAttribute("PrologueOver", not own or nil) -- the menu opens on the garage: they need a first car
	player:SetAttribute("InMenu", true)
	player:LoadCharacter()
	scrap(player)
end

-- Back to the main game, for good. The car they chose is already in their save.
local function home(player: Player, garage: boolean)
	if Travel.Tutorial and not slotOf[player] then
		Travel.Go(player, "home", if garage then "garage" else "home")
	end
end

remote.OnServerEvent:Connect(function(player: Player, action: any, extra: any)
	local now = os.clock()
	if lastCall[player] and now - lastCall[player] < 1 then
		return
	end
	lastCall[player] = now
	if action == "Start" then
		start(player)
	elseif action == "Done" then
		done(player)
	elseif action == "Home" then
		home(player, extra == "garage")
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
	if Travel.Tutorial then
		player:SetAttribute("PrologueServer", true)
	end
	local data = PlayerData.WaitForData(player)
	local new = data ~= nil and #data.OwnedCars == 0 and not data.Settings.SeenTutorial
	local from = Travel.From(player)
	if not Travel.Tutorial and (from == "home" or from == "garage") then
		-- Back from it. Never a second time, whatever the save says.
		if new then
			PlayerData.Update(player, function(d)
				d.Settings.SeenTutorial = true
			end)
		end
		if from == "garage" then
			player:SetAttribute("PrologueGarage", true)
		end
		task.spawn(onboard, player)
	elseif new then
		local asked = os.clock() -- they are still telling us who drives
		while player.Parent and player:GetAttribute("AskDriver") ~= false and os.clock() - asked < 180 do
			task.wait(0.1)
		end
		if not Travel.Tutorial and Travel.Go(player, "out") then
			return
		end
		task.spawn(onboard, player)
		player:SetAttribute("PrologueOffer", true)
	elseif data and Travel.Tutorial then
		Travel.Go(player, "home") -- nothing for them here
	end
	if Travel.Tutorial and player.Parent then
		-- Whoever could not be taken home at the end is, when they press PLAY.
		player:GetAttributeChangedSignal("InMenu"):Connect(function()
			local d = PlayerData.Get(player)
			if not player:GetAttribute("InMenu") and not slotOf[player] and d and d.Settings.SeenTutorial then
				home(player, false)
			end
		end)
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
