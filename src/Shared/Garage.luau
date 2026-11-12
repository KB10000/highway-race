--!strict
-- Client API for the garage (car shop). Part of the shared contract: Nafis's
-- server owns cars, cash and saves; Abdur's UI calls these from the client.
--
--   local Garage = require(ReplicatedStorage.Shared.Garage)
--   local state = Garage.Get()                 -- what to show in the shop
--   local result = Garage.Buy("HotHatch")      -- spends cash, adds to owned
--   local result = Garage.Select("HotHatch")   -- drive it (now, or at next spawn while wanted)
--   local result = Garage.Upgrade("HotHatch", "Engine")  -- next level of Engine/Grip/Armor/Nitro
--   local result = Garage.Paint("HotHatch", 3) -- palette colour (State.Paints[3])
--   Garage.Changed:Connect(function(state) ... end)  -- cash/owned/selected changed
--
-- All calls yield (they ask the server). The server checks everything; the
-- client can't grant itself cars or cash.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Upgrades = { Engine: number, Grip: number, Armor: number, Nitro: number } -- levels 0..MaxUpgradeLevel

export type CarInfo = {
	Id: string,
	DisplayName: string,
	Blurb: string?, -- one line for the card
	Engine: string, -- "Twin-Turbo V6", "V12"...
	Tier: number, -- 1..4
	Price: number,
	MaxSpeedMph: number, -- includes Engine upgrades
	AccelMph: number, -- includes Engine upgrades
	BrakeMph: number,
	Handling: number, -- 0..100, from steering at top speed (+ Grip upgrades)
	Armor: number, -- 0..80, % of crash damage blocked (base + Armor upgrades)
	Owned: boolean,
	Selected: boolean,
	Upgrades: Upgrades,
	UpgradePrices: { Engine: number?, Grip: number?, Armor: number?, Nitro: number? }, -- next level; nil = maxed
	Paint: number, -- palette index, 0 = factory colour
	Stars: number?, -- 1..7 rating (new roster)
	Real: { [string]: any }?, -- stock specs: Hp, Torque (lb-ft), ZeroTo60 (s), TopMph, Drive, EngineName, Induction
}

export type State = {
	Cash: number,
	Selected: string,
	Cars: { CarInfo }, -- sorted by price, cheapest first
	Paints: { Color3 }, -- palette for Garage.Paint (index 1..#Paints)
	PaintPrice: number,
	MaxUpgradeLevel: number,
}

export type Result = {
	Ok: boolean,
	Message: string, -- short, player-facing: "Bought Hot Hatch", "Not enough cash"...
	AppliesNextSpawn: boolean?, -- Select while wanted: the swap happens after the chase
	State: State?,
}

local Garage = {}

local function remotes(): Instance
	return ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Remotes")
end

local function invoke(action: string, vehicleId: string?, extra: any?): any
	local remote = remotes():WaitForChild("Nafis_Garage") :: RemoteFunction
	return remote:InvokeServer(action, vehicleId, extra)
end

function Garage.Get(): State
	return invoke("Get")
end

function Garage.Buy(vehicleId: string): Result
	return invoke("Buy", vehicleId)
end

function Garage.Select(vehicleId: string): Result
	return invoke("Select", vehicleId)
end

-- Buys the next level of `stat` ("Engine" | "Grip" | "Armor" | "Nitro") on an owned
-- car (price: CarInfo.UpgradePrices[stat]). Applies at once if you're driving it.
function Garage.Upgrade(vehicleId: string, stat: string): Result
	return invoke("Upgrade", vehicleId, stat)
end

-- Repaints an owned car with palette colour `index` (State.Paints; 0 = factory colour,
-- free). Costs State.PaintPrice. Applies at once if you're driving it.
function Garage.Paint(vehicleId: string, index: number): Result
	return invoke("Paint", vehicleId, index)
end

-- Fires on the client with the new State whenever cash, owned cars or the
-- selected car change (including cash from escapes).
Garage.Changed = {
	Connect = function(_self, handler: (State) -> ()): RBXScriptConnection
		local event = remotes():WaitForChild("Nafis_GarageChanged") :: RemoteEvent
		return event.OnClientEvent:Connect(handler)
	end,
}

return Garage
