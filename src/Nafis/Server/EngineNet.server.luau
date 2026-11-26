--!strict
-- Engine state for everyone's ears (Nafis 2026-11-24: "make sure other players can hear it").
-- The driver's client knows the real revs, throttle and gear; attributes it sets on its car do not
-- replicate, so other players used to hear only a speed-based guess (no revs in neutral, no pops,
-- no limiter, tunes sounding the same). The driver sends them here ~10 times a second and the
-- server writes NetRpm / NetThrottle / NetGear on the car, which every client's CarSounds reads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)

local remotes = ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Remotes")
-- lihfolk-ignore: findfirstchild-chain (result is nil-checked below, not indexed)
local remote = remotes:FindFirstChild("Nafis_EngineState") :: RemoteEvent?
if not remote then
	local new = Instance.new("RemoteEvent")
	new.Name = "Nafis_EngineState"
	new.Parent = remotes
	remote = new
end

local MIN_GAP = 0.06 -- seconds between accepted updates per player (~16 Hz cap)
local lastAt: { [Player]: number } = {}
local GEARS = { N = true, R = true, P = true }
local engineRemote = remote :: RemoteEvent

engineRemote.OnServerEvent:Connect(
	function(player: Player, rpm: unknown, throttle: unknown, gear: unknown, off: unknown)
		local now = os.clock()
		if now - (lastAt[player] or 0) < MIN_GAP then
			return
		end
		lastAt[player] = now
		if typeof(rpm) ~= "number" or typeof(throttle) ~= "number" or rpm ~= rpm or throttle ~= throttle then
			return
		end
		local car = Contract.GetPlayerCar(player)
		if not car then
			return
		end
		-- Ignition off (the driver's I key): everyone hears the shutdown, then nothing.
		car:SetAttribute("EngineOff", if off == true then true else nil)
		car:SetAttribute("NetRpm", math.floor(math.clamp(rpm, 0, 1) * 1000 + 0.5) / 1000)
		car:SetAttribute("NetThrottle", math.floor(math.clamp(throttle, 0, 1) * 100 + 0.5) / 100)
		-- The client's Gear attribute is a label: "N", "R" or a number as text ("3").
		local n = if typeof(gear) == "number" then gear elseif typeof(gear) == "string" then tonumber(gear) else nil
		if n and n == n then
			car:SetAttribute("NetGear", math.clamp(math.floor(n), 1, 10))
		elseif typeof(gear) == "string" and GEARS[gear] then
			car:SetAttribute("NetGear", gear)
		end
	end
)

game:GetService("Players").PlayerRemoving:Connect(function(player)
	lastAt[player] = nil
end)
