--!strict
-- Getting out of / back into your car (docs/design-get-in-out.md). F (or the EXIT button on
-- touch) gets out while the car is nearly stopped; a "Get in" prompt on your own parked car
-- (only you see it) gets back in. The server (Server/PlayerCars, Nafis_CarDoor) checks
-- everything: speed, wanted level, ownership, distance.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_CarDoor") :: RemoteEvent

local EXIT_KEY = Enum.KeyCode.F
local EXIT_MAX_MPH = 5

local function drivingSlowly(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local car = Contract.GetPlayerCar(player)
	if not humanoid or not car or not humanoid.SeatPart or not humanoid.SeatPart:IsA("VehicleSeat") then
		return false
	end
	if not humanoid.SeatPart:IsDescendantOf(car) then
		return false
	end
	local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
	return Contract.Units.StudsPerSecondToMph(speed) <= EXIT_MAX_MPH
end

-- Riding in someone else's car (a passenger seat).
local function riding(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return seat ~= nil and seat:IsA("Seat") and (seat.Name == "PassengerSeat" or seat.Name == "GunnerSeat")
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == EXIT_KEY and (drivingSlowly() or riding()) then
		remote:FireServer("Exit")
	end
end)

-- Touch: a small EXIT button while stopped in the car.
local gui = Instance.new("ScreenGui")
gui.Name = "CarDoor"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local exitButton = Instance.new("TextButton")
exitButton.AnchorPoint = Vector2.new(1, 0)
exitButton.Position = UDim2.new(1, -16, 0, 120)
exitButton.Size = UDim2.fromOffset(70, 36)
exitButton.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
exitButton.TextColor3 = Color3.new(1, 1, 1)
exitButton.Font = Enum.Font.GothamBold
exitButton.TextSize = 14
exitButton.Text = "EXIT"
exitButton.Visible = false
exitButton.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = exitButton
exitButton.Activated:Connect(function()
	if drivingSlowly() or riding() then
		remote:FireServer("Exit")
	end
end)

-- "Get in" prompt on the driver side of your own parked car.
local prompt: ProximityPrompt? = nil
local function updatePrompt()
	local car = Contract.GetPlayerCar(player)
	local parked = car and car:GetAttribute("Parked") == true
	local seat = car and car:FindFirstChildOfClass("VehicleSeat")
	-- Also when we're just standing outside our car (a spawn seat that didn't take).
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local outside = humanoid ~= nil
		and humanoid.SeatPart == nil
		and humanoid.Health > 0
		and not (character :: Model):GetAttribute("Fitting")
	if seat and (parked or outside) then
		if not prompt or prompt.Parent ~= seat then
			if prompt then
				prompt:Destroy()
			end
			local newPrompt = Instance.new("ProximityPrompt")
			newPrompt.ActionText = "Get in"
			newPrompt.ObjectText = "Your car"
			newPrompt.KeyboardKeyCode = Enum.KeyCode.E
			newPrompt.MaxActivationDistance = 12
			newPrompt.RequiresLineOfSight = false
			newPrompt.Triggered:Connect(function()
				remote:FireServer("Enter")
			end)
			newPrompt.Parent = seat
			prompt = newPrompt
		end
	elseif prompt then
		prompt:Destroy()
		prompt = nil
	end
end

-- "Ride along" prompt on other players' cars with a free passenger seat while they're stopped
-- (seats per car match the real car). The server checks it all again.
local CollectionService = game:GetService("CollectionService")
local ridePrompts: { [Model]: ProximityPrompt } = {}
local updateGunPrompts: (boolean, Model?) -> ()
local function freeSeats(car: Model): number
	local n = 0
	for _, s in car:GetChildren() do
		if s:IsA("Seat") and s.Name == "PassengerSeat" and not s.Occupant then
			n += 1
		end
	end
	return n
end
-- "Man the gun" (Q) on a friend's armoured SUV with an empty roof gun (Server/PlayerCars "Gun":
-- friends of the owner only). Up there you aim and fire; the driver can't until you get off.
local gunPrompts: { [Model]: ProximityPrompt } = {}
local friendCache: { [number]: boolean } = {}
local function isFriend(userId: number): boolean
	local cached = friendCache[userId]
	if cached == nil then
		friendCache[userId] = false -- until the check comes back
		task.spawn(function()
			local ok, yes = pcall(function()
				return player:IsFriendsWith(userId)
			end)
			friendCache[userId] = ok and yes == true
		end)
		return false
	end
	return cached
end
updateGunPrompts = function(onFoot: boolean, mine: Model?)
	local seen: { [Model]: boolean } = {}
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		local gunner = car:IsA("Model") and car ~= mine and car:FindFirstChild("GunnerSeat")
		if gunner and gunner:IsA("Seat") and not gunner.Occupant and onFoot and car.PrimaryPart then
			local ownerId = tonumber(car:GetAttribute(Contract.Attributes.OwnerUserId)) or 0
			local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
			if
				isFriend(ownerId)
				and Contract.Units.StudsPerSecondToMph(speed) <= EXIT_MAX_MPH
				and not car:GetAttribute(Contract.Attributes.Wrecked)
			then
				seen[car] = true
				local gunPrompt = gunPrompts[car]
				if not gunPrompt or not gunPrompt.Parent then
					local newPrompt = Instance.new("ProximityPrompt")
					newPrompt.ActionText = "Man the gun"
					newPrompt.ObjectText = "Roof gun"
					newPrompt.KeyboardKeyCode = Enum.KeyCode.Q
					newPrompt.UIOffset = Vector2.new(0, 70)
					newPrompt.MaxActivationDistance = 12
					newPrompt.RequiresLineOfSight = false
					newPrompt.Triggered:Connect(function()
						remote:FireServer("Gun", car)
					end)
					newPrompt.Parent = car.PrimaryPart
					gunPrompts[car] = newPrompt
				end
			end
		end
	end
	for car, gunPrompt in gunPrompts do
		if not seen[car] then
			gunPrompt:Destroy()
			gunPrompts[car] = nil
		end
	end
end

local function updateRidePrompts()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local onFoot = humanoid ~= nil and humanoid.SeatPart == nil and humanoid.Health > 0
	local mine = Contract.GetPlayerCar(player)
	local seen: { [Model]: boolean } = {}
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if car:IsA("Model") and car ~= mine and car.PrimaryPart then
			local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
			local ok = onFoot
				and freeSeats(car) > 0
				and Contract.Units.StudsPerSecondToMph(speed) <= EXIT_MAX_MPH
				and not car:GetAttribute(Contract.Attributes.Wrecked)
			if ok then
				seen[car] = true
				local owner =
					Players:GetPlayerByUserId(tonumber(car:GetAttribute(Contract.Attributes.OwnerUserId)) or 0)
				local free = freeSeats(car)
				-- e.g. "Sam's car · 2 seats free" (kept current while the prompt is up)
				local whose = if owner then `{owner.DisplayName}'s car` else "Car"
				local seatsText = if free == 1 then "1 seat free" else `{free} seats free`
				local label = `{whose} · {seatsText}`
				local ridePrompt = ridePrompts[car]
				if ridePrompt and ridePrompt.Parent then
					ridePrompt.ObjectText = label
				else
					local newPrompt = Instance.new("ProximityPrompt")
					newPrompt.ActionText = "Ride along"
					newPrompt.ObjectText = label
					newPrompt.KeyboardKeyCode = Enum.KeyCode.E
					newPrompt.MaxActivationDistance = 12
					newPrompt.RequiresLineOfSight = false
					newPrompt.Triggered:Connect(function()
						remote:FireServer("Ride", car)
					end)
					newPrompt.Parent = car.PrimaryPart
					ridePrompts[car] = newPrompt
				end
			end
		end
	end
	for car, ridePrompt in ridePrompts do
		if not seen[car] then
			ridePrompt:Destroy()
			ridePrompts[car] = nil
		end
	end
	updateGunPrompts(onFoot, mine)
end

-- Call your car (Abdur 2026-11-27: "when players are out in the world, they can spawn their car
-- again"): on foot, away from your car, C or the CALL CAR button brings a fresh one beside you
-- (Server/PlayerCars "Summon"). A damaged or wrecked car costs CarConfig.RecallCost.
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local SUMMON_KEY = Enum.KeyCode.C
local SUMMON_NEAR = 30 -- studs: closer than this, just walk over and get in
local summonCooldownUntil = 0

local function money(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. out:gsub("^,", "")
end

local function recallCost(): number
	local car = Contract.GetPlayerCar(player)
	if not car then
		return 0
	end
	return CarConfig.RecallCost(
		car:GetAttribute("VehicleId"),
		tonumber(car:GetAttribute("Damage")) or 0,
		car:GetAttribute(Contract.Attributes.Wrecked) == true
	)
end

local function canSummon(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or not root or not root:IsA("BasePart") then
		return false
	end
	if
		player:GetAttribute("InMenu")
		or player:GetAttribute("InTuning")
		or (character :: Model):GetAttribute("Fitting")
	then
		return false
	end
	if (tonumber(player:GetAttribute("AbdurWanted")) or 0) > 0 then
		return false -- no fresh car in the middle of a chase
	end
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if body and not car:GetAttribute(Contract.Attributes.Wrecked) then
		return (body.Position - root.Position).Magnitude > SUMMON_NEAR
	end
	return true
end

local summonButton = Instance.new("TextButton")
summonButton.Name = "CallCar"
summonButton.AnchorPoint = Vector2.new(0.5, 1)
summonButton.Position = UDim2.new(0.5, 0, 1, -190)
summonButton.Size = UDim2.fromOffset(200, 52)
summonButton.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
summonButton.BackgroundTransparency = 0.08
summonButton.TextColor3 = Color3.new(1, 1, 1)
summonButton.Font = Enum.Font.GothamBlack
summonButton.TextSize = 16
summonButton.TextYAlignment = Enum.TextYAlignment.Top
summonButton.Text = ""
summonButton.Visible = false
summonButton.Parent = gui
local summonCorner = Instance.new("UICorner")
summonCorner.CornerRadius = UDim.new(0, 10)
summonCorner.Parent = summonButton
local summonStroke = Instance.new("UIStroke")
summonStroke.Color = Color3.fromRGB(60, 210, 110)
summonStroke.Thickness = 1.5
summonStroke.Transparency = 0.3
summonStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
summonStroke.Parent = summonButton
local summonPadding = Instance.new("UIPadding")
summonPadding.PaddingTop = UDim.new(0, 8)
summonPadding.Parent = summonButton
local summonSub = Instance.new("TextLabel")
summonSub.AnchorPoint = Vector2.new(0.5, 1)
summonSub.Position = UDim2.new(0.5, 0, 1, -6)
summonSub.Size = UDim2.new(1, -12, 0, 14)
summonSub.BackgroundTransparency = 1
summonSub.Font = Enum.Font.GothamMedium
summonSub.TextSize = 12
summonSub.TextColor3 = Color3.fromRGB(190, 196, 206)
summonSub.Text = ""
summonSub.Parent = summonButton
local summonNote = "" -- last failure from the server, shown for a few seconds
local summonNoteUntil = 0

local function summon()
	if not canSummon() or os.clock() < summonCooldownUntil then
		return
	end
	summonCooldownUntil = os.clock() + 8
	remote:FireServer("Summon")
end
summonButton.Activated:Connect(summon)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == SUMMON_KEY and not UserInputService:GetFocusedTextBox() then
		summon()
	end
end)
player:GetAttributeChangedSignal("SummonFailed"):Connect(function()
	local why = player:GetAttribute("SummonFailed")
	if type(why) ~= "string" then
		return
	end
	summonCooldownUntil = 0 -- nothing happened: try again right away
	summonNote = if string.sub(why, 1, 4) == "cash"
		then `Need {money(recallCost())} to repair it`
		else "No room here: step onto open road"
	summonNoteUntil = os.clock() + 3
end)

local function updateSummon()
	local show = canSummon()
	summonButton.Visible = show
	if not show then
		return
	end
	local cost = recallCost()
	local key = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "" else "  [C]"
	local wait = summonCooldownUntil - os.clock()
	summonButton.Text = if wait > 0 then `CALLING…` else `CALL CAR{key}`
	if os.clock() < summonNoteUntil then
		summonSub.Text = summonNote
		summonSub.TextColor3 = Color3.fromRGB(255, 120, 110)
	else
		summonSub.Text = if cost > 0 then `Damaged · repair {money(cost)}` else "Free · car is undamaged"
		summonSub.TextColor3 = if cost > 0 then Color3.fromRGB(255, 196, 90) else Color3.fromRGB(190, 196, 206)
	end
end

task.spawn(function()
	while true do
		task.wait(0.25)
		updatePrompt()
		updateRidePrompts()
		exitButton.Visible = UserInputService.TouchEnabled and (drivingSlowly() or riding())
		updateSummon()
	end
end)
