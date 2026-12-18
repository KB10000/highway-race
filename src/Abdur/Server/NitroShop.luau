--!strict
-- Nitro variants (Config.BoostColors): colours and effects for the boost flame, owned per
-- player and saved in the Abdur slot under "Boost" ({ owned, equipped, pity }; Stock is
-- always owned). Everything is decided here, never on the client:
--   * shop: cheap variants bought with cash (BoostBuy)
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
local REEL_LENGTH = 34
local REEL_STOP = 29
local OPEN_COOLDOWN = 1.5

local crateConfig: BoxMath.BoxConfig = Config.NitroCrates :: any
local variants: { NitroUnlocks.Variant } = Config.BoostColors :: any
local byId: { [string]: any } = {}
for _, variant in Config.BoostColors do
	byId[variant.Id] = variant
end
local pool = NitroUnlocks.cratePool(variants)

type Saved = { owned: { [string]: boolean }, equipped: string, pity: { [string]: number } }

local NitroShop = {}

local random = Random.new()
local busy: { [Player]: boolean } = {}
local lastOpen: { [Player]: number } = {}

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

-- Nil until the save has loaded (a grant before that would be overwritten by the load).
local function load(player: Player): Saved?
	local raw = Progression.GetSaved(player, SAVE_KEY)
	if not raw then
		return nil
	end
	local owned = if typeof(raw.owned) == "table" then raw.owned else {}
	owned.Stock = true
	local equipped = if typeof(raw.equipped) == "string" and byId[raw.equipped] then raw.equipped else "Stock"
	return { owned = owned, equipped = equipped, pity = if typeof(raw.pity) == "table" then raw.pity else {} }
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

local function state(player: Player): { [string]: any }
	local saved = load(player) or { owned = { Stock = true }, equipped = "Stock", pity = {} }
	local cashFn = contractFn("GetCash")
	local okCash, cash = false, nil
	if cashFn then
		okCash, cash = pcall(cashFn, player)
	end
	local crates = {}
	for _, crate in crateConfig.Boxes do
		local odds = {}
		for _, entry in BoxMath.oddsList(crateConfig, crate) do
			table.insert(odds, { rank = entry.rank.Id, text = entry.text })
		end
		table.insert(crates, { id = crate.Id, name = crate.Name, price = crate.Price, odds = odds })
	end
	local rules = {}
	for _, rule in crateConfig.Pity do
		table.insert(rules, { rank = rule.Rank, spins = rule.Spins })
	end
	return {
		open = isLive(),
		preview = isPreview(),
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

local function tell(player: Player, text: string)
	eventRemote:FireClient(player, "Unlock", text)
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

local function card(id: string, rank: string): Names.BoxCard
	local variant = byId[id]
	return { carId = id, carName = variant and variant.Name or id, rank = rank, color = variant and variant.Edge }
end

local function reel(crate: BoxMath.Box, win: Names.BoxCard): { Names.BoxCard }
	local strip: { Names.BoxCard } = {}
	for index = 1, REEL_LENGTH do
		if index == REEL_STOP then
			table.insert(strip, win)
		else
			local rank = BoxMath.rollRank(crateConfig, crate, random:NextNumber())
			local id, from = BoxMath.pickCar(crateConfig, pool, rank, random:NextNumber())
			table.insert(strip, if id and from then card(id, from) else win)
		end
	end
	local better = math.min(BoxMath.rankIndex(crateConfig, win.rank) + 1, #crateConfig.Ranks)
	local teaseId, teaseFrom = BoxMath.pickCar(crateConfig, pool, crateConfig.Ranks[better].Id, random:NextNumber())
	if teaseId and teaseFrom then
		strip[REEL_STOP + 1] = card(teaseId, teaseFrom)
	end
	return strip
end

local function open(player: Player, crateId: any): { [string]: any }
	local crate = if typeof(crateId) == "string" then BoxMath.findBox(crateConfig, crateId) else nil
	if not crate then
		return { ok = false, message = "Pick a canister" }
	end
	local preview = isPreview()
	if not isLive() and not preview then
		return { ok = false, message = "Nitro canisters open soon", state = state(player) }
	end
	local now = os.clock()
	if busy[player] or now - (lastOpen[player] or -math.huge) < OPEN_COOLDOWN then
		return { ok = false, message = "Wait a moment" }
	end
	local saved = load(player)
	if not saved then
		return { ok = false, message = "Still loading, try again" }
	end
	busy[player] = true
	lastOpen[player] = now
	local result: { [string]: any } = { ok = false, message = "Something went wrong" }
	local ok, err = pcall(function()
		if not preview then
			local spend = contractFn("SpendCash") :: (Player, number) -> boolean
			if spend(player, crate.Price) ~= true then
				result = { ok = false, message = "Not enough cash", state = state(player) }
				return
			end
		end
		local rank, forced = BoxMath.rollRank(crateConfig, crate, random:NextNumber(), saved.pity)
		local id, from = BoxMath.pickCar(crateConfig, pool, rank, random:NextNumber())
		if not id or not from then
			if not preview then
				Contract.AwardCash(player, crate.Price) -- nothing to give: money back
			end
			result = { ok = false, message = "Canister was empty", state = state(player) }
			return
		end
		local win = card(id, from)
		local duplicate = saved.owned[id] == true
		local refund = 0
		if duplicate then
			refund = math.floor(crate.Price * crateConfig.DuplicateRefund + 0.5)
			if not preview then
				Contract.AwardCash(player, refund)
			end
		else
			saved.owned[id] = true
		end
		saved.pity = BoxMath.nextPity(crateConfig, saved.pity, rank)
		store(player, saved)
		if BoxMath.isAnnounced(crateConfig, from) then
			announceRemote:FireAllClients(player.DisplayName, from, `{win.carName} nitro`)
		end
		result = {
			ok = true,
			message = if duplicate then `Duplicate: +{refund} cash` else `New nitro: {win.carName}!`,
			card = win,
			reel = reel(crate, win),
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
		warn(`[NitroShop] open failed for {player.Name}: {err}`)
	end
	return result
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
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		lastOpen[player] = nil
	end)
end

-- Daily wheel prize (Server/DailyWheel): a random canister nitro the player doesn't own
-- yet, mostly Common / Uncommon. Returns its name, or nil (save not loaded / owns them all).
function NitroShop.GrantRandom(player: Player): string?
	local saved = load(player)
	if not saved then
		return nil
	end
	local id = WheelMath.pickItem(pool, saved.owned, random:NextNumber(), random:NextNumber())
	if not id then
		return nil
	end
	local names = grant(player, { id })
	return if names and names[1] then names[1] else nil
end

return NitroShop
