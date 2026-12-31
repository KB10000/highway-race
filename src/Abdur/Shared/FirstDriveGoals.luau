--!strict
-- A new player's first goals and the next car to save for (pure rules, Lune-tested).
-- Server/FirstDrive runs them. Ids and order are shared with Nafis's display: don't change them.

local FirstDriveGoals = {}

export type Goal = { Id: string, Text: string, Need: number, Cash: number, Key: string?, Reward: string }

FirstDriveGoals.List = {
	{ Id = "near_miss", Text = "Near-miss 3 cars", Need = 3, Cash = 500, Reward = "$500" },
	{ Id = "upgrade", Text = "Buy your first upgrade", Need = 1, Cash = 1000, Reward = "$1,000" },
	{ Id = "wheel", Text = "Spin the daily wheel", Need = 1, Cash = 500, Reward = "$500" },
	{
		Id = "escape",
		Text = "Escape the police",
		Need = 1,
		Cash = 1000,
		Key = "NitroTier1",
		Reward = "$1,000 + Tier 1 Chest key",
	},
} :: { Goal }

-- Counts one step in `saved` ({ [goal id] = steps done }). Returns the goal when this step finished it.
function FirstDriveGoals.count(saved: { [string]: any }, id: string): Goal?
	for _, goal in FirstDriveGoals.List do
		local done = saved[goal.Id] or 0
		if goal.Id == id and done < goal.Need then
			saved[id] = done + 1
			return if done + 1 >= goal.Need then goal else nil
		end
	end
	return nil
end

-- What the display reads (docs/mail/to-nafis.md, 2026-12-31).
function FirstDriveGoals.state(saved: { [string]: any }): { current: string?, goals: { any } }
	local current: string? = nil
	local goals = {}
	for _, goal in FirstDriveGoals.List do
		local done = saved[goal.Id] or 0
		local finished = done >= goal.Need
		if not finished and not current then
			current = goal.Id
		end
		table.insert(
			goals,
			{ id = goal.Id, text = goal.Text, done = done, need = goal.Need, reward = goal.Reward, finished = finished }
		)
	end
	return { current = current, goals = goals }
end

-- Whether any car in the save (Nafis's PlayerData) has an upgrade level or a tuning stage.
function FirstDriveGoals.hasUpgrade(data: any): boolean
	for _, levels in data.Upgrades or {} do
		for _, level in levels do
			if level > 0 then
				return true
			end
		end
	end
	for _, tune in data.Tune or {} do
		for _, stage in tune.Stages or {} do
			if stage > 0 then
				return true
			end
		end
	end
	return false
end

-- The cheapest car for sale that costs more than the dearest one owned; nil without a car or at the top.
function FirstDriveGoals.nextCar(vehicles: { [string]: any }, owned: { string }): string?
	local best = 0
	for _, id in owned do
		best = math.max(best, if vehicles[id] then vehicles[id].Price or 0 else 0)
	end
	if best == 0 then
		return nil
	end
	local pick: string? = nil
	for id, vehicle in vehicles do
		if not vehicle.NotForSale and vehicle.Price > best and (not pick or vehicle.Price < vehicles[pick].Price) then
			pick = id
		end
	end
	return pick
end

return FirstDriveGoals
