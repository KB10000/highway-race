--!strict
-- Whose cabin does a car show in first person, and where are the driver's eyes in it?
--   * Eyes: cars whose model has a full cabin of its own (wheel and gauges). They show only that, and
--     the camera sits behind that car's own steering wheel.
--   * Bare: cars whose model has seats and a dash but no wheel and no gauges. They keep theirs, and
--     Client/CarInterior puts only a wheel and gauges on that dash.
-- Any other car without a rig (Shared/Rigs) has no cabin and gets the generic one, as before.
local CarBuilder = require(script.Parent:WaitForChild("CarBuilder"))

local DriverEyes = {}

-- Studs from the middle of the car's footprint: right +, up from the road, back +. Pitch in degrees.
type Eye = { At: Vector3, Pitch: number }
DriverEyes.Eyes = {
	AvdiS5 = { At = Vector3.new(-1.53, 4.3, 0.45), Pitch = -6 },
	ElantisN = { At = Vector3.new(-1.55, 4.35, 0.5), Pitch = -6 },
	MercC3 = { At = Vector3.new(-1.5, 4.6, 0.05), Pitch = -6 },
	Porshe991 = { At = Vector3.new(-1.35, 4.05, 0.65), Pitch = -6 },
	Suprema = { At = Vector3.new(-1.4, 4.1, 1.85), Pitch = -6 },
	TLS = { At = Vector3.new(-1.6, 4.45, 1.7), Pitch = -6 },
	KamriTRS = { At = Vector3.new(-1.6, 4.4, 1.45), Pitch = -6 },
	BmvM44 = { At = Vector3.new(-1.55, 4.35, 1.6), Pitch = -6 },
	CivixR = { At = Vector3.new(-1.55, 4.25, 1.75), Pitch = -6 },
	Stallion = { At = Vector3.new(-1.25, 3.7, 0.85), Pitch = -6 },
} :: { [string]: Eye }

-- Where the front of the dash is (studs back from the middle of the footprint).
DriverEyes.Bare = {
	AvdiR8 = -1, BmvM3 = -0.4, Chyron = -1, CorvettZR1 = -1.45,
	Ferrara812 = 0.95, Hurricane = -1.05, McLaronP1 = -1.5, NissonGTX = -0.2,
} :: { [string]: number }
DriverEyes.BareScale = 0.9
for id, dash in DriverEyes.Bare do
	DriverEyes.Eyes[id] = { At = Vector3.new(-1.45, 3.85, dash + 2.3), Pitch = -7 }
end

-- A car with nothing inside, but a shell closed at window height: the whole generic cabin stands on
-- it (Wheel: where that goes), its paint covered from inside (Client/CarInterior: CabinFloor, CabinRoof).
DriverEyes.Plain = {
	Bastion = { Wheel = Vector3.new(-1.45, 1.75, 0.3), Skin = "Armored" },
} :: { [string]: { Wheel: Vector3, Skin: string } }
DriverEyes.Eyes.Bastion = { At = Vector3.new(-1.45, 4.95, 0.3), Pitch = -7 }

-- Their painted shell and roof are closed solids: both run straight through the cabin at window
-- height, over the dash. From the driver's eyes they are left out, with what one would then see
-- through them; a floor, a front panel and a headliner (Client/CarInterior) stand in.
DriverEyes.BareShow = { "CabinFloor", "CabinFront", "CabinRoof" }
DriverEyes.BareHide = { "Body", "Roof", "BPillar", "Wheels", "Rims", "Brakes", "Calipers", "GrilleMesh", "Headlights", "Lens", "Chrome" }

-- The wheel-and-gauges piece of a Bare car: where its origin goes (it is built round a seat top, the
-- wheel 2.35 above and 1.75 ahead of it).
function DriverEyes.WheelAt(car: Model): CFrame?
	local id = car:GetAttribute("VehicleId")
	local plain = if typeof(id) == "string" then DriverEyes.Plain[id] else nil
	local road = plain and DriverEyes.Foot(car)
	if plain and road then
		return road * CFrame.new(plain.Wheel)
	end
	local dash = if typeof(id) == "string" then DriverEyes.Bare[id] else nil
	local at = dash and DriverEyes.Foot(car)
	if not dash or not at then
		return nil
	end
	local s = DriverEyes.BareScale
	return at * CFrame.new(-1.45, 2.75 - 2.35 * s, dash + 0.75 + 1.75 * s)
end

-- Where the footprint is, seen from the model's Body mesh. Tuning parts (spoilers, kits) change the
-- size of a built car, so it is measured on the untouched skin, once.
local feet: { [string]: CFrame | false } = {}
local function foot(id: string): CFrame | false
	if feet[id] == nil then
		local plain = DriverEyes.Plain[id]
		local skin = CarBuilder.FindSkin({ "Vehicles", if plain then plain.Skin else id })
		local shell = skin and skin:FindFirstChild("Body")
		if skin and shell and shell:IsA("BasePart") then
			local box, size = skin:GetBoundingBox()
			feet[id] = shell.CFrame:ToObjectSpace(box * CFrame.new(0, -size.Y / 2, 0))
		else
			feet[id] = false
		end
	end
	return feet[id]
end

-- The middle of a built car's footprint, on the road, facing the way the car does.
function DriverEyes.Foot(car: Model): CFrame?
	local id = car:GetAttribute("VehicleId")
	local shell = car:FindFirstChild("Body")
	local offset = if typeof(id) == "string" then foot(id) else false
	return if offset and shell and shell:IsA("BasePart") then shell.CFrame * offset else nil
end

-- The driver's eyes in this car right now (nil = this car has no place of its own).
function DriverEyes.Get(car: Model): (Vector3?, number?)
	local id = car:GetAttribute("VehicleId")
	local eye = if typeof(id) == "string" then DriverEyes.Eyes[id] else nil
	local at = eye and DriverEyes.Foot(car)
	if not eye or not at then
		return nil, nil
	end
	return (at * CFrame.new(eye.At)).Position, eye.Pitch
end

-- The cars whose shell is solid through the cabin: opened for the eyes inside, closed again outside.
function DriverEyes.OpenShell(car: Model, inside: boolean)
	local id = car:GetAttribute("VehicleId")
	if not DriverEyes.Bare[id] and not DriverEyes.Plain[id] then
		return
	end
	for _, name in if DriverEyes.Bare[id] then DriverEyes.BareHide else {} do
		local part = car:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.LocalTransparencyModifier = if inside then 1 else 0
		end
	end
	for _, name in DriverEyes.BareShow do
		local part = car:FindFirstChild(name, true)
		if part and part:IsA("BasePart") then
			part.LocalTransparencyModifier = if inside then 0 else 1
		end
	end
end

return DriverEyes
