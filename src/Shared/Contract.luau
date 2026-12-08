--!strict
-- Shared contract v1 between Nafis's systems (car, traffic, map, saves) and
-- Abdur's systems (police, scoring, HUD). Owned by Nafis: ask for changes in the
-- design doc instead of editing this file.
--
-- Everything here is SERVER-ONLY except the constants, tags, attribute names,
-- Units, Highway and GetPlayerCar. Clients must never be able to award cash.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Signal = require(script.Parent.Signal)
local Units = require(script.Parent.Units)
local Highway = require(script.Parent.Highway)

local Contract = {}

Contract.Version = 7
Contract.Units = Units
Contract.Highway = Highway

-- CollectionService tags.
Contract.Tags = {
	PlayerCar = "PlayerCar", -- the car model a player is driving
	TrafficCar = "TrafficCar", -- AI traffic car models
}

-- Attributes set on tagged car models (by Nafis's car / traffic code).
Contract.Attributes = {
	Speed = "Speed", -- number, studs per second, updated by the server
	OwnerUserId = "OwnerUserId", -- number, on PlayerCar models only
	-- true on any car / prop model that has been wrecked (free crash physics; it no
	-- longer drives). AI that owns the model should stop steering it and let it go.
	Wrecked = "Wrecked",
	-- number (server time) on a PlayerCar whose tyres were blown by spikes.
	TyresBlown = "TyresBlown",
}

-- Server-side signals, fired by Nafis's code. Abdur's code listens.
Contract.NearMiss = Signal.new() :: Signal.Signal<Player, Model, number> -- (player, trafficCar, distance in studs)
Contract.Crash = Signal.new() :: Signal.Signal<Player, BasePart> -- (player, the part the car hit)
-- Fired when a player car is moved instantly (the highway loop). Anything
-- tracking that car (police) should shift by `offset` to stay in place relative to it.
Contract.CarTeleported = Signal.new() :: Signal.Signal<Player, Vector3> -- (player, offset)
-- v5: fired whenever any car explodes (traffic, police, players), with the player
-- whose blast or crash caused it if known. Abdur scores cop takedowns from it.
Contract.CarExploded = Signal.new() :: Signal.Signal<Model, Player?> -- (car model, source player)
-- v5.1: a player's car smashed a roadside prop (lamp post, sign, traffic light...).
Contract.PropSmashed = Signal.new() :: Signal.Signal<Player, Model> -- (player, prop model)
-- v5.1: a player's car landed after more than 0.6 s in the air (ramps, crests).
Contract.CarJumped = Signal.new() :: Signal.Signal<Player, number, number> -- (player, air time s, distance studs)

-- Functions implemented by their owner with Contract.Implement and called by
-- the other side. Calling one before it is implemented warns and does nothing.
export type Implementations = {
	AwardCash: (player: Player, amount: number, kind: string?) -> (), -- Nafis (saves)
	ResetCar: (player: Player) -> (), -- Nafis (car); Abdur calls it on Busted
	SlowCar: (player: Player, speedKeep: number) -> (), -- Nafis (car); Abdur calls it for spike strips
	IsWanted: (player: Player) -> boolean, -- Abdur (police); Nafis's garage asks before swapping cars
	BlowTyres: (player: Player) -> (), -- Nafis (car); Abdur calls it when the player hits spikes
	WreckCar: (model: Model, impact: Vector3) -> (), -- Nafis (crash physics); either side calls it
	-- v5
	Explode: (position: Vector3, radius: number, power: number, source: Player?) -> (), -- Nafis
	AddNitro: (player: Player, amount: number) -> (), -- Nafis (car)
	GetAbdurData: (player: Player) -> { [string]: any }?, -- Nafis (saves)
	SaveAbdurData: (player: Player, data: { [string]: any }) -> boolean, -- Nafis (saves)
	-- v6
	GetCash: (player: Player) -> number, -- Nafis (saves)
	SpendCash: (player: Player, amount: number) -> boolean, -- Nafis (saves)
	OwnsCar: (player: Player, vehicleId: string) -> boolean, -- Nafis (saves)
	GrantCar: (player: Player, vehicleId: string, source: string) -> boolean, -- Nafis (saves)
	-- v7: Robux store
	UseBoxKey: (player: Player, boxId: string) -> boolean, -- Nafis (saves)
	GrantBoxKeys: (player: Player, boxId: string, count: number) -> (), -- Nafis (saves)
	GetBoxKeys: (player: Player, boxId: string) -> number, -- Nafis (saves)
}

local implementations: { [string]: (...any) -> ...any } = {}

local function assertServer(name: string)
	if not RunService:IsServer() then
		error(`Contract.{name} is server-only`, 3)
	end
end

function Contract.Implement(name: string, fn: (...any) -> ...any)
	assertServer("Implement")
	if implementations[name] then
		error(`Contract.{name} is already implemented`, 2)
	end
	implementations[name] = fn
end

local function call(name: string, ...: any)
	assertServer(name)
	local fn = implementations[name]
	if not fn then
		warn(`Contract.{name} called before it was implemented`)
		return
	end
	return fn(...)
end

-- `kind`: pass "earned" for cash the player earned by playing (runs, chases, takedowns, jobs);
-- only that is boosted by the VIP / 2x Cash passes. Refunds, rewards and anything else: leave
-- it out, so a refund is never multiplied.
function Contract.AwardCash(player: Player, amount: number, kind: string?)
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		warn(`Contract.AwardCash ignored invalid amount {amount}`)
		return
	end
	call("AwardCash", player, math.floor(amount), if kind == "earned" then "earned" else nil)
end

function Contract.ResetCar(player: Player)
	call("ResetCar", player)
end

-- Cuts the player's car speed to `speedKeep` (0..1) of its current speed, like
-- a crash but without firing Contract.Crash. For spike strips and similar.
function Contract.SlowCar(player: Player, speedKeep: number)
	if typeof(speedKeep) ~= "number" or speedKeep ~= speedKeep then
		warn(`Contract.SlowCar ignored invalid speedKeep {speedKeep}`)
		return
	end
	call("SlowCar", player, math.clamp(speedKeep, 0, 1))
end

-- Spike strips: the player's tyres burst. Realistic outcome by speed: sparks and
-- rim scraping, a heavy pull and wobble, top speed falling away, and at high speed
-- a spin-out (very high speed: the car can roll). Lasts until the car is reset.
function Contract.BlowTyres(player: Player)
	call("BlowTyres", player)
end

-- Turns a car or roadside prop (traffic, police, roadblock cars, sawhorses) into a
-- free-physics wreck: drive constraints removed, unanchored, flung by `impact`
-- (studs/s, the other car's velocity at the hit) with a tumble that grows with
-- speed. Sets the Wrecked attribute; the wreck is cleaned up after a while.
function Contract.WreckCar(model: Model, impact: Vector3)
	if typeof(model) ~= "Instance" or not model:IsA("Model") or typeof(impact) ~= "Vector3" then
		warn("Contract.WreckCar ignored invalid arguments")
		return
	end
	call("WreckCar", model, impact)
end

-- v5. A blast at `position`: cars within `radius` studs are shoved outward (harder
-- the closer they are; `power` is roughly the shove in studs/s at the centre x 1000)
-- and damaged; AI cars close in are wrecked and may chain-explode; player cars take
-- damage and are knocked about. Safe to call on wrecked or burning cars.
-- `source` = the player who caused it (for scoring), if any.
function Contract.Explode(position: Vector3, radius: number, power: number, source: Player?)
	if
		typeof(position) ~= "Vector3"
		or typeof(radius) ~= "number"
		or radius ~= radius
		or typeof(power) ~= "number"
		or power ~= power
	then
		warn("Contract.Explode ignored invalid arguments")
		return
	end
	call("Explode", position, math.clamp(radius, 1, 200), math.max(power, 0), source)
end

-- v5. Adds to the player's nitro tank (the car's 'Nitro' attribute, 0..1).
function Contract.AddNitro(player: Player, amount: number)
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return
	end
	call("AddNitro", player, math.min(amount, 1))
end

-- v5. Abdur's free-form save table (XP, missions, achievements...), saved with the
-- rest of the player's data. Get returns a copy (nil while loading); Save replaces it
-- and returns false if the data isn't loaded or is too big (~4 KB as JSON).
-- Keep it to strings, numbers, booleans and tables.
function Contract.GetAbdurData(player: Player): { [string]: any }?
	return call("GetAbdurData", player)
end

function Contract.SaveAbdurData(player: Player, data: { [string]: any }): boolean
	if typeof(data) ~= "table" then
		warn("Contract.SaveAbdurData needs a table")
		return false
	end
	return call("SaveAbdurData", player, data) == true
end

-- v6. Cash and cars for Abdur's crates / mystery boxes. GetCash is 0 while the save
-- loads. SpendCash takes `amount` only if the player has it (false otherwise or while
-- loading). GrantCar adds a CarConfig vehicle to the player's garage (false if unknown,
-- already owned or not loaded); `source` is a short label for logs.
function Contract.GetCash(player: Player): number
	return tonumber(call("GetCash", player)) or 0
end

function Contract.SpendCash(player: Player, amount: number): boolean
	if typeof(amount) ~= "number" or amount ~= amount or amount < 0 or amount == math.huge then
		warn(`Contract.SpendCash ignored invalid amount {amount}`)
		return false
	end
	return call("SpendCash", player, math.floor(amount)) == true
end

function Contract.OwnsCar(player: Player, vehicleId: string): boolean
	if typeof(vehicleId) ~= "string" then
		return false
	end
	return call("OwnsCar", player, vehicleId) == true
end

function Contract.GrantCar(player: Player, vehicleId: string, source: string): boolean
	if typeof(vehicleId) ~= "string" then
		return false
	end
	return call("GrantCar", player, vehicleId, tostring(source)) == true
end

-- v7: mystery box keys bought with Robux (Server/Purchases). UseBoxKey takes one key for
-- `boxId` if the player has one (true) - Abdur's MysteryBox tries it before charging cash.
-- GrantBoxKeys gives keys back (a failed open refunds the key, not cash).
function Contract.UseBoxKey(player: Player, boxId: string): boolean
	if typeof(boxId) ~= "string" then
		return false
	end
	return call("UseBoxKey", player, boxId) == true
end

function Contract.GrantBoxKeys(player: Player, boxId: string, count: number)
	if typeof(boxId) ~= "string" or typeof(count) ~= "number" or count < 1 or count ~= count then
		return
	end
	call("GrantBoxKeys", player, boxId, math.floor(count))
end

function Contract.GetBoxKeys(player: Player, boxId: string): number
	if typeof(boxId) ~= "string" then
		return 0
	end
	return tonumber(call("GetBoxKeys", player, boxId)) or 0
end

-- Whether police are chasing the player (1+ stars). Server-only. Until police
-- implement it, every player counts as not wanted.
function Contract.IsWanted(player: Player): boolean
	assertServer("IsWanted")
	local fn = implementations.IsWanted
	return if fn then fn(player) == true else false
end

-- The car model the player is currently driving, or nil. Works on server and client.
function Contract.GetPlayerCar(player: Player): Model?
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if car:IsA("Model") and car:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId then
			return car
		end
	end
	return nil
end

-- The player driving a PlayerCar model, or nil.
function Contract.GetCarOwner(car: Model): Player?
	local userId = car:GetAttribute(Contract.Attributes.OwnerUserId)
	if typeof(userId) ~= "number" then
		return nil
	end
	return Players:GetPlayerByUserId(userId)
end

return Contract
