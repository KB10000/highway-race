--!strict
-- Rare paints (play-test 2026-11-15: "the colour system ... crate boxes you can buy to spin
-- for rare colours"). Paint crates roll a paint by rank with the mystery box rules
-- (Shared/BoxMath: odds, pity), paints are owned per player and saved in the Abdur slot
-- (Progression.GetSaved / SetSaved), and an equipped paint is put on that car whenever it
-- spawns: colour + finish (gloss, matte, metallic, pearl, candy, chrome) on Body / Roof /
-- Mirrors, and the car attribute AbdurPaint so every client runs the animated effects
-- (Client/PaintFX: chameleon, galaxy, glow, void, rainbow).
-- Cash: Contract.SpendCash (Nafis, pending). Until it exists crates say "opening soon";
-- in Studio they run as free test spins (paints ARE granted there, so equipping can be
-- tested).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local BoxMath = require(AbdurShared.BoxMath)
local BoxDraw = require(script.Parent.BoxDraw)
local ChestReroll = require(script.Parent.ChestReroll)
local Config = require(AbdurShared.Config)
local WheelMath = require(AbdurShared.WheelMath)
local Names = require(AbdurShared.Names)
local Progression = require(script.Parent.Progression)
local Police = require(script.Parent.Police)
local NitroShop = require(script.Parent.NitroShop)
local eventRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Event) :: RemoteEvent

local crateConfig: BoxMath.BoxConfig = Config.PaintCrates :: any
local remotes = AbdurShared:WaitForChild("Remotes")
local shopRemote = remotes:WaitForChild(Names.Remotes.PaintShop) :: RemoteFunction
local announceRemote = remotes:WaitForChild(Names.Remotes.BoxAnnounce) :: RemoteEvent

local SAVE_KEY = "Paints"
local PAINTED_PARTS = { Body = true, Roof = true, Mirrors = true }
local APPLY_DELAY = 0.6 -- after Nafis's own paint goes on at spawn

-- Finish -> how the paint catches the light.
local FINISHES: { [string]: { material: Enum.Material, reflectance: number } } = {
	Gloss = { material = Enum.Material.SmoothPlastic, reflectance = 0.1 },
	Matte = { material = Enum.Material.SmoothPlastic, reflectance = 0 },
	Metallic = { material = Enum.Material.SmoothPlastic, reflectance = 0.28 },
	Pearl = { material = Enum.Material.Glass, reflectance = 0.22 },
	Candy = { material = Enum.Material.SmoothPlastic, reflectance = 0.2 },
	Chrome = { material = Enum.Material.SmoothPlastic, reflectance = 0.65 },
}

type Saved = {
	owned: { [string]: boolean },
	equipped: { [string]: string }, -- vehicle id -> paint id
	pity: { [string]: number },
}

local PaintShop = {}

local paintsById: { [string]: any } = {}
-- Each crate rolls from its own pool. Paints with no Crate field drop from the normal
-- crates; a crate that has exclusives (paints with Crate = its id, e.g. the Royal Vault)
-- drops only those, so they can't be had any other way.
local pools: { [string]: { BoxMath.Car } } = {}
for _, paint in Config.Paints do
	paintsById[paint.Id] = paint
end
for _, crate in Config.PaintCrates.Boxes do
	local exclusive: { BoxMath.Car } = {}
	local shared: { BoxMath.Car } = {}
	for _, paint in Config.Paints do
		if paint.Crate == crate.Id then
			table.insert(exclusive, { Id = paint.Id, Rarity = paint.Rank })
		elseif paint.Crate == nil then
			table.insert(shared, { Id = paint.Id, Rarity = paint.Rank })
		end
	end
	pools[crate.Id] = if #exclusive > 0 then exclusive else shared
end

local random = Random.new()
local busy: { [Player]: boolean } = {}

local function contractFn(name: string): ((...any) -> ...any)?
	local fn = (Contract :: any)[name]
	return if typeof(fn) == "function" then fn else nil
end

local function isLive(): boolean
	return contractFn("SpendCash") ~= nil
end

local function isPreview(): boolean
	return not isLive() and RunService:IsStudio()
end

local function load(player: Player): Saved?
	local raw = Progression.GetSaved(player, SAVE_KEY)
	if not raw then
		return nil
	end
	return {
		owned = if typeof(raw.owned) == "table" then raw.owned else {},
		equipped = if typeof(raw.equipped) == "table" then raw.equipped else {},
		pity = if typeof(raw.pity) == "table" then raw.pity else {},
	}
end

local function store(player: Player, saved: Saved)
	Progression.SetSaved(player, SAVE_KEY, saved :: any)
end

local function color3(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- Puts a paint on a car model (server side, so everyone sees it).
local function applyPaint(car: Model, paintId: string?)
	local paint = paintId and paintsById[paintId]
	if not paint then
		car:SetAttribute("AbdurPaint", nil)
		return
	end
	local finish = FINISHES[paint.Finish] or FINISHES.Gloss
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and PAINTED_PARTS[part.Name] then
			part.Color = color3(paint.Color)
			part.Material = finish.material
			part.Reflectance = finish.reflectance
		end
	end
	car:SetAttribute("AbdurPaint", paint.Id)
end

local function applyEquipped(player: Player)
	local car = Contract.GetPlayerCar(player)
	local saved = load(player)
	if not car or not saved then
		return
	end
	local vehicleId = car:GetAttribute("VehicleId")
	if typeof(vehicleId) == "string" and saved.equipped[vehicleId] then
		applyPaint(car, saved.equipped[vehicleId])
	end
end

local function card(paintId: string, rank: string): Names.BoxCard
	local paint = paintsById[paintId]
	return { carId = paintId, carName = paint and paint.Name or paintId, rank = rank, color = paint and paint.Color }
end

local function state(player: Player, alreadyAllowed: boolean?): { [string]: any }
	local restricted = not alreadyAllowed and BoxDraw.restricted(player)
	local original = load(player)
	local saved = original or { owned = {}, equipped = {}, pity = {} }
	local crates = {}
	if not restricted then
		for _, crate in crateConfig.Boxes do
			local paid = BoxDraw.paid(crate)
			local draw = BoxMath.drawTable(crateConfig, crate, pools[crate.Id], saved.owned, saved.pity, paid)
			local function outcome(id: string): string
				local label = paintsById[id].Name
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
	local car = Contract.GetPlayerCar(player)
	local cashFn = contractFn("GetCash")
	local okCash, cash = false, nil
	if cashFn then
		okCash, cash = pcall(cashFn, player)
	end
	return {
		open = not restricted and isLive() and original ~= nil,
		restricted = restricted,
		preview = not restricted and isPreview(),
		cash = if okCash and typeof(cash) == "number" then cash else nil,
		boxes = crates,
		pity = saved.pity,
		pityRules = rules,
		owned = saved.owned,
		equipped = saved.equipped,
		vehicleId = car and car:GetAttribute("VehicleId"),
	}
end

type Roll = { win: Names.BoxCard, duplicate: boolean, refund: number, forced: boolean? }

-- Free police escape reward only. Purchased draws use the exact disclosed ticket table.
local function rollAndGrant(player: Player, crate: BoxMath.Box, saved: Saved, preview: boolean): Roll?
	local rank, forced = BoxMath.rollRank(crateConfig, crate, random:NextNumber(), saved.pity)
	local id, from = BoxMath.pickCar(crateConfig, pools[crate.Id], rank, random:NextNumber())
	if not id or not from then
		return nil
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
		announceRemote:FireAllClients(player.DisplayName, from, `{win.carName} paint`)
	end
	return { win = win, duplicate = duplicate, refund = refund, forced = forced }
end

-- A free crate from a high-star escape (Police.OpenEscapeCrate, Config.ChaseRewards).
local function openEscapeCrate(player: Player, crateId: string): Names.ChaseCrate?
	local crate = BoxMath.findBox(crateConfig, crateId)
	local saved = load(player)
	if not crate or BoxDraw.paid(crate) or not saved or busy[player] then
		return nil
	end
	busy[player] = true
	local ok, roll = pcall(rollAndGrant, player, crate, saved, isPreview())
	busy[player] = nil
	if not ok then
		warn(`[PaintShop] escape crate failed for {player.Name}: {roll}`)
		return nil
	end
	if not roll then
		return nil
	end
	return {
		crateName = crate.Name,
		paintName = roll.win.carName,
		rank = roll.win.rank,
		duplicate = roll.duplicate,
		refund = roll.refund,
	}
end

-- What the reveal screen offers for the prize `id` just won: the same spin again, without that prize.
local function offerReroll(player: Player, crate: BoxMath.Box, id: string, refund: number, pity: BoxMath.Pity): any
	local saved = load(player)
	if not saved then
		return nil
	end
	local rest = ChestReroll.Without(pools[crate.Id], id)
	local draw = BoxMath.drawTable(crateConfig, crate, rest, saved.owned, pity, BoxDraw.paid(crate))
	return ChestReroll.Offer(player, "Paint", crate.Id, id, refund, pity, draw, function(item: string): string
		local label = paintsById[item].Name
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
			offer, why = ChestReroll.Find(player, "Paint", crate.Id)
			if not offer then
				return { ok = false, message = why }
			end
			for _, paintId in saved.equipped do
				if paintId == offer.id then
					return { ok = false, message = "That paint is on a car. Your reroll was kept." }
				end
			end
		end
		local pity = if offer then offer.pity else saved.pity
		local from = if offer then ChestReroll.Without(pools[crate.Id], offer.id) else pools[crate.Id]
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

local function equip(player: Player, vehicleId: any, paintId: any): { [string]: any }
	local saved = load(player)
	if not saved or typeof(vehicleId) ~= "string" then
		return { ok = false, message = "Still loading, try again" }
	end
	-- Only real cars: every id becomes a key in the ~4 KB save.
	if not CarConfig.Vehicles[vehicleId] then
		return { ok = false, message = "Unknown car" }
	end
	if paintId ~= nil and (typeof(paintId) ~= "string" or not saved.owned[paintId]) then
		return { ok = false, message = "You don't own that paint" }
	end
	saved.equipped[vehicleId] = paintId
	store(player, saved)
	local car = Contract.GetPlayerCar(player)
	if car and car:GetAttribute("VehicleId") == vehicleId then
		applyPaint(car, paintId)
		-- A fresh coat while the cops have lost sight of you = a disguise.
		if paintId then
			Police.Disguise(player)
		end
	end
	local paint = paintId and paintsById[paintId]
	return {
		ok = true,
		message = if paint then `{paint.Name} on` else "Back to your garage paint (next spawn)",
		state = state(player),
	}
end

-- Escaping at high stars unlocks paints once (Config.Police.EscapeUnlocks, that star level
-- or any below it). Nitro escape unlocks are Server/NitroShop's.
local function grantEscapeUnlocks(player: Player, stars: number)
	local saved = load(player)
	if not saved then
		return
	end
	local names = {}
	for at = 1, math.min(stars, Config.Police.MaxStars) do
		local unlock = Config.Police.EscapeUnlocks[at]
		if unlock and unlock.Paint and paintsById[unlock.Paint] and not saved.owned[unlock.Paint] then
			saved.owned[unlock.Paint] = true
			table.insert(names, `{paintsById[unlock.Paint].Name} paint`)
		end
	end
	if #names > 0 then
		store(player, saved)
		eventRemote:FireClient(player, "Unlock", `{stars}-star escape: ` .. table.concat(names, " + "))
	end
end

function PaintShop.Start()
	shopRemote.OnServerInvoke = function(player: Player, action: any, a: any, b: any): any
		if action == "Get" then
			return state(player)
		elseif action == "Open" then
			return open(player, a)
		elseif action == "Reroll" then
			return open(player, a, true)
		elseif action == "Equip" then
			return equip(player, a, b)
		end
		local handled, result = NitroShop.Handle(player, action, a)
		return if handled then result else nil
	end
	-- Equipped paint goes on every time the car spawns.
	CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(function(car)
		task.delay(APPLY_DELAY, function()
			if car:IsA("Model") and car.Parent then
				local owner = Contract.GetCarOwner(car)
				if owner then
					applyEquipped(owner)
					NitroShop.ApplyEquipped(owner)
				end
			end
		end)
	end)
	NitroShop.Start()
	Police.OpenEscapeCrate = openEscapeCrate
	Police.ChaseEnded:Connect(function(player, result, stars)
		if result == "Escaped" and typeof(stars) == "number" then
			grantEscapeUnlocks(player, stars)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

-- Daily wheel prize (Server/DailyWheel): a random paint the player doesn't own yet, from
-- the normal crate pool (not the Royal Vault exclusives), mostly Common / Uncommon. Returns
-- its name, or nil if the save hasn't loaded or they own every one.
function PaintShop.GrantRandom(player: Player): string?
	local saved = load(player)
	if not saved then
		return nil
	end
	local items = {}
	for _, paint in Config.Paints do
		if paint.Crate == nil then
			table.insert(items, { Id = paint.Id, Rarity = paint.Rank })
		end
	end
	local id = WheelMath.pickItem(items, saved.owned, random:NextNumber(), random:NextNumber())
	if not id then
		return nil
	end
	saved.owned[id] = true
	store(player, saved)
	return paintsById[id].Name
end

return PaintShop
