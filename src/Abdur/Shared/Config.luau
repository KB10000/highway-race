--!strict
-- Tuning numbers for Abdur's systems (scoring, police, HUD). Pure data, no requires,
-- so it can also be loaded by Lune tests.

local Config = {}

Config.Scoring = {
	-- A pass only scores at or above this speed.
	MinMph = 60,
	-- Points for a near miss at exactly MinMph, before any bonus.
	BasePoints = 100,
	-- Passing at or under this edge-to-edge gap (studs, from Contract.NearMiss: 0..8, a
	-- centred pass in the next lane is 7) is a "Close Call".
	CloseDistance = 3,
	CloseMultiplier = 2,
	-- Two near misses on opposite sides within this many seconds is a "Lane Split".
	LaneSplitWindow = 0.4,
	LaneSplitMultiplier = 1.5,
	-- Passing a car in an oncoming lane (Highway.IsOncomingLane).
	OncomingMultiplier = 2,
	-- Near misses at or above this speed get a "Top Speed" bonus.
	TopSpeedMph = 150,
	TopSpeedMultiplier = 1.25,

	-- Seconds after a near miss before the combo cashes in.
	ComboWindow = 3,
	-- Each near miss after the first adds this much to the combo multiplier.
	MultiplierStep = 0.5,
	MaxMultiplier = 10,

	-- Banked score is converted to cash at this rate (score per 1 cash).
	ScorePerCash = 10,
}

return Config
