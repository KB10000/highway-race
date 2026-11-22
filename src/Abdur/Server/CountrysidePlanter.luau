--!strict
-- Plants the countryside round the beltway (Nafis 2026-11-16: "the map to be a big
-- rectangle, forest and fields, and the whole beltway still wrapped around"). Reads the
-- same layout the map draws (Shared/Countryside.Layout()) and puts it in the world:
--   * forests: PineTree / OakTree clones (Assets/Nafis/City, Blender) scattered inside each
--     forest ellipse, `forest.trees` of them, at random sizes and turns (seeded, so every
--     server plants the same forest)
--   * fields: a thin crop-coloured plate on the ground for each field, at its angle
-- Each forest is one Model with ModelStreamingMode Atomic, so it streams in and out as a
-- unit. Placement yields every BATCH clones (a long unyielding loop froze Studio before).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Countryside = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Countryside"))

local BATCH = 120
local GROUND_RAY = 400
local SEED = 20261116

local CountrysidePlanter = {}

-- Abdur's Blender trees (Assets/Abdur/Props, StreetProps.py) first, then Nafis's (City, Scenery).
local function template(name: string): Model?
	for _, path in { { "Abdur", "Props" }, { "Nafis", "City" }, { "Nafis", "Scenery" } } do
		local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
		for _, step in { path[1], path[2], name } do
			node = node and node:FindFirstChild(step)
		end
		if node and node:IsA("Model") then
			return node
		end
	end
	return nil
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundY(x: number, z: number, fallback: number): number
	local hit = workspace:Raycast(Vector3.new(x, GROUND_RAY, z), Vector3.new(0, -GROUND_RAY * 2, 0), groundParams)
	return if hit then hit.Position.Y else fallback
end

local function prepare(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanTouch = false
		end
	end
end

function CountrysidePlanter.Start()
	task.spawn(function()
		local layout = Countryside.Layout()
		local root = Instance.new("Folder")
		root.Name = "Countryside"
		root:SetAttribute("Owner", "Abdur")
		local abdur = workspace:FindFirstChild("Abdur") or Instance.new("Folder")
		abdur.Name = "Abdur"
		abdur.Parent = workspace
		root.Parent = abdur
		groundParams.FilterDescendantsInstances = { root }

		-- Fields first (cheap): one plate each, just above the ground cells.
		local fields = Instance.new("Folder")
		fields.Name = "Fields"
		fields.Parent = root
		for i, field in layout.fields do
			local y = groundY(field.x, field.z, 0)
			local plate = Instance.new("Part")
			plate.Name = `Field_{field.crop}`
			plate.Anchored = true
			plate.CanCollide = false
			plate.CanQuery = false
			plate.CanTouch = false
			plate.Material = if field.crop == "Plowed" then Enum.Material.Ground else Enum.Material.Grass
			local rgb = Countryside.Crops[field.crop] or { 110, 140, 70 }
			plate.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
			plate.Size = Vector3.new(field.w, 0.2, field.d)
			-- top 0.08 over the grass (now 0.34, MapRebuild), under the roads and verges (0.40+)
			plate.CFrame = CFrame.new(field.x, y - 0.02, field.z) * CFrame.Angles(0, -field.angle, 0)
			plate.Parent = fields
			if i % BATCH == 0 then
				task.wait()
			end
		end

		-- Forests: trees scattered inside each ellipse.
		local pine, oak = template("PineTree"), template("OakTree")
		if not pine and not oak then
			warn("[Countryside] Assets/Nafis/City PineTree / OakTree not imported; fields only")
			return
		end
		local random = Random.new(SEED)
		local planted = 0
		for index, forest in layout.forests do
			local group = Instance.new("Model")
			group.Name = `Forest{index}`
			group.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			local baseY = groundY(forest.x, forest.z, 0)
			for _ = 1, forest.trees do
				-- Uniform point in the ellipse.
				local angle = random:NextNumber(0, math.pi * 2)
				local r = math.sqrt(random:NextNumber())
				local x = forest.x + math.cos(angle) * forest.rx * r
				local z = forest.z + math.sin(angle) * forest.rz * r
				local source = if pine and (not oak or random:NextNumber() < 0.6) then pine else oak
				local tree = (source :: Model):Clone()
				prepare(tree)
				local scale = random:NextNumber(0.8, 1.35)
				pcall(tree.ScaleTo, tree, tree:GetScale() * scale)
				-- Stand the tree on the ground: how far its pivot sits above its own bottom.
				local box, size = tree:GetBoundingBox()
				local pivotAboveBottom = tree:GetPivot().Position.Y - (box.Position.Y - size.Y / 2)
				tree:PivotTo(
					CFrame.new(x, baseY + pivotAboveBottom, z) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
				)
				tree.Parent = group
				planted += 1
				if planted % BATCH == 0 then
					task.wait()
				end
			end
			group.Parent = root
		end
		print(`[Countryside] planted {planted} trees in {#layout.forests} forests, {#layout.fields} fields`)
	end)
end

return CountrysidePlanter
