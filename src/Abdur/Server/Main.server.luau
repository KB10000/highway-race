--!strict
-- Bootstraps Abdur's server systems.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Police = require(script.Parent.Police)
local Scoring = require(script.Parent.Scoring)
local SpeedCams = require(script.Parent.SpeedCams)
local Progression = require(script.Parent.Progression)
local CityDressing = require(script.Parent.CityDressing)
local FirstDrive = require(script.Parent.FirstDrive)
local RunSummary = require(script.Parent.RunSummary)
local MysteryBox = require(script.Parent.MysteryBox)
local PaintShop = require(script.Parent.PaintShop)
local Abilities = require(script.Parent.Abilities)
local Escalation = require(script.Parent.Escalation)
local EscapeBoard = require(script.Parent.EscapeBoard)
local Hazards = require(script.Parent.Hazards)
local CountrysidePlanter = require(script.Parent.CountrysidePlanter)
local NitroDemolition = require(script.Parent.NitroDemolition)
local NpcRigs = require(script.Parent.NpcRigs)
local DistrictBuilder = require(script.Parent.DistrictBuilder)
local TuneGarages = require(script.Parent.TuneGarages)
local Unstick = require(script.Parent.Unstick)
local TyreRepair = require(script.Parent.TyreRepair)
local CarRepair = require(script.Parent.CarRepair)
local Shield = require(script.Parent.Shield)
local WorldEvents = require(script.Parent.WorldEvents)
local MapRebuild = require(script.Parent.MapRebuild)
local Interiors = require(script.Parent.Interiors)
local JobBoards = require(script.Parent.JobBoards)
local QuestServer = require(script.Parent.Quests.QuestServer)

MapRebuild.Start() -- Abdur's map: freeways, streets, city doors, outskirts (Shared/MapPlan)
Interiors.Start() -- door prompts -> shared furnished rooms
NpcRigs.Start() -- builds the uniformed police / SWAT / army characters in the background
Scoring.Start()
Police.Start()
Progression.Start() -- after Police and Scoring (listens to their signals)
FirstDrive.Start() -- a new player's first goals + the next car, for Nafis's HUD (after Progression)
CityDressing.Start() -- cafes, clubs, benches, bus shelters, food carts for city life
RunSummary.Start() -- end-of-run results card + personal bests
MysteryBox.Start() -- car spins by rarity (after Progression: pity counters live in its save)
PaintShop.Start() -- rare paints from paint crates, put on your cars (after Progression)
Abilities.Start() -- Calamity car abilities: teleport, flight, laser, phase (+ Terrorizer in NitroDemolition)
Escalation.Start() -- 4/6/7-star intros and the alien invasion
EscapeBoard.Start() -- longest-escape leaderboard (all servers)
Hazards.Start() -- oil tankers blow up (with you) when you crash into one
CountrysidePlanter.Start() -- forests + fields round the beltway (Shared/Countryside, same as the map)
NitroDemolition.Start() -- nitro blasts straight through cars (Rocket League style)
Unstick.Start() -- "Stuck? Press R": puts a wedged car back on the nearest lane (after Police)
TyreRepair.Start() -- pay to repair blown tyres from spike strips (Contract.SpendCash)
DistrictBuilder.Start() -- fills MapPlan's blocks: downtown towers, industry, hoods, ghettos, suburbs, farms, fields
TuneGarages.Start() -- GarageTier / GarageName while a car is in a tuning garage (built by DistrictBuilder)
CarRepair.Start() -- REPAIR CAR at the tune shops: the only paid way to undo crash damage
Shield.Start() -- SHIELD button while driving: three hits for cash
WorldEvents.Start() -- supply drops and street races for the whole server
JobBoards.Start() -- the road graph Cash Runs are planned on
QuestServer.Start() -- Quest Board: Cash Runs (Shared/Quests; after JobBoards, uses its road graph)
SpeedCams.Start() -- best speed at twelve spots, saved; pays nothing (after Progression)
-- Map dots (Abdur 2026-11-26: "show other players on the map as dots"): every player's position
-- once a second as player attribute "AbdurMapPos", so Nafis/Client/MapGui can draw players whose
-- character isn't streamed in on your client. Frozen while in a private tuning bay (off the map).
task.spawn(function()
	local Contract = require(ReplicatedStorage.Shared.Contract)
	while true do
		task.wait(1)
		for _, p in Players:GetPlayers() do
			if not p:GetAttribute("TuneBay") then
				local car = Contract.GetPlayerCar(p)
				local root = p.Character and p.Character.PrimaryPart
				p:SetAttribute(
					"AbdurMapPos",
					if car then car:GetPivot().Position elseif root then root.Position else nil
				)
			end
		end
	end
end)
require(script.Parent.ShadowPass).Start() -- after the districts: small / neon / see-through props stop casting shadows

-- The live coach (Client/Tutorial) asks for a short 1-star chase to teach escaping. Only
-- when the player isn't wanted already, at most once every 30 s and twice per session
-- (each escape pays cash/XP, so a spoofed remote must not farm free chases).
local TUTORIAL_CHASES = 2
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local tutorialRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Tutorial) :: RemoteEvent
local lastWanted: { [Player]: number } = {}
local tutorialChases: { [Player]: number } = {}
tutorialRemote.OnServerEvent:Connect(function(player: Player, action: any)
	if action ~= "Wanted" then
		return
	end
	local now = os.clock()
	if now - (lastWanted[player] or -math.huge) < 30 or Police.GetStars(player) > 0 then
		return
	end
	if (tutorialChases[player] or 0) >= TUTORIAL_CHASES then
		return
	end
	lastWanted[player] = now
	tutorialChases[player] = (tutorialChases[player] or 0) + 1
	Police.SetStars(player, 1)
end)
Players.PlayerRemoving:Connect(function(player)
	lastWanted[player] = nil
	tutorialChases[player] = nil
end)

-- Pedestrians live on each client (Client/CityLife), so the client reports when its car
-- knocks one flying, or a shot of theirs hit one. Trust but check: the car must really be there and
-- moving, or a shot must have passed there, and the rate is capped, so a spoofed remote can't farm points.
local Combat = require(script.Parent.Combat)
local Config = require(AbdurShared.Config)
local Contract = require(ReplicatedStorage.Shared.Contract)
local pedHitRemote = AbdurShared.Remotes:WaitForChild(Names.Remotes.PedHit) :: RemoteEvent
local PED_HIT_RANGE = 30 -- studs between the reported spot and the car
local PED_HIT_MIN_SPEED = Contract.Units.MphToStudsPerSecond(12)
local PED_HIT_GAP = 0.35 -- seconds between counted hits
local PED_HITS_PER_MINUTE = 15 -- each hit is worth heat-boosted points + XP, keep spoofing cheap
local pedHits: { [Player]: { last: number, windowStart: number, count: number } } = {}
pedHitRemote.OnServerEvent:Connect(function(player: Player, position: any)
	if typeof(position) ~= "Vector3" or position ~= position then
		return
	end
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	local ranOver = body ~= nil
		and (body.Position - position).Magnitude <= PED_HIT_RANGE
		and body.AssemblyLinearVelocity.Magnitude >= PED_HIT_MIN_SPEED
	if not ranOver and not Combat.NearShot(player, position) then
		return
	end
	local now = os.clock()
	local entry = pedHits[player]
	if not entry or now - entry.windowStart > 60 then
		entry = { last = -math.huge, windowStart = now, count = 0 }
		pedHits[player] = entry
	end
	if now - entry.last < PED_HIT_GAP or entry.count >= PED_HITS_PER_MINUTE then
		return
	end
	entry.last = now
	entry.count += 1
	Scoring.PedestrianHit(player)
	Police.AddHeat(player, Config.Police.HeatPerPedestrian)
	Police.Witnessed(player)
end)
Players.PlayerRemoving:Connect(function(player)
	pedHits[player] = nil
end)
