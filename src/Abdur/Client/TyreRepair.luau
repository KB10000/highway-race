--!strict
-- "REPAIR TYRES": a side-bar button, shown only while your car has blown tyres from a spike
-- strip. It never repairs by itself: stop (under Config.Police.TyreRepairMaxMph) and tap it to
-- pay for the repair. Server/TyreRepair does the work and the cash.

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

-- 150000 -> "150K" for the side-bar label
local function shortCost(): string
	local cost = Config.Police.TyreRepairCost
	return if cost >= 1000 then `{math.floor(cost / 1000)}K` else tostring(cost)
end

function TyreRepair.Start()
	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Names.Remotes.TyreRepair) :: RemoteFunction

	-- Shared side menu (like GARAGE / CAREER), after BOX; hidden until the tyres are blown.
	local button = UiKit.MenuButton("TyreRepairButton", "REPAIR TYRES", shortCost(), 7)
	button.Visible = false
	local idle = button.Text
	local busy = false

	button.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		button.Text = "REPAIRING..."
		local ok, done, message = pcall(remote.InvokeServer, remote)
		button.Text = if ok then tostring(message) else "TRY AGAIN"
		button.BackgroundColor3 = if ok and done == true then UiKit.Colors.Good else UiKit.Colors.Bad
		task.delay(2, function()
			busy = false
			button.BackgroundColor3 = UiKit.Colors.Panel
			button.Text = idle
		end)
	end)

	RunService.Heartbeat:Connect(function()
		local car = Contract.GetPlayerCar(player)
		local blown = car ~= nil and car:GetAttribute(Contract.Attributes.TyresBlown) ~= nil
		button.Visible = blown
		if car and blown and not busy then
			local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
			local mph = Contract.Units.StudsPerSecondToMph(math.abs(speed))
			button.Text = if mph > Config.Police.TyreRepairMaxMph then "SLOW DOWN" else idle
		end
	end)
end

return TyreRepair
