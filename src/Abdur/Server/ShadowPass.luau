--!strict
-- Performance pass (2026-11-20): once the map is built (Workspace.Abdur "DistrictsReady"),
-- walk the world once and stop small or glowing props casting shadows. A shadow from a
-- 3-stud bin, a lamp lens or a window pane is invisible at driving speed but every caster
-- costs the shadow map each frame. Studio count before this pass: 71k of 100k parts in the
-- saved place cast shadows, 7.3k of them small props.
--
-- Rule (ShadowPass.ShouldDrop, unit-tested): anchored parts only (never cars or people),
-- and drop it when the part is small (longest side < 5), Neon, mostly see-through, or a
-- thin non-colliding trim strip.

local ShadowPass = {}

local SMALL = 5 -- studs: longest side under this
local THIN = 0.4 -- studs: thinnest side at or under this (trim, window panes, decals on blocks)
local CHUNK = 3000 -- parts checked per frame

export type PartInfo = {
	anchored: boolean,
	castShadow: boolean,
	size: Vector3,
	neon: boolean,
	transparency: number,
	canCollide: boolean,
}

function ShadowPass.ShouldDrop(p: PartInfo): boolean
	if not p.anchored or not p.castShadow then
		return false
	end
	local size = p.size
	local longest = math.max(size.X, size.Y, size.Z)
	local thinnest = math.min(size.X, size.Y, size.Z)
	return longest < SMALL or p.neon or p.transparency >= 0.7 or (thinnest <= THIN and not p.canCollide)
end

local function run()
	local t0 = os.clock()
	local checked, dropped = 0, 0
	local list = workspace:GetDescendants()
	for i, d in list do
		if d:IsA("BasePart") and d.CastShadow and d.Anchored then
			checked += 1
			if
				ShadowPass.ShouldDrop({
					anchored = true,
					castShadow = true,
					size = d.Size,
					neon = d.Material == Enum.Material.Neon,
					transparency = d.Transparency,
					canCollide = d.CanCollide,
				})
			then
				d.CastShadow = false
				dropped += 1
			end
		end
		if i % CHUNK == 0 then
			task.wait()
		end
	end
	print(
		`[ShadowPass] {#list} instances, {checked} shadow casters checked, {dropped} turned off in {math.floor(
			(os.clock() - t0) * 10
		) / 10} s`
	)
end

function ShadowPass.Start()
	task.spawn(function()
		local abdur = workspace:WaitForChild("Abdur", 120)
		if abdur and not abdur:GetAttribute("DistrictsReady") then
			abdur:GetAttributeChangedSignal("DistrictsReady"):Wait()
		end
		run()
	end)
end

return ShadowPass
