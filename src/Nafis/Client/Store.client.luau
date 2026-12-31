--!strict
-- Robux store screen (Shared/Store, Server/Purchases). Opens from the main menu's STORE button
-- (LocalPlayer "OpenPanel" = "Store") or B when the box menu is absent. Prices are read live from Roblox; items
-- whose Id is still 0 aren't shown. Also adds the gold [VIP] chat tag for VIP pass owners.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Store = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Store"))
local AbdurConfig = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config"))
local UiKit = require(script.Parent.Parent:WaitForChild("Abdur"):WaitForChild("UiKit"))
local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local storeRemote = remotes:WaitForChild("Store") :: RemoteFunction
local storeChanged = remotes:WaitForChild("StoreChanged") :: RemoteEvent

local ArcadeLook = require(script.Parent.Parent:WaitForChild("Abdur"):WaitForChild("ArcadeLook"))
local SpinArt = require(script.Parent.Parent.Abdur:WaitForChild("SpinArt"))
local COLORS = UiKit.Colors
local TOGGLE_KEY = Enum.KeyCode.B
local compact = UiKit.IsCompact()

-- ---------------------------------------------------------------------------------------------
-- [VIP] chat tag (TextChatService only: legacy chat has no prefix hook)
if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		local source = message.TextSource
		if not source then
			return nil
		end
		local sender = Players:GetPlayerByUserId(source.UserId)
		if sender and sender:GetAttribute("PassVIP") == true then
			local props = Instance.new("TextChatMessageProperties")
			props.PrefixText = `<font color="#FFD23F"><b>[VIP]</b></font> {message.PrefixText}`
			return props
		end
		return nil
	end
end

-- ---------------------------------------------------------------------------------------------
-- Screen
local gui = Instance.new("ScreenGui")
gui.Name = "NafisStore"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 45 -- above the main menu (40), like Abdur's panels
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Store"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromScale(if compact then 0.94 else 0.7, if compact then 0.9 else 0.8)
panel.BackgroundTransparency = 1
panel:SetAttribute("AbdurPolished", true) -- stands on the neon road, no window round it
panel.Visible = false
panel.Parent = gui
UiKit.ExclusivePanel(panel)
do
	local behind = Instance.new("Frame")
	behind.Name = "Behind"
	behind.AnchorPoint = Vector2.new(0.5, 0.5)
	behind.Position = UDim2.fromScale(0.5, 0.5)
	behind.Size = UDim2.new(1, 260, 1, 260) -- under the top bar too
	behind.BackgroundTransparency = 1
	behind.Visible = false
	behind.ZIndex = 0
	behind.Parent = gui
	ArcadeLook.Scene(behind, {
		Color3.fromRGB(70, 230, 140),
		Color3.fromRGB(60, 160, 255),
		Color3.fromRGB(255, 205, 70),
	}, 0.45)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		behind.Visible = panel.Visible
	end)
end
local limit = Instance.new("UISizeConstraint")
limit.MinSize = Vector2.new(520, 300)
limit.MaxSize = Vector2.new(1040, 660)
limit.Parent = panel

ArcadeLook.Heading(panel, 20, if compact then 62 else 76, "STORE", COLORS.Good)
local keysLabel = UiKit.Text({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -84, 0, 29),
	Size = UDim2.new(0.45, 0, 0, 24),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = COLORS.Muted,
	Text = "",
	Parent = panel,
})
local close = UiKit.Button({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -24, 0, 20),
	Size = UDim2.fromOffset(44, 42),
	BackgroundColor3 = Color3.fromRGB(235, 64, 82),
	Text = "X",
	Parent = panel,
})
close.Activated:Connect(function()
	panel.Visible = false
end)

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(24, 80)
list.Size = UDim2.new(1, -40, 1, -100)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = panel
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.new(if compact then 0.5 else 1 / 3, -16, 0, if compact then 158 else 190)
grid.CellPadding = UDim2.fromOffset(16, 16)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = list

local emptyLabel = UiKit.Text({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0.8, 0, 0, 30),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = COLORS.Muted,
	Text = "The store opens soon",
	Visible = false,
	Parent = panel,
})

local priceCache: { [string]: number? } = {}
local function priceOf(id: number, infoType: Enum.InfoType): number?
	local key = `{infoType.Name}{id}`
	if priceCache[key] == nil then
		local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, infoType)
		priceCache[key] = if ok and info and info.PriceInRobux then info.PriceInRobux else nil
	end
	return priceCache[key]
end

-- The picture on a card, by what it sells.
local ART = {
	["Skip Spin"] = "S_Spin",
	["Cash Stack"] = "S_Cash",
	["Cash Bag"] = "S_CashBig",
	["Cash Vault"] = "S_Jackpot",
}
local ICON = if compact then 60 else 92

local function card(order: number, name: string, blurb: string, highlight: boolean): (Frame, TextButton)
	local c = Instance.new("Frame")
	c.LayoutOrder = order
	c.BackgroundColor3 = if highlight then COLORS.RowHighlight else COLORS.Row
	c.Parent = list
	ArcadeLook.Tile(c, 16, if highlight then COLORS.Accent else nil)
	local spot = {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, if compact then 10 else 16),
		Size = UDim2.fromOffset(ICON, ICON),
		ZIndex = 2,
	}
	if ART[name] then
		SpinArt.CoinFrame(SpinArt.Image(ART[name], spot, c), 0) -- the first of its turning frames
	else
		local icon = SpinArt.Icon(if name == "VIP" then "Trophy" else "Cash", spot, c)
		icon.ImageColor3 = if name == "VIP" then COLORS.Accent else COLORS.Good
	end
	local heading = UiKit.Text({
		Position = UDim2.fromOffset(18, if compact then 12 else 18),
		Size = UDim2.new(1, -36 - ICON, 0, if compact then 24 else 28),
		FontFace = UiKit.ArcadeFont,
		Text = name,
		Parent = c,
	})
	UiKit.RaiseText(heading, 32)
	UiKit.Text({
		Position = UDim2.fromOffset(18, if compact then 44 else 56),
		Size = UDim2.new(1, -40 - ICON, 0, if compact then 46 else 68),
		TextColor3 = COLORS.Muted,
		TextWrapped = true,
		TextScaled = false, -- one size on every card
		TextSize = if compact then 14 else 17,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = blurb,
		Parent = c,
	})
	local buy = UiKit.Button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if compact then -12 else -18),
		Size = UDim2.new(1, -36, 0, 44),
		BackgroundColor3 = COLORS.Good,
		Text = "...",
		Parent = c,
	})
	return c, buy
end

local function robuxText(price: number?): string
	return if price then `R$ {UiKit.FormatNumber(price)}` else "Buy"
end

local function refresh()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local ok, state = pcall(function()
		return storeRemote:InvokeServer("Get")
	end)
	if not ok or type(state) ~= "table" then
		emptyLabel.Text = "Store unavailable, try again"
		emptyLabel.Visible = true
		return
	end
	local order = 0
	local shown = 0
	-- Game passes
	local owned: { [number]: boolean } = {}
	for _, p in state.passes do
		owned[p.id] = p.owned
	end
	for _, pass in Store.Passes do
		if pass.Id ~= 0 then
			order += 1
			shown += 1
			local _, buy = card(order, pass.Name, pass.Blurb, pass.Key == "VIP")
			if owned[pass.Id] then
				buy.Text = "OWNED"
				buy.BackgroundColor3 = COLORS.Row
				buy.AutoButtonColor = false
			else
				buy.Text = robuxText(priceOf(pass.Id, Enum.InfoType.GamePass))
				buy.Activated:Connect(function()
					MarketplaceService:PromptGamePassPurchase(player, pass.Id)
				end)
			end
		end
	end
	-- Skip Spin (Abdur's mystery box pass)
	local skipId = tonumber(AbdurConfig.SkipSpinPassId) or 0
	if skipId > 0 then
		order += 1
		shown += 1
		local _, buy = card(order, "Skip Spin", "Skip the mystery box spin and see your car instantly", false)
		local hasSkip = false
		pcall(function()
			hasSkip = MarketplaceService:UserOwnsGamePassAsync(player.UserId, skipId)
		end)
		if hasSkip then
			buy.Text = "OWNED"
			buy.BackgroundColor3 = COLORS.Row
		else
			buy.Text = robuxText(priceOf(skipId, Enum.InfoType.GamePass))
			buy.Activated:Connect(function()
				MarketplaceService:PromptGamePassPurchase(player, skipId)
			end)
		end
	end
	-- Key purchases are offered in Boxes with the correct per-player odds and policy checks.
	for _, product in Store.Products do
		if product.Id ~= 0 and not product.Box then
			order += 1
			shown += 1
			local _, buy = card(order, product.Name, product.Blurb, false)
			buy.Text = robuxText(priceOf(product.Id, Enum.InfoType.Product))
			buy.Activated:Connect(function()
				MarketplaceService:PromptProductPurchase(player, product.Id)
			end)
		end
	end
	emptyLabel.Text = "The store opens soon"
	emptyLabel.Visible = shown == 0
	local keys = state.keys or {}
	local street, midnight = keys.Standard or 0, keys.Premium or 0
	keysLabel.Text = if street + midnight > 0 then `Box keys: Street {street} · Midnight {midnight}` else ""
end

local function open()
	panel.Visible = true
	task.spawn(refresh)
end

UiKit.OnOpenPanel("Store", open)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= TOGGLE_KEY then
		return
	end
	-- The driving HUD advertises BOX (B). Leave Store on its menu button when both UIs run.
	local boxes = player.PlayerGui:FindFirstChild("AbdurMysteryBox")
	if boxes and boxes:IsA("ScreenGui") and boxes.Enabled and boxes:FindFirstChild("Panel") then
		return
	end
	if panel.Visible then
		panel.Visible = false
	else
		open()
	end
end)
storeChanged.OnClientEvent:Connect(function()
	if panel.Visible then
		task.spawn(refresh)
	end
end)
