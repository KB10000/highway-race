--!strict
-- Writes the owner's username on a car's number plate. A plate is any part tagged "OwnerPlate" that
-- has a SurfaceGui with a TextLabel called "Owner" (first one: the Civix).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local NumberPlates = {}

local function carOf(plate: Instance): Instance?
	local at = plate.Parent
	while at and at ~= workspace do
		if at:GetAttribute("OwnerUserId") ~= nil then
			return at
		end
		at = at.Parent
	end
	return nil
end

local function write(plate: Instance)
	if not plate:IsDescendantOf(workspace) then
		return -- the model in storage
	end
	local label = plate:FindFirstChild("Owner", true)
	if not label or not label:IsA("TextLabel") then
		return
	end
	local car = carOf(plate)
	-- a car without an owner stands in your own menu or garage
	local id = if car then tonumber(car:GetAttribute("OwnerUserId")) else Players.LocalPlayer.UserId
	local owner = if id then Players:GetPlayerByUserId(id) else nil
	if owner then
		label.Text = string.upper(owner.Name)
	end
end

function NumberPlates.Start()
	CollectionService:GetInstanceAddedSignal("OwnerPlate"):Connect(write)
	for _, plate in CollectionService:GetTagged("OwnerPlate") do
		write(plate)
	end
end

return NumberPlates
