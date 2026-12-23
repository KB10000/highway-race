--!strict
-- Hood job boards, the client side (Server/JobBoards checks and pays everything):
--   * The offers panel: "Pick a job" on a board shows 2-3 package runs (area, distance, time,
--     pay). Tap one to take it.
--   * A JOB button in the shared menu while a run is on: the time left; tap twice to cancel.
--   * The black van, local to you only, parked at the curb where the server put
--     "AbdurJobTarget" (Nafis/Client/MapGui routes there like a waypoint you can't clear).
--   * Short notes ("Lose the cops first", "DELIVERED +$1,200") in a toast.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local UiKit = require(script.Parent.UiKit)

local JobBoard = {}

local player = Players.LocalPlayer
local STUDS_TO_M = 0.28

type OfferView = { area: string, length: number, pay: number, xp: number, time: number }

local function km(studs: number): string
	return string.format("%.1f km", studs * STUDS_TO_M / 1000)
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

------------------------------------------------------------------------------------------------
-- The van (local model; the server only knows the point)

local van: Model? = nil
local vanFor: Vector3? = nil
local vanGrounded = false

local function blackVan(label: string?, paint: Color3?): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local abdur = assets and assets:FindFirstChild("Abdur")
	local vehicles = abdur and abdur:FindFirstChild("Vehicles")
	local template = vehicles and vehicles:FindFirstChild("SwatVan")
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
		for _, name in { "LightLeft", "LightRight", "Livery", "PushBar", "Bar" } do
			local p = model:FindFirstChild(name)
			if p then
				p:Destroy()
			end
		end
		for _, name in { "Body", "Doors" } do
			local p = model:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				p.Color = paint or Color3.fromRGB(14, 14, 16)
				p.Material = Enum.Material.SmoothPlastic
			end
		end
		local glass = model:FindFirstChild("Glass")
		if glass and glass:IsA("BasePart") then
			glass.Color = Color3.fromRGB(8, 8, 10)
			glass.Reflectance = 0.15
		end
		-- The 2026-12-20 truck is already full size; the old van was 15.8 studs long.
		local _, vanSize = model:GetBoundingBox()
		model:ScaleTo(21.5 / vanSize.Z)
	else
		-- No mesh in this place: a plain black box van.
		model = Instance.new("Model")
		local body = Instance.new("Part")
		body.Name = "Body"
		body.Size = Vector3.new(8, 8, 20)
		body.CFrame = CFrame.new(0, 5, 0)
		body.Color = paint or Color3.fromRGB(14, 14, 16)
		body.Parent = model
		model.PrimaryPart = body
		model.WorldPivot = CFrame.new(0, 0, 0)
	end
	model.Name = "JobVan"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = true
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	-- Hazard blinkers so it reads as "the one waiting for you".
	local _, size = model:GetBoundingBox()
	for _, side in { -1, 1 } do
		local blinker = Instance.new("Part")
		blinker.Name = "Blinker"
		blinker.Anchored, blinker.CanCollide, blinker.CanQuery, blinker.CanTouch = true, false, false, false
		blinker.Size = Vector3.new(0.6, 0.4, 0.2)
		blinker.Material = Enum.Material.Neon
		blinker.Color = Color3.fromRGB(255, 150, 20)
		blinker.CFrame = model:GetPivot() * CFrame.new(side * size.X * 0.42, size.Y * 0.32, size.Z * 0.5 + 0.05)
		-- On the truck's own back panel, just above its tail lights.
		local tail = model:FindFirstChild("Taillights")
		if tail and tail:IsA("BasePart") then
			local at = model:GetPivot():PointToObjectSpace(tail.Position)
			blinker.CFrame = model:GetPivot()
				* CFrame.new(
					side * (tail.Size.X / 2 - 0.35),
					at.Y + tail.Size.Y / 2 + 0.35,
					at.Z + tail.Size.Z / 2 - 0.1
				)
		end
		blinker.Parent = model
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "DropOff"
	tag.Size = UDim2.fromOffset(150, 34)
	tag.StudsOffsetWorldSpace = Vector3.new(0, size.Y + 4, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = 600
	tag.LightInfluence = 0
	local text = UiKit.Text({
		Size = UDim2.fromScale(1, 1),
		Text = label or "DROP-OFF",
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = UiKit.BoldFont,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.2,
		Parent = tag,
	})
	text.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	tag.Parent = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	return model
end

-- The same van for other missions (Client/Quests/QuestClient); its pivot is on the ground.
JobBoard.BuildVan = blackVan

local function placeVan(target: Vector3, dir: Vector3)
	local m = van :: Model
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(0, 0, -1)
	end
	local y = 1
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { m, player.Character :: Instance }
	local hit = workspace:Raycast(Vector3.new(target.X, 60, target.Z), Vector3.new(0, -120, 0), params)
	vanGrounded = hit ~= nil
	if hit then
		y = hit.Position.Y
	end
	local at = Vector3.new(target.X, y, target.Z)
	m:PivotTo(CFrame.lookAt(at, at + flat.Unit))
end

local function updateVan(now: number)
	local target = player:GetAttribute("AbdurJobTarget")
	-- A Cash Run uses the same GPS attribute but builds its own scene.
	if typeof(target) ~= "Vector3" or player:GetAttribute("AbdurQuest") then
		if van then
			local old = van
			van, vanFor = nil, nil
			task.delay(1.5, function()
				old:Destroy()
			end)
		end
		return
	end
	local dir = player:GetAttribute("AbdurJobVanDir")
	local dirV = if typeof(dir) == "Vector3" then dir else Vector3.new(0, 0, -1)
	if vanFor ~= target then
		if van then
			van:Destroy()
		end
		van = blackVan()
		vanFor = target
		placeVan(target, dirV);
		(van :: Model).Parent = workspace
	elseif not vanGrounded then
		-- The street wasn't streamed in yet: drop the van on it once you're close.
		local root = player.Character and player.Character.PrimaryPart
		if root and (Vector3.new(root.Position.X, 0, root.Position.Z) - target).Magnitude < 700 then
			placeVan(target, dirV)
		end
	end
	local on = (now * 2) % 1 < 0.5
	for _, b in (van :: Model):GetChildren() do
		if b.Name == "Blinker" and b:IsA("BasePart") then
			b.Transparency = if on then 0 else 0.85
		end
	end
end

------------------------------------------------------------------------------------------------
-- UI

function JobBoard.Start()
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Jobs) :: RemoteEvent
	local compact = UiKit.IsCompact()

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurJobBoard"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 12
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Offers panel
	local panel = Instance.new("Frame")
	panel.Name = "JobOffers"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(0.9, 0, 0, 200) -- height set per offer list (showOffers)
	panel.BackgroundColor3 = UiKit.Colors.Panel
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(540, math.huge)
	limit.Parent = panel
	UiKit.Corner(panel, 14)
	UiKit.Polish(panel, 14)
	-- The rows live in their own frame: Polish's shade / shine layers on the panel would
	-- otherwise join the list layout and push the rows out of the panel.
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = 1
	content.ZIndex = 5
	content.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 20), UDim.new(0, 20)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 20), UDim.new(0, 20)
	pad.Parent = content
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = content

	local title = UiKit.Text({
		Name = "Title",
		LayoutOrder = 1,
		Size = UDim2.new(1, -52, 0, 32),
		FontFace = UiKit.BoldFont,
		Text = "JOB BOARD",
		TextColor3 = UiKit.Colors.Accent,
		Parent = content,
	})
	local sub = UiKit.Text({
		Name = "Sub",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 18),
		Text = "Take a package to the black van. Stop next to it to hand it over.",
		TextColor3 = UiKit.Colors.Muted,
		Parent = content,
	})
	local close = UiKit.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 52, 0, -3), -- right of the title, in the panel's corner
		Size = UDim2.fromOffset(42, 38),
		BackgroundColor3 = UiKit.Colors.Row,
		Text = "X",
		Parent = title,
	})
	local rows: { TextButton } = {}
	local function hidePanel()
		panel.Visible = false
	end
	close.Activated:Connect(hidePanel)
	UiKit.ExclusivePanel(panel)

	local function showOffers(area: string, offers: { OfferView })
		for _, r in rows do
			r:Destroy()
		end
		table.clear(rows)
		title.Text = "JOB BOARD"
		sub.Text = `{area}  ·  take a package to the black van, stop next to it to hand it over`
		local rowH = if compact then 54 else 70
		-- padding 20 + title 32 + 10 + sub 18 + rows (10 + rowH each) + padding 20
		panel.Size = UDim2.new(0.9, 0, 0, 100 + #offers * (rowH + 10))
		for i, o in offers do
			local row = UiKit.Button({
				Name = `Offer{i}`,
				LayoutOrder = 10 + i,
				Size = UDim2.new(1, 0, 0, rowH),
				BackgroundColor3 = UiKit.Colors.Row,
				Text = "",
				Parent = content,
			})
			UiKit.Text({
				Position = UDim2.fromOffset(12, 6),
				Size = UDim2.new(0.62, -12, 0.5, -4),
				FontFace = UiKit.BoldFont,
				Text = o.area,
				Parent = row,
			})
			UiKit.Text({
				Position = UDim2.new(0, 12, 0.5, 2),
				Size = UDim2.new(0.62, -12, 0.5, -8),
				Text = `{km(o.length)}  ·  {clock(o.time)} to drop  ·  +{o.xp} XP`,
				TextColor3 = UiKit.Colors.Muted,
				Parent = row,
			})
			UiKit.Text({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.new(0.36, -12, 0.6, 0),
				FontFace = UiKit.BoldFont,
				Text = UiKit.FormatCash(o.pay),
				TextColor3 = UiKit.Colors.Good,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = row,
			})
			row.Activated:Connect(function()
				remote:FireServer("Pick", i)
				panel.Visible = false
			end)
			table.insert(rows, row)
		end
		sub.Visible = true
		panel.Visible = true
	end

	-- Toast
	local toast = UiKit.Text({
		Name = "JobToast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = if compact then 16 else 20,
		FontFace = UiKit.BoldFont,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = UiKit.Colors.Panel,
		BackgroundTransparency = 0.15,
		Visible = false,
		Parent = gui,
	})
	UiKit.Corner(toast, 10)
	local tpad = Instance.new("UIPadding")
	tpad.PaddingLeft, tpad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	tpad.Parent = toast
	local toastToken = 0
	local function showToast(text: string, color: Color3?)
		toastToken += 1
		local token = toastToken
		toast.Text = text
		toast.TextColor3 = color or UiKit.Colors.Text
		toast.Visible = true
		task.delay(3.5, function()
			if token == toastToken then
				toast.Visible = false
			end
		end)
	end

	-- JOB button in the shared menu: time left; first tap arms, second tap cancels.
	local jobButton = UiKit.MenuButton("JobButton", "JOB", "-", 9)
	jobButton.Visible = false
	local armedUntil = 0
	jobButton.Activated:Connect(function()
		if os.clock() < armedUntil then
			armedUntil = 0
			remote:FireServer("Cancel")
		else
			armedUntil = os.clock() + 3
		end
	end)

	local ENDED: { [string]: string } = {
		Delivered = "DELIVERED",
		Cancelled = "Job cancelled",
		["Out of time"] = "Too slow: the van left",
		Busted = "Busted: the package was seized",
		Died = "You died: the package is gone",
		Rejected = "The van didn't buy that run",
	}
	remote.OnClientEvent:Connect(function(kind: string, a: any, b: any)
		if kind == "Offers" and typeof(a) == "string" and typeof(b) == "table" then
			showOffers(a, b)
		elseif kind == "Started" and typeof(a) == "table" then
			showToast(`Deliver to {a.area}: follow the GPS to the black van`, UiKit.Colors.Accent)
		elseif kind == "Ended" and typeof(a) == "string" then
			if a == "Delivered" then
				showToast(`DELIVERED  +{UiKit.FormatCash(tonumber(b) or 0)}`, UiKit.Colors.Good)
			elseif a ~= "Left" then
				showToast(ENDED[a] or a, UiKit.Colors.Bad)
			end
		elseif kind == "Note" and typeof(a) == "string" then
			showToast(a)
		end
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local ends = player:GetAttribute("AbdurJobEnds")
		if typeof(ends) == "number" then
			jobButton.Visible = true
			local left = ends - workspace:GetServerTimeNow()
			jobButton.Text = if now < armedUntil
				then "TAP: CANCEL"
				elseif player:GetAttribute("AbdurJobHeld") then `JOB {clock(left)} · COPS`
				else `JOB {clock(left)}`
			jobButton.BackgroundColor3 = if left < 30 or now < armedUntil then UiKit.Colors.Bad else UiKit.Colors.Panel
		else
			jobButton.Visible = false
		end
		local ok, err = pcall(updateVan, now)
		if not ok then
			warn(`[JobBoard] {err}`)
		end
	end)

	-- A job started (or one already running): the offers panel goes away.
	task.spawn(function()
		while true do
			task.wait(0.5)
			if panel.Visible and player:GetAttribute("AbdurJobTarget") ~= nil then
				panel.Visible = false
			end
		end
	end)
end

return JobBoard
