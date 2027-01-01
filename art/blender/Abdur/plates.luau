-- Owner-name plates on the back of every player car, copied from the Civix. Run in Studio (Edit).
-- Plates are NOT in the FBX files: run this again after any car is imported again. Safe to repeat.
-- car = { height of centre, distance behind the pivot, tilt, width, height, sits on the boot lid }
local PLATES = {
	ElantisN = { 2.22, 9.625, -0.022, 1.58, 0.62, false },
	MercC3 = { 3.35, 9.285, -0.009, 2.30, 0.56, true },
	GulfR = { 1.99, 8.447, 0.083, 2.20, 0.50, false },
	TLS = { 2.24, 9.434, -0.007, 1.66, 0.52, false },
	AvdiS5 = { 2.90, 9.389, -0.285, 1.58, 0.48, true },
	BmvM44 = { 3.16, 9.502, -0.252, 1.58, 0.54, true },
	KamriTRS = { 2.60, 9.934, 0.009, 1.62, 0.76, false },
	NissonZed = { 1.75, 8.732, 0.084, 1.50, 0.66, false },
	Stallion = { 1.88, 7.527, 0.228, 1.58, 0.48, false },
	BmvM3 = { 1.80, 7.276, -0.031, 1.58, 0.46, false },
	Suprema = { 2.50, 8.457, 0.113, 1.58, 0.76, false },
	MercK63Coupe = { 2.10, 9.899, -0.001, 1.58, 0.56, false },
	AvdiRS3 = { 3.06, 8.717, -0.106, 1.58, 0.48, true },
	Porshe991 = { 2.16, 9.106, 0.051, 1.58, 0.70, false },
	CorvettZR1 = { 1.78, 7.784, -0.067, 1.58, 0.46, false },
	NissonGTX = { 1.83, 7.527, -0.032, 1.58, 0.46, false },
	AvdiR8 = { 1.92, 7.781, -0.024, 1.58, 0.46, false },
	Hurricane = { 1.87, 7.782, -0.029, 1.58, 0.48, false },
	Ferrara812 = { 1.88, 8.028, -0.034, 1.58, 0.46, false },
	McLaronP1 = { 1.52, 7.812, 0.048, 1.58, 0.48, false },
	Chyron = { 2.40, 7.770, 0.000, 1.58, 0.48, false },
	Bastion = { 3.60, 10.360, 0.000, 1.58, 0.50, true }, -- on the spare wheel, opens with the rear door
	Armored = { 1.40, 8.500, 0.291, 1.50, 0.40, false },
	Hypercar = { 1.30, 7.750, 0.000, 1.58, 0.48, false },
	GT = { 1.45, 8.100, 0.000, 1.58, 0.48, false },
}
local OLD = { AvdiS5 = "HatchPlate", AvdiRS3 = "HatchPlate", Stallion = "Plate" } -- fixed-word plates these replace

local vehicles = game.ReplicatedStorage.Assets.Nafis.Vehicles
local store = game.ServerStorage
local oldPlates = store.OldCarSkins:FindFirstChild("OldPlates") or Instance.new("Folder")
oldPlates.Name, oldPlates.Parent = "OldPlates", store.OldCarSkins

local out = {}
for id, p in PLATES do
	local model = vehicles[id]
	for _, part in model:GetChildren() do
		if part:GetAttribute("AddedPlate") then
			part:Destroy()
		end
	end
	local old = OLD[id] and model:FindFirstChild(OLD[id])
	if old then
		old.Name, old.Parent = id, oldPlates
	end
	local at = model:GetPivot() * CFrame.new(0, p[1], p[2]) * CFrame.Angles(p[3], 0, 0)
	local base = if p[6] then "HatchPlate" else "RearPlate"
	local function add(from: string, name: string, size: Vector3, z: number)
		local part = vehicles.CivixR[from]:Clone()
		part.Name, part.Size, part.CFrame = name, size, at * CFrame.new(0, 0, z)
		part:SetAttribute("AddedPlate", true)
		local label = part:FindFirstChild("Owner", true)
		if label then
			label.Text = "HIGHWAY"
		end
		part.Parent = model
	end
	add("HatchPlateFrame", base .. "Frame", Vector3.new(p[4] + 0.08, p[5] + 0.08, 0.05), -0.005)
	add("HatchPlate", base, Vector3.new(p[4], p[5], 0.02), 0.02)
end

-- plates on a boot lid must open with it
local editor = game:GetService("ScriptEditorService")
for _, id in { "MercC3", "BmvM44", "AvdiS5", "AvdiRS3" } do
	local rig = game.ReplicatedStorage.Nafis.Rigs[id]
	local source = editor:GetEditorSource(rig)
	if not source:find('"HatchPlateFrame"', 1, true) then
		local copy = rig:Clone()
		copy.Name, copy.Parent = id .. "_2026-12-31_before_plates", store.OldScripts
		local names = if source:find('"HatchPlate"', 1, true) then '"HatchPlateFrame"' else '"HatchPlate", "HatchPlateFrame"'
		local new, n = source:gsub('(\n\t\tHatch = {)(%s*)"Hatch",', "%1%2\"Hatch\", " .. names .. ",", 1)
		assert(n == 1, id)
		editor:UpdateSourceAsync(rig, function()
			return new
		end)
	end
	table.insert(out, id .. " " .. tostring(editor:GetEditorSource(rig):match('\n\t\tHatch = {%s*"Hatch"[^\n]*')))
end
return #game:GetService("CollectionService"):GetTagged("OwnerPlate") .. " plates\n" .. table.concat(out, "\n")
