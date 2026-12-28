-- Spawns each player's car and seats them in it, implements Contract.ResetCar,
-- keeps the Speed attribute up to date, turns client crash reports into
-- Contract.Crash.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local CarBuilder = require(ReplicatedStorage.Nafis.CarBuilder)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Tuning = require(ReplicatedStorage.Nafis.Tuning)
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
-- Side-swipe scrapes (not crashes): Server/CarDamage adds a little damage.
local ScrapeDamage = Instance.new("BindableEvent")
ScrapeDamage.Name = "NafisScrapeDamage"
ScrapeDamage.Parent = game:GetService("ServerStorage")

-- Server -> owning client: cut the car's speed (Contract.SlowCar). The client
-- owns the car's physics, so the speed change has to happen there.
local slowRemote = Instance.new("RemoteEvent")
slowRemote.Name = "Nafis_SlowCar"
slowRemote.Parent = remotes

local DRIVER_HEADROOM = 0.15 -- studs kept between the top of the driver and the roof

local fitDriver: (Model, Model, VehicleSeat, { [Instance]: number }) -> ()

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

-- Puts someone who has just left their seat at `target`, and keeps them there. The player's own
-- client moves their avatar and still thinks it is in the seat when the server moves it: its old
-- position arrives about a quarter second later (more on a slow connection) and put them back in
-- the seat, standing through the roof (Abdur 2026-12-26). So watch for a moment and move them
-- again if that happens. Stops at once if they sit down again, die or respawn.
local STAND_WATCH = 1.5
local function standAt(character: Model, humanoid: Humanoid, seatPosition: Vector3, target: CFrame)
	local clear = (target.Position - seatPosition).Magnitude * 0.5
	character:PivotTo(target)
	local started = os.clock()
	while os.clock() - started < STAND_WATCH do
		task.wait(0.05)
		local root = character:FindFirstChild("HumanoidRootPart")
		if not character.Parent or not root or not root:IsA("BasePart") or humanoid.Health <= 0 then
			return
		end
		if humanoid.SeatPart then
			-- The first moments still show the seat they are leaving.
			if os.clock() - started > 0.3 then
				return
			end
		elseif ((root.Position - seatPosition) * Vector3.new(1, 0, 1)).Magnitude < clear then
			root.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(target)
		end
	end
end

-- Stands a rider up beside the car at their own size (the car is going away, or they got out).
local function dropPassenger(rider: Player, car: Model)
	local character = rider.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end
	local seat = humanoid.SeatPart
	-- Where to stand them, worked out now (the car may be destroyed right after this yields).
	local body = car.PrimaryPart
	local target: CFrame? = nil
	if body then
		local width = car:GetExtentsSize().X
		local side = if seat and body.CFrame:PointToObjectSpace(seat.Position).X > 0 then 1 else -1
		target = body.CFrame * CFrame.new(side * (width / 2 + 2.5), 3, 0)
	end
	local seatPosition = if seat then seat.Position elseif body then body.Position else character:GetPivot().Position
	humanoid.Sit = false
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		if seat:IsA("Seat") and seat.Name == "PassengerSeat" then
			seat.Disabled = true
		end
	end
	task.wait()
	local baseScale = character:GetAttribute("BaseScale")
	if typeof(baseScale) == "number" and math.abs(character:GetScale() - baseScale) > 1e-3 then
		character:ScaleTo(baseScale)
	end
	if target then
		standAt(character, humanoid, seatPosition, target)
	end
end

local function destroyCar(player: Player)
	local car = cars[player]
	if car then
		for _, seat in car:GetChildren() do
			local occupant = seat:IsA("Seat") and seat.Occupant
			local rider = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
			if rider then
				task.spawn(dropPassenger, rider, car)
			end
		end
		car:Destroy()
	end
	cars[player] = nil
	lastAlong[player] = nil
end

-- Gas-station lobbies (plan A17, Nafis): players start at one of two lobbies, picked at
-- random among those with room - the outskirts fuel station beside the highway (7 slots, its
-- apron opens onto the highway) or the city lobby on an East avenue (5 slots). A player keeps
-- their lobby and slot for the session, so respawns put them back there. Both are safe zones.
-- Falls back to the highway start if a lobby's ground can't be found.
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local SafeZones = require(ReplicatedStorage.Nafis.SafeZones)

type Lobby = { name: string, slots: { CFrame } }
local function groundAt(position: Vector3): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { getCarsFolder() }
	local hit = workspace:Raycast(position + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)
	return if hit then hit.Position else nil
end
local function lobbySlots(points: { Vector3 }, facing: Vector3?): { CFrame }
	local slots = {}
	for _, point in points do
		local ground = groundAt(point)
		-- The ray starts 60 studs up, so it can land on a sign, canopy or overpass over the slot
		-- (fuel stations' sign panels, 2026-11-27): then look again from just above the slot.
		if ground and ground.Y > point.Y + 8 then
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { getCarsFolder() }
			local hit = workspace:Raycast(point + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
			ground = if hit then hit.Position else nil
		end
		if ground then
			table.insert(slots, CFrame.lookAt(ground, ground + (facing or Highway.Direction)))
		end
	end
	return slots
end
local lobbies: { Lobby }? = nil
local function buildLobbies(): { Lobby }
	local shoulderEdge = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth
	local outskirts = {}
	for i = 0, 6 do -- between the road and the pumps on fuel station 1's apron (Server/FuelStations)
		local along = 12500 - 36 + 12 * i
		table.insert(outskirts, Highway.Origin + Highway.Direction * along + Highway.GetRight() * (shoulderEdge + 10))
	end
	local city = {}
	-- Abdur's map (2026-11-17): exactly two spawns, this city lobby and the farmland station.
	-- Both same-direction lanes of East avenue 1 over two blocks (20 slots), so the old
	-- third fallback onto the beltway is never needed.
	for _, street in { 4, 5 } do
		for _, lane in { 6, 18 } do
			local cityX = CityLayout.AvenueX("E", 1) + lane
			for i = 0, 4 do -- mid-block, between cross streets 4/5 and 5/6
				table.insert(city, CityLayout.Point(cityX, CityLayout.StreetAlong(street) + 40 + 30 * i))
			end
		end
	end
	local list = {
		{ name = "Outskirts", slots = lobbySlots(outskirts) },
		{ name = "City", slots = lobbySlots(city) },
	}
	for _, lobby in list do
		local first, last = lobby.slots[1], lobby.slots[#lobby.slots]
		if first and last then
			local centre = (first.Position + last.Position) / 2
			SafeZones.Add(
				`Lobby_{lobby.name}`,
				CFrame.lookAt(centre, centre + Highway.Direction),
				Vector3.new(90, 50, 140)
			)
		end
	end
	return list
end
local seats: { [Player]: { lobby: Lobby, slot: number, choice: string? } } = {}

-- Spawn picker (Abdur's Shared/SpawnPoints; Server/Menu sets the player attribute "SpawnChoice"
-- only to a point they've unlocked): the lobby for that point. The city and outskirts lobbies
-- are the two above; any other point's slots are found on first use.
local SpawnPoints = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("SpawnPoints"))
local function lobbyFor(id: string): Lobby?
	for _, lobby in lobbies :: { Lobby } do
		if lobby.name == id then
			return if #lobby.slots > 0 then lobby else nil
		end
	end
	local point = SpawnPoints.Find(id)
	if not point then
		return nil
	end
	local lobby = { name = id, slots = lobbySlots(point.slots, point.facing) }
	if #lobby.slots == 0 then
		return nil -- no ground there (yet): try again next time
	end
	table.insert(lobbies :: { Lobby }, lobby)
	return lobby
end

-- Call your car (Abdur 2026-11-27: "when players are out in the world, they can spawn their
-- car again"): Nafis_CarDoor("Summon") below picks a clear spot beside the player and the
-- next spawn uses it once.
local summonAt: { [Player]: CFrame } = {}

local function pickSpawn(player: Player): CFrame
	-- The opening (Server/Prologue) has its own stretch of road.
	local private = player:GetAttribute("PrologueAt")
	if typeof(private) == "CFrame" then
		return private
	end
	local summoned = summonAt[player]
	if summoned then
		summonAt[player] = nil
		return summoned
	end
	if not lobbies then
		lobbies = buildLobbies()
	end
	local choice = player:GetAttribute("SpawnChoice")
	local chosen: Lobby? = if type(choice) == "string" then lobbyFor(choice) else nil
	local mine = seats[player]
	if mine and mine.choice ~= (if chosen then choice else nil) then
		mine = nil -- picked another spawn in the menu: take a slot there
		seats[player] = nil
	end
	if not mine then
		-- Free slots per lobby; pick a lobby at random, weighted by its free slots.
		local options: { { lobby: Lobby, slot: number } } = {}
		for _, lobby in lobbies :: { Lobby } do
			for slot = 1, #lobby.slots do
				local used = false
				for _, other in seats do
					if other.lobby == lobby and other.slot == slot then
						used = true
						break
					end
				end
				if not used then
					table.insert(options, { lobby = lobby, slot = slot })
				end
			end
		end
		-- Studio tests: player attribute DevLobby = "City" | "Outskirts" forces that lobby.
		local forced = if RunService:IsStudio() then player:GetAttribute("DevLobby") else nil
		-- Abdur: everyone starts in the city; the outskirts station only takes the
		-- overflow once the city lobby is full.
		local preferred = forced
		if not preferred and chosen then
			for _, option in options do
				if option.lobby == chosen then
					preferred = chosen.name
					break
				end
			end
		end
		if not preferred then
			for _, option in options do
				if option.lobby.name == "City" then
					preferred = "City"
					break
				end
			end
		end
		if preferred then
			for i = #options, 1, -1 do
				if options[i].lobby.name ~= preferred then
					table.remove(options, i)
				end
			end
		end
		if #options > 0 then
			mine = options[math.random(1, #options)];
			(mine :: any).choice = if chosen and (mine :: any).lobby == chosen then choice else nil
			seats[player] = mine
			player:SetAttribute("Lobby", (mine :: any).lobby.name)
		end
	end
	if mine then
		return mine.lobby.slots[mine.slot] + Vector3.new(0, 1, 0)
	end
	-- Full (or no ground found): still one of the two lobbies (never the beltway), stacked a
	-- car length behind the city slots.
	local count = 0
	for _ in cars do
		count += 1
	end
	for _, lobby in lobbies :: { Lobby } do
		if lobby.name == "City" and #lobby.slots > 0 then
			local slot = lobby.slots[count % #lobby.slots + 1]
			return slot * CFrame.new(0, 1, 15)
		end
	end
	local position = CityLayout.Point(CityLayout.AvenueX("E", 1) + 6, CityLayout.StreetAlong(4) + 40)
		+ Vector3.new(0, 1, 0)
	return CFrame.lookAt(position, position + Highway.Direction)
end

-- Highest point of a character (head, hair, hats), in world Y. `original` holds
-- each part's real transparency while the character is temporarily hidden.
local function characterTop(character: Model, original: { [Instance]: number }?): number
	local top = -math.huge
	for _, part in character:GetDescendants() do
		local transparency = if part:IsA("BasePart") then (original and original[part]) or part.Transparency else 1
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and transparency < 1 then
			local cf, size = part.CFrame, part.Size
			local halfHeight = math.abs(cf.RightVector.Y) * size.X / 2
				+ math.abs(cf.UpVector.Y) * size.Y / 2
				+ math.abs(cf.LookVector.Y) * size.Z / 2
			top = math.max(top, part.Position.Y + halfHeight)
		end
	end
	return top
end

-- Scales the seated driver so their whole avatar (hats included) fits under the
-- car's roof: every car size, every avatar, nothing pokes out. The avatar's own
-- size is remembered and restored before fitting the next car.
-- `saved` holds the avatar's real transparencies: the caller hides it while fitting.
local function fitToCabin(character: Model, car: Model, seat: VehicleSeat, saved: { [Instance]: number })
	local ceilingPart = car:FindFirstChild("Roof") or car:FindFirstChild("Glass")
	if not ceilingPart or not ceilingPart:IsA("BasePart") then
		return -- placeholder block car: no cabin to fit into
	end
	local baseScale = character:GetAttribute("BaseScale")
	if typeof(baseScale) ~= "number" then
		baseScale = character:GetScale()
		character:SetAttribute("BaseScale", baseScale)
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	-- Scaling a seated avatar keeps the old seat weld, so the avatar floats up.
	-- Stand up, scale, then sit back down so it sits on the seat at its new size.
	local function rescale(scale: number)
		humanoid.Sit = false
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		task.wait()
		character:ScaleTo(scale)
		for _ = 1, 10 do
			if seat.Occupant == humanoid then
				break
			end
			character:PivotTo(seat.CFrame + Vector3.new(0, 2, 0))
			seat:Sit(humanoid)
			task.wait(0.1)
		end
	end

	-- Same player + same car model as before: reuse the size found then (kept on
	-- the Player as a fraction of the avatar's own size, so it survives respawns).
	local player = Players:GetPlayerFromCharacter(character)
	local cacheKey = `FitRatio_{car:GetAttribute("VehicleId")}`
	local cached = player and player:GetAttribute(cacheKey)
	if typeof(cached) == "number" then
		local target = baseScale * cached
		if math.abs(character:GetScale() - target) > 1e-3 then
			rescale(target)
		end
		return
	end

	local seatTop = seat.Position.Y + seat.Size.Y / 2
	local ceiling = ceilingPart.Position.Y - ceilingPart.Size.Y / 2 - DRIVER_HEADROOM
	local room = ceiling - seatTop
	if
		math.abs(character:GetScale() - baseScale) < 1e-3 and (room <= 0 or characterTop(character, saved) <= ceiling)
	then
		if player then
			player:SetAttribute(cacheKey, 1)
		end
		return -- already fits at full size
	end

	if math.abs(character:GetScale() - baseScale) > 1e-3 then
		rescale(baseScale)
	end
	-- Estimate from the full-size seated height, then refine: the seated pose
	-- doesn't shrink exactly in proportion.
	local height = characterTop(character, saved) - seatTop
	local guess = if height > 0 then baseScale * math.clamp(room / height, 0.25, 1) else baseScale
	local low, high = math.max(guess * 0.85, baseScale * 0.25), math.min(guess * 1.2, baseScale)
	for _ = 1, 3 do
		local mid = (low + high) / 2
		rescale(mid)
		if characterTop(character, saved) <= ceiling then
			low = mid
		else
			high = mid
		end
	end
	rescale(low)
	if player then
		player:SetAttribute(cacheKey, low / baseScale)
	end
end

-- Fitting stands the avatar up and sits it back down at each size it tries: flag the
-- character "Fitting" meanwhile, so the out-of-seat safety net (below) and the clients
-- ignore those blips. Nested calls (spawn already sets it) keep the outer flag.
function fitDriver(character: Model, car: Model, seat: VehicleSeat, saved: { [Instance]: number })
	local wasFitting = character:GetAttribute("Fitting")
	character:SetAttribute("Fitting", true)
	local ok, err = pcall(fitToCabin, character, car, seat, saved)
	character:SetAttribute("Fitting", wasFitting == true)
	if not ok then
		warn(`[PlayerCars] fitting the driver failed: {err}`)
	end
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
	-- New roster (2026-11-12): players start with cash and no car. Until they own one there
	-- is nothing to spawn: the menu sends them to the Garage first (attribute "NeedsCar").
	local ownsSelected = data ~= nil
		and CarConfig.Vehicles[data.SelectedCar] ~= nil
		and table.find(data.OwnedCars, data.SelectedCar) ~= nil
	-- The opening lends its own car (Server/Prologue): nothing they own, nothing saved about it.
	local loaner = player:GetAttribute("Prologue") == true
	if not ownsSelected and not loaner then
		local firstOwned = data and data.OwnedCars[1]
		if data and firstOwned and CarConfig.Vehicles[firstOwned] then
			data.SelectedCar = firstOwned
		else
			player:SetAttribute("NeedsCar", true)
			return
		end
	end
	player:SetAttribute("NeedsCar", nil)
	-- Somebody who replays it plays it in the car they have selected, as they built it (still a car
	-- nobody can lose or earn anything with).
	local replayed = player:GetAttribute("PrologueOwn")
	local own = loaner and typeof(replayed) == "string" and CarConfig.Vehicles[replayed] ~= nil
	local vehicleId = if own then replayed :: string elseif loaner then "NissonZed" elseif data then data.SelectedCar else CarConfig.DefaultVehicle
	local vehicle = CarConfig.GetVehicle(vehicleId)

	local colors = CarConfig.PlayerColors
	local paint = data and data.Paint and data.Paint[vehicleId]
	local color = if paint and CarConfig.Paints[paint]
		then CarConfig.Paints[paint]
		else colors[(player.UserId % #colors) + 1]
	if loaner and not own then
		color = Color3.fromRGB(209, 168, 59)
	elseif not loaner then
		player:SetAttribute("SpawnFade", os.clock()) -- Client/LobbyFade: black, then fade in
	end
	-- Passenger seats: the real car's seating minus the driver (the Bastion's gunner seat counts).
	local passengers =
		math.max((tonumber((vehicle :: any).Seats) or 4) - 1 - (if vehicleId == "Bastion" then 1 else 0), 0)
	-- The opening's own look (Assets/Nafis/Vehicles/NissonZed_Prologue) while the game's Zed stays as it is.
	local skinId = CarConfig.SkinFor(vehicleId)
	if loaner and not own and CarBuilder.FindSkin({ "Vehicles", "NissonZed_Prologue" }) then
		skinId = "NissonZed_Prologue"
	end
	local car =
		CarBuilder.BuildPlayerCar(pickSpawn(player), vehicle.Size, color, skinId, passengers)
	car.Name = `PlayerCar_{player.UserId}`
	car:SetAttribute("VehicleId", vehicleId)
	if loaner then
		car:SetAttribute("Loaner", true) -- no saved damage, no records
		car:SetAttribute("OwnLoan", own or nil)
	end
	-- Garage upgrades: read by the client controller (Engine, Grip), CarDamage (Armor)
	-- and nitro (Nitro).
	local levels = (own or not loaner) and data and data.Upgrades and data.Upgrades[vehicleId]
	for _, stat in CarConfig.Upgrades.Stats do
		car:SetAttribute(`Upg{stat}`, levels and levels[stat] or 0)
	end
	-- Tuning shop: stat multipliers + exhaust sound amounts (Shared/Tuning).
	Tuning.ApplyToCar(
		car,
		vehicleId,
		Tuning.Migrate(vehicleId, (own or not loaner) and data and (data :: any).Tune and (data :: any).Tune[vehicleId] or nil)
	)
	-- Bastion (armoured SUV): a roof "TurretMount" attachment and a "GunnerSeat" behind the
	-- driver for the roof gun (turret control / damage come later; SafeZones decides where it
	-- may hurt anyone).
	if vehicleId == "Bastion" then
		local body = car.PrimaryPart
		if body then
			local size = car:GetExtentsSize()
			local mount = Instance.new("Attachment")
			mount.Name = "TurretMount"
			mount.Position = Vector3.new(0, size.Y / 2 + 0.6, size.Z * 0.08)
			mount.Parent = body
			local gunner = Instance.new("Seat")
			gunner.Name = "GunnerSeat"
			gunner.Size = Vector3.new(2, 1, 2)
			gunner.Transparency = 1
			gunner.CanCollide = false
			gunner.Massless = true
			-- Up top in the gun holder, just behind the roof gun (Nafis 2026-11-27); a rider gets
			-- in with the "Man the gun" prompt (Client/CarDoor -> "Gun"), so it starts disabled.
			gunner.CFrame = body.CFrame * CFrame.new(0, size.Y / 2 + 0.3, size.Z * 0.08 + 1.6)
			gunner.CanTouch = false
			gunner.Disabled = true
			gunner.Parent = car
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = body
			weld.Part1 = gunner
			weld.Parent = gunner
			-- Only the owner or the owner's friends may man the gun (docs/turret-security):
			-- anyone else who ends up in the seat is stood straight back up.
			local owner = player
			gunner:GetPropertyChangedSignal("Occupant"):Connect(function()
				local occupant = gunner.Occupant
				local rider = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
				if not occupant or rider == owner then
					return
				end
				local allowed = false
				if rider then
					local ok, isFriend = pcall(function()
						return rider:IsFriendsWith(owner.UserId)
					end)
					allowed = ok and isFriend == true
				end
				if not allowed and gunner.Occupant == occupant then
					occupant.Sit = false
					local seatWeld = gunner:FindFirstChild("SeatWeld")
					if seatWeld then
						seatWeld:Destroy()
					end
				end
			end)
			car:SetAttribute("HasTurret", true)
		end
	end
	car:SetAttribute(Contract.Attributes.OwnerUserId, player.UserId)
	car:SetAttribute(Contract.Attributes.Speed, 0)
	if loaner then
		-- What it is, is told to its own client only (LoanerId -> VehicleId in Client/Prologue):
		-- the achievements for driving better cars are for cars people bought.
		car:SetAttribute("LoanerId", vehicleId)
		car:SetAttribute("VehicleId", nil)
	end
	car:SetAttribute("SpawnedAt", os.clock()) -- Server/CarDamage: no damage for the first moments
	car:SetAttribute("Owner", "Nafis")
	-- The prologue's loaner is nobody's car as far as the server goes: no scoring, police, quests,
	-- records or run summary ever finds it. Its own client tags it a PlayerCar (Client/Prologue).
	CollectionService:AddTag(car, if loaner then "LoanerCar" else Contract.Tags.PlayerCar)
	-- Streaming (LihFolk "Vehicles and StreamingEnabled"): other players get the car whole or not
	-- at all (Atomic), and the driver's own car is persistent for them, so it never streams out
	-- from under them and is on their client before they are seated. Plain Atomic without the
	-- persistent driver left them standing beside it, shrunk (2026-11-26).
	car.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	car:AddPersistentPlayer(player)
	car.Parent = getCarsFolder()
	cars[player] = car
	-- Give the driver's client a moment to receive the car (and the ground around it) first.
	local spawnAt = car:GetPivot().Position
	pcall(player.RequestStreamAroundAsync, player, spawnAt, 3)
	task.wait(0.3)
	if car.Parent == nil or cars[player] ~= car then
		return
	end

	local body = car.PrimaryPart
	local seat = car:FindFirstChildOfClass("VehicleSeat")
	if not seat then
		return
	end
	-- Sit can be ignored while the humanoid is still leaving the old car's seat
	-- (ResetCar destroys it the same frame), so retry until the player is in.
	task.spawn(function()
		-- Hide the avatar and flag it as "Fitting" until it's seated at the right
		-- size, so neither the avatar nor the camera visibly jumps in and out while
		-- the size is worked out (clients ignore seat changes while Fitting is set).
		local saved: { [Instance]: number } = {}
		character:SetAttribute("Fitting", true)
		for _, item in character:GetDescendants() do
			if item:IsA("BasePart") or item:IsA("Decal") then
				saved[item] = item.Transparency
				item.Transparency = 1
			end
		end
		local function reveal()
			for item, transparency in saved do
				if item.Parent then
					(item :: any).Transparency = transparency
				end
			end
			character:SetAttribute("Fitting", false)
		end

		for _ = 1, 10 do
			if not car.Parent or humanoid.Health <= 0 or player.Character ~= character then
				reveal()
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
			-- Couldn't seat them: park the car and stand them beside it at full size, so the
			-- "Get in" prompt works instead of leaving them stuck outside, shrunk.
			warn(`[PlayerCars] Couldn't seat {player.Name} in their car; parked it for them`)
			if body and car.Parent then
				body.AssemblyLinearVelocity = Vector3.zero
				body.Anchored = true
				car:SetAttribute("Parked", true)
			end
			local baseScale = character:GetAttribute("BaseScale")
			if typeof(baseScale) == "number" and math.abs(character:GetScale() - baseScale) > 1e-3 then
				character:ScaleTo(baseScale)
			end
		else
			fitDriver(character, car, seat, saved)
		end
		reveal()
		-- (Project EXOTIC: not while the server drives the car; it hands ownership back itself)
		if body and car.Parent and not car:GetAttribute("ExoticServerDrive") then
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
		-- Spike strips are the only caller today: a spike hit bursts the tyres too.
		-- (Police can call Contract.BlowTyres directly instead.)
		Contract.BlowTyres(player)
	end
end)

-- Getting out of / back into your car (docs/design-get-in-out.md, steps 1 + 2).
-- Client -> server Nafis_CarDoor("Exit" | "Enter"). Exit: own car, under 5 mph, not wanted,
-- not wrecked -> stand up beside the driver door at full size; the car parks (anchored,
-- "Parked"). Enter: own parked car within reach -> sit back in and fit as at spawn.
local EXIT_MAX_MPH = 5
local ENTER_REACH = 14
local doorRemote = Instance.new("RemoteEvent")
doorRemote.Name = "Nafis_CarDoor"
doorRemote.Parent = remotes
local lastDoor: { [Player]: number } = {}
-- lihfolk-ignore: remote-unvalidated-args (action is checked against "Exit" / "Enter" on the first line)
-- Riding along (Nafis 2026-11-27): "Ride" + another player's car model -> a free passenger seat
-- (seats match the real car). "Exit" while riding -> stand up beside the car. The car owner
-- drives; riders only sit, fitted to the cabin like the driver.
local function isPlayerCar(car: any): boolean
	if
		typeof(car) ~= "Instance"
		or not car:IsA("Model")
		or not CollectionService:HasTag(car, Contract.Tags.PlayerCar)
	then
		return false
	end
	for _, owned in cars do
		if owned == car then
			return true
		end
	end
	return false
end
local function ride(player: Player, car: Model)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or not root then
		return
	end
	if cars[player] == car or car:GetAttribute(Contract.Attributes.Wrecked) or character:GetAttribute("Fitting") then
		return
	end
	local body = car.PrimaryPart
	if not body or ((root :: BasePart).Position - body.Position).Magnitude > ENTER_REACH + 4 then
		return
	end
	local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
	if Contract.Units.StudsPerSecondToMph(speed) > EXIT_MAX_MPH then
		return -- hop in only while it's stopped
	end
	-- First free passenger seat (front passenger first).
	local free: Seat? = nil
	for _, s in car:GetChildren() do
		if s:IsA("Seat") and s.Name == "PassengerSeat" and not s.Occupant and not s:GetAttribute("Reserved") then
			if
				not free
				or (tonumber(s:GetAttribute("SeatIndex")) or 99) < (tonumber(free:GetAttribute("SeatIndex")) or 99)
			then
				free = s
			end
		end
	end
	if not free then
		return
	end
	local seat = free :: Seat
	-- Held for this rider while they're sat (two riders at once never pick the same seat), and
	-- the car streams to them like the driver's own, so it never streams out from under them.
	seat:SetAttribute("Reserved", player.UserId)
	car:AddPersistentPlayer(player)
	seat.Disabled = false
	for _ = 1, 10 do
		if seat.Occupant == humanoid or not car.Parent then
			break
		end
		character:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
		seat:Sit(humanoid)
		task.wait(0.2)
	end
	seat:SetAttribute("Reserved", nil)
	if seat.Occupant ~= humanoid then
		seat.Disabled = true
		if car.Parent then
			car:RemovePersistentPlayer(player)
		end
		return
	end
	fitDriver(character, car, seat :: any, {})
	-- Free the seat again when they leave it.
	local conn
	conn = seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if seat.Occupant ~= humanoid then
			conn:Disconnect()
			seat.Disabled = true
			if car.Parent and player.Parent then
				car:RemovePersistentPlayer(player)
			end
			-- Jumped out (Space) instead of F: back to their own size.
			local baseScale = character:GetAttribute("BaseScale")
			if
				character.Parent
				and not humanoid.SeatPart
				and typeof(baseScale) == "number"
				and math.abs(character:GetScale() - baseScale) > 1e-3
			then
				character:ScaleTo(baseScale)
			end
		end
	end)
end

-- "Summon": on foot out in the world (not in the menu, not seated, not wanted), get your
-- car back right beside you - the old one (parked or lost somewhere) is removed and a fresh
-- one spawns with you in it. Needs a clear, flat spot within a few car lengths.
local SUMMON_COOLDOWN = 8
local lastSummon: { [Player]: number } = {}
local function summonSpot(character: Model, root: BasePart): CFrame?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, getCarsFolder() }
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { character, getCarsFolder() }
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local side = look:Cross(Vector3.yAxis)
	for _, offset in { side * 9, -side * 9, look * 12, -look * 12, side * 16, -side * 16 } do
		local at = root.Position + offset
		local hit = workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), params)
		if hit and hit.Normal.Y > 0.85 and math.abs(hit.Position.Y - root.Position.Y) < 8 then
			local spot = CFrame.lookAt(hit.Position, hit.Position + look)
			local blocking = false
			for _, part in workspace:GetPartBoundsInBox(spot * CFrame.new(0, 3.5, 0), Vector3.new(8, 5, 16), overlap) do
				if part.CanCollide then
					blocking = true
					break
				end
			end
			if not blocking then
				return spot + Vector3.new(0, 1, 0)
			end
		end
	end
	return nil
end

-- lihfolk-ignore: remote-unvalidated-args (action is compared to fixed strings; target goes through isPlayerCar)
doorRemote.OnServerEvent:Connect(function(player: Player, action: any, target: any)
	if action == "Summon" then
		local now = os.clock()
		if now - (lastSummon[player] or -math.huge) < SUMMON_COOLDOWN then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not character or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
			return
		end
		if not root or not root:IsA("BasePart") or character:GetAttribute("Fitting") then
			return
		end
		if player:GetAttribute("InMenu") or Contract.IsWanted(player) then
			return
		end
		local spot = summonSpot(character, root)
		if not spot then
			player:SetAttribute("SummonFailed", `room:{os.clock()}`) -- Client/CarDoor: "no room here"
			return
		end
		-- Free: the car comes back as damaged as it was (Abdur 2026-12-22). Fixing it is paid
		-- for at a tune shop (Abdur/Server/CarRepair, same CarConfig.RecallCost prices).
		player:SetAttribute("SummonFailed", nil)
		lastSummon[player] = now
		summonAt[player] = spot
		Contract.ResetCar(player)
		return
	end
	if action == "Ride" then
		local now = os.clock()
		if now - (lastDoor[player] or 0) < 0.5 or not isPlayerCar(target) then
			return
		end
		lastDoor[player] = now
		ride(player, target :: Model)
		return
	end
	if action == "Gun" then
		-- Man the armoured SUV's roof gun: the owner's friends only (docs/turret-security).
		-- While someone is up there only they can fire; the driver fires when it's empty.
		local now = os.clock()
		if now - (lastDoor[player] or 0) < 0.5 or not isPlayerCar(target) then
			return
		end
		lastDoor[player] = now
		local car = target :: Model
		local gunner = car:FindFirstChild("GunnerSeat")
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local body = car.PrimaryPart
		local owner = Players:GetPlayerByUserId(tonumber(car:GetAttribute(Contract.Attributes.OwnerUserId)) or 0)
		if not gunner or not gunner:IsA("Seat") or gunner.Occupant or not humanoid or humanoid.SeatPart then
			return
		end
		if not owner or owner == player or not body or not root or humanoid.Health <= 0 then
			return
		end
		if ((root :: BasePart).Position - body.Position).Magnitude > ENTER_REACH + 4 then
			return
		end
		local ok, isFriend = pcall(function()
			return player:IsFriendsWith(owner.UserId)
		end)
		if not (ok and isFriend) then
			return
		end
		gunner.Disabled = false
		for _ = 1, 10 do
			if gunner.Occupant == humanoid then
				break
			end
			(character :: Model):PivotTo(gunner.CFrame + Vector3.new(0, 3, 0))
			gunner:Sit(humanoid)
			task.wait(0.2)
		end
		if gunner.Occupant ~= humanoid then
			gunner.Disabled = true
			return
		end
		local conn
		conn = gunner:GetPropertyChangedSignal("Occupant"):Connect(function()
			if gunner.Occupant ~= humanoid then
				conn:Disconnect()
				gunner.Disabled = true
			end
		end)
		return
	end
	if action == "Exit" then
		-- Riding in someone else's car: just get out (any speed under the exit limit).
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local seatPart = humanoid and humanoid.SeatPart
		if
			seatPart
			and seatPart:IsA("Seat")
			and (seatPart.Name == "PassengerSeat" or seatPart.Name == "GunnerSeat")
		then
			local car = seatPart.Parent :: Model
			local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
			if Contract.Units.StudsPerSecondToMph(speed) <= EXIT_MAX_MPH then
				dropPassenger(player, car)
			end
			return
		end
	end
	if action ~= "Exit" and action ~= "Enter" then
		return
	end
	local now = os.clock()
	if now - (lastDoor[player] or 0) < 0.5 then
		return
	end
	lastDoor[player] = now
	local car = cars[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = car and car:FindFirstChildOfClass("VehicleSeat")
	local body = car and car.PrimaryPart
	if not car or not character or not humanoid or humanoid.Health <= 0 or not seat or not body then
		return
	end
	if car:GetAttribute(Contract.Attributes.Wrecked) or character:GetAttribute("Fitting") then
		return
	end
	if action == "Exit" then
		local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
		if humanoid.SeatPart ~= seat or Contract.Units.StudsPerSecondToMph(speed) > EXIT_MAX_MPH then
			return
		end
		if Contract.IsWanted(player) then
			return -- no bailing out of a chase
		end
		humanoid.Sit = false
		local seatWeld = seat:FindFirstChild("SeatWeld")
		if seatWeld then
			seatWeld:Destroy()
		end
		body.AssemblyLinearVelocity = Vector3.zero
		body.Anchored = true
		car:SetAttribute(Contract.Attributes.Speed, 0)
		car:SetAttribute("Parked", true)
		task.wait()
		local baseScale = character:GetAttribute("BaseScale")
		if typeof(baseScale) == "number" and math.abs(character:GetScale() - baseScale) > 1e-3 then
			character:ScaleTo(baseScale)
		end
		local width = car:GetExtentsSize().X
		standAt(character, humanoid, seat.Position, seat.CFrame * CFrame.new(-(width / 2 + 2.5), 2, 0))
	else
		if humanoid.SeatPart then
			return -- already sitting somewhere (any own car you stand next to can be entered)
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or (root.Position - seat.Position).Magnitude > ENTER_REACH then
			return
		end
		if car:GetAttribute("ExoticServerDrive") then
			return -- Project EXOTIC: the server is moving this car right now
		end
		body.Anchored = false
		car:SetAttribute("Parked", nil)
		pcall(body.SetNetworkOwner, body, player)
		for _ = 1, 10 do
			if seat.Occupant == humanoid then
				break
			end
			character:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
			seat:Sit(humanoid)
			task.wait(0.2)
		end
		if seat.Occupant == humanoid then
			fitDriver(character, car, seat, {})
		end
	end
end)
Players.PlayerRemoving:Connect(function(player)
	lastDoor[player] = nil
	lastSummon[player] = nil
	summonAt[player] = nil
end)

-- Client -> server: my wrecked car has come to rest. "Recovered": the client set it back
-- on its wheels where it lies and the player drives on (no reset, Nafis 2026-11-10), so
-- clear Wrecked. "Reset": it fell off the map, respawn it.
local wreckDoneRemote = Instance.new("RemoteEvent")
wreckDoneRemote.Name = "Nafis_WreckDone"
wreckDoneRemote.Parent = remotes
-- lihfolk-ignore: remote-unvalidated-args (outcome is checked against its 2 allowed values on the first line)
wreckDoneRemote.OnServerEvent:Connect(function(player: Player, outcome: any)
	if outcome ~= "Recovered" and outcome ~= "Reset" then
		return
	end
	local car = cars[player]
	if not car or not car:GetAttribute(Contract.Attributes.Wrecked) then
		return
	end
	if outcome == "Recovered" then
		car:SetAttribute(Contract.Attributes.Wrecked, nil)
	else
		-- Fell off the map: a death like any other (Abdur 2026-12-22), so the death scene plays
		-- and CharacterAdded spawns the new car. DeathBy / DeathByAt name it for Client/Aftermath.
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			player:SetAttribute("DeathBy", "FALL")
			player:SetAttribute("DeathByAt", workspace:GetServerTimeNow())
			humanoid.Health = 0
		else
			Contract.ResetCar(player)
		end
	end
end)

-- mph / point / into: how hard and where on the car (its own space), for the damage and dents.
-- lihfolk-ignore: remote-unvalidated-args (wrecked is checked against its 3 allowed values on the first line)
crashRemote.OnServerEvent:Connect(function(player: Player, hit: any, wrecked: any, mph: any, point: any, into: any)
	if wrecked ~= true and wrecked ~= false and wrecked ~= "scrape" then
		return
	end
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
	if wrecked == true then
		car:SetAttribute(Contract.Attributes.Wrecked, true) -- even inside the cooldown
	end
	local now = os.clock()
	if wrecked == "scrape" then
		-- A side-swipe while slipping between cars (Client/CarController): a little damage
		-- (Server/CarDamage), but not a crash, so the combo survives.
		if not lastCrash[player] or now - lastCrash[player] >= CarConfig.Crash.Cooldown then
			lastCrash[player] = now
			ScrapeDamage:Fire(player)
		end
		return
	end
	if lastCrash[player] and now - lastCrash[player] < CarConfig.Crash.Cooldown then
		return
	end
	lastCrash[player] = now
	local impact = nil
	if typeof(mph) == "number" and mph == mph then
		impact = { mph = math.clamp(mph, 10, 250), point = point, into = into } -- CarDamage checks the vectors
	end
	(Contract.Crash :: any):Fire(player, hit, impact)
end)

-- Safety net for a driver who ends up out of their seat by any way other than the
-- Exit button (a fit that couldn't re-seat them, a lost seat weld): Abdur 2026-11-27
-- saw a shrunk avatar standing beside a car that still drove from his keys. Once the
-- avatar has been out of the driver seat a moment (and the server isn't fitting it),
-- give it its own size back and park the car, so it stops and "Get in" works.
local OUT_OF_SEAT_GRACE = 0.4
local function settleDriverOutside(player: Player, character: Model, humanoid: Humanoid)
	if player.Character ~= character or humanoid.Health <= 0 or character:GetAttribute("Fitting") then
		return
	end
	local car = cars[player]
	local seat = car and car:FindFirstChildOfClass("VehicleSeat")
	if humanoid.SeatPart and humanoid.SeatPart == seat then
		-- Back in their own driver seat: a car parked by this safety net must drive again.
		-- (Play test 2026-12-13: on a reset the old car's seat change was settled after the
		-- new car was already theirs, which parked the new car with the driver sat in it,
		-- frozen at 0 mph. Busts, garage swaps and unstick all reset this way.)
		local parkedBody = car and car.PrimaryPart
		if car and parkedBody and car:GetAttribute("Parked") and not car:GetAttribute(Contract.Attributes.Wrecked) then
			parkedBody.Anchored = false
			car:SetAttribute("Parked", nil)
			if not car:GetAttribute("ExoticServerDrive") then -- H4: the server drives exotics then
				pcall(parkedBody.SetNetworkOwner, parkedBody, player)
			end
		end
		return -- driving normally
	end
	if not humanoid.SeatPart then
		local baseScale = character:GetAttribute("BaseScale")
		if typeof(baseScale) == "number" and math.abs(character:GetScale() - baseScale) > 1e-3 then
			character:ScaleTo(baseScale)
		end
	end
	local body = car and car.PrimaryPart
	if car and body and not car:GetAttribute("Parked") then
		body.AssemblyLinearVelocity = Vector3.zero
		body.AssemblyAngularVelocity = Vector3.zero
		body.Anchored = true
		car:SetAttribute(Contract.Attributes.Speed, 0)
		car:SetAttribute("Parked", true)
	end
end

local function watchDriverSeat(player: Player, character: Model, humanoid: Humanoid)
	local pending = 0
	local function schedule()
		pending += 1
		local mine = pending
		task.delay(OUT_OF_SEAT_GRACE, function()
			if mine == pending then
				settleDriverOutside(player, character, humanoid)
			end
		end)
	end
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(schedule)
	character:GetAttributeChangedSignal("Fitting"):Connect(schedule)
end

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	watchDriverSeat(player, character, humanoid)
	humanoid.Died:Connect(function()
		if cars[player] then
			destroyCar(player)
		end
	end)
	character:WaitForChild("HumanoidRootPart", 10)
	PlayerData.WaitForData(player) -- so the car matches their selected vehicle
	-- Main menu (Server/Menu + Client/MainMenu): no car until the player presses PLAY.
	while player.Parent and player:GetAttribute("InMenu") do
		task.wait(0.1)
	end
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
	seats[player] = nil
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
		-- Driving speed = motion along the car's heading (flattened). A blast or crash that
		-- flings the car sideways isn't driving speed: raw velocity showed 467 mph on a
		-- 215 mph car after an explosion in Nafis's 2026-11-11 run (HUD, scoring, police).
		local velocity = body.AssemblyLinearVelocity
		local look = body.CFrame.LookVector
		local heading = Vector3.new(look.X, 0, look.Z)
		local speed = if heading.Magnitude > 0.2
			then math.abs(Vector3.new(velocity.X, 0, velocity.Z):Dot(heading.Unit))
			else 0 -- nose straight up/down: tumbling, not driving
		if not car:GetAttribute("Loaner") then -- the opening's car earns no missions, miles or records
			car:SetAttribute(Contract.Attributes.Speed, speed)
		end

		local along = Highway.GetDistanceAlong(body.Position)
		-- (The beltway is a closed loop now: no wrap teleport, so no CarTeleported.)
		lastAlong[player] = along
	end
end)
