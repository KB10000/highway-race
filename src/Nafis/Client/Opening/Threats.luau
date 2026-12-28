--!strict
-- Temporary pursuit objects live only in the replay world.
local Threats={}
function Threats.start(ctx:any,P:any)
 local world,where=ctx.world,ctx.where
 local strip:any=nil
 local tank:any=nil
 local nextSpike,nextTank=0,0
 local mark:any=nil
 local function part(cf:CFrame,size:Vector3,color:Color3,parent:Instance)
  local p=Instance.new("Part")
  p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery=true,false,false,false
  p.Material=Enum.Material.Neon
  p.Size,p.Color,p.CFrame,p.Parent=size,color,cf,parent
  return p
 end
 local function clear()
  if strip then strip.model:Destroy() strip=nil end
  if tank then if tank.car.live then world:Remove(tank.car) end tank=nil end
  if mark then mark:Destroy() mark=nil end
 end
 ctx.undo(clear)
 local function step(t:number,dt:number,stars:number,block:number)
  local s=where.s
  if strip then
   if s>=strip.s then
    local hit=math.abs(where.x-strip.x)<strip.half+2.7 and s-strip.s<80
    strip.model:Destroy()
    strip=nil
    if hit then return "spikes" end
   end
  elseif stars>=P.SpikeFromStars and t>=nextSpike then
   local at=s+P.SpikeAhead
   if world:Open(at) and math.abs(at-block)>430 and at<world.marks.plaza-2000 then
    local lanes=world:Lanes(at)
    local n=math.min(P.SpikeMaxLanes,#lanes-1)
    local i=if where.x>0 then #lanes-n+1 else 1
    local x=(lanes[i]+lanes[i+n-1])/2
    local m=Instance.new("Model")
    m.Name="SpikeStrip"
    m.Parent=world.folder
    local half=n*6.6
    strip={model=m,s=at,x=x,half=half}
    part(world:At(at,x,.13),Vector3.new(half*2,.22,1.3),Color3.fromRGB(28,28,32),m)
    for j=-math.floor(half),math.floor(half) do
     part(world:At(at,x+j,.47)*CFrame.Angles(.6,0,0),Vector3.new(.16,.8,.22),Color3.fromRGB(255,90,60),m)
    end
    ctx.screen:Call(if x>0 then "SPIKES   ◀   KEEP LEFT" else "KEEP RIGHT   ▶   SPIKES",Color3.fromRGB(255,132,60))
    nextSpike=t+P.SpikeInterval
   end
  end
  if tank and (not tank.car.live or not table.find(world.cars,tank.car)) then
   if mark then mark:Destroy() mark=nil end
   tank=nil
  end
  if stars>=P.TankFromStars and not tank and t>=nextTank then
   local c=world:Add("ArmyTank",s-155,0,110)
   if c then tank={car=c,fire=t+P.TankFirstShotDelay} end
   nextTank=t+P.TankInterval
  end
  if tank then
   local c=tank.car
   local speed=math.clamp(ctx.body.AssemblyLinearVelocity.Magnitude+(s-c.s-P.TankFollow)*1.5,0,P.TankMaxSpeed)
   c.v+=math.clamp(speed-c.v,-P.TankAccel*dt,P.TankAccel*dt)
   world:Set(c,math.min(s-38,c.s+c.v*dt),c.x+(where.x-c.x)*math.min(dt*.75,1),c.v)
   if t>=tank.fire and s-c.s<P.TankRange and not mark then
    tank.target=s+math.clamp(ctx.body.AssemblyLinearVelocity.Magnitude,90,260)
    tank.x=where.x
    mark=part(world:At(tank.target,tank.x,.16),Vector3.new(12,.16,18),Color3.fromRGB(255,65,22),world.folder)
    mark.Transparency=.42
    tank.due=t+1
    ctx.screen:Call("INCOMING",Color3.fromRGB(255,92,40))
   elseif mark and t>=tank.due then
    local e=Instance.new("Explosion")
    e.BlastPressure,e.BlastRadius,e.DestroyJointRadiusPercent=0,0,0
    e.Position,e.Parent=mark.Position,workspace
    mark:Destroy() mark=nil
    ctx.score:Hit("impact",.7)
    if math.abs(s-tank.target)<22 and math.abs(where.x-tank.x)<8 then ctx.hook.onHit(45) end
    tank.fire=t+Random.new():NextNumber(P.TankFireInterval[1],P.TankFireInterval[2])
   end
  end
  return nil
 end
 return step,clear
end
return Threats