--!strict
-- Police / SWAT / army people as normal Roblox R15 characters (no Blender figures).
-- Each outfit (Config.NpcOutfits: County, Sheriff, State, Swat, Army) is built once at
-- server start with Players:CreateHumanoidModelFromDescription: uniform colours on the
-- body, optional catalog Shirt / Pants / hat ids, plus simple gear made of parts (police
-- cap, SWAT / army helmet and vest). Callers get clones:
--   NpcRigs.Standing(outfit, groundCFrame, aiming) - on foot (roadblocks, officers out
--     of their car); `aiming` raises the right arm with a pistol / rifle.
--   NpcRigs.Driver(outfit) - upper body only, for sitting behind a cruiser's wheel.
-- Both return nil until that outfit has finished building (callers fall back).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)

local NpcRigs = {}

local templates: { [string]: Model } = {}
local random = Random.new()

local SKIN_TONES = {
	Color3.fromRGB(255, 220, 190),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 140, 100),
	Color3.fromRGB(160, 105, 70),
	Color3.fromRGB(110, 72, 48),
	Color3.fromRGB(80, 52, 36),
}
local LEGS = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function gear(
	parent: Model,
	attachTo: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	shape: Enum.PartType?
)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	if shape then
		part.Shape = shape
	end
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = attachTo.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = attachTo
	weld.Part1 = part
	weld.Parent = part
	part.Parent = parent
	return part
end

local function build(id: string, outfit: any): Model?
	local description = Instance.new("HumanoidDescription")
	local skin = SKIN_TONES[2]
	local shirt, pants = rgb(outfit.Shirt), rgb(outfit.Pants)
	description.HeadColor = skin
	description.TorsoColor = shirt
	description.LeftArmColor = shirt
	description.RightArmColor = shirt
	description.LeftLegColor = pants
	description.RightLegColor = pants
	if (outfit.ShirtId or 0) > 0 then
		description.Shirt = outfit.ShirtId
	end
	if (outfit.PantsId or 0) > 0 then
		description.Pants = outfit.PantsId
	end
	if (outfit.HatId or 0) > 0 then
		description.HatAccessory = tostring(outfit.HatId)
	end
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn(`[NpcRigs] {id}: could not build a rig ({model})`)
		return nil
	end
	model.Name = `{id}Officer`
	model:SetAttribute("Owner", Names.Owner)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.BreakJointsOnDeath = false
	end
	local head = model:FindFirstChild("Head") :: BasePart?
	local torso = model:FindFirstChild("UpperTorso") :: BasePart?
	local gearColor = rgb(outfit.Gear or outfit.Pants)
	if head and (outfit.HatId or 0) == 0 then
		local h = head.Size.Y
		if outfit.Helmet then
			gear(
				model,
				head,
				"Helmet",
				Vector3.new(1.35, 0.75, 1.35) * (h / 1.2),
				CFrame.new(0, h * 0.42, 0),
				gearColor,
				Enum.PartType.Ball
			)
		else
			-- Peaked police cap.
			gear(
				model,
				head,
				"Cap",
				Vector3.new(0.35, 1.3, 1.3) * (h / 1.2),
				CFrame.new(0, h * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
				gearColor,
				Enum.PartType.Cylinder
			)
			gear(
				model,
				head,
				"Peak",
				Vector3.new(1.0, 0.08, 0.45) * (h / 1.2),
				CFrame.new(0, h * 0.36, -h * 0.55),
				Color3.fromRGB(15, 15, 18)
			)
		end
	end
	if torso and outfit.Vest then
		gear(
			model,
			torso,
			"Vest",
			torso.Size * Vector3.new(1.08, 0.9, 1.25),
			CFrame.new(0, -torso.Size.Y * 0.03, 0),
			gearColor
		)
	end
	if torso and outfit.Badge then
		gear(
			model,
			torso,
			"Badge",
			Vector3.new(0.25, 0.25, 0.05),
			CFrame.new(-torso.Size.X * 0.25, torso.Size.Y * 0.2, -torso.Size.Z / 2 - 0.03),
			Color3.fromRGB(230, 190, 60)
		)
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	return model
end

function NpcRigs.Start()
	for id, outfit in Config.NpcOutfits do
		task.spawn(function()
			local model = build(id, outfit)
			if model then
				templates[id] = model
			end
		end)
	end
end

local function cloneOf(outfit: string): Model?
	local template = templates[outfit] or templates.County
	if not template then
		return nil
	end
	local model = template:Clone()
	-- Everyone gets their own face colour.
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		head.Color = SKIN_TONES[random:NextInteger(1, #SKIN_TONES)]
	end
	return model
end

-- On foot at `ground` (feet on that point, facing its LookVector).
function NpcRigs.Standing(outfit: string, ground: CFrame, aiming: boolean): Model?
	local model = cloneOf(outfit)
	if not model then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		model:Destroy()
		return nil
	end
	root.Anchored = true
	model.PrimaryPart = root
	model:PivotTo(ground + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	-- Everyone on foot carries a pistol (SWAT / army a rifle), held along the arm.
	local hand = model:FindFirstChild("RightHand") :: BasePart?
	if hand then
		local long = outfit == "Army" or outfit == "Swat"
		local length = if long then 2.2 else 0.9
		-- Pointing along the arm (down the arm = -Y of the hand).
		local along = CFrame.Angles(math.rad(-90), 0, 0) * CFrame.new(0, 0, -length / 2 + 0.2)
		gear(model, hand, "Gun", Vector3.new(0.22, 0.35, length), along, Color3.fromRGB(20, 20, 22))
	end
	NpcRigs.Aim(model, aiming)
	return model
end

-- Raises the right arm straight out ahead (aiming) or lets it hang.
function NpcRigs.Aim(model: Model, aiming: boolean)
	local torso = model:FindFirstChild("UpperTorso")
	local socket = torso and torso:FindFirstChild("RightShoulderRigAttachment")
	if not socket or not socket:IsA("Attachment") then
		return
	end
	local raise = CFrame.Angles(math.rad(90), 0, 0)
	local shoulder = model:FindFirstChild("RightShoulder", true)
	if shoulder and shoulder:IsA("Motor6D") then
		-- Classic rig: the joint's C0 is the torso's rig attachment at rest.
		shoulder.C0 = if aiming then socket.CFrame * raise else socket.CFrame
		return
	end
	-- Rigs from CreateHumanoidModelFromDescription use AnimationConstraints, posed from
	-- the attachment itself: turn the attachment (its rest pose kept on it).
	local rest = socket:GetAttribute("RestCFrame")
	if typeof(rest) ~= "CFrame" then
		rest = socket.CFrame
		socket:SetAttribute("RestCFrame", rest)
	end
	socket.CFrame = if aiming then (rest :: CFrame) * raise else rest :: CFrame
end

-- The gun's muzzle (its far end), or nil.
function NpcRigs.Muzzle(model: Model): Vector3?
	local gun = model:FindFirstChild("Gun")
	if gun and gun:IsA("BasePart") then
		return (gun.CFrame * CFrame.new(0, 0, -gun.Size.Z / 2)).Position
	end
	return nil
end

-- Upper body (legs removed) for the driver's seat; the caller welds its parts in place.
function NpcRigs.Driver(outfit: string): Model?
	local model = cloneOf(outfit)
	if not model then
		return nil
	end
	for _, name in LEGS do
		local part = model:FindFirstChild(name)
		if part then
			part:Destroy()
		end
	end
	return model
end

return NpcRigs
