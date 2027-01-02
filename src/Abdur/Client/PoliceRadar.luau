--!strict
-- Police radar: a slim top-down strip of your carriageway docked beside the minimap
-- (Shared/HudDock), shown only while the player is wanted. The player is a white arrow;
-- police and their traps are marks:
--   red / blue dot = cruiser, purple dot = interceptor, red bar = roadblock car,
--   orange tick = sawhorse, amber bar = spike strip, dim grey = traffic on your side.
-- Range: RANGE_BEHIND studs behind to RANGE_AHEAD ahead, so roadblocks and spikes show
-- before they're on screen. Reads replicated police models; no extra network traffic.
-- Trap warnings (Abdur 2026-11-24: small, blinking and highlighted, not a big banner):
-- up to three chips next to the radar, nearest first: icon, distance in metres and an
-- arrow pointing at the trap from the camera's view.
-- Incoming missiles (Abdur 2026-11-25) get a chip too, always first: red circle icon, seconds
-- to impact and an arrow at the landing spot (the tank's target circles, tagged
-- Names.Tags.MissileTarget with their server-time ImpactAt).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local HudDock = require(AbdurShared:WaitForChild("HudDock"))
local UiKit = require(script.Parent.UiKit)

local Highway = Contract.Highway
local Road = require(AbdurShared:WaitForChild("Road"))

local RANGE_BEHIND = 150
local RANGE_AHEAD = 650
local UPDATE_INTERVAL = 1 / 20
local WARNING_RANGE = 450 -- studs ahead at which a roadblock or spike strip is announced
local WARNING_SECONDS = 3.5 -- ... or this many seconds of driving
local SAME_TRAP = 45 -- trap pieces closer than this (along the road) are one warning
local STUDS_TO_METRES = 0.28 -- same scale as the map's waypoint distance
local MISSILE_RANGE = 600 -- studs from the car within which an incoming missile is shown

local COLORS = {
	Road = HudDock.Colors.Glass,
	LaneLine = Color3.fromRGB(120, 124, 136),
	Player = Color3.fromRGB(255, 255, 255),
	Cruiser = HudDock.Colors.Police1,
	Interceptor = Color3.fromRGB(190, 70, 255),
	Roadblock = HudDock.Colors.Roadblock,
	Sawhorse = Color3.fromRGB(255, 140, 40),
	Spikes = HudDock.Colors.Spikes,
	CruiserFlash = HudDock.Colors.Police2, -- cruisers blink red / blue like their lights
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
	Cruiser = Vector2.new(0.2, 0.03),
	Interceptor = Vector2.new(0.22, 0.034),
	Roadblock = Vector2.new(0.26, 0.016),
	Sawhorse = Vector2.new(0.16, 0.01),
	Spikes = Vector2.new(0.26, 0.024),
	Traffic = Vector2.new(0.14, 0.022),
}

type Trap = { kind: string, distance: number, at: Vector3, eta: number?, soon: boolean? }
type Chip = {
	frame: Frame,
	stroke: UIStroke,
	accent: Frame,
	icon: Frame,
	label: TextLabel?,
	distance: TextLabel,
	arrow: TextLabel,
	kind: string?,
}

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = UiKit.BoldFont
	label.TextColor3 = HudDock.Colors.Text
	label.TextStrokeTransparency = 0.6
	for key, value in props do
		(label :: any)[key] = value
	end
	label.Parent = parent
	return label
end

function PoliceRadar.Start()
	local player = Players.LocalPlayer
	local wantedRemote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.WantedState) :: RemoteEvent
	local compact = UiKit.IsCompact()

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurRadar"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 3 -- with the minimap (MapGui), under the menus
	local wanted = false
	-- Off while Nafis's main menu, a big panel or the tuning screen is up (and only on
	-- while wanted).
	local function busy(): boolean
		local me = Players.LocalPlayer
		return me:GetAttribute("InMenu") == true
			or me:GetAttribute("AbdurPanelOpen") == true
			or me:GetAttribute("InTuning") == true
			or me:GetAttribute("DeathCameraActive") == true
			or me:GetAttribute("OnFoot") == true
	end
	for _, name in { "InMenu", "AbdurPanelOpen", "InTuning", "DeathCameraActive", "OnFoot" } do
		Players.LocalPlayer:GetAttributeChangedSignal(name):Connect(function()
			gui.Enabled = wanted and not busy()
		end)
	end
	gui:SetAttribute("Owner", Names.Owner)

	local frame = Instance.new("Frame")
	frame.Name = "Radar"
	frame.BackgroundColor3 = COLORS.Road
	frame.BackgroundTransparency = 0.18
	frame.ClipsDescendants = true
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = HudDock.Colors.Edge
	stroke.Transparency = 0.82
	stroke.Thickness = 1
	stroke.Parent = frame
	UiKit.DropShadow(frame, 8, 3)

	-- Scope look: the strip fades out at the far ends.
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.75),
		NumberSequenceKeypoint.new(0.12, 0),
		NumberSequenceKeypoint.new(0.88, 0),
		NumberSequenceKeypoint.new(1, 0.75),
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
		line.BackgroundTransparency = 0.6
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
	playerMark.BackgroundTransparency = 1
	playerMark.Text = "▲"
	playerMark.TextScaled = true
	playerMark.TextColor3 = COLORS.Player
	playerMark.TextStrokeTransparency = 0.3
	playerMark.Font = Enum.Font.GothamBlack
	playerMark.ZIndex = 4
	playerMark.Parent = frame

	-- Trap chips, nearest first.
	local chips: { Chip } = {}
	local dock: HudDock.Dock = HudDock.Layout(1280, 684, compact)
	local function makeChip(): Chip
		local chipFrame = Instance.new("Frame")
		chipFrame.Name = "TrapChip"
		chipFrame.BackgroundColor3 = HudDock.Colors.Glass
		chipFrame.BackgroundTransparency = 0.12
		chipFrame.BorderSizePixel = 0
		chipFrame.Visible = false
		chipFrame.ZIndex = 2
		chipFrame.Parent = gui
		local chipCorner = Instance.new("UICorner")
		chipCorner.CornerRadius = UDim.new(0, 7)
		chipCorner.Parent = chipFrame
		local chipStroke = Instance.new("UIStroke")
		chipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		chipStroke.Thickness = 1.5
		chipStroke.Parent = chipFrame
		local accent = Instance.new("Frame")
		accent.Name = "Accent"
		accent.BorderSizePixel = 0
		accent.Size = UDim2.new(0, 3, 1, -10)
		accent.Position = UDim2.fromOffset(4, 5)
		accent.ZIndex = 3
		accent.Parent = chipFrame
		local chip: Chip = {
			frame = chipFrame,
			stroke = chipStroke,
			accent = accent,
			icon = Instance.new("Frame"), -- replaced by setKind
			label = nil,
			distance = text(chipFrame, {
				Name = "Distance",
				AnchorPoint = Vector2.new(1, 0.5),
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 3,
			}),
			arrow = text(chipFrame, {
				Name = "Arrow",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Font = Enum.Font.GothamBlack,
				Text = "▲",
				ZIndex = 3,
			}),
			kind = nil,
		}
		if not dock.compactChips then
			chip.label = text(chipFrame, {
				Name = "Label",
				AnchorPoint = Vector2.new(0, 0.5),
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 3,
			})
		end
		return chip
	end

	local function placeChip(chip: Chip, index: number)
		local box = dock.chips
		local h = box.h
		chip.frame.Position = UDim2.fromOffset(box.x, box.y + (index - 1) * (h + dock.chipGap))
		chip.frame.Size = UDim2.fromOffset(box.w, h)
		local iconSize = math.floor(h * 0.66)
		chip.icon.Size = UDim2.fromOffset(iconSize, iconSize)
		chip.icon.Position = UDim2.fromOffset(10 + iconSize / 2, h / 2)
		local textSize = if dock.compactChips then 12 else 14
		chip.distance.TextSize = textSize
		chip.distance.Position = UDim2.new(1, -(h * 0.75), 0.5, 0)
		chip.distance.Size = UDim2.fromOffset(if dock.compactChips then 34 else 48, h)
		chip.arrow.TextSize = textSize - 1
		chip.arrow.Position = UDim2.new(1, -(h * 0.38), 0.5, 0)
		chip.arrow.Size = UDim2.fromOffset(h * 0.6, h * 0.6)
		local label = chip.label
		if label then
			label.TextSize = 11
			label.Position = UDim2.fromOffset(14 + iconSize, h / 2)
			label.Size = UDim2.fromOffset(box.w - (14 + iconSize) - 48 - h * 0.75, h)
		end
	end

	local function setKind(chip: Chip, kind: string)
		if chip.kind == kind then
			return
		end
		chip.kind = kind
		chip.icon:Destroy()
		local icon = HudDock.TrapIcon(kind, 18)
		HudDock.SetIconZ(icon, 3)
		icon.Parent = chip.frame
		chip.icon = icon
		local color = HudDock.TrapColor(kind)
		chip.stroke.Color = color
		chip.accent.BackgroundColor3 = color
		chip.distance.TextColor3 = color
		local label = chip.label
		if label then
			label.Text = if kind=="Laser" then "LASER" elseif kind == "Spikes" then "SPIKES" elseif kind == "Missile" then "MISSILE" else "ROADBLOCK"
		end
	end

	local function applyLayout()
		local size = gui.AbsoluteSize
		if size.X < 100 or size.Y < 100 then
			return
		end
		dock = HudDock.Layout(size.X, size.Y, compact)
		local box = dock.radar
		frame.Position = UDim2.fromOffset(box.x, box.y)
		frame.Size = UDim2.fromOffset(box.w, box.h)
		playerMark.Size = UDim2.fromOffset(box.w * 0.6, box.w * 0.6)
		for i, chip in chips do
			placeChip(chip, i)
		end
	end
	for i = 1, 3 do
		chips[i] = makeChip()
	end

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
			markCorner.CornerRadius = UDim.new(0.4, 0)
			markCorner.Parent = mark
			mark.Parent = frame
			pool[index] = mark
		end
		return mark
	end

	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)
	applyLayout()

	wantedRemote.OnClientEvent:Connect(function(state: Names.WantedState)
		wanted = state.stars > 0
		gui.Enabled = wanted and not busy()
	end)

	local function hideChips()
		for _, chip in chips do
			chip.frame.Visible = false
		end
	end

	-- A single urgent warning above the road, with other hazards queued at the map.
	local ribbon = Instance.new("Frame")
	ribbon.Name = "PriorityWarning"
	ribbon.Visible = false
	ribbon.AnchorPoint = Vector2.new(.5,0)
	ribbon.BackgroundColor3 = Color3.fromRGB(12,17,27)
	ribbon.BackgroundTransparency = .05
	ribbon.Size = UDim2.fromOffset(320,58)
	ribbon.BorderSizePixel = 0
	ribbon.ZIndex = 6
	ribbon.Parent = gui
	UiKit.Corner(ribbon,10)
	local outline = Instance.new("UIStroke")
	outline.Parent = ribbon
	outline.Thickness = 1.4
	local scale = Instance.new("UIScale")
	scale.Parent = ribbon
	local badge = text(ribbon,{Name="Icon",Text="!",TextSize=25,Size=UDim2.fromOffset(34,34),Position=UDim2.fromOffset(11,12),ZIndex=8})
	badge.BackgroundTransparency = 0
	badge.TextColor3 = Color3.fromRGB(18,24,31)
	badge.TextStrokeTransparency = 1
	UiKit.Corner(badge,18)
	local main = text(ribbon,{Name="Title",Size=UDim2.fromOffset(184,24),Position=UDim2.fromOffset(56,7),TextSize=17,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=7})
	local hint = text(ribbon,{Name="Action",Size=UDim2.fromOffset(241,17),Position=UDim2.fromOffset(56,31),TextSize=13,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=7})
	local value = text(ribbon,{Name="Range",Size=UDim2.fromOffset(73,25),Position=UDim2.fromOffset(233,6),TextSize=18,TextXAlignment=Enum.TextXAlignment.Right,ZIndex=7})
	local gauge = Instance.new("Frame")
	gauge.Name="Proximity"
	gauge.BorderSizePixel=0
	gauge.Position=UDim2.fromOffset(12,54)
	gauge.ZIndex=7
	gauge.Parent=ribbon
	local function updateAlert(trap: Trap?, velocity: Vector3)
		ribbon.Visible = trap ~= nil
		if not trap then return end
		local isLaser = trap.kind=="Laser"
		local spikes = trap.kind=="Spikes"
		local eta = trap.eta
		local color=if isLaser then Color3.fromRGB(116,236,255) elseif spikes then Color3.fromRGB(255,205,73) else Color3.fromRGB(255,108,85)
		local urgent = if trap.soon then 0 elseif eta then 1-eta/(if isLaser then .9 else 1.3) else 1-trap.distance/math.max(WARNING_RANGE,velocity.Magnitude*WARNING_SECONDS)
		local intensity=math.clamp(urgent,.03,1)
		local h=gui.AbsoluteSize.Y
		scale.Scale=math.clamp(math.min(gui.AbsoluteSize.X/415,h/655),.66,1)
		local top=math.clamp(h*.2,90,190)-50
		local extra=if player:GetAttribute("HudAlert") then 39 else 0
		ribbon.Position=UDim2.new(.5,0,0,math.max(68,top+34+extra))
		badge.BackgroundColor3=color
		value.TextColor3=color
		gauge.BackgroundColor3=color
		outline.Color=color
		outline.Transparency=.57-.48*intensity
		gauge.Size=UDim2.fromOffset(296*intensity,3)
		main.Text=if isLaser then "UFO LASER" elseif eta then "MISSILE INBOUND" elseif spikes then "SPIKES AHEAD" else "ROADBLOCK AHEAD"
		value.Text=if trap.soon then "SOON" elseif eta then string.format("%.1f s",eta) else string.format("%d m",math.ceil(trap.distance*STUDS_TO_METRES))
		hint.Text=if trap.soon then "Police are getting ready, watch the road" elseif eta then "Move outside the marked circle" elseif spikes then "Avoid the marked strip" else "Look for a gap in the barrier"
	end
	local laserTag="AbdurLaserTarget"
	local function hasTarget(): boolean
		for _,tag in {laserTag, Names.Tags.MissileTarget} do
			for _,target in CollectionService:GetTagged(tag) do
				if target:GetAttribute("TargetUserId")==player.UserId then return true end
			end
		end
		return false
	end
	local elapsed = 0
	RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed < UPDATE_INTERVAL then return end
		elapsed = 0
		local showing = not busy() and (wanted or hasTarget())
		if gui.Enabled~=showing then gui.Enabled=showing end
		if not showing then ribbon.Visible=false return end

		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		local root = workspace:FindFirstChild("Abdur")
		local police = root and root:FindFirstChild("Police")
		if not body then
			frame.Visible = false
			for _, mark in pool do
				mark.Visible = false
			end
			hideChips()
			ribbon.Visible=false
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
		-- The strip draws the highway only: in the city it was an empty black bar, and the map's
		-- red zone shows the police there (Abdur 2026-12-24).
		frame.Visible = wanted and math.abs(lateral(body.Position)) <= Highway.GetRoadWidth()

		local traps: { Trap } = {}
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
			mark.BackgroundTransparency = 0.45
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
				if kind=="Spikes" or kind=="Roadblock" or kind=="Sawhorse" then
					-- In city streets and when driving against traffic, use the actual
					-- travel vector. Reject parallel roads and elevated crossings.
					local flat = Vector3.new(1,0,1)
					local v = body.AssemblyLinearVelocity*flat
					local dir = if v.Magnitude>12 then v.Unit else (body.CFrame.LookVector*flat)
					local delta=pivot-body.Position
					local forward=delta:Dot(dir)
					local across=math.abs(delta:Dot(dir:Cross(Vector3.yAxis)))
					local reach=math.clamp(v.Magnitude*WARNING_SECONDS,WARNING_RANGE,1000)
					local height=math.abs(delta.Y)
					if forward>0 and forward<reach and across<math.min(40,23+forward*.05) and height<math.max(10,forward*.065) then
						table.insert(traps,{kind=if kind=="Spikes" then "Spikes" else "Roadblock",distance=forward,at=pivot})
					end
				end
				if relative < -RANGE_BEHIND or relative > RANGE_AHEAD or math.abs(lateral(pivot)) > Highway.GetRoadWidth() then continue end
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

		-- Incoming missiles: soonest first, ahead of every trap.
		local serverNow = workspace:GetServerTimeNow()
		local missiles: { Trap } = {}
		for _,tag in {Names.Tags.MissileTarget,laserTag} do
			for _,target in CollectionService:GetTagged(tag) do
				local stamp=target:GetAttribute("ImpactAt")
				if not target:IsA("PVInstance") or typeof(stamp)~="number" then continue end
				local pos=target:GetPivot().Position
				local eta=stamp-serverNow
				local delta=pos-body.Position
				local projected=delta-body.AssemblyLinearVelocity*math.max(0,eta)
				local mine=target:GetAttribute("TargetUserId")==player.UserId
				if eta>0 and delta.Magnitude<MISSILE_RANGE and (mine or projected.Magnitude<38) then
					table.insert(missiles,{kind=if tag==laserTag then "Laser" else "Missile",distance=delta.Magnitude,at=pos,eta=eta})
				end
			end
		end
		table.sort(missiles, function(a, b)
			return (a.eta or 0) < (b.eta or 0)
		end)
		-- Warnings: nearest first, one chip per trap (a roadblock is several models).
		table.sort(traps, function(a, b)
			return a.distance < b.distance
		end)
		local warnings: { Trap } = {}
		for _, missile in missiles do
			if #warnings < dock.maxChips then
				table.insert(warnings, missile)
			end
		end
		for _, trap in traps do
			local merged = false
			for _, w in warnings do
				if w.kind == trap.kind and trap.distance - w.distance < SAME_TRAP then
					merged = true
					break
				end
			end
			if not merged and #warnings < dock.maxChips then
				table.insert(warnings, trap)
			end
		end
		-- One is coming (Server/Police sets TrapSoon seconds before it is there).
		local soon = player:GetAttribute("TrapSoon")
		for _, w in warnings do
			if w.kind == soon then
				soon = nil
			end
		end
		if wanted and typeof(soon) == "string" and #warnings < dock.maxChips then
			table.insert(warnings, { kind = soon, distance = 1000, at = body.CFrame * Vector3.new(0, 0, -1000), soon = true })
		end
		updateAlert(warnings[1],body.AssemblyLinearVelocity)
		local camera = workspace.CurrentCamera
		local look = if camera then camera.CFrame.LookVector else body.CFrame.LookVector
		local yaw = math.atan2(look.X, -look.Z)
		local now = os.clock()
		for i, chip in chips do
			local trap = warnings[i+1]
			if not trap then
				chip.frame.Visible = false
				continue
			end
			setKind(chip, trap.kind)
			placeChip(chip, i)
			local color = HudDock.TrapColor(trap.kind)
			local eta = trap.eta
			if trap.soon then
				chip.distance.Text = "soon"
			elseif eta then
				chip.distance.Text = string.format("%.1fs", eta) -- seconds to impact
			else
				local metres = math.floor(trap.distance * STUDS_TO_METRES)
				chip.distance.Text = if dock.compactChips then `{metres}m` else `{metres} m`
			end
			local offset = trap.at - body.Position
			chip.arrow.Rotation = math.deg(math.atan2(offset.X, -offset.Z) - yaw)
			-- Blink: the chip glows in the trap's colour, faster as it gets close (a missile
			-- always blinks fast).
			local rate = if player:GetAttribute(Names.Attributes.ScreenLights)==false then 0 elseif eta or trap.distance < 120 then 1.8 else 1

			local pulse = 0.5 + 0.5 * math.sin(now * rate * 2 * math.pi)
			chip.frame.BackgroundColor3 = HudDock.Colors.Glass:Lerp(color, 0.45 * pulse)
			chip.stroke.Transparency = 0.7 * (1 - pulse)
			chip.icon.BackgroundTransparency = 0.25 * (1 - pulse)
			chip.frame.Visible = true
		end
	end)
end

return PoliceRadar
