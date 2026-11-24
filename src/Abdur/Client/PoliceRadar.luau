--!strict
-- Police radar: a narrow top-down strip of the highway on the left edge, shown only while
-- the player is wanted. The player is a white arrow; police and their traps are marks:
--   red dot = cruiser, purple dot = interceptor, white bar = roadblock car,
--   orange tick = sawhorse, yellow bar = spike strip, dim grey = traffic on your side.
-- Cruisers blink red / blue; the ends of the strip fade like a scope.
-- Range: RANGE_BEHIND studs behind to RANGE_AHEAD ahead, so roadblocks and spikes show
-- before they're on screen. Reads replicated police models; no extra network traffic.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local UiKit = require(script.Parent.UiKit)

local Highway = Contract.Highway
local Road = require(AbdurShared:WaitForChild("Road"))

local RANGE_BEHIND = 150
local RANGE_AHEAD = 650
local UPDATE_INTERVAL = 1 / 20
local WARNING_RANGE = 350 -- studs ahead at which a roadblock or spike strip is announced

local COLORS = {
	Road = Color3.fromRGB(28, 28, 32),
	LaneLine = Color3.fromRGB(80, 80, 88),
	Player = Color3.fromRGB(255, 255, 255),
	Cruiser = Color3.fromRGB(255, 50, 50),
	Interceptor = Color3.fromRGB(190, 70, 255),
	Roadblock = Color3.fromRGB(235, 235, 235),
	Sawhorse = Color3.fromRGB(255, 130, 20),
	Spikes = Color3.fromRGB(255, 210, 30),
	CruiserFlash = Color3.fromRGB(60, 120, 255), -- cruisers blink red / blue like their lights
	Traffic = Color3.fromRGB(150, 150, 160),
}

type MarkKind = "Cruiser" | "Interceptor" | "Roadblock" | "Sawhorse" | "Spikes" | "Traffic"

local PoliceRadar = {}

local DRESSING = { TrafficCone = true, RoadFlare = true, PoliceOfficerStanding = true }

local function classify(model: Instance): MarkKind?
	if not model:IsA("Model") then
		return nil
	end
	if model:GetAttribute(Names.Attributes.SpikeStrip) then
		return "Spikes"
	elseif DRESSING[model.Name] then
		return nil -- cones, flares and the standing officer aren't worth a radar mark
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
	Spikes = Vector2.new(0.24, 0.022),
	Traffic = Vector2.new(0.14, 0.02),
}

function PoliceRadar.Start()
	local player = Players.LocalPlayer
	local wantedRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.WantedState) :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurRadar"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local wanted = false
	-- Off while Nafis's main menu is up (and only on while wanted).
	Players.LocalPlayer:GetAttributeChangedSignal("InMenu"):Connect(function()
		gui.Enabled = wanted and Players.LocalPlayer:GetAttribute("InMenu") ~= true
	end)
	gui:SetAttribute("Owner", Names.Owner)

	local frame = Instance.new("Frame")
	frame.Name = "Radar"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	-- Desktop: mid-left, below the chat window. Compact (touch): higher and shorter, so it
	-- stays above the thumbstick area at the bottom-left.
	local compact = UiKit.IsCompact()
	local centreY = if compact then 0.36 else 0.52
	frame.Position = UDim2.new(0, 12, centreY, 0)
	frame.Size = UDim2.fromScale(0.05, 0.3)
	frame.BackgroundColor3 = COLORS.Road
	frame.BackgroundTransparency = 0.25
	frame.ClipsDescendants = true
	frame.Parent = gui
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MinSize = if compact then Vector2.new(36, 100) else Vector2.new(40, 120)
	sizeLimit.MaxSize = if compact then Vector2.new(56, 160) else Vector2.new(76, 230)
	sizeLimit.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(0, 0, 0)
	stroke.Transparency = 0.4
	stroke.Thickness = 2
	stroke.Parent = frame
	UiKit.DropShadow(frame, 8, 3)

	-- Scope look: the strip fades out at the far ends.
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.12, 0),
		NumberSequenceKeypoint.new(0.88, 0),
		NumberSequenceKeypoint.new(1, 0.7),
	})
	fade.Parent = frame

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

	-- Trap warning to the right of the radar: "SPIKES AHEAD 240" / "ROADBLOCK AHEAD 310".
	local warning = Instance.new("TextLabel")
	warning.Name = "TrapWarning"
	warning.AnchorPoint = Vector2.new(0, 0.5)
	-- Portrait phones (under 500 px wide): under the radar, clear of the lifted speedometer.
	local function placeWarning()
		local camera = workspace.CurrentCamera
		local narrow = camera ~= nil and camera.ViewportSize.X < 500
		-- Narrow: under the radar instead of beside it (no room between radar and popups).
		warning.AnchorPoint = if narrow then Vector2.new(0, 0) else Vector2.new(0, 0.5)
		warning.Position = if narrow
			then UDim2.new(0, 12, centreY, 84)
			else UDim2.new(0, if compact then 76 else 96, centreY, 0)
		warning.Size = if narrow
			then UDim2.fromOffset(108, 34)
			elseif compact then UDim2.fromOffset(130, 34)
			else UDim2.fromOffset(170, 40)
	end
	-- Narrower on touch devices so it stays clear of the score panel on small phones.
	warning.Size = if compact then UDim2.fromOffset(130, 34) else UDim2.fromOffset(170, 40)
	warning.BackgroundColor3 = COLORS.Road
	warning.BackgroundTransparency = 0.25
	warning.Font = Enum.Font.GothamBlack
	warning.TextScaled = true
	warning.TextColor3 = COLORS.Spikes
	warning.TextStrokeTransparency = 0.4
	warning.Visible = false
	warning.Parent = gui
	placeWarning()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeWarning)
	end
	local warningPadding = Instance.new("UIPadding")
	warningPadding.PaddingLeft = UDim.new(0, 6)
	warningPadding.PaddingRight = UDim.new(0, 6)
	warningPadding.PaddingTop = UDim.new(0, 4)
	warningPadding.PaddingBottom = UDim.new(0, 4)
	warningPadding.Parent = warning
	local warningCorner = Instance.new("UICorner")
	warningCorner.CornerRadius = UDim.new(0, 6)
	warningCorner.Parent = warning
	UiKit.DropShadow(warning, 6, 2)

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
		wanted = state.stars > 0
		gui.Enabled = wanted and Players.LocalPlayer:GetAttribute("InMenu") ~= true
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
			warning.Visible = false
			return
		end

		-- Read the road in the player's travel frame (two-way highway): "ahead" is the
		-- way they're driving and the strip shows their own carriageway.
		-- Shared/Road: today's straight road or the beltway loop (alongs measured around the
		-- player so the strip works across the loop's seam).
		local playerRaw, playerLateral = Road.Locate(body.Position)
		local southbound = playerLateral < Highway.GetSouthboundOffset() / 2
		local sign = if southbound then -1 else 1
		local centre = if southbound then Highway.GetSouthboundOffset() else 0
		local function along(position: Vector3): number
			return sign * Road.Unwrap(Road.Along(position), playerRaw)
		end
		local function lateral(position: Vector3): number
			return sign * (Road.Lateral(position) - centre)
		end

		local playerAlong = along(body.Position)
		playerMark.Position = toRadar(0, lateral(body.Position))

		local nearestTrap: MarkKind? = nil
		local nearestTrapDistance = WARNING_RANGE
		local used = 0
		local flashOn = os.clock() % 0.25 < 0.125 -- police marks blink red / blue
		-- Traffic first (dim, under the police marks): plan a gap through it.
		for _, traffic in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
			if not traffic:IsA("Model") then
				continue
			end
			local pivot = traffic:GetPivot().Position
			local relative = along(pivot) - playerAlong
			local side = lateral(pivot)
			if relative < -RANGE_BEHIND or relative > RANGE_AHEAD or math.abs(side) > Highway.GetRoadWidth() / 2 then
				continue -- out of range, or on the other carriageway
			end
			used += 1
			local mark = getMark(used)
			local size = MARK_SIZES.Traffic
			mark.Size = UDim2.fromScale(size.X, size.Y)
			mark.Position = toRadar(relative, side)
			mark.BackgroundColor3 = COLORS.Traffic
			mark.BackgroundTransparency = 0.35
			mark.ZIndex = 1
			mark.Visible = true
		end
		if police then
			for _, model in police:GetChildren() do
				local kind = classify(model)
				if not kind then
					continue
				end
				local pivot = (model :: Model):GetPivot().Position
				local relative = along(pivot) - playerAlong
				if relative < -RANGE_BEHIND or relative > RANGE_AHEAD then
					continue
				end
				if (kind == "Spikes" or kind == "Roadblock") and relative > 0 and relative < nearestTrapDistance then
					nearestTrap = kind
					nearestTrapDistance = relative
				end
				used += 1
				local mark = getMark(used)
				local size = MARK_SIZES[kind]
				mark.Size = UDim2.fromScale(size.X, size.Y)
				mark.Position = toRadar(relative, lateral(pivot))
				mark.BackgroundColor3 = if (kind == "Cruiser" or kind == "Interceptor") and flashOn
					then COLORS.CruiserFlash
					else COLORS[kind]
				mark.BackgroundTransparency = 0
				mark.ZIndex = 2
				mark.Visible = true
			end
		end
		for i = used + 1, #pool do
			pool[i].Visible = false
		end

		if nearestTrap then
			local label = if nearestTrap == "Spikes" then "SPIKES AHEAD" else "ROADBLOCK AHEAD"
			warning.Text = `⚠ {label} {math.floor(nearestTrapDistance)}`
			warning.TextColor3 = COLORS[nearestTrap]
			-- Flash twice a second so it's noticed at speed.
			warning.Visible = os.clock() % 0.5 < 0.35
		else
			warning.Visible = false
		end
	end)
end

return PoliceRadar
