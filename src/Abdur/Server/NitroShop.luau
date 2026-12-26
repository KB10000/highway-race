--!strict
-- Nitro variants (Config.BoostColors): colours and effects for the boost flame, owned per
-- player and saved in the Abdur slot under "Boost" ({ owned, equipped, pity }; Stock is
-- always owned). Everything is decided here, never on the client:
--   * shop: every variant, bought with cash at its rank's price (BoostBuy, Config.NitroPrices)
--   * nitro canisters: rolled like the paint crates (Shared/BoxMath odds + pity), NitroOpen
--   * levels: reaching Level unlocks it (also on join, for levels reached before)
--   * escapes: escaping at Escape stars or more unlocks it once
--   * chase drops: a rare Drop variant on a 4+ star escape (Config.NitroDrops)
-- The equipped id goes on the car as attribute AbdurBoostColor whenever it spawns or you
-- change it, so every client draws your boost in it (Client/BoostFX).
-- PaintShop's remote carries the Boost* / Nitro* actions here (NitroShop.Handle).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local BoxMath = require(AbdurShared.BoxMath)
local BoxDraw = require(script.Parent.BoxDraw)
local ChestReroll = require(script.Parent.ChestReroll)
local Config = require(AbdurShared.Config)
local WheelMath = require(AbdurShared.WheelMath)
local Names = require(AbdurShared.Names)
local NitroUnlocks = require(AbdurShared.NitroUnlocks)
local Progression = require(script.Parent.Progression)
local Police = require(script.Parent.Police)

local remotes = AbdurShared:WaitForChild("Remotes")
local eventRemote = remotes:WaitForChild(Names.Remotes.Event) :: RemoteEvent
local announceRemote = remotes:WaitForChild(Names.Remotes.BoxAnnounce) :: RemoteEvent

local SAVE_KEY = "Boost"

local crateConfig: BoxMath.BoxConfig = Config.NitroCrates :: any
local variants: { NitroUnlocks.Variant } = Config.BoostColors :: any
local byId: { [string]: any } = {}
for _, variant in Config.BoostColors do
	byId[variant.Id] = variant
end
local pool = NitroUnlocks.cratePool(variants)
local wheelPool = NitroUnlocks.cratePool(variants, 1) -- the daily wheel never gives tier 2 or 3

type Saved = { owned: { [string]: boolean }, equipped: string, pity: { [string]: number } }

local NitroShop = {}

local random = Random.new()

local function contractFn(name: string): ((...any) -> ...any)?
	local fn = (Contract :: any)[name]
	return if typeof(fn) == "function" then fn else nil
end

local function isLive(): boolean
	return contractFn("SpendCash") ~= nil
end

-- Studio without the cash contract: canisters are free test spins (variants ARE granted).
local function isPreview(): boolean
	return not isLive() and RunService:IsStudio()
end

local function tell(player: Player, text: string)
	eventRemote:FireClient(player, "Unlock", text)
end

-- Nil until the save has loaded (a grant before that would be overwritten by the load).
local function load(player: Player): Saved?
	local raw = Progression.GetSaved(player, SAVE_KEY)
	if not raw then
		return nil
	end
	local owned = if typeof(raw.owned) == "table" then raw.owned else {}
	owned.Stock = true
	-- Looks taken out of the game: their replacement, or cash (Config.NitroRetired).
	local equipped, cash, swapped = NitroUnlocks.migrate(
		owned,
		if typeof(raw.equipped) == "string" then raw.equipped else "Stock",
		Config.NitroRetired,
		Config.NitroRefunds
	)
	if not byId[equipped] then
		equipped = "Stock"
	end
	local saved = { owned = owned, equipped = equipped, pity = if typeof(raw.pity) == "table" then raw.pity else {} }
	if next(swapped) then
		Progression.SetSaved(player, SAVE_KEY, saved :: any) -- before the cash: it can only pay once
		if cash > 0 then
			Contract.AwardCash(player, cash)
		end
		local names = {}
		for _, to in swapped do
			if not table.find(names, byId[to].Name) then
				table.insert(names, byId[to].Name)
			end
		end
		table.sort(names)
		local extra = if cash > 0 then ` +${cash} cash` else ""
		tell(player, `New nitro: your old ones are now {table.concat(names, " + ")}{extra}`)
	end
	return saved
end

local function store(player: Player, saved: Saved)
	Progression.SetSaved(player, SAVE_KEY, saved :: any)
end

local function putOnCar(player: Player, id: string)
	local car = Contract.GetPlayerCar(player)
	if car then
		car:SetAttribute("AbdurBoostColor", id)
	end
end

local function card(id: string, rank: string): Names.BoxCard
	local variant = byId[id]
	return { carId = id, carName = variant and variant.Name or id, rank = rank, color = variant and variant.Edge }
end

local function state(player: Player, alreadyAllowed: boolean?): { [string]: any }
	local restricted = not alreadyAllowed and BoxDraw.restricted(player)
	local original = load(player)
	local saved = original or { owned = { Stock = true }, equipped = "Stock", pity = {} }
	local cashFn = contractFn("GetCash")
	local okCash, cash = false, nil
	if cashFn then
		okCash, cash = pcall(cashFn, player)
	end
	local crates = {}
	if not restricted then
		for _, crate in crateConfig.Boxes do
			if crate.Retired and Contract.GetBoxKeys(player, crate.Id) < 1 then
				continue
			end
			local paid = BoxDraw.paid(crate)
			local draw = BoxMath.drawTable(crateConfig, crate, pool, saved.owned, saved.pity, paid)
			local function outcome(id: string): string
				local label = byId[id].Name
				if saved.owned[id] then
					local refund = math.floor(crate.Price * crateConfig.DuplicateRefund + 0.5)
					return label .. " (+" .. refund .. " cash)"
				end
				return label
			end
			table.insert(crates, BoxDraw.describe(player, crate, draw, outcome, original ~= nil))
		end
	end
	local rules = {}
	for _, rule in crateConfig.Pity do
		table.insert(rules, { rank = rule.Rank, spins = rule.Spins })
	end
	return {
		open = not restricted and isLive() and original ~= nil,
		restricted = restricted,
		preview = not restricted and isPreview(),
		cash = if okCash and typeof(cash) == "number" then cash else nil,
		owned = saved.owned,
		equipped = saved.equipped,
		boxes = crates,
		pity = saved.pity,
		pityRules = rules,
	}
end

-- Gives every id in `ids` the player doesn't own yet; returns the names of the new ones.
local function grant(player: Player, ids: { string }): { string }?
	local saved = load(player)
	if not saved then
		return nil
	end
	local names = {}
	for _, id in ids do
		if byId[id] and not saved.owned[id] then
			saved.owned[id] = true
			table.insert(names, byId[id].Name)
		end
	end
	if #names > 0 then
		store(player, saved)
	end
	return names
end

-- Level unlocks (on level up, and on join for levels reached before this existed).
local function grantLevel(player: Player)
	local level = player:GetAttribute("AbdurLevel")
	if typeof(level) ~= "number" then
		return
	end
	local names = grant(player, NitroUnlocks.forLevel(variants, level))
	if names and #names > 0 then
		tell(player, `Level {level}: ` .. table.concat(names, " + ") .. " nitro")
	end
end

local function grantEscape(player: Player, stars: number)
	local names = grant(player, NitroUnlocks.forEscape(variants, stars))
	if names and #names > 0 then
		tell(player, `{stars}-star escape: ` .. table.concat(names, " + ") .. " nitro")
	end
	-- Rare chase drop.
	local saved = load(player)
	local chance = NitroUnlocks.dropChance(Config.NitroDrops.Chance :: any, stars)
	if not saved or chance <= 0 or random:NextNumber() >= chance then
		return
	end
	local id = NitroUnlocks.pickDrop(variants, saved.owned, Config.NitroDrops.Weights :: any, random:NextNumber())
	if not id then
		return
	end
	local dropped = grant(player, { id })
	if dropped and #dropped > 0 then
		local variant = byId[id]
		tell(player, `Chase drop: {variant.Name} nitro!`)
		if BoxMath.isAnnounced(crateConfig, variant.Rank) then
			announceRemote:FireAllClients(player.DisplayName, variant.Rank, `{variant.Name} nitro`)
		end
	end
end

local function buy(player: Player, id: any): { [string]: any }
	local variant = if typeof(id) == "string" then byId[id] else nil
	if not variant then
		return { ok = false, message = "Unknown nitro" }
	end
	local saved = load(player)
	if not saved then
		return { ok = false, message = "Still loading, try again" }
	end
	if saved.owned[variant.Id] then
		return { ok = true, message = "Already yours", state = state(player) }
	end
	if typeof(variant.Price) ~= "number" or variant.Price <= 0 then
		return { ok = false, message = "Not sold in the shop", state = state(player) }
	end
	if not isLive() and not isPreview() then
		return { ok = false, message = "The nitro shop opens soon", state = state(player) }
	end
	if isLive() then
		local spend = contractFn("SpendCash") :: (Player, number) -> boolean
		if spend(player, variant.Price) ~= true then
			return { ok = false, message = "Not enough cash", state = state(player) }
		end
	end
	saved.owned[variant.Id] = true
	saved.equipped = variant.Id
	store(player, saved)
	putOnCar(player, variant.Id)
	return { ok = true, message = `{variant.Name} nitro unlocked`, state = state(player) }
end

local function equip(player: Player, id: any): { [string]: any }
	local saved = load(player)
	if not saved then
		return { ok = false, message = "Still loading, try again" }
	end
	if typeof(id) ~= "string" or not byId[id] then
		return { ok = false, message = "Unknown nitro" }
	end
	if not saved.owned[id] then
		return { ok = false, message = "You don't own that nitro yet" }
	end
	saved.equipped = id
	store(player, saved)
	putOnCar(player, id)
	return { ok = true, message = `{byId[id].Name} nitro on`, state = state(player) }
end

-- What the reveal screen offers for the prize `id` just won: the same spin again, without that prize.
local function offerReroll(player: Player, crate: BoxMath.Box, id: string, refund: number, pity: BoxMath.Pity): any
	local saved = load(player)
	if not saved then
		return nil
	end
	local rest = ChestReroll.Without(pool, id)
	local draw = BoxMath.drawTable(crateConfig, crate, rest, saved.owned, pity, BoxDraw.paid(crate))
	return ChestReroll.Offer(player, "Nitro", crate.Id, id, refund, pity, draw, function(item: string): string
		local label = byId[item].Name
		if saved.owned[item] then
			label ..= " (+" .. math.floor(crate.Price * crateConfig.DuplicateRefund + 0.5) .. " cash)"
		end
		return label
	end)
end

-- Opens a crate, or with `reroll` swaps the prize just won from it (Server/ChestReroll).
local function open(player: Player, crateId: any, reroll: boolean?): { [string]: any }
	local crate = if typeof(crateId) == "string" then BoxMath.findBox(crateConfig, crateId) else nil
	if not crate then
		return { ok = false, message = "Pick a case" }
	end
	if not isLive() and not isPreview() then
		return { ok = false, message = "Cases are unavailable." }
	end
	return BoxDraw.run(player, function()
		local saved = load(player)
		if not saved then
			return { ok = false, message = "Still loading, try again" }
		end
		local offer: ChestReroll.Offer?, why: string? = nil, nil
		if reroll then
			offer, why = ChestReroll.Find(player, "Nitro", crate.Id)
			if not offer then
				return { ok = false, message = why }
			elseif saved.equipped == offer.id then
				return { ok = false, message = "That nitro is on your car. Your reroll was kept." }
			end
		end
		local pity = if offer then offer.pity else saved.pity
		local from = if offer then ChestReroll.Without(pool, offer.id) else pool
		local draw = BoxMath.drawTable(crateConfig, crate, from, saved.owned, pity, BoxDraw.paid(crate))
		if offer and ChestReroll.Changed(offer, draw) then
			return {
				ok = false,
				message = "The chances changed. Look at them again first.",
				reroll = offerReroll(player, crate, offer.id, offer.refund, pity),
			}
		end
		local result: any = BoxDraw.cosmetic(
			player,
			crateConfig,
			crate,
			draw,
			saved,
			SAVE_KEY,
			isPreview(),
			card,
			announceRemote,
			offer
		)
		if result.ok and not result.preview then
			result.reroll = offerReroll(player, crate, result.card.carId, result.refund, pity)
		end
		result.state = state(player, true)
		return result
	end)
end

-- PaintShop's remote hands nitro actions here. Returns (true, result) when it was one.
function NitroShop.Handle(player: Player, action: any, a: any): (boolean, any)
	if action == "BoostGet" or action == "NitroGet" then
		grantLevel(player)
		return true, state(player)
	elseif action == "BoostBuy" then
		return true, buy(player, a)
	elseif action == "BoostEquip" then
		return true, equip(player, a)
	elseif action == "NitroOpen" then
		return true, open(player, a)
	elseif action == "NitroReroll" then
		return true, open(player, a, true)
	end
	return false, nil
end

-- The equipped variant onto the player's car (PaintShop calls this when the car spawns).
function NitroShop.ApplyEquipped(player: Player)
	local saved = load(player)
	putOnCar(player, if saved then saved.equipped else "Stock")
	grantLevel(player)
end

function NitroShop.Start()
	local function watch(player: Player)
		player:GetAttributeChangedSignal("AbdurLevel"):Connect(function()
			grantLevel(player)
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Police.ChaseEnded:Connect(function(player, result, stars)
		if result == "Escaped" and typeof(stars) == "number" then
			grantEscape(player, math.min(stars, Config.Police.MaxStars))
		end
	end)
end

-- Daily wheel prize (Server/DailyWheel): a random canister nitro the player doesn't own
-- yet, tier 1 only and mostly Common / Uncommon. Returns its name, or nil (save not loaded / owns them all).
function NitroShop.GrantRandom(player: Player): string?
	local saved = load(player)
	if not saved then
		return nil
	end
	local id = WheelMath.pickItem(wheelPool, saved.owned, random:NextNumber(), random:NextNumber())
	if not id then
		return nil
	end
	local names = grant(player, { id })
	return if names and names[1] then names[1] else nil
end

return NitroShop
