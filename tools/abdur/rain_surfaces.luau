-- Measures the top of every car for the rain drops and writes Shared/RainSurfaces.
-- Run in Studio's Edit mode (command bar), after a car's shape changed. Takes a few minutes for all
-- cars; put names in ONLY to measure just those (the others keep their data).
-- Casts a grid of rays from above on the real triangles (EditableMesh), not on collision shapes.
local AssetService = game:GetService("AssetService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local ONLY: { string } = {}
local STEP, UNIT = 0.4, 0.002 -- the same as in RainSurfaces
local SKIP = { Shadow = true, Interior = true, Seats = true }

local function char(v)
	local c = v + 35
	return string.char(if c >= 92 then c + 1 else c) -- no quotes, no backslash
end

local function measure(model)
	local body = model:FindFirstChild("Body", true)
	if not body then
		return nil
	end
	local size = body.Size
	local parts, top = {}, size.Y / 2
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and d.Transparency < 0.95 and not SKIP[d.Name] and d.Size.X * d.Size.Z > 0.4 then
			local cf = body.CFrame:ToObjectSpace(d.CFrame)
			local r, u, l, h = cf.RightVector, cf.UpVector, cf.LookVector, d.Size / 2
			local reach = Vector3.new(
				math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
				math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
				math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
			)
			table.insert(parts, { part = d, cf = cf, lo = cf.Position - reach, hi = cf.Position + reach })
			top = math.max(top, cf.Position.Y + reach.Y)
		end
	end
	local floor = size.Y * -0.2
	local nx, nz = size.X // STEP, size.Z // STEP
	local x0, z0 = -nx * STEP / 2, -nz * STEP / 2
	local height, glass, middle = {}, {}, {}
	for _, p in parts do
		if p.hi.Y <= floor then
			continue
		end
		local ok, mesh = pcall(AssetService.CreateEditableMeshAsync, AssetService, p.part.MeshContent)
		if not ok or not mesh then
			continue
		end
		local scale = p.part.MeshSize / p.part.Size
		local isGlass = string.find(p.part.Name, "Glass") ~= nil or string.find(p.part.Name, "Lens") ~= nil
		local down = p.cf:VectorToObjectSpace(Vector3.new(0, -20, 0)) * scale
		local function ray(x, z)
			if x < p.lo.X or x > p.hi.X or z < p.lo.Z or z > p.hi.Z then
				return nil
			end
			local hit, at = mesh:RaycastLocal(p.cf:PointToObjectSpace(Vector3.new(x, top + 0.5, z)) * scale, down)
			return if hit then p.cf:PointToWorldSpace(at / scale).Y else nil
		end
		for iz = 0, nz do
			for ix = 0, nx do
				local i = iz * (nx + 1) + ix
				local y = ray(x0 + ix * STEP, z0 + iz * STEP)
				if y and y > (height[i] or -math.huge) then
					height[i], glass[i] = y, isGlass
				end
				local m = ray(x0 + (ix + 0.5) * STEP, z0 + (iz + 0.5) * STEP)
				if m and m > (middle[i] or -math.huge) then
					middle[i] = m
				end
			end
		end
		mesh:Destroy()
		task.wait()
	end
	local h, c = {}, {}
	for i = 0, (nx + 1) * (nz + 1) - 1 do
		local y = height[i]
		local v = if y then math.clamp(math.round((y + size.Y / 2) / UNIT), 0, 8099) else 0
		table.insert(h, char(v // 90) .. char(v % 90))
	end
	for iz = 0, nz - 1 do
		for ix = 0, nx - 1 do
			local i = iz * (nx + 1) + ix
			local k = { i, i + 1, i + nx + 1, i + nx + 2 }
			local a, b, d, e, m = height[k[1]], height[k[2]], height[k[3]], height[k[4]], middle[i]
			local kind = "."
			-- smooth enough that a drop between the corners sits on the surface
			if a and b and d and e and m then
				local low, high = math.min(a, b, d, e), math.max(a, b, d, e)
				if low > floor and high - low < STEP * 1.1 and math.abs((a + b + d + e) / 4 - m) < 0.02 then
					kind = if glass[k[1]] and glass[k[2]] and glass[k[3]] and glass[k[4]] then "g" else "p"
				end
			end
			table.insert(c, kind)
		end
	end
	return string.format(
		'\t%s = {\n\t\tnx = %d,\n\t\tnz = %d,\n\t\tsize = Vector3.new(%.3f, %.3f, %.3f),\n\t\th = "%s",\n\t\tc = "%s",\n\t},\n',
		model.Name,
		nx,
		nz,
		size.X,
		size.Y,
		size.Z,
		table.concat(h),
		table.concat(c)
	)
end

local module = game:GetService("ReplicatedStorage").Abdur.RainSurfaces
local source = module.Source
local first = "local CARS: { [string]: Row } = {\n"
local from = select(2, string.find(source, first, 1, true)) + 1
local to = string.find(source, "\n}\n", from, true)
local rows = {}
for row in string.gmatch(string.sub(source, from, to), "\t[%w_]+ = {\n.-\n\t},\n") do
	rows[string.match(row, "[%w_]+")] = row
end
for _, model in game:GetService("ReplicatedStorage").Assets.Nafis.Vehicles:GetChildren() do
	if #ONLY == 0 or table.find(ONLY, model.Name) then
		rows[model.Name] = measure(model) or rows[model.Name]
		print("[RainSurfaces] measured", model.Name)
	end
end
local names = {}
for name in rows do
	table.insert(names, name)
end
table.sort(names)
local out = {}
for _, name in names do
	table.insert(out, rows[name])
end
local new = string.sub(source, 1, from - 1) .. table.concat(out) .. string.sub(source, to + 1)
ScriptEditorService:UpdateSourceAsync(module, function()
	return new
end)
