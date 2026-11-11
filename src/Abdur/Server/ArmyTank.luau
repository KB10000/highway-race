--!strict
-- The army's tank (7 stars): parked in a lane ahead of the player, turret on the road,
-- firing shells. Every shot is telegraphed: a red target ring appears on the road where
-- the shell will land (aimed where the player is heading), then the shell drops and
-- explodes there, so a sharp lane change dodges it. A direct hit slows the car hard.
--
-- Police.luau decides when and where a tank appears (Spawn) and drives Update each tick.
-- Uses the Blender model Assets/Abdur/Vehicles/ArmyTank when imported, else a block tank.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local PoliceCarBuilder = require(script.Parent.PoliceCarBuilder)

local PoliceConfig = Config.Police
local random = Random.new()

local ArmyTank = {}

type Tank = {
	model: Model,
	barrelTip: BasePart,
	expiresAt: number,
	nextShot: number,
}

local tanks: { [Player]: { Tank } } = {}

local OLIVE = Color3.fromRGB(74, 84, 52)
local DARK = Color3.fromRGB(40, 44, 30)

local function block(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = Enum.Material.Metal
	part.Anchored = true
	part.CanCollide = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = model
	return part
end

-- Block tank facing `facing` (the barrel points at the oncoming player).
local function buildBlocks(model: Model, ground: CFrame): BasePart
	local hull = block(model, "Hull", Vector3.new(10, 3.6, 17), ground * CFrame.new(0, 2.6, 0), OLIVE)
	model.PrimaryPart = hull
	for _, side in { -1, 1 } do
		block(model, "Track", Vector3.new(2.4, 2.8, 18), ground * CFrame.new(side * 5.4, 1.4, 0), DARK)
	end
	block(model, "Turret", Vector3.new(6.5, 2.6, 7), ground * CFrame.new(0, 5.7, 1), OLIVE)
	local barrel = block(
		model,
		"Barrel",
		Vector3.new(9, 0.9, 0.9),
		ground * CFrame.new(0, 5.9, -6.5) * CFrame.Angles(0, math.rad(90), 0),
		DARK,
		Enum.PartType.Cylinder
	)
	return barrel
end

-- Puts a tank at `position` (road level) facing `facing`, for `player`'s chase.
function ArmyTank.Spawn(player: Player, position: Vector3, facing: Vector3, folder: Instance)
	local ground = CFrame.lookAt(position, position + facing)
	local model = Instance.new("Model")
	model.Name = "ArmyTank"
	model:SetAttribute("Owner", Names.Owner)
	model:SetAttribute(Names.Attributes.Roadblock, true) -- radar shows it as a block ahead

	local barrelTip: BasePart
	local skin = PoliceCarBuilder.FindSkin("ArmyTank")
	if skin then
		local clone = skin:Clone()
		clone:PivotTo(ground)
		-- However the import is oriented: turn it so the gun (part "Barrel") points the
		-- way we face, and sit its bottom on the road.
		local gun = clone:FindFirstChild("Barrel", true)
		if gun and gun:IsA("BasePart") then
			local box = clone:GetBoundingBox()
			local out = (gun.Position - box.Position) * Vector3.new(1, 0, 1)
			if out.Magnitude > 0.5 then
				local angle = math.atan2(out.Unit:Cross(facing).Y, out.Unit:Dot(facing))
				clone:PivotTo(
					CFrame.new(position) * CFrame.Angles(0, angle, 0) * (CFrame.new(-position) * clone:GetPivot())
				)
			end
		end
		local boxCFrame, boxSize = clone:GetBoundingBox()
		local bottom = boxCFrame.Position.Y - boxSize.Y / 2
		clone:PivotTo(clone:GetPivot() + Vector3.new(0, position.Y - bottom, 0))
		for _, part in clone:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		for _, child in clone:GetChildren() do
			child.Parent = model
		end
		model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart", true)
		local tip = model:FindFirstChild("Barrel", true)
		barrelTip = if tip and tip:IsA("BasePart") then tip else model.PrimaryPart :: BasePart
	else
		barrelTip = buildBlocks(model, ground)
	end
	model.Parent = folder

	local list = tanks[player] or {}
	tanks[player] = list
	table.insert(list, {
		model = model,
		barrelTip = barrelTip,
		expiresAt = os.clock() + PoliceConfig.TankLifetime,
		nextShot = os.clock() + PoliceConfig.TankFirstShotDelay,
	})
end

local function ring(at: Vector3): Part
	local marker = Instance.new("Part")
	marker.Name = "ShellTarget"
	marker.Shape = Enum.PartType.Cylinder
	marker.Size = Vector3.new(0.2, PoliceConfig.ShellBlastRadius * 2, PoliceConfig.ShellBlastRadius * 2)
	marker.CFrame = CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	marker.Color = Color3.fromRGB(255, 40, 30)
	marker.Material = Enum.Material.Neon
	marker.Transparency = 0.55
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker:SetAttribute("Owner", Names.Owner)
	return marker
end

-- One telegraphed shot from `tank` at the player's predicted position.
local function fire(player: Player, tank: Tank, body: BasePart, explode: (Vector3, number, number, Player?) -> ())
	local flat = body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local target = body.Position + flat * PoliceConfig.ShellTelegraph
	target = Vector3.new(target.X, body.Position.Y - 1.5, target.Z)
	local marker = ring(target)
	marker.Parent = tank.model
	TweenService
		:Create(marker, TweenInfo.new(PoliceConfig.ShellTelegraph, Enum.EasingStyle.Linear), { Transparency = 0.15 })
		:Play()

	-- Muzzle flash right away (the shell is in the air for the telegraph time).
	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 200, 120)
	flash.Brightness = 8
	flash.Range = 30
	flash.Parent = tank.barrelTip
	Debris:AddItem(flash, 0.15)
	local smoke = Instance.new("Smoke")
	smoke.Size = 3
	smoke.RiseVelocity = 3
	smoke.Parent = tank.barrelTip
	Debris:AddItem(smoke, 1.2)

	task.delay(PoliceConfig.ShellTelegraph, function()
		marker:Destroy()
		if not tank.model.Parent then
			return
		end
		explode(target, PoliceConfig.ShellBlastRadius, PoliceConfig.ShellBlastPower, nil)
		-- Direct hit on the player: a big slow-down (Nafis's Contract.Explode adds the
		-- real damage once contract v5 is in).
		local car = Contract.GetPlayerCar(player)
		local carBody = car and car.PrimaryPart
		if carBody and (carBody.Position - target).Magnitude <= PoliceConfig.ShellBlastRadius then
			pcall(Contract.SlowCar, player, PoliceConfig.ShellHitSpeedKeep)
		end
	end)
end

-- Fires due shots and removes expired / passed tanks. `along(position)` measures how
-- far along the player's travel direction a position is.
function ArmyTank.Update(
	player: Player,
	body: BasePart,
	now: number,
	along: (Vector3) -> number,
	explode: (Vector3, number, number, Player?) -> ()
)
	local list = tanks[player]
	if not list then
		return
	end
	local playerAlong = along(body.Position)
	for i = #list, 1, -1 do
		local tank = list[i]
		local tankAlong = tank.model.PrimaryPart and along(tank.model.PrimaryPart.Position) or -math.huge
		local passed = playerAlong > tankAlong + 40
		if now >= tank.expiresAt or passed or not tank.model.Parent then
			tank.model:Destroy()
			table.remove(list, i)
			continue
		end
		local gap = tankAlong - playerAlong
		if now >= tank.nextShot and gap > 30 and gap < PoliceConfig.TankRange then
			tank.nextShot = now + random:NextNumber(PoliceConfig.TankFireInterval[1], PoliceConfig.TankFireInterval[2])
			fire(player, tank, body, explode)
		end
	end
end

-- How many tanks this player's chase has on the road.
function ArmyTank.Count(player: Player): number
	local list = tanks[player]
	return if list then #list else 0
end

function ArmyTank.Clear(player: Player)
	local list = tanks[player]
	if list then
		for _, tank in list do
			tank.model:Destroy()
		end
	end
	tanks[player] = nil
end

return ArmyTank
