--!strict
-- Keeps the camera out of things (Abdur 2026-12-22: "I can't see through anything at all ... or
-- through the floor"). The driving camera had no collision at all, and Roblox's own walking
-- camera ignores our vehicles (their collision box is invisible), so a truck pulling up behind
-- you put the camera inside it.
--
-- CameraGuard.Clear is called by Nafis/Client/CarCamera for the outside views: the camera stops
-- short of whatever is in the way, and when there is no room behind the car it rises over the
-- roof. CameraGuard.Start does the same for the walking camera.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CameraGuard = {}

local RADIUS = 0.75 -- studs kept round the camera (its near corners never cut into a wall)
local THIN = 1.5 -- poles, wires and railings: too thin to hide anything, so no camera jump
local EASE_OUT = 3.5 -- how fast the camera drifts back once the way is clear
local LIFTS = { 0, 24, 46, 68 } -- degrees the camera may climb when there is no room behind

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.CollisionGroup = "CarSolid" -- Shared/CollisionGroups: sees vehicles too (casts in Default skip them)

local function blocks(part: BasePart): boolean
	if part.Transparency >= 0.95 and part.Name ~= "Hitbox" then
		return false
	end
	local size = part.Size
	local most = math.max(size.X, size.Y, size.Z)
	local least = math.min(size.X, size.Y, size.Z)
	if size.X + size.Y + size.Z - most - least < THIN then
		return false
	end
	local model = part:FindFirstAncestorOfClass("Model")
	return not (model and model:FindFirstChildOfClass("Humanoid")) -- people never push the camera
end

-- How far from `from` along `offset` the camera can go.
local function reach(from: Vector3, offset: Vector3, ignore: { Instance }): number
	local length = offset.Magnitude
	if length < 0.05 then
		return length
	end
	local skip = table.clone(ignore)
	for _ = 1, 8 do
		params.FilterDescendantsInstances = skip
		local hit = workspace:Spherecast(from, RADIUS, offset, params)
		if not hit then
			return length
		end
		if hit.Instance == workspace.Terrain or blocks(hit.Instance) then
			return math.max(hit.Distance - 0.1, 0)
		end
		table.insert(skip, hit.Instance)
	end
	return length
end

local function lifted(offset: Vector3, degrees: number): Vector3
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if degrees < 0.05 or flat.Magnitude < 0.05 then
		return offset
	end
	local pitch = math.min(math.atan2(offset.Y, flat.Magnitude) + math.rad(degrees), math.rad(86))
	return (flat.Unit * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)) * offset.Magnitude
end

local lift, liftHold, distance = 0, 0, math.huge

function CameraGuard.Reset()
	lift, liftHold, distance = 0, 0, math.huge
end

-- `anchor` = just over the car's roof, `wanted` = where the view would like to be, `least` =
-- the closest it may come before it looks for a way up.
function CameraGuard.Clear(anchor: Vector3, wanted: Vector3, ignore: { Instance }, least: number, dt: number): Vector3
	local offset = wanted - anchor
	local length = offset.Magnitude
	local target, best = 0, -1
	for _, degrees in LIFTS do
		local room = reach(anchor, lifted(offset, degrees), ignore)
		if room > best + 0.5 then
			target, best = degrees, room
		end
		if room >= math.min(least, length) then
			break
		end
	end
	local now = os.clock()
	if target >= lift - 0.5 then
		liftHold = now + 0.5
	elseif now < liftHold then
		target = lift -- a moment before it comes back down, so traffic can't make it bob
	end
	lift += (target - lift) * (1 - math.exp(-(if target > lift then 14 else EASE_OUT) * dt))
	local way = lifted(offset, lift)
	local room = reach(anchor, way, ignore)
	-- In at once, out gently.
	distance = if room < distance then room else distance + (room - distance) * (1 - math.exp(-EASE_OUT * dt))
	if distance > length - 0.05 then
		distance = length
	end
	-- Boxed in on every side (a crash heap): rather look through a wreck than from inside our
	-- own cabin (seen 2026-12-23), so it never comes closer than this.
	return anchor + way.Unit * math.max(math.min(distance, room), math.min(least * 0.7, length))
end

function CameraGuard.Start()
	local player = Players.LocalPlayer
	RunService:BindToRenderStep("AbdurCameraGuard", Enum.RenderPriority.Camera.Value + 3, function()
		local camera = workspace.CurrentCamera
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not camera or not character or not humanoid or humanoid.Health <= 0 then
			return
		end
		if camera.CameraType ~= Enum.CameraType.Custom or camera.CameraSubject ~= humanoid then
			return
		end
		local from = camera.Focus.Position
		local offset = camera.CFrame.Position - from
		if offset.Magnitude < 1.5 then
			return -- first person
		end
		local ignore: { Instance } = { character }
		local seat = humanoid.SeatPart
		local car = seat and seat:FindFirstAncestorOfClass("Model")
		if car then
			table.insert(ignore, car)
		end
		local room = reach(from, offset, ignore)
		if room < offset.Magnitude - 0.05 then
			camera.CFrame = camera.CFrame.Rotation + (from + offset.Unit * math.max(room, 0.6))
		end
	end)
end

return CameraGuard
