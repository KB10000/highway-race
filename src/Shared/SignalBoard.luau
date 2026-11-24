--!strict
-- Traffic / walk signal states, one small Folder per junction under ReplicatedStorage.RoadSignals.
-- A state's name is "<junction>_<group>" ("E3_14_A", "E3_14_WalkX", "AS12_X"); it is stored as
-- an attribute of that name on RoadSignals/<junction>.
--
-- Why sharded: all ~3600 states used to sit as attributes on the RoadSignals folder itself,
-- and SetAttribute on an instance with that many attributes costs ~1 ms (measured 2026-11-22:
-- 200 sets = 214 ms vs 0.09 ms on a folder with 4). The two signal loops make ~230 changes a
-- second, so that alone was ~250 ms of CPU per second in play tests.
--
-- Writers (server): SignalBoard.Set. Readers (server and client): SignalBoard.Get,
-- SignalBoard.Observe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SignalBoard = {}

local root: Instance? = nil
local shards: { [string]: Instance } = {}

local function junctionOf(name: string): string
	return string.match(name, "^(.*)_[^_]+$") or name
end

local function getRoot(wait: boolean): Instance?
	if root then
		return root
	end
	local folder = ReplicatedStorage:FindFirstChild("RoadSignals")
	if not folder then
		if RunService:IsServer() then
			folder = Instance.new("Folder")
			folder.Name = "RoadSignals"
			folder.Parent = ReplicatedStorage
		elseif wait then
			folder = ReplicatedStorage:WaitForChild("RoadSignals")
		else
			return nil
		end
	end
	local found = folder :: Instance
	root = found
	for _, child in found:GetChildren() do
		shards[child.Name] = child
	end
	found.ChildAdded:Connect(function(child)
		shards[child.Name] = child
	end)
	return found
end

-- Server only. No-op when the value is unchanged.
function SignalBoard.Set(name: string, value: string)
	local key = junctionOf(name)
	local shard = shards[key]
	if not shard then
		local folder = getRoot(false) :: Instance
		local new = Instance.new("Folder")
		new.Name = key
		new.Parent = folder
		shards[key] = new
		shard = new
	end
	local s = shard :: Instance
	if s:GetAttribute(name) ~= value then
		s:SetAttribute(name, value)
	end
end

-- The state, or nil while it hasn't been set (or replicated) yet.
function SignalBoard.Get(name: string): string?
	if not root and not getRoot(false) then
		return nil
	end
	local shard = shards[junctionOf(name)]
	local value = shard and shard:GetAttribute(name)
	return if typeof(value) == "string" then value else nil
end

-- Calls fn() whenever the state changes, and once as soon as it exists (it may replicate after
-- the caller asks). Returns a disconnect function.
function SignalBoard.Observe(name: string, fn: () -> ()): () -> ()
	local alive = true
	local connection: RBXScriptConnection? = nil
	task.spawn(function()
		local folder = getRoot(true) :: Instance
		local key = junctionOf(name)
		local shard = shards[key] or folder:WaitForChild(key, 120)
		if not shard or not alive then
			return
		end
		connection = shard:GetAttributeChangedSignal(name):Connect(fn)
		fn()
	end)
	return function()
		alive = false
		if connection then
			connection:Disconnect()
		end
	end
end

return SignalBoard
