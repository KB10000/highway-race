-- Spawns each player's car and seats them in it, implements Contract.ResetCar,
-- keeps the Speed attribute up to date, turns client crash reports into
-- Contract.Crash, and fires Contract.CarTeleported when a car loops the highway.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local CarBuilder = require(ReplicatedStorage.Nafis.CarBuilder)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local PlayerData = require(script.Parent.PlayerData)

local SPEED_UPDATE_INTERVAL = 0.1
-- Max studs between the car (as the server sees it) and the part the client says
-- it hit. The server's copy of a fast car lags behind the client's, so the range
-- grows with speed. Crashes only cost the player, so a loose check is safe.
local CRASH_REPORT_RANGE = 40
local CRASH_REPORT_LAG = 0.5 -- seconds of travel allowed on top of the range

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage.Nafis

local crashRemote = Instance.new("RemoteEvent")
crashRemote.Name = "Nafis_Crash"
crashRemote.Parent = remotes

-- Server -> owning client: cut the car's speed (Contract.SlowCar). The client
-- owns the car's physics, so the speed change has to happen there.
local slowRemote = Instance.new("RemoteEvent")
slowRemote.Name = "Nafis_SlowCar"
slowRemote.Parent = remotes

local cars: { [Player]: Model } = {}
local lastAlong: { [Player]: number } = {}
local lastCrash: { [Player]: number } = {}

local function getCarsFolder(): Folder
	local root = workspace:FindFirstChild("Nafis")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Nafis"
		root:SetAttribute("Owner", "Nafis")
		root.Parent = workspace
	end
	local folder = root:FindFirstChild("Cars")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Cars"
		folder:SetAttribute("Owner", "Nafis")
		folder.Parent = root
	end
	return folder
end

local function destroyCar(player: Player)
	local car = cars[player]
	if car then
		car:Destroy()
	end
	cars[player] = nil
	lastAlong[player] = nil
end

-- Spread starting cars across lanes and rows so players don't spawn inside each other.
local function pickSpawn(): CFrame
	local count = 0
	for _ in cars do
		count += 1
	end
	local lane = (count % Highway.LaneCount) + 1
	local along = 60 + 40 * math.floor(count / Highway.LaneCount)
	local position = Highway.GetLaneCenter(lane, along)
	return CFrame.lookAt(position, position + Highway.Direction)
end

local function spawnCar(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hadCar = cars[player] ~= nil

	-- Leave the old car properly before it's removed. If the humanoid goes straight
	-- from one seat into another, its client never sees a new "Seated" event, so
	-- neither Roblox's vehicle controls nor our CarController start for the new car.
	if hadCar and humanoid and humanoid.SeatPart then
		humanoid.Sit = false
		local seatWeld = humanoid.SeatPart:FindFirstChild("SeatWeld")
		if seatWeld then
			seatWeld:Destroy()
		end
	end
	destroyCar(player)

	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	if hadCar then
		task.wait(0.4) -- let the client register standing up before sitting again
		if player.Character ~= character or humanoid.Health <= 0 or cars[player] then
			return
		end
	end

	local data = PlayerData.Get(player)
	local vehicleId = if data and CarConfig.Vehicles[data.SelectedCar]
		then data.SelectedCar
		else CarConfig.DefaultVehicle
	local vehicle = CarConfig.GetVehicle(vehicleId)

	local colors = CarConfig.PlayerColors
	local color = colors[(player.UserId % #colors) + 1]
	local car = CarBuilder.BuildPlayerCar(pickSpawn(), vehicle.Size, color, vehicleId)
	car.Name = `PlayerCar_{player.UserId}`
	car:SetAttribute("VehicleId", vehicleId)
	car:SetAttribute(Contract.Attributes.OwnerUserId, player.UserId)
	car:SetAttribute(Contract.Attributes.Speed, 0)
	car:SetAttribute("Owner", "Nafis")
	CollectionService:AddTag(car, Contract.Tags.PlayerCar)
	car.Parent = getCarsFolder()
	cars[player] = car

	local body = car.PrimaryPart
	local seat = car:FindFirstChildOfClass("VehicleSeat")
	if not seat then
		return
	end
	-- Sit can be ignored while the humanoid is still leaving the old car's seat
	-- (ResetCar destroys it the same frame), so retry until the player is in.
	task.spawn(function()
		for _ = 1, 10 do
			if not car.Parent or humanoid.Health <= 0 or player.Character ~= character then
				return
			end
			if seat.Occupant == humanoid then
				break
			end
			if humanoid.SeatPart and humanoid.SeatPart ~= seat then
				humanoid.Sit = false
			end
			character:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
			seat:Sit(humanoid)
			task.wait(0.2)
		end
		if seat.Occupant ~= humanoid then
			warn(`[PlayerCars] Couldn't seat {player.Name} in their car`)
		end
		if body and car.Parent then
			pcall(body.SetNetworkOwner, body, player)
		end
	end)
end

-- Distance from a point to the nearest point on a part's box (big barrier
-- parts are 2048 studs long, so their centre is no use).
local function distanceToPart(part: BasePart, point: Vector3): number
	local localPoint = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	local clamped = Vector3.new(
		math.clamp(localPoint.X, -half.X, half.X),
		math.clamp(localPoint.Y, -half.Y, half.Y),
		math.clamp(localPoint.Z, -half.Z, half.Z)
	)
	return (localPoint - clamped).Magnitude
end

Contract.Implement("ResetCar", function(player: Player)
	-- If the character is dead, the car is removed and CharacterAdded spawns a new one.
	-- Runs in its own thread: spawnCar waits a moment, and callers (police) must not yield.
	task.spawn(spawnCar, player)
end)

Contract.Implement("SlowCar", function(player: Player, speedKeep: number)
	if cars[player] then
		slowRemote:FireClient(player, speedKeep)
	end
end)

crashRemote.OnServerEvent:Connect(function(player: Player, hit: any)
	local car = cars[player]
	local body = car and car.PrimaryPart
	if not body then
		return
	end
	if typeof(hit) ~= "Instance" or not hit:IsA("BasePart") or not hit:IsDescendantOf(workspace) then
		return
	end
	local range = CRASH_REPORT_RANGE + body.AssemblyLinearVelocity.Magnitude * CRASH_REPORT_LAG
	if hit:IsDescendantOf(car) or distanceToPart(hit, body.Position) > range then
		return
	end
	local now = os.clock()
	if lastCrash[player] and now - lastCrash[player] < CarConfig.Crash.Cooldown then
		return
	end
	lastCrash[player] = now
	Contract.Crash:Fire(player, hit)
end)

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.Died:Connect(function()
		if cars[player] then
			destroyCar(player)
		end
	end)
	character:WaitForChild("HumanoidRootPart", 10)
	PlayerData.WaitForData(player) -- so the car matches their selected vehicle
	task.wait(0.2)
	if player.Character == character then
		spawnCar(player)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	destroyCar(player)
	lastCrash[player] = nil
end)

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < SPEED_UPDATE_INTERVAL then
		return
	end
	elapsed = 0

	for player, car in cars do
		local body = car.PrimaryPart
		if not body or not car.Parent then
			continue
		end
		local velocity = body.AssemblyLinearVelocity
		car:SetAttribute(Contract.Attributes.Speed, Vector3.new(velocity.X, 0, velocity.Z).Magnitude)

		local along = Highway.GetDistanceAlong(body.Position)
		local previous = lastAlong[player]
		if previous and along < previous - Highway.WrapDistance / 2 then
			Contract.CarTeleported:Fire(player, -Highway.Direction * Highway.WrapDistance)
		end
		lastAlong[player] = along
	end
end)
