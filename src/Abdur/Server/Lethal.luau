--!strict
-- Weapon hits on a player's car (officers' guns, tank missiles, UFO lasers). Each hit adds
-- car Damage through Nafis's CarDamage (Fire on ServerStorage.NafisAddDamage, so his armour
-- and damage visuals apply). A weapon hit that takes the car to full damage destroys it:
-- the car blows up and the driver dies. Never inside a safe zone (spawn lobbies, garages).
--
-- Death causes (Abdur 2026-11-25: "DEATH BY <cause>" before respawning): every death sets
-- Player attributes DeathBy ("MISSILE", "POLICE", "UFO LASER", "SPIKES", "CRASH" ...) and
-- DeathByAt (server time) just before the driver dies, for the local Aftermath camera. A
-- weapon kill names its weapon; any other death names the latest hazard noted in the last
-- NOTE_WINDOW seconds (a weapon hit, a spike strip, a crash).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local SafeZones = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("SafeZones"))
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))
local Config = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config")) :: any

local Lethal = {}

local NOTE_WINDOW = 8 -- seconds a noted hazard still names a death

local dying: { [Player]: boolean } = {}
local notes: { [Player]: { cause: string, at: number } } = {}

local function damageOf(car: Model): number
	return tonumber(car:GetAttribute("Damage")) or 0
end

-- Names what is about to kill `player` (read by the driver's Aftermath camera).
function Lethal.MarkDeath(player: Player, cause: string)
	player:SetAttribute(Names.Attributes.DeathBy, cause)
	player:SetAttribute(Names.Attributes.DeathByAt, workspace:GetServerTimeNow())
end

-- Remembers the latest hazard that hit `player`, in case it leads to a death.
function Lethal.Note(player: Player, cause: string)
	notes[player] = { cause = cause, at = os.clock() }
end

local function destroy(player: Player, car: Model, body: BasePart, cause: string)
	if dying[player] then
		return
	end
	dying[player] = true
	Lethal.MarkDeath(player, cause)
	Contract.Explode(body.Position, 22, 60000, nil)
	-- Everybody in it goes (the gunner and passengers too).
	for _, other in Players:GetPlayers() do
		local rider = other ~= player and other.Character and other.Character:FindFirstChildOfClass("Humanoid")
		if rider and rider.SeatPart and rider.SeatPart:IsDescendantOf(car) then
			Lethal.MarkDeath(other, cause)
			rider.Health = 0
		end
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0 -- PlayerCars removes the car when the driver dies
	elseif car.Parent then
		car:Destroy()
	end
	task.delay(3, function()
		dying[player] = nil
	end)
end

-- `amount` = car damage (0..1 is a fresh car to totalled; armour reduces it). `cause`
-- names the weapon on the death card (default "POLICE"). `from` = where the shot came
-- from: the armour shield shows on that side of the car (Client/HitShield).
function Lethal.Hurt(player: Player, amount: number, cause: string?, from: Vector3?)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body or dying[player] or SafeZones.IsSafe(body.Position) then
		return
	end
	local weapon = cause or "POLICE"
	Lethal.Note(player, weapon)
	if from then
		-- (a hair of difference each time, so two shots from the same spot both count as a change)
		car:SetAttribute("AbdurHitFrom", from + Vector3.new(0, os.clock() % 1 * 0.01, 0))
	end
	local event = ServerStorage:FindFirstChild("NafisAddDamage")
	if event and event:IsA("BindableEvent") then
		event:Fire(player, amount)
	else
		car:SetAttribute("Damage", math.clamp(damageOf(car) + amount, 0, 1))
	end
	-- Bindable handlers may run deferred: check once they have.
	task.delay(0.1, function()
		if car.Parent and body.Parent and damageOf(car) >= 0.999 then
			destroy(player, car, body, weapon)
		end
	end)
end

-- Any other death (wrecked and blown up, fell off, reset): name the latest noted hazard.
local function watchCharacter(player: Player, character: Model)
	-- A short respawn must not carry over an old spike or weapon hit.
	notes[player] = nil
	player:SetAttribute(Names.Attributes.DeathByAt, nil)
	player:SetAttribute(Names.Attributes.DeathBy, nil)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.Died:Connect(function()
		if player.Character ~= character then
			return
		end
		local at = player:GetAttribute(Names.Attributes.DeathByAt)
		if typeof(at) == "number" and workspace:GetServerTimeNow() - at < 1 then
			return -- already named (weapon kill, abduction)
		end
		local note = notes[player]
		if note and os.clock() - note.at <= NOTE_WINDOW then
			Lethal.MarkDeath(player, note.cause)
		end
		-- Every death goes up in a blast the other players see too (Abdur 2026-12-22). Looks
		-- only: no shove and no damage, so a reset can't be used as a bomb.
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and root.Position.Y > workspace.FallenPartsDestroyHeight + 30 then
			local blast = Instance.new("Explosion")
			blast.BlastPressure = 0
			blast.DestroyJointRadiusPercent = 0
			blast.ExplosionType = Enum.ExplosionType.NoCraters
			blast.BlastRadius = 14
			blast.Position = root.Position
			blast.Parent = workspace
		end
	end)
end

-- Totalled (Abdur 2026-12-22): a car already at 100% damage (black smoke) blows up on its next
-- hard wreck. Bumps and scrapes never do it, and nor does the wreck that fills the damage.
local function watchCar(car: Instance)
	if not car:IsA("Model") then
		return
	end
	local fullAt: number? = nil
	car:GetAttributeChangedSignal("Damage"):Connect(function()
		fullAt = if damageOf(car) >= 0.999 then fullAt or os.clock() else nil
	end)
	car:GetAttributeChangedSignal(Contract.Attributes.Wrecked):Connect(function()
		if not Config.Police.TotalledDies or not car:GetAttribute(Contract.Attributes.Wrecked) then
			return
		end
		local owner = Contract.GetCarOwner(car)
		local body = car.PrimaryPart
		if not fullAt or os.clock() - fullAt < 1.5 or not owner or not body or SafeZones.IsSafe(body.Position) then
			return
		end
		task.wait(0.25) -- let the hit be seen
		if car.Parent and body.Parent and Contract.GetPlayerCar(owner) == car then
			destroy(owner, car, body, "CRASH")
		end
	end)
end
CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(watchCar)
for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
	watchCar(car)
end

Contract.Crash:Connect(function(player)
	Lethal.Note(player, "CRASH")
end)

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

Players.PlayerRemoving:Connect(function(player)
	dying[player] = nil
	notes[player] = nil
end)

return Lethal
