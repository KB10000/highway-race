--!strict
-- Calamity car abilities, the driver's side (Server/Abilities checks and shows them to
-- everyone). When your car has a Perk, an ABILITY button appears (F / gamepad Y / a touch
-- button) with a cooldown ring.
--   Teleport   RIFT JUMP: your car blinks Distance studs straight ahead (onto the ground
--              there), keeping its speed.
--   Flight     SKY DRIVE: lifts off and flies for Duration seconds (steer as usual), then
--              glides down.
--   Laser      LASER: a beam straight ahead (server).
--   Phase      PHASE: ghost through cars, cops, barriers (server).
--   Terrorizer passive: everything in front of you gets flattened (no button).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))
local UiKit = require(script.Parent.UiKit)

local ACTION = "AbdurAbility"
local AbilityConfig = Config.Abilities
local FLIGHT_HEIGHT = 25 -- studs over the road while flying

local Abilities = {}

function Abilities.Start()
	local player = Players.LocalPlayer
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.Ability) :: RemoteEvent

	-- Cooldown pill above the speedometer.
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurAbility"
	gui.ResetOnSpawn = false
	gui:SetAttribute("Owner", Names.Owner)
	UiKit.HideWhenBusy(gui)
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(0.5, 1)
	pill.Position = UDim2.new(0.5, 0, 1, -170)
	pill.Size = UDim2.fromOffset(190, 34)
	pill.BackgroundColor3 = Color3.fromRGB(20, 10, 30)
	pill.BackgroundTransparency = 0.15
	pill.Visible = false
	pill.Parent = gui
	UiKit.Corner(pill, 10)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(210, 20, 40)
	fill.BorderSizePixel = 0
	fill.Parent = pill
	UiKit.Corner(fill, 10)
	local text = UiKit.Text({
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = UiKit.BoldFont,
		ZIndex = 2,
	})
	text.Parent = pill
	gui.Parent = player:WaitForChild("PlayerGui")

	local perk: string? = nil
	local readyAt = 0
	local flyingUntil = 0
	local lift: VectorForce? = nil

	local function car(): (Model?, BasePart?)
		local model = Contract.GetPlayerCar(player)
		return model, model and model.PrimaryPart
	end

	local function teleport(model: Model, body: BasePart)
		local config = AbilityConfig.Teleport
		local from = body.CFrame
		local ahead = from.Position + from.LookVector * config.Distance
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model, player.Character :: Instance }
		local ground = workspace:Raycast(ahead + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), params)
		if not ground then
			return false
		end
		local _, size = model:GetBoundingBox()
		local velocity = body.AssemblyLinearVelocity
		local target = ground.Position + Vector3.new(0, size.Y / 2 + 1, 0)
		model:PivotTo(CFrame.new(target) * from.Rotation)
		body.AssemblyLinearVelocity = velocity
		remote:FireServer("Teleport", { from = from.Position, to = target })
		return true
	end

	local function fly(body: BasePart)
		local config = AbilityConfig.Flight
		flyingUntil = os.clock() + config.Duration
		if not lift or not lift:IsDescendantOf(body) then
			local attachment = Instance.new("Attachment")
			attachment.Name = "AbdurLift"
			attachment.Parent = body
			local force = Instance.new("VectorForce")
			force.Attachment0 = attachment
			force.RelativeTo = Enum.ActuatorRelativeTo.World
			force.ApplyAtCenterOfMass = true
			force.Parent = body
			lift = force
		end
		remote:FireServer("Flight")
	end

	local function use()
		local model, body = car()
		if not model or not body or not perk or os.clock() < readyAt then
			return
		end
		local config = AbilityConfig[perk]
		if not config or config.Passive then
			return
		end
		local fired = true
		if perk == "Teleport" then
			fired = teleport(model, body)
		elseif perk == "Flight" then
			fly(body)
		else
			remote:FireServer(perk)
		end
		if fired then
			readyAt = os.clock() + config.Cooldown
		end
	end

	local function bind(newPerk: string?)
		if newPerk == perk then
			return
		end
		perk = newPerk
		ContextActionService:UnbindAction(ACTION)
		local config = newPerk and AbilityConfig[newPerk]
		pill.Visible = config ~= nil
		if not config then
			return
		end
		if not config.Passive then
			ContextActionService:BindAction(ACTION, function(_, state)
				if state == Enum.UserInputState.Begin then
					use()
				end
				return Enum.ContextActionResult.Sink
			end, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
			ContextActionService:SetTitle(ACTION, config.Name)
			ContextActionService:SetPosition(ACTION, UDim2.new(1, -170, 1, -280)) -- top row of the touch grid, above AUTO
		end
	end

	RunService.RenderStepped:Connect(function()
		local model, body = car()
		local carPerk = model and player:GetAttribute("OnFoot") ~= true and model:GetAttribute("Perk")
		bind(if typeof(carPerk) == "string" then carPerk else nil)
		if not perk then
			return
		end
		local config = AbilityConfig[perk]
		if config.Passive then
			text.Text = `{config.Name}  ·  ALWAYS ON`
			fill.Size = UDim2.fromScale(1, 1)
		else
			local left = math.max(readyAt - os.clock(), 0)
			local keyHint = if UiKit.IsCompact() then "" else "F  "
			text.Text = if left > 0 then `{config.Name}  {string.format("%.1f", left)}s` else `{keyHint}{config.Name}`
			fill.Size = UDim2.fromScale(if config.Cooldown > 0 then 1 - left / config.Cooldown else 1, 1)
		end
		-- Flight: hold the car up (a little more than its weight) while flying, then let go.
		if lift and body and lift:IsDescendantOf(body) then
			if os.clock() < flyingUntil then
				-- Hold a cruising height over whatever is below (a spring with damping), so
				-- the car flies over traffic instead of shooting into the sky.
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { model :: Instance }
				local below = workspace:Raycast(body.Position, Vector3.new(0, -200, 0), params)
				local height = if below then body.Position.Y - below.Position.Y else 200
				local climb = body.AssemblyLinearVelocity.Y
				local push = math.clamp((FLIGHT_HEIGHT - height) * 0.06 - climb * 0.08, -0.5, 0.6)
				lift.Force = Vector3.new(0, body.AssemblyMass * workspace.Gravity * (1 + push), 0)
			else
				lift.Force = Vector3.zero
			end
		end
	end)
end

return Abilities
