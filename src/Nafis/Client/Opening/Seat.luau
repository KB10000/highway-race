--!strict
-- Puts the film's driver in any car. The opening is shot in the Zed, whose rig says where everything
-- in the cabin is (Shared/Rigs/NissonZed). When somebody replays it in a car of their own without a
-- rig, the whole set (actor, hands, camera places) is moved so that the Zed's eye point lies on that
-- car's own (Shared/DriverEyes). Built on this client only, taken away afterwards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Nafis = ReplicatedStorage:WaitForChild("Nafis")
local CarBuilder = require(Nafis:WaitForChild("CarBuilder"))
local DriverEyes = require(Nafis:WaitForChild("DriverEyes"))
local Rigs = require(Nafis:WaitForChild("Rigs"))

local Seat = {}

-- The two cars whose eyes are written down in Client/CarCamera, from the middle of the chassis.
local FROM_BODY: { [string]: Vector3 } = { AvdiRS3 = Vector3.new(-1.376, 2.37, 0.8), MercK63Coupe = Vector3.new(-1.48, 3.34, 1) }

-- Where the driver's eyes are, facing the way the car does.
local function eyeOf(car: Model, body: BasePart): CFrame
	local own = DriverEyes.Get(car)
	if own then
		return body.CFrame.Rotation + own
	end
	local mount = FROM_BODY[tostring(car:GetAttribute("VehicleId"))]
	if mount then
		return body.CFrame * CFrame.new(mount)
	end
	-- No cabin of its own: over the seat, a little under the roof.
	local seat = car:FindFirstChildOfClass("VehicleSeat")
	local roof = car:FindFirstChild("Roof") or car:FindFirstChild("Glass")
	local at = if seat then body.CFrame:PointToObjectSpace(seat.Position) else Vector3.new(-1.4, 0, 0)
	local top = if roof and roof:IsA("BasePart") then body.CFrame:PointToObjectSpace(roof.Position).Y + roof.Size.Y / 2 else 3.6
	return body.CFrame * CFrame.new(at.X, top - 1, at.Z - 0.2)
end

-- Returns the rig to give the actor, the place all cabin coordinates are measured from, and the undo.
function Seat.Fit(car: Model, body: BasePart): (any, BasePart, () -> ())
	local zed = Rigs.Load("NissonZed")
	local origin = body.CFrame:ToObjectSpace(eyeOf(car, body) * CFrame.new(-zed.Cockpit.Eye))
	local folder = Instance.new("Folder")
	folder.Name = "RigLocal"
	local function carrier(name: string, at: Vector3): Part
		local part = Instance.new("Part")
		part.Name, part.Size, part.Transparency = "Rig" .. name, Vector3.one * 0.2, 1
		part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
		part.CFrame = body.CFrame * origin * CFrame.new(at)
		local joint = Instance.new("Weld")
		joint.Name, joint.Part0, joint.Part1, joint.C0, joint.Parent = "RigJoint", body, part, origin * CFrame.new(at), part
		part.Parent = folder
		return part
	end
	local frame = carrier("Frame", Vector3.zero)
	carrier("SteeringWheel", zed.Pivots.SteeringWheel.At)
	-- The film presses a nitro button: this car borrows the Zed's for the evening.
	local skin = CarBuilder.FindSkin({ "Vehicles", "NissonZed" })
	local shell = skin and skin:FindFirstChild(zed.Anchor.Part)
	if skin and shell and shell:IsA("BasePart") then
		for _, name in { "NitroButton", "NitroBezel" } do
			local source = skin:FindFirstChild(name, true)
			if source and source:IsA("BasePart") then
				local copy = source:Clone()
				local at = (shell.CFrame * CFrame.new(-zed.Anchor.At)):ToObjectSpace(source.CFrame)
				copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.Massless = false, false, false, false, true
				copy.CFrame = body.CFrame * origin * at
				local joint = Instance.new("Weld")
				joint.Part0, joint.Part1, joint.C0, joint.Parent = body, copy, origin * at, copy
				copy.Parent = folder
			end
		end
	end
	folder.Parent = car
	local driver = table.clone(zed.Driver)
	driver.Glass, driver.Shell = { "Glass" }, { "Body", "Roof", "Trim", "Interior", "InteriorTrim", "InteriorDetail" }
	return { Driver = driver, Pivots = zed.Pivots }, frame, function()
		folder:Destroy()
	end
end

return Seat
