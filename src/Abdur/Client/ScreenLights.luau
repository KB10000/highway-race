--!strict
-- Police lights on screen: while you're wanted and a police car is close, a soft red /
-- blue glow pulses at the left and right screen edges, alternating like a light bar.
-- Strength fades with the distance to the nearest police car. Client only. Off when
-- the player switches "Police lights on screen" off in Settings (LocalPlayer attribute
-- Names.Attributes.ScreenLights = false).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared:WaitForChild("Names"))

local ScreenLights = {}

local RED = Color3.fromRGB(255, 40, 40)
local BLUE = Color3.fromRGB(40, 90, 255)
local RANGE = 140 -- studs: no glow beyond this
local MAX_ALPHA = 0.32 -- strongest glow (0 = invisible, 1 = solid)
local FLASH_RATE = 2.4 -- light-bar swaps per second
local EDGE_WIDTH = 0.16 -- of the screen width

local function edge(gui: ScreenGui, side: number): (Frame, UIGradient)
	local frame = Instance.new("Frame")
	frame.Name = if side < 0 then "LeftGlow" else "RightGlow"
	frame.AnchorPoint = Vector2.new(if side < 0 then 0 else 1, 0)
	frame.Position = UDim2.fromScale(if side < 0 then 0 else 1, 0)
	frame.Size = UDim2.fromScale(EDGE_WIDTH, 1)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = 0
	frame.Visible = false
	frame.Parent = gui
	local gradient = Instance.new("UIGradient")
	-- Solid at the screen edge, fading to nothing towards the middle.
	gradient.Rotation = if side < 0 then 0 else 180
	gradient.Parent = frame
	return frame, gradient
end

local function setGlow(frame: Frame, gradient: UIGradient, color: Color3, alpha: number)
	if alpha <= 0.01 then
		frame.Visible = false
		return
	end
	frame.Visible = true
	gradient.Color = ColorSequence.new(color)
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - alpha),
		NumberSequenceKeypoint.new(0.55, 1 - alpha * 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
end

function ScreenLights.Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurScreenLights"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -1 -- under every HUD
	gui:SetAttribute("Owner", Names.Owner)
	local left, leftGradient = edge(gui, -1)
	local right, rightGradient = edge(gui, 1)
	gui.Parent = player:WaitForChild("PlayerGui")

	local wanted = false
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.WantedState) :: RemoteEvent
	remote.OnClientEvent:Connect(function(state: Names.WantedState)
		wanted = typeof(state) == "table" and state.stars > 0
	end)

	local strength = 0 -- smoothed 0..1
	RunService.RenderStepped:Connect(function(dt)
		local target = 0
		if wanted and player:GetAttribute(Names.Attributes.ScreenLights) ~= false then
			local camera = workspace.CurrentCamera
			local from = if camera then camera.Focus.Position else Vector3.zero
			local nearest = RANGE
			for _, car in CollectionService:GetTagged(Names.Tags.PoliceCar) do
				if car:IsA("Model") and not car:GetAttribute(Names.Attributes.Roadblock) then
					local d = (car:GetPivot().Position - from).Magnitude
					if d < nearest then
						nearest = d
					end
				end
			end
			target = 1 - nearest / RANGE
		end
		strength += (target - strength) * math.min(dt * 4, 1)
		local alpha = MAX_ALPHA * strength * strength
		local redLeft = math.floor(os.clock() * FLASH_RATE) % 2 == 0
		-- The side that just flashed fades a little, like a rotating beacon.
		local phase = (os.clock() * FLASH_RATE) % 1
		local pulse = 0.65 + 0.35 * (1 - phase)
		setGlow(left, leftGradient, if redLeft then RED else BLUE, alpha * pulse)
		setGlow(right, rightGradient, if redLeft then BLUE else RED, alpha * (1.3 - pulse))
	end)
end

return ScreenLights
