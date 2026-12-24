-- Builds each player's pedestrian avatars from THEIR friends list and hands them to that
-- player only: the rigs go into the player's PlayerGui (which replicates to its owner
-- alone), and Client/CityLife clones them into the local city. Other players never
-- see someone else's friends. Every player also gets the shared townsfolk: a pool of
-- varied rigs (skin, body shape, face, hair, hats, catalog clothes from
-- Abdur/Shared/Townsfolk) built once at server start, in small batches.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Townsfolk = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Townsfolk"))

local MAX_FRIENDS = 14
local ITEM_KEYS = { "face", "hair", "hat", "faceAccessory", "neck", "shirt", "pants" }

local townsfolk: { Model } = {}
local townsfolkAdded = Instance.new("BindableEvent")
local badIds: { [number]: boolean } = {}

local function friendIds(player: Player): { number }
	local ids = {}
	local ok, pages = pcall(function()
		return Players:GetFriendsAsync(player.UserId)
	end)
	if not ok then
		return ids
	end
	while #ids < MAX_FRIENDS do
		for _, friend in pages:GetCurrentPage() do
			table.insert(ids, friend.Id)
			if #ids >= MAX_FRIENDS then
				break
			end
		end
		if pages.IsFinished or #ids >= MAX_FRIENDS then
			break
		end
		local advanced = pcall(function()
			pages:AdvanceToNextPageAsync()
		end)
		if not advanced then
			break
		end
	end
	return ids
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function describe(look: Townsfolk.Look): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	local skin = rgb(look.skin)
	d.HeadColor, d.LeftArmColor, d.RightArmColor = skin, skin, skin
	d.TorsoColor = if look.shirt then skin else rgb(look.torso)
	local legs = if look.pants then skin else rgb(look.legs)
	d.LeftLegColor, d.RightLegColor = legs, legs
	d.Face = look.face or 0
	d.HairAccessory = if look.hair then tostring(look.hair) else ""
	d.HatAccessory = if look.hat then tostring(look.hat) else ""
	d.FaceAccessory = if look.faceAccessory then tostring(look.faceAccessory) else ""
	d.NeckAccessory = if look.neck then tostring(look.neck) else ""
	d.Shirt = look.shirt or 0
	d.Pants = look.pants or 0
	d.HeightScale = look.height
	d.WidthScale = look.width
	d.DepthScale = look.depth
	d.HeadScale = look.head
	d.ProportionScale = look.proportion
	d.BodyTypeScale = look.bodyType
	return d
end

local function tryCreate(look: Townsfolk.Look): Model?
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(describe(look), Enum.HumanoidRigType.R15)
	end)
	return if ok then model else nil
end

-- Builds a townsperson; if the look fails, finds the catalog id(s) that broke it, skips
-- them from now on, and builds the rest of the look.
local function makeRig(look: Townsfolk.Look): Model?
	local clean = table.clone(look) :: any
	for _, key in ITEM_KEYS do
		if clean[key] and badIds[clean[key]] then
			clean[key] = nil
		end
	end
	local model = tryCreate(clean)
	if model then
		return model
	end
	local good = Townsfolk.Plain(clean) :: any
	for _, key in ITEM_KEYS do
		local id = clean[key]
		if id then
			local test = table.clone(good)
			test[key] = id
			local probe = tryCreate(test)
			if probe then
				probe:Destroy()
				good = test
			else
				badIds[id] = true
				warn(`[PedestrianTemplates] skipping catalog id {id} (failed to load)`)
			end
		end
	end
	return tryCreate(good)
end

local function buildTownsfolk()
	local random = Random.new()
	for i = 1, Townsfolk.Count do
		local model = makeRig(Townsfolk.Pick(random))
		if model then
			model.Name = `Townsfolk_{i}`
			model:SetAttribute("Townsfolk", true)
			table.insert(townsfolk, model)
			townsfolkAdded:Fire(model)
		end
		if i % Townsfolk.BatchSize == 0 then
			task.wait()
		end
	end
end

local function build(player: Player)
	-- A ScreenGui that survives a respawn: PlayerGui throws a plain Folder away, and the streets
	-- were empty for the rest of the session (Abdur 2026-12-24).
	local folder = Instance.new("ScreenGui")
	folder.ResetOnSpawn = false
	folder.Enabled = false
	folder.Name = "NafisPedestrians"
	for _, id in friendIds(player) do
		local ok, model = pcall(function()
			local description = Players:GetHumanoidDescriptionFromUserId(id)
			return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
		end)
		if ok and model then
			model.Name = `Friend_{id}`
			model:SetAttribute("FriendUserId", id)
			model.Parent = folder
		end
	end
	-- The townsfolk built so far, then the rest as they finish.
	for _, model in townsfolk do
		model:Clone().Parent = folder
	end
	local added
	added = townsfolkAdded.Event:Connect(function(model: Model)
		if player.Parent then
			model:Clone().Parent = folder
		else
			added:Disconnect()
		end
	end)
	folder.Destroying:Connect(function()
		added:Disconnect()
	end)
	local gui = player:WaitForChild("PlayerGui", 30)
	if gui and player.Parent then
		folder.Parent = gui
	else
		folder:Destroy()
	end
end

task.spawn(buildTownsfolk)
Players.PlayerAdded:Connect(function(player)
	task.spawn(build, player)
end)
for _, player in Players:GetPlayers() do
	task.spawn(build, player)
end
