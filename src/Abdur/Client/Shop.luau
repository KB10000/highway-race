--!strict
-- SHOP (client): Robux items, opened from the SHOP button on the shared menu bar. MENU sits
-- next to it and sends you back to Nafis's main menu (the same Menu action the server already
-- checks: no hiding during a chase).
--
-- Nothing is for sale until its id is set. An id of 0 shows COMING SOON and can't be bought.
-- Create each pass or product on the Creator Hub, then paste its id below. Prices and names
-- come from MarketplaceService, never typed in. Grants are server work: a game pass is granted
-- by a UserOwnsGamePassAsync check on the server, a developer product by ProcessReceipt. This
-- file only prompts and shows what the server reports, so a product with no grant does nothing.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiKit = require(script.Parent.UiKit)
local Colors = UiKit.Colors
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))

local Shop = {}

type Item = {
	Id: number,
	Name: string,
	Desc: string,
	Kind: "Pass" | "Product",
	Group: string,
}

-- id 0 = not created yet. The skip-spin pass id lives in Shared/Config (Config.SkipSpinPassId).
local ITEMS: { Item } = {
	{
		Id = 0,
		Name = "Exclusive Car Pack",
		Desc = "A Robux-only car, same handling as the rest",
		Kind = "Product",
		Group = "Robux cars",
	},
	{ Id = 0, Name = "Cash Pack S", Desc = "A quick top-up of in-game cash", Kind = "Product", Group = "Robux cash" },
	{ Id = 0, Name = "Cash Pack M", Desc = "More cash per Robux than S", Kind = "Product", Group = "Robux cash" },
	{ Id = 0, Name = "Cash Pack L", Desc = "The biggest cash pack", Kind = "Product", Group = "Robux cash" },
	{ Id = 0, Name = "Neon Trail", Desc = "A glowing trail behind your car", Kind = "Product", Group = "Effects" },
	{
		Id = 0,
		Name = "Nitro Flames",
		Desc = "Flames out of the exhaust while you boost",
		Kind = "Product",
		Group = "Effects",
	},
	{
		Id = 0,
		Name = "Rare Drop Box",
		Desc = "Rare-or-better odds on the mystery box",
		Kind = "Product",
		Group = "Rare drops",
	},
	{ Id = 0, Name = "Mythic Box Ticket", Desc = "One guaranteed Mythic spin", Kind = "Product", Group = "Rare drops" },
	{
		Id = Config.SkipSpinPassId,
		Name = "Skip Spin",
		Desc = "Skip the mystery-box spin animation",
		Kind = "Pass",
		Group = "Perks",
	},
}

local GROUP_ORDER = { "Robux cars", "Robux cash", "Effects", "Rare drops", "Perks" }

-- Filled from MarketplaceService when the panel opens: "Price" text and whether it's owned.
local info: { [Item]: { price: string?, owned: boolean? } } = {}

local function price(item: Item): string
	if item.Id == 0 then
		return "COMING SOON"
	end
	local data = info[item]
	if data and data.owned then
		return "OWNED"
	end
	if data and data.price then
		return `R$ {data.price}`
	end
	return "..."
end

-- Asks Roblox for each live item's name-independent details: price and (for passes) ownership.
-- Every call is pcall'd: a failed lookup leaves "..." and the button stays usable.
local function refreshInfo(player: Player, onEach: () -> ())
	for _, item in ITEMS do
		if item.Id == 0 then
			continue
		end
		task.spawn(function()
			local entry = info[item] or {}
			info[item] = entry
			local ok, result = pcall(function()
				return MarketplaceService:GetProductInfo(
					item.Id,
					if item.Kind == "Pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
				)
			end)
			if ok and result and result.PriceInRobux then
				entry.price = tostring(result.PriceInRobux)
			end
			if item.Kind == "Pass" then
				local checked, owned = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, item.Id)
				end)
				entry.owned = checked and owned == true or nil
			end
			onEach()
		end)
	end
end

local function prompt(player: Player, item: Item)
	if item.Id == 0 then
		return
	end
	if item.Kind == "Pass" then
		MarketplaceService:PromptGamePassPurchase(player, item.Id)
	else
		MarketplaceService:PromptProductPurchase(player, item.Id)
	end
end

function Shop.Start()
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurShop"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 45 -- same band as Settings: opens from Nafis's menu too
	gui:SetAttribute("Owner", "Abdur")

	-- MENU: back to Nafis's main menu. The server does the work (Server/Menu, "Menu" action).
	local menuButton = UiKit.MenuButton("MenuButton", "MENU", "", 5)
	menuButton.Activated:Connect(function()
		local remote = ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Remotes"):WaitForChild("Nafis_Menu")
		if remote:IsA("RemoteEvent") then
			remote:FireServer("Menu")
		end
	end)

	local openButton = UiKit.MenuButton("ShopButton", "SHOP", "", 6) -- next to MENU

	local panel = Instance.new("Frame")
	panel.Name = "Shop"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.5, 0.78)
	panel.BackgroundColor3 = Colors.Panel
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	UiKit.ExclusivePanel(panel) -- one big panel at a time
	panel.Parent = gui
	UiKit.Corner(panel, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(300, 300)
	limit.MaxSize = Vector2.new(560, 640)
	limit.Parent = panel

	UiKit.Text({
		Name = "Title",
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -80, 0, 34),
		Font = Enum.Font.GothamBlack,
		Text = "SHOP",
		Parent = panel,
	})
	UiKit.Text({
		Name = "Note",
		Position = UDim2.fromOffset(16, 44),
		Size = UDim2.new(1, -32, 0, 18),
		TextColor3 = Colors.Muted,
		Text = "Robux items. Prices come from Roblox.",
		Parent = panel,
	})

	local close = UiKit.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = Colors.Row,
		Text = "X",
	})
	close.Parent = panel
	close.Activated:Connect(function()
		panel.Visible = false
	end)

	local list = Instance.new("ScrollingFrame")
	list.Name = "Items"
	list.Position = UDim2.fromOffset(12, 70)
	list.Size = UDim2.new(1, -24, 1, -82)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local buttons: { [Item]: TextButton } = {}
	local order = 0
	for _, group in GROUP_ORDER do
		order += 1
		UiKit.Text({
			Name = `Heading_{group}`,
			LayoutOrder = order,
			Size = UDim2.new(1, -8, 0, 26),
			TextColor3 = Colors.Accent,
			Text = string.upper(group),
			Parent = list,
		})
		for _, item in ITEMS do
			if item.Group ~= group then
				continue
			end
			order += 1
			local row = Instance.new("Frame")
			row.LayoutOrder = order
			row.Size = UDim2.new(1, -8, 0, 64)
			row.BackgroundColor3 = Colors.Row
			row.Parent = list
			UiKit.Corner(row, 8)

			UiKit.Text({
				Name = "Name",
				Position = UDim2.fromOffset(12, 8),
				Size = UDim2.new(1, -170, 0, 22),
				Font = Enum.Font.GothamBold,
				Text = item.Name,
				Parent = row,
			})
			UiKit.Text({
				Name = "Desc",
				Position = UDim2.fromOffset(12, 34),
				Size = UDim2.new(1, -170, 0, 18),
				TextColor3 = Colors.Muted,
				Text = item.Desc,
				Parent = row,
			})

			-- The tap target is 52 px tall, as the rest of the bar's buttons.
			local buy = UiKit.Button({
				Name = "Buy",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.fromOffset(150, 52),
				BackgroundColor3 = if item.Id == 0 then Colors.Row else Colors.Accent,
				Text = price(item),
				Parent = row,
			})
			buy.AutoButtonColor = item.Id ~= 0
			buttons[item] = buy
			buy.Activated:Connect(function()
				if item.Id ~= 0 and info[item] and info[item].owned then
					return
				end
				prompt(player, item)
			end)
		end
	end

	local function updateButtons()
		for item, buy in buttons do
			buy.Text = price(item)
		end
	end

	openButton.Activated:Connect(function()
		panel.Visible = not panel.Visible
		if panel.Visible then
			updateButtons()
			refreshInfo(player, updateButtons) -- repaints as each Roblox lookup lands
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return Shop
