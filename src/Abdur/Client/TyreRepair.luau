--!strict
-- "REPAIR TYRES" prompt: shown at the top of the screen while your car has blown tyres from a
-- spike strip. Stop (under Config.Police.TyreRepairMaxMph) and tap it to pay for the repair;
-- Server/TyreRepair does the work and the cash.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local UiKit = require(script.Parent.UiKit)

local TyreRepair = {}

local player = Players.LocalPlayer

function TyreRepair.Start()
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.TyreRepair) :: RemoteFunction

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurTyreRepair"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui:SetAttribute("Owner", "Abdur")
	UiKit.HideInMenu(gui)
	local button = UiKit.Button({
		Name = "RepairTyres",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.1),
		Size = UDim2.fromOffset(330, 46),
		BackgroundColor3 = UiKit.Colors.Bad,
		Text = "",
		Visible = false,
	})
	button.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local cost = `REPAIR TYRES  (-{UiKit.FormatNumber(Config.Police.TyreRepairCost)})`
	local busy = false

	button.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		button.Text = "REPAIRING..."
		local ok, done, message = pcall(remote.InvokeServer, remote)
		button.Text = if ok then tostring(message) else "TRY AGAIN"
		if ok and done == true then
			button.BackgroundColor3 = UiKit.Colors.Good
		else
			button.BackgroundColor3 = UiKit.Colors.Bad
		end
		task.delay(2, function()
			busy = false
			button.BackgroundColor3 = UiKit.Colors.Bad
		end)
	end)

	RunService.Heartbeat:Connect(function()
		local car = Contract.GetPlayerCar(player)
		local blown = car ~= nil and car:GetAttribute(Contract.Attributes.TyresBlown) ~= nil
		button.Visible = blown
		if car and blown and not busy then
			local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
			local mph = Contract.Units.StudsPerSecondToMph(math.abs(speed))
			button.Text = if mph > Config.Police.TyreRepairMaxMph then "SLOW DOWN TO REPAIR TYRES" else cost
		end
	end)
end

return TyreRepair
