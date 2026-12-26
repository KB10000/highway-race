--!strict
-- Times every car that drives over a speed camera line (Shared/SpeedCams) and saves the player's
-- best at each one. The speed is the server's own: how far the car really moved in the last
-- moments, never more than its speedometer or than the car can do. Pays nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Cams = require(AbdurShared:WaitForChild("SpeedCams"))
local Progression = require(script.Parent.Progression)

local SAMPLE = 0.1
local WINDOW = 4 -- samples the speed is measured over
local AGAIN = 6 -- seconds before the same camera clocks you again
local HEADROOM = 1.35 -- nitro and slipstream over the car's tuned top speed (as TopSpeedBoard)

type Track = {
	car: Model,
	at: { Vector3 }, -- the last samples, oldest first
	time: { number },
	last: { [string]: number },
}

local SpeedCams = {}

local tracks: { [Player]: Track } = {}
local asked: { [Player]: boolean } = {}
local remote: RemoteEvent

local function fastest(car: Model): number
	local vehicle = CarConfig.Vehicles[car:GetAttribute("VehicleId") :: any]
	if not vehicle then
		return 0
	end
	local tune = math.clamp(tonumber(car:GetAttribute("TuneSpeed")) or 1, 1, 2)
	return CarConfig.GameTopMph(vehicle.MaxSpeedMph * tune) * HEADROOM
end

local function clock(player: Player, spotId: string, mph: number)
	local saved = Progression.GetSaved(player, Cams.SaveKey)
	if not saved then
		return -- the save is still loading
	end
	local bests = Cams.Clean(saved)
	local before = bests[spotId] or 0
	if mph > before then
		bests[spotId] = mph
		Progression.SetSaved(player, Cams.SaveKey, bests)
	end
	remote:FireClient(player, "Hit", spotId, mph, before)
end

local function sample(player: Player, now: number)
	local car = Contract.GetPlayerCar(player)
	if not car or car:GetAttribute("AbdurFlying") then
		tracks[player] = nil
		return
	end
	local track = tracks[player]
	if not track or track.car ~= car then
		track = { car = car, at = {}, time = {}, last = if track then track.last else {} }
		tracks[player] = track
	end
	local here = car:GetPivot().Position
	local count = #track.at
	local from, since = track.at[count], track.time[count]
	local top = fastest(car)
	if from and (here - from).Magnitude > Contract.Units.MphToStudsPerSecond(top) * (now - since) * 1.6 + 20 then
		-- It was put somewhere else (spawn, unstick, teleport): start again.
		table.clear(track.at)
		table.clear(track.time)
		from = nil
	end
	table.insert(track.at, here)
	table.insert(track.time, now)
	if #track.at <= WINDOW then
		return
	end
	local first, started = track.at[1], track.time[1]
	table.remove(track.at, 1)
	table.remove(track.time, 1)
	if not from then
		return
	end
	for _, spot in Cams.Spots do
		if not Cams.Crossed(spot, from.X, -from.Z, here.X, -here.Z) then
			continue
		end
		local moved = Contract.Units.StudsPerSecondToMph((here - first).Magnitude / (now - started))
		local shown = car:GetAttribute(Contract.Attributes.Speed)
		if typeof(shown) == "number" then
			moved = math.min(moved, Contract.Units.StudsPerSecondToMph(math.abs(shown)))
		end
		local mph = math.floor(math.min(moved, top) + 0.5)
		if mph >= Cams.MinMph and now - (track.last[spot.id] or -math.huge) >= AGAIN then
			track.last[spot.id] = now
			clock(player, spot.id, mph)
		end
	end
end

function SpeedCams.Start()
	remote = Instance.new("RemoteEvent")
	remote.Name = Cams.Remote
	remote:SetAttribute("Owner", "Abdur")
	remote.Parent = AbdurShared:WaitForChild("Remotes")

	-- The board asks once for the saved bests; they are sent as soon as the save has loaded.
	remote.OnServerEvent:Connect(function(player: Player)
		if asked[player] then
			return
		end
		asked[player] = true
		for _ = 1, 60 do
			local saved = Progression.GetSaved(player, Cams.SaveKey)
			if saved then
				remote:FireClient(player, "State", Cams.Clean(saved))
				return
			end
			task.wait(1)
			if player.Parent ~= Players then
				return
			end
		end
		asked[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
		asked[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(SAMPLE)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				sample(player, now)
			end
		end
	end)
end

return SpeedCams
