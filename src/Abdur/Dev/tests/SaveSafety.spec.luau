-- Lune test for saving: runs the real Server/Progression and Nafis's Server/PlayerData with a fake
-- game, 100 times faster than real time. Run from the repo root:
--   lune run src/Abdur/Dev/tests/SaveSafety.spec.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local task = require("@lune/task")
local Config = require("../../Shared/Config")
local ProgressMath = require("../../Shared/ProgressMath")

local SPEED = 100
local failures, passes = 0, 0
local function check(name: string, actual: any, expected: any)
	if actual == expected then
		passes += 1
	else
		failures += 1
		print(`FAIL {name}: expected {expected}, got {actual}`)
	end
end

local start = os.time()
local clock0 = os.clock()
local fakeOs = setmetatable({
	clock = function()
		return (os.clock() - clock0) * SPEED
	end,
	time = function()
		return start + math.floor((os.clock() - clock0) * SPEED)
	end,
}, { __index = os })
local function wait(seconds: number?)
	return task.wait((seconds or 0) / SPEED)
end
local fakeTask = setmetatable({
	wait = wait,
	delay = function(seconds: number, fn: any)
		return task.delay(seconds / SPEED, fn)
	end,
}, { __index = task })

local function signal()
	local fns = {}
	return {
		Connect = function(_, fn)
			table.insert(fns, fn)
		end,
		Fire = function(_, ...)
			for _, fn in fns do
				task.spawn(fn, ...)
			end
		end,
	}
end
local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local new = {}
	for key, item in value do
		new[key] = copy(item)
	end
	return new
end
-- Any member that is not set answers with an empty table that can be indexed further.
local function loose(known: any): any
	return setmetatable(known, {
		__index = function(self, key)
			local new = loose({ Name = key })
			rawset(self, key, new)
			return new
		end,
	})
end
local function run(path: string, services: any, modules: any): any
	local script = loose({})
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			game = {
				JobId = services.JobId or "",
				GetService = function(_, name)
					return services[name]
				end,
				BindToClose = function() end,
			},
			script = script,
			workspace = {},
			task = fakeTask,
			os = fakeOs,
			warn = function() end,
			require = function(module)
				return modules[module.Name]
			end,
		},
	})()
end

---------------------------------------------------------------- Progression
local slot: any = nil -- the saved Abdur slot; nil = the save has not opened yet
local cash, saves = 0, 0
local function newVisit()
	local players = { PlayerAdded = signal(), PlayerRemoving = signal() }
	players.GetPlayers = function()
		return {}
	end
	local scoring = loose({ ShowPopup = function() end })
	for _, name in { "NearMiss", "Drift", "Smash", "Jump", "Takedown", "Survive" } do
		scoring[name .. "Scored"] = signal()
	end
	scoring.ComboCashed, scoring.Banked = signal(), signal()
	local shared = loose({
		WaitForChild = function(self, name)
			return self[name]
		end,
	})
	local remotes = shared.Remotes
	remotes.WaitForChild = function()
		return { FireClient = function() end }
	end
	local progression = run("src/Abdur/Server/Progression.luau", {
		Players = players,
		RunService = { Heartbeat = signal() },
		ReplicatedStorage = loose({
			WaitForChild = function()
				return shared
			end,
		}),
	}, {
		Contract = {
			GetAbdurData = function()
				return copy(slot)
			end,
			SaveAbdurData = function(_, data)
				saves += 1
				slot = copy(data)
				return true
			end,
			AwardCash = function(_, amount)
				cash += amount
			end,
			GetPlayerCar = function()
				return nil
			end,
			Attributes = {},
		},
		Config = Config,
		Names = { Remotes = { Progress = "Progress" } },
		ProgressMath = ProgressMath,
		ChaseRewards = {},
		CarConfig = { Vehicles = {} },
		Police = { StarsChanged = signal(), ChaseEnded = signal() },
		Scoring = scoring,
	})
	progression.Start()
	return players, scoring
end
local player = {
	UserId = 1,
	GetAttribute = function() end,
	SetAttribute = function() end,
}
-- A player whose missions today are all ones this test can finish
local function finishable(userId: number): boolean
	for _, mission in ProgressMath.missionsForDay(Config.Progress :: any, ProgressMath.dayNumber(start), userId) do
		if not table.find({ "NearMiss", "Smashes", "DriftPoints" }, mission.Stat) then
			return false
		end
	end
	return true
end
while not finishable(player.UserId) and player.UserId < 1e5 do
	player.UserId += 1
end

-- Finish everything smashes can finish, leave, come back: nothing pays twice.
slot = {}
local players, scoring = newVisit()
players.PlayerAdded:Fire(player)
wait(2)
for _ = 1, 3000 do
	scoring.NearMissScored:Fire(player)
	scoring.SmashScored:Fire(player)
end
scoring.DriftScored:Fire(player, 1e7)
players.PlayerRemoving:Fire(player)
local paid, missions, xp = cash, copy(slot.Missions), slot.Xp
check("first visit paid something", paid > 0, true)
players, scoring = newVisit()
players.PlayerAdded:Fire(player)
wait(6)
for i, mission in slot.Missions do
	check(`rejoin keeps mission {i}`, mission.Progress, missions[i].Progress)
end
for _ = 1, 1500 do
	scoring.SmashScored:Fire(player)
	scoring.NearMissScored:Fire(player)
end
scoring.DriftScored:Fire(player, 1e7)
players.PlayerRemoving:Fire(player)
local levels = ProgressMath.levelForXp(Config.Progress :: any, slot.Xp)
local levelCash = 0
for level = ProgressMath.levelForXp(Config.Progress :: any, xp) + 1, levels do
	levelCash += level * Config.Progress.LevelUpCashPerLevel
end
check("missions pay once a day", cash - paid - levelCash, 0)
paid, missions, xp = cash, copy(slot.Missions), slot.Xp
players, scoring = newVisit()
local opened = slot
slot = nil -- the save opens late this time
players.PlayerAdded:Fire(player)
wait(1)
scoring.NearMissScored:Fire(player)
check("nothing is paid before the save opens", cash, paid)
wait(50) -- longer than the old 30 second limit
slot = opened
wait(3)
check("rejoining does not pay again", cash, paid)
players.PlayerRemoving:Fire(player)
for i, mission in missions do
	check(`mission {i} keeps its progress`, slot.Missions[i].Progress >= mission.Progress, true)
	check(`mission {i} stays done`, slot.Missions[i].Done, mission.Done)
end
check("near miss while loading is counted", slot.Lifetime.NearMiss, 4501)
check("XP while loading is counted", slot.Xp, xp + math.floor(Config.Progress.XpPerNearMiss + 0.5))

-- Near misses without a pause still get saved.
players, scoring = newVisit()
players.PlayerAdded:Fire(player)
wait(6)
saves = 0
for _ = 1, 24 do
	scoring.NearMissScored:Fire(player)
	wait(1)
end
check("saves during non-stop play", saves >= 3, true)
check("but not one save per event", saves <= 8, true)

---------------------------------------------------------------- PlayerData lock
local cell: any = nil -- what the DataStore holds
local slow = 0
local function newServer(job: string)
	local list = { PlayerAdded = signal(), PlayerRemoving = signal() }
	list.GetPlayers = function()
		return {}
	end
	local data = run("src/Nafis/Server/PlayerData.luau", {
		JobId = job,
		Players = list,
		RunService = {
			IsStudio = function()
				return false
			end,
		},
		ReplicatedStorage = loose({}),
		DataStoreService = {
			GetDataStore = function()
				return {
					UpdateAsync = function(_, _, change)
						wait(slow)
						local new = change(copy(cell))
						if new ~= nil then
							cell = copy(new)
						end
						return copy(new)
					end,
				}
			end,
		},
	}, { Signal = { new = signal }, Keybinds = { Defaults = {} } })
	return list, data
end
local function join(): any
	local new = { UserId = 7, Parent = true, kicked = false }
	new.Kick = function(self)
		self.kicked = true
	end
	return new
end

local listA, dataA = newServer("A")
slow = 5
local first = join()
listA.PlayerAdded:Fire(first)
wait(1)
first.Parent = nil :: any
listA.PlayerRemoving:Fire(first)
wait(14)
check("leaving while loading opens the save", cell ~= nil and cell._lock == nil, true)

-- Leaves while loading and is back on the same server at once: the new visit keeps its lock.
local again, back = join(), join()
listA.PlayerAdded:Fire(again)
wait(1)
again.Parent = nil :: any
listA.PlayerRemoving:Fire(again)
wait(2)
listA.PlayerAdded:Fire(back)
wait(20)
check("a quick rejoin loads", dataA.Get(back) ~= nil, true)
check("a quick rejoin can save", dataA.SaveNow(back), true)

-- A crashed server's lock is waited out, not answered with a kick.
slow = 0
cell = { Cash = 5, Version = 2, _lock = { job = "crashed", t = fakeOs.time() } }
local listB, dataB = newServer("B")
local waiting = join()
listB.PlayerAdded:Fire(waiting)
wait(175)
check("not kicked after a server crash", waiting.kicked, false)
check("the save opens after a server crash", dataB.Get(waiting) ~= nil and dataB.Get(waiting).Cash, 5)

print(`SaveSafety: {passes} passed, {failures} failed`)
process.exit(if failures == 0 then 0 else 1)
