--!strict
-- Blender street props for the map builders (art/blender/Abdur/StreetProps.py, installed by
-- tools/roblox/SetupStreetProps.luau into ReplicatedStorage/Assets/Abdur/Props): StreetLamp,
-- HighwayLamp, StreetTree, PineTree, OakTree, TrashCan. StreetBuilder, DistrictBuilder and
-- FreewayLamps call these first and keep their old part-built props while a model is missing.
-- Each prop's parts go straight into `parent` (no extra Model per prop), anchored; variation
-- (turn, leaf tint, which lamps get a bin) comes from the position, so every server matches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropKit = {}

local cache: { [string]: Model | false } = {}

local LEAF_TINTS = {
	Color3.fromRGB(70, 120, 60),
	Color3.fromRGB(85, 135, 65),
	Color3.fromRGB(60, 105, 55),
	Color3.fromRGB(105, 140, 70),
	Color3.fromRGB(95, 125, 50),
}

local function prepare(model: Model): Model
	local copy = model:Clone()
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanTouch = false
			-- leaves and lamp lenses: see-through for physics, no shadow (thousands of them)
			if part.Name == "Leaves" or part.Name == "LampHead" then
				part.CanCollide = false
				part.CanQuery = false
				part.CastShadow = false
			end
		end
	end
	return copy
end

function PropKit.Template(name: string): Model?
	local hit = cache[name]
	if hit == nil then
		local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
		for _, step in { "Abdur", "Props", name } do
			node = node and node:FindFirstChild(step)
		end
		hit = if node and node:IsA("Model") then prepare(node) else false
		cache[name] = hit
	end
	return if hit then hit else nil
end

local function hash(p: Vector3): number
	return math.abs(math.floor(p.X * 0.731 + p.Z * 0.397 + p.Y * 0.113)) % 9973
end

-- Clones `name` to `cf` (its base), moves the parts into `parent`; returns the parts by name.
local function place(name: string, parent: Instance, cf: CFrame, scale: number?): { [string]: BasePart }?
	local template = PropKit.Template(name)
	if not template then
		return nil
	end
	local model = template:Clone()
	if scale and scale ~= 1 then
		model:ScaleTo(model:GetScale() * scale)
	end
	model:PivotTo(cf)
	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			parts[part.Name] = part
			part.Parent = parent
		end
	end
	model:Destroy()
	return parts
end

-- A lamp at `cf` (base of the pole, LookVector out over the road). Returns its LampHead (the
-- lens the night pass lights), or nil when the model isn't imported.
function PropKit.Lamp(parent: Instance, cf: CFrame, kind: string?): BasePart?
	local parts = place(kind or "StreetLamp", parent, cf)
	return parts and parts.LampHead
end

-- A litter bin behind about one lamp in three (`cf` = the lamp's base frame).
function PropKit.MaybeBin(parent: Instance, cf: CFrame)
	if hash(cf.Position) % 3 == 0 then
		place("TrashCan", parent, cf * CFrame.new(1.8, 0, 1.6))
	end
end

-- A tree standing at `pos` (ground). `kind` defaults to StreetTree. False if not imported.
function PropKit.Tree(parent: Instance, pos: Vector3, scale: number?, kind: string?): boolean
	local h = hash(pos)
	local parts =
		place(kind or "StreetTree", parent, CFrame.new(pos) * CFrame.Angles(0, h % 360 * math.pi / 180, 0), scale)
	if not parts then
		return false
	end
	local leaves = parts.Leaves
	if leaves then
		leaves.Color = LEAF_TINTS[1 + h % #LEAF_TINTS]
	end
	return true
end

return PropKit
