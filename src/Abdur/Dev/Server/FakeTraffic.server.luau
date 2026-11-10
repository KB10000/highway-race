--!strict
-- DEV ONLY. Never mapped by default.project.json; only by src/Abdur/dev.project.json.
--
-- Stands in for Nafis's car and traffic until they land: gives each player a fake
-- PlayerCar that follows their character with a changing Speed, spawns fake TrafficCars
-- beside it and fires Contract.NearMiss / Contract.Crash. Banks the run every BANK_EVERY
-- seconds so cash can be tested before police exists.
--
-- If a real PlayerCar (from Nafis's code) exists for a player, this stub leaves them alone.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

if not RunService:IsStudio() then
	return
end

local Contract = require(ReplicatedStorage.Shared.Contract)
local Scoring = require(ServerScriptService:WaitForChild("Abdur"):WaitForChild("Scoring"))

local Units = Contract.Units

local BANK_EVERY = 25
local LANE_SPLIT_CHANCE = 0.15
local CRASH_CHANCE = 0.05

local devFolder = Instance.new("Folder")
devFolder.Name = "AbdurDev"
devFolder:SetAttribute("Owner", "Abdur")
devFolder.Parent = workspace

local function makeBox(name: string, size: Vector3, color: Color3): Model
	local model = Instance.new("Model")
	model.Name = name
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = size
	body.Color = color
	body.Anchored = true
	body.CanCollide = false
	body.Parent = model
	model.PrimaryPart = body
	model:SetAttribute("Owner", "Abdur")
	return model
end

local function spawnTraffic(near: Model, side: number): Model
	local traffic = makeBox("FakeTraffic", Vector3.new(6, 4, 12), Color3.fromRGB(90, 90, 200))
	traffic:PivotTo(near:GetPivot() * CFrame.new(side * 9, 0, 0))
	CollectionService:AddTag(traffic, Contract.Tags.TrafficCar)
	traffic.Parent = devFolder
	task.delay(2, function()
		traffic:Destroy()
	end)
	return traffic
end

local function runFakeCar(player: Player)
	if Contract.GetPlayerCar(player) then
		return -- a real car exists
	end

	local car = makeBox("FakeCar_" .. player.Name, Vector3.new(6, 3, 12), Color3.fromRGB(220, 40, 40))
	car:SetAttribute(Contract.Attributes.OwnerUserId, player.UserId)
	car:SetAttribute(Contract.Attributes.Speed, 0)
	CollectionService:AddTag(car, Contract.Tags.PlayerCar)
	car.Parent = devFolder

	local startedAt = os.clock()
	local follow = RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			car:PivotTo(root.CFrame * CFrame.new(0, -1, 0))
		end
		-- Sweeps 50..170 mph so both slow (no score) and top-speed passes happen.
		local mph = 110 + 60 * math.sin((os.clock() - startedAt) * 0.4)
		car:SetAttribute(Contract.Attributes.Speed, Units.MphToStudsPerSecond(mph))
	end)

	local lastBank = os.clock()
	while player.Parent and car.Parent do
		task.wait(0.6 + math.random() * 1.6)
		if not player.Parent then
			break
		end

		local side = if math.random() < 0.5 then -1 else 1
		local traffic = spawnTraffic(car, side)
		Contract.NearMiss:Fire(player, traffic, 1 + math.random() * 4)

		if math.random() < LANE_SPLIT_CHANCE then
			task.wait(0.15)
			local other = spawnTraffic(car, -side)
			Contract.NearMiss:Fire(player, other, 1 + math.random() * 4)
		end

		if math.random() < CRASH_CHANCE then
			local body = traffic.PrimaryPart
			if body then
				Contract.Crash:Fire(player, body)
			end
		end

		if os.clock() - lastBank >= BANK_EVERY then
			lastBank = os.clock()
			Scoring.Bank(player)
		end
	end

	follow:Disconnect()
	car:Destroy()
end

local function onPlayer(player: Player)
	-- Give Nafis's code a moment to spawn a real car first.
	task.delay(3, runFakeCar, player)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end
