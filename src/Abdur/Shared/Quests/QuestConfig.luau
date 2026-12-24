--!strict
-- Quest Board tuning: every number of the Cash Run missions in one table (Abdur's Quest Board
-- spec, 2026-12-22, Phase 1). Pure data, so the lune specs run it. Rules: Shared/Quests/QuestMath,
-- scenario modifiers: Shared/Quests/Scenarios, server: Server/Quests/QuestServer.

local QuestConfig = {}

QuestConfig.Board = {
	Cards = 5, -- 2 Cash Runs, 1 Wildcard (a Cash Run too), then the Phase 2 cards, locked
	RefreshSeconds = 600, -- a new board per player this often
	AbandonCooldown = 60, -- seconds without a new mission after abandoning one
	PromptRange = 32, -- studs: reaches a car stopped beside the board
	-- Level needed to accept a mission of risk 1..5.
	RiskLevel = { 1, 1, 3, 6, 10 },
}

-- Where missions go (studs, straight line). The ranges widen by themselves for a player far
-- from any street.
QuestConfig.Route = {
	PickupMin = 700,
	PickupMax = 3200,
	DropMin = 2600,
	DropMax = 8000,
	-- Van: studs from the street's centre line. Two wheels on the sidewalk (28..40), clear of the
	-- outer traffic lane (centre 20.5); Abdur 2026-12-24: it stood in that lane at 22.
	CurbLateral = 31,
	StandBehind = 15.5, -- the seller stands by the back doors, this far behind the van's middle
	AvoidRadius = 150, -- keep clear of hideout and garage doors
}

-- A van nobody needs any more stays until the player is this far off (or this many seconds).
QuestConfig.Van = { LeaveRange = 230, LeaveAfter = 45 }

QuestConfig.Pickup = {
	Range = 30, -- studs from the seller's van
	MaxMph = 5, -- faster than this cancels the loading
	LoadSeconds = 2,
	Slack = 0.3, -- seconds of network slack on a finished hold
}

QuestConfig.Chase = {
	SpawnMin = 300, -- police answering the pickup appear this far away, out of sight
	SpawnMax = 500,
	SpawnWindow = 8, -- seconds the ring applies (later units come from the normal system)
	LockRange = 250, -- a cop this close WITH a line of sight keeps the drop-off locked
	CleanRange = 200, -- "clean" needs no police this close ...
	CleanSeconds = 2, -- ... for this long at 0 stars
	QuietAgain = 25, -- quiet seconds after losing them a second time (the first: see Ease)
}

-- Abdur 2026-12-22: cops are easier to lose while you carry bags, and once you lose them you get a
-- quiet window (as long as the time bonus runs) in which nothing makes you wanted: quick enough
-- and the drop-off is yours. Fields: Server/Police Ease. maxStars is set per mission (+1).
QuestConfig.Ease = {
	escape = 2,
	arrive = 15,
	drain = 1.5,
	sight = 0.7,
	speed = 0.92,
	lose = 450,
	cruisers = 2,
	airStars = 2,
	ExtraStars = 1,
}

QuestConfig.Dropoff = {
	Range = 34, -- studs from the van
	SlowMph = 15, -- roll in slower than this and it's handed over at once
	StopMph = 5, -- came in fast: stop ...
	StopSeconds = 3, -- ... for this long instead
}

QuestConfig.Time = {
	Base = 210, -- seconds from the pickup ...
	AvgSpeed = 60, -- ... plus route studs / this
	LateGrace = 300, -- after "called it off" the bags are still worth LateShare this long
	BonusBase = 20, -- time bonus and quiet window once clean: base + route left / BonusSpeed
	BonusSpeed = 100, -- studs/s (63 mph)
	MaxSpeed = 367, -- studs/s = 230 mph, the game's cap: nothing drives faster than this
	JumpSlack = 80, -- studs a 5 Hz sample may be off before it counts as a teleport
	LostSeconds = 20, -- flipped or without a car this long loses the mission
}

QuestConfig.Pay = {
	-- Near-miss grinding, cash per minute, in a car of tier 1..5 (EconomySim casual rate is
	-- 270), and the minutes of it a whole mission should be worth. Abdur 2026-12-23: lowered so a
	-- mission earns about 2 to 3.5 times normal driving per minute (it was up to 12 times). Faster
	-- cars finish sooner, so they get fewer minutes but still more cash.
	GrindPerMinute = { 270, 350, 450, 570, 700 },
	GrindMinutes = { 7.5, 6.8, 6.2, 5.8, 5.5 },
	BaseShare = 0.75, -- the base is this share of that target; bonuses make up the rest
	Risk = { 0.8, 0.9, 1, 1.15, 1.3 }, -- by risk stars
	-- Distance factor: DistBase + length / DistScale, clamped.
	DistBase = 0.55,
	DistScale = 12000,
	DistMin = 0.7,
	DistMax = 1.25,
	TimeBonus = 0.25, -- of the base, scaled by the time left
	CleanBonus = 0.1, -- never spotted again after getting clean
	NearMissEach = 0.015, -- of the base per near miss in the chase ...
	NearMissMax = 0.2, -- ... up to this
	DamagePenalty = 0.2, -- of the base at a fully wrecked car
	LateShare = 0.25,
	RoundTo = 10,
	XpBase = 120,
	XpPerRisk = 80,
	-- Missions in a row -> payout bonus.
	Streak = { { at = 3, bonus = 0.1 }, { at = 5, bonus = 0.25 }, { at = 10, bonus = 0.5 } },
}

QuestConfig.Server = {
	Tick = 0.2, -- 5 Hz, players on a mission only
	RemoteGap = 0.15, -- seconds between accepted requests
	RemoteBurst = 6, -- requests allowed back to back
}

QuestConfig.Givers = {
	{ name = "Marty the Mover", line = "Boxes go in, questions stay out." },
	{ name = "Vex", line = "Drive like they're already behind you." },
	{ name = "Auntie Rosa", line = "Bring it in one piece, sweetheart." },
}

QuestConfig.Titles = {
	"Loose Change",
	"Laundry Day",
	"Two Bags Short",
	"Sunday Money",
	"Quiet Money",
	"Rainy Day Fund",
	"The Long Count",
	"Paper Route",
}

return QuestConfig
