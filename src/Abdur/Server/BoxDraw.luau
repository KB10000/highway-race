--!strict
-- Server-only logic shared by car, paint and nitro draws. The client never supplies
-- prices, rarity floors, catalog entries, roll values, key counts or policy state.
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Contract = require(ReplicatedStorage.Shared.Contract)
local BoxMath = require(ReplicatedStorage.Abdur.BoxMath)
local BoxTiers = require(ReplicatedStorage.Abdur.BoxTiers)
local Store = require(ReplicatedStorage.Nafis.Store)
local PlayerData = require(game:GetService("ServerScriptService").Nafis.PlayerData)
local Progression = require(script.Parent.Progression)
local ChestReroll = require(script.Parent.ChestReroll)

local BoxDraw = {}
local active: { [Player]: boolean } = {}
local recent: { [Player]: number } = {}
local random = Random.new()

-- Cash can be obtained through Robux, so the same restriction covers cash cases.
-- Free gameplay drops never pass through the paid opening route.
function BoxDraw.restricted(player: Player): boolean
	if not game:GetService("RunService"):IsStudio() and PlayerData.IsUnsavedSession(player) then
		return true
	end
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	return not ok or typeof(policy) ~= "table" or policy.ArePaidRandomItemsRestricted ~= false
end

function BoxDraw.paid(box: BoxMath.Box): boolean
	-- A zero price must never allow a missing product ID to become a free draw.
	return box.Price <= 0 or BoxTiers.Products[box.Id] ~= nil
end

function BoxDraw.describe(
	player: Player,
	box: BoxMath.Box,
	draw: BoxMath.Draw,
	name: (string) -> string,
	available: boolean
): any
	local paid = BoxDraw.paid(box)
	local product = if paid then Store.ProductById(BoxTiers.Products[box.Id] or 0) else nil
	local items = {}
	for _, outcome in draw.entries do
		table.insert(
			items,
			{ id = outcome.id, name = name(outcome.id), rank = outcome.rank, text = outcome.text, percent = outcome.percent }
		)
	end
	return {
		id = box.Id,
		name = box.Name,
		price = box.Price,
		line = box.Line,
		odds = draw.odds,
		items = items,
		keys = Contract.GetBoxKeys(player, box.Id),
		forced = draw.forced,
		productId = if paid then (if product and product.Box == box.Id then product.Id else 0) else nil,
		soldOut = not available or #items == 0,
	}
end

-- Open calls are serialized across tabs, including policy and durable save yields.
function BoxDraw.run(player: Player, open: () -> any): any
	if active[player] or os.clock() - (recent[player] or -math.huge) < 1.5 then
		return { ok = false, message = "Wait a moment" }
	end
	active[player] = true
	recent[player] = os.clock()
	local ok, result = pcall(function()
		if BoxDraw.restricted(player) or player.Parent ~= Players then
			return { ok = false, message = "Random purchases are unavailable for this account." }
		end
		return open()
	end)
	active[player] = nil
	if not ok then
		warn("[BoxDraw] " .. tostring(result))
		return { ok = false, message = "Unable to complete this opening. Refresh your collection." }
	end
	return result
end

Players.PlayerRemoving:Connect(function(player)
	active[player] = nil
	recent[player] = nil
end)

function BoxDraw.reel(draw: BoxMath.Draw, win: any, card: (string, string) -> any): { any }
	local strip = {}
	for index = 1, 34 do
		local filler = BoxMath.sample(draw, random)
		strip[index] = if filler and index ~= 29 then card(filler.id, filler.rank) else win
	end
	return strip
end

-- Defensive floor repeated at the debit boundary even if the config is edited.
function BoxDraw.canRedeem(player: Player, config: BoxMath.BoxConfig, box: BoxMath.Box, choice: BoxMath.Entry): boolean
	local floor = BoxMath.rankIndex(config, box.Floor or "Legendary")
	return BoxTiers.Products[box.Id] ~= nil
		and floor > 0
		and BoxMath.rankIndex(config, choice.rank) >= floor
		and Contract.GetBoxKeys(player, box.Id) >= 1
end

function BoxDraw.commit(player: Player, id: string): boolean
	local applied, durable = PlayerData.CommitBoxKey(player, id)
	if applied and not durable and not PlayerData.IsUnsavedSession(player) then
		warn("[BoxDraw] Reward and key debit queued for save retry", player.UserId, id)
	end
	return applied
end

-- Both cosmetic systems share the same grant transaction. Stage cloned inventory
-- first so a rejected save cannot mutate the live ownership table by reference.
-- A key pays for any chest (cash chests too: login keys). With `offer` this is a Robux reroll:
-- the old prize goes back and one bought reroll pays.
function BoxDraw.cosmetic(
	player: Player,
	config: BoxMath.BoxConfig,
	box: BoxMath.Box,
	draw: BoxMath.Draw,
	saved: any,
	slot: string,
	preview: boolean,
	card: (string, string) -> any,
	announce: RemoteEvent,
	offer: ChestReroll.Offer?
): any
	local choice = BoxMath.sample(draw, random)
	if not choice then
		return { ok = false, message = "All available rewards collected." }
	end
	local paid = BoxDraw.paid(box)
	local duplicate = saved.owned[choice.id] == true
	local debit: string? = nil -- the box key that pays
	if offer then
		debit = offer.token
		if preview or (paid and duplicate) or (offer.refund <= 0 and not saved.owned[offer.id]) then
			return { ok = false, message = "This prize can no longer be rerolled. Your reroll was kept." }
		elseif not ChestReroll.TakeCash(player, offer) then
			return { ok = false, message = "You already spent the cash from this prize. Your reroll was kept." }
		end
	elseif paid then
		debit = box.Id
		if preview or duplicate or not BoxDraw.canRedeem(player, config, box, choice) then
			return { ok = false, message = "This case requires its own purchased key." }
		end
	elseif not preview and Contract.GetBoxKeys(player, box.Id) > 0 then
		debit = box.Id
	elseif not preview and not Contract.SpendCash(player, box.Price) then
		return { ok = false, message = "Not enough cash" }
	end
	local staged = table.clone(saved)
	staged.owned = table.clone(saved.owned)
	if offer and offer.refund <= 0 then
		staged.owned[offer.id] = nil
	end
	staged.owned[choice.id] = true
	if not paid then
		staged.pity = BoxMath.nextPity(config, if offer then offer.pity else saved.pity, choice.rank, box.Id)
	end
	Progression.SetSaved(player, slot, staged)
	if debit then
		if not Progression.Flush(player) or not BoxDraw.commit(player, debit) then
			Progression.SetSaved(player, slot, saved)
			Progression.Flush(player)
			if offer then
				ChestReroll.GiveCash(player, offer)
				return { ok = false, message = "Inventory save unavailable. Your prize and reroll were kept." }
			end
			return { ok = false, message = "Inventory save unavailable. Your key was kept." }
		end
	end
	local refund = if duplicate then math.floor(box.Price * config.DuplicateRefund + 0.5) else 0
	if refund > 0 and not preview then
		Contract.AwardCash(player, refund)
	end
	local win = card(choice.id, choice.rank)
	local kind = if slot == "Paints" then "paint" else "nitro"
	if BoxMath.isAnnounced(config, choice.rank) then
		announce:FireAllClients(player.DisplayName, choice.rank, win.carName .. " " .. kind)
	end
	return {
		ok = true,
		message = if duplicate
			then "Duplicate: +" .. refund .. " cash"
			else "New " .. kind .. ": " .. win.carName .. "!",
		card = win,
		reel = BoxDraw.reel(draw, win, card),
		stop = 29,
		forced = draw.forced,
		duplicate = duplicate,
		refund = refund,
		preview = preview,
	}
end

return BoxDraw
