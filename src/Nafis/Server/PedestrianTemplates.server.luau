-- Builds each player's pedestrian avatars from THEIR friends list and hands them to that
-- player only: the rigs go into the player's PlayerGui (which replicates to its owner
-- alone), and Client/Pedestrians clones them into the local city. Other players never
-- see someone else's friends. Players with few friends get extra plain townsfolk.

local Players = game:GetService("Players")

local MAX_FRIENDS = 14
local MIN_TOTAL = 10

local SKIN_TONES = {
	Color3.fromRGB(255, 220, 190),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 94),
	Color3.fromRGB(141, 85, 54),
	Color3.fromRGB(94, 60, 40),
}
local CLOTHES = {
	Color3.fromRGB(30, 34, 45),
	Color3.fromRGB(110, 30, 35),
	Color3.fromRGB(60, 70, 60),
	Color3.fromRGB(200, 195, 185),
	Color3.fromRGB(40, 60, 110),
	Color3.fromRGB(150, 110, 70),
}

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

local function plainDescription(random: Random): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	local skin = SKIN_TONES[random:NextInteger(1, #SKIN_TONES)]
	d.HeadColor, d.LeftArmColor, d.RightArmColor = skin, skin, skin
	local top = CLOTHES[random:NextInteger(1, #CLOTHES)]
	local bottom = CLOTHES[random:NextInteger(1, #CLOTHES)]
	d.TorsoColor = top
	d.LeftLegColor, d.RightLegColor = bottom, bottom
	d.HeightScale = random:NextNumber(0.92, 1.06)
	return d
end

local function build(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "NafisPedestrians"
	local random = Random.new(player.UserId)
	local made = 0
	for _, id in friendIds(player) do
		local ok, model = pcall(function()
			local description = Players:GetHumanoidDescriptionFromUserId(id)
			return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
		end)
		if ok and model then
			model.Name = `Friend_{id}`
			model:SetAttribute("FriendUserId", id)
			model.Parent = folder
			made += 1
		end
	end
	for i = made + 1, MIN_TOTAL do
		local ok, model = pcall(function()
			return Players:CreateHumanoidModelFromDescription(plainDescription(random), Enum.HumanoidRigType.R15)
		end)
		if ok and model then
			model.Name = `Local_{i}`
			model.Parent = folder
		end
	end
	local gui = player:WaitForChild("PlayerGui", 30)
	if gui and player.Parent then
		folder.Parent = gui
	else
		folder:Destroy()
	end
end

Players.PlayerAdded:Connect(function(player)
	task.spawn(build, player)
end)
for _, player in Players:GetPlayers() do
	task.spawn(build, player)
end
