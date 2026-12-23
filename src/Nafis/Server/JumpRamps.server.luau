--!strict
-- Jump ramps on the highway's right-hand shoulders (both carriageways), where traffic
-- never drives: swerve onto the shoulder to launch. Built at server start into
-- Workspace.Nafis.JumpRamps (nothing in the saved place changes). Tagged "Road" so
-- driving onto them never counts as a crash. Leave the slopes and tunnel approaches clear.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local TUNNEL_START, TUNNEL_END = MapPlan.Tunnel[1], MapPlan.Tunnel[2]
local TUNNEL_MARGIN = 375 -- allow a full flight and landing before either portal

local FIRST, SPACING = 1400, 2600 -- studs along the highway
local SIZE = Vector3.new(11, 8, 34) -- width, height at the lip, length (~13 degrees)
local RAMP_COLOR = Color3.fromRGB(67,74,82)
local built = 0

local root = workspace:WaitForChild("Nafis")
local folder = Instance.new("Folder")
folder.Name = "JumpRamps"
folder:SetAttribute("Owner", "Nafis")
folder.Parent = root

local function onSlope(along: number): boolean
	return along > Highway.ClimbStart - 150
		and along < Highway.DescendEnd + 150
		and Highway.GetElevation(along) < Highway.ViaductHeight - 0.01
end

local function allowed(along: number): boolean
	return (along < TUNNEL_START - TUNNEL_MARGIN or along > TUNNEL_END + TUNNEL_MARGIN)
		and not onSlope(along) and not MapPlan.NearExit(along, 1100)
end

-- Both sites share the same approach and takeoff. All trim is nonphysical.
local function dress(ramp: WedgePart, truck: boolean)
	local zone = Instance.new("Model")
	zone.Name = if truck then "RecoveryCarrier" else "DeckRepairs"
	local frame = ramp.CFrame * CFrame.new(0,-SIZE.Y*.5,0)
	local function piece(name: string, size: Vector3, pose: CFrame, shade: Color3, material: Enum.Material?): Part
		local v = Instance.new("Part")
		v.Name = name
		v.Anchored = true
		v.CanCollide, v.CanTouch, v.CanQuery = false, false, false
		v.Size, v.CFrame, v.Color = size, frame * pose, shade
		v.Material = material or Enum.Material.Metal
		v.TopSurface, v.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		v.CastShadow = size.Magnitude > 3
		v.Parent = zone
		return v
	end
	local cf,vec,rgb = CFrame.new,Vector3.new,Color3.fromRGB
	local coal,steel,ivory = rgb(31,35,42),rgb(135,147,153),rgb(233,237,223)
	local amber,red = rgb(251,128,28),rgb(241,58,32)
	local glass = rgb(21,44,59)
	local angle = math.atan2(SIZE.Y,SIZE.Z)
	local deck = cf(0,SIZE.Y/2,0)*CFrame.Angles(-angle,0,0)
	-- The gentler lead-in meets the main wedge six studs past its low end.
	local bedLength = (SIZE.Z-6)/math.cos(angle)
	local bedCenter = 3/math.cos(angle)
	local accent = if truck then amber else ivory
	ramp:SetAttribute("Deck",zone.Name)
	ramp.Color=if truck then RAMP_COLOR else rgb(76,76,74)
	if not truck then ramp.Material=Enum.Material.Asphalt end
	local toe=Instance.new("WedgePart")
	toe.Name="Approach"
	toe.Anchored=true
	toe.Size=vec(11,8*6/34,18)
	toe.CFrame=frame*cf(0,toe.Size.Y/2,-20)
	toe.Color, toe.Material=ramp.Color,ramp.Material
	toe:AddTag("Road")
	toe.Parent=zone
	for _,side in {-1,1} do
		local x=5.22*side
		piece("Edge",vec(.32,.13,bedLength),deck*cf(x,.042,bedCenter),accent)
		piece("Lead",vec(.32,.065,17.7),cf(x,.734,-20)*CFrame.Angles(-math.atan2(toe.Size.Y,18),0,0),accent)
		piece("Beam",vec(.22,.55,bedLength),deck*cf(x*1.06,-.3,bedCenter),steel)
		for z=-9,15,6 do
			piece("Reflector",vec(.37,.035,1.3),deck*cf(x,.12,z),ivory,Enum.Material.Neon)
		end
		for z=-41,-33,8 do
			local pos=cf(side*5,.09,z)
			piece("Foot",vec(.78,.16,.78),pos,coal)
			piece("Marker",vec(.38,1.72,.38),pos*cf(0,.91,0),amber)
			piece("Band",vec(.40,.35,.40),pos*cf(0,1.22,0),ivory,Enum.Material.Neon)
		end
	end
	if truck then
		-- Keep the continuous physics wedge for tires and the launch ray. Show
		-- the tilted steel bed instead, with open space above the tandem axle.
		ramp.Transparency=1
		piece("CarrierBed",vec(SIZE.X,.32,bedLength+.04),deck*cf(0,-.16,bedCenter),RAMP_COLOR,Enum.Material.DiamondPlate)
		for z=-10,17,4.5 do
			piece("Crossmember",vec(10.92,.28,.31),deck*cf(0,-.45,z),steel)
		end
		piece("Chassis",vec(8.6,1,27),cf(0,1.62,11.4),coal)
		piece("Hinge",vec(8.7,.92,.92),cf(0,2.51,-2.43),steel).Shape=Enum.PartType.Cylinder
		piece("Headboard",vec(8.6,4.58,.36),cf(0,4.33,17.29),coal)
		local paint=rgb(195,70,31)
		piece("Cab",vec(8.75,3.1,7),cf(0,3.05,21),paint)
		piece("Windshield",vec(8.56,2.45,6.6),cf(0,5.57,20.85),glass,Enum.Material.SmoothPlastic)
		piece("Roof",vec(8.91,.38,7),cf(0,6.89,20.85),ivory)
		piece("Visor",vec(8.89,.16,.73),cf(0,6.62,24.52),coal)
		piece("Grille",vec(5.1,1.9,.2),cf(0,3.33,24.53),coal)
		piece("Bumper",vec(8.99,.69,.56),cf(0,1.5,24.6),steel)
		for y=2.71,4.1,.42 do
			piece("GrilleSlat",vec(4.88,.1,.12),cf(0,y,24.65),steel)
		end
		-- The forward sweep is horizontal even on slopes. Ignore the cab roof
		-- in this sweep like a road, but keep contact physics and a low, solid
		-- front bumper to catch wrong-way cars well below the takeoff surface.
		local cab=piece("CabHull",vec(8.7,6.15,6.96),cf(0,3.9,20.99),coal)
		cab.Transparency,cab.CanQuery,cab.CanCollide=1,true,true
		cab:AddTag("Road")
		local nose=piece("FrontGuard",vec(8.74,2.6,.55),cf(0,1.85,24.59),coal)
		nose.Transparency,nose.CanQuery,nose.CanCollide=1,true,true
		for _,side in {-1,1} do
			piece("Lamp",vec(1.35,.66,.15),cf(3.45*side,2.83,24.57),ivory,Enum.Material.Neon)
			piece("Indicator",vec(.56,.23,.15),cf(3.85*side,3.41,24.57),amber,Enum.Material.Neon)
			piece("Beacon",vec(1.47,.38,.66),cf(2.65*side,7.25,19),amber,Enum.Material.Neon)
			piece("MirrorArm",vec(.63,.16,.18),cf(4.49*side,5.38,23.7),steel)
			piece("Mirror",vec(.45,1.45,.59),cf(4.75*side,5.38,23.7),coal)
			piece("Step",vec(.74,.27,2.42),cf(4.43*side,1.45,18.84),steel,Enum.Material.DiamondPlate)
			piece("Handle",vec(.14,.16,.87),cf(4.38*side,4.13,19.2),coal)
			piece("Arch",vec(1.1,.33,3.68),cf(4.51*side,3.48,21.8),paint)
			for _,z in {18.02,21.59,24.12}do piece("Pillar",vec(.21,2.37,.26),cf(side*4.28,5.54,z),ivory)end
			for _,z in {.62,4.19,21.8} do
				local tire=piece("Tyre",vec(1.16,3.22,3.22),cf(4.5*side,1.61,z),coal,Enum.Material.SmoothPlastic)
				tire.Shape=Enum.PartType.Cylinder
				piece("Hub",vec(.2,1.84,1.84),cf(5.08*side,1.61,z),steel).Shape=Enum.PartType.Cylinder
				piece("AxleCap",vec(.21,.77,.77),cf(5.17*side,1.61,z),coal).Shape=Enum.PartType.Cylinder
			end
			piece("Track",vec(2.02,.04,28),deck*cf(side*3.15,.02,3.2),rgb(49,54,59),Enum.Material.DiamondPlate)
			piece("Mudguard",vec(1.41,.17,7.15),cf(4.57*side,3.41,2.42),RAMP_COLOR)
			piece("Mudflap",vec(1.41,2.84,.16),cf(4.57*side,2.01,-1.17),coal)
			piece("TailLamp",vec(1.09,.35,.15),cf(4.57*side,3.1,-1.31),red,Enum.Material.Neon)
			piece("Locker",vec(1.66,1.65,9.88),cf(4.19*side,1.71,11.66),steel,Enum.Material.DiamondPlate)
			piece("RubRail",vec(.22,.37,10.05),cf(5.06*side,1.71,11.66),coal)
			for z=7.68,16,4 do
				piece("SideMarker",vec(.12,.21,1.09),cf(side*5.2,1.71,z),amber,Enum.Material.Neon)
			end
			-- Telescoping bed lift, pinned to the frame and underside of the bed.
			local lower=vec(3.92*side,2.04,7.34)
			local upper=deck*vec(3.92*side,-.48,14.7)
			local reach=(upper-lower).Magnitude
			local lift=CFrame.lookAt(lower,upper)*CFrame.Angles(0,math.pi/2,0)
			piece("Hydraulic",vec(reach*.57,.76,.76),lift*cf(reach*.285,0,0),paint).Shape=Enum.PartType.Cylinder
			piece("Piston",vec(reach*.46,.44,.44),lift*cf(reach*.77,0,0),ivory).Shape=Enum.PartType.Cylinder
			piece("Pin",vec(1,.76,.76),CFrame.new(upper),coal).Shape=Enum.PartType.Cylinder
		end
	else
		piece("Lip",vec(11.1,.37,.6),cf(0,7.81,17),steel)
		for z=-7,16,7 do
			piece("Joint",vec(10,.06,.16),deck*cf(0,.015,z),coal)
			for _,side in {-1,1} do
				local high=(17+z)*8/34
				piece("Shoring",vec(.39,high,.52),cf(5.55*side,high/2,z),amber)
			end
		end
		for x=-5,5,2 do
			piece("Rebar",vec(.13,.13,2.8),cf(x,7.58,18),rgb(139,75,44))
		end
		for _,side in {-1,1}do
			piece("Girder",vec(.27,.69,28),deck*cf(5.56*side,-.62,3.3),rgb(159,69,34))
			for z=-1,12,6 do
				piece("Repair",vec(3.3,.042,.52),deck*cf(side*1.48,.03,z)*CFrame.Angles(0,side*.41,0),rgb(218,178,73),Enum.Material.SmoothPlastic)
			end
		end
	end
	zone.Parent=folder
end

local function makeRamp(along: number, south: boolean): WedgePart
	-- Just inside the shoulder middle and 11 wide: easy to hit even after a pole nudges the
	-- car, while the inner edge stays clear of outer-lane traffic (its sides reach ~26.4).
	local edge = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth / 2 - 0.5
	local lateral = if south then Highway.GetSouthboundOffset() - edge else edge
	local surface = Highway.Point(along, lateral)
	local center = surface + Highway.Up * (SIZE.Y / 2)
	-- A WedgePart is low at its -Z end: point -Z at oncoming cars.
	local facing = if south then Highway.DirectionAt(along) else -Highway.DirectionAt(along)
	local ramp = Instance.new("WedgePart")
	ramp.Name = "JumpRamp"
	ramp.Size = SIZE
	ramp.CFrame = CFrame.lookAt(center, center + facing)
	ramp.Anchored = true
	ramp.Material = Enum.Material.DiamondPlate
	ramp.Color = RAMP_COLOR
	ramp.TopSurface = Enum.SurfaceType.Smooth
	ramp:SetAttribute("Owner", "Nafis")
	CollectionService:AddTag(ramp, "Road")
	ramp.Parent = folder
	built += 1
	dress(ramp, built % 3 ~= 0)
	return ramp
end

-- Light poles on each shoulder (along positions). Smashing one just before a ramp
-- knocks the car off line, so ramps slide forward to a pole-free run-in.
local RUN_IN = 90 -- poles stand ~160 studs apart, so this fits between two
-- Nothing in the flight path (Nafis: "nothing covers the road for the ramps"): sign gantries
-- and overpasses within FLIGHT past the ramp push it further along, and the light pole(s)
-- just past each ramp (lamp arms hang over the shoulder) are removed.
local FLIGHT = 200
local POLE_CLEAR = 160
local poles: { north: { number }, south: { number } } = { north = {}, south = {} }
local poleModels: { north: { { along: number, model: Model } }, south: { { along: number, model: Model } } } =
	{ north = {}, south = {} }
local overhead: { number } = {}
for _, model in root:GetDescendants() do
	if model:IsA("Model") and model.Name == "LightPole" then
		local position = model:GetPivot().Position
		local lateral = Highway.GetLateralOffset(position)
		local along = Highway.GetDistanceAlong(position)
		if lateral > Highway.GetRoadWidth() / 2 then
			table.insert(poles.north, along)
			table.insert(poleModels.north, { along = along, model = model })
		elseif lateral < Highway.GetSouthboundOffset() - Highway.GetRoadWidth() / 2 then
			table.insert(poles.south, along)
			table.insert(poleModels.south, { along = along, model = model })
		end
	end
end
for _, model in workspace:GetDescendants() do
	if model:IsA("Model") and (model.Name == "SignGantry" or model.Name == "Overpass") then
		table.insert(overhead, Highway.GetDistanceAlong(model:GetPivot().Position))
	end
end

local function clearSpot(along: number, south: boolean): number
	local list = if south then poles.south else poles.north
	for _ = 1, 30 do
		local blocked = false
		for _, poleAlong in list do
			-- Northbound cars arrive from smaller along; southbound from larger.
			local before = if south then poleAlong - along else along - poleAlong
			if before >= -5 and before <= RUN_IN then
				blocked = true
				break
			end
		end
		for _, overAlong in overhead do
			local after = if south then along - overAlong else overAlong - along
			if after >= -15 and after <= FLIGHT then
				blocked = true
				break
			end
		end
		if not blocked then
			return along
		end
		along += if south then -25 else 25
	end
	return along
end

-- Any light pole with a part inside the flight corridor (car width + margin, 3-30 studs up,
-- 0-210 past the lip) goes too: some poles stand across the shoulder line but their lamp arms
-- reach over the ramp's path, which the along-only check below misses.
local corridorParams = OverlapParams.new()
corridorParams.FilterType = Enum.RaycastFilterType.Exclude
corridorParams.FilterDescendantsInstances = { folder }
local function clearCorridor(ramp: WedgePart)
	local dir = -ramp.CFrame.LookVector -- cars fly away from the low end
	local lip = ramp.Position + dir * (ramp.Size.Z / 2)
	local base = ramp.Position.Y - ramp.Size.Y / 2
	local mid = lip + dir * 105
	mid = Vector3.new(mid.X, base + 16.5, mid.Z)
	for _, part in workspace:GetPartBoundsInBox(CFrame.lookAt(mid, mid + dir), Vector3.new(9, 27, 210), corridorParams) do
		local pole = part:FindFirstAncestor("LightPole")
		if pole and pole:IsA("Model") and pole.Parent then
			pole:Destroy()
		end
	end
end

-- Remove the light pole(s) in the flight path just past a ramp on its side.
local function clearFlight(rampAlong: number, south: boolean)
	for _, entry in (if south then poleModels.south else poleModels.north) do
		local after = if south then rampAlong - entry.along else entry.along - rampAlong
		if after >= 0 and after <= POLE_CLEAR and entry.model.Parent then
			entry.model:Destroy()
		end
	end
end

local along = FIRST
while along < Highway.LoopLength - 400 do
	local north = clearSpot(along, false)
	if allowed(north) then
		local ramp = makeRamp(north, false)
		clearFlight(north, false)
		clearCorridor(ramp)
	end
	local southAlong = clearSpot(along + SPACING / 2, true)
	if allowed(southAlong) then
		local ramp = makeRamp(southAlong, true)
		clearFlight(southAlong, true)
		clearCorridor(ramp)
	end
	along += SPACING
end
