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
-- Escalates with the wanted level (2026-11-20): brighter and faster at higher stars, and
-- from 5 stars the light bars never fully leave the screen (sirens everywhere).
-- Photosensitivity (Nafis 2026-11-24: "tweaking out like epilepsy"): red/blue swaps were
-- 2.3-4.1 per second with a hard jump on every swap. Now a smooth red <-> blue cross-fade
-- at most 1.2 cycles a second (well under 3 flashes/s) and a softer peak.
local function maxAlpha(stars: number): number
	return 0.14 + 0.02 * math.clamp(stars, 1, 7) -- 0.16 at 1 star .. 0.28 at 7
end
local function flashRate(stars: number): number
	return 0.7 + 0.07 * math.clamp(stars, 1, 7) -- red/blue cycles per second (0.77 .. 1.19)
end
local function floorStrength(stars: number): number
	return if stars >= 5 then 0.35 + 0.1 * (stars - 5) else 0
end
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
	local stars = 0
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.WantedState) :: RemoteEvent
	remote.OnClientEvent:Connect(function(state: Names.WantedState)
		wanted = typeof(state) == "table" and state.stars > 0
		stars = if wanted then state.stars else 0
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
			target = math.max(1 - nearest / RANGE, floorStrength(stars))
		end
		strength += (target - strength) * math.min(dt * 4, 1)
		local alpha = maxAlpha(stars) * strength * strength
		-- Smooth cross-fade: each side eases between red and blue (no hard steps).
		local wave = 0.5 + 0.5 * math.sin(os.clock() * flashRate(stars) * 2 * math.pi)
		local leftColor = RED:Lerp(BLUE, wave)
		local rightColor = BLUE:Lerp(RED, wave)
		local pulse = 0.85 + 0.15 * math.abs(wave - 0.5) * 2
		setGlow(left, leftGradient, leftColor, alpha * pulse)
		setGlow(right, rightGradient, rightColor, alpha * pulse)
	end)
end

return ScreenLights
