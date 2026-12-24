--!strict
-- REPAIR CAR: shown while your damaged car is in a tune shop (its private bay or the drive-in),
-- with the price. Server/CarRepair does the checking, the cash and the repair.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Contract"))
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))
local UiKit = require(script.Parent.UiKit)

local CarRepair = {}

local player = Players.LocalPlayer

local function commas(n: number): string
	local text = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

function CarRepair.Start()
	local remote =
		ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Remotes"):WaitForChild("Abdur_CarRepair") :: RemoteFunction
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurCarRepair"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40 -- over the tuning screen, which opens by itself in the bay
	gui.Parent = player:WaitForChild("PlayerGui")
	UiKit.HideInMenu(gui)
	local button = UiKit.Button({
		Name = "RepairCar",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -200),
		Size = UDim2.fromOffset(260, 52),
		BackgroundColor3 = UiKit.Colors.Good,
		Visible = false,
	})
	button.Parent = gui

	local busy = false
	local function refresh()
		local car = Contract.GetPlayerCar(player)
		local damage = if car then tonumber(car:GetAttribute("Damage")) or 0 else 0
		local hurt = car ~= nil and (damage >= 0.005 or car:GetAttribute("Dents") ~= nil)
		button.Visible = busy or (hurt and player:GetAttribute("AtTuneShop") == true)
		-- in a bay it stays off the car, above LEAVE GARAGE or Client/TuneCamera's buttons
		local tuning = player:GetAttribute("InTuning") == true
		local corner = tuning or player:GetAttribute("TuneBay") == true
		button.AnchorPoint = Vector2.new(if corner then 1 else 0.5, 1)
		button.Position = if corner
			then UDim2.new(1, -16, 1, if tuning then -112 else -80)
			else UDim2.new(0.5, 0, 1, -200)
		if car and not busy then
			local cost = CarConfig.RecallCost(car:GetAttribute("VehicleId"), math.max(damage, 0.02))
			button.Text = `REPAIR CAR  ${commas(cost)}`
			button.BackgroundColor3 = UiKit.Colors.Good
		end
	end
	button.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		button.Text = "REPAIRING..."
		local ok, done, message = pcall(remote.InvokeServer, remote)
		button.Text = string.upper(if ok then tostring(message) else "Try again")
		button.BackgroundColor3 = if ok and done == true then UiKit.Colors.Good else UiKit.Colors.Bad
		task.wait(1.6)
		busy = false
		refresh()
	end)
	task.spawn(function()
		while true do
			refresh()
			task.wait(0.25)
		end
	end)
end

return CarRepair
