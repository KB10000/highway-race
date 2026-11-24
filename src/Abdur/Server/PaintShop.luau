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
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local Progression = require(script.Parent.Progression)
local Police = require(script.Parent.Police)
local eventRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Event) :: RemoteEvent

local crateConfig: BoxMath.BoxConfig = Config.PaintCrates :: any
local remotes = AbdurShared:WaitForChild("Remotes")
local shopRemote = remotes:WaitForChild(Names.Remotes.PaintShop) :: RemoteFunction
local announceRemote = remotes:WaitForChild(Names.Remotes.BoxAnnounce) :: RemoteEvent

local SAVE_KEY = "Paints"
local BOOST_KEY = "Boost"
local PAINTED_PARTS = { Body = true, Roof = true, Mirrors = true }
local APPLY_DELAY = 0.6 -- after Nafis's own paint goes on at spawn
local REEL_LENGTH = 34
local REEL_STOP = 29
local OPEN_COOLDOWN = 1.5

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
local lastOpen: { [Player]: number } = {}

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
	-- Nitro boost colour (any car you drive). Client/BoostFX reads it.
	local boost = Progression.GetSaved(player, BOOST_KEY)
	car:SetAttribute(
		"AbdurBoostColor",
		if boost and typeof(boost.equipped) == "string" then boost.equipped else "Stock"
	)
end

-- Boost colours: { owned = { [id] = true }, equipped = id }. Stock is free and always owned.
local boostById: { [string]: any } = {}
for _, boost in Config.BoostColors do
	boostById[boost.Id] = boost
end

local function boostState(player: Player): { [string]: any }
	local saved = Progression.GetSaved(player, BOOST_KEY) or {}
	local owned = if typeof(saved.owned) == "table" then saved.owned else {}
	owned.Stock = true
	local cashFn = contractFn("GetCash")
	local okCash, cash = false, nil
	if cashFn then
		okCash, cash = pcall(cashFn, player)
	end
	return {
		open = isLive(),
		preview = isPreview(),
		cash = if okCash and typeof(cash) == "number" then cash else nil,
		owned = owned,
		equipped = if typeof(saved.equipped) == "string" then saved.equipped else "Stock",
	}
end

local function boostBuy(player: Player, boostId: any): { [string]: any }
	local boost = if typeof(boostId) == "string" then boostById[boostId] else nil
	if not boost then
		return { ok = false, message = "Unknown colour" }
	end
	local saved = Progression.GetSaved(player, BOOST_KEY)
	if not saved then
		return { ok = false, message = "Still loading, try again" }
	end
	saved.owned = if typeof(saved.owned) == "table" then saved.owned else {}
	if saved.owned[boost.Id] or boost.Price <= 0 then
		return { ok = true, message = "Already yours", state = boostState(player) }
	end
	if not isLive() and not isPreview() then
		return { ok = false, message = "Boost colours open soon", state = boostState(player) }
	end
	if isLive() then
		local spend = contractFn("SpendCash") :: (Player, number) -> boolean
		if spend(player, boost.Price) ~= true then
			return { ok = false, message = "Not enough cash", state = boostState(player) }
		end
	end
	saved.owned[boost.Id] = true
	saved.equipped = boost.Id
	Progression.SetSaved(player, BOOST_KEY, saved)
	local car = Contract.GetPlayerCar(player)
	if car then
		car:SetAttribute("AbdurBoostColor", boost.Id)
	end
	return { ok = true, message = `{boost.Name} nitro unlocked`, state = boostState(player) }
end

local function boostEquip(player: Player, boostId: any): { [string]: any }
	local saved = Progression.GetSaved(player, BOOST_KEY)
	if not saved or typeof(boostId) ~= "string" or not boostById[boostId] then
		return { ok = false, message = "Still loading, try again" }
	end
	local owned = if typeof(saved.owned) == "table" then saved.owned else {}
	if boostId ~= "Stock" and not owned[boostId] then
		return { ok = false, message = "Buy it first" }
	end
	saved.equipped = boostId
	Progression.SetSaved(player, BOOST_KEY, saved)
	local car = Contract.GetPlayerCar(player)
	if car then
		car:SetAttribute("AbdurBoostColor", boostId)
	end
	return { ok = true, message = `{boostById[boostId].Name} nitro on`, state = boostState(player) }
end

local function card(paintId: string, rank: string): Names.BoxCard
	local paint = paintsById[paintId]
	return { carId = paintId, carName = paint and paint.Name or paintId, rank = rank, color = paint and paint.Color }
end

local function state(player: Player): { [string]: any }
	local saved = load(player) or { owned = {}, equipped = {}, pity = {} }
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
	local car = Contract.GetPlayerCar(player)
	local cashFn = contractFn("GetCash")
	local okCash, cash = false, nil
	if cashFn then
		okCash, cash = pcall(cashFn, player)
	end
	return {
		open = isLive(),
		preview = isPreview(),
		cash = if okCash and typeof(cash) == "number" then cash else nil,
		boxes = crates,
		pity = saved.pity,
		pityRules = rules,
		owned = saved.owned,
		equipped = saved.equipped,
		vehicleId = car and car:GetAttribute("VehicleId"),
	}
end

local function reel(crate: BoxMath.Box, win: Names.BoxCard): { Names.BoxCard }
	local strip: { Names.BoxCard } = {}
	for index = 1, REEL_LENGTH do
		if index == REEL_STOP then
			table.insert(strip, win)
		else
			local rank = BoxMath.rollRank(crateConfig, crate, random:NextNumber())
			local id, from = BoxMath.pickCar(crateConfig, pools[crate.Id], rank, random:NextNumber())
			table.insert(strip, if id and from then card(id, from) else win)
		end
	end
	local better = math.min(BoxMath.rankIndex(crateConfig, win.rank) + 1, #crateConfig.Ranks)
	local teaseId, teaseFrom =
		BoxMath.pickCar(crateConfig, pools[crate.Id], crateConfig.Ranks[better].Id, random:NextNumber())
	if teaseId and teaseFrom then
		strip[REEL_STOP + 1] = card(teaseId, teaseFrom)
	end
	return strip
end

type Roll = { win: Names.BoxCard, duplicate: boolean, refund: number, forced: boolean? }

-- Rolls one paint from `crate` (pity counted), gives it (or the duplicate refund) and saves.
-- Nil when the pool was empty. Shared by bought crates and free escape crates.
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
	if not crate or not saved or busy[player] then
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

local function open(player: Player, crateId: any): { [string]: any }
	local crate = if typeof(crateId) == "string" then BoxMath.findBox(crateConfig, crateId) else nil
	if not crate then
		return { ok = false, message = "Pick a crate" }
	end
	local preview = isPreview()
	if not isLive() and not preview then
		return { ok = false, message = "Paint crates open soon", state = state(player) }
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
		local roll = rollAndGrant(player, crate, saved, preview)
		if not roll then
			if not preview then
				Contract.AwardCash(player, crate.Price) -- nothing to give: money back
			end
			result = { ok = false, message = "Crate was empty", state = state(player) }
			return
		end
		local win, duplicate, refund, forced = roll.win, roll.duplicate, roll.refund, roll.forced
		result = {
			ok = true,
			message = if duplicate then `Duplicate: +{refund} cash` else `New paint: {win.carName}!`,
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
		warn(`[PaintShop] open failed for {player.Name}: {err}`)
	end
	return result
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

-- Escaping at high stars unlocks cosmetics once (Config.Police.EscapeUnlocks).
local function grantEscapeUnlocks(player: Player, stars: number)
	local unlock = Config.Police.EscapeUnlocks[math.min(stars, Config.Police.MaxStars)]
	if not unlock then
		return
	end
	local names = {}
	if unlock.Paint and paintsById[unlock.Paint] then
		local saved = load(player)
		if saved and not saved.owned[unlock.Paint] then
			saved.owned[unlock.Paint] = true
			store(player, saved)
			table.insert(names, `{paintsById[unlock.Paint].Name} paint`)
		end
	end
	if unlock.Boost and boostById[unlock.Boost] then
		local boost = Progression.GetSaved(player, BOOST_KEY)
		if boost then
			boost.owned = if typeof(boost.owned) == "table" then boost.owned else {}
			if not boost.owned[unlock.Boost] then
				boost.owned[unlock.Boost] = true
				Progression.SetSaved(player, BOOST_KEY, boost)
				table.insert(names, `{boostById[unlock.Boost].Name} nitro`)
			end
		end
	end
	if #names > 0 then
		eventRemote:FireClient(player, "Unlock", `{stars}-star escape: ` .. table.concat(names, " + "))
	end
end

function PaintShop.Start()
	shopRemote.OnServerInvoke = function(player: Player, action: any, a: any, b: any): any
		if action == "Get" then
			return state(player)
		elseif action == "Open" then
			return open(player, a)
		elseif action == "Equip" then
			return equip(player, a, b)
		elseif action == "BoostGet" then
			return boostState(player)
		elseif action == "BoostBuy" then
			return boostBuy(player, a)
		elseif action == "BoostEquip" then
			return boostEquip(player, a)
		end
		return nil
	end
	-- Equipped paint goes on every time the car spawns.
	CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(function(car)
		task.delay(APPLY_DELAY, function()
			if car:IsA("Model") and car.Parent then
				local owner = Contract.GetCarOwner(car)
				if owner then
					applyEquipped(owner)
				end
			end
		end)
	end)
	Police.OpenEscapeCrate = openEscapeCrate
	Police.ChaseEnded:Connect(function(player, result, stars)
		if result == "Escaped" and typeof(stars) == "number" then
			grantEscapeUnlocks(player, stars)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		lastOpen[player] = nil
	end)
end

return PaintShop
