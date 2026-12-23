--!strict
-- Camera shake: explosions near the camera (any Explosion instance, e.g. from
-- Contract.Explode) and your own car being wrecked. Runs after Client/CarCamera and
-- adds a decaying jitter on top of whatever the camera is doing. Local only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)

local player = Players.LocalPlayer

local EXPLOSION_RANGE = 160 -- studs: further explosions don't shake
local DECAY = 3.2 -- per second
local MAX_TRAUMA = 1
local MAX_ANGLE = math.rad(2.4)
local MAX_OFFSET = 0.9

local trauma = 0
local timeSeed = 0

local function addTrauma(amount: number)
	trauma = math.min(trauma + amount, MAX_TRAUMA)
end

workspace.DescendantAdded:Connect(function(instance)
	if not instance:IsA("Explosion") then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local distance = (camera.CFrame.Position - instance.Position).Magnitude
	-- A small car going up is a bump, a truck or a pile-up a jolt (Shared/BlastMath).
	local size = instance:GetAttribute("BlastSize")
	local strength = if typeof(size) == "number" then math.clamp(size / 28, 0.35, 1.2) else 1
	if distance < EXPLOSION_RANGE then
		addTrauma((0.9 * (1 - distance / EXPLOSION_RANGE) + 0.1) * strength)
	end
end)

-- Your own wreck.
local watched: Model? = nil
local function watch(car: Instance)
	if not car:IsA("Model") or car:GetAttribute(Contract.Attributes.OwnerUserId) ~= player.UserId then
		return
	end
	watched = car
	car:GetAttributeChangedSignal(Contract.Attributes.Wrecked):Connect(function()
		if watched == car and car:GetAttribute(Contract.Attributes.Wrecked) then
			addTrauma(0.75)
		end
	end)
	-- Landings (Client/CarBodyMotion sets LandingImpact = falling speed, studs/s).
	car:GetAttributeChangedSignal("LandingImpact"):Connect(function()
		local fall = tonumber(car:GetAttribute("LandingImpact")) or 0
		if watched == car and fall > 12 then
			addTrauma(math.clamp((fall - 12) / 60, 0.15, 0.6))
		end
	end)
end
for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
	watch(car)
end
CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(watch)

-- Another player's car hit ours (Server/CrashPhysics): shake by how hard (Abdur 2026-11-26).
task.spawn(function()
	local remote = ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Remotes"):WaitForChild("Nafis_PvpCrash", 30)
	if remote and remote:IsA("RemoteEvent") then
		remote.OnClientEvent:Connect(function(_shove: any, _spin: any, mph: any)
			if typeof(mph) == "number" then
				addTrauma(math.clamp(mph / 110, 0.2, 0.85))
			end
		end)
	end
end)

-- Nitro FOV kick: eased in/out on top of Client/CarCamera's FOV each frame.
local NITRO_FOV = 7
local nitroFov = 0

RunService:BindToRenderStep("NafisCameraShake", Enum.RenderPriority.Camera.Value + 5, function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local boosting = watched ~= nil and watched.Parent ~= nil and watched:GetAttribute("NitroActive") == true
	nitroFov += ((if boosting then NITRO_FOV else 0) - nitroFov) * math.min(dt * 6, 1)
	if nitroFov > 0.05 then
		camera.FieldOfView = math.min(camera.FieldOfView + nitroFov, 115)
	end
	if trauma <= 0 then
		return
	end
	timeSeed += dt * 22
	local shake = trauma * trauma
	local function n(seed: number): number
		return math.noise(timeSeed, seed) * 2
	end
	camera.CFrame = camera.CFrame
		* CFrame.new(n(1) * MAX_OFFSET * shake, n(2) * MAX_OFFSET * shake, 0)
		* CFrame.Angles(n(3) * MAX_ANGLE * shake, n(4) * MAX_ANGLE * shake, n(5) * MAX_ANGLE * shake)
	trauma = math.max(trauma - DECAY * dt * 0.5, 0)
end)
