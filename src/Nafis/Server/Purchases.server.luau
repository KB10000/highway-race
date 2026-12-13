--!strict
-- Robux purchases (Shared/Store). The ONLY ProcessReceipt in the game.
--
-- Developer products: each receipt is granted once. The grant and the receipt id are written to
-- the player's save together and saved straight away; Roblox only hears "granted" once that save
-- succeeded, so a crash mid-way means Roblox retries, and a retry of an already-saved receipt is
-- recognised and not granted twice. Game passes: ownership is checked on join and right after a
-- purchase, and exposed as player attributes (PassVIP, PassDoubleCash) for the economy.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerData = require(script.Parent.PlayerData)
local Store = require(ReplicatedStorage.Nafis.Store)

local MAX_RECEIPTS = 200 -- newest receipts kept for de-duplication

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local function remote(className: string, name: string): Instance
	local existing = remotes:FindFirstChild(name)
	if existing then
		return existing
	end
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotes
	return r
end
local storeRemote = remote("RemoteFunction", "Store") :: RemoteFunction
local storeChanged = remote("RemoteEvent", "StoreChanged") :: RemoteEvent

-- ---------------------------------------------------------------------------------------------
-- Game passes
local function passAttribute(key: string): string
	return "Pass" .. key
end

local function checkPasses(player: Player)
	for _, pass in Store.Passes do
		if pass.Id ~= 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.Id)
			if ok then
				player:SetAttribute(passAttribute(pass.Key), owns == true)
			else
				warn(`[Purchases] pass check failed for {player.Name} ({pass.Key}): {owns}`)
			end
		end
	end
	player:SetAttribute("PassesChecked", true)
end

Players.PlayerAdded:Connect(checkPasses)
for _, player in Players:GetPlayers() do
	task.spawn(checkPasses, player)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
	if not bought then
		return
	end
	for _, pass in Store.Passes do
		if pass.Id ~= 0 and pass.Id == passId then
			player:SetAttribute(passAttribute(pass.Key), true)
			storeChanged:FireClient(player)
		end
	end
end)

-- ---------------------------------------------------------------------------------------------
-- Developer products
local function trimReceipts(receipts: { [string]: number })
	local list = {}
	for id, t in receipts do
		table.insert(list, { id = id, t = t })
	end
	if #list <= MAX_RECEIPTS then
		return
	end
	table.sort(list, function(a, b)
		return a.t > b.t
	end)
	for i = MAX_RECEIPTS + 1, #list do
		receipts[list[i].id] = nil
	end
end

MarketplaceService.ProcessReceipt = function(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- granted next time they join
	end
	local data = PlayerData.WaitForData(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if data.Receipts[purchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already granted and saved
	end
	local product = Store.ProductById(receipt.ProductId)
	if not product then
		warn(`[Purchases] unknown product {receipt.ProductId} bought by {player.Name}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	PlayerData.Update(player, function(d)
		if product.Cash then
			d.Cash += product.Cash
		end
		if product.Box and product.Keys then
			d.BoxKeys[product.Box] = (d.BoxKeys[product.Box] or 0) + product.Keys
		end
		d.Receipts[purchaseId] = os.time()
		trimReceipts(d.Receipts)
	end)

	if PlayerData.SaveNow(player) then
		storeChanged:FireClient(player, product.Key)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	if RunService:IsStudio() and PlayerData.IsUnsavedSession(player) then
		-- Studio test purchase with no DataStore access: nothing can be saved; grant for testing.
		storeChanged:FireClient(player, product.Key)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	-- The grant stays in this session (with its receipt id, so a retry won't double it), but
	-- Roblox is told to retry until a save confirms it.
	warn(`[Purchases] couldn't save {player.Name}'s purchase {purchaseId}; Roblox will retry`)
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- ---------------------------------------------------------------------------------------------
-- Store screen data: which items are on sale, what the player owns, keys held.
storeRemote.OnServerInvoke = function(player: Player, action: any): any
	if action ~= "Get" then
		return nil
	end
	local data = PlayerData.Get(player)
	local passes = {}
	for _, pass in Store.Passes do
		if pass.Id ~= 0 then
			table.insert(passes, {
				key = pass.Key,
				id = pass.Id,
				owned = player:GetAttribute(passAttribute(pass.Key)) == true,
			})
		end
	end
	local products = {}
	for _, product in Store.Products do
		if product.Id ~= 0 then
			table.insert(products, { key = product.Key, id = product.Id })
		end
	end
	return {
		passes = passes,
		products = products,
		keys = if data then table.clone(data.BoxKeys) else {},
	}
end
