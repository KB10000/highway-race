--!strict
-- What you see of the world events (Server/WorldEvents): the start zone and the checkpoints as a
-- ring of light on the road, smoke and dust at the supply crate, and one small race line under the
-- stars. The map marker is Nafis's MapGui; the announcement is the normal server alert.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local EventMath = require(AbdurShared:WaitForChild("EventMath"))
local UiKit = require(script.Parent.UiKit)

local GOLD = Color3.fromRGB(255, 190, 60)
local LIME = Color3.fromRGB(150, 240, 90)
local INK = Color3.fromRGB(9, 11, 18)
local PLACES = { "1ST", "2ND", "3RD" }
local PIECES = 28

type Ring = { parts: { Part }, at: Vector3?, radius: number, color: Color3, bornAt: number }

local WorldEvents = {}

local function placeName(place: number): string
	return PLACES[place] or `{place}TH`
end

function WorldEvents.Start()
	local player = Players.LocalPlayer
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild("Abdur_WorldEvent", 60)
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "AbdurWorldEventFx"
	folder.Parent = workspace

	local function newRing(): Ring
		local parts = {}
		for i = 1, PIECES do
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
			p.Material = Enum.Material.Neon
			p.Transparency = 1
			p.Parent = folder
			parts[i] = p
		end
		return { parts = parts, at = nil, radius = 0, color = GOLD, bornAt = 0 }
	end
	local ring = newRing()
	local function setRing(at: Vector3?, radius: number, color: Color3)
		ring.at, ring.radius, ring.color, ring.bornAt = at, radius, color, os.clock()
		for i, p in ring.parts do
			if at then
				local angle = i / PIECES * math.pi * 2
				local spot = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
				p.Size = Vector3.new(0.9, 0.12, radius * math.pi * 2 / PIECES * 0.55)
				p.CFrame = CFrame.lookAt(spot, spot + Vector3.new(-math.sin(angle), 0, math.cos(angle)))
				p.Color = color
			else
				p.Transparency = 1
			end
		end
	end

	-- One slim line under the stars: place, checkpoint, time.
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurRace"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")
	UiKit.HideWhenBusy(gui)
	local line = Instance.new("TextLabel")
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.new(0.5, 0, 0, 92)
	line.Size = UDim2.fromOffset(270, 30)
	line.BackgroundColor3 = INK
	line.BackgroundTransparency = 0.2
	line.FontFace = UiKit.BoldFont
	line.TextSize = 17
	line.TextColor3 = Color3.new(1, 1, 1)
	line.RichText = true
	line.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = line
	line.Parent = gui

	local race: { [string]: any }? = nil
	local sayUntil = 0
	local function say(text: string, seconds: number)
		line.Text = text
		line.Visible = true
		sayUntil = os.clock() + seconds
	end

	local function burst(at: Vector3, color: Color3, count: number)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
		p.Size = Vector3.one
		p.Position = at + Vector3.new(0, 2, 0)
		local dust = Instance.new("ParticleEmitter")
		dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
		dust.Color = ColorSequence.new(color)
		dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 11) })
		dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		dust.Speed = NumberRange.new(10, 22)
		dust.SpreadAngle = Vector2.new(85, 85)
		dust.Drag = 3
		dust.Lifetime = NumberRange.new(0.8, 1.6)
		dust.Rate = 0
		dust.Parent = p
		p.Parent = folder
		dust:Emit(count)
		task.delay(3, function()
			p:Destroy()
		end)
	end

	-- Signal smoke from the ground where the crate comes down.
	local signal: Part? = nil
	local function setSignal(at: Vector3?)
		if signal then
			local old = signal
			signal = nil
			local smoke = old:FindFirstChildOfClass("ParticleEmitter")
			if smoke then
				smoke.Enabled = false
			end
			task.delay(6, function()
				old:Destroy()
			end)
		end
		if not at then
			return
		end
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
		p.Size = Vector3.one
		p.Position = at + Vector3.new(9, 0.5, 0)
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(255, 140, 50))
		smoke.LightEmission = 0.15
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 15) })
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.6, 0.65),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Speed = NumberRange.new(12, 17)
		smoke.SpreadAngle = Vector2.new(7, 7)
		smoke.Acceleration = Vector3.new(2, 0, 1)
		smoke.Lifetime = NumberRange.new(4, 6)
		smoke.Rate = 11
		smoke.Parent = p
		p.Parent = folder
		signal = p
	end

	remote.OnClientEvent:Connect(function(what: string, data: any)
		if what == "Drop" then
			setSignal(data.at)
			setRing(data.at, EventMath.Drop.Range, GOLD)
			task.delay(data.land, burst, data.at, Color3.fromRGB(190, 175, 150), 26)
		elseif what == "DropOver" then
			setSignal(nil)
			setRing(nil, 0, GOLD)
			if data.id then
				burst(data.at, GOLD, 30)
			end
			if data.id == player.UserId then
				UiKit.PlaySound("Win")
			end
		elseif what == "RaceOpen" then
			setRing(data.at, data.zone, LIME)
		elseif what == "RaceCount" then
			say(if data <= 3 then `<b>{data}</b>` else `RACE STARTS IN  <b>{data}</b>`, 1.3)
			UiKit.PlaySound("Tick", if data <= 3 then 1.4 else 1)
		elseif what == "RaceGo" then
			setRing(nil, 0, LIME)
		elseif what == "RaceNext" then
			if race and data.gate > race.gate then
				UiKit.PlaySound("Coin", 1 + data.gate * 0.04)
			elseif not race then
				UiKit.PlaySound("Confirm")
			end
			race = data
			setRing(data.at, EventMath.Race.Gate * 0.55, if data.gate == data.gates then GOLD else LIME)
		elseif what == "RaceResult" then
			race = nil
			setRing(nil, 0, LIME)
			if data.place == 0 then
				say("RACE OVER", 3)
			else
				local pay = if data.pay and data.pay > 0 then `  +{UiKit.FormatCash(data.pay)}` else ""
				say(`FINISHED  <font color="#FFBE3C">{placeName(data.place)}</font>{pay}`, 5)
				UiKit.PlaySound(if data.place == 1 then "Win" else "WinSmall")
			end
		elseif what == "RaceOver" then
			if not race then
				setRing(nil, 0, LIME)
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		if ring.at then
			local pulse = 0.5 + 0.5 * math.sin((os.clock() - ring.bornAt) * 4)
			local fade = math.clamp((os.clock() - ring.bornAt) / 0.3, 0, 1)
			for _, p in ring.parts do
				p.Transparency = 1 - (0.35 + 0.4 * pulse) * fade
			end
		end
		if race then
			local seconds = math.max(workspace:GetServerTimeNow() - race.startedAt, 0)
			line.Text = string.format(
				'<font color="#FFBE3C">%s</font> / %d      GATE %d / %d      %d:%02d',
				placeName(race.place),
				race.field,
				race.gate,
				race.gates,
				seconds // 60,
				seconds % 60
			)
			line.Visible = true
		elseif line.Visible and os.clock() > sayUntil then
			line.Visible = false
		end
	end)
end

return WorldEvents
