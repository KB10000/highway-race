--!strict
-- Mystery box: pay in-game cash, spin, win a random car by rarity (Common .. CALAMITY).
-- The server rolls (Shared/BoxMath, Lune-tested): odds from Config.MysteryBox, pity
-- counters saved in the Abdur save slot (Progression), duplicates refunded in cash, and
-- Legendary+ pulls announced to the whole server.
--
-- Needs from Nafis's contract (mail 2026-11-15): SpendCash(player, amount) -> boolean,
-- GrantCar(player, carId, source) -> boolean, OwnsCar(player, carId) -> boolean,
-- GetCash(player) -> number, and CarConfig.Vehicles[id].Rarity. Until those exist the
-- box reports "opening soon"; in Studio it runs as a free preview (grants nothing) so the
-- spin screen can be tested.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local BoxMath = require(AbdurShared.BoxMath)
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local Progression = require(script.Parent.Progression)
local ExoticDrops = require(script.Parent.Exotic.ExoticDrops)
local ExoticConfig = require(AbdurShared.ExoticConfig)
local ExoticMath = require(AbdurShared.ExoticMath)

local boxConfig: BoxMath.BoxConfig = Config.MysteryBox :: any

local remotes = AbdurShared:WaitForChild("Remotes")
local boxRemote = remotes:WaitForChild(Names.Remotes.MysteryBox) :: RemoteFunction
local announceRemote = remotes:WaitForChild(Names.Remotes.BoxAnnounce) :: RemoteEvent

local OPEN_COOLDOWN = 1.5 -- seconds between opens per player
local REEL_LENGTH = 34 -- cards on the spin strip
local REEL_STOP = 29 -- the win sits here (the strip keeps going a little past it)
-- Until CarConfig has Rarity per car, the tier stands in for it.
local TIER_RARITY: { string } = Config.MysteryBox.TierRarity

local MysteryBox = {}

local busy: { [Player]: boolean } = {}
local lastOpen: { [Player]: number } = {}
local random = Random.new()

local function contractFn(name: string): ((...any) -> ...any)?
	local fn = (Contract :: any)[name]
	return if typeof(fn) == "function" then fn else nil
end

local function isLive(): boolean
	return contractFn("SpendCash") ~= nil and contractFn("GrantCar") ~= nil
end

local function isPreview(): boolean
	return not isLive() and RunService:IsStudio()
end

local function rarityOf(vehicle: any): string
	local rarity = vehicle.Rarity
	if typeof(rarity) == "string" and BoxMath.rankIndex(boxConfig, rarity) > 0 then
		return rarity
	end
	local tier = math.clamp(typeof(vehicle.Tier) == "number" and vehicle.Tier or 1, 1, #TIER_RARITY)
	return TIER_RARITY[tier]
end

-- Every car the box can give (sorted by id so the pick is stable across servers).
local function carPool(): { BoxMath.Car }
	local cars: { BoxMath.Car } = {}
	for id, vehicle in CarConfig.Vehicles do
		if (vehicle :: any).NotInBox ~= true then
			table.insert(cars, { Id = id, Rarity = rarityOf(vehicle) })
		end
	end
	table.sort(cars, function(a, b)
		return a.Id < b.Id
	end)
	return cars
end

-- The box as it rolls right now: the SINGULARITY slot is only live once the EXOTIC cars exist
-- (ExoticDrops.Available); until then its weight is 0 and the shown odds leave it out.
local function liveBox(box: BoxMath.Box): BoxMath.Box
	if (box.Odds[ExoticConfig.Rank] or 0) > 0 and not ExoticDrops.Available() then
		local copy = table.clone(box)
		copy.Odds = table.clone(box.Odds)
		copy.Odds[ExoticConfig.Rank] = 0
		return copy
	end
	return box
end

local function carName(id: string): string
	local vehicle = CarConfig.Vehicles[id]
	return if vehicle then vehicle.DisplayName else id
end

local function card(id: string, rank: string): Names.BoxCard
	return { carId = id, carName = carName(id), rank = rank }
end

local function cashOf(player: Player): number?
	local getCash = contractFn("GetCash")
	if getCash then
		local ok, cash = pcall(getCash, player)
		if ok and typeof(cash) == "number" then
			return cash
		end
	end
	return nil
end

local function state(player: Player): Names.BoxState
	local boxes = {}
	for _, box in boxConfig.Boxes do
		local odds = {}
		for _, entry in BoxMath.oddsList(boxConfig, liveBox(box)) do
			table.insert(odds, { rank = entry.rank.Id, text = entry.text })
		end
		table.insert(boxes, { id = box.Id, name = box.Name, price = box.Price, odds = odds })
	end
	local rules = {}
	for _, rule in boxConfig.Pity do
		-- the SINGULARITY guarantee bar only shows once the EXOTIC cars are in the game
		if rule.Rank ~= ExoticConfig.Rank or ExoticDrops.Available() then
			table.insert(rules, { rank = rule.Rank, spins = rule.Spins })
		end
	end
	return {
		open = isLive(),
		preview = isPreview(),
		cash = cashOf(player),
		boxes = boxes,
		pity = Progression.GetBoxPity(player) or {},
		pityRules = rules,
	}
end

-- Filler cards for the spin strip: the box's normal odds (no pity), any car of that rank.
local function reel(box: BoxMath.Box, cars: { BoxMath.Car }, win: Names.BoxCard): { Names.BoxCard }
	local strip: { Names.BoxCard } = {}
	for index = 1, REEL_LENGTH do
		if index == REEL_STOP then
			table.insert(strip, win)
		else
			local rank = BoxMath.rollRank(boxConfig, box, random:NextNumber())
			local id, from = BoxMath.pickCar(boxConfig, cars, rank, random:NextNumber())
			if id and from then
				table.insert(strip, card(id, from))
			else
				table.insert(strip, win)
			end
		end
	end
	-- A near miss right after the win sells the stop: the next card is one rank better.
	local better = math.min(BoxMath.rankIndex(boxConfig, win.rank) + 1, #boxConfig.Ranks)
	local teaseRank = boxConfig.Ranks[better].Id
	local teaseId, teaseFrom = BoxMath.pickCar(boxConfig, cars, teaseRank, random:NextNumber())
	if teaseId and teaseFrom and REEL_STOP + 1 <= REEL_LENGTH then
		strip[REEL_STOP + 1] = card(teaseId, teaseFrom)
	end
	return strip
end

local function open(player: Player, boxId: any): Names.BoxResult
	if typeof(boxId) ~= "string" then
		return { ok = false, message = "Pick a box" }
	end
	local found = BoxMath.findBox(boxConfig, boxId)
	if not found then
		return { ok = false, message = "Unknown box" }
	end
	local box = liveBox(found)
	local preview = isPreview()
	if not isLive() and not preview then
		return { ok = false, message = "Mystery boxes open soon", state = state(player) }
	end
	local now = os.clock()
	if busy[player] or now - (lastOpen[player] or -math.huge) < OPEN_COOLDOWN then
		return { ok = false, message = "Wait a moment" }
	end
	local pity = Progression.GetBoxPity(player)
	if not pity then
		return { ok = false, message = "Still loading, try again" }
	end
	busy[player] = true
	lastOpen[player] = now

	local result: Names.BoxResult = { ok = false, message = "Something went wrong" }
	local ok, err = pcall(function()
		-- A mystery box key bought with Robux (Nafis's Contract v7) is used before cash.
		local usedKey = false
		local function refundOpen()
			if usedKey then
				Contract.GrantBoxKeys(player, box.Id, 1)
			else
				Contract.AwardCash(player, box.Price)
			end
		end
		if not preview then
			local useKey = contractFn("UseBoxKey")
			usedKey = useKey ~= nil and useKey(player, box.Id) == true
			if not usedKey then
				local spend = contractFn("SpendCash") :: (Player, number) -> boolean
				if spend(player, box.Price) ~= true then
					result = { ok = false, message = "Not enough cash", state = state(player) }
					return
				end
			end
		end
		local cars = carPool()
		local rank, forced = BoxMath.rollRank(boxConfig, box, random:NextNumber(), pity)
		if rank == ExoticConfig.Rank then
			-- SINGULARITY: a random EXOTIC car the player does not own (ExoticDrops)
			local win: any
			if preview then
				local id = ExoticMath.pickExotic(ExoticConfig.Ids, {}, random:NextNumber()) :: string
				win = { ok = true, carId = id, carName = ExoticConfig.DisplayNames[id], duplicate = false, cash = 0 }
			else
				win = ExoticDrops.Grant(player, "MysteryBox")
				if not win.ok then
					refundOpen() -- money (or key) back
					result = { ok = false, message = `{win.message}, refunded`, state = state(player) }
					return
				end
				Progression.SetBoxPity(player, BoxMath.nextPity(boxConfig, pity, rank, box.Id))
			end
			local exoticCard = { carId = win.carId or "", carName = win.carName or "SINGULARITY", rank = rank }
			announceRemote:FireAllClients(player.DisplayName, rank, exoticCard.carName)
			result = {
				ok = true,
				message = (win.message or `You got the {exoticCard.carName}!`)
					.. (if usedKey then " (key used)" else ""),
				card = exoticCard,
				reel = reel(box, carPool(), exoticCard),
				stop = REEL_STOP,
				forced = forced,
				duplicate = win.duplicate,
				refund = win.cash,
				preview = preview,
				state = state(player),
			}
			return
		end
		local id, from = BoxMath.pickCar(boxConfig, cars, rank, random:NextNumber())
		if not id or not from then
			if not preview then
				refundOpen() -- nothing to give: money (or key) back
			end
			result = { ok = false, message = "No cars in the box yet", state = state(player) }
			return
		end
		local win = card(id, from)
		local duplicate, refund = false, 0
		if not preview then
			local owns = contractFn("OwnsCar")
			duplicate = owns ~= nil and owns(player, id) == true
			if duplicate then
				refund = BoxMath.duplicateRefund(boxConfig, CarConfig.Vehicles[id].Price)
				Contract.AwardCash(player, refund)
			else
				local grant = contractFn("GrantCar") :: (Player, string, string) -> boolean
				if grant(player, id, "MysteryBox") ~= true then
					refundOpen() -- grant failed: money (or key) back
					result = { ok = false, message = "Couldn't add the car, refunded", state = state(player) }
					return
				end
			end
			-- Pity counts the rank actually rolled (a fallback car doesn't cheat the counter).
			Progression.SetBoxPity(player, BoxMath.nextPity(boxConfig, pity, rank, box.Id))
		end
		if BoxMath.isAnnounced(boxConfig, from) then
			announceRemote:FireAllClients(player.DisplayName, from, win.carName)
		end
		result = {
			ok = true,
			message = (if duplicate then `Duplicate: +{refund} cash` else `You got the {win.carName}!`)
				.. (if usedKey then " (key used)" else ""),
			card = win,
			reel = reel(box, cars, win),
			stop = REEL_STOP,
			forced = forced,
			duplicate = duplicate,
			refund = refund,
			preview = preview,
			state = state(player),
		}
	end)
	busy[player] = nil
	if not ok then
		warn(`[MysteryBox] open failed for {player.Name}: {err}`)
		return { ok = false, message = "Something went wrong" }
	end
	return result
end

function MysteryBox.Start()
	boxRemote.OnServerInvoke = function(player: Player, action: any, boxId: any): any
		if action == "Get" then
			return state(player)
		elseif action == "Open" then
			return open(player, boxId)
		end
		return nil
	end
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		lastOpen[player] = nil
	end)
end

return MysteryBox
