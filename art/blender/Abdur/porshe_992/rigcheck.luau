local fs, r = require("@lune/fs"), require("@lune/roblox")
local function run(src) local f = require("@lune/luau").load(src, { environment = { Vector3 = r.Vector3, Vector2 = r.Vector2, Color3 = r.Color3, CFrame = r.CFrame } }) return f() end
local M, Z = run(fs.readFile("rig_scripts/Porshe991.luau")), run(fs.readFile("../ELANTRA_work/rigref/NissonZed.luau"))
local have, used = { ClusterDisplay = true, CentreScreen = true }, {}
for n in fs.readFile("finalrig.log"):gmatch("BOX (%S+)") do have[n] = true end
local function use(n, why) used[n] = true if not have[n] then print("MISSING mesh", n, why) end end
for g, l in M.Groups do if not (M.Pivots["Hinge_" .. g] or M.Pivots[g]) then print("NO PIVOT", g) end for _, n in l do use(n, g) end end
for c, w in M.Wheels do for _, l in w do for _, n in l do use(n, c) end end end
for k, l in M.Looks do for _, n in l do use(n, k) end end
for k, l in M.Lamps do for _, n in l.Parts do use(n, k) end end
for _, l in M.MirrorParts do for _, n in l do use(n, "mirror") end end
for _, n in M.Driver.Glass do use(n, "dglass") end for _, n in M.Driver.Shell do use(n, "dshell") end for _, n in M.Cockpit.Strips do use(n, "strip") end
local function keys(a, b, path) for k, v in a do if type(k) == "string" and b[k] == nil then print("Zed has, Porshe991 not:", path .. k) elseif type(v) == "table" and type(k) == "string" and type(b[k]) == "table" and path ~= "Groups." then keys(v, b[k], path .. k .. ".") end end end
keys(Z, M, "")
local s = {} for n in have do if not used[n] then table.insert(s, n) end end table.sort(s) print("static:", table.concat(s, " "))
