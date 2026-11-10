--!strict
-- Builds police props (Sawhorse, SpikeStrip) from imported Blender models at
-- ReplicatedStorage/Assets/Abdur/Props/<name>, or a plain block until they're imported.
--
-- Kinds:
--   "Knockable"  unanchored, light, CarSolid: sits on the road and gets knocked aside by
--                cars (Solid touches road, car skins and solids).
--   "Flat"       anchored, no collision/touch/query: cars drive over it (spike strips;
--                hits are detected by position on the server, never by Touched).
-- Every prop has Owner = "Abdur".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))

local PropBuilder = {}

export type Kind = "Knockable" | "Flat"

export type Fallback = {
	size: Vector3,
	color: Color3,
}

local KNOCKABLE_PHYSICS = PhysicalProperties.new(0.25, 0.4, 0.2, 1, 1)

function PropBuilder.FindProp(name: string): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for _, step in { "Abdur", "Props", name } do
		node = node and node:FindFirstChild(step)
	end
	if node and node:IsA("Model") then
		return node
	end
	return nil
end

local function configure(part: BasePart, kind: Kind)
	if kind == "Flat" then
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
	else
		part.Anchored = false
		part.CanCollide = true
		part.CanTouch = true
		part.CanQuery = true
		part.CustomPhysicalProperties = KNOCKABLE_PHYSICS
		part.CollisionGroup = CollisionGroups.Solid
	end
end

-- `cframe` is the point on the road where the prop's bottom centre goes; its look vector
-- is the prop's front (Blender -Y). Returns the model, unparented.
function PropBuilder.Build(name: string, cframe: CFrame, kind: Kind, fallback: Fallback): Model
	CollisionGroups.Setup()
	local template = PropBuilder.FindProp(name)
	local model: Model

	if template then
		model = template:Clone()
		local boxCFrame, boxSize = model:GetBoundingBox()
		local bottomCentre = boxCFrame * CFrame.new(0, -boxSize.Y / 2, 0)
		model:PivotTo(cframe * bottomCentre:Inverse() * model:GetPivot())
		local root: BasePart? = nil
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				configure(part, kind)
				if kind == "Knockable" then
					if root then
						local weld = Instance.new("WeldConstraint")
						weld.Part0 = root
						weld.Part1 = part
						weld.Parent = part
					else
						root = part
					end
				end
			end
		end
		if root then
			model.PrimaryPart = root
		end
	else
		model = Instance.new("Model")
		local block = Instance.new("Part")
		block.Name = name
		block.Size = fallback.size
		block.CFrame = cframe * CFrame.new(0, fallback.size.Y / 2, 0)
		block.Color = fallback.color
		block.Material = Enum.Material.SmoothPlastic
		block.TopSurface = Enum.SurfaceType.Smooth
		block.BottomSurface = Enum.SurfaceType.Smooth
		configure(block, kind)
		block.Parent = model
		model.PrimaryPart = block
	end

	model.Name = name
	model:SetAttribute("Owner", Names.Owner)
	return model
end

return PropBuilder
