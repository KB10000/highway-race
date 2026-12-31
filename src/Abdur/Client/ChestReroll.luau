--!strict
-- The REROLL button on a chest's reveal screen, and its sheet: what goes back, every item with its
-- chance, and the Robux price (Shared/Rerolls). The server does the swap (Server/ChestReroll);
-- Client/MysteryBox sets Send and Won and plays the new opening.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiKit = require(script.Parent.UiKit)
local ArcadeLook = require(script.Parent:WaitForChild("ArcadeLook"))

local Colors = UiKit.Colors
local PINK = Color3.fromRGB(255, 60, 142)
local ROW = Color3.fromRGB(30, 27, 54)
local QUIET = Color3.fromRGB(74, 66, 138)
local PATIENCE = 15 -- seconds to wait for a bought reroll before letting the player go

local ChestReroll = {}

function ChestReroll.new(
	parent: ScreenGui,
	reveal: GuiObject,
	collect: GuiObject,
	again: GuiObject,
	compact: boolean,
	rankColor: (string) -> Color3
): any
	local player = Players.LocalPlayer
	local self: any = {}
	local offer: any = nil
	local prizeName = ""
	local stage = "Closed" -- "Closed" | "Ready" | "Prompt" | "Paid" | "Rolling"
	local turn = 0 -- goes up whenever the sheet changes, so old waits know they are over

	local width = if compact then 150 else 200
	local function limit(label: any, size: number)
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = size
		cap.Parent = label
	end
	local button = UiKit.Button({
		Name = "Reroll",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.8),
		Size = UDim2.fromOffset(width, 48),
		BackgroundColor3 = PINK,
		Text = "REROLL",
		Visible = false,
		ZIndex = 33,
	})
	limit(button, 18)
	button.Parent = reveal
	self.Button = button

	local screen = Instance.new("ScreenGui")
	screen.Name = "AbdurChestReroll"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = parent.DisplayOrder + 1
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	screen:SetAttribute("Owner", "Abdur")
	screen:SetAttribute("OnStage", true) -- BoxStage switches every other screen off
	local dim = Instance.new("Frame")
	dim.Active = true -- clicks never reach the reveal below
	dim.BorderSizePixel = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.35
	dim.Parent = screen
	local sheet = Instance.new("Frame")
	sheet.BorderSizePixel = 0
	sheet.AnchorPoint = Vector2.new(0.5, 0.5)
	sheet.Position = UDim2.fromScale(0.5, 0.5)
	sheet.Size = UDim2.new(1, -24, 1, -24)
	sheet.Parent = dim
	local most = Instance.new("UISizeConstraint")
	most.MaxSize = if compact then Vector2.new(520, 340) else Vector2.new(680, 560)
	most.Parent = sheet
	ArcadeLook.Card(sheet, 20, PINK)
	local pop = Instance.new("UIScale")
	pop.Parent = sheet

	local pad = if compact then 14 else 28
	local titleTall = if compact then 24 else 40
	local noteTall = if compact then 34 else 50
	local buttonTall = if compact then 44 else 60
	local function line(y: number, tall: number, size: number, color: Color3, wrapped: boolean): any
		return UiKit.Text({
			Position = UDim2.fromOffset(pad, y),
			Size = UDim2.new(1, -pad * 2, 0, tall),
			Text = "",
			TextColor3 = color,
			TextScaled = false,
			TextSize = size,
			TextWrapped = wrapped,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = sheet,
		})
	end
	local title = line(pad * 0.7, titleTall, if compact then 20 else 32, Colors.Text, false)
	title.FontFace = UiKit.ArcadeFont
	title.Text = "SWAP THIS PRIZE?"
	UiKit.RaiseText(title, titleTall * 1.3)
	local note = line(pad * 0.7 + titleTall + 4, noteTall, if compact then 13 else 18, Colors.Muted, true)
	local top = pad * 0.7 + titleTall + noteTall + 14
	local list = Instance.new("ScrollingFrame")
	list.BorderSizePixel = 0
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(pad, top)
	list.Size = UDim2.new(1, -pad * 2, 1, -(top + buttonTall + pad * 1.6))
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Color3.fromRGB(106, 99, 160)
	list.Parent = sheet
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = list
	local function choice(name: string, share: number, right: boolean, color: Color3, ink: Color3): TextButton
		local b = UiKit.Button({
			Name = name,
			AnchorPoint = Vector2.new(if right then 1 else 0, 1),
			Position = UDim2.new(if right then 1 else 0, if right then -pad else pad, 1, -pad * 0.8),
			Size = UDim2.new(share, -pad - 6, 0, buttonTall),
			BackgroundColor3 = color,
			TextColor3 = ink,
			Text = "",
		})
		limit(b, if compact then 18 else 26)
		b.Parent = sheet
		return b
	end
	local keep = choice("Keep", 0.36, false, QUIET, Colors.Text)
	keep.Text = "KEEP IT"
	local confirm = choice("Confirm", 0.64, true, Color3.fromRGB(255, 214, 10), Colors.Ink)
	screen.Parent = player:WaitForChild("PlayerGui")

	local function label()
		local gap = if compact then "\n" else "  "
		button.Text = if offer.held > 0 then "USE REROLL" else `REROLL{gap}{offer.price} ROBUX`
	end
	local function close()
		turn += 1
		stage = "Closed"
		screen.Enabled = false
	end

	local function draw()
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		list.CanvasPosition = Vector2.zero
		for index, item in offer.items do
			local color = rankColor(item.rank)
			local row = Instance.new("Frame")
			row.BorderSizePixel = 0
			row.LayoutOrder = index
			row.Size = UDim2.new(1, -12, 0, if compact then 26 else 38)
			row.BackgroundColor3 = ROW:Lerp(color, 0.12)
			ArcadeLook.Tile(row, if compact then 7 else 10, color:Lerp(QUIET, 0.35))
			local function cell(text: string, x: number, share: number, ink: Color3)
				limit(
					UiKit.Text({
						Position = UDim2.new(x, 10, 0, 4),
						Size = UDim2.new(share, -16, 1, -8),
						Text = text,
						TextColor3 = ink,
						FontFace = UiKit.BoldFont,
						TextScaled = true,
						Parent = row,
					}),
					if compact then 14 else 18
				)
			end
			cell(item.rank, 0, 0.24, color:Lerp(Colors.Text, 0.34))
			cell(item.name, 0.24, 0.54, Colors.Text)
			cell(item.text, 0.78, 0.22, Colors.Text)
			row.Parent = list
		end
	end

	-- The sheet as it stands before anything is bought.
	local function ready(message: string?)
		turn += 1
		local mine = turn
		stage = "Ready"
		keep.Visible = true
		local back = if offer.refund > 0 then `the {UiKit.FormatCash(offer.refund)} refund` else prizeName
		note.Text = message
			or `You hand back {back} and open the same chest again. You will not get {prizeName} twice in a row.`
		if offer.held > 0 then
			confirm.Text = "USE MY REROLL"
			confirm.Visible = true
			return
		end
		confirm.Visible = false
		task.spawn(function()
			local ok, product = pcall(function()
				return MarketplaceService:GetProductInfoAsync(offer.product, Enum.InfoType.Product)
			end)
			if mine ~= turn then
				return
			end
			if not ok or not product or not product.IsForSale or not product.PriceInRobux then
				note.Text = "Rerolls are unavailable right now."
				return
			end
			confirm.Text = `REROLL  {product.PriceInRobux} ROBUX`
			confirm.Visible = true
		end)
	end

	local function roll()
		turn += 1
		stage = "Rolling"
		confirm.Visible = false
		keep.Visible = false
		note.Text = "Opening the chest again..."
		local boxId = offer.boxId
		local ok, result = pcall(self.Send, boxId)
		if not ok or typeof(result) ~= "table" then
			ready("Couldn't reach the server. Your reroll is kept.")
		elseif not result.ok then
			if result.reroll then
				offer = result.reroll
				draw()
			end
			ready(result.message)
		else
			close()
			button.Visible = false
			self.Won(result, boxId)
		end
	end

	-- Shows the button for this prize. Returns false when there is no reroll for it.
	function self.Offer(new: any, name: string): boolean
		close()
		offer = new
		prizeName = name
		button.Visible = false
		local side = if new then width / 2 + 12 else 6
		collect.Position = UDim2.new(0.5, -side, 0.8, 0)
		again.Position = UDim2.new(0.5, side, 0.8, 0)
		if new then
			label()
		end
		return new ~= nil
	end

	function self.Busy(): boolean
		return stage ~= "Closed"
	end

	button.Activated:Connect(function()
		if not offer or stage ~= "Closed" then
			return
		end
		draw()
		ready()
		screen.Enabled = true
		pop.Scale = 0.85
		TweenService:Create(pop, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
		UiKit.PlaySound("Whoosh", 1.2, 0.7)
	end)
	keep.Activated:Connect(function()
		if stage == "Ready" then
			close()
		end
	end)
	confirm.Activated:Connect(function()
		if stage ~= "Ready" or not confirm.Visible then
			return
		end
		if offer.held > 0 then
			roll()
			return
		end
		turn += 1
		stage = "Prompt"
		confirm.Visible = false
		keep.Visible = false
		local ok = pcall(function()
			MarketplaceService:PromptProductPurchase(player, offer.product)
		end)
		if not ok then
			ready("The purchase could not be opened.")
		end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, id, bought)
		if userId ~= player.UserId or stage ~= "Prompt" or id ~= offer.product then
			return
		elseif not bought then
			ready()
			return
		end
		turn += 1
		local mine = turn
		stage = "Paid"
		note.Text = "Getting your reroll..."
		task.delay(PATIENCE, function()
			if mine == turn then
				offer.held = math.max(1, offer.held) -- paid for: the server says if it is not there yet
				ready("Your reroll is on its way and will not be lost. Try it now, or use it on a later chest.")
				label()
			end
		end)
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Remotes")
		local changed = remotes:WaitForChild("StoreChanged") :: RemoteEvent
		changed.OnClientEvent:Connect(function(key)
			if not offer or key ~= offer.token then
				return
			end
			offer.held += 1
			label()
			if stage == "Prompt" or stage == "Paid" then
				roll()
			end
		end)
	end)

	return self
end

return ChestReroll
