--!strict
-- The end of the opening: the four cars a new player can afford are standing under the lights, and
-- one of them goes home with them. Buying is the garage's own purchase (Shared/Garage): the server
-- checks the price and the cash, this only asks. FirstCar.Run(ctx, garage) yields and returns
-- "bought", "chosen" (already owned), or "all" (they want the full garage instead).
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Garage = require(ReplicatedStorage.Shared.Garage) :: any
local Screen = require(script.Parent:WaitForChild("Screen")) :: any

local FirstCar = {}

local FAMILY = "rbxasset://fonts/families/Montserrat.json"
local WHITE, SOFT = Color3.new(1, 1, 1), Color3.fromRGB(196, 204, 218)
local ACTIONS = { "FirstCarLeft", "FirstCarRight", "FirstCarTake", "FirstCarAll" }

local function money(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. (out:gsub("^,", ""))
end

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local i = Instance.new(class)
	if i:IsA("GuiObject") then
		i.BorderSizePixel = 0
	end
	for k, v in props do
		(i :: any)[k] = v
	end
	i.Parent = parent
	return i
end

local function words(parent: Instance, props: { [string]: any }, weight: Enum.FontWeight, italic: boolean?): TextLabel
	props.BackgroundTransparency = 1
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or WHITE
	props.FontFace = Font.new(FAMILY, weight, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
	return make("TextLabel", parent, props)
end

local function buy(id: string): any -- the garage's own purchase, told where it was made
	return (ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Remotes"):WaitForChild("Nafis_Garage") :: RemoteFunction):InvokeServer("Buy", id, "Opening")
end

function FirstCar.Run(ctx: any, garage: any): string
	local screen, score = ctx.screen, ctx.score
	local ok, state = pcall(Garage.Get)
	if not ok or typeof(state) ~= "table" or not state.Cars then
		return "all" -- the save isn't there yet: the normal garage explains itself
	end
	local infos: { any } = {}
	local veteran = false -- watching the opening again
	for _, info in state.Cars do
		veteran = veteran or info.Owned
	end
	for i, id in garage.ids do
		for _, info in state.Cars do
			if info.Id == id then
				infos[i] = info
			end
		end
		if not infos[i] then
			return "all"
		end
	end

	---------------------------------------------------------------- the card
	local root = make("CanvasGroup", screen.gui, { Name = "FirstCar", Position = UDim2.fromOffset(-200, 0), Size = UDim2.new(1, 400, 1, 200), BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 12 })
	-- (wider than the screen for the shade below, past a phone's notch; everything else keeps the safe width)
	make("UIPadding", root, { PaddingLeft = UDim.new(0, 200), PaddingRight = UDim.new(0, 200), PaddingBottom = UDim.new(0, 200) })
	local shade = make("Frame", root, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -200, 1, 0), Size = UDim2.new(1, 400, 0.5, 0), BackgroundColor3 = Color3.new() })
	make("Frame", root, { Name = "ShadeBelow", Position = UDim2.new(0, -200, 1, 0), Size = UDim2.new(1, 400, 0, 200), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.12 }) -- (past a television's safe edge)
	make("UIGradient", shade, { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.12) }) })
	words(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.055), Size = UDim2.fromScale(0.6, 0.06), Text = if veteran then "CHOOSE YOUR RIDE" else "CHOOSE YOUR FIRST CAR" }, Enum.FontWeight.Heavy, true)
	local cash = words(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.fromScale(0.4, 0.036), Text = `YOU HAVE {money(state.Cash)}`, TextColor3 = Color3.fromRGB(120, 235, 150) }, Enum.FontWeight.Bold)

	local name = words(root, { Position = UDim2.fromScale(0.07, 0.69), Size = UDim2.fromScale(0.44, 0.075), TextXAlignment = Enum.TextXAlignment.Left }, Enum.FontWeight.Heavy, true)
	local blurb = words(root, { Position = UDim2.fromScale(0.07, 0.768), Size = UDim2.fromScale(0.44, 0.036), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SOFT }, Enum.FontWeight.Medium)
	local bars = {}
	for i, title in { "TOP SPEED", "ACCELERATION", "HANDLING" } do
		local y = 0.822 + (i - 1) * 0.04
		words(root, { Position = UDim2.fromScale(0.07, y), Size = UDim2.fromScale(0.13, 0.026), Text = title, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SOFT }, Enum.FontWeight.Bold)
		local back = make("Frame", root, { Position = UDim2.fromScale(0.21, y + 0.009), Size = UDim2.fromScale(0.2, 0.009), BackgroundColor3 = WHITE, BackgroundTransparency = 0.8 })
		local fill = make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Screen.ACCENT })
		local value = words(root, { Position = UDim2.fromScale(0.42, y), Size = UDim2.fromScale(0.09, 0.026), TextXAlignment = Enum.TextXAlignment.Left }, Enum.FontWeight.Bold)
		bars[i] = { fill = fill, value = value }
	end

	local function button(x: number, y: number, w: number, h: number, line: string, color: Color3, clear: number): TextButton
		local b = make("TextButton", root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h), Text = "", BackgroundColor3 = color, BackgroundTransparency = clear, AutoButtonColor = true })
		make("UICorner", b, { CornerRadius = UDim.new(0.2, 0) })
		words(b, { Name = "Words", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.88, 0.5), Text = line }, Enum.FontWeight.Heavy, true)
		return b
	end
	local take = button(0.79, 0.79, 0.3, 0.11, "", Screen.ACCENT, 0)
	local note = words(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.79, 0.853), Size = UDim2.fromScale(0.3, 0.03), Text = "", TextColor3 = SOFT }, Enum.FontWeight.Medium)
	local all = button(0.79, 0.93, 0.2, if game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch then 0.085 else 0.05, "SEE EVERY CAR", Color3.new(), 0.55)
	local left = button(0.045, 0.45, 0.05, 0.12, "‹", Color3.new(), 0.45)
	local right = button(0.955, 0.45, 0.05, 0.12, "›", Color3.new(), 0.45)
	local dots = {}
	for i in infos do
		dots[i] = make("Frame", root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + (i - (#infos + 1) / 2) * 0.022, 0.175), Size = UDim2.fromScale(0.016, 0.006), BackgroundColor3 = WHITE })
	end

	---------------------------------------------------------------- choosing
	local at, sure, busy = 1, false, false
	local done: string? = nil
	for i, info in infos do
		if info.Selected and info.Owned then
			at = i
		end
	end
	local function keyHint(): string
		local last = UserInputService:GetLastInputType()
		if last == Enum.UserInputType.Touch or UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			return "Tap to choose"
		end
		return if last.Name:find("Gamepad") or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "◄ ►  to look    A  to choose" else "A / D  to look    ENTER  to choose"
	end
	local function show()
		local info = infos[at]
		name.Text, blurb.Text = info.DisplayName:upper(), info.Blurb or ""
		local numbers = {
			{ info.MaxSpeedMph / 260, `{info.MaxSpeedMph} MPH` },
			{ info.AccelMph / 60, if info.Real and info.Real.ZeroTo60 then `0-60 in {info.Real.ZeroTo60}s` else tostring(info.AccelMph) },
			{ info.Handling / 100, tostring(info.Handling) },
		}
		for i, n in numbers do
			Screen.Tween(bars[i].fill, 0.5, { Size = UDim2.fromScale(math.clamp(n[1], 0.04, 1), 1) })
			bars[i].value.Text = n[2]
		end
		local afford = info.Owned or state.Cash >= info.Price
		take.Words.Text = if info.Owned then "DRIVE THIS ONE" elseif not afford then `NEEDS {money(info.Price)}` elseif sure then `YES, BUY IT  {money(info.Price)}` else `CHOOSE  ·  {money(info.Price)}`
		take.BackgroundColor3 = if not afford then Color3.fromRGB(70, 72, 80) elseif sure then Color3.fromRGB(38, 168, 92) else Screen.ACCENT
		note.Text = if sure and not info.Owned then `Leaves you {money(state.Cash - info.Price)}. Press again to confirm.` else keyHint()
		for i, dot in dots do
			dot.BackgroundTransparency = if i == at then 0 else 0.7
		end
		garage:Focus(at)
	end
	local function move(by: number)
		if busy then
			return
		end
		at, sure = (at - 1 + by) % #infos + 1, false
		score:Hit("switch", 0.35, 1.25)
		show()
	end
	local function choose()
		if busy then
			return
		end
		local info = infos[at]
		if not info.Owned then
			if state.Cash < info.Price then
				note.Text = "Not enough cash for this one."
				return
			elseif not sure then
				sure = true
				show()
				return
			end
		end
		busy = true
		note.Text = "..."
		local fresh = not info.Owned
		local fine, answer = true, nil :: any
		if fresh then
			fine, answer = pcall(buy, info.Id)
			if fine and answer and answer.State then
				state = answer.State
				cash.Text = `YOU HAVE {money(state.Cash)}`
			end
		end
		if fine and (not fresh or answer and answer.Ok) then
			info.Owned = true
			task.wait(0.35) -- the server takes one garage request every quarter of a second
			fine, answer = pcall(Garage.Select, info.Id)
		end
		if fine and answer and answer.Ok then
			done = if fresh then "bought" else "chosen"
		else
			busy, sure = false, false
			show()
			note.Text = if fine and answer then tostring(answer.Message) else "That didn't go through. Try again."
		end
	end
	take.Activated:Connect(choose)
	left.Activated:Connect(function()
		move(-1)
	end)
	right.Activated:Connect(function()
		move(1)
	end)
	all.Activated:Connect(function()
		if not busy then
			done = "all"
		end
	end)
	local function bind(action: string, fn: () -> (), ...: any)
		ContextActionService:BindActionAtPriority(action, function(_, inputState)
			if inputState == Enum.UserInputState.Begin then
				task.spawn(fn)
			end
			return Enum.ContextActionResult.Sink -- the menu behind the picture must not hear it
		end, false, 5000, ...)
	end
	bind(ACTIONS[1], function()
		move(-1)
	end, Enum.KeyCode.A, Enum.KeyCode.Left, Enum.KeyCode.DPadLeft, Enum.KeyCode.ButtonL1)
	bind(ACTIONS[2], function()
		move(1)
	end, Enum.KeyCode.D, Enum.KeyCode.Right, Enum.KeyCode.DPadRight, Enum.KeyCode.ButtonR1)
	bind(ACTIONS[3], choose, Enum.KeyCode.Return, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	bind(ACTIONS[4], function()
		if not busy then
			done = "all"
		end
	end, Enum.KeyCode.ButtonY)

	---------------------------------------------------------------- the picture: glide to whichever car
	local began = workspace.CurrentCamera.CFrame
	local fov = workspace.CurrentCamera.FieldOfView
	local eye, look = began.Position, began.Position + began.LookVector * 28
	local t, push = 0, 0
	ctx.lens.source = function(dt: number)
		t += dt
		push += ((if done then 1 else 0) - push) * math.min(dt * 2.4, 1)
		local x = garage:X(at)
		local sway = if ctx.calm then 0 else math.sin(t * 0.32) * 1.6
		local wantEye = (garage.at * CFrame.new(x - 9 + sway + 2.5 * push, 4.4 - 1.2 * push, 19.5 - 5 * push)).Position
		local wantLook = (garage.at * CFrame.new(x - 0.4, 1.35 + 0.8 * push, -1)).Position
		local k = 1 - math.exp(-dt * 4)
		eye, look, fov = eye:Lerp(wantEye, k), look:Lerp(wantLook, k), fov + (50 - fov) * k
		return { eye = eye, look = look, fov = fov, shake = 0.06, light = 0.5 }
	end
	show()
	Screen.Tween(root, 0.7, { GroupTransparency = 0 })
	while not done and root.Parent do
		if RunService:IsStudio() and Players.LocalPlayer:GetAttribute("DevPick") == "all" then -- automated runs: leave without buying
			done = "all"
		end
		task.wait()
	end
	for _, action in ACTIONS do
		ContextActionService:UnbindAction(action)
	end
	Screen.Tween(root, 0.35, { GroupTransparency = 1 })
	task.delay(0.4, root.Destroy, root)
	if done ~= "all" then
		garage:Wake(at)
		score:Hit("good", 0.9)
		score:Hit("door", 0.8)
		task.wait(0.3)
		local gone = screen:Say(if done == "bought" then "IT'S YOURS." else "BACK ON THE ROAD.", 0.8)
		task.wait(1.9)
		gone(0.7)
		task.wait(0.5)
	end
	return done or "all"
end

return FirstCar
