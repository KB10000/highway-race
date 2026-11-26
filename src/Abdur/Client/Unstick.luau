--!strict
-- "Stuck? Press R" (play-test 2026-11-17: the car got wedged against a traffic-light pole
-- on the sidewalk and holding W just pushed into it). Watches the local car: throttle held
-- but barely moving, or tipped over, for STUCK_TIME seconds -> a small hint button shows
-- (R on keyboard, Back on a gamepad, tap on touch). It asks Server/Unstick, which puts the
-- car back on the nearest lane (server-checked, short cooldown, never during a bust).
-- Wrecks are left to Nafis's wreck recovery (CarController).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Names = require(AbdurShared.Names)
local UiKit = require(script.Parent.UiKit)

local Unstick = {}

local STUCK_TIME = 2.5 -- seconds of pushing without moving (or lying tipped) before the hint
local STUCK_MPH = 3
local CLEAR_MPH = 6 -- driving off this fast for a second hides the hint again
local TIPPED_UP = 0.4 -- body UpVector.Y below this = on its side or roof
local TICK = 0.2
local ACTION = "AbdurUnstick"

local player = Players.LocalPlayer

type State = { stuckFor: number, clearFor: number, shown: boolean, busy: boolean }

local function hintText(): string
	if UiKit.IsCompact() then
		return "STUCK? TAP TO RESET"
	end
	local last = UserInputService:GetLastInputType()
	if last.Name:find("^Gamepad") then
		return "STUCK? PRESS BACK"
	end
	return "STUCK? PRESS R"
end

-- Mirrored in Dev/tests/HudLayout.spec.luau ("stuck hint").
local function place(button: TextButton)
	local camera = workspace.CurrentCamera
	local narrow = camera ~= nil and camera.ViewportSize.X < 500
	if narrow then
		-- Portrait phones: right edge, clear of the speedometer and the touch buttons.
		button.AnchorPoint = Vector2.new(1, 0)
		button.Position = UDim2.new(1, -8, 0.26, 0) -- above the cash pill / slipstream tag
		button.Size = UDim2.fromOffset(110, 40)
		button.Text = "RESET CAR"
	elseif UiKit.IsCompact() then
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.fromScale(0.5, 0.55)
		button.Size = UDim2.fromOffset(160, 40)
	else
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.fromScale(0.5, 0.55)
		button.Size = UDim2.fromOffset(280, 44)
	end
end

function Unstick.Start()
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Unstick) :: RemoteFunction

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurUnstick"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui:SetAttribute("Owner", "Abdur")
	UiKit.HideWhenBusy(gui)
	local button = UiKit.Button({
		Name = "StuckHint",
		BackgroundColor3 = UiKit.Colors.Panel,
		BackgroundTransparency = 0.15,
		TextColor3 = UiKit.Colors.Accent,
		Visible = false,
	})
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = UiKit.Colors.Accent
	stroke.Thickness = 1.5
	stroke.Parent = button
	button.Parent = gui
	UiKit.DropShadow(button, 8)
	gui.Parent = player:WaitForChild("PlayerGui")

	local state: State = { stuckFor = 0, clearFor = 0, shown = false, busy = false }

	local function hide()
		if state.shown then
			state.shown = false
			button.Visible = false
			ContextActionService:UnbindAction(ACTION)
		end
		state.stuckFor = 0
		state.clearFor = 0
	end

	local function request()
		if state.busy or not state.shown then
			return
		end
		state.busy = true
		button.Text = "RESETTING..."
		local ok, done, reason = pcall(remote.InvokeServer, remote)
		state.busy = false
		if ok and done == true then
			-- The client owns the car's physics: make sure it starts from a standstill.
			local car = Contract.GetPlayerCar(player)
			if car then
				for _, part in car:GetDescendants() do
					if part:IsA("BasePart") then
						part.AssemblyLinearVelocity = Vector3.zero
						part.AssemblyAngularVelocity = Vector3.zero
					end
				end
			end
			hide()
			return
		end
		button.Text = if reason == "Bust" then "CAN'T RESET IN A BUST" else "TRY AGAIN IN A MOMENT"
		task.delay(1.5, function()
			if state.shown and not state.busy then
				place(button)
				if button.Text ~= "RESET CAR" then
					button.Text = hintText()
				end
			end
		end)
	end

	local function show()
		if state.shown then
			return
		end
		state.shown = true
		button.Text = hintText()
		place(button)
		button.Visible = true
		-- Bound only while the hint is up, so R / Back stay free the rest of the time.
		ContextActionService:BindAction(ACTION, function(_, inputState)
			if inputState == Enum.UserInputState.Begin then
				task.spawn(request)
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, Enum.KeyCode.R, Enum.KeyCode.ButtonSelect)
	end

	button.Activated:Connect(function()
		task.spawn(request)
	end)

	task.spawn(function()
		while true do
			task.wait(TICK)
			local car = Contract.GetPlayerCar(player)
			local body = car and car.PrimaryPart
			local seat = car and car:FindFirstChildOfClass("VehicleSeat")
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local driving = car ~= nil
				and body ~= nil
				and seat ~= nil
				and humanoid ~= nil
				and humanoid.SeatPart == seat
				and not body.Anchored
				and not car:GetAttribute(Contract.Attributes.Wrecked)
				and not car:GetAttribute("Parked")
				and player:GetAttribute("InMenu") ~= true
				and player:GetAttribute("InTuning") ~= true
			if not driving then
				hide()
				continue
			end
			local b = body :: BasePart
			local s = seat :: VehicleSeat
			local mph = Contract.Units.StudsPerSecondToMph(b.AssemblyLinearVelocity.Magnitude)
			local throttle = math.abs(s.ThrottleFloat) > 0.5
			if not throttle and not UserInputService:GetFocusedTextBox() then
				throttle = UserInputService:IsKeyDown(Enum.KeyCode.W)
					or UserInputService:IsKeyDown(Enum.KeyCode.S)
					or UserInputService:IsKeyDown(Enum.KeyCode.Up)
					or UserInputService:IsKeyDown(Enum.KeyCode.Down)
			end
			local tipped = b.CFrame.UpVector.Y < TIPPED_UP
			if tipped or (throttle and mph < STUCK_MPH) then
				state.stuckFor += TICK
				state.clearFor = 0
			else
				-- A bounce off the pole can blip the speed: decay instead of a hard reset.
				state.stuckFor = math.max(state.stuckFor - TICK * 2, 0)
				if mph > CLEAR_MPH then
					state.clearFor += TICK
				end
			end
			if not state.shown and state.stuckFor >= STUCK_TIME then
				show()
			elseif state.shown and state.clearFor >= 1 then
				hide()
			end
		end
	end)
end

return Unstick
