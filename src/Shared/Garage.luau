--!strict
-- Client API for the garage (car shop). Part of the shared contract: Nafis's
-- server owns cars, cash and saves; Abdur's UI calls these from the client.
--
--   local Garage = require(ReplicatedStorage.Shared.Garage)
--   local state = Garage.Get()                 -- what to show in the shop
--   local result = Garage.Buy("HotHatch")      -- spends cash, adds to owned
--   local result = Garage.Select("HotHatch")   -- drive it (now, or at next spawn while wanted)
--   Garage.Changed:Connect(function(state) ... end)  -- cash/owned/selected changed
--
-- All calls yield (they ask the server). The server checks everything; the
-- client can't grant itself cars or cash.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type CarInfo = {
	Id: string,
	DisplayName: string,
	Price: number,
	MaxSpeedMph: number,
	AccelMph: number,
	BrakeMph: number,
	Handling: number, -- 0..100, from steering at top speed
	Owned: boolean,
	Selected: boolean,
}

export type State = {
	Cash: number,
	Selected: string,
	Cars: { CarInfo }, -- sorted by price, cheapest first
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

local function invoke(action: string, vehicleId: string?): any
	local remote = remotes():WaitForChild("Nafis_Garage") :: RemoteFunction
	return remote:InvokeServer(action, vehicleId)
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

-- Fires on the client with the new State whenever cash, owned cars or the
-- selected car change (including cash from escapes).
Garage.Changed = {
	Connect = function(_self, handler: (State) -> ()): RBXScriptConnection
		local event = remotes():WaitForChild("Nafis_GarageChanged") :: RemoteEvent
		return event.OnClientEvent:Connect(handler)
	end,
}

return Garage
