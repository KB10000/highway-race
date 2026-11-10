--!strict
-- Garage (car shop) UI. Talks only to the contract's client API, ReplicatedStorage.Shared.Garage
-- (Nafis's server validates every buy/select and owns cash, cars and saves).
--
-- Open/close: the GARAGE button (right edge, upper middle) or the G key.
-- Each car row shows its stats and a BUY / SELECT / SELECTED button; the server's message
-- is shown as a toast. Keeps clear of the camera button (bottom-right) and the radar (left).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Garage = require(ReplicatedStorage.Shared.Garage)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))

local TOGGLE_KEY = Enum.KeyCode.G
local TOAST_SECONDS = 2.5
local ROW_HEIGHT = 64

local COLORS = {
	Panel = Color3.fromRGB(16, 16, 20),
	Row = Color3.fromRGB(30, 30, 36),
	RowSelected = Color3.fromRGB(34, 44, 30),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(170, 170, 180),
	Accent = Color3.fromRGB(255, 214, 10),
	Buy = Color3.fromRGB(40, 170, 90),
	Select = Color3.fromRGB(40, 110, 220),
	Disabled = Color3.fromRGB(70, 70, 78),
	Bad = Color3.fromRGB(255, 70, 70),
}

local GarageShop = {}

local function formatCash(n: number): string
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return "$" .. formatted
end

local function text(props: { [string]: any }): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = COLORS.Text
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	for key, value in props do
		(label :: any)[key] = value
	end
	return label
end

local function button(props: { [string]: any }): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBlack
	b.TextColor3 = COLORS.Text
	b.TextScaled = true
	for key, value in props do
		(b :: any)[key] = value
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = b
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = b
	return b
end

function GarageShop.Start()
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurGarage"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	gui:SetAttribute("Owner", Names.Owner)

	-- Open button: right edge, upper middle (below the player list, above the camera button).
	local openButton = button({
		Name = "GarageButton",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.34, 0),
		Size = UDim2.fromOffset(112, 40),
		BackgroundColor3 = COLORS.Panel,
		BackgroundTransparency = 0.2,
		Text = "GARAGE (G)",
	})
	openButton.Parent = gui

	-- Panel
	local panel = Instance.new("Frame")
	panel.Name = "Shop"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.62, 0.72)
	panel.BackgroundColor3 = COLORS.Panel
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	panel.Parent = gui
	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 14)
	panelCorner.Parent = panel
	local panelLimit = Instance.new("UISizeConstraint")
	panelLimit.MinSize = Vector2.new(300, 260)
	panelLimit.MaxSize = Vector2.new(720, 520)
	panelLimit.Parent = panel

	local title = text({
		Name = "Title",
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(0.5, -16, 0, 34),
		Font = Enum.Font.GothamBlack,
		Text = "GARAGE",
	})
	title.Parent = panel

	local cashLabel = text({
		Name = "Cash",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -60, 0, 12),
		Size = UDim2.new(0.4, -60, 0, 30),
		TextColor3 = COLORS.Accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
	})
	cashLabel.Parent = panel

	local closeButton = button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(40, 36),
		BackgroundColor3 = COLORS.Row,
		Text = "X",
	})
	closeButton.Parent = panel

	local list = Instance.new("ScrollingFrame")
	list.Name = "Cars"
	list.Position = UDim2.fromOffset(12, 54)
	list.Size = UDim2.new(1, -24, 1, -110)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local toast = text({
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -24, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "",
		Visible = false,
	})
	toast.Parent = panel

	gui.Parent = player:WaitForChild("PlayerGui")

	-- State
	local state: Garage.State? = nil
	local busy = false
	local toastToken = 0

	local function showToast(message: string, ok: boolean)
		toastToken += 1
		local token = toastToken
		toast.Text = message
		toast.TextColor3 = if ok then COLORS.Text else COLORS.Bad
		toast.Visible = true
		task.delay(TOAST_SECONDS, function()
			if toastToken == token then
				toast.Visible = false
			end
		end)
	end

	local render: () -> ()

	local function act(kind: "Buy" | "Select", carId: string)
		if busy then
			return
		end
		busy = true
		render()
		task.spawn(function()
			local ok, result = pcall(function()
				return if kind == "Buy" then Garage.Buy(carId) else Garage.Select(carId)
			end)
			busy = false
			if ok and typeof(result) == "table" then
				if result.State then
					state = result.State
				end
				showToast(result.Message, result.Ok)
			else
				showToast("Garage unavailable, try again", false)
			end
			render()
		end)
	end

	function render()
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		if not state then
			cashLabel.Text = ""
			return
		end
		cashLabel.Text = formatCash(state.Cash)

		for index, car in state.Cars do
			local row = Instance.new("Frame")
			row.Name = car.Id
			row.LayoutOrder = index
			row.Size = UDim2.new(1, -8, 0, ROW_HEIGHT)
			row.BackgroundColor3 = if car.Selected then COLORS.RowSelected else COLORS.Row
			row.Parent = list
			local rowCorner = Instance.new("UICorner")
			rowCorner.CornerRadius = UDim.new(0, 10)
			rowCorner.Parent = row

			text({
				Name = "Name",
				Position = UDim2.fromOffset(12, 6),
				Size = UDim2.new(0.62, -12, 0, 26),
				Text = car.DisplayName,
				Parent = row,
			})
			text({
				Name = "Stats",
				Position = UDim2.fromOffset(12, 34),
				Size = UDim2.new(0.62, -12, 0, 22),
				TextColor3 = COLORS.Muted,
				Font = Enum.Font.Gotham,
				Text = `{car.MaxSpeedMph} mph · accel {car.AccelMph} · handling {car.Handling}`,
				Parent = row,
			})

			local label, color, enabled
			if car.Selected then
				label, color, enabled = "SELECTED", COLORS.Disabled, false
			elseif car.Owned then
				label, color, enabled = "SELECT", COLORS.Select, true
			elseif state.Cash >= car.Price then
				label, color, enabled = `BUY {formatCash(car.Price)}`, COLORS.Buy, true
			else
				label, color, enabled = formatCash(car.Price), COLORS.Disabled, false
			end
			enabled = enabled and not busy

			local action = button({
				Name = "Action",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.new(0.36, -10, 0, ROW_HEIGHT - 18),
				BackgroundColor3 = color,
				AutoButtonColor = enabled,
				Active = enabled,
				Text = label,
			})
			action.Parent = row
			if enabled then
				local carId = car.Id
				local owned = car.Owned
				action.Activated:Connect(function()
					act(if owned then "Select" else "Buy", carId)
				end)
			end
		end
	end

	local function refresh()
		task.spawn(function()
			local ok, result = pcall(Garage.Get)
			if ok and typeof(result) == "table" then
				state = result
				render()
			end
		end)
	end

	local function setOpen(open: boolean)
		panel.Visible = open
		if open then
			refresh()
		end
	end

	openButton.Activated:Connect(function()
		setOpen(not panel.Visible)
	end)
	closeButton.Activated:Connect(function()
		setOpen(false)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= TOGGLE_KEY then
			return
		end
		setOpen(not panel.Visible)
	end)

	-- Cash / owned / selected changes from the server (e.g. cash from an escape).
	task.spawn(function()
		Garage.Changed:Connect(function(newState: Garage.State)
			state = newState
			if panel.Visible then
				render()
			end
		end)
	end)
end

return GarageShop
