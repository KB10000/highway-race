--!strict
-- Written by brand/LoadingScreen/packls.py: where every layer of the loading scenes lies on its sheet.
local v = Vector2.new
local S = {
	chase_basebg_1 = "rbxassetid://81589114909406",
	chase_basebg_2 = "rbxassetid://85873873467999",
	chase_otherbg_1 = "rbxassetid://114693069227768",
	chase_otherbg_2 = "rbxassetid://111124700761280",
	chase_base_1 = "rbxassetid://131367735180494",
	chase_other_1 = "rbxassetid://104266662209769",
	cut_basebg_1 = "rbxassetid://114978308536176",
	cut_basebg_2 = "rbxassetid://87153728232996",
	cut_base_1 = "rbxassetid://140371629121363",
	cut_base_2 = "rbxassetid://101692450972686",
	crash_basebg_1 = "rbxassetid://127260399571476",
	crash_basebg_2 = "rbxassetid://118189576164561",
	crash_fire_1 = "rbxassetid://122728586199916",
	crash_fire_2 = "rbxassetid://134503792312573",
	crash_base_1 = "rbxassetid://96277338352634",
	slide_basebg_1 = "rbxassetid://122949293724788",
	slide_basebg_2 = "rbxassetid://135598508032840",
	slide_base_1 = "rbxassetid://112504878121434",
	slide_smoke_1 = "rbxassetid://104617646058524",
	slide_smoke_2 = "rbxassetid://95634516990361",
	slide_base_2 = "rbxassetid://108078017379211",
	sunset_basebg_1 = "rbxassetid://114524286798122",
	sunset_basebg_2 = "rbxassetid://136720979127354",
	sunset_base_1 = "rbxassetid://103593237037555",
	race_basebg_1 = "rbxassetid://118977966884291",
	race_basebg_2 = "rbxassetid://71947289077853",
	race_base_1 = "rbxassetid://127727965052946",
}
return {
	FxImage = "rbxassetid://92930221358778",
	Fx = {
		glow = { 0, 0, 256, 256 },
		flare = { 256, 0, 512, 64 },
		rain0 = { 256, 72, 48, 112 },
		rain1 = { 308, 72, 48, 112 },
		rain2 = { 360, 72, 48, 112 },
		rain3 = { 412, 72, 48, 112 },
		rain4 = { 464, 72, 48, 112 },
		rain5 = { 516, 72, 48, 112 },
		bokeh0 = { 256, 192, 96, 96 },
		bokeh1 = { 356, 192, 96, 96 },
		bokeh2 = { 456, 192, 96, 96 },
		spark0 = { 0, 300, 192, 28 },
		spark1 = { 0, 332, 192, 28 },
		spark2 = { 0, 364, 192, 28 },
		spark3 = { 0, 396, 192, 28 },
		spark4 = { 0, 428, 192, 28 },
		ember0 = { 200, 300, 40, 40 },
		ember1 = { 244, 300, 40, 40 },
		ember2 = { 288, 300, 40, 40 },
		ember3 = { 332, 300, 40, 40 },
		glass0 = { 0, 480, 120, 120 },
		glass1 = { 126, 480, 120, 120 },
		glass2 = { 252, 480, 120, 120 },
		glass3 = { 378, 480, 120, 120 },
		glass4 = { 504, 480, 120, 120 },
		glass5 = { 630, 480, 120, 120 },
		glass6 = { 756, 480, 120, 120 },
		glass7 = { 882, 480, 120, 120 },
		glass8 = { 0, 606, 120, 120 },
		glass9 = { 126, 606, 120, 120 },
		glass10 = { 252, 606, 120, 120 },
		glass11 = { 378, 606, 120, 120 },
		nitro0 = { 0, 740, 250, 96 },
		nitro1 = { 256, 740, 250, 96 },
		nitro2 = { 512, 740, 250, 96 },
		nitro3 = { 768, 740, 250, 96 },
	} :: { [string]: { number } },
	Scenes = {
		chase = {
			layers = {
				{
					name = "Road", depth = 0.35, shift = { -0.018, 0 }, push = 0.035,
					a = {
						{ image = S.chase_basebg_1, at = v(2, 2), size = v(920, 1023), box = { 0.00000, 0.00000, 0.50549, 1.00000 } },
						{ image = S.chase_basebg_2, at = v(2, 2), size = v(920, 1023), box = { 0.49451, 0.00000, 0.50549, 1.00000 } },
					},
					b = {
						{ image = S.chase_otherbg_1, at = v(2, 2), size = v(920, 1023), box = { 0.00000, 0.00000, 0.50549, 1.00000 } },
						{ image = S.chase_otherbg_2, at = v(2, 2), size = v(920, 1023), box = { 0.49451, 0.00000, 0.50549, 1.00000 } },
					},
				},
				{
					name = "Police", depth = 0.7, shift = { 0.03, 0.002 }, push = 0.055,
					a = {
						{ image = S.chase_base_1, at = v(2, 2), size = v(1016, 197), box = { 0.00220, 0.52688, 0.65879, 0.22678 } },
					},
					b = {
						{ image = S.chase_other_1, at = v(2, 2), size = v(1016, 197), box = { 0.00220, 0.52688, 0.65879, 0.22678 } },
					},
					glows = {
						{ sprite = "glow", x = 0.1446, y = 0.5363, w = 0.15, color = { 255, 40, 40 }, alpha = 0.8, beat = -1 },
						{ sprite = "glow", x = 0.0985, y = 0.5363, w = 0.15, color = { 50, 110, 255 }, alpha = 0.85, beat = 1 },
						{ sprite = "glow", x = 0.2969, y = 0.5841, w = 0.08, color = { 255, 40, 40 }, alpha = 0.75, beat = -1 },
						{ sprite = "glow", x = 0.2708, y = 0.5841, w = 0.08, color = { 50, 110, 255 }, alpha = 0.8, beat = 1 },
						{ sprite = "flare", x = 0.0231, y = 0.6512, w = 0.13, color = { 225, 238, 255 }, alpha = 0.8 },
						{ sprite = "flare", x = 0.1562, y = 0.6402, w = 0.13, color = { 225, 238, 255 }, alpha = 0.8 },
						{ sprite = "flare", x = 0.2638, y = 0.643, w = 0.06, color = { 225, 238, 255 }, alpha = 0.7 },
						{ sprite = "flare", x = 0.3262, y = 0.6402, w = 0.06, color = { 225, 238, 255 }, alpha = 0.7 },
					},
				},
				{
					name = "Zed", depth = 1.25, shift = { -0.05, 0.006 }, push = 0.1,
					a = {
						{ image = S.chase_base_1, at = v(2, 203), size = v(677, 345), box = { 0.37033, 0.46139, 0.37198, 0.33724 } },
					},
					b = {
						{ image = S.chase_other_1, at = v(2, 203), size = v(677, 345), box = { 0.37033, 0.46139, 0.37198, 0.33724 } },
					},
					books = {
						{
							solid = true,
							pages = {
								{ image = S.chase_base_1, at = v(683, 203), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(830, 203), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(2, 552), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(2, 755), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(149, 552), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(149, 755), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(296, 552), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(296, 755), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(443, 552), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(443, 755), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(590, 552), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
								{ image = S.chase_base_1, at = v(590, 755), size = v(143, 199), box = { 0.44505, 0.60411, 0.07857, 0.19453 } },
							},
						},
					},
					glows = {
						{ sprite = "flare", x = 0.5308, y = 0.6115, w = 0.17, color = { 225, 238, 255 }, alpha = 0.75, flicker = true },
						{ sprite = "flare", x = 0.7131, y = 0.6019, w = 0.1, color = { 225, 238, 255 }, alpha = 0.6, flicker = true },
					},
				},
			},
		},
		cut = {
			layers = {
				{
					name = "Road", depth = 0.35, shift = { 0.012, 0 }, push = 0.045,
					a = {
						{ image = S.cut_basebg_1, at = v(2, 2), size = v(920, 1023), box = { 0.00000, 0.00000, 0.50549, 1.00000 } },
						{ image = S.cut_basebg_2, at = v(2, 2), size = v(920, 1023), box = { 0.49451, 0.00000, 0.50549, 1.00000 } },
					},
				},
				{
					name = "Coupe", depth = 0.9, shift = { 0.026, 0 }, push = 0.05,
					a = {
						{ image = S.cut_base_1, at = v(2, 2), size = v(399, 265), box = { 0.67473, 0.48876, 0.21923, 0.25904 } },
					},
					glows = {
						{ sprite = "glow", x = 0.7423, y = 0.5759, w = 0.08, color = { 255, 40, 40 }, alpha = 0.5 },
						{ sprite = "glow", x = 0.8615, y = 0.5705, w = 0.08, color = { 255, 40, 40 }, alpha = 0.5 },
					},
				},
				{
					name = "Lorry", depth = 1, shift = { -0.034, 0 }, push = 0.07,
					a = {
						{ image = S.cut_base_2, at = v(2, 2), size = v(915, 754), box = { 0.00000, 0.00000, 0.50275, 0.73705 } },
					},
					glows = {
						{ sprite = "glow", x = 0.0477, y = 0.513, w = 0.1, color = { 255, 40, 40 }, alpha = 0.7 },
					},
				},
				{
					name = "Zed", depth = 1.2, shift = { 0.016, -0.004 }, push = 0.09,
					a = {
						{ image = S.cut_base_1, at = v(2, 271), size = v(523, 313), box = { 0.33791, 0.46041, 0.28736, 0.30596 } },
					},
					glows = {
						{ sprite = "glow", x = 0.3846, y = 0.6908, w = 0.11, color = { 90, 150, 255 }, alpha = 0.95, flicker = true },
						{ sprite = "glow", x = 0.5077, y = 0.6977, w = 0.11, color = { 90, 150, 255 }, alpha = 0.95, flicker = true },
						{ sprite = "glow", x = 0.3846, y = 0.6908, w = 0.03, color = { 235, 244, 255 }, alpha = 1, flicker = true },
						{ sprite = "glow", x = 0.5077, y = 0.6977, w = 0.03, color = { 235, 244, 255 }, alpha = 1, flicker = true },
						{ sprite = "nitro1", x = 0.39, y = 0.7346, w = 0.045, color = { 255, 255, 255 }, alpha = 0.8, turn = 82, flicker = true, tall = 1.15 },
						{ sprite = "nitro2", x = 0.5162, y = 0.7428, w = 0.045, color = { 255, 255, 255 }, alpha = 0.8, turn = 78, flicker = true, tall = 1.15 },
						{ sprite = "glow", x = 0.3708, y = 0.5636, w = 0.06, color = { 255, 40, 40 }, alpha = 0.45 },
						{ sprite = "glow", x = 0.5415, y = 0.5677, w = 0.06, color = { 255, 40, 40 }, alpha = 0.45 },
					},
				},
			},
		},
		crash = {
			layers = {
				{
					name = "Road", depth = 0.35, shift = { 0.014, 0 }, push = 0.035,
					a = {
						{ image = S.crash_basebg_1, at = v(2, 2), size = v(920, 1023), box = { 0.00000, 0.00000, 0.50549, 1.00000 } },
						{ image = S.crash_basebg_2, at = v(2, 2), size = v(920, 1023), box = { 0.49451, 0.00000, 0.50549, 1.00000 } },
					},
				},
				{
					name = "Fire", depth = 0.6, shift = { 0.01, -0.01 }, push = 0.09,
					books = {
						{
							solid = false,
							pages = {
								{ image = S.crash_fire_1, at = v(2, 2), size = v(506, 382), box = { 0.00000, 0.00000, 0.54560, 0.73314 } },
								{ image = S.crash_fire_1, at = v(512, 2), size = v(506, 382), box = { 0.00000, 0.00000, 0.54560, 0.73314 } },
								{ image = S.crash_fire_1, at = v(2, 388), size = v(506, 382), box = { 0.00000, 0.00000, 0.54560, 0.73314 } },
								{ image = S.crash_fire_1, at = v(512, 388), size = v(506, 382), box = { 0.00000, 0.00000, 0.54560, 0.73314 } },
								{ image = S.crash_fire_2, at = v(2, 2), size = v(506, 382), box = { 0.00000, 0.00000, 0.54560, 0.73314 } },
								{ image = S.crash_fire_2, at = v(512, 2), size = v(506, 382), box = { 0.00000, 0.00000, 0.54560, 0.73314 } },
							},
						},
					},
					glows = {
						{ sprite = "glow", x = 0.1923, y = 0.3283, w = 0.62, color = { 255, 120, 30 }, alpha = 0.42, flicker = true },
					},
				},
				{
					name = "Cruiser", depth = 1.1, shift = { 0.034, -0.026 }, push = 0.09,
					a = {
						{ image = S.crash_base_1, at = v(2, 2), size = v(538, 308), box = { 0.23077, 0.35093, 0.29560, 0.30108 } },
					},
				},
				{
					name = "Zed", depth = 1, shift = { -0.02, 0 }, push = -0.02,
					a = {
						{ image = S.crash_base_1, at = v(544, 2), size = v(358, 236), box = { 0.57637, 0.50049, 0.19670, 0.23069 } },
					},
					glows = {
						{ sprite = "glow", x = 0.6154, y = 0.6074, w = 0.08, color = { 255, 40, 40 }, alpha = 0.6 },
						{ sprite = "glow", x = 0.7346, y = 0.5882, w = 0.08, color = { 255, 40, 40 }, alpha = 0.6 },
					},
				},
			},
		},
		slide = {
			layers = {
				{
					name = "Road", depth = 0.35, shift = { -0.014, 0 }, push = 0.035,
					a = {
						{ image = S.slide_basebg_1, at = v(2, 2), size = v(920, 1023), box = { 0.00000, 0.00000, 0.50549, 1.00000 } },
						{ image = S.slide_basebg_2, at = v(2, 2), size = v(920, 1023), box = { 0.49451, 0.00000, 0.50549, 1.00000 } },
					},
				},
				{
					name = "Lorry", depth = 0.7, shift = { -0.012, 0.004 }, push = 0.12,
					a = {
						{ image = S.slide_base_1, at = v(2, 2), size = v(423, 437), box = { 0.48352, 0.28641, 0.23242, 0.42717 } },
					},
					glows = {
						{ sprite = "glow", x = 0.5369, y = 0.3461, w = 0.03, color = { 255, 150, 60 }, alpha = 0.7 },
						{ sprite = "glow", x = 0.57, y = 0.3461, w = 0.03, color = { 255, 150, 60 }, alpha = 0.7 },
						{ sprite = "glow", x = 0.6023, y = 0.3461, w = 0.03, color = { 255, 150, 60 }, alpha = 0.7 },
						{ sprite = "glow", x = 0.6338, y = 0.3461, w = 0.03, color = { 255, 150, 60 }, alpha = 0.7 },
						{ sprite = "glow", x = 0.6662, y = 0.3461, w = 0.03, color = { 255, 150, 60 }, alpha = 0.7 },
					},
				},
				{
					name = "Smoke", depth = 0.9, shift = { -0.04, -0.012 }, push = 0.1,
					books = {
						{
							solid = false,
							pages = {
								{ image = S.slide_smoke_1, at = v(2, 2), size = v(506, 381), box = { 0.00000, 0.00000, 0.56374, 0.75464 } },
								{ image = S.slide_smoke_1, at = v(512, 2), size = v(506, 381), box = { 0.00000, 0.00000, 0.56374, 0.75464 } },
								{ image = S.slide_smoke_1, at = v(2, 387), size = v(506, 381), box = { 0.00000, 0.00000, 0.56374, 0.75464 } },
								{ image = S.slide_smoke_1, at = v(512, 387), size = v(506, 381), box = { 0.00000, 0.00000, 0.56374, 0.75464 } },
								{ image = S.slide_smoke_2, at = v(2, 2), size = v(506, 381), box = { 0.00000, 0.00000, 0.56374, 0.75464 } },
								{ image = S.slide_smoke_2, at = v(512, 2), size = v(506, 381), box = { 0.00000, 0.00000, 0.56374, 0.75464 } },
							},
						},
					},
				},
				{
					name = "Zed", depth = 1.25, shift = { 0.046, 0.004 }, push = 0.08,
					a = {
						{ image = S.slide_base_2, at = v(2, 2), size = v(1016, 349), box = { 0.28736, 0.45846, 0.58187, 0.35582 } },
					},
					books = {
						{
							solid = true,
							pages = {
								{ image = S.slide_base_1, at = v(2, 443), size = v(213, 190), box = { 0.30549, 0.57869, 0.11703, 0.18573 } },
								{ image = S.slide_base_1, at = v(2, 637), size = v(213, 190), box = { 0.30549, 0.57869, 0.11703, 0.18573 } },
								{ image = S.slide_base_1, at = v(2, 831), size = v(213, 190), box = { 0.30549, 0.57869, 0.11703, 0.18573 } },
								{ image = S.slide_base_1, at = v(429, 2), size = v(213, 190), box = { 0.30549, 0.57869, 0.11703, 0.18573 } },
								{ image = S.slide_base_1, at = v(646, 2), size = v(213, 190), box = { 0.30549, 0.57869, 0.11703, 0.18573 } },
								{ image = S.slide_base_1, at = v(429, 196), size = v(213, 190), box = { 0.30549, 0.57869, 0.11703, 0.18573 } },
							},
						},
						{
							solid = true,
							pages = {
								{ image = S.slide_base_1, at = v(429, 390), size = v(235, 221), box = { 0.64341, 0.59629, 0.12912, 0.21603 } },
								{ image = S.slide_base_1, at = v(668, 390), size = v(235, 221), box = { 0.64341, 0.59629, 0.12912, 0.21603 } },
								{ image = S.slide_base_1, at = v(429, 615), size = v(235, 221), box = { 0.64341, 0.59629, 0.12912, 0.21603 } },
								{ image = S.slide_base_1, at = v(668, 615), size = v(235, 221), box = { 0.64341, 0.59629, 0.12912, 0.21603 } },
								{ image = S.slide_base_2, at = v(2, 355), size = v(235, 221), box = { 0.64341, 0.59629, 0.12912, 0.21603 } },
								{ image = S.slide_base_2, at = v(2, 580), size = v(235, 221), box = { 0.64341, 0.59629, 0.12912, 0.21603 } },
							},
						},
					},
					glows = {
						{ sprite = "flare", x = 0.8, y = 0.6265, w = 0.16, color = { 225, 238, 255 }, alpha = 0.7, flicker = true },
					},
				},
			},
		},
		sunset = {
			layers = {
				{
					name = "Road", depth = 0.35, shift = { 0.012, -0.002 }, push = 0.04,
					a = {
						{ image = S.sunset_basebg_1, at = v(2, 2), size = v(920, 1023), box = { 0.00000, 0.00000, 0.50549, 1.00000 } },
						{ image = S.sunset_basebg_2, at = v(2, 2), size = v(920, 1023), box = { 0.49451, 0.00000, 0.50549, 1.00000 } },
					},
					glows = {
						{ sprite = "glow", x = 0.49, y = 0.3393, w = 0.55, color = { 255, 190, 90 }, alpha = 0.2, flicker = true },
						{ sprite = "flare", x = 0.49, y = 0.3393, w = 0.75, color = { 255, 205, 130 }, alpha = 0.18 },
					},
				},
				{
					name = "Stallion", depth = 1.2, shift = { -0.026, 0.004 }, push = 0.085,
					a = {
						{ image = S.sunset_base_1, at = v(2, 2), size = v(618, 260), box = { 0.51978, 0.48094, 0.33956, 0.25415 } },
					},
					glows = {
						{ sprite = "glow", x = 0.7115, y = 0.5691, w = 0.08, color = { 255, 40, 40 }, alpha = 0.55 },
						{ sprite = "glow", x = 0.8408, y = 0.565, w = 0.06, color = { 255, 40, 40 }, alpha = 0.5 },
					},
				},
				{
					name = "Zed", depth = 0.95, shift = { 0.016, 0 }, push = 0.05,
					a = {
						{ image = S.sunset_base_1, at = v(624, 2), size = v(295, 222), box = { 0.19341, 0.52004, 0.16209, 0.21701 } },
					},
					glows = {
						{ sprite = "glow", x = 0.22, y = 0.6019, w = 0.05, color = { 255, 40, 40 }, alpha = 0.45 },
						{ sprite = "glow", x = 0.3308, y = 0.5992, w = 0.05, color = { 255, 40, 40 }, alpha = 0.45 },
					},
				},
			},
		},
		race = {
			layers = {
				{
					name = "Road", depth = 0.35, shift = { 0.01, 0 }, push = 0.045,
					a = {
						{ image = S.race_basebg_1, at = v(2, 2), size = v(920, 1023), box = { 0.00000, 0.00000, 0.50549, 1.00000 } },
						{ image = S.race_basebg_2, at = v(2, 2), size = v(920, 1023), box = { 0.49451, 0.00000, 0.50549, 1.00000 } },
					},
				},
				{
					name = "C3", depth = 0.85, shift = { 0.03, 0.002 }, push = 0.07,
					a = {
						{ image = S.race_base_1, at = v(2, 2), size = v(394, 201), box = { 0.66374, 0.53177, 0.21648, 0.19648 } },
					},
					glows = {
						{ sprite = "flare", x = 0.7615, y = 0.6265, w = 0.1, color = { 225, 238, 255 }, alpha = 0.65 },
						{ sprite = "flare", x = 0.8654, y = 0.6347, w = 0.1, color = { 225, 238, 255 }, alpha = 0.65 },
					},
				},
				{
					name = "Elantis", depth = 1, shift = { -0.034, 0.004 }, push = 0.09,
					a = {
						{ image = S.race_base_1, at = v(2, 207), size = v(456, 275), box = { 0.00000, 0.44282, 0.25055, 0.26882 } },
					},
					glows = {
						{ sprite = "flare", x = 0.1631, y = 0.5691, w = 0.18, color = { 225, 238, 255 }, alpha = 0.7, flicker = true },
					},
				},
				{
					name = "S5", depth = 1.25, shift = { 0.012, 0.008 }, push = 0.12,
					a = {
						{ image = S.race_base_1, at = v(462, 207), size = v(543, 342), box = { 0.40385, 0.44673, 0.29835, 0.33431 } },
					},
					glows = {
						{ sprite = "flare", x = 0.4577, y = 0.5841, w = 0.18, color = { 225, 238, 255 }, alpha = 0.75, flicker = true },
						{ sprite = "flare", x = 0.6708, y = 0.5992, w = 0.15, color = { 225, 238, 255 }, alpha = 0.7, flicker = true },
					},
				},
			},
		},
	},
}
