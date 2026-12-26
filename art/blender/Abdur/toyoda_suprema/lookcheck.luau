local fs=require("@lune/fs") local s=fs.readFile("rig_scripts/replace_suprema_rig.luau")
local a=string.find(s,"local P = {",1,true) local b=string.find(s,'local new = Instance',1,true)
local src="local M=setmetatable({},{__index=function(_,k) return k end}) local R=function(...) return {...} end\n"..string.sub(s,a,b-1).."\nreturn P,LOOK"
local P,LOOK=require("@lune/luau").load(src)()
local n=0
for l in string.gmatch(fs.readFile("finalrig.log"),"BOX (%S+) tris") do n+=1 local base=string.match(l,"^(%a+%d?)_([FR]?[LR])$") or l if not P[LOOK[base] or base] then print("NO LOOK",l) end end
print("meshes",n)
