--!strict
-- The WICKED STUDIOS card (Nafis, 2026-12-29). The W is a real 3D character, modelled, lit and acted in
-- Blender (brand/WickedStudios/intro3d); what plays here are its pictures, 60 a second where it moves
-- fast. The words, the line and the light around it are drawn live, sharp on any screen. Everything is
-- a function of one clock, the sound's, so it looks the same at 30 and at 144 frames a second.
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Frames = require(script.Parent:WaitForChild("StudioFrames")) :: any

local StudioCard = {}
StudioCard.Sheets = { -- the W, one picture per sheet (1024 x 1024: larger ones are shrunk, and every place on them is wrong)
	"rbxassetid://94243016989847",
	"rbxassetid://80774959090983",
	"rbxassetid://73181557647423",
	"rbxassetid://115576717989223",
	"rbxassetid://132126584724306",
	"rbxassetid://139325124251459",
	"rbxassetid://75503222808069",
	"rbxassetid://136044574822600",
	"rbxassetid://90299275599694",
	"rbxassetid://114152467479697",
	"rbxassetid://83273858033812",
	"rbxassetid://139079246367541",
	"rbxassetid://75107465718982",
	"rbxassetid://137040363276009",
	"rbxassetid://137027422501017",
	"rbxassetid://77774177296239",
	"rbxassetid://101174070537042",
	"rbxassetid://108861618835875",
	"rbxassetid://87924096250838",
	"rbxassetid://82563411063937",
	"rbxassetid://122449716509218",
	"rbxassetid://85973425019294",
	"rbxassetid://138672703361118",
	"rbxassetid://114846379653109",
	"rbxassetid://95496024786476",
	"rbxassetid://87803416067727",
} :: { string }
StudioCard.Words = "rbxassetid://72084976447573"
StudioCard.Sound = "rbxassetid://77667979264763"
local LENGTH = 4.5
local LEAD = -0.03 -- what a sound says it is playing is heard about this much later (measured in recordings)
local GLINT, SMALL, FAINT = Color3.fromRGB(226, 180, 255), Color3.fromRGB(217, 200, 245), Color3.fromRGB(157, 140, 192)
local WHITE = Color3.new(1, 1, 1)
local LINE_Y, LINE_W = 287, 318

---------------------------------------------------------------- long before it is needed: fetch it all
local wanted, got = 0, 0
local keep: { Instance } = {}
local function fetch()
	for _, id in { StudioCard.Words, table.unpack(StudioCard.Sheets) } do
		local label = Instance.new("ImageLabel") -- (asked for by id alone, every image answers Failure)
		label.Image = id
		table.insert(keep, label)
	end
	local sound = Instance.new("Sound")
	sound.Name, sound.SoundId, sound.Volume, sound.Parent = "StudioCard", StudioCard.Sound, 1, SoundService
	table.insert(keep, sound)
	wanted = #keep
	for _, thing in keep do
		task.spawn(function()
			for _ = 1, 3 do
				local fine = false
				pcall(ContentProvider.PreloadAsync, ContentProvider, { thing }, function(_, status: Enum.AssetFetchStatus)
					fine = fine or status == Enum.AssetFetchStatus.Success
				end)
				if fine then
					got += 1
					return
				end
				task.wait(1)
			end
		end)
	end
end

-- Waits for the next frame and wakes up at its very beginning, before anything is laid out.
local function frame()
	local thread = coroutine.running()
	RunService:BindToRenderStep("StudioCardFrame", Enum.RenderPriority.First.Value, function()
		RunService:UnbindFromRenderStep("StudioCardFrame")
		task.spawn(thread)
	end)
	coroutine.yield()
end

---------------------------------------------------------------- curves (the same as in anim.py)
local function ease(t: number, a: number, b: number): number -- minimum jerk
	local x = math.clamp((t - a) / (b - a), 0, 1)
	return x * x * x * (10 + x * (6 * x - 15))
end
local AURA = { { 0.675, 0 }, { 0.732, 1.25 }, { 0.8, 1.3 }, { 1.3, 0.62 }, { 2.3, 0.55 }, { 2.95, 0.75 }, { 3.84, 0.7 }, { 4.06, 0 } }
local function along(t: number, keys: { { number } }): number
	for i = 1, #keys - 1 do
		if t <= keys[i + 1][1] then
			return keys[i][2] + (keys[i + 1][2] - keys[i][2]) * ease(t, keys[i][1], keys[i + 1][1])
		end
	end
	return keys[#keys][2]
end
local KIND = {
	w = { start = 0.93, long = 0.44, spread = 0.075, rise = 16, lag = 0.034, out = 2.4, gone = 2.66 },
	s = { start = 1.13, long = 0.46, spread = 0.16, rise = -5, lag = 0.03, out = 2.33, gone = 2.54 },
	p = { start = 1.36, long = 0.5, spread = 0.1, rise = 3, lag = 0.018, out = 2.27, gone = 2.44 },
}

-- Nothing arrived: the name alone, quietly.
local function plain(card: Frame)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.TextColor3, label.TextTransparency, label.TextScaled = 1, SMALL, 1, true
	label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.7, 0.07)
	label.FontFace, label.Text, label.ZIndex, label.Parent = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic), "WICKED STUDIOS", 23, card
	local began = os.clock()
	while card.Parent and os.clock() - began < 2 do
		local t = os.clock() - began
		label.TextTransparency = 1 - ease(t, 0.1, 0.6) * (1 - ease(t, 1.5, 1.95))
		RunService.PreRender:Wait()
	end
end

-- Plays it on the black of `gui`. Gives back a function that waits until it is over.
function StudioCard.Play(gui: ScreenGui, calm: boolean): () -> ()
	local card = Instance.new("Frame")
	card.Name, card.BackgroundTransparency, card.Size, card.ZIndex, card.ClipsDescendants, card.Parent = "StudioCard", 1, UDim2.fromScale(1, 1), 22, true, gui
	local over = false
	local middle = Vector2.new(0.5, 0.5)
	local function picture(sheet: string, z: number): ImageLabel
		local i = Instance.new("ImageLabel")
		i.BackgroundTransparency, i.ImageTransparency, i.Image, i.ZIndex, i.Visible, i.Parent = 1, 1, sheet, z, false, card
		return i
	end
	local function part(name: string, z: number): ImageLabel
		local i, r = picture(StudioCard.Words, z), Frames.Parts[name]
		i.AnchorPoint, i.ImageRectOffset, i.ImageRectSize = middle, Vector2.new(r[1], r[2]), Vector2.new(r[3], r[4])
		return i
	end

	local function show()
		local sound = keep[#keep] :: Sound
		local night = Instance.new("Frame") -- what is not on yet waits behind it
		night.BackgroundColor3, night.BorderSizePixel, night.Size, night.ZIndex, night.Parent = Color3.new(), 0, UDim2.fromScale(1, 1), 23, card
		local aura, glow = part("aura", 24), part("glow", 25)
		-- Two of each: between two pictures of a slow movement one melts into the next.
		local under, top = table.create(#StudioCard.Sheets) :: { ImageLabel }, table.create(#StudioCard.Sheets) :: { ImageLabel }
		-- Roblox changes which part of a picture is shown at once, but its size and place a frame later: a
		-- label put on at the last moment is wrong for one frame (seen in a recording, right on the hit). So
		-- every label is on the screen all the time, and is in its place before its turn, behind a black sheet.
		local big = math.ceil(card.AbsoluteSize.Y / 1080 * 1024)
		local function rest(i: ImageLabel)
			i.ZIndex, i.ImageTransparency, i.Visible = 22, 0, true
			i.ImageRectOffset, i.ImageRectSize = Vector2.zero, Vector2.zero
			i.AnchorPoint, i.Position, i.Size = middle, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(big, big)
		end
		local holders = {}
		for k, id in StudioCard.Sheets do
			under[k], top[k] = picture(id, 26), picture(id, 27)
			table.insert(holders, under[k])
			table.insert(holders, top[k])
		end
		local window = Instance.new("Frame")
		window.AnchorPoint, window.BackgroundTransparency, window.ClipsDescendants, window.ZIndex, window.Visible, window.Parent = middle, 1, true, 28, false, card
		local line, left, right = part("line", 28), part("head", 29), part("head", 29)
		line.Parent, line.Position = window, UDim2.fromScale(0.5, 0.5)
		local letters, count, nth = {}, { w = 0, s = 0, p = 0 } :: { [string]: number }, {}
		for k, f in Frames.Letters do
			local i = picture(StudioCard.Words, 30)
			i.AnchorPoint, i.ImageRectOffset, i.ImageRectSize = middle, Vector2.new(f[2], f[3]), Vector2.new(f[4], f[5])
			letters[k], nth[k] = i, count[f[1]]
			table.insert(holders, i)
			count[f[1]] += 1
		end
		local list, at = Frames.List, 1
		local shownU: ImageLabel?, shownT: ImageLabel? = nil, nil

		for _, i in { aura, glow, left, right } do
			table.insert(holders, i)
		end
		for _, i in holders do
			rest(i)
		end
		local since = os.clock()
		while card.Parent and os.clock() - since < 3 do
			local ready = true
			for _, i in holders do
				ready = ready and i.IsLoaded
			end
			if ready then
				break
			end
			RunService.PreRender:Wait()
		end
		for _ = 1, 3 do
			RunService.PreRender:Wait()
		end
		for k, f in Frames.Letters do
			letters[k].ZIndex, letters[k].Visible, letters[k].ImageRectOffset, letters[k].ImageRectSize = 30, false, Vector2.new(f[2], f[3]), Vector2.new(f[4], f[5])
		end
		for name, list_ in { aura = { aura }, glow = { glow }, head = { left, right } } :: { [string]: { ImageLabel } } do
			local z = if name == "aura" then 24 elseif name == "glow" then 25 else 29
			local r = Frames.Parts[name]
			for _, i in list_ do
				i.ZIndex, i.Visible, i.ImageRectOffset, i.ImageRectSize = z, false, Vector2.new(r[1], r[2]), Vector2.new(r[3], r[4])
			end
		end

		sound.TimePosition = 0
		sound:Play()
		local began, started = os.clock(), math.huge
		while card.Parent do
			local t = os.clock() - began
			-- The sound tells its place in coarse steps, always a little behind: the earliest start that any
			-- reading allows is the true one. Only while it is still dark.
			if t < 0.4 and sound.IsPlaying and sound.TimePosition > 0 then
				started = math.min(started, os.clock() - sound.TimePosition)
				began = started - LEAD
				t = os.clock() - began
			end
			if t >= LENGTH then
				break
			end
			local room = card.AbsoluteSize
			local full = room.Y / 1080
			local u = math.min(full, room.X / 1300)
			u += (full - u) * ease(t, 3.8, 4) -- (it leaves through the whole screen, however narrow)
			local function put(i: ImageLabel, x: number, y: number, w: number, h: number, seen: number)
				i.Visible = seen > 0.004
				if i.Visible then
					i.Position, i.Size, i.ImageTransparency = UDim2.new(0.5, x * u, 0.5, y * u), UDim2.fromOffset(w * u, h * u), 1 - seen
				end
			end

			-- the W
			while at < #list and t >= list[at + 1][1] - 0.0005 do
				at += 1
			end
			local a, b = list[at], list[math.min(at + 1, #list)]
			local cx, cy, rho = a[10], a[11], a[12]
			local seen = if calm then 1 - ease(t, 3.62, 3.9) else 1
			local newU: ImageLabel?, newT: ImageLabel? = nil, nil
			local step = b[1] - a[1]
			if t >= a[1] - 0.0005 and not (at == #list and t > a[1] + 1 / 60) then
				local w = if step > 0 then math.clamp((t - a[1]) / step, 0, 1) else 0
				local melt = step > 0.03 -- (two pictures of the film apart or more)
				cx, cy, rho = cx + (b[10] - cx) * w, cy + (b[11] - cy) * w, rho + (b[12] - rho) * w
				local function set(i: ImageLabel, f: { number }, much: number, z: number)
					local k = rho / f[12]
					i.ImageRectOffset, i.ImageRectSize = Vector2.new(f[3], f[4]), Vector2.new(f[5], f[6])
					i.Position, i.Size = UDim2.new(0.5, (cx + f[7] * k) * u, 0.5, (cy + f[8] * k) * u), UDim2.fromOffset(f[5] * f[9] * k * u, f[6] * f[9] * k * u)
					i.AnchorPoint, i.ZIndex, i.ImageTransparency = Vector2.zero, z, 1 - much * seen
				end
				if not melt then
					cx, cy, rho = a[10], a[11], a[12] -- (fast: every picture is one moment, nothing to slide)
				end
				newU = under[a[2]]
				set(newU :: ImageLabel, a, 1, 26)
				if melt and w > 0.02 then
					newT = top[b[2]]
					set(newT :: ImageLabel, b, w, 27)
				end
			end
			if shownU and shownU ~= newU then
				rest(shownU :: ImageLabel)
			end
			if shownT and shownT ~= newT then
				rest(shownT :: ImageLabel)
			end
			shownU, shownT = newU, newT
			for n = math.min(at + 3, #list), at + 1, -1 do -- the next ones take their places
				local f = list[n]
				for _, i in { under[f[2]], top[f[2]] } do
					if i ~= newU and i ~= newT then
						i.AnchorPoint, i.ImageRectOffset, i.ImageRectSize = Vector2.zero, Vector2.new(f[3], f[4]), Vector2.new(f[5], f[6])
						i.Position, i.Size = UDim2.new(0.5, (f[10] + f[7]) * u, 0.5, (f[11] + f[8]) * u), UDim2.fromOffset(f[5] * f[9] * u, f[6] * f[9] * u)
					end
				end
			end

			-- the light around it
			local light = math.min(1, along(t, AURA) * 0.92) * 0.9 * seen
			put(aura, cx * 0.6, cy * 0.92, 1892, 1452, light)
			local dark = (if t < 0.24 then 0.55 * ease(t, 0.05, 0.24) else 0.55 + 0.45 * ease(t, 0.24, 0.44)) * (1 - ease(t, 0.678, 0.724))
			local g = rho / Frames.Glow[2]
			put(glow, cx, cy, 720 * g, 400 * g, math.min(0.98, dark * 0.55 * Frames.Glow[1]))

			-- the line: from one point to both sides
			local half = ease(t, 1.38, 2.22) * LINE_W
			local head = ease(t, 1.28, 1.38) * (1 - ease(t, 2.12, 2.34))
			local lit = ease(t, 1.4, 1.62) * (1 - ease(t, 2.36, 2.58))
			window.Visible = lit > 0.004 and half > 1
			if window.Visible then
				window.Position, window.Size = UDim2.new(0.5, 0, 0.5, LINE_Y * u), UDim2.fromOffset(half * 2 * u, 28 * u)
				line.Visible, line.Size, line.ImageTransparency = true, UDim2.fromOffset(LINE_W * 2 * u, 28 * u), 1 - lit
			end
			local wide = 260 * (1 - 0.45 * ease(t, 1.28, 1.36) * (1 - ease(t, 1.4, 1.62)))
			put(left, -half, LINE_Y, wide, 104, head)
			put(right, half, LINE_Y, wide, 104, if half > 1 then head else 0)

			-- the words
			for k, f in Frames.Letters do
				local kind = KIND[f[1]]
				local n = count[f[1]]
				local when = kind.start + kind.lag * (if f[1] == "w" then nth[k] else math.abs(nth[k] - (n - 1) / 2) * 1.4)
				local come = ease(t, when, when + kind.long)
				local go = ease(t, kind.out + 0.012 * nth[k], kind.gone + 0.012 * nth[k])
				local much = ease(t, when, when + kind.long * 0.7) * (1 - go)
				put(letters[k], f[6] * (1 + kind.spread * (1 - come) + 0.02 * go), f[7] + kind.rise * (1 - come) + 5 * go, f[4] * f[8], f[5] * f[8], much)
				if much > 0.004 then
					local near = head * math.exp(-((math.abs(f[6]) - half) / 70) ^ 2) * (if f[1] == "p" then 0.4 else 0.8)
					letters[k].ImageColor3 = if f[1] == "w" then WHITE:Lerp(GLINT, near) else (if f[1] == "s" then SMALL else FAINT):Lerp(WHITE, near)
				end
			end
			frame()
		end
		sound:Stop()
	end

	-- The game behind the black is still drawn, and costs what it always costs: look at empty sky.
	local eye = workspace.CurrentCamera
	local before = eye.CFrame
	RunService:BindToRenderStep("StudioCardSky", Enum.RenderPriority.Last.Value + 9, function()
		eye.CFrame = CFrame.new(0, 12000, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	end)

	task.spawn(function()
		local asked = os.clock()
		while got < wanted and os.clock() - asked < 3 and card.Parent do
			task.wait()
		end
		local fine, why = pcall(function()
			if got < wanted then
				plain(card)
			else
				show()
			end
		end)
		if not fine then
			warn(`[StudioCard] {why}`)
		end
		RunService:UnbindFromRenderStep("StudioCardSky")
		eye.CFrame = before
		card:Destroy()
		over = true
	end)
	return function()
		while not over and gui.Parent do
			task.wait()
		end
	end
end

StudioCard.Fetch = fetch
return StudioCard
