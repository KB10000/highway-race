--!strict
-- What you see of the world events (Server/WorldEvents). Abdur 2026-12-30: "easy to see, not anything
-- colorful and big words on the screen, cool, developed and natural". So a race checkpoint is a real
-- thing on the road: a slim black light post at each kerb with a soft white light over it, and a
-- painted line between them (chequered at the start and the finish). The crate has signal smoke.
-- Words: one small plain line under the stars. The map marker is Nafis's MapGui.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Contract = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Contract"))
local UiKit = require(script.Parent.UiKit)

local BLACK, PAINT = Color3.fromRGB(24, 25, 28), Color3.fromRGB(232, 232, 226)
local GLOW = Color3.fromRGB(255, 244, 224)
local PLACES = { "1st", "2nd", "3rd" }
local POST = 13 -- studs high
local SHAFT = 90 -- the soft light over a post, seen from far off

type Post = { model: Model, foot: CFrame, down: number? }

local WorldEvents = {}

local function placeName(place: number): string
	return PLACES[place] or `{place}th`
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

	local function piece(model: Instance, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Size, p.CFrame, p.Color, p.Material = size, at, color, material
		p.Parent = model
		return p
	end

	-- A post at the kerb. `chequered`: the start and the finish carry a black and white band.
	local function buildPost(foot: CFrame, chequered: boolean): Post
		local model = Instance.new("Model")
		local base = piece(model, Vector3.new(1.7, 0.5, 1.7), foot * CFrame.new(0, 0.25, 0), BLACK, Enum.Material.Metal)
		piece(model, Vector3.new(0.7, POST, 0.7), foot * CFrame.new(0, POST / 2, 0), BLACK, Enum.Material.Metal)
		-- The lit strips look towards the driver and towards the road.
		local top = foot * CFrame.new(0, POST * 0.62, 0)
		local strip = piece(model, Vector3.new(0.3, POST * 0.6, 0.12), top * CFrame.new(0, 0, 0.38), GLOW, Enum.Material.Neon)
		piece(model, Vector3.new(0.12, POST * 0.6, 0.3), top * CFrame.new(0.38, 0, 0), GLOW, Enum.Material.Neon)
		piece(model, Vector3.new(0.12, POST * 0.6, 0.3), top * CFrame.new(-0.38, 0, 0), GLOW, Enum.Material.Neon)
		if chequered then
			for y = 0, 3 do
				for x = 0, 1 do
					local color = if (x + y) % 2 == 0 then PAINT else BLACK
					local at = foot * CFrame.new(x * 0.9 - 0.45, 2 + y * 0.9, 0)
					piece(model, Vector3.new(0.9, 0.9, 0.9), at, color, Enum.Material.SmoothPlastic)
				end
			end
		end
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = GLOW, 24, 1.6
		light.Parent = strip
		local low, high = Instance.new("Attachment"), Instance.new("Attachment")
		low.Position, high.Position = Vector3.new(0, POST, 0), Vector3.new(0, POST + SHAFT, 0)
		low.Parent, high.Parent = base, base
		local shaft = Instance.new("Beam")
		shaft.Attachment0, shaft.Attachment1 = low, high
		shaft.FaceCamera = true
		shaft.Width0, shaft.Width1 = 1.1, 3.2
		shaft.Color = ColorSequence.new(GLOW)
		shaft.LightEmission, shaft.LightInfluence = 0.6, 0
		shaft.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.5, 0.82),
			NumberSequenceKeypoint.new(1, 1),
		})
		shaft.Parent = base
		model.PrimaryPart = base
		model.WorldPivot = foot
		model.Parent = folder
		return { model = model, foot = foot }
	end

	-- The ground at the kerb; behind the fence or a little further along when something stands there.
	local function footAt(at: Vector3, way: Vector3, side: number): CFrame
		local best = at
		local right = way:Cross(Vector3.yAxis)
		for i = 0, 17 do
			local step = i // 2
			local along = 5 * math.ceil(step / 2) * (if step % 2 == 0 then 1 else -1)
			local spot = at + right * (side + math.sign(side) * 2.6 * (i % 2)) + way * along
			local hit = workspace:Raycast(spot + Vector3.new(0, 5, 0), Vector3.new(0, -14, 0))
			local ground = if hit then hit.Position else spot
			local taken = false
			for _, near in workspace:GetPartBoundsInBox(CFrame.new(ground + Vector3.new(0, 7.5, 0)), Vector3.new(3, 12, 3)) do
				taken = taken or near.Transparency < 1
			end
			if i == 0 or not taken then
				best = ground
			end
			if not taken then
				break
			end
		end
		return CFrame.lookAt(best, best + way)
	end

	local gate: Model? = nil
	local far: (() -> ())? = nil -- lays the checkpoint again once the road there has loaded
	local farAt = Vector3.zero
	local posts: { Post } = {}
	local setGate: (Vector3?, Vector3?, number?, boolean?) -> ()
	function setGate(at, way, wide, chequered)
		for _, post in posts do
			post.model:Destroy()
		end
		table.clear(posts)
		if gate then
			gate:Destroy()
			gate = nil
		end
		far = nil
		if not at or not way or not wide then
			return
		end
		for _, side in { -1, 1 } do
			table.insert(posts, buildPost(footAt(at, way, side * (wide / 2 + 1.6)), chequered == true))
		end
		-- The line on the road, laid on what is really there.
		local line = Instance.new("Model")
		local hit = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0))
		if (at - workspace.CurrentCamera.CFrame.Position).Magnitude > 450 then
			farAt = at
			far = function()
				setGate(at, way, wide, chequered)
			end
		end
		local ground = CFrame.lookAt(if hit then hit.Position else at, (if hit then hit.Position else at) + way)
		local rows, cells = if chequered then 2 else 1, if chequered then math.floor(wide / 2) else 1
		for row = 1, rows do
			for cell = 1, cells do
				if chequered and (row + cell) % 2 == 0 then
					continue
				end
				local x = ((cell - 0.5) / cells - 0.5) * (wide - 1)
				local size = Vector3.new((wide - 1) / cells, 0.08, if chequered then 2 else 1.6)
				piece(line, size, ground * CFrame.new(x, 0.05, (row - 1) * 2), PAINT, Enum.Material.SmoothPlastic)
			end
		end
		line.Parent = folder
		gate = line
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
	line.Size = UDim2.fromOffset(420, 24)
	line.BackgroundTransparency = 1
	line.FontFace = UiKit.Font
	line.TextSize = 18
	line.TextColor3 = Color3.fromRGB(244, 244, 240)
	line.Visible = false
	local edge = Instance.new("UIStroke") -- readable on a bright sky
	edge.Thickness, edge.Transparency = 1.4, 0.45
	edge.Parent = line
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
		smoke.Color = ColorSequence.new(Color3.fromRGB(214, 120, 74))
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
			say("Supply drop nearby, marked on your map", 6)
			task.delay(data.land, burst, data.at, Color3.fromRGB(190, 175, 150), 26)
		elseif what == "DropOver" then
			setSignal(nil)
			if data.id == player.UserId then
				say(`You got the crate  +{UiKit.FormatCash(data.pay)}`, 5)
				UiKit.PlaySound("Win")
			elseif data.name then
				say(`{data.name} got the crate`, 4)
			end
		elseif what == "RaceOpen" then
			setGate(data.at, data.way, data.wide, true)
			say("Street race nearby, marked on your map", 6)
		elseif what == "RaceCount" then
			say(`Race starts in {data}`, 1.3)
			UiKit.PlaySound("Tick", if data <= 3 then 1.4 else 1)
		elseif what == "RaceNext" then
			if not race then
				UiKit.PlaySound("Confirm")
			elseif data.gate > race.gate then
				UiKit.PlaySound("Coin", 1 + data.gate * 0.04)
			end
			if not race or data.gate ~= race.gate then
				setGate(data.at, data.way, data.wide, data.gate == data.gates)
			end
			race = data
		elseif what == "RaceResult" then
			race = nil
			setGate(nil)
			if data.place == 0 then
				say("Race over", 3)
			else
				local pay = if data.pay and data.pay > 0 then `  +{UiKit.FormatCash(data.pay)}` else ""
				say(`You finished {placeName(data.place)}{pay}`, 5)
				UiKit.PlaySound(if data.place == 1 then "Win" else "WinSmall")
			end
		elseif what == "RaceGo" or what == "RaceOver" then
			if not race then
				setGate(nil)
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		if far and (farAt - workspace.CurrentCamera.CFrame.Position).Magnitude < 420 then
			far()
		end
		-- A car that runs over a post knocks it flat, away from the car.
		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		for _, post in posts do
			local base = post.model.PrimaryPart
			if not post.down and body and base then
				local gap = body.CFrame:PointToObjectSpace(post.foot.Position)
				local half = body.Size / 2
				if math.abs(gap.X) < half.X + 1.2 and math.abs(gap.Z) < half.Z + 2 and math.abs(gap.Y) < 8 then
					post.down = os.clock()
					post.foot = CFrame.lookAt(post.foot.Position, post.foot.Position + body.CFrame.LookVector * Vector3.new(1, 0, 1))
					for _, d in post.model:GetDescendants() do
						if d:IsA("Beam") then
							d.Enabled = false
						end
					end
					post.model.WorldPivot = post.foot
				end
			elseif post.down and os.clock() - post.down < 0.5 then
				local fall = math.min((os.clock() - post.down) / 0.3, 1)
				post.model:PivotTo(post.foot * CFrame.Angles(-math.rad(87) * fall * fall, 0, 0))
			end
		end
		if race then
			local seconds = math.max(workspace:GetServerTimeNow() - race.startedAt, 0)
			line.Text = string.format(
				"%s of %d      checkpoint %d of %d      %d:%02d",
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
