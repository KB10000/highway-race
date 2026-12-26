--!strict
-- Chest rerolls, server side (levels and prices: Shared/Rerolls). After every opening the shop calls
-- Offer, which remembers the prize and returns what the reveal screen shows, with the exact odds.
-- The reroll itself runs in the shop's own open function: it takes the old prize back, draws from
-- the same table without that prize, and spends one bought reroll in the same save.
-- The Robux receipt (Nafis's Server/Purchases) only adds the reroll to the player's box keys, so
-- one that arrives late, or after a disconnect, is still there for the next chest of that level.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local BoxMath = require(AbdurShared:WaitForChild("BoxMath"))
local BoxTiers = require(AbdurShared:WaitForChild("BoxTiers"))
local Contract = require(ReplicatedStorage.Shared.Contract)
local Rerolls = require(AbdurShared:WaitForChild("Rerolls"))
local Store = require(ReplicatedStorage.Nafis.Store)
local PlayerData = require(game:GetService("ServerScriptService").Nafis.PlayerData)

-- Purchases grants whatever Store.ProductById finds, so the reroll products join that list here.
for _, level in Rerolls.Levels do
	if level.Product > 0 and not Store.ProductById(level.Product) then
		table.insert(Store.Products :: { any }, {
			Key = level.Id,
			Id = level.Product,
			Name = "Chest Reroll",
			Blurb = "Swap the prize you just won. The chest shows the odds.",
			Box = level.Id,
			Keys = 1,
		})
	end
end

local ChestReroll = {}

export type Offer = {
	kind: string, -- "Car" | "Paint" | "Nitro"
	boxId: string,
	token: string, -- box key id a bought reroll is stored under
	id: string, -- the prize to hand back
	refund: number, -- cash paid instead, when the prize was a duplicate
	pity: BoxMath.Pity, -- the counters before the opening: the reroll is the same spin again
	odds: string, -- the odds the player was shown
}

local offers: { [Player]: Offer } = {}

local function signature(draw: BoxMath.Draw): string
	local parts = {}
	for _, entry in draw.entries do
		table.insert(parts, entry.id .. "=" .. entry.text)
	end
	return table.concat(parts, "|")
end

-- The pool without the prize that is handed back: a reroll never gives the same thing again.
function ChestReroll.Without(pool: { BoxMath.Car }, id: string): { BoxMath.Car }
	local rest = {}
	for _, item in pool do
		if item.Id ~= id then
			table.insert(rest, item)
		end
	end
	return rest
end

-- Remembers the prize just won and returns the reveal screen's offer, or nil when there is none.
-- `draw` = the table the reroll would use, `name` = the text for each of its items.
function ChestReroll.Offer(
	player: Player,
	kind: string,
	boxId: string,
	id: string,
	refund: number,
	pity: BoxMath.Pity,
	draw: BoxMath.Draw,
	name: (string) -> string
): any
	offers[player] = nil
	local level = Rerolls.forChest(boxId, BoxTiers.Prices[boxId])
	if not level or #draw.entries == 0 then
		return nil
	end
	offers[player] = {
		kind = kind,
		boxId = boxId,
		token = level.Id,
		id = id,
		refund = refund,
		pity = table.clone(pity),
		odds = signature(draw),
	}
	local items = {}
	for _, entry in draw.entries do
		table.insert(items, { name = name(entry.id), rank = entry.rank, text = entry.text })
	end
	return {
		boxId = boxId,
		token = level.Id,
		product = level.Product,
		price = level.Price,
		held = Contract.GetBoxKeys(player, level.Id),
		refund = refund,
		items = items,
	}
end

function ChestReroll.Clear(player: Player)
	offers[player] = nil
end

-- The offer to use for a reroll request, or nil and why not. Nothing is spent yet.
function ChestReroll.Find(player: Player, kind: string, boxId: string): (Offer?, string?)
	local offer = offers[player]
	if not offer or offer.kind ~= kind or offer.boxId ~= boxId then
		return nil, "There is no prize to reroll."
	elseif Contract.GetBoxKeys(player, offer.token) < 1 then
		return nil, "Your reroll has not arrived yet. Try again in a moment."
	end
	return offer, nil
end

-- True when the odds are no longer the ones the player agreed to.
function ChestReroll.Changed(offer: Offer, draw: BoxMath.Draw): boolean
	return offer.odds ~= signature(draw)
end

-- Takes the duplicate's cash back. False (and nothing taken) if it is already spent.
function ChestReroll.TakeCash(player: Player, offer: Offer): boolean
	return offer.refund <= 0 or Contract.SpendCash(player, offer.refund) == true
end

function ChestReroll.GiveCash(player: Player, offer: Offer)
	if offer.refund > 0 then
		Contract.AwardCash(player, offer.refund)
	end
end

-- Takes a just-won car out of the garage. False if it is gone, selected or on the road.
function ChestReroll.TakeCar(player: Player, id: string): boolean
	local data = PlayerData.Get(player)
	local car = Contract.GetPlayerCar(player)
	if
		not data
		or data.SelectedCar == id
		or not table.find(data.OwnedCars, id)
		or (car and car:GetAttribute("VehicleId") == id)
	then
		return false
	end
	return PlayerData.Update(player, function(d)
		local at = table.find(d.OwnedCars, id)
		if at then
			table.remove(d.OwnedCars, at)
		end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	offers[player] = nil
end)

return ChestReroll
