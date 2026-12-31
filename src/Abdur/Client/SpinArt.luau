--!strict
-- The Daily Spin's artwork (2026-12-31): our own 3D renders, light textures and the live neon
-- road tunnel behind the wheel. Used by Client/DailyWheel and Client/ArcadeLook.

local ContentProvider = game:GetService("ContentProvider")
local Quality = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur"):WaitForChild("Quality"))

local SpinArt = {}

local WHITE = Color3.new(1, 1, 1)
local IDS: { [string]: string } = {
	Hub = "rbxassetid://104569782095171",
	Spokes = "rbxassetid://71940961463147",
	Wedge = "rbxassetid://111894111504012",
	Arch = "rbxassetid://124474293034182",
	Card = "rbxassetid://73092625834407",
	Pointer = "rbxassetid://140475895826488",
	Core = "rbxassetid://102070550531358",
	BtnTop = "rbxassetid://91752705971499",
	BtnGloss = "rbxassetid://129326095250246",
	Dome = "rbxassetid://104751750031606",
	BtnBase = "rbxassetid://127003173583689",
	Rim = "rbxassetid://114989296275187",
	Fx = "rbxassetid://84662942838578",
	TunnelL = "rbxassetid://132563313791557",
	TunnelR = "rbxassetid://122329074386527",
	S_Spin = "rbxassetid://95511312285424",
	S_CashBig = "rbxassetid://102083720970035",
	S_Jackpot = "rbxassetid://102573658576869",
	S_Coin = "rbxassetid://79146075516664",
	S_Paint = "rbxassetid://127760831949141",
	S_KeyStandard = "rbxassetid://104438392657945",
	S_Nitro = "rbxassetid://120097890103243",
	S_KeyPremium = "rbxassetid://107698469793442",
	S_Cash = "rbxassetid://93522805976896",
	H0_Cash = "rbxassetid://75288792760777",
	H1_Cash = "rbxassetid://109570673605712",
	H2_Cash = "rbxassetid://98457390155053",
	H3_Cash = "rbxassetid://80195947245235",
	H0_CashBig = "rbxassetid://78064831316744",
	H1_CashBig = "rbxassetid://88269745993308",
	H2_CashBig = "rbxassetid://130752033748713",
	H3_CashBig = "rbxassetid://117981323915638",
	H0_Jackpot = "rbxassetid://117845357516056",
	H1_Jackpot = "rbxassetid://101789436933972",
	H2_Jackpot = "rbxassetid://75069139267731",
	H3_Jackpot = "rbxassetid://139917271782323",
	H0_Nitro = "rbxassetid://134602027290306",
	H1_Nitro = "rbxassetid://109010977349240",
	H2_Nitro = "rbxassetid://113370155080415",
	H3_Nitro = "rbxassetid://78785562061991",
	H0_Paint = "rbxassetid://114917150081241",
	H1_Paint = "rbxassetid://94680255387896",
	H2_Paint = "rbxassetid://107909605627784",
	H3_Paint = "rbxassetid://88621574638252",
	H0_KeyStandard = "rbxassetid://85632691003005",
	H1_KeyStandard = "rbxassetid://119297917906531",
	H2_KeyStandard = "rbxassetid://136075581599177",
	H3_KeyStandard = "rbxassetid://123837893224895",
	H0_KeyPremium = "rbxassetid://73501377870854",
	H1_KeyPremium = "rbxassetid://79169584165875",
	H2_KeyPremium = "rbxassetid://80142225037719",
	H3_KeyPremium = "rbxassetid://71691930936305",
	H0_Spin = "rbxassetid://81495912703981",
	H1_Spin = "rbxassetid://80165853056845",
	H2_Spin = "rbxassetid://96725785544110",
	H3_Spin = "rbxassetid://130065479897886",
}

local ready: { [string]: boolean } = {} -- prizes whose big pictures have arrived
-- Fetches a prize's big pictures ahead of the win screen. Labels, not ids: a bare id reports Failure.
function SpinArt.Preload(kind: string, box: string?)
	local name = if kind == "Key" then "Key" .. (box or "Standard") else kind
	local list = {}
	for k = 0, 3 do
		local label = Instance.new("ImageLabel")
		label.Image = IDS[`H{k}_{name}`]
		list[k + 1] = label
	end
	local got = 0
	ContentProvider:PreloadAsync(list, function(_, status)
		got += if status == Enum.AssetFetchStatus.Success then 1 else 0
	end)
	ready[name] = got >= #list
end

-- Light textures, all in one picture: x, y, size.
local FX = {
	Burst = { 0, 0, 512 },
	Ring = { 512, 0, 512 },
	Rays = { 0, 512, 512 },
	Glow = { 512, 512, 256 },
	Glint = { 768, 512, 256 },
	Streak = { 512, 768, 256 },
	Smoke = { 768, 768, 256 },
}

-- A centred picture: a render by its name in IDS, or a light texture by its name in FX.
function SpinArt.Image(name: string, props: { [string]: any }, parent: Instance?): ImageLabel
	local node = Instance.new("ImageLabel")
	node.Name = name
	node.AnchorPoint = Vector2.new(0.5, 0.5)
	node.Position = UDim2.fromScale(0.5, 0.5)
	node.Size = UDim2.fromScale(1, 1)
	node.BackgroundTransparency = 1
	node.BorderSizePixel = 0
	local cell = FX[name]
	if cell then
		node.Image = IDS.Fx
		node.ImageRectOffset = Vector2.new(cell[1], cell[2])
		node.ImageRectSize = Vector2.new(cell[3], cell[3])
	else
		node.Image = IDS[name]
	end
	for key, value in props do
		(node :: any)[key] = value
	end
	node.Parent = parent
	return node
end

-- A stretchable plate (button, card): corners keep their shape. `height` is its design height.
function SpinArt.Plate(
	name: string,
	source: Vector2,
	height: number,
	props: { [string]: any },
	parent: Instance?
): ImageLabel
	local node = SpinArt.Image(name, props, parent)
	node.ScaleType = Enum.ScaleType.Slice
	node.SliceCenter = Rect.new(source.Y * 0.48, source.Y * 0.48, source.X - source.Y * 0.48, source.Y * 0.52)
	node.SliceScale = height / source.Y
	return node
end

-- Sixteen renders of a coin turning, for coins in the air.
function SpinArt.CoinFrame(node: ImageLabel, turn: number)
	local i = math.floor(turn * 16) % 16
	node.ImageRectSize = Vector2.new(128, 128)
	node.ImageRectOffset = Vector2.new(i % 4 * 128, i // 4 * 128)
end

-- Slim things are drawn bigger, wide ones smaller, so all prizes weigh the same.
local FIT = { KeyStandard = 1.45, KeyPremium = 1.45, Nitro = 1.22, Paint = 1.2, Jackpot = 1, CashBig = 0.98 }

-- A prize that sways from side to side: sixteen renders of it, each fading into the next, so the
-- reflections slide over the metal. Call the result with a running clock. The big one shows its
-- small pictures until the big ones have arrived.
function SpinArt.Prize(kind: string, box: string?, host: GuiObject, big: boolean): (number) -> ()
	local name = if kind == "Key" then "Key" .. (box or "Standard") else kind
	-- The big one is spread over four sheets of four, so its frames stay sharp.
	local sheets, wide, cell = 1, 4, 128
	local small: ((number) -> ())? = nil
	local stand: Frame? = nil
	if big then
		local holder = Instance.new("Frame")
		holder.Size = UDim2.fromScale(1, 1)
		holder.BackgroundTransparency = 1
		holder.ZIndex = 35
		holder.Parent = host
		small, stand = SpinArt.Prize(kind, box, holder, false), holder
		sheets, wide, cell = 4, 2, 512
	end
	local perSheet = wide * wide
	local fit = FIT[name] or 1.1
	local layers: { { ImageLabel } } = {}
	for k = 1, 2 do
		layers[k] = {}
		for sheet = 0, sheets - 1 do
			layers[k][sheet] = SpinArt.Image(if big then `H{sheet}_{name}` else "S_" .. name, {
				Size = UDim2.fromScale(fit, fit),
				ImageRectSize = Vector2.new(cell, cell),
				Visible = not big,
				ZIndex = 35 + k,
			}, host)
		end
	end
	local shown = -1
	return function(clock: number)
		if small and stand then
			if not ready[name] then
				small(clock)
				return
			end
			small = nil
			stand:Destroy()
		end
		local at = 7.5 - 7.49 * math.cos(clock * 1.15)
		local i = math.floor(at)
		if i ~= shown then
			shown = i
			for k = 0, 1 do
				local inSheet = (i + k) % perSheet
				for sheet, node in layers[k + 1] do
					node.Visible = sheet == (i + k) // perSheet
					node.ImageRectOffset = Vector2.new(inSheet % wide * cell, inSheet // wide * cell)
				end
			end
		end
		for _, node in layers[2] do
			node.ImageTransparency = 1 - (at - i)
		end
	end
end

-- A star of light that flares up and dies on a highlight, `every` seconds.
function SpinArt.Twinkle(
	host: GuiObject,
	x: number,
	y: number,
	size: number,
	every: number,
	phase: number
): (number) -> ()
	local star = SpinArt.Image("Glint", {
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(size, size),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		ImageTransparency = 1,
		ZIndex = 40,
	}, host)
	local zoom = Instance.new("UIScale")
	zoom.Parent = star
	return function(clock: number)
		local u = ((clock + phase) % every) / 0.55
		local lit = if u < 1 then math.sin(u * math.pi) else 0
		star.Visible = lit > 0
		star.ImageTransparency = 1 - lit
		zoom.Scale = 0.35 + 0.65 * lit
		star.Rotation = u * 24
	end
end

-- The background: a wet road through a neon tunnel. The walls are one render; the arches are
-- live pictures that rush past in true perspective. Returns an updater: seconds since the last
-- frame, a running clock, road speed (1 = cruising) and whether a prize is shown: then the
-- picture brightens and moves in, so that the light at the end sits right behind the prize.
function SpinArt.Tunnel(parent: GuiObject): (number, number, number, boolean) -> ()
	local CENTRE = UDim2.fromScale(0.5, 0.5113) -- where the road vanishes
	local FOCAL = 19 / 36 -- the render's lens, in picture widths
	local GAP, COUNT = 11, 12
	local TINTS = { Color3.fromRGB(255, 40, 160), Color3.fromRGB(40, 190, 255), Color3.fromRGB(150, 70, 255) }
	local world = Instance.new("Frame")
	world.Name = "Tunnel"
	world.AnchorPoint = Vector2.new(0.5, 0.5)
	world.Position = UDim2.fromScale(0.5, 0.5)
	world.BackgroundTransparency = 1
	world.Parent = parent
	for k, name in { "TunnelL", "TunnelR" } do -- two halves: one picture this wide would be shrunk
		SpinArt.Image(name, { Position = UDim2.fromScale(k / 2 - 0.25, 0.5), Size = UDim2.new(0.5, 1, 1, 0) }, world)
	end
	local halo =
		SpinArt.Image("Glow", { Position = CENTRE, ImageColor3 = Color3.fromRGB(255, 150, 235), ZIndex = 200 }, world)
	local rays =
		SpinArt.Image("Rays", { Position = CENTRE, ImageColor3 = Color3.fromRGB(255, 190, 240), ZIndex = 201 }, world)
	type Arch = { z: number, glow: ImageLabel, core: ImageLabel }
	local arches: { Arch } = {}
	for i = 1, COUNT do
		arches[i] = {
			z = i * GAP,
			glow = SpinArt.Image("Arch", { Position = CENTRE, ImageColor3 = TINTS[i % 3 + 1] }, world),
			core = SpinArt.Image(
				"Core",
				{ Position = CENTRE, ImageColor3 = TINTS[i % 3 + 1]:Lerp(WHITE, 0.72) },
				world
			),
		}
	end
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BorderSizePixel = 0
	shade.BackgroundColor3 = Color3.fromRGB(10, 3, 28)
	shade.ZIndex = 5
	shade.Parent = parent
	local near = 0
	return function(dt: number, clock: number, speed: number, prize: boolean)
		local size = parent.AbsoluteSize
		near += ((if prize then 1 else 0) - near) * math.min(1, dt * 4)
		local wide = math.max(size.X, size.Y * 16 / 9) * (1.02 + 0.3 * near)
		world.Position = UDim2.fromScale(0.5, 0.5 - 0.14 * near)
		world.Size = UDim2.fromOffset(wide, wide * 9 / 16)
		shade.BackgroundTransparency = 0.62 + 0.3 * near
		local low = Quality.Get().low
		local pulse = 0.5 + 0.5 * math.sin(clock * 1.7)
		local glow = wide * (0.2 + 0.02 * pulse + 0.05 * math.min(speed / 8, 1))
		halo.Size = UDim2.fromOffset(glow, glow)
		rays.Size = UDim2.fromOffset(wide * 0.5, wide * 0.5)
		rays.Rotation = clock * 5 % 360
		rays.ImageTransparency = 0.72 - 0.12 * pulse
		rays.Visible = not low
		for i, arch in arches do
			arch.z -= dt * 7 * speed * (if low then 0 else 1)
			if arch.z < 2.6 then
				arch.z += GAP * COUNT
			end
			local z = arch.z
			local wideNow = 16 * FOCAL / z * wide
			local box = UDim2.fromOffset(wideNow, wideNow)
			local clear = math.max(math.clamp((z - 85) / 45, 0, 1), math.clamp((5.5 - z) / 2.9, 0, 1))
			local layer = 190 - math.floor(z)
			arch.glow.Size, arch.core.Size = box, box
			arch.glow.ImageTransparency, arch.core.ImageTransparency = clear, clear
			arch.glow.ZIndex, arch.core.ZIndex = layer, layer
			arch.glow.Visible = not low or i % 2 == 0
			arch.core.Visible = arch.glow.Visible
		end
	end
end

return SpinArt
