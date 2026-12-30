--!strict
-- Written by brand/LoadingScreen/packls.py: where every layer of the loading scenes lies on its sheet.
local v = Vector2.new
local S = {
	chase_basebg_1 = "rbxassetid://72655041259710",
	chase_basebg_2 = "rbxassetid://86451313183408",
	chase_otherbg_1 = "rbxassetid://78916609590390",
	chase_otherbg_2 = "rbxassetid://134925026924227",
	chase_base_1 = "rbxassetid://111353329068290",
	chase_other_1 = "rbxassetid://97480351388784",
	cut_basebg_1 = "rbxassetid://120167487438296",
	cut_basebg_2 = "rbxassetid://93216710549168",
	cut_base_1 = "rbxassetid://77587778467071",
	cut_base_2 = "rbxassetid://80351744683141",
	crash_basebg_1 = "rbxassetid://124164514002830",
	crash_basebg_2 = "rbxassetid://91049631601833",
	crash_fire_1 = "rbxassetid://115018120396296",
	crash_fire_2 = "rbxassetid://85010399112187",
	crash_base_1 = "rbxassetid://103745129929038",
	slide_basebg_1 = "rbxassetid://122949293724788",
	slide_basebg_2 = "rbxassetid://135598508032840",
	slide_base_1 = "rbxassetid://112504878121434",
	slide_smoke_1 = "rbxassetid://104617646058524",
	slide_smoke_2 = "rbxassetid://95634516990361",
	slide_base_2 = "rbxassetid://108078017379211",
	sunset_basebg_1 = "rbxassetid://93659049994425",
	sunset_basebg_2 = "rbxassetid://112053095464457",
	sunset_base_1 = "rbxassetid://92904341464616",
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
						{ image = S.chase_base_1, at = v(2, 203), size = v(641, 319), box = { 0.37198, 0.47996, 0.35220, 0.31183 } },
					},
					b = {
						{ image = S.chase_other_1, at = v(2, 203), size = v(641, 319), box = { 0.37198, 0.47996, 0.35220, 0.31183 } },
					},
					books = {
						{
							solid = true,
							pages = {
								{ image = S.chase_base_1, at = v(647, 203), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(798, 203), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(2, 526), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(2, 739), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(153, 526), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(153, 739), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(304, 526), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(304, 739), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(455, 526), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(455, 739), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(606, 526), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
								{ image = S.chase_base_1, at = v(757, 526), size = v(147, 209), box = { 0.43626, 0.58651, 0.08077, 0.20430 } },
							},
						},
					},
					glows = {
						{ sprite = "flare", x = 0.5092, y = 0.6033, w = 0.17, color = { 225, 238, 255 }, alpha = 0.75, flicker = true },
						{ sprite = "flare", x = 0.7054, y = 0.5937, w = 0.1, color = { 225, 238, 255 }, alpha = 0.6, flicker = true },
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
						{ image = S.cut_base_1, at = v(2, 2), size = v(446, 270), box = { 0.67088, 0.48387, 0.24505, 0.26393 } },
					},
					glows = {
						{ sprite = "glow", x = 0.7215, y = 0.5759, w = 0.08, color = { 255, 40, 40 }, alpha = 0.55 },
						{ sprite = "glow", x = 0.8885, y = 0.5841, w = 0.08, color = { 255, 40, 40 }, alpha = 0.55 },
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
						{ image = S.cut_base_1, at = v(2, 276), size = v(523, 313), box = { 0.33791, 0.46041, 0.28736, 0.30596 } },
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
						{ image = S.crash_base_1, at = v(544, 2), size = v(402, 266), box = { 0.56264, 0.47410, 0.22088, 0.26002 } },
					},
					glows = {
						{ sprite = "glow", x = 0.5908, y = 0.58, w = 0.08, color = { 255, 40, 40 }, alpha = 0.6 },
						{ sprite = "glow", x = 0.7462, y = 0.565, w = 0.08, color = { 255, 40, 40 }, alpha = 0.6 },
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
						{ image = S.sunset_base_1, at = v(624, 2), size = v(294, 196), box = { 0.19396, 0.54252, 0.16154, 0.19159 } },
					},
					glows = {
						{ sprite = "glow", x = 0.2215, y = 0.6183, w = 0.05, color = { 255, 40, 40 }, alpha = 0.5 },
						{ sprite = "glow", x = 0.3277, y = 0.6115, w = 0.05, color = { 255, 40, 40 }, alpha = 0.5 },
					},
				},
			},
		},
	},
}
