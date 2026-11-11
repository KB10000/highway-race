--!strict
-- Run summary + personal bests. A run starts when the player leaves Nafis's menu (InMenu
-- cleared) and ends when they go back to it, or when they're BUSTED. At the end the client
-- gets an animated results card (Client/RunCard) with each stat that beat the saved best
-- tagged NEW BEST (saved via Progression -> Contract.SaveAbdurData), and the player gets a
-- "LastRun" attribute ("4.2 mi · 238 mph · 31 near misses") for Nafis's menu car card.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local Police = require(script.Parent.Police)
local Progression = require(script.Parent.Progression)
local Scoring = require(script.Parent.Scoring)

local RunSummary = {}

local STUDS_PER_MILE = 1609.344 / Contract.Units.METERS_PER_STUD -- the game's scale (Shared/Units)
local SAMPLE = 0.5
local MAX_STEP = 300 -- a bigger jump between samples is a teleport/loop, not driving

type Run = { stats: { [string]: number }, last: Vector3? }

local runs: { [Player]: Run } = {}

local function fresh(): Run
	return {
		stats = {
			Miles = 0,
			TopMph = 0,
			NearMisses = 0,
			BestCombo = 0,
			Smashes = 0,
			Jumps = 0,
			Stars = 0,
			ChaseTime = 0,
			Cash = 0,
		},
		last = nil,
	}
end

local function add(player: Player, stat: string, amount: number)
	local run = runs[player]
	if run then
		run.stats[stat] += amount
	end
end

local function best(player: Player, stat: string, value: number)
	local run = runs[player]
	if run and value > run.stats[stat] then
		run.stats[stat] = value
	end
end

local function finish(player: Player, ending: string)
	local run = runs[player]
	runs[player] = nil
	if not run then
		return
	end
	local stats = run.stats
	stats.Miles = math.floor(stats.Miles * 10 + 0.5) / 10
	stats.TopMph = math.floor(stats.TopMph)
	-- Nothing happened (straight back to the menu): no card.
	if stats.Miles < 0.1 and stats.NearMisses == 0 and stats.Cash == 0 then
		return
	end
	local newBest = Progression.RecordRunBests(player, stats)
	player:SetAttribute(
		"LastRun",
		`{string.format("%.1f", stats.Miles)} mi · {stats.TopMph} mph · {stats.NearMisses} near misses`
	)
	local remote = AbdurShared:WaitForChild("Remotes"):FindFirstChild(Names.Remotes.RunSummary)
	if remote and remote:IsA("RemoteEvent") and player.Parent then
		local payload: Names.RunSummary = { stats = stats, newBest = newBest, ending = ending }
		remote:FireClient(player, payload)
	end
end

local function watchMenu(player: Player)
	local function update()
		if player:GetAttribute("InMenu") == true then
			finish(player, "Menu")
		elseif not runs[player] then
			runs[player] = fresh()
		end
	end
	player:GetAttributeChangedSignal("InMenu"):Connect(update)
	update()
end

function RunSummary.Start()
	Players.PlayerAdded:Connect(watchMenu)
	for _, player in Players:GetPlayers() do
		task.spawn(watchMenu, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
	end)

	Scoring.NearMissScored:Connect(function(player)
		add(player, "NearMisses", 1)
	end)
	Scoring.ComboCashed:Connect(function(player, _total, count)
		best(player, "BestCombo", count)
	end)
	Scoring.SmashScored:Connect(function(player)
		add(player, "Smashes", 1)
	end)
	Scoring.JumpScored:Connect(function(player)
		add(player, "Jumps", 1)
	end)
	Scoring.Banked:Connect(function(player, cash)
		add(player, "Cash", cash)
	end)
	Police.StarsChanged:Connect(function(player, stars)
		best(player, "Stars", stars)
	end)
	Scoring.SurviveScored:Connect(function(player, seconds)
		best(player, "ChaseTime", seconds)
	end)
	Police.ChaseEnded:Connect(function(player, result, _stars, seconds)
		if typeof(seconds) == "number" and seconds == seconds then
			best(player, "ChaseTime", math.floor(seconds))
		end
		if result == "Busted" then
			finish(player, "Busted")
			if player:GetAttribute("InMenu") ~= true then
				runs[player] = fresh() -- the next run starts after the bust
			end
		end
	end)

	-- Distance and top speed, sampled.
	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock < SAMPLE then
			return
		end
		clock = 0
		for player, run in runs do
			local car = Contract.GetPlayerCar(player)
			local body = car and car.PrimaryPart
			if body then
				local position = body.Position * Vector3.new(1, 0, 1)
				if run.last then
					local step = (position - run.last).Magnitude
					if step < MAX_STEP then
						run.stats.Miles += step / STUDS_PER_MILE
					end
				end
				run.last = position
				local speed = car:GetAttribute(Contract.Attributes.Speed)
				if typeof(speed) == "number" then
					best(player, "TopMph", Contract.Units.StudsPerSecondToMph(speed))
				end
			else
				run.last = nil
			end
		end
	end)
end

return RunSummary
