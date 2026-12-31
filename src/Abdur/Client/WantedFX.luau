--!strict
-- Wanted-level drama on screen (client only, 2026-11-20):
--   * a vignette that closes in from 3 stars and turns blood-red at 6-7, with a slow
--     heartbeat pulse at 6+ (pulse respects the "Police lights on screen" setting)
--   * a colour grade at 6-7 stars: a little desaturated, more contrast, a warm red tint
--   * the police helicopter's searchlight: at night, when its beam sweeps across your car
--     the top of the screen glares white (fades with the beam's angle, so the sweep reads)
--   * WantedFX.Kick(power): the "they're here" moment when SWAT / the army / a tank / the
--     UFO arrives - cinema bars slide in, a short blur (high quality only), a desaturated
--     slow-mo beat and a small camera kick that decays (added after Nafis's CarCamera and
--     CameraShake, like CameraShake does; FieldOfView and CameraType are never touched).
-- Quality budget (Shared/Quality): low = lighter vignette, no blur, no heartbeat, no glare
-- exposure bump, and the helicopter check runs at 5 Hz instead of 10 Hz.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared:WaitForChild("Names"))
local Quality = require(AbdurShared:WaitForChild("Quality"))

local WantedFX = {}

local HELI_TAG = "PoliceHelicopter" -- Server/Helicopter
local BEAM_CORE = math.rad(9) -- inside this angle the car is in the light
local BEAM_EDGE = math.rad(24) -- glare fades out by this angle
local BAR_HEIGHT = 0.085 -- cinema bars, of the screen height

local started = false
local kickPower = 0 -- 0..1, decays
local kickBars: { Frame } = {}
local kickToken = 0

local function night(): boolean
	local t = Lighting.ClockTime
	return t < 6.3 or t > 18.4
end

-- Edge gradient used for the vignette and the searchlight glare. `side`: 0 top, 1 right,
-- 2 bottom, 3 left; the gradient is solid at that edge and clear towards the middle.
local function edge(gui: ScreenGui, side: number, depth: number): (Frame, UIGradient)
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.Visible = false
	if side == 0 then
		frame.Size = UDim2.fromScale(1, depth)
	elseif side == 2 then
		frame.AnchorPoint = Vector2.new(0, 1)
		frame.Position = UDim2.fromScale(0, 1)
		frame.Size = UDim2.fromScale(1, depth)
	elseif side == 1 then
		frame.AnchorPoint = Vector2.new(1, 0)
		frame.Position = UDim2.fromScale(1, 0)
		frame.Size = UDim2.fromScale(depth * 0.7, 1)
	else
		frame.Size = UDim2.fromScale(depth * 0.7, 1)
	end
	frame.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = ({ 90, 180, 270, 0 })[side + 1]
	gradient.Parent = frame
	return frame, gradient
end

local function setEdge(frame: Frame, gradient: UIGradient, color: Color3, alpha: number)
	if alpha <= 0.01 then
		frame.Visible = false
		return
	end
	frame.Visible = true
	frame.BackgroundColor3 = color
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - alpha),
		NumberSequenceKeypoint.new(0.45, 1 - alpha * 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Big arrival moment. `power` 0..1 (SWAT 0.6, tank 0.5, army 0.85, UFO 1).
function WantedFX.Kick(power: number)
	if not started then
		return
	end
	kickPower = math.max(kickPower, math.clamp(power, 0, 1))
	kickToken += 1
	local token = kickToken
	local inInfo = TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	for _, bar in kickBars do
		bar.Visible = true
		TweenService:Create(bar, inInfo, { Size = UDim2.fromScale(1, BAR_HEIGHT) }):Play()
	end
	if not Quality.Get().low then
		local blur = Lighting:FindFirstChild("AbdurWantedBlur") :: BlurEffect?
		if not blur then
			local effect = Instance.new("BlurEffect")
			effect.Name = "AbdurWantedBlur"
			effect.Size = 0
			effect.Parent = Lighting
			blur = effect
		end
		if blur then
			blur.Size = 6 + 10 * power
			TweenService:Create(blur, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Size = 0 }):Play()
		end
	end
	task.delay(0.9 + 0.6 * power, function()
		if token ~= kickToken then
			return
		end
		local outInfo = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, bar in kickBars do
			TweenService:Create(bar, outInfo, { Size = UDim2.fromScale(1, 0) }):Play()
		end
	end)
end

function WantedFX.Start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurWantedFX"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -2 -- under ScreenLights (-1) and every HUD
	gui:SetAttribute("Owner", Names.Owner)

	local vignette = {}
	for side = 0, 3 do
		local frame, gradient = edge(gui, side, 0.32)
		table.insert(vignette, { frame = frame, gradient = gradient })
	end
	local glare, glareGradient = edge(gui, 0, 0.5)

	for i = 1, 2 do
		local bar = Instance.new("Frame")
		bar.Name = if i == 1 then "TopBar" else "BottomBar"
		bar.AnchorPoint = Vector2.new(0, if i == 1 then 0 else 1)
		bar.Position = UDim2.fromScale(0, if i == 1 then 0 else 1)
		bar.Size = UDim2.fromScale(1, 0)
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.Visible = false
		bar.ZIndex = 5
		bar.Parent = gui
		table.insert(kickBars, bar)
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "AbdurWantedGrade"
	grade.Enabled = false
	grade.Parent = Lighting

	local stars = 0
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.WantedState) :: RemoteEvent
	remote.OnClientEvent:Connect(function(state: Names.WantedState)
		stars = if typeof(state) == "table" and typeof(state.stars) == "number" then state.stars else 0
	end)

	-- Camera kick: a decaying nudge after Nafis's camera scripts (Camera + 5 is CameraShake).
	RunService:BindToRenderStep("AbdurWantedKick", Enum.RenderPriority.Camera.Value + 6, function()
		if kickPower <= 0.01 then
			return
		end
		local camera = workspace.CurrentCamera
		if camera then
			local t = os.clock()
			-- Weaker from the driver's seat, where several shakes add up (Nafis, 2026-12-31).
			local k = kickPower * kickPower * (if player:GetAttribute("CarView") == "FirstPerson" then 0.4 else 1)
			camera.CFrame = camera.CFrame
				* CFrame.Angles(math.rad(1.6) * k * math.sin(t * 31), 0, math.rad(2.2) * k * math.sin(t * 23))
		end
	end)

	local vig = 0 -- smoothed vignette strength
	local gradeAmount = 0 -- smoothed 0..1 (6 stars ~0.6, 7 stars 1)
	local glareAmount = 0
	local glareTarget = 0
	local nextHeliCheck = 0

	RunService.RenderStepped:Connect(function(dt)
		local budget = Quality.Get()
		local flashesOk = player:GetAttribute(Names.Attributes.ScreenLights) ~= false
		local now = os.clock()
		local blend = math.min(dt * 3, 1)
		kickPower = math.max(kickPower - dt * 0.9, 0)

		-- Vignette closes in from 3 stars.
		local target = math.clamp((stars - 2) / 5, 0, 1) * (if budget.low then 0.4 else 0.55)
		vig += (target - vig) * blend
		local pulse = 0
		if stars >= 6 and flashesOk and not budget.low then
			-- Heartbeat: two quick beats then a rest, faster at 7.
			local rate = if stars >= 7 then 1.5 else 1.1
			local phase = (now * rate) % 1
			pulse = math.max(0, math.sin(phase * math.pi * 4)) * (if phase < 0.5 then 0.12 else 0)
		end
		local red = math.clamp((stars - 4) / 3, 0, 1)
		local vigColor = Color3.new(0, 0, 0):Lerp(Color3.fromRGB(110, 0, 8), red)
		local alpha = vig + pulse + kickPower * 0.25
		for _, side in vignette do
			setEdge(side.frame, side.gradient, vigColor, alpha)
		end

		-- Colour grade at 6-7 stars, plus a desaturated beat during a kick.
		local gradeTarget = if stars >= 7 then 1 elseif stars >= 6 then 0.6 else 0
		gradeAmount += (gradeTarget - gradeAmount) * math.min(dt * 1.5, 1)
		local slowmo = kickPower
		if gradeAmount > 0.01 or slowmo > 0.01 or glareAmount > 0.01 then
			grade.Enabled = true
			grade.Saturation = -0.2 * gradeAmount - 0.45 * slowmo
			grade.Contrast = 0.14 * gradeAmount + 0.1 * slowmo
			grade.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 218, 212), gradeAmount)
			grade.Brightness = if budget.low then 0 else 0.07 * glareAmount
		else
			grade.Enabled = false
		end

		-- Helicopter searchlight glare.
		if now >= nextHeliCheck then
			nextHeliCheck = now + (if budget.low then 0.2 else 0.1)
			glareTarget = 0
			local car = Contract.GetPlayerCar(player)
			local body = car and car.PrimaryPart
			if body and stars > 0 and night() then
				for _, heli in CollectionService:GetTagged(HELI_TAG) do
					local light = heli:FindFirstChild("Searchlight", true)
					if light and light:IsA("BasePart") then
						local to = body.Position - light.Position
						if to.Magnitude < 400 then
							local angle = math.acos(math.clamp(light.CFrame.LookVector:Dot(to.Unit), -1, 1))
							local lit = 1 - math.clamp((angle - BEAM_CORE) / (BEAM_EDGE - BEAM_CORE), 0, 1)
							glareTarget = math.max(glareTarget, lit)
						end
					end
				end
			end
		end
		glareAmount += (glareTarget - glareAmount) * math.min(dt * 6, 1)
		setEdge(glare, glareGradient, Color3.fromRGB(255, 250, 230), glareAmount * 0.38)
	end)
end

return WantedFX
