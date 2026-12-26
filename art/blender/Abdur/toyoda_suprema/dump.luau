-- builds the room outside Roblox and writes every part, light and camera as JSON for a Blender preview
local fs,rb,serde,luau=require("@lune/fs"),require("@lune/roblox"),require("@lune/serde"),require("@lune/luau")
local ws=rb.Instance.new("Folder")
local tweens=0
local svc={TweenService={Create=function(_,item,info,goal) return {Play=function() tweens+=1 for k,v in goal do if not (item.Name=="Sweep") then item[k]=v end end end} end},UserInputService={TouchEnabled=false,KeyboardEnabled=true}}
local wsp=setmetatable({},{__index=function(_,k) if k=="ChildAdded" then return {Connect=function() return {Disconnect=function() end} end} end if k=="FindFirstChild" then return function(_,n) return ws:FindFirstChild(n) end end return nil end})
local env=setmetatable({game={GetService=function(_,n) return svc[n] end},workspace=ws,Enum=rb.Enum,UserSettings=function() error("x") end,
 task={spawn=function(f) f() end,wait=function() end},TweenInfo={new=function() return {} end},RaycastParams={new=function() return {} end}},{__index=function(_,k) return rb[k] or getfenv and nil end})
for _,k in {"Instance","CFrame","Vector3","Vector2","Color3","UDim2","Font","NumberSequence","NumberSequenceKeypoint","NumberRange","ColorSequence","ColorSequenceKeypoint"} do env[k]=rb[k] end
for _,k in {"math","string","table","pairs","ipairs","typeof","type","pcall","error","print","setmetatable","tostring"} do env[k]=getfenv and getfenv()[k] end
env.math,env.string,env.table,env.pcall,env.error,env.print=math,string,table,pcall,error,print
local src=fs.readFile("MenuShowroom.luau")
src=string.gsub(src,"table.insert%(connections, workspace.ChildAdded:Connect%(watch%)%)","")
src=string.gsub(src,"top.WorldPosition = [^\n]*",""); src=string.gsub(src,"foot.WorldPosition = [^\n]*","")
local M=luau.load(src,{environment=env,debugName="MenuShowroom"})()
M.Build(rb.Color3.fromRGB(255,120,30))
local out,n={},0
for _,d in ws:GetDescendants() do
 if d.ClassName=="Part" then n+=1
  local c={d.CFrame:GetComponents()}; local L=nil
  for _,l in d:GetChildren() do if l.ClassName=="SpotLight" or l.ClassName=="PointLight" then L={k=l.ClassName,b=l.Brightness,r=l.Range,c={l.Color.R,l.Color.G,l.Color.B},a=l.ClassName=="SpotLight" and l.Angle or 0} end end
  table.insert(out,{n=d.Name,c=c,s={d.Size.X,d.Size.Y,d.Size.Z},col={d.Color.R,d.Color.G,d.Color.B},t=d.Transparency,neon=d.Material==rb.Enum.Material.Neon,cyl=d.Shape==rb.Enum.PartType.Cylinder,light=L})
 end end
fs.writeFile("room.json",serde.encode("json",{parts=out,car={M.CarCFrame():GetComponents()}}))
local cnt={} for _,p in out do cnt[p.n]=(cnt[p.n] or 0)+1 end
print("parts",n,"tweens",tweens) for k,v in cnt do if v>8 then print(k,v) end end
