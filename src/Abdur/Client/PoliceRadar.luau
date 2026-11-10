--!strict
-- Police radar: a narrow top-down strip of the highway on the left edge, shown only while
-- the player is wanted. The player is a white arrow; police and their traps are marks:
--   red dot = cruiser, purple dot = interceptor, white bar = roadblock car,
--   orange tick = sawhorse, yellow bar = spike strip.
-- Range: RANGE_BEHIND studs behind to RANGE_AHEAD ahead, so roadblocks and spikes show
-- before they're on screen. Reads replicated police models; no extra network traffic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)

local Highway = Contract.Highway

local RANGE_BEHIND = 150
local RANGE_AHEAD = 650
local UPDATE_INTERVAL = 1 / 20

local COLORS = {
	Road = Color3.fromRGB(28, 28, 32),
	LaneLine = Color3.fromRGB(80, 80, 88),
	Player = Color3.fromRGB(255, 255, 255),
	Cruiser = Color3.fromRGB(255, 50, 50),
	Interceptor = Color3.fromRGB(190, 70, 255),
	Roadblock = Color3.fromRGB(235, 235, 235),
	Sawhorse = Color3.fromRGB(255, 130, 20),
	Spikes = Color3.fromRGB(255, 210, 30),
}

type MarkKind = "Cruiser" | "Interceptor" | "Roadblock" | "Sawhorse" | "Spikes"

local PoliceRadar = {}

local function classify(model: Instance): MarkKind?
	if not model:IsA("Model") then
		return nil
	end
	if model:GetAttribute(Names.Attributes.SpikeStrip) then
		return "Spikes"
	elseif model:GetAttribute(Names.Attributes.Roadblock) then
		return if model.Name == "Sawhorse" then "Sawhorse" else "Roadblock"
	elseif model:GetAttribute(Names.Attributes.Interceptor) then
		return "Interceptor"
	elseif model.Name == "PoliceCar" then
		return "Cruiser"
	end
	return nil
end

-- Size of a mark, in fractions of the radar (width, height).
local MARK_SIZES: { [MarkKind]: Vector2 } = {
	Cruiser = Vector2.new(0.18, 0.025),
	Interceptor = Vector2.new(0.2, 0.03),
	Roadblock = Vector2.new(0.24, 0.012),
	Sawhorse = Vector2.new(0.16, 0.008),
	Spikes = Vector2.new(0.24, 0.008),
}

function PoliceRadar.Start()
	local player = Players.LocalPlayer
	local wantedRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.WantedState) :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurRadar"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui:SetAttribute("Owner", Names.Owner)

	local frame = Instance.new("Frame")
	frame.Name = "Radar"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	-- Mid-left, below the chat window (top-left) and above most of the phone thumbstick area.
	frame.Position = UDim2.new(0, 12, 0.52, 0)
	frame.Size = UDim2.fromScale(0.05, 0.3)
	frame.BackgroundColor3 = COLORS.Road
	frame.BackgroundTransparency = 0.25
	frame.ClipsDescendants = true
	frame.Parent = gui
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MinSize = Vector2.new(40, 120)
	sizeLimit.MaxSize = Vector2.new(64, 220)
	sizeLimit.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(0, 0, 0)
	stroke.Transparency = 0.4
	stroke.Thickness = 2
	stroke.Parent = frame

	for lane = 1, Highway.LaneCount - 1 do
		local line = Instance.new("Frame")
		line.Name = "LaneLine"
		line.AnchorPoint = Vector2.new(0.5, 0)
		line.Position = UDim2.fromScale(lane / Highway.LaneCount, 0)
		line.Size = UDim2.new(0, 1, 1, 0)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = COLORS.LaneLine
		line.Parent = frame
	end

	local function toRadar(relativeAlong: number, lateral: number): UDim2
		local x = (lateral + Highway.GetRoadWidth() / 2) / Highway.GetRoadWidth()
		local y = 1 - (relativeAlong + RANGE_BEHIND) / (RANGE_BEHIND + RANGE_AHEAD)
		return UDim2.fromScale(math.clamp(x, 0, 1), y)
	end

	local playerMark = Instance.new("TextLabel")
	playerMark.Name = "Player"
	playerMark.AnchorPoint = Vector2.new(0.5, 0.5)
	playerMark.Size = UDim2.fromScale(0.34, 0.07)
	playerMark.BackgroundTransparency = 1
	playerMark.Text = "▲"
	playerMark.TextScaled = true
	playerMark.TextColor3 = COLORS.Player
	playerMark.Font = Enum.Font.GothamBlack
	playerMark.ZIndex = 3
	playerMark.Parent = frame

	-- Reused mark frames, so the radar creates nothing per frame once warmed up.
	local pool: { Frame } = {}
	local function getMark(index: number): Frame
		local mark = pool[index]
		if not mark then
			mark = Instance.new("Frame")
			mark.Name = "Mark"
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.BorderSizePixel = 0
			mark.ZIndex = 2
			local markCorner = Instance.new("UICorner")
			markCorner.CornerRadius = UDim.new(0.3, 0)
			markCorner.Parent = mark
			mark.Parent = frame
			pool[index] = mark
		end
		return mark
	end

	gui.Parent = player:WaitForChild("PlayerGui")

	wantedRemote.OnClientEvent:Connect(function(state: Names.WantedState)
		gui.Enabled = state.stars > 0
	end)

	local elapsed = 0
	RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if not gui.Enabled or elapsed < UPDATE_INTERVAL then
			return
		end
		elapsed = 0

		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		local root = workspace:FindFirstChild("Abdur")
		local police = root and root:FindFirstChild("Police")
		if not body then
			for _, mark in pool do
				mark.Visible = false
			end
			return
		end

		local playerAlong = Highway.GetDistanceAlong(body.Position)
		playerMark.Position = toRadar(0, Highway.GetLateralOffset(body.Position))

		local used = 0
		if police then
			for _, model in police:GetChildren() do
				local kind = classify(model)
				if not kind then
					continue
				end
				local pivot = (model :: Model):GetPivot().Position
				local relative = Highway.GetDistanceAlong(pivot) - playerAlong
				if relative < -RANGE_BEHIND or relative > RANGE_AHEAD then
					continue
				end
				used += 1
				local mark = getMark(used)
				local size = MARK_SIZES[kind]
				mark.Size = UDim2.fromScale(size.X, size.Y)
				mark.Position = toRadar(relative, Highway.GetLateralOffset(pivot))
				mark.BackgroundColor3 = COLORS[kind]
				mark.Visible = true
			end
		end
		for i = used + 1, #pool do
			pool[i].Visible = false
		end
	end)
end

return PoliceRadar
