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

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local BoxMath = require(AbdurShared.BoxMath)
local BoxDraw = require(script.Parent.BoxDraw)
local ChestReroll = require(script.Parent.ChestReroll)
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local Progression = require(script.Parent.Progression)
local ExoticDrops = require(script.Parent.Exotic.ExoticDrops)
local ExoticConfig = require(AbdurShared.ExoticConfig)

local boxConfig: BoxMath.BoxConfig = Config.MysteryBox :: any

local remotes = AbdurShared:WaitForChild("Remotes")
local boxRemote = remotes:WaitForChild(Names.Remotes.MysteryBox) :: RemoteFunction
local announceRemote = remotes:WaitForChild(Names.Remotes.BoxAnnounce) :: RemoteEvent

-- Until CarConfig has Rarity per car, the tier stands in for it.
local TIER_RARITY: { string } = Config.MysteryBox.TierRarity

local MysteryBox = {}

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

-- Saved pity counters. Before 2026-12-22 the super and hyper cars were called Epic and Legendary;
-- a save with those names keeps its progress under the new ones.
local function pityOf(player: Player): BoxMath.Pity?
	local pity = Progression.GetBoxPity(player)
	if pity and pity.Epic and not pity.Mythic then
		pity.Mythic = pity.Legendary or 0
		pity.Legendary = pity.Epic
		pity.Epic = nil
	end
	return pity
end

local ALL_EXOTICS = "__ExoticCash"
local function carName(id: string): string
	if id == ALL_EXOTICS then
		return tostring(ExoticConfig.Drops.DuplicateCash) .. " cash"
	end
	local vehicle = CarConfig.Vehicles[id]
	return ExoticConfig.DisplayNames[id] or (if vehicle then vehicle.DisplayName else id)
end

local function card(id: string, rank: string): Names.BoxCard
	return { carId = id, carName = carName(id), rank = rank }
end

-- Special cars intentionally bypass the normal tier fallback. When all four
-- are already owned, only the original cash cases retain the duplicate payout.
local function poolFor(player: Player): ({ BoxMath.Car }, { [string]: boolean }, boolean)
	local pool: { BoxMath.Car } = {}
	local owned: { [string]: boolean } = {}
	for id, vehicle in CarConfig.Vehicles do
		if (vehicle :: any).NotInBox ~= true and not table.find(ExoticConfig.Ids, id) then
			table.insert(pool, { Id = id, Rarity = rarityOf(vehicle) })
			owned[id] = Contract.OwnsCar(player, id)
		end
	end
	local exoticLive = ExoticDrops.Available()
	if exoticLive then
		local available = false
		for _, id in ExoticConfig.Ids do
			if not Contract.OwnsCar(player, id) then
				table.insert(pool, { Id = id, Rarity = ExoticConfig.Rank })
				available = true
			end
		end
		if not available then
			table.insert(pool, { Id = ALL_EXOTICS, Rarity = ExoticConfig.Rank })
		end
	end
	table.sort(pool, function(a, b)
		return a.Id < b.Id
	end)
	return pool, owned, exoticLive
end

local function ticketTable(
	box: BoxMath.Box,
	pool: { BoxMath.Car },
	owned: { [string]: boolean },
	pity: BoxMath.Pity,
	exoticLive: boolean
): BoxMath.Draw
	if BoxDraw.paid(box) then
		local eligible = {}
		for _, item in pool do
			if item.Id ~= ALL_EXOTICS then
				table.insert(eligible, item)
			end
		end
		return BoxMath.drawTable(boxConfig, box, eligible, owned, pity, true, ExoticConfig.Rank)
	end
	if not exoticLive then
		-- Do not consume or force an unavailable class of prize.
		pity = table.clone(pity)
		pity[ExoticConfig.Rank] = nil
	end
	return BoxMath.drawTable(boxConfig, box, pool, owned, pity, false, ExoticConfig.Rank)
end

local function outcomeName(id: string, owned: { [string]: boolean }): string
	local label = carName(id)
	if owned[id] then
		return label .. " (+" .. BoxMath.duplicateRefund(boxConfig, CarConfig.Vehicles[id].Price) .. " cash)"
	end
	return label
end

local function state(player: Player, alreadyAllowed: boolean?): any
	local restricted = not alreadyAllowed and BoxDraw.restricted(player)
	local loaded = pityOf(player)
	local pity = loaded or {}
	local boxes = {}
	local rules = {}
	if not restricted then
		local pool, owned, exoticLive = poolFor(player)
		local function outcome(id: string): string
			return outcomeName(id, owned)
		end
		for _, box in boxConfig.Boxes do
			local draw = ticketTable(box, pool, owned, pity, exoticLive)
			table.insert(boxes, BoxDraw.describe(player, box, draw, outcome, loaded ~= nil))
		end
		for _, rule in boxConfig.Pity do
			if rule.Rank ~= ExoticConfig.Rank or exoticLive then
				table.insert(rules, { rank = rule.Rank, spins = rule.Spins, box = rule.Box })
			end
		end
	end
	return {
		open = not restricted and isLive() and loaded ~= nil,
		preview = not restricted and isPreview(),
		restricted = restricted,
		cash = Contract.GetCash(player),
		boxes = boxes,
		pity = pity,
		pityRules = rules,
	}
end

-- What the reveal screen offers for the car just won: the same spin again, without that car.
-- The special cars are never handed back.
local function offerReroll(
	player: Player,
	box: BoxMath.Box,
	id: string,
	rank: string,
	refund: number,
	pity: BoxMath.Pity
): any
	if rank == ExoticConfig.Rank then
		ChestReroll.Clear(player)
		return nil
	end
	local pool, owned, exoticLive = poolFor(player)
	local draw = ticketTable(box, ChestReroll.Without(pool, id), owned, pity, exoticLive)
	return ChestReroll.Offer(player, "Car", box.Id, id, refund, pity, draw, function(item: string): string
		return outcomeName(item, owned)
	end)
end

-- Opens a box, or with `reroll` swaps the car just won from it (Server/ChestReroll).
local function open(player: Player, boxId: any, reroll: boolean?): any
	local box = if typeof(boxId) == "string" then BoxMath.findBox(boxConfig, boxId) else nil
	if not box then
		return { ok = false, message = "Pick a box" }
	end
	local preview = isPreview()
	if not isLive() and not preview then
		return { ok = false, message = "Cases are unavailable." }
	end
	return BoxDraw.run(player, function()
		local pity = pityOf(player)
		if not pity then
			return { ok = false, message = "Still loading, try again" }
		end
		local pool, owned, exoticLive = poolFor(player)
		local offer: ChestReroll.Offer?, why: string? = nil, nil
		if reroll then
			offer, why = ChestReroll.Find(player, "Car", box.Id)
			if not offer then
				return { ok = false, message = why }
			end
			pity = offer.pity
			pool = ChestReroll.Without(pool, offer.id)
		end
		local draw = ticketTable(box, pool, owned, pity, exoticLive)
		if offer and ChestReroll.Changed(offer, draw) then
			return {
				ok = false,
				message = "The chances changed. Look at them again first.",
				reroll = offerReroll(player, box, offer.id, "", offer.refund, pity),
			}
		end
		local choice = BoxMath.sample(draw, random)
		if not choice then
			return { ok = false, message = "All available rewards collected.", state = state(player, true) }
		end
		local id, rank = choice.id, choice.rank
		local paid = BoxDraw.paid(box)
		local hasKey = not preview and not offer and Contract.GetBoxKeys(player, box.Id) > 0
		local duplicate = owned[id] == true or id == ALL_EXOTICS
		if paid and (preview or duplicate or not (offer or BoxDraw.canRedeem(player, boxConfig, box, choice))) then
			return { ok = false, message = "This case requires its own purchased key.", state = state(player, true) }
		end
		local spend = not preview and not hasKey and not offer
		if spend and (paid or not Contract.SpendCash(player, box.Price)) then
			return { ok = false, message = "Not enough cash", state = state(player, true) }
		end
		if offer then
			-- The old prize goes back first. Nothing yields from here to the debit below.
			if not ChestReroll.TakeCash(player, offer) then
				return { ok = false, message = "You already spent the cash from this prize. Your reroll was kept." }
			elseif offer.refund <= 0 and not ChestReroll.TakeCar(player, offer.id) then
				return { ok = false, message = "You are using that car now. Your reroll was kept." }
			end
		end
		local win = card(id, rank)
		local refund = 0
		if not preview then
			local granted = true
			if rank == ExoticConfig.Rank then
				local result = ExoticDrops.Grant(player, "MysteryBox", id)
				granted = result.ok
				duplicate = result.duplicate
				refund = result.cash
			elseif duplicate then
				refund = BoxMath.duplicateRefund(boxConfig, CarConfig.Vehicles[id].Price)
				Contract.AwardCash(player, refund)
			else
				granted = Contract.GrantCar(player, id, "MysteryBox")
			end
			if not granted then
				if spend then
					Contract.AwardCash(player, box.Price)
				elseif offer then
					ChestReroll.GiveCash(player, offer)
					if offer.refund <= 0 then
						Contract.GrantCar(player, offer.id, "MysteryBox")
					end
				end
				return {
					ok = false,
					message = "Could not grant this car. Nothing was charged.",
					state = state(player, true),
				}
			end
			if not paid then
				Progression.SetBoxPity(player, BoxMath.nextPity(boxConfig, pity, rank, box.Id))
			end
			if offer then
				assert(BoxDraw.commit(player, offer.token), "Reroll state changed during grant")
			elseif hasKey then
				-- The garage and key count share the same PlayerData snapshot.
				-- No yield occurs between validation, GrantCar and the debit.
				assert(BoxDraw.commit(player, box.Id), "Box key state changed during grant")
			end
		end
		if not preview and BoxMath.isAnnounced(boxConfig, rank) then
			announceRemote:FireAllClients(player.DisplayName, rank, win.carName)
		end
		return {
			ok = true,
			message = (if duplicate then "Duplicate: +" .. refund .. " cash" else "You got the " .. win.carName .. "!")
				.. (if hasKey then " (key used)" else ""),
			card = win,
			reel = BoxDraw.reel(draw, win, card),
			stop = 29,
			forced = draw.forced,
			duplicate = duplicate,
			refund = refund,
			preview = preview,
			reroll = if preview then nil else offerReroll(player, box, id, rank, refund, pity),
			state = state(player, true),
		}
	end)
end

function MysteryBox.Start()
	boxRemote.OnServerInvoke = function(player: Player, action: any, boxId: any): any
		if action == "Get" then
			return state(player)
		end
		if action == "Open" then
			return open(player, boxId)
		end
		if action == "Reroll" then
			return open(player, boxId, true)
		end
		return nil
	end
end

return MysteryBox
