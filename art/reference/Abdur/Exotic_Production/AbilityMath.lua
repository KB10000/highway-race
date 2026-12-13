-- Roblox Luau helper module. This is an integration scaffold, not a complete vehicle controller.
local M = {}
function M.finite(n)
 return typeof(n)=="number" and n==n and math.abs(n)<math.huge
end
function M.validVector(v)
 return typeof(v)=="Vector3" and M.finite(v.X) and M.finite(v.Y) and M.finite(v.Z)
end
function M.clampMagnitude(v, limit)
 assert(M.validVector(v) and M.finite(limit) and limit>=0)
 local m=v.Magnitude
 if m>limit and m>0 then return v*(limit/m) end
 return v
end
function M.approach(v, target, rate, dt)
 return v+math.clamp(target-v,-rate*dt,rate*dt)
end
function M.flatHeading(cf)
 local h=Vector3.new(cf.LookVector.X,0,cf.LookVector.Z)
 return h.Magnitude>0.001 and h.Unit or Vector3.new(0,0,-1)
end
-- Force to achieve desired acceleration while compensating actual Workspace.Gravity.
-- Use ONLY on an assembly whose ground propulsion/suspension is disabled as appropriate.
-- Do not apply both this force and LinearVelocity propulsion at the same time.
function M.flightForce(mass, gravity, current, goal, tau, maxNetAccel)
 assert(M.finite(mass) and mass>0 and M.finite(gravity) and gravity>=0 and tau>0)
 local a=M.clampMagnitude((goal-current)/tau,maxNetAccel)
 return (a+Vector3.new(0,gravity,0))*mass
end
function M.flightTarget(heading, throttle, climb, cfg)
 local flat=Vector3.new(heading.X,0,heading.Z)
 if flat.Magnitude<0.001 then flat=Vector3.new(0,0,-1) else flat=flat.Unit end
 local vertical=math.clamp(climb,-1,1)*(climb>=0 and cfg.climb or cfg.descent)
 return flat*(math.clamp(throttle,0,1)*cfg.flight)+Vector3.new(0,vertical,0)
end
-- Heat changes only for server-accepted shots. A rejected shot changes nothing.
function M.tryHeat(heat, locked, cost, maxHeat)
 if locked or heat+cost>maxHeat then return heat,true,false end
 local nextHeat=heat+cost
 return nextHeat,nextHeat>=maxHeat,true
end
function M.cool(heat, locked, dt, cfg)
 heat=math.max(0,heat-cfg.coolRate*dt)
 if heat<=cfg.overheatRelease then locked=false end
 return heat,locked
end
-- Partition a bounded movement query. Callback must perform authoritative full-hull
-- sweeps, initial/final overlap and zone checks; no callback means no movement.
-- If a step blocks, caller must retain last certified pose and stop/exit safely.
function M.sweepSteps(delta, maxStep, maxSteps, allowed)
 assert(M.validVector(delta) and maxStep>0 and maxSteps>=1 and type(allowed)=="function")
 local distance=delta.Magnitude
 local n=math.max(1,math.ceil(distance/maxStep))
 if n>maxSteps then return Vector3.zero,false,"budget" end
 local step=delta/n
 local traveled=Vector3.zero
 for i=1,n do
  if not allowed(traveled,step) then return traveled,false,"blocked" end
  traveled+=step
 end
 return traveled,true,"ok"
end
-- Ring buffer: server supplies samples after verifying position, route and state.
function M.pushHistory(history,sample,now,maxAge,maxCount)
 table.insert(history,sample)
 while #history>maxCount or (#history>0 and now-history[1].t>maxAge) do table.remove(history,1) end
end
-- Oldest safe sample near the requested age, never accepts a client position.
-- Verify live overlap/ground/zone/current eligibility at commit, not just at record time.
function M.rewindCandidate(history, now, age, currentPos, maxDistance, epoch, isSafe)
 for _,s in ipairs(history) do
  local a=now-s.t
  if a>=0 and math.abs(a-age)<=0.25 and s.epoch==epoch and (s.cf.Position-currentPos).Magnitude<=maxDistance and isSafe(s) then
   return s
  end
 end
 return nil
end
return M
