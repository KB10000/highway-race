--!strict
-- Cash Run scenarios: one small modifier table each, read by Server/Quests/QuestServer and shown
-- on the cards. A new scenario is a new row here; the server only knows these fields:
--   heat      "Pickup"   stars as soon as the bags are in the car (default)
--             "Approach" none, unless you speed near the drop-off
--   tracker   wanted can't fall under this many stars until jammed in a hideout / the tunnel
--   risks     mission risk 1..5 it can roll
--   stealth   payout bonus (share of the base) for never being wanted
--   pay       payout factor

export type Scenario = {
	id: string,
	name: string,
	hint: string, -- one line on the card
	icon: string, -- drawn by Client/Quests/QuestClient
	heat: string,
	bags: { number }, -- lowest, highest
	risks: { number },
	pay: number,
	tracker: number?,
	jamSeconds: number?,
	stealth: number?,
	approachRange: number?, -- studs from the drop-off where patrols watch
	approachMph: number?,
}

local Scenarios = {}

Scenarios.List = {
	{
		id = "Clean",
		name = "CLEAN PICKUP",
		hint = "No cops at the pickup. Patrols watch the drop-off: go in slow for a stealth bonus.",
		icon = "Moon",
		heat = "Approach",
		bags = { 2, 3 },
		risks = { 1, 2 },
		pay = 0.9,
		stealth = 0.2,
		approachRange = 900,
		approachMph = 75,
	},
	{
		id = "Tipped",
		name = "TIPPED OFF",
		hint = "The cops know. Grab the bags, lose them, drop it off.",
		icon = "Siren",
		heat = "Pickup",
		bags = { 3, 3 },
		risks = { 2, 3, 4 },
		pay = 1.1,
	},
	{
		id = "Hot",
		name = "HOT BAGS",
		hint = "A tracker keeps you wanted. Drive into a hideout to jam it.",
		icon = "Signal",
		heat = "Pickup",
		bags = { 3, 4 },
		risks = { 2, 3, 4 },
		pay = 1.15,
		tracker = 1,
		jamSeconds = 0.4,
	},
} :: { Scenario }

function Scenarios.Get(id: string): Scenario?
	for _, s in Scenarios.List do
		if s.id == id then
			return s
		end
	end
	return nil
end

return Scenarios
