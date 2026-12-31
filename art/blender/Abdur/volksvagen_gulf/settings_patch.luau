local DRY = true -- already run in the place on 31 Dec 2026: kept as a record of the edits
-- Run ONCE in Edit, right after install_tls.luau and install_gulfr.luau. Names, tiers, prices, gearboxes and seats of the
-- rebuilt Akura (TLS) and the new Volksvagen Gulf R (GulfR). Checks every edit first, then writes all; backups in OldScripts.
local SES = game:GetService("ScriptEditorService")
local RS = game.ReplicatedStorage
local N, A = RS.Nafis, RS.Abdur
local STAMP = "_2026-12-31_before_akura_gulfr"
local V = RS.Assets.Nafis.Vehicles
if not DRY then assert(V.TLS:GetAttribute("Rig") == "TLS" and V.GulfR and V.GulfR:GetAttribute("Rig") == "GulfR", "install both cars first") end

local OLD_TLS = [[
	TLS = makeCar({
		Name = "Akura TLS A-Spec",
		Tier = 1,
		Price = 12900,
		Stars = 2,
		Engine = "I4",
		Skin = "SportSedan",
		Blurb = "Turbo-four sport sedan with all-wheel grip.",
		Real = {
			Hp = 272,
			Torque = 280,
			ZeroTo60 = 5.9,
			TopMph = 130,
			Drive = "AWD",
			EngineName = "2.0L turbo I4",
			Induction = "Turbo",
		},
	}),
]]
local GULFR = [[
	GulfR = makeCar({
		Name = "Volksvagen Gulf R",
		Tier = 1,
		Price = 12900,
		Stars = 3,
		Engine = "I4",
		Skin = "HotHatch",
		Blurb = "All-wheel hot hatch. Quick shifts, any weather.",
		Real = {
			Hp = 328,
			Torque = 310,
			ZeroTo60 = 4.4,
			TopMph = 168,
			Drive = "AWD",
			EngineName = "2.0L turbo I4",
			Induction = "Turbo",
		},
	}),
]]
local TIER2 = "	-- Tier 2: entry level\n"
local NEW_TLS = [[
	TLS = makeCar({
		Name = "Akura Integro Type-S",
		Tier = 2,
		Price = 17000,
		Stars = 3,
		Engine = "I4",
		Skin = "HotHatch",
		Blurb = "Turbo VTEC, six-speed manual, front-wheel drive. A driver's car.",
		Real = {
			Hp = 320,
			Torque = 310,
			ZeroTo60 = 5.1,
			TopMph = 167,
			Drive = "FWD",
			EngineName = "2.0L turbo VTEC I4",
			Induction = "Turbo",
		},
	}),
]]
-- { script, { old text, new text } ... }
local EDITS = {
	{ N.CarConfig,
		{ OLD_TLS, GULFR },
		{ TIER2, TIER2 .. NEW_TLS },
		{ "	TLS = 5, -- Acura TLX A-Spec, 2+3\n", "	TLS = 5, -- Acura Integra Type S, 2+3\n	GulfR = 5, -- VW Golf R, 2+3\n" },
		{ '	StockSounds = {\n', '	StockSounds = {\n		GulfR = { -- the Elantis N\'s takes: also a two-litre turbo four with a dual clutch\n			IdleRpm = 750,\n			RedlineRpm = 6800,\n			StockPops = 0.2,\n			Idle = "rbxassetid://80586509351801",\n			Cruise = "rbxassetid://85257609753094",\n			Start = "rbxassetid://79634996502933",\n		},\n' },
		{ "CivixR = 1, TLS = 6, MercC3 = 9 }", "CivixR = 1, GulfR = 6, MercC3 = 9 }" },
	},
	{ A.Gearboxes, { '	TLS = box("Auto", 750, 6800, 4.17, 27.3, { 5.25, 3.27, 2.19, 1.6, 1.3, 1.0, 0.78, 0.65, 0.58, 0.52 }),\n',
		'	TLS = box("Manual", 750, 6800, 3.84, 25.3, { 3.63, 2.12, 1.53, 1.13, 0.91, 0.74 }),\n	GulfR = box("DCT", 750, 6800, 4.47, 25.5, { 3.4, 2.03, 1.31, 0.93, 0.71, 0.56, 0.47 }),\n' } },
	{ A.GaugeStyles, { "	TLS = { Look = \"Street\", Rev = rgb(255, 138, 56), Speed = rgb(255, 206, 92) },\n",
		"	TLS = { Look = \"Street\", Rev = rgb(255, 138, 56), Speed = rgb(255, 206, 92) },\n	GulfR = { Look = \"German\", Rev = rgb(70, 150, 255), Speed = rgb(70, 150, 255) },\n" } },
	{ N.Tuning, { "	TLS = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 1 },\n",
		"	TLS = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 1 },\n	GulfR = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 2 },\n" } },
	{ N.EngineBanks, { '	TLS = "I4T",\n', '	TLS = "I4T",\n	GulfR = "I4T",\n' }, { '	TLS = "Auto",\n', '	TLS = "Manual",\n	GulfR = "DCT",\n' } },
	{ N.DriverEyes, { "	TLS = { At = Vector3.new(-1.6, 4.45, 1.7), Pitch = -6 },\n",
		"	TLS = { At = Vector3.new(-1.46, 4.62, 0.55), Pitch = -6 },\n	GulfR = { At = Vector3.new(-1.46, 4.62, 0.4), Pitch = -6 },\n" } },
	{ N.WickedVFX.Automotive.PipeSpots, { "	TLS = { { 2, 1.48, 9.93, 0.21 } },\n",
		"	TLS = { { 0, 1.108, 9.26, 0.19 }, { 0.48, 1.108, 9.26, 0.19 } },\n	GulfR = { { 1.774, 1.222, 8.232, 0.15 }, { 2.284, 1.222, 8.16, 0.15 } },\n" } },
	{ game.StarterPlayer.StarterPlayerScripts.Nafis.Opening.StarterGarage, { '"CivixR", "TLS", "MercC3"', '"CivixR", "GulfR", "MercC3"' } },
}
local OLD = game.ServerStorage.OldScripts
local new = {}
for i, e in EDITS do
	local s = SES:GetEditorSource(e[1])
	for k = 2, #e do
		local a, b = s:find(e[k][1], 1, true)
		assert(a, e[1].Name .. " edit " .. (k - 1) .. ": text not found")
		assert(not s:find(e[k][1], b + 1, true), e[1].Name .. " edit " .. (k - 1) .. ": found twice")
		s = s:sub(1, a - 1) .. e[k][2] .. s:sub(b + 1)
	end
	assert(loadstring(s), e[1].Name .. " does not compile")
	assert(not OLD:FindFirstChild(e[1].Name .. STAMP), "already run")
	new[i] = s
end
if DRY then return "dry run ok" end
for i, e in EDITS do
	local copy = e[1]:Clone()
	copy.Name = e[1].Name .. STAMP
	copy.Parent = OLD
	SES:UpdateSourceAsync(e[1], function() return new[i] end)
end
return "ok " .. #EDITS
