--!strict
-- Map dock: where the minimap (Nafis's Client/MapGui), the police lane radar and the trap
-- warning chips (Abdur's Client/PoliceRadar) sit, so they line up as one tidy cluster and
-- never cover each other or the other HUD (Abdur 2026-11-24: "organised neatly at the side",
-- "make sure they are not overlapping").
--   Desktop: bottom-left. Map, then the slim radar to its right, then the chips stacked
--     downwards from the map's top edge.
--   Touch: top-left under the Roblox top bar (the thumbstick owns the bottom-left). Same row;
--     portrait phones put the chips under the map.
-- All numbers are pixels in the ScreenGui area BELOW the top bar (IgnoreGuiInset = false);
-- a ScreenGui that ignores the inset adds it to y. Mirrored in Dev/tests/HudLayout.spec.luau
-- (which calls Layout directly), so keep the two in step.
-- Also builds the shared trap icons, so the chips and the minimap use one look.

local HudDock = {}

export type Box = { x: number, y: number, w: number, h: number }
export type Dock = {
	map: Box, -- outer box of the minimap, frame included (square)
	radar: Box,
	chips: Box, -- first chip; the next ones go chipGap lower
	chipGap: number,
	maxChips: number,
	compactChips: boolean, -- icon + distance + arrow only (no word)
}

-- (Lune specs have no Color3: they only use Layout, so the colours are skipped there.)
local rgb = if Color3
	then Color3.fromRGB
	else function(_r: number, _g: number, _b: number): any
		return nil
	end
HudDock.Colors = {
	Glass = rgb(14, 16, 22),
	Edge = rgb(255, 255, 255),
	Text = rgb(245, 245, 245),
	Spikes = rgb(255, 196, 40),
	Roadblock = rgb(255, 72, 72),
	Missile = rgb(255, 40, 32),
	Police1 = rgb(255, 50, 60),
	Police2 = rgb(60, 120, 255),
}

local function clamp(v: number, lo: number, hi: number): number
	return math.max(lo, math.min(hi, v))
end

-- Bottom of Abdur's score panel + megaphone subtitle row (Client/Hud, Client/Megaphone):
-- touch chips start below it so they never sit under the subtitle on tall tablets.
local function topHudBottom(h: number): number
	local score = clamp(0.2 * h, 90, 190)
	return -50 + score + 2 + 26 + 4
end

function HudDock.Layout(w: number, h: number, compact: boolean): Dock
	if not compact then
		local margin = 20
		local size = clamp(h * 0.27, 150, 220)
		local map = { x = margin, y = h - margin - size, w = size, h = size }
		local radarW = clamp(size * 0.16, 26, 34)
		local radar = { x = map.x + size + 10, y = map.y, w = radarW, h = size }
		local chips = { x = radar.x + radarW + 10, y = map.y, w = 164, h = 30 }
		return { map = map, radar = radar, chips = chips, chipGap = 6, maxChips = 3, compactChips = false }
	end
	local narrow = w < 500 -- portrait phone
	local margin = 12
	local size = if narrow then clamp(w * 0.21, 76, 84) else clamp(math.min(w, h) * 0.3, 90, 170)
	local top = if narrow then 104 else 76 -- under the tutorial coach / the subtitle row
	local map = { x = margin, y = top, w = size, h = size }
	local radarW = clamp(size * 0.2, 20, 30)
	local radar = { x = map.x + size + 8, y = top, w = radarW, h = size }
	local chips = if narrow
		then { x = margin, y = top + size + 8, w = size + 8 + radarW, h = 26 }
		else { x = radar.x + radarW + 6, y = math.max(top, topHudBottom(h)), w = 70, h = 26 }
	return { map = map, radar = radar, chips = chips, chipGap = 4, maxChips = 3, compactChips = true }
end

-- The badge colour for a trap kind ("Spikes", "Roadblock", "Missile").
function HudDock.TrapColor(kind: string): Color3
	return if kind == "Spikes"
		then HudDock.Colors.Spikes
		elseif kind == "Laser" then rgb(116,236,255)
		elseif kind == "Missile" then HudDock.Colors.Missile
		else HudDock.Colors.Roadblock
end

-- A square trap badge: amber with spike teeth, red with a white barrier bar, or (incoming
-- missile) a red circle like the one on the road.
function HudDock.TrapIcon(kind: string, size: number): Frame
	local icon = Instance.new("Frame")
	icon.Name = "TrapIcon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Size = UDim2.fromOffset(size, size)
	icon.BorderSizePixel = 0
	icon.BackgroundColor3 = HudDock.TrapColor(kind)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = if kind == "Missile" then UDim.new(0.5, 0) else UDim.new(0.28, 0)
	corner.Parent = icon
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = math.max(1, size / 14)
	stroke.Transparency = 0.15
	stroke.Parent = icon
	if kind == "Spikes" then
		local teeth = Instance.new("TextLabel")
		teeth.Name = "Teeth"
		teeth.BackgroundTransparency = 1
		teeth.AnchorPoint = Vector2.new(0.5, 0.5)
		teeth.Position = UDim2.fromScale(0.5, 0.5)
		teeth.Size = UDim2.fromScale(0.84, 0.62)
		teeth.Font = Enum.Font.GothamBlack
		teeth.Text = "▲▲▲"
		teeth.TextScaled = true -- a fixed size drew the teeth as dots (play-test 2026-11-25)
		teeth.TextColor3 = Color3.fromRGB(30, 24, 8)
		teeth.ZIndex = icon.ZIndex + 1
		teeth.Parent = icon
	elseif kind == "Missile" or kind=="Laser" then
		-- A plain red circle, like the one on the road (a dark centre so it reads as a ring).
		local hole = Instance.new("Frame")
		hole.Name = "Hole"
		hole.AnchorPoint = Vector2.new(0.5, 0.5)
		hole.Position = UDim2.fromScale(0.5, 0.5)
		hole.Size = UDim2.fromScale(0.42, 0.42)
		hole.BorderSizePixel = 0
		hole.BackgroundColor3 = Color3.fromRGB(70, 8, 6)
		hole.ZIndex = icon.ZIndex + 1
		local holeCorner = Instance.new("UICorner")
		holeCorner.CornerRadius = UDim.new(0.5, 0)
		holeCorner.Parent = hole
		hole.Parent = icon
	else
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.fromScale(0.66, 0.22)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.ZIndex = icon.ZIndex + 1
		bar.Parent = icon
	end
	return icon
end

-- Raises every descendant's ZIndex with the icon (Sibling layering keeps them on top anyway,
-- but Global ScreenGuis need it).
function HudDock.SetIconZ(icon: GuiObject, z: number)
	icon.ZIndex = z
	for _, child in icon:GetChildren() do
		if child:IsA("GuiObject") then
			child.ZIndex = z + 1
		end
	end
end

return HudDock
