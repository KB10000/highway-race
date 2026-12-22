--!strict
-- Client API for saved player settings (part of the shared contract).
-- Nafis's server stores them in the player's save; Abdur's settings menu reads
-- and writes them.
--
--   local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
--   local s = PlayerSettings.Get()         -- nil while the save is still loading
--   s = PlayerSettings.Set({ Engine = 0.5, CameraMode = "FirstPerson" }) -- returns what was saved
--
-- Fields: Master, Engine, Siren, Effects, Environment, Menus (0..1), CameraMode ("Chase" | "Outside" |
-- "Dashboard" | "FirstPerson"), Transmission ("Auto" | "Manual"). Set accepts any
-- subset; invalid values are ignored. Saves are rate-limited to 2 per second, so
-- debounce slider drags.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Settings = {
	Master: number,
	Engine: number,
	Siren: number,
	Effects: number,
	Environment: number, -- weather, traffic / city background, shop ambience
	Menus: number, -- button and panel sounds
	CameraMode: string,
	Transmission: string,
	SeenTutorial: boolean, -- set true once the how-to-play cards were shown
	ScreenLights: boolean, -- police glow at the screen edges (default true)
}

local PlayerSettings = {}

local function remote(): RemoteFunction
	return ReplicatedStorage:WaitForChild("Nafis")
			:WaitForChild("Remotes")
			:WaitForChild("Nafis_Settings") :: RemoteFunction
end

function PlayerSettings.Get(): Settings?
	return remote():InvokeServer("Get")
end

function PlayerSettings.Set(changes: { [string]: any }): Settings?
	return remote():InvokeServer("Set", changes)
end

return PlayerSettings
