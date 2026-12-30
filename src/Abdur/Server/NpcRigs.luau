--!strict
-- Police / SWAT / army people on R15 skeletons with interchangeable uniform meshes.
-- Each outfit (Config.NpcOutfits: County, Sheriff, State, Swat, Army) is built once at
-- server start, in three body shapes, with Players:CreateHumanoidModelFromDescription:
-- uniform colours on the body and optional catalog Shirt / Pants / hat ids. Each clone is
-- then dressed as a different person (OfficerLook: skin, hair, hat, uniform gear, gun):
--   NpcRigs.Standing(outfit, groundCFrame, aiming) - on foot (roadblocks, officers out
--     of their car); `aiming` raises the right arm with a pistol / rifle.
--   NpcRigs.Driver(outfit) - upper body only, for sitting behind a cruiser's wheel.
-- Both return nil until that outfit has finished building (callers fall back).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local OfficerLook = require(script.Parent.OfficerLook)

local CrewSkins = require(script.Parent.CrewSkins)
local NpcRigs = {}

local templates: { [string]: { [string]: Model } } = {} -- [outfit][body shape]

-- Body shapes (HumanoidDescription scales), named by OfficerLook's looks.
local SHAPES = {
	Slim = { width = 0.86, depth = 0.86, height = 1, body = 0.25 },
	Regular = { width = 0.94, depth = 0.94, height = 1.02, body = 0.2 },
	Broad = { width = 1.06, depth = 1.04, height = 1.05, body = 0.1 },
}
local LEGS = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function build(id: string, outfit: any, shape: any): Model?
	local description = Instance.new("HumanoidDescription")
	local shirt, pants = rgb(outfit.Shirt), rgb(outfit.Pants)
	description.WidthScale = shape.width
	description.DepthScale = shape.depth
	description.HeightScale = shape.height
	description.BodyTypeScale = shape.body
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
	-- It would paint the skin, gloves and boots back to the shirt / trouser colours.
	local colors = model:FindFirstChildOfClass("BodyColors")
	if colors then
		colors:Destroy()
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
		for shapeName, shape in SHAPES do
			task.spawn(function()
				local model = build(id, outfit, shape)
				if model then
					templates[id] = templates[id] or {}
					templates[id][shapeName] = model
				end
			end)
		end
	end
end

local function cloneOf(outfit: string, seated: boolean): Model?
	local id = if templates[outfit] then outfit else "County"
	local shapes = templates[id]
	if not shapes then
		return nil
	end
	local look = OfficerLook.Next(id)
	local _, anyShape = next(shapes)
	local model = (shapes[look.build] or anyShape):Clone()
	if seated then
		for _, name in LEGS do
			local part = model:FindFirstChild(name)
			if part then
				part:Destroy()
			end
		end
	end
	if not CrewSkins.Dress(model, id, seated, look) then
		OfficerLook.Dress(model, id, Config.NpcOutfits[id], look, seated)
	end
	return model
end

-- On foot at `ground` (feet on that point, facing its LookVector).
function NpcRigs.Standing(outfit: string, ground: CFrame, aiming: boolean): Model?
	local model = cloneOf(outfit, false)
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
	OfficerLook.Gun(model, outfit == "Army" or outfit == "Swat")
	NpcRigs.Aim(model, aiming)
	return model
end

-- The aim, per arm: the gun arm out ahead, the other hand brought across to the gun.
-- (77, not 90: the idle animation keeps the elbows bent up a little.)
local AIM = {
	Right = CFrame.Angles(0, math.rad(9), 0) * CFrame.Angles(math.rad(77), 0, 0),
	Left = CFrame.Angles(0, math.rad(-40), 0) * CFrame.Angles(math.rad(77), 0, 0),
}
local KICK = CFrame.Angles(math.rad(14), 0, 0) -- a shot's recoil
local RAISE = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- Raises both arms into a two-handed aim, or hands them back to the animation. The animated
-- shoulder joint is swapped for a weld while aiming: turning the joint's attachment instead
-- loses to the idle animation (the arms stayed down in real chases).
function NpcRigs.Aim(model: Model, aiming: boolean)
	local torso = model:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	for side, pose in AIM do
		local arm = model:FindFirstChild(side .. "UpperArm")
		local joint = arm and arm:FindFirstChild(side .. "Shoulder")
		local socket = torso:FindFirstChild(side .. "ShoulderRigAttachment")
		local top = arm and arm:FindFirstChild(side .. "ShoulderRigAttachment")
		if
			not arm
			or not joint
			or not (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D"))
			or not socket
			or not socket:IsA("Attachment")
			or not top
			or not top:IsA("Attachment")
		then
			continue
		end
		local hold = arm:FindFirstChild("AimHold")
		if aiming and not hold then
			local weld = Instance.new("Weld")
			weld.Name = "AimHold"
			weld.Part0, weld.Part1 = torso, arm :: BasePart
			weld.C0, weld.C1 = socket.CFrame, top.CFrame
			joint.Enabled = false
			weld.Parent = arm
			-- Off-stage (not in the world yet) a tween would never be seen: pose at once.
			if model:IsDescendantOf(workspace) then
				TweenService:Create(weld, RAISE, { C0 = socket.CFrame * pose }):Play()
			else
				weld.C0 = socket.CFrame * pose
			end
		elseif hold and not aiming then
			hold:Destroy()
			joint.Enabled = true
		end
	end
end

-- The arms jump with a shot, then settle back on target.
function NpcRigs.Recoil(model: Model)
	local torso = model:FindFirstChild("UpperTorso")
	for side, pose in AIM do
		local arm = model:FindFirstChild(side .. "UpperArm")
		local hold = arm and arm:FindFirstChild("AimHold")
		local socket = torso and torso:FindFirstChild(side .. "ShoulderRigAttachment")
		if hold and hold:IsA("Weld") and socket and socket:IsA("Attachment") then
			hold.C0 = socket.CFrame * pose * KICK
			TweenService:Create(hold, RAISE, { C0 = socket.CFrame * pose }):Play()
		end
	end
end

-- SWAT and army carry a rifle, everyone else a pistol.
function NpcRigs.HasRifle(model: Model): boolean
	return model:FindFirstChild("GunStock") ~= nil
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
	return cloneOf(outfit, true)
end

return NpcRigs
