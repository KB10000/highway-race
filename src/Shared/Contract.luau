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

Contract.Version = 3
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
}

-- Server-side signals, fired by Nafis's code. Abdur's code listens.
Contract.NearMiss = Signal.new() :: Signal.Signal<Player, Model, number> -- (player, trafficCar, distance in studs)
Contract.Crash = Signal.new() :: Signal.Signal<Player, BasePart> -- (player, the part the car hit)
-- Fired when a player car is moved instantly (the highway loop). Anything
-- tracking that car (police) should shift by `offset` to stay in place relative to it.
Contract.CarTeleported = Signal.new() :: Signal.Signal<Player, Vector3> -- (player, offset)

-- Functions implemented by their owner with Contract.Implement and called by
-- the other side. Calling one before it is implemented warns and does nothing.
export type Implementations = {
	AwardCash: (player: Player, amount: number) -> (), -- Nafis (saves)
	ResetCar: (player: Player) -> (), -- Nafis (car); Abdur calls it on Busted
	SlowCar: (player: Player, speedKeep: number) -> (), -- Nafis (car); Abdur calls it for spike strips
	IsWanted: (player: Player) -> boolean, -- Abdur (police); Nafis's garage asks before swapping cars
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

function Contract.AwardCash(player: Player, amount: number)
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		warn(`Contract.AwardCash ignored invalid amount {amount}`)
		return
	end
	call("AwardCash", player, math.floor(amount))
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
