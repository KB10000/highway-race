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
-- A receipt buys a stored key, never a client-requested roll. Keep purchase IDs even
-- after a key is spent. Retrying an old receipt must not recreate a key.
MarketplaceService.ProcessReceipt = function(receipt: any): Enum.ProductPurchaseDecision
	local retry = Enum.ProductPurchaseDecision.NotProcessedYet
	local granted = Enum.ProductPurchaseDecision.PurchaseGranted
	if
		type(receipt.PurchaseId) ~= "string"
		or receipt.PurchaseId == ""
		or type(receipt.PlayerId) ~= "number"
		or type(receipt.ProductId) ~= "number"
		or receipt.ProductId <= 0
	then
		return retry
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return retry
	end
	local data = PlayerData.WaitForData(player)
	if not data or not player.Parent then
		return retry
	end
	local purchaseId = receipt.PurchaseId
	if PlayerData.ReceiptSaved(player, purchaseId) then
		return granted
	end
	local testOnly = RunService:IsStudio() and PlayerData.IsUnsavedSession(player)
	if not testOnly and PlayerData.IsUnsavedSession(player) then
		return retry
	end
	local product = Store.ProductById(receipt.ProductId)
	if not product or (not product.Cash and not (product.Box and product.Keys)) then
		warn(`[Purchases] Unmapped product {receipt.ProductId} for {player.Name}`)
		return retry
	end
	if not data.Receipts[purchaseId] then
		-- No yield between the duplicate check and updating both sides of the grant.
		local applied = PlayerData.Update(player, function(d)
			if product.Cash then
				d.Cash += product.Cash
			end
			if product.Box and product.Keys then
				d.BoxKeys[product.Box] = (d.BoxKeys[product.Box] or 0) + product.Keys
			end
			d.Receipts[purchaseId] = os.time()
		end)
		if not applied then
			return retry
		end
	end

	-- An in-memory retry must save again. Only a confirmed snapshot or an explicitly
	-- unsaved Studio session may satisfy this receipt.
	if not testOnly and not PlayerData.SaveNow(player) then
		warn(`[Purchases] Save pending for receipt {purchaseId} from {player.Name}`)
		return retry
	end
	if player.Parent then
		storeChanged:FireClient(player, product.Key)
	end
	return granted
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
		-- Boxes handles eligibility, exact odds and prompts for all random keys.
		if product.Id ~= 0 and not product.Box then
			table.insert(products, { key = product.Key, id = product.Id })
		end
	end
	return {
		passes = passes,
		products = products,
		keys = if data then table.clone(data.BoxKeys) else {},
	}
end
