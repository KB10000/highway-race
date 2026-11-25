--!strict
-- A 3D crate for each box type (Config.MysteryBox / Config.PaintCrates). Built from parts so
-- no asset upload is needed. Client/MysteryBox puts it in a ViewportFrame and lifts the lid
-- (setOpen 0 -> 1) before the roll starts. Each box has its own body, trim and finish.

local CrateModel = {}

type Style = { body: Color3, trim: Color3, material: Enum.Material }

local STYLES: { [string]: Style } = {
	Standard = {
		body = Color3.fromRGB(96, 102, 112),
		trim = Color3.fromRGB(205, 210, 220),
		material = Enum.Material.Metal,
	},
	Premium = {
		body = Color3.fromRGB(22, 32, 76),
		trim = Color3.fromRGB(255, 190, 40),
		material = Enum.Material.SmoothPlastic,
	},
	SprayCrate = {
		body = Color3.fromRGB(200, 24, 30),
		trim = Color3.fromRGB(240, 240, 236),
		material = Enum.Material.Plastic,
	},
	NeonCrate = {
		body = Color3.fromRGB(255, 60, 130),
		trim = Color3.fromRGB(62, 255, 230),
		material = Enum.Material.Neon,
	},
	VoidCrate = {
		body = Color3.fromRGB(14, 8, 24),
		trim = Color3.fromRGB(170, 85, 255),
		material = Enum.Material.SmoothPlastic,
	},
	VaultCrate = {
		body = Color3.fromRGB(0, 130, 130),
		trim = Color3.fromRGB(212, 170, 60),
		material = Enum.Material.Metal,
	},
	-- Nitro canisters (Config.NitroCrates).
	NitroCan = {
		body = Color3.fromRGB(30, 70, 200),
		trim = Color3.fromRGB(120, 220, 255),
		material = Enum.Material.Metal,
	},
	OverdriveCan = {
		body = Color3.fromRGB(20, 20, 24),
		trim = Color3.fromRGB(255, 120, 20),
		material = Enum.Material.Metal,
	},
}
local FALLBACK: Style = STYLES.Standard

-- Geometry (studs): body 4 x 3 x 4 standing on y = 0; lid hinged along its back top edge.
local BODY_SIZE = Vector3.new(4, 3, 4)
local LID_SIZE = Vector3.new(4.2, 0.8, 4.2)
local LID_REST = CFrame.new(0, 3.4, 0)
local HINGE = Vector3.new(0, 3, -2.1)
local OPEN_ANGLE = math.rad(110)

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- Builds the crate for a box id. setOpen(amount) takes 0 (shut) to 1 (lid fully up).
function CrateModel.Build(boxId: string): (Model, (number) -> ())
	local style = STYLES[boxId] or FALLBACK
	local model = Instance.new("Model")
	model.Name = boxId

	local body = part("Body", BODY_SIZE, CFrame.new(0, 1.5, 0), style.body, style.material)
	local band = part("Band", BODY_SIZE + Vector3.new(0.12, 0, 0.12), CFrame.new(0, 0.6, 0), style.trim, style.material)
	local lid = part("Lid", LID_SIZE, LID_REST, style.trim, style.material)
	local glow = part("Inside", Vector3.new(3.4, 0.2, 3.4), CFrame.new(0, 2.95, 0), style.body, Enum.Material.Neon)
	glow.Transparency = 1
	body.Parent = model
	band.Parent = model
	glow.Parent = model
	lid.Parent = model
	model.PrimaryPart = body

	local function setOpen(amount: number)
		local angle = -OPEN_ANGLE * math.clamp(amount, 0, 1)
		-- Rotate the rest pose about the hinge (the lid's back top edge).
		lid.CFrame = CFrame.new(HINGE) * CFrame.Angles(angle, 0, 0) * CFrame.new(-HINGE) * LID_REST
		glow.Transparency = if amount > 0.6 then 0 else 1
	end
	setOpen(0)
	return model, setOpen
end

return CrateModel
