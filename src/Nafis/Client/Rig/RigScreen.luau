--!strict
-- Centre screen of a rigged car: what the game already knows, laid out like a car display.
--   screen:Update({ Name, Mode, Nitro, Health, Time, Heading, Ambient })
local M = {}
M.__index = M

local INK, DIM, LINE = Color3.fromRGB(235, 242, 250), Color3.fromRGB(120, 136, 158), Color3.fromRGB(34, 44, 60)
local BLUE, GREEN, RED = Color3.fromRGB(70, 160, 255), Color3.fromRGB(80, 220, 120), Color3.fromRGB(255, 74, 60)

local function label(parent: Instance, t: string, x: number, y: number, w: number, h: number, colour: Color3, left: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position, l.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	l.TextScaled, l.Font, l.TextColor3, l.Text = true, Enum.Font.GothamMedium, colour, t
	l.TextXAlignment = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	l.Parent = parent
	return l
end

function M.new(part: BasePart, face: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.LightInfluence, gui.Brightness = "RigScreen", face, 0, 1.2
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 500
	gui.Parent = part
	local bg = Instance.new("Frame")
	bg.Size, bg.BackgroundColor3, bg.BorderSizePixel = UDim2.fromScale(1, 1), Color3.fromRGB(9, 13, 21), 0
	bg.Parent = gui
	local self = setmetatable({ Gui = gui, Last = {} }, M) :: any
	self.Time = label(bg, "", 0.04, 0.05, 0.25, 0.1, DIM, true)
	self.Name = label(bg, "", 0.3, 0.05, 0.4, 0.1, INK)
	self.Heading = label(bg, "", 0.76, 0.05, 0.2, 0.1, DIM)
	local rows = { { "NITRO", BLUE }, { "CAR HEALTH", GREEN } }
	self.Bars = {}
	for i, row in rows do
		local y = 0.1 + i * 0.22
		label(bg, row[1], 0.05, y, 0.4, 0.09, DIM, true)
		local back = Instance.new("Frame")
		back.Position, back.Size, back.BackgroundColor3, back.BorderSizePixel = UDim2.fromScale(0.05, y + 0.11), UDim2.fromScale(0.52, 0.05), LINE, 0
		back.Parent = bg
		local fill = Instance.new("Frame")
		fill.Size, fill.BackgroundColor3, fill.BorderSizePixel = UDim2.fromScale(0, 1), row[2], 0
		fill.Parent = back
		self.Bars[i] = fill
	end
	label(bg, "GEARBOX", 0.64, 0.32, 0.32, 0.09, DIM)
	self.Mode = label(bg, "", 0.64, 0.42, 0.32, 0.17, INK)
	label(bg, "AMBIENT  [U]", 0.64, 0.66, 0.32, 0.08, DIM)
	self.Ambient = Instance.new("Frame")
	self.Ambient.Position, self.Ambient.Size, self.Ambient.BorderSizePixel = UDim2.fromScale(0.7, 0.77), UDim2.fromScale(0.2, 0.05), 0
	self.Ambient.Parent = bg
	return self
end

function M:Update(v: { [string]: any })
	for _, key in { "Time", "Name", "Heading", "Mode" } do
		if self.Last[key] ~= v[key] then
			self.Last[key] = v[key]
			self[key].Text = v[key]
		end
	end
	self.Bars[1].Size = UDim2.fromScale(math.clamp(v.Nitro, 0, 1), 1)
	self.Bars[2].Size = UDim2.fromScale(math.clamp(v.Health, 0, 1), 1)
	self.Bars[2].BackgroundColor3 = if v.Health < 0.35 then RED else GREEN
	self.Ambient.BackgroundColor3 = v.Ambient or LINE
end

return M
