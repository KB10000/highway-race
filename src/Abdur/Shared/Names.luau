--!strict
-- Names owned by Abdur's systems: tags, attributes and RemoteEvents.
-- Shared names (PlayerCar, TrafficCar, Speed, ...) live in ReplicatedStorage.Shared.Contract.

local Names = {}

Names.Owner = "Abdur"

Names.Tags = {
	PoliceCar = "PoliceCar", -- police vehicles spawned by Abdur's police system
}

-- Tags owned by Nafis that Abdur's code only reads (not in Shared.Contract).
Names.ReadTags = {
	Barrier = "Barrier", -- road-side barriers (Workspace.Nafis.Map)
}

-- RemoteEvents in ReplicatedStorage.Abdur.Remotes. Server -> client only.
Names.Remotes = {
	ScoreState = "Abdur_ScoreState", -- (state: ScoreState) full scoring state for the HUD
	ScorePopup = "Abdur_ScorePopup", -- (popup: ScorePopup) one-off callout ("NEAR MISS +250")
}

-- Payload of Abdur_ScoreState.
export type ScoreState = {
	runScore: number, -- unbanked score this run
	comboPoints: number, -- points in the active combo, before the multiplier
	comboCount: number, -- near misses in the active combo (0 = no combo)
	multiplier: number,
	comboTimeLeft: number, -- seconds until the combo cashes in
	comboWindow: number,
}

export type PopupKind = "NearMiss" | "Combo" | "ComboLost" | "Banked" | "RunLost"

-- Payload of Abdur_ScorePopup.
export type ScorePopup = {
	kind: PopupKind,
	points: number,
	labels: { string }, -- e.g. { "CLOSE CALL", "LANE SPLIT" }
}

return Names
