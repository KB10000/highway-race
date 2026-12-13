--!strict
-- How the four EXOTIC cars are won (Abdur 2026-12-13): SINGULARITY rank, three ways, each win a
-- random car among the ones the player does not own yet (Shared/ExoticMath.pickExotic).
--   1. Midnight Box: Server/MysteryBox rolls the SINGULARITY slot and calls ExoticDrops.Grant.
--   2. Playtime: every RollEverySeconds of real driving (seated in your own car, moving) earns one
--      roll with WinChance; progress saved in the Abdur slot (Progression "Exotic").
--   3. Singularity Key pass: one guaranteed SINGULARITY car per account, verified server-side with
--      UserOwnsGamePassAsync (never a client receipt). KeyPassId 0 = no pass: disabled.
-- Fail closed: if the cars are not in Nafis's CarConfig yet (hook H1) or the cash/garage contract
-- is missing, Available() is false and nothing rolls; the box hides its SINGULARITY odds.
-- Studio-only test flag: workspace attribute ExoticStudioGrant = true lets Grant work in Studio
-- without the contract (nothing saved).

local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local ExoticConfig = require(AbdurShared.ExoticConfig)
local ExoticMath = require(AbdurShared.ExoticMath)
local Progression = require(script.Parent.Parent.Progression)

local ExoticDrops = {}

local random = Random.new()
local SAVE_KEY = "Exotic"

local function carConfig(): any
	local nafis = ReplicatedStorage:FindFirstChild("Nafis")
	local mod = nafis and nafis:FindFirstChild("CarConfig")
	if not mod then
		return nil
	end
	local ok, cfg = pcall(require, mod)
	return if ok then cfg else nil
end

local function studioGrant(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("ExoticStudioGrant") == true
end

local function contractFn(name: string): ((...any) -> ...any)?
	local fn = (Contract :: any)[name]
	return if typeof(fn) == "function" then fn else nil
end

-- True only when every EXOTIC id is a real vehicle and the garage contract exists.
function ExoticDrops.Available(): boolean
	if studioGrant() then
		return true
	end
	local cfg = carConfig()
	if not cfg or not cfg.Vehicles or not contractFn("GrantCar") or not contractFn("OwnsCar") then
		return false
	end
	for _, id in ExoticConfig.Ids do
		if cfg.Vehicles[id] == nil then
			return false
		end
	end
	return true
end

local function owned(player: Player): { [string]: boolean }
	local set = {}
	local owns = contractFn("OwnsCar")
	for _, id in ExoticConfig.Ids do
		set[id] = owns ~= nil and owns(player, id) == true
	end
	return set
end

-- Display odds for this player (shown on the box screen and the pass card before paying).
function ExoticDrops.Odds(player: Player): { [string]: number }
	return ExoticMath.exoticOdds(ExoticConfig.Ids, owned(player))
end

export type Win = { ok: boolean, carId: string?, carName: string?, duplicate: boolean, cash: number, message: string }

-- Paid random items (the Key pass) must follow PolicyService. Fails closed: unknown = restricted.
function ExoticDrops.PaidRandomRestricted(player: Player): boolean
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	return not ok or typeof(info) ~= "table" or info.ArePaidRandomItemsRestricted ~= false
end

-- Give one SINGULARITY win: a random unowned EXOTIC car, or DuplicateCash if all are owned.
-- pick = a car id chosen by the player (the compliant path where paid random items are restricted).
function ExoticDrops.Grant(player: Player, source: string, pick: string?): Win
	if not ExoticDrops.Available() then
		return { ok = false, duplicate = false, cash = 0, message = "SINGULARITY cars are not available yet" }
	end
	local have = owned(player)
	local id = if pick
			and table.find(ExoticConfig.Ids, pick)
			and not have[pick]
		then pick
		else ExoticMath.pickExotic(ExoticConfig.Ids, have, random:NextNumber())
	if not id then
		local cash = ExoticConfig.Drops.DuplicateCash
		Contract.AwardCash(player, cash)
		return { ok = true, duplicate = true, cash = cash, message = `All four owned: +{cash} cash` }
	end
	local name = ExoticConfig.DisplayNames[id] or id
	if studioGrant() and not contractFn("GrantCar") then
		return {
			ok = true,
			carId = id,
			carName = name,
			duplicate = false,
			cash = 0,
			message = `(Studio) You won the {name}!`,
		}
	end
	local grant = contractFn("GrantCar") :: (Player, string, string) -> boolean
	if grant(player, id, source) ~= true then
		return { ok = false, duplicate = false, cash = 0, message = "Couldn't add the car" }
	end
	return { ok = true, carId = id, carName = name, duplicate = false, cash = 0, message = `You won the {name}!` }
end

local function announce(player: Player, win: Win)
	local remotes = AbdurShared:FindFirstChild("Remotes")
	local ev = remotes and remotes:FindFirstChild("Abdur_BoxAnnounce")
	if ev and ev:IsA("RemoteEvent") and win.carName then
		ev:FireAllClients(player.DisplayName, ExoticConfig.Rank, win.carName)
	end
end

-- ---------------------------------------------------------------- playtime
local function driving(player: Player): boolean
	local minSpeed = ExoticConfig.Drops.Playtime.MinSpeedMph * ExoticConfig.MPH
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if car:IsA("Model") and car:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId then
			local seat = car:FindFirstChildOfClass("VehicleSeat")
			local occ = seat and seat.Occupant
			local body = car.PrimaryPart
			return occ ~= nil
				and occ.Parent == player.Character
				and body ~= nil
				and body.AssemblyLinearVelocity.Magnitude >= minSpeed
		end
	end
	return false
end

local function playtimeTick(dt: number)
	local cfg = ExoticConfig.Drops.Playtime
	for _, player in Players:GetPlayers() do
		local saved = Progression.GetSaved(player, SAVE_KEY)
		if not saved then
			continue -- still loading
		end
		local qualifies = driving(player)
		if not qualifies then
			continue
		end
		local seconds, rolls =
			ExoticMath.accruePlaytime(tonumber(saved.DriveSeconds) or 0, dt, true, cfg.RollEverySeconds)
		saved.DriveSeconds = seconds
		Progression.SetSaved(player, SAVE_KEY, saved)
		for _ = 1, rolls do
			if ExoticDrops.Available() and random:NextNumber() < cfg.WinChance then
				local win = ExoticDrops.Grant(player, "Playtime")
				if win.ok then
					announce(player, win)
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- Singularity Key pass
local function checkKey(player: Player)
	local passId = ExoticConfig.Drops.KeyPassId
	if passId == 0 or not ExoticDrops.Available() then
		return
	end
	local saved = Progression.GetSaved(player, SAVE_KEY)
	if not saved or saved.KeyRedeemed == true then
		return
	end
	local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
	if not ok or has ~= true then
		return -- fail closed: no grant on a service error; checked again next join / purchase
	end
	saved.KeyRedeemed = true -- mark first so a retry can't double-grant
	Progression.SetSaved(player, SAVE_KEY, saved)
	-- Where paid random items are restricted the Key is not random: it gives the first car of the
	-- four the player does not own (shown on the pass card there instead of the odds).
	local pick = nil
	if ExoticDrops.PaidRandomRestricted(player) then
		local have = owned(player)
		for _, id in ExoticConfig.Ids do
			if not have[id] then
				pick = id
				break
			end
		end
	end
	local win = ExoticDrops.Grant(player, "SingularityKey", pick)
	if win.ok then
		announce(player, win)
	else
		saved.KeyRedeemed = false -- grant failed: let the next check try again
		Progression.SetSaved(player, SAVE_KEY, saved)
	end
end

-- Public state for the HUD / box screen (no hidden server state).
function ExoticDrops.PublicState(player: Player): { [string]: any }
	local saved = Progression.GetSaved(player, SAVE_KEY) or {}
	return {
		available = ExoticDrops.Available(),
		odds = ExoticDrops.Odds(player),
		driveSeconds = tonumber(saved.DriveSeconds) or 0,
		rollEvery = ExoticConfig.Drops.Playtime.RollEverySeconds,
		winChance = ExoticConfig.Drops.Playtime.WinChance,
		keyPass = ExoticConfig.Drops.KeyPassId ~= 0,
	}
end

function ExoticDrops.Start()
	task.spawn(function()
		local every = ExoticConfig.Drops.Playtime.TickSeconds
		local last = os.clock()
		while true do
			task.wait(every)
			local now = os.clock()
			playtimeTick(now - last)
			last = now
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		task.delay(10, checkKey, player) -- after the save loads
	end)
	for _, p in Players:GetPlayers() do
		task.delay(10, checkKey, p)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == ExoticConfig.Drops.KeyPassId and passId ~= 0 then
			checkKey(player) -- verified again with UserOwnsGamePassAsync, not trusted from the prompt
		end
	end)
end

return ExoticDrops
