-- Lune layout check for Abdur's HUD at phone / tablet / desktop sizes. Run from the repo root:
--   lune run src/Abdur/Dev/tests/HudLayout.spec.luau
--
-- Mirrors the Position/Size/UISizeConstraint numbers used in src/Abdur/Client (keep in
-- sync when moving HUD pieces) and the touch controls we don't own:
--   Nafis's touch buttons (mail 2026-11-10 03:40): camera ~(-170,-150), AUTO (-170,-220),
--   UP (-95,-220), DN (-95,-150) from the bottom-right, ~70 px each.
--   Roblox thumbstick: bottom-left. Roblox jump button: bottom-right.
-- Screen sizes are the ScreenGui area (below the Roblox top bar), in pixels.

local HudDock = require("../../Shared/HudDock")

type Box = { name: string, x0: number, y0: number, x1: number, y1: number, touchOnly: boolean? }

local SCREENS = {
	{ name = "phone portrait 375", w = 375, h = 600, touch = true },
	{ name = "iPhone SE (landscape)", w = 667, h = 339, touch = true },
	{ name = "iPhone 14 (landscape)", w = 844, h = 354, touch = true },
	{ name = "small Android", w = 640, h = 324, touch = true },
	{ name = "iPad (landscape)", w = 1024, h = 732, touch = true },
	{ name = "desktop 1280x720", w = 1280, h = 684, touch = false },
	{ name = "desktop 1920x1080", w = 1920, h = 1044, touch = false },
}

local function clamp(v: number, lo: number, hi: number): number
	return math.max(lo, math.min(hi, v))
end

-- Box from anchor point, position (scale + offset) and a clamped scale size.
local function place(
	name: string,
	w: number,
	h: number,
	anchor: { number },
	pos: { number }, -- { xScale, xOffset, yScale, yOffset }
	size: { number }, -- { xScale, xOffset, yScale, yOffset }
	minSize: { number }?,
	maxSize: { number }?
): Box
	local sw = size[1] * w + size[2]
	local sh = size[3] * h + size[4]
	if minSize and maxSize then
		sw = clamp(sw, minSize[1], maxSize[1])
		sh = clamp(sh, minSize[2], maxSize[2])
	end
	local px = pos[1] * w + pos[2] - anchor[1] * sw
	local py = pos[3] * h + pos[4] - anchor[2] * sh
	return { name = name, x0 = px, y0 = py, x1 = px + sw, y1 = py + sh }
end

local function centred(name: string, cx: number, cy: number, size: number, touchOnly: boolean?): Box
	return {
		name = name,
		x0 = cx - size / 2,
		y0 = cy - size / 2,
		x1 = cx + size / 2,
		y1 = cy + size / 2,
		touchOnly = touchOnly,
	}
end

local function layout(w: number, h: number, compact: boolean): { Box }
	local narrow = w < 500 -- Hud.applyWidth: portrait phones
	local boxes: { Box } = {}
	local function add(box: Box)
		table.insert(boxes, box)
	end

	-- Hud.luau
	local score = place(
		"score+wanted",
		w,
		h,
		{ 0.5, 0 },
		{ 0.5, 0, 0, -50 }, -- Nafis 2026-11-10: up into the top-bar row
		{ 0.3, 0, 0.2, 0 },
		if narrow then { 160, 90 } else { 200, 90 },
		{ 420, 190 }
	)
	add(score)
	-- Client/Speedo.fit: one width for the whole gauge, 400 x 150 sheet. (The GUI area is a little
	-- lower than the viewport it measures: close enough.)
	local gaugeW = math.floor(clamp(if narrow then w * 0.44 else math.min(w * 0.28, h * 0.62, w - 484), 150, 440))
	local gaugeH = math.floor(gaugeW * 150 / 400)
	local bottom = h - (if narrow then 306 else 16) -- narrow: lifted above the touch controls
	local left = (w - gaugeW) / 2 + (if narrow then 24 else 0) -- narrow: clear of the trap chips
	add({ name = "speedometer", x0 = left, x1 = left + gaugeW, y0 = bottom - gaugeH, y1 = bottom })
	-- SLIPSTREAM tag above it; the cash pill to its right, or under it on a narrow screen.
	add({ name = "slipstream tag", x0 = left, x1 = left + gaugeW, y0 = bottom - gaugeH - 26, y1 = bottom - gaugeH - 4 })
	local pillW, pillH = gaugeW * 0.44, gaugeH * 0.33
	if narrow then
		add({ name = "cash pill", x0 = left + (gaugeW - pillW) / 2, x1 = left + (gaugeW + pillW) / 2, y0 = bottom + 4, y1 = bottom + 4 + pillH })
	else
		local x = left + gaugeW + 8
		add({ name = "cash pill", x0 = x, x1 = x + pillW, y0 = bottom - pillH, y1 = bottom })
	end

	-- Map dock (Shared/HudDock, used by Nafis's MapGui and PoliceRadar): minimap with its
	-- frame, the lane radar and up to three trap chips.
	local dock = HudDock.Layout(w, h, compact)
	local function dockBox(name: string, b: { x: number, y: number, w: number, h: number }): Box
		return { name = name, x0 = b.x, y0 = b.y, x1 = b.x + b.w, y1 = b.y + b.h }
	end
	add(dockBox("minimap", dock.map))
	add(dockBox("radar", dock.radar))
	local chips = dock.chips
	local chipsH = dock.maxChips * chips.h + (dock.maxChips - 1) * dock.chipGap
	add(dockBox("trap chips", { x = chips.x, y = chips.y, w = chips.w, h = chipsH }))

	do
		-- Megaphone.placeSubtitle: top centre right under the score panel on every device.
		local half = if compact then 0.23 else 0.21
		local height = if compact then 26 else 30
		add({
			name = "megaphone subtitle",
			x0 = w * (0.5 - half),
			x1 = w * (0.5 + half),
			y0 = score.y1 + 2,
			y1 = score.y1 + 2 + height,
		})
		-- Hud score popups: stacked right under the subtitle row (3 items, newest on top).
		local popupHalf = if compact then 0.12 else 0.21
		local itemHeight = if compact then 24 else 34
		local popupTop = score.y1 + 2 + height + 4
		add({
			name = "score popups",
			x0 = w * (0.5 - popupHalf),
			x1 = w * (0.5 + popupHalf),
			y0 = popupTop,
			y1 = popupTop + 3 * (itemHeight + 4),
		})
	end

	-- Client/Unstick "Stuck? Press R" hint (only while the car is stuck).
	if narrow then
		add(place("stuck hint", w, h, { 1, 0 }, { 1, -8, 0.26, 0 }, { 0, 110, 0, 40 }))
	elseif compact then
		add(place("stuck hint", w, h, { 0.5, 0.5 }, { 0.5, 0, 0.55, 0 }, { 0, 160, 0, 40 }))
	else
		add(place("stuck hint", w, h, { 0.5, 0.5 }, { 0.5, 0, 0.55, 0 }, { 0, 280, 0, 44 }))
	end

	-- Tutorial coach call-out (top-left, while the tutorial runs).
	if compact then
		add({ name = "coach", x0 = 12, y0 = 8, x1 = 12 + 0.25 * w - 16, y1 = 64 })
	else
		add({ name = "coach", x0 = 12, y0 = 8, x1 = 362, y1 = 104 })
	end

	-- Shared menu bar (UiKit.MenuButton): GARAGE, CAREER, TOP, SETTINGS, HOW TO
	if compact then
		-- One MENU button in the top-right corner; its drop-down list is a temporary overlay.
		add({ name = "MENU button", x0 = w - 8 - 92, y0 = 8, x1 = w - 8, y1 = 42 })
	end
	for i, name in { "GARAGE", "CAREER", "TOP", "SETTINGS", "HOW TO" } do
		if compact then
			continue
		else
			-- Column on the right edge from 34% height - 20: cells 112x40, 8 px gaps.
			local y0 = 0.34 * h - 20 + (i - 1) * 48
			add({ name = name .. " button", x0 = w - 12 - 112, y0 = y0, x1 = w - 12, y1 = y0 + 40 })
		end
	end

	-- Touch controls we don't own (only on touch devices)
	add(centred("Nafis camera btn", w - 95 + 35, h - 280 + 35, 70, true)) -- moved to the top row 2026-11-17
	add(centred("Nafis AUTO btn", w - 170, h - 220, 70, true))
	add(centred("Nafis UP btn", w - 95, h - 220, 70, true))
	add(centred("Nafis DN btn", w - 95, h - 150, 70, true))
	-- DRIFT touch button (mail 2026-11-10 14:36): top-left at UDim2(1, -245, 1, -150), ~70 px.
	add(centred("Nafis DRIFT btn", w - 240 + 35, h - 150 + 35, 70, true))
	-- Car physics pass 2026-11-17: HAND above DRIFT, NITRO in the old camera spot, camera + ability on the top row.
	add(centred("Nafis HAND btn", w - 240 + 35, h - 220 + 35, 70, true))
	add(centred("Nafis NITRO btn", w - 170, h - 150, 70, true)) -- the old camera spot
	add(centred("Abdur ability btn", w - 170 + 35, h - 280 + 35, 70, true))
	add({ name = "jump btn", x0 = w - 120, y0 = h - 120, x1 = w - 20, y1 = h - 20, touchOnly = true })
	add({
		name = "thumbstick",
		x0 = 0,
		y0 = h - math.min(h * 0.45, 230),
		x1 = math.min(w * 0.35, 260),
		y1 = h,
		touchOnly = true,
	})
	return boxes
end

local function overlaps(a: Box, b: Box): boolean
	return a.x0 < b.x1 and b.x0 < a.x1 and a.y0 < b.y1 and b.y0 < a.y1
end

-- The GUI area starts below the Roblox top bar, but the top-bar row itself (up to ~58 px
-- above it) is usable in the centre, where Nafis put the score panel.
local TOP_BAR = 58

local function onScreen(box: Box, w: number, h: number): boolean
	return box.x0 >= 0 and box.y0 >= -TOP_BAR and box.x1 <= w and box.y1 <= h
end

local problems = 0
for _, screen in SCREENS do
	local boxes = layout(screen.w, screen.h, screen.touch)
	local active = {}
	for _, box in boxes do
		if screen.touch or not box.touchOnly then
			table.insert(active, box)
		end
	end
	for i, box in active do
		if not box.touchOnly and not onScreen(box, screen.w, screen.h) then
			problems += 1
			print(`[{screen.name}] {box.name} goes off screen`)
		end
		for j = i + 1, #active do
			local other = active[j]
			-- Overlaps between controls we don't own aren't ours to fix.
			if not (box.touchOnly and other.touchOnly) and overlaps(box, other) then
				problems += 1
				print(`[{screen.name}] {box.name} overlaps {other.name}`)
			end
		end
	end
end

-- Timed centre overlays (play-test 2026-11-20): a bust shows Hud's BUSTED card and respawns
-- the car at once, which starts Nafis's LobbyFade station title card (CITY STATION / ...).
-- Both are centred, so they must not be on screen at the same time: LobbyFade has to hold
-- its title until the card's ResultCardUntil time. Read from the real sources so removing
-- the hand-off (or renaming the attribute on one side) fails here.
do
	local fs = require("@lune/fs")
	local hud = fs.readFile("src/Abdur/Client/Hud.luau")
	local lobby = fs.readFile("src/Nafis/Client/LobbyFade.client.luau")
	local attribute = string.match(hud, 'local RESULT_CARD_UNTIL = "(%w+)"')
	local cardTime = tonumber(string.match(hud, "local RESULT_CARD_TIME = ([%d%.]+)"))
	local cardOut = tonumber(string.match(hud, "local RESULT_CARD_OUT = ([%d%.]+)"))
	local hold = tonumber(string.match(lobby, "local HOLD = ([%d%.]+)"))
	local fadeIn = tonumber(string.match(lobby, "local FADE_IN = ([%d%.]+)"))
	assert(attribute and cardTime and cardOut and hold and fadeIn, "overlay timing constants not found")
	local waits = string.find(lobby, `GetAttribute("{attribute}")`, 1, true) ~= nil
	-- Timeline from the bust (t = 0; the respawn's SpawnFade lands at about the same time).
	local cardEnd = cardTime :: number + cardOut :: number
	local titleStart = if waits then math.max(0.15, cardEnd + 0.1) else 0
	local titleEnd = titleStart + hold :: number + fadeIn :: number
	for _, screen in SCREENS do
		local w, h = screen.w, screen.h
		local card = place("BUSTED card", w, h, { 0.5, 0.5 }, { 0.5, 0, 0.5, 0 }, { 0.5, 0, 0.33, 0 }, { 260, 150 }, {
			640,
			330,
		})
		-- LobbyFade card: 0.6 x 0.16 of the screen inside a 6:1 aspect ratio, centred.
		local titleW = math.min(0.6 * w, 6 * 0.16 * h)
		local title = {
			name = "station title",
			x0 = (w - titleW) / 2,
			x1 = (w + titleW) / 2,
			y0 = h / 2 - titleW / 12,
			y1 = h / 2 + titleW / 12,
		}
		if overlaps(card, title) and titleStart < cardEnd and 0 < titleEnd then
			problems += 1
			print(`[{screen.name}] BUSTED card and station title are on screen together`)
		end
	end
end

print(`{problems} layout problem(s)`)
if problems > 0 then
	error("HUD layout check failed")
end
