--!strict
-- Stage the seven V5 candidate cars in a LOCAL test place without uploading any asset (Abdur, 2026-12-10).
-- Never run this in the live place. Steps:
--   1. blender-launcher.exe -b --factory-startup --python art/blender/Abdur/dump_v5_stage_json.py
--      (writes art/export/Abdur/V5/_stage_json/<Id>/<Part>.json: LOD0, glass split, 4 studs/m, Roblox axes)
--   2. powershell -File art/roblox/Abdur/ServeV5Stage.ps1   (127.0.0.1:8765, read-only; GET /quit stops it)
--   3. Open a local .rbxlx in Studio and run this in its command bar.
-- Builds each part as an EditableMesh -> MeshPart (in memory only, so nothing persists if saved),
-- styled with the same table as InstallRealCars.luau. Cars sit on Y = 0, nose toward -Z, 12 studs apart.
local HttpService = game:GetService("HttpService")
local AssetService = game:GetService("AssetService")
local URL = "http://127.0.0.1:8765/"

local PAINT = { TLS = Color3.fromRGB(230, 230, 232), CivixR = Color3.fromRGB(226, 228, 230), MercC3 = Color3.fromRGB(168, 171, 176),
	AvdiS5 = Color3.fromRGB(14, 30, 86), BmvM44 = Color3.fromRGB(16, 26, 62), KamriTRS = Color3.fromRGB(230, 230, 232), ElantisN = Color3.fromRGB(141, 143, 148) }
local RIMS = { TLS = Color3.fromRGB(60, 62, 66), CivixR = Color3.fromRGB(14, 14, 16), MercC3 = Color3.fromRGB(158, 160, 168),
	AvdiS5 = Color3.fromRGB(140, 143, 153), BmvM44 = Color3.fromRGB(40, 41, 44), KamriTRS = Color3.fromRGB(12, 12, 14), ElantisN = Color3.fromRGB(16, 16, 18) }
local CALIPERS = { MercC3 = Color3.fromRGB(82, 82, 88), BmvM44 = Color3.fromRGB(14, 58, 190) }
local RED_ACCENTS = { CivixR = true, KamriTRS = true, ElantisN = true }
local RED, BLACK = Color3.fromRGB(196, 12, 16), Color3.fromRGB(18, 18, 20)
local GLOSS = { Body = 0.12, Mirrors = 0.12, Chrome = 0.35, Rims = 0.15, Trim = 0.05, Spoiler = 0.08, RearGlass = 0.15, Screens = 0.3, Glass = 0.15 }
local M = Enum.Material

local function style(id: string, name: string): { any }?
	local t: { [string]: { any } } = {
		Body = { PAINT[id], M.SmoothPlastic }, Mirrors = { PAINT[id], M.SmoothPlastic },
		Glass = { Color3.fromRGB(25, 35, 45), M.Glass, 0.2 }, -- CarBuilder's value (Nafis)
		RearGlass = { Color3.fromRGB(25, 35, 45), M.Glass, 0.5 },
		Trim = { BLACK, M.SmoothPlastic }, Chrome = { Color3.fromRGB(200, 202, 208), M.Metal },
		Accents = { if RED_ACCENTS[id] then RED else BLACK, M.SmoothPlastic }, GrilleMesh = { Color3.fromRGB(32, 32, 34), M.Metal },
		Headlights = { Color3.fromRGB(255, 250, 240), M.Neon }, Taillights = { Color3.fromRGB(200, 12, 12), M.Neon },
		Wheels = { Color3.fromRGB(22, 22, 24), M.SmoothPlastic }, Rims = { RIMS[id], M.Metal }, Brakes = { Color3.fromRGB(92, 92, 98), M.Metal },
		Calipers = { CALIPERS[id] or RED, M.SmoothPlastic }, Interior = { Color3.fromRGB(20, 20, 22), M.Fabric },
		InteriorTrim = { Color3.fromRGB(110, 112, 118), M.Metal }, Screens = { Color3.fromRGB(8, 10, 14), M.Glass },
		Spoiler = { Color3.fromRGB(14, 14, 16), M.SmoothPlastic },
	}
	return t[name]
end

-- EditableMesh-built MeshParts keep the mesh's own origin, so recentre the points on the part first.
local function buildMesh(d: any): (EditableMesh, Vector3)
	local lo, hi = Vector3.one * 1e9, -Vector3.one * 1e9
	local pts = {}
	for i = 1, #d.p, 3 do
		local v = Vector3.new(d.p[i], d.p[i + 1], d.p[i + 2])
		lo, hi = lo:Min(v), hi:Max(v)
		table.insert(pts, v)
	end
	local c = (lo + hi) / 2
	local em = AssetService:CreateEditableMesh()
	local vids, nids = {}, {}
	for _, v in pts do table.insert(vids, em:AddVertex(v - c)) end
	for i = 1, #d.n, 3 do table.insert(nids, em:AddNormal(Vector3.new(d.n[i], d.n[i + 1], d.n[i + 2]))) end
	local t = d.t
	for i = 1, #t, 6 do
		local f = em:AddTriangle(vids[t[i] + 1], vids[t[i + 2] + 1], vids[t[i + 4] + 1])
		if f then em:SetFaceNormals(f, { nids[t[i + 1] + 1], nids[t[i + 3] + 1], nids[t[i + 5] + 1] }) end
	end
	return em, c
end

local function stage(id: string, origin: CFrame, index: any): string
	local model = Instance.new("Model")
	model.Name = id .. "_V5"
	local bad = {}
	for _, info in index[id] do
		local d = HttpService:JSONDecode(HttpService:GetAsync(URL .. id .. "/" .. info.name .. ".json"))
		local em, c = buildMesh(d)
		local ok, mp = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(em))
		if ok then
			mp.Name, mp.Anchored, mp.CFrame = info.name, true, origin * CFrame.new(c)
			local s = style(id, info.name)
			if s then mp.Color, mp.Material, mp.Transparency = s[1], s[2], s[3] or 0 end
			mp.Reflectance = GLOSS[info.name] or 0
			mp.Parent = model
		else
			table.insert(bad, info.name .. ": " .. tostring(mp))
		end
		task.wait()
	end
	model:SetAttribute("RealSize", true)
	model:SetAttribute("StudsPerMetre", 4)
	model.Parent = workspace
	local cf, size = model:GetBoundingBox()
	return string.format("%s parts=%d W=%.2f H=%.2f L=%.2f bottom=%.2f %s", id, #model:GetChildren(), size.X, size.Y, size.Z,
		cf.Y - size.Y / 2, if #bad > 0 then "FAILED " .. table.concat(bad, "; ") else "")
end

local index = HttpService:JSONDecode(HttpService:GetAsync(URL .. "index.json"))
for i, id in { "ElantisN", "CivixR", "MercC3", "TLS", "BmvM44", "AvdiS5", "KamriTRS" } do
	print(stage(id, CFrame.new((i - 4) * 12, 0, 0), index))
end
