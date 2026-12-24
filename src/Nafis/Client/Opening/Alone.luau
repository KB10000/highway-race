--!strict
-- The prologue is on the real map, and nobody else is in it. On this client only: everyone else's
-- cars and traffic, and the few things that stand on the road (jump ramps, roadwork, accident
-- scenes, exit ramps we drive past), step aside until it is over. Nothing is changed for others.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)

local Alone = {}

-- Unseen, unheard and untouchable, here only.
function Alone.Ghost(model: Instance): () -> ()
	local before: { [Instance]: { [string]: any } } = {}
	local function set(d: Instance, key: string, value: any)
		before[d] = before[d] or {}
		if before[d][key] == nil then
			before[d][key] = (d :: any)[key]
		end
		(d :: any)[key] = value
	end
	local function hide(d: Instance)
		if d:IsA("BasePart") then
			set(d, "LocalTransparencyModifier", 1)
			set(d, "CanCollide", false)
			set(d, "CanTouch", false)
			set(d, "CanQuery", false)
		elseif d:IsA("Decal") then
			set(d, "Transparency", 1)
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("LayerCollector") then
			set(d, "Enabled", false)
		elseif d:IsA("Sound") then
			set(d, "Volume", 0)
		end
	end
	for _, d in model:GetDescendants() do
		hide(d)
	end
	local added = model.DescendantAdded:Connect(hide)
	return function()
		added:Disconnect()
		for d, values in before do
			if d.Parent then
				for key, value in values do
					(d :: any)[key] = value
				end
			end
		end
	end
end

-- `mine`: our car. `folder`: the scene's own traffic and police. Returns the undo.
function Alone.Start(mine: Model, folder: Instance): () -> ()
	local undo: { () -> () } = {}
	local away: { [Instance]: Instance } = {} -- taken out, and where from
	local function take(i: Instance)
		if i.Parent and not away[i] and not i:IsDescendantOf(folder) then
			away[i] = i.Parent
			i.Parent = nil
		end
	end
	local function listen(connection: RBXScriptConnection)
		table.insert(undo, function()
			connection:Disconnect()
		end)
	end
	for _, tag in { "TrafficCar", "PoliceCar" } do
		for _, m in CollectionService:GetTagged(tag) do
			take(m)
		end
		listen(CollectionService:GetInstanceAddedSignal(tag):Connect(function(m)
			task.defer(take, m)
		end))
	end
	local root = workspace:FindFirstChild("Nafis")
	if root then
		for _, name in { "JumpRamps", "Roadwork", "Accidents" } do
			local f = root:FindFirstChild(name)
			if f then
				for _, c in f:GetChildren() do
					take(c)
				end
				listen(f.ChildAdded:Connect(function(c)
					task.defer(take, c)
				end))
			end
		end
		local exits = root:FindFirstChild("Interchanges")
		if exits then
			local function passing(c: Instance)
				if c.Name:match("^Exit[1-5]_North") then
					take(c)
				end
			end
			for _, c in exits:GetChildren() do
				passing(c)
			end
			listen(exits.ChildAdded:Connect(function(c)
				task.defer(passing, c)
			end))
		end
	end
	-- Two sets of roadside billboards were built over the years, and here and there one stands in front
	-- of the other: keep one.
	local city = root and root:FindFirstChild("City")
	local first, second = city and city:FindFirstChild("Billboards"), root and root:FindFirstChild("Roadside")
	if first and second then
		local function crowded(c: Instance)
			if c.Name ~= "RoadsideBillboard" or not c:IsA("Model") then
				return
			end
			for _, other in first:GetChildren() do
				if other:IsA("Model") and (other:GetPivot().Position - c:GetPivot().Position).Magnitude < 70 then
					return take(c)
				end
			end
		end
		for _, c in second:GetChildren() do
			crowded(c)
		end
		listen(second.ChildAdded:Connect(function(c)
			task.defer(crowded, c)
		end))
		listen(first.ChildAdded:Connect(function()
			task.defer(function()
				for _, c in second:GetChildren() do
					crowded(c)
				end
			end)
		end))
	end
	-- The quest boards: a lit sign with a job on it has no place in a chase. (Streamed in and out, so
	-- by name wherever they turn up; they come back with everything else.)
	local boards = workspace:FindFirstChild("QuestBoards", true)
	if boards then
		for _, c in boards:GetChildren() do
			take(c)
		end
		listen(boards.ChildAdded:Connect(function(c)
			task.defer(take, c)
		end))
	end
	local function other(car: Instance)
		if car ~= mine then
			table.insert(undo, Alone.Ghost(car))
		end
	end
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		other(car)
	end
	listen(CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(other))
	for _, player in Players:GetPlayers() do
		if player ~= Players.LocalPlayer and player.Character then
			table.insert(undo, Alone.Ghost(player.Character))
		end
	end
	return function()
		for i = #undo, 1, -1 do
			pcall(undo[i])
		end
		for i, parent in away do
			pcall(function()
				if parent:IsDescendantOf(game) then
					i.Parent = parent
				end
			end)
		end
	end
end

return Alone
