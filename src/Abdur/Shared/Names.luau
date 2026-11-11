--!strict
-- Names owned by Abdur's systems: tags, attributes and RemoteEvents.
-- Shared names (PlayerCar, TrafficCar, Speed, ...) live in ReplicatedStorage.Shared.Contract.

local Names = {}

Names.Owner = "Abdur"

Names.Tags = {
	PoliceCar = "PoliceCar", -- police vehicles spawned by Abdur's police system
	Flare = "AbdurFlare", -- burning road flares (the client flickers their light)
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
}

-- Attributes Abdur's code sets on police models.
Names.Attributes = {
	Roadblock = "Roadblock", -- true on parked roadblock cars
	Interceptor = "Interceptor", -- true on the 5-star interceptor
	SpikeStrip = "SpikeStrip", -- true on spike strip props
	Agency = "Agency", -- "County" | "Sheriff" | "State" on police cars
	Mode = "Mode", -- "Tail" | "Bump" | "Pit" | "Ram" | "Box": what the cruiser is doing
	ScreenLights = "AbdurScreenLights", -- LocalPlayer: false turns the on-screen police glow off
}

-- Attributes owned by Nafis that Abdur's code only reads (not in Shared.Contract).
Names.ReadAttributes = {
	Damage = "Damage", -- player car, 0..1 crash damage (Nafis CarDamage, mail 2026-11-10 18:29)
}

-- Payload of Abdur_WantedState.
export type WantedState = {
	stars: number, -- 0 = not wanted
	nextStarProgress: number, -- 0..1 heat towards the next star
	escapeProgress: number, -- 0..1 unseen time towards an escape
	bustProgress: number, -- 0..1 towards being busted
	agency: string?, -- display name of the most senior agency chasing ("State Police"), or nil
}

-- Numbers from one chase (from the first star), shown on the result card.
export type ChaseStats = {
	topMph: number,
	nearMisses: number,
	copsWrecked: number, -- cruisers wrecked during the chase
	spiked: boolean, -- ran over a spike strip
	worstDamage: number?, -- highest car damage (0..1) during the chase
}

-- Payload of Abdur_ChaseResult.
export type ChaseResult = {
	result: "Escaped" | "Busted",
	stars: number,
	cash: number, -- cash banked on an escape (bonus included)
	seconds: number, -- how long the chase lasted (from the first star)
	lost: number, -- score lost on a bust
	stats: ChaseStats?,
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

export type PopupKind = "NearMiss" | "Combo" | "ComboLost" | "Banked" | "RunLost" | "Spiked" | "Drift" | "Takedown"

-- Payload of Abdur_ScorePopup.
export type ScorePopup = {
	kind: PopupKind,
	points: number,
	labels: { string }, -- e.g. { "CLOSE CALL", "LANE SPLIT" }
}

return Names
