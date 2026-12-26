--!strict
-- Names owned by Abdur's systems: tags, attributes and RemoteEvents.
-- Shared names (PlayerCar, TrafficCar, Speed, ...) live in ReplicatedStorage.Shared.Contract.

local Names = {}

Names.Owner = "Abdur"

Names.Tags = {
	PoliceCar = "PoliceCar", -- police vehicles spawned by Abdur's police system
	Flare = "AbdurFlare", -- burning road flares (the client flickers their light)
	MissileTarget = "AbdurMissileTarget", -- tank missile target circles (attribute ImpactAt = server time; radar chip)
}

-- Tags owned by Nafis that Abdur's code only reads (not in Shared.Contract).
Names.ReadTags = {
	Barrier = "Barrier", -- road-side barriers (Workspace.Nafis.Map)
}

-- RemoteEvents in ReplicatedStorage.Abdur.Remotes. Server -> client only.
Names.Remotes = {
	ScoreState = "Abdur_ScoreState", -- (state: ScoreState) full scoring state for the HUD
	ScorePopup = "Abdur_ScorePopup", -- (popup: ScorePopup) one-off callout ("NEAR MISS +250")
	WantedState = "Abdur_WantedState", -- (state: WantedState) stars, escape and bust progress
	ChaseResult = "Abdur_ChaseResult", -- (result: ChaseResult) end of a chase
	Megaphone = "Abdur_Megaphone", -- (speaker: Model, line: string, kind: string) police PA line
	Progress = "Abdur_Progress", -- (state: ProgressState) level, XP, daily missions, records
	Tutorial = "Abdur_Tutorial", -- client -> server: (action: "Wanted") the coach asks for a 1-star chase
	RunSummary = "Abdur_RunSummary", -- (summary: RunSummary) end-of-run results card
	MysteryBox = "Abdur_MysteryBox", -- RemoteFunction: ("Get") -> BoxState, ("Open", boxId) -> BoxResult
	BoxAnnounce = "Abdur_BoxAnnounce", -- (playerName, rankId, carName) to everyone: a big pull
	PedHit = "Abdur_PedHit", -- client -> server: (position: Vector3) my car knocked a walker flying
	PaintShop = "Abdur_PaintShop", -- RemoteFunction: ("Get"), ("Open", crateId), ("Equip", carId, paintId?)
	Ability = "Abdur_Ability", -- client -> server: (ability, data) a Calamity car ability fired
	Event = "Abdur_Event", -- server -> client(s): (kind, ...) big moments: Swat, CityAlert, Army, Invasion, InvasionOver, Tractor, Hidden, Disguised, SurvivalReward
	EscapeBoard = "Abdur_EscapeBoard", -- RemoteFunction: () -> top 10 { Rank, UserId, Name, Seconds } longest escapes
	Unstick = "Abdur_Unstick", -- RemoteFunction: () -> (ok, reason) put my stuck car back on the nearest lane
	TyreRepair = "Abdur_TyreRepair", -- RemoteFunction: () -> (ok, message) pay to repair blown tyres (Server/TyreRepair)
	-- Hood job boards (Server/JobBoards, Client/JobBoard). Client -> server: ("Pick", offerIndex),
	-- ("Cancel"). Server -> client: ("Offers", boardArea, offers), ("Started", job), ("Ended",
	-- reason, pay), ("Note", text).
	Jobs = "Abdur_Jobs",
	-- Quest Board (Server/Quests/QuestServer, Client/Quests/QuestClient). Client -> server:
	-- ("Board"), ("Accept", cardId), ("Load", missionId, holding), ("Abandon", missionId).
	QuestRequest = "QuestRequest",
	QuestUpdate = "QuestUpdate", -- server -> client: ("Board", state, open), ("Mission", view?), ("Note", text, tone)
	QuestComplete = "QuestComplete", -- server -> client: (summary) a mission ended
}

-- Mystery box (Server/MysteryBox, Client/MysteryBox).
export type BoxCard = { carId: string, carName: string, rank: string, color: { number }? } -- color: paint cards
export type BoxState = {
	open: boolean, -- false until Nafis's GrantCar/SpendCash exist (Studio previews still work)
	preview: boolean, -- Studio without the contract: spins are free and grant nothing
	cash: number?,
	boxes: { { id: string, name: string, price: number, odds: { { rank: string, text: string } } } },
	pity: { [string]: number }, -- spins since the last result at or above each pity rank
	pityRules: { { rank: string, spins: number } },
}
export type BoxResult = {
	ok: boolean,
	message: string,
	card: BoxCard?, -- the win
	reel: { BoxCard }?, -- cards for the spin strip; the win is at index `stop`
	stop: number?,
	forced: boolean?, -- pity guaranteed it
	duplicate: boolean?,
	refund: number?,
	preview: boolean?,
	reroll: any?, -- the Robux reroll on offer for this prize (Server/ChestReroll.Offer)
	state: BoxState?,
}

-- Attributes Abdur's code sets on police models.
Names.Attributes = {
	Roadblock = "Roadblock", -- true on parked roadblock cars
	DeathBy = "DeathBy", -- on the Player: what killed them ("MISSILE", "POLICE" ...), set just before the driver dies
	DeathByAt = "DeathByAt", -- on the Player: workspace:GetServerTimeNow() when DeathBy was set
	Interceptor = "Interceptor", -- true on the 5-star interceptor
	SpikeStrip = "SpikeStrip", -- true on spike strip props
	Agency = "Agency", -- "County" | "Sheriff" | "State" on police cars
	Mode = "Mode", -- "Tail" | "Bump" | "Pit" | "Ram" | "Box": what the cruiser is doing
	ScreenLights = "AbdurScreenLights", -- LocalPlayer: false turns the on-screen police glow off
	InSafeZone = "AbdurInSafeZone", -- LocalPlayer: true while the car is in a safe haven (HUD pill)
	-- Player, while the car is in their private tuning bay (Server/TuneGarages; Nafis's TuningShop
	-- reads them by these literal names): the garage's tier (tunes cars of that tier and below)
	-- and its display name.
	GarageTier = "GarageTier",
	GarageName = "GarageName",
}

-- Attributes owned by Nafis that Abdur's code only reads (not in Shared.Contract).
Names.ReadAttributes = {
	Damage = "Damage", -- player car, 0..1 crash damage (Nafis CarDamage, mail 2026-11-10 18:29)
	Nitro = "Nitro", -- player car, 0..1 nitro tank (Nafis N4; Abdur refills it via Contract.AddNitro)
}

-- Payload of Abdur_WantedState.
export type WantedState = {
	stars: number, -- 0 = not wanted
	nextStarProgress: number, -- 0..1 heat towards the next star
	escapeProgress: number, -- 0..1 unseen time towards an escape
	bustProgress: number, -- 0..1 towards being busted
	agency: string?, -- display name of the most senior agency chasing ("State Police"), or nil
	seconds: number?, -- how long the current chase has lasted (from the first star), when wanted
	threat: boolean, -- police (or a helicopter, tank, UFO) on the player: the star row shows
	lateStars: boolean, -- stars 6-7 are open (5 stars held for a while)
}

-- Numbers from one chase (from the first star), shown on the result card.
export type ChaseStats = {
	topMph: number,
	nearMisses: number,
	copsWrecked: number, -- cruisers wrecked during the chase
	spiked: boolean, -- ran over a spike strip
	worstDamage: number?, -- highest car damage (0..1) during the chase
}

-- A free paint crate opened on an escape (Server/PaintShop, via Police.OpenEscapeCrate).
export type ChaseCrate = {
	crateName: string, -- e.g. "Neon Crate"
	paintName: string, -- the paint won
	rank: string, -- its rarity (Config.MysteryBox.Ranks id)
	duplicate: boolean, -- already owned: refunded in cash instead
	refund: number,
}

-- Payload of Abdur_ChaseResult.
export type ChaseResult = {
	result: "Escaped" | "Busted",
	stars: number,
	cash: number, -- cash banked on an escape (bonus included)
	xp: number?, -- escape XP (Config.ChaseRewards.EscapeXp)
	crate: ChaseCrate?, -- free paint crate dropped by a high-star escape
	seconds: number, -- how long the chase lasted (from the first star)
	lost: number, -- score lost on a bust
	taken: number?, -- cash the cops took on a bust (Config.ChaseRewards bust fine)
	stats: ChaseStats?,
	breakdown: { [string]: number }?, -- base points this run by source (NearMiss, Drift, Takedown, Boom, Smash, Air)
}

-- Payload of Abdur_ScoreState.
export type ScoreState = {
	runScore: number, -- unbanked score this run
	comboPoints: number, -- points in the active combo, before the multiplier
	comboCount: number, -- near misses in the active combo (0 = no combo)
	multiplier: number,
	comboTimeLeft: number, -- seconds until the combo cashes in
	comboWindow: number,
	driftPoints: number, -- points of the drift in progress (0 = not drifting), live
}

export type PopupKind =
	"NearMiss"
	| "Combo"
	| "ComboLost"
	| "Banked"
	| "RunLost"
	| "Spiked"
	| "Drift"
	| "Takedown"
	| "LevelUp"
	| "Mission"
	| "Achievement"
	| "Boom"
	| "Smash"
	| "Air"
	| "Survive"

-- Payload of Abdur_ScorePopup.
export type ScorePopup = {
	kind: PopupKind,
	points: number,
	labels: { string }, -- e.g. { "CLOSE CALL", "LANE SPLIT" }
}

-- Payload of Abdur_Progress (sent on join and whenever progress changes).
export type ProgressMission = {
	Text: string,
	Progress: number,
	Goal: number,
	Done: boolean,
	Cash: number,
	Xp: number,
}

export type ProgressState = {
	level: number,
	xp: number, -- total
	levelXp: number, -- XP into the current level
	levelNeed: number, -- XP the current level needs (0 at max level)
	missions: { ProgressMission },
	missionsResetIn: number, -- seconds until tomorrow's missions
	achievements: { { name: string, unlocked: boolean, cash: number, progress: number?, goal: number? } },
	records: { [string]: number }, -- lifetime stats (Escapes, Takedowns, TopSpeed, ...)
	saved: boolean, -- false while the save slot isn't available (progress lasts this session only)
}

-- Payload of Abdur_RunSummary (sent when a run ends: back to the menu, or busted).
export type RunSummary = {
	stats: { [string]: number }, -- Miles, TopMph, NearMisses, BestCombo, Smashes, Jumps, Stars, ChaseTime, Cash
	newBest: { [string]: boolean }, -- stats that beat the saved personal best
	ending: string, -- "Menu" | "Busted"
}

return Names
