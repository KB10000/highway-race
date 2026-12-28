--!strict
-- Brake lights and turn signals.
--   "Braking" (bool)  on traffic (server, slowing for a lane) or your own car
--                     (CarController, brake pedal): taillights glow bright red.
--   "Signal" (-1 | 1) on traffic (server, Traffic lane changes): amber indicators
--                     blink on the driver's left (-1) or right (1) corners.
-- Visual only; skipped once the car's lights are broken (CarDamage "LightsBroken").

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))
Quality.Start()
local BrakeColour = require(ReplicatedStorage.Abdur:WaitForChild("BrakeColour"))
local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))

local BRAKE_GLOW_RANGE = 180 -- studs from the camera: closer braking cars light the road red

local BRAKE_COLOR = Color3.fromRGB(255, 28, 20)
local AMBER = Color3.fromRGB(255, 165, 25)
local RUNNING_DIM = 0.35 -- taillights when not braking (day): this much darker than the skin colour
local NIGHT_RUNNING = Color3.fromRGB(235, 20, 16) -- running taillights at night: full red glow
local NIGHT_BRAKE = Color3.fromRGB(255, 70, 60) -- braking at night: hotter, near-white red
local BLINK_PERIOD = 0.8 -- seconds per on+off cycle
local INDICATOR_HEIGHT = 2.3 -- studs above the road
local INDICATOR_MAX_DISTANCE = 400

type Indicator = { gui: BillboardGui, light: PointLight?, attachment: Attachment }
type CarState = {
	model: Model,
	tailOriginal: { [BasePart]: Color3 },
	brakeLights: { PointLight },
	indicators: { Indicator },
	side: number, -- current indicators: 0 off, -1 left, 1 right, 2 hazards (both)
	connections: { RBXScriptConnection },
}

local cars: { [Model]: CarState } = {}

local function taillights(model: Model): { BasePart }
	local list = {}
	for _, child in model:GetChildren() do
		if child.Name == "Taillights" and child:IsA("BasePart") then
			table.insert(list, child)
		end
	end
	return list
end

local function updateBrake(state: CarState)
	local model = state.model
	local broken = model:GetAttribute("LightsBroken") == true
	local on = (model:GetAttribute("Braking") == true or BrakeColour.Previewing(model)) and not broken
	local own = BrakeColour.Of(model) -- bought in the tuning shop; nil = the normal red
	BrakeColour.TintLens(model)
	-- LampsOn: fog, rain or the tunnel by day (Abdur/Client/CarLamps).
	local night = (Lighting:GetAttribute("IsNight") == true or model:GetAttribute("LampsOn") == true) and not broken
	-- Parts can stream in after the tag does, so pick up new taillights each time.
	for _, part in taillights(model) do
		if not state.tailOriginal[part] then
			state.tailOriginal[part] = part.Color
		end
	end
	for part, original in state.tailOriginal do
		if part.Parent then
			-- Running lights sit a bit dimmer than the skin colour so braking stands out.
			if own and not broken then
				-- The same steps as red has: dim by day, brighter at night, brightest on the brakes.
				part.Color = if on
					then own:Lerp(Color3.new(1, 1, 1), if night then 0.2 else 0)
					else own:Lerp(Color3.new(), if night then 0.25 else RUNNING_DIM)
			elseif night then
				part.Color = if on then NIGHT_BRAKE else NIGHT_RUNNING
			else
				part.Color = if on then BRAKE_COLOR else original:Lerp(Color3.new(), RUNNING_DIM)
			end
		end
	end
	-- 2026-11-20 perf pass: the glow light only on cars near the camera, and none on low
	-- graphics (the red Neon lamps still light up); far braking cars used to light too.
	local camera = workspace.CurrentCamera
	local body = model.PrimaryPart
	local glowOk = not Quality.Get().low
		and camera ~= nil
		and body ~= nil
		and (body.Position - camera.CFrame.Position).Magnitude < BRAKE_GLOW_RANGE
	if on and glowOk then
		for part in state.tailOriginal do
			if part:FindFirstChild("BrakeGlow") then
				continue
			end
			local light = Instance.new("PointLight")
			light.Name = "BrakeGlow"
			light.Color = BRAKE_COLOR
			local isK63 = model:GetAttribute("VehicleId") == "MercK63Coupe"
			local isRS3 = model:GetAttribute("VehicleId") == "AvdiRS3"
			light.Range = if isK63 then 8 elseif isRS3 then 6.35 else 16
			light.Brightness = if isK63 or isRS3 then 1 else 4
			light.Shadows = false
			light.Parent = part
			table.insert(state.brakeLights, light)
		end
	end
	for _, light in state.brakeLights do
		light.Color = own or BRAKE_COLOR
		light.Enabled = on and glowOk
	end
end

local function clearIndicators(state: CarState)
	for _, indicator in state.indicators do
		indicator.attachment:Destroy()
	end
	table.clear(state.indicators)
	state.side = 0
end

local function makeIndicator(body: BasePart, position: Vector3, withLight: boolean): Indicator
	local attachment = Instance.new("Attachment")
	attachment.Name = "Indicator"
	attachment.Position = position
	attachment.Parent = body

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(0.9, 0.9) -- studs
	gui.LightInfluence = 0
	gui.MaxDistance = INDICATOR_MAX_DISTANCE
	gui.Adornee = attachment
	gui.Enabled = false
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromScale(1, 1)
	dot.BackgroundColor3 = AMBER
	dot.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = dot
	dot.Parent = gui
	gui.Parent = attachment

	local light: PointLight? = nil
	if withLight then
		local pointLight = Instance.new("PointLight")
		pointLight.Color = AMBER
		pointLight.Range = 8
		pointLight.Brightness = 2
		pointLight.Shadows = false
		pointLight.Enabled = false
		pointLight.Parent = attachment
		light = pointLight
	end
	return { gui = gui, light = light, attachment = attachment }
end

local function updateSignal(state: CarState)
	local model = state.model
	local signal = model:GetAttribute("Signal")
	local side = if signal == -1 or signal == 1 then signal else 0
	if model:GetAttribute(Contract.Attributes.Wrecked) then
		side = 2 -- hazard lights: both sides
	end
	if model:GetAttribute("LightsBroken") then
		side = 0
	end
	if Rigs.Get(model) then
		side = 0 -- it has lamps of its own (Client/CarRig)
	end
	if side == state.side then
		return
	end
	clearIndicators(state)
	local body = model.PrimaryPart
	if side == 0 or not body then
		return
	end
	state.side = side
	-- Corners in the body's frame: driver's left is -X, front is -Z.
	local extents = model:GetExtentsSize()
	local y = INDICATOR_HEIGHT - body.Size.Y / 2 - 0.05
	local z = extents.Z / 2 - 0.3
	for _, sign in (if side == 2 then { -1, 1 } else { side }) :: { number } do
		local x = sign * (extents.X / 2 - 0.25)
		table.insert(state.indicators, makeIndicator(body, Vector3.new(x, y, -z), false))
		table.insert(state.indicators, makeIndicator(body, Vector3.new(x, y, z), true))
	end
end

local function track(model: Instance)
	if not model:IsA("Model") or cars[model] then
		return
	end
	local state: CarState = {
		model = model,
		tailOriginal = {},
		brakeLights = {},
		indicators = {},
		side = 0,
		connections = {},
	}
	cars[model] = state
	table.insert(
		state.connections,
		model:GetAttributeChangedSignal("Braking"):Connect(function()
			updateBrake(state)
		end)
	)
	for _, connection in
		BrakeColour.Changed(model, function()
			updateBrake(state)
		end)
	do
		table.insert(state.connections, connection)
	end
	table.insert(
		state.connections,
		model:GetAttributeChangedSignal("LampsOn"):Connect(function()
			updateBrake(state)
		end)
	)
	table.insert(
		state.connections,
		model:GetAttributeChangedSignal("Signal"):Connect(function()
			updateSignal(state)
		end)
	)
	table.insert(
		state.connections,
		model:GetAttributeChangedSignal(Contract.Attributes.Wrecked):Connect(function()
			updateSignal(state)
		end)
	)
	table.insert(
		state.connections,
		model:GetAttributeChangedSignal("LightsBroken"):Connect(function()
			-- CarDamage darkens the taillights; take that as the new resting colour.
			for part in state.tailOriginal do
				state.tailOriginal[part] = part.Color
			end
			updateBrake(state)
			updateSignal(state)
		end)
	)
	table.insert(
		state.connections,
		model.ChildAdded:Connect(function(child)
			if child.Name == "Taillights" then
				updateBrake(state)
			end
		end)
	)
	updateBrake(state)
	updateSignal(state)
end

local function untrack(model: Instance)
	local state = cars[model :: Model]
	if not state then
		return
	end
	for _, connection in state.connections do
		connection:Disconnect()
	end
	cars[model :: Model] = nil
end

-- AccidentVehicle: the parked ambulance at accident scenes (Server/Accidents) flashes its bar too.
for _, tag in { Contract.Tags.TrafficCar, Contract.Tags.PlayerCar, "AccidentVehicle" } do
	for _, model in CollectionService:GetTagged(tag) do
		task.spawn(track, model)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(track)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(untrack)
end
-- Taillights switch to their night glow at dusk and back at dawn.
Lighting:GetAttributeChangedSignal("IsNight"):Connect(function()
	for _, state in cars do
		updateBrake(state)
	end
end)

-- Emergency light bars (Server/Traffic ambulances and fire trucks): LightBarA flashes red,
-- LightBarB / LightBarB2 white, in turn, with a glow light while the car is near.
local FLASH_PERIOD = 0.25
local EMERGENCY_GLOW_RANGE = 260
local emergencyGlow: { [Model]: PointLight } = {}
local lastFlash: boolean? = nil
RunService.Heartbeat:Connect(function()
	local phase = os.clock() % (FLASH_PERIOD * 2) < FLASH_PERIOD
	if phase == lastFlash then
		return
	end
	lastFlash = phase
	local camera = workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else Vector3.zero
	for model in cars do
		if not model:GetAttribute("Emergency") or model:GetAttribute(Contract.Attributes.Wrecked) then
			continue
		end
		-- 2026-11-20 perf pass: far bars aren't worth a GetDescendants walk 4x a second.
		local primary = model.PrimaryPart
		if primary and (primary.Position - camPos).Magnitude > EMERGENCY_GLOW_RANGE * 2 then
			local far = emergencyGlow[model]
			if far and far.Enabled then
				far.Enabled = false
			end
			continue
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and string.sub(part.Name, 1, 8) == "LightBar" then
				local isA = part.Name == "LightBarA"
				local lit = if isA then phase else not phase
				part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
				part.Color = if isA
					then (if lit then Color3.fromRGB(255, 30, 30) else Color3.fromRGB(90, 10, 10))
					else (if lit then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(110, 110, 110))
			end
		end
		local body = model.PrimaryPart
		if body then
			local glow = emergencyGlow[model]
			if not glow then
				local light = Instance.new("PointLight")
				light.Range = 26
				light.Brightness = 3
				light.Parent = body
				emergencyGlow[model] = light
				model.Destroying:Once(function()
					emergencyGlow[model] = nil
				end)
				glow = light
			end
			glow.Enabled = (body.Position - camPos).Magnitude < EMERGENCY_GLOW_RANGE
			glow.Color = if phase then Color3.fromRGB(255, 40, 40) else Color3.fromRGB(220, 230, 255)
		end
	end
end)

local lastOn: boolean? = nil
RunService.Heartbeat:Connect(function()
	local on = os.clock() % BLINK_PERIOD < BLINK_PERIOD / 2
	if on == lastOn then
		return
	end
	lastOn = on
	for _, state in cars do
		for _, indicator in state.indicators do
			indicator.gui.Enabled = on
			if indicator.light then
				indicator.light.Enabled = on
			end
		end
	end
end)

