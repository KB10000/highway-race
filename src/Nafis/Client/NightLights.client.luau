-- Night lighting (Server/DayNight sets Lighting "IsNight"). Locally, near the camera:
--   * street lamps and highway light poles (parts named "Lamp") light up with a
--     downward SpotLight (so do Abdur's street / freeway lamp heads, tagged "StreetLamp"),
--   * about 60% of building windows glow warm (picked per building, stable),
--   * cars (traffic, player, police) switch on headlight SpotLights and brighter
--     taillights.
-- Light objects are only enabled within LIGHT_RADIUS of the camera to keep it fast.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local LIGHT_RADIUS = 380
local UPDATE = 0.75
local WINDOW_SHARE = 0.6
local WARM = Color3.fromRGB(255, 214, 150)

local lamps: { [BasePart]: SpotLight } = {}
local windows: { [BasePart]: { color: Color3, material: Enum.Material, transparency: number } } = {}

local function isNight(): boolean
	return Lighting:GetAttribute("IsNight") == true
end

local function hashLit(part: BasePart): boolean
	local p = part.Position
	local h = math.abs(math.floor(p.X * 7.13 + p.Z * 3.71)) % 100
	return h < WINDOW_SHARE * 100
end

local function addLamp(part: BasePart)
	if lamps[part] then
		return
	end
	local light = Instance.new("SpotLight")
	light.Name = "NightLamp"
	light.Face = Enum.NormalId.Bottom
	-- Highway lamps hang ~26 studs over the deck: wide, long, bright pools.
	light.Angle = 135
	light.Range = 60
	light.Brightness = 4
	light.Color = Color3.fromRGB(255, 205, 150)
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	lamps[part] = light
end

local function addWindows(part: BasePart)
	if windows[part] then
		return
	end
	windows[part] = { color = part.Color, material = part.Material, transparency = part.Transparency }
end

local function consider(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	if instance.Name == "Lamp" then
		addLamp(instance)
	elseif instance.Name == "Windows" then
		local model = instance:FindFirstAncestorOfClass("Model")
		if model and not CollectionService:HasTag(model, "TrafficCar") then
			addWindows(instance)
		end
	end
end

local root = workspace:WaitForChild("Nafis")
for _, d in root:GetDescendants() do
	consider(d)
end
root.DescendantAdded:Connect(consider)
root.DescendantRemoving:Connect(function(d)
	if d:IsA("BasePart") then
		lamps[d] = nil
		windows[d] = nil
	end
end)

-- Abdur's streets and freeways (Workspace.Abdur, streamed in chunks): lamp heads tagged
-- "StreetLamp" get the same near-camera SpotLight.
local function addTagged(instance: Instance)
	if instance:IsA("BasePart") then
		addLamp(instance)
	end
end
CollectionService:GetInstanceAddedSignal("StreetLamp"):Connect(addTagged)
CollectionService:GetInstanceRemovedSignal("StreetLamp"):Connect(function(instance)
	if instance:IsA("BasePart") then
		lamps[instance] = nil
	end
end)
for _, instance in CollectionService:GetTagged("StreetLamp") do
	addTagged(instance)
end

local function setWindows(night: boolean)
	for part, original in windows do
		if not part.Parent then
			windows[part] = nil
		elseif night and hashLit(part) then
			part.Material = Enum.Material.Neon
			part.Color = WARM:Lerp(original.color, 0.55)
			part.Transparency = 0.25
		else
			part.Material = original.material
			part.Color = original.color
			part.Transparency = original.transparency
		end
	end
end

-- Headlights on cars near the camera.
local function updateCars(night: boolean, camPos: Vector3)
	for _, tag in { "TrafficCar", "PlayerCar", "PoliceCar" } do
		for _, car in CollectionService:GetTagged(tag) do
			if not car:IsA("Model") then
				continue
			end
			local head = car:FindFirstChild("Headlights")
			if head and head:IsA("BasePart") then
				local near = (head.Position - camPos).Magnitude < LIGHT_RADIUS
				local beam = head:FindFirstChild("NightBeam") :: SpotLight?
				if not beam and night and near then
					beam = Instance.new("SpotLight")
					beam.Name = "NightBeam"
					-- The imported car's front is -Z (its LookVector side) = the Front face.
					beam.Face = Enum.NormalId.Front
					beam.Angle = 55
					beam.Range = 55
					beam.Brightness = 3
					beam.Color = Color3.fromRGB(255, 245, 225)
					beam.Shadows = false
					beam.Parent = head
				end
				if beam then
					-- Server/CarDamage: smashed headlights stay dark.
					beam.Enabled = night and near and not car:GetAttribute("LightsBroken")
				end
			end
		end
	end
end

local wasNight: boolean? = nil
while true do
	local night = isNight()
	if night ~= wasNight then
		wasNight = night
		setWindows(night)
	end
	local camera = workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else Vector3.zero
	for part, light in lamps do
		if not part.Parent then
			lamps[part] = nil
		else
			light.Enabled = night and (part.Position - camPos).Magnitude < LIGHT_RADIUS
		end
	end
	updateCars(night, camPos)
	task.wait(UPDATE)
end
