-- Avdi S5 Sportback visual wheel joints. Leaves the chassis, hitbox and server physics alone.
local Tags = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)
local active = {}
local playerCar = Contract.Tags.PlayerCar

local function release(car)
 local state = active[car]
 if not state then return end
 active[car] = nil
 state.added:Disconnect()
 for part,j in state.joints do
  if j.fixed.Parent and j.fixed.Part0 and j.fixed.Part1 then j.fixed.Enabled = true end
  j.weld:Destroy()
 end
end

local function attach(car)
 if active[car] or not car:IsA("Model") or car:GetAttribute("VehicleId") ~= "AvdiS5" then return end
 local state = {joints={}, spin=0}
 active[car] = state
 local function take(obj)
  if active[car] ~= state then return end
  -- Limit reflected light on this skin. The existing light controllers still toggle both lamps.
  if obj:IsA("PointLight") and obj.Parent and obj.Parent.Name=="Taillights" then
   if obj.Name=="BrakeGlow" then obj.Brightness=1.3 obj.Range=9
   elseif obj.Name=="NightTail" then obj.Brightness=.65 obj.Range=6.5 end
   return
  end
  local part = if obj:IsA("WeldConstraint") then obj.Parent else obj
  if not part or not part:IsA("MeshPart") or state.joints[part] then return end
  local corner = part:GetAttribute("S5Corner")
  local offset = part:GetAttribute("HubOffset")
  if not corner or not offset then return end
  local fixed = part:FindFirstChildOfClass("WeldConstraint")
  if not fixed or not fixed.Enabled or fixed.Part1 ~= part or not fixed.Part0 then return end
  local body = fixed.Part0
  local base = body.CFrame:ToObjectSpace(part.CFrame)
  local joint = Instance.new("Weld")
  joint.Name = "S5Wheel"
  joint.Part0 = body
  joint.Part1 = part
  joint.C0 = base
  joint.Parent = part
  fixed.Enabled = false
  state.body = body
  state.radius = part:GetAttribute("RollRadius")
  state.joints[part] = {fixed=fixed,weld=joint,front=corner:sub(1,1)=="F",roll=part:GetAttribute("WheelRoll"),
    hub=CFrame.new(base.Position+offset),rest=CFrame.new(-offset)*base.Rotation}
 end
 state.added = car.DescendantAdded:Connect(function(obj)
  if obj:IsA("MeshPart") or obj:IsA("WeldConstraint") or obj:IsA("PointLight") then task.defer(take,obj) end
 end)
 for _,p in car:GetDescendants() do take(p) end
end

Tags:GetInstanceAddedSignal(playerCar):Connect(attach)
Tags:GetInstanceRemovedSignal(playerCar):Connect(release)
for _,car in Tags:GetTagged(playerCar) do attach(car) end
RunService:BindToRenderStep("AvdiS5WheelMotion", Enum.RenderPriority.Camera.Value-2, function(dt)
 for car,state in active do
  local body = state.body
  if not body or not body.Parent then continue end
  local speed = body.CFrame.LookVector:Dot(body.AssemblyLinearVelocity)
  local input = car:GetAttribute("SteerInput")
  local yaw = if typeof(input)=="number" then -math.clamp(input,-1,1)*math.rad(24)
   elseif math.abs(speed)>2 then math.clamp(math.atan(body.AssemblyAngularVelocity.Y*11.224/speed),-math.rad(24),math.rad(24))
   else 0
  state.spin = (state.spin - speed*dt/state.radius) % (math.pi*2)
  local steer = CFrame.Angles(0,yaw,0)
  local roll = CFrame.Angles(state.spin,0,0)
  for part,j in state.joints do
   if part.Parent~=car or not j.weld.Parent then
    if j.fixed.Parent then j.fixed.Enabled=true end
    j.weld:Destroy()
    state.joints[part]=nil
   else
    j.weld.C0 = j.hub * (if j.front then steer else CFrame.identity) * (if j.roll then roll else CFrame.identity) * j.rest
   end
  end
 end
end)