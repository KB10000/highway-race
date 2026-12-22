--!strict
-- Daily prize wheel (Abdur 2026-12-18): one free spin per UTC day, shown on the loading
-- screen. Today's wheel (Shared/WheelMath) is mostly cash, plus Street / Midnight Box keys,
-- a paint, a nitro and "+1 SPIN". The server picks the slice and grants it; the client only
-- animates the wheel to the slice it is told.
-- RemoteFunction ReplicatedStorage.Abdur.Remotes.Abdur_DailyWheel:
--   ("Get")  -> { slices, spins, secondsLeft }   (slices = nil until the save has loaded)
--   ("Spin") -> { ok, index, text, spins, secondsLeft } | { ok = false, message }
-- Saved in the Abdur slot (Progression "Wheel"): { day, freeUsed, extra }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Contract = require(ReplicatedStorage.Shared.Contract)
local WheelMath = require(AbdurShared.WheelMath)
local Progression = require(script.Parent.Progression)
local PaintShop = require(script.Parent.PaintShop)
local NitroShop = require(script.Parent.NitroShop)

local SAVE_KEY = "Wheel"
local COOLDOWN = 1.5 -- seconds between spins (the wheel animation is longer anyway)
local FALLBACK_CASH = 10000 -- a paint / nitro prize when the player owns every one

local random = Random.new()
local busy: { [Player]: boolean } = {}
local lastSpin: { [Player]: number } = {}

type Saved = { day: number, freeUsed: boolean, extra: number }

local function load(player: Player): Saved?
	local raw = Progression.GetSaved(player, SAVE_KEY)
	if not raw then
		return nil
	end
	local today = WheelMath.day(os.time())
	local saved: Saved = {
		day = if typeof(raw.day) == "number" then raw.day else -1,
		freeUsed = raw.freeUsed == true,
		extra = if typeof(raw.extra) == "number" then math.max(0, math.floor(raw.extra)) else 0,
	}
	if saved.day ~= today then
		-- New day: a fresh free spin. Won "+1 SPIN"s carry over.
		saved.day = today
		saved.freeUsed = false
	end
	return saved
end

local function spinsOf(saved: Saved): number
	return (if saved.freeUsed then 0 else 1) + saved.extra
end

-- Gives the prize. Returns its text and, for cash, the amount rolled.
local function grant(player: Player, slice: WheelMath.Slice, saved: Saved): (string, number?)
	if slice.kind == "Cash" then
		local amount = WheelMath.rollCash(slice, random:NextNumber())
		Contract.AwardCash(player, amount, "Wheel")
		return `${amount} cash`, amount
	elseif slice.kind == "Spin" then
		saved.extra += 1
		return "One more spin"
	elseif slice.kind == "Key" then
		local box = slice.box or "Standard"
		Contract.GrantBoxKeys(player, box, 1)
		return if box == "Premium" then "A Midnight Box key" else "A Street Box key"
	elseif slice.kind == "Paint" then
		local name = PaintShop.GrantRandom(player)
		if name then
			return `{name} paint`
		end
	elseif slice.kind == "Nitro" then
		local name = NitroShop.GrantRandom(player)
		if name then
			return `{name} nitro`
		end
	end
	Contract.AwardCash(player, FALLBACK_CASH, "Wheel")
	return `${FALLBACK_CASH} cash (you own them all)`
end

local function get(player: Player): { [string]: any }
	local now = os.time()
	local saved = load(player)
	return {
		slices = if saved then WheelMath.layout(WheelMath.day(now)) else nil,
		spins = if saved then spinsOf(saved) else 0,
		secondsLeft = WheelMath.secondsLeft(now),
	}
end

local function spin(player: Player): { [string]: any }
	local now = os.clock()
	if busy[player] or now - (lastSpin[player] or -math.huge) < COOLDOWN then
		return { ok = false, message = "Wait a moment" }
	end
	local saved = load(player)
	if not saved then
		return { ok = false, message = "Still loading, try again" }
	end
	if spinsOf(saved) <= 0 then
		return { ok = false, message = "No spins left today", spins = 0 }
	end
	busy[player] = true
	lastSpin[player] = now
	local result: { [string]: any } = { ok = false, message = "Something went wrong" }
	local ok, err = pcall(function()
		-- Use the spin first (free one before won ones), then roll and grant.
		if not saved.freeUsed then
			saved.freeUsed = true
		else
			saved.extra -= 1
		end
		local slices = WheelMath.layout(saved.day)
		local index = WheelMath.pick(slices, random:NextNumber())
		local text, amount = grant(player, slices[index], saved)
		Progression.SetSaved(player, SAVE_KEY, saved :: any)
		result = {
			ok = true,
			index = index,
			text = text,
			amount = amount,
			spins = spinsOf(saved),
			secondsLeft = WheelMath.secondsLeft(os.time()),
		}
	end)
	busy[player] = nil
	if not ok then
		warn(`[DailyWheel] spin failed for {player.Name}: {err}`)
	end
	return result
end

local remote = Instance.new("RemoteFunction")
remote.Name = "Abdur_DailyWheel"
remote.OnServerInvoke = function(player: Player, action: any): any
	if typeof(action) ~= "string" then
		return nil
	end
	if action == "Get" then
		return get(player)
	elseif action == "Spin" then
		return spin(player)
	end
	return nil
end
remote.Parent = AbdurShared:WaitForChild("Remotes")

Players.PlayerRemoving:Connect(function(player)
	busy[player] = nil
	lastSpin[player] = nil
end)
