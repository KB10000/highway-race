--!strict
-- Robux store: game passes (bought once) and developer products (bought again and again).
--
-- Each item stays switched off (hidden in the Store, never sold) while its Id is 0. To switch one
-- on: create it on the Creator Hub (Monetization > Passes / Developer Products), set its Robux
-- price there, and paste its ID number here. Prices shown in game are read live from Roblox, so
-- they only ever change on the Creator Hub.
--
-- Server/Purchases grants everything and saves before confirming; Client/Store is the screen.

export type Pass = {
	Key: string,
	Id: number,
	Name: string,
	Blurb: string,
}

export type Product = {
	Key: string,
	Id: number,
	Name: string,
	Blurb: string,
	Cash: number?, -- in-game cash added
	Box: string?, -- mystery box id (Abdur's Config.MysteryBox.Boxes) a key opens
	Keys: number?, -- how many keys for that box
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BoxTiers = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("BoxTiers"))
local Store = {}

-- Perks. Cash multipliers apply only to cash EARNED by playing (Contract.AwardCash with
-- kind "earned"), never to refunds or purchases. They add up: both passes = x2.5.
Store.DoubleCashBonus = 1.0 -- 2x Cash pass: +100% earned cash
Store.VipCashBonus = 0.5 -- VIP: +50% earned cash
Store.VipDailyMultiplier = 2 -- VIP: daily login reward doubled

Store.Passes = {
	{
		Key = "VIP",
		Id = 2114802457,
		Name = "VIP",
		Blurb = "+50% cash on every run, double daily reward, gold [VIP] chat tag",
	},
	{
		Key = "DoubleCash",
		Id = 2114146489,
		Name = "2x Cash",
		Blurb = "Double the cash you earn from runs, chases and jobs. Forever.",
	},
	-- Skip Spin lives in Abdur's Config (Config.SkipSpinPassId): the store lists it from there.
}

Store.Products = {
	{ Key = "CashSmall", Id = 3741410131, Name = "Cash Stack", Blurb = "+$25,000 cash", Cash = 25000 },
	{ Key = "CashMedium", Id = 3741410265, Name = "Cash Bag", Blurb = "+$150,000 cash", Cash = 150000 },
	{ Key = "CashLarge", Id = 3741410698, Name = "Cash Vault", Blurb = "+$1,000,000 cash", Cash = 1000000 },
	{
		Key = "StreetKey",
		Id = 3741410789,
		Name = "Street Box Key",
		Blurb = "Open a Street Box without spending cash",
		Box = "Standard",
		Keys = 1,
	},
	{
		Key = "MidnightKey",
		Id = 3741410867,
		Name = "Midnight Box Key",
		Blurb = "Open a Midnight Box without spending cash",
		Box = "Premium",
		Keys = 1,
	},
}

-- The boxes panel shows the individual odds and checks eligibility before offering a key.
-- A receipt only adds the key. Opening it is a separate, server-authorized action.
local tierKeys = { "CrownBox", "ZenithBox", "CrownCrate", "ZenithCrate", "CrownCan", "ZenithCan", "NitroTier1", "NitroTier2", "NitroTier3" }
local function usableId(raw: any): number
	if typeof(raw) == "number" and raw > 0 and raw < 2 ^ 53 and raw % 1 == 0 then
		return raw
	end
	return 0
end

local uses: { [number]: number } = {}
for _, product in Store.Products do
	uses[product.Id] = (uses[product.Id] or 0) + 1
end
for _, id in tierKeys do
	local productId = usableId(BoxTiers.Products[id])
	uses[productId] = (uses[productId] or 0) + 1
end
for _, id in tierKeys do
	local productId = usableId(BoxTiers.Products[id])
	if productId > 0 and uses[productId] ~= 1 then
		warn(`[Store] Duplicate product ID for {id}. This key is disabled.`)
		productId = 0
	end
	table.insert(Store.Products :: { Product }, {
		Key = id,
		Id = productId,
		Name = id .. " Key",
		Blurb = "One key. See Boxes for the complete reward odds.",
		Box = id,
		Keys = 1,
	})
end

function Store.ProductById(id: number): Product?
	for _, product in Store.Products :: { Product } do
		if product.Id ~= 0 and product.Id == id then
			return product
		end
	end
	return nil
end

function Store.PassByKey(key: string): Pass?
	for _, pass in Store.Passes :: { Pass } do
		if pass.Key == key then
			return pass
		end
	end
	return nil
end

return Store
