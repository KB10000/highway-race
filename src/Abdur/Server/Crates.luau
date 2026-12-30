--!strict
-- The supply crates in the world (Abdur 2026-12-30). A crate comes down (Server/WorldEvents picks the
-- spot), the first car to touch it carries it, and the police come. Lose them all and it opens: one key,
-- by its rarity (Shared/CrateMath). Wrecked, busted or gone: it falls on the road, for anybody.
-- Only this script knows what is inside, who has it and when it opens.
-- Model attributes for the clients: Rank, State ("Falling" | "Road" | "Carried" | "Open").
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local CrateMath = require(AbdurShared:WaitForChild("CrateMath"))
local Police = require(script.Parent.Police)

local FLAT = Vector3.new(1, 0, 1)
local CARRIED_SCALE = 0.5
local TICK = 0.1

type Crate = {
	kind: CrateMath.Kind,
	key: string,
	model: Model,
	box: BasePart,
	state: string,
	at: Vector3, -- the ground under it
	endsAt: number,
	carrier: Player?,
	car: Model?, -- the one it was put on
	since: number, -- taken at
	calm: number, -- seconds without a star
	busted: boolean,
	lostBy: number?,
	lostAt: number,
	first: boolean, -- nobody has had it yet
}

local Crates = {}
local list: { Crate } = {}
local random = Random.new()
local remote: RemoteEvent
local folder: Folder

local function carOf(player: Player): (Model?, BasePart?)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body or player:GetAttribute("InMenu") then
		return nil, nil
	end
	return car, body
end

-- `what`: Land | Taken | Dropped | Opened. The ordinary ones only reach players nearby.
local function tell(what: string, crate: Crate, who: Player?)
	local everybody = what == "Land" or CrateMath.isLoud(crate.kind.Rank)
	for _, player in Players:GetPlayers() do
		local _, body = carOf(player)
		if
			everybody
			or player == who
			or (body and ((body.Position - crate.at) * FLAT).Magnitude < CrateMath.Near)
		then
			remote:FireClient(player, "Crate", {
				what = what,
				rank = crate.kind.Rank,
				name = who and who.DisplayName,
				mine = player == who,
				key = if what == "Opened" and player == who then crate.key else nil,
			})
		end
	end
end

-- The map follows the great ones wherever they go, unless another event is on the map.
local function mark(crate: Crate?)
	local mine = "CRATE"
	local name = workspace:GetAttribute("AbdurEventName")
	if name ~= nil and name ~= mine then
		return
	end
	workspace:SetAttribute("AbdurEventAt", crate and crate.at)
	workspace:SetAttribute("AbdurEventName", crate and mine)
end

local function part(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, root: BasePart?, model: Model): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = if root then root.CFrame * offset else offset
	p.Parent = model
	return p
end

-- (Not a WeldConstraint: every machine measures that one for itself, from where it last saw the parts.)
local function join(box: BasePart, other: BasePart): Weld
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = box, other
	weld.C0 = box.CFrame:ToObjectSpace(other.CFrame)
	weld.Parent = other
	return weld
end

-- ReplicatedStorage.Assets.Abdur.Crates.<Rank>, made in Blender; a plain box until it is there.
local function build(rank: string): (Model, BasePart)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local own = assets and assets:FindFirstChild("Abdur")
	local crates = own and own:FindFirstChild("Crates")
	local template = crates and crates:FindFirstChild(rank)
	local model: Model
	if template and template:IsA("Model") and template.PrimaryPart then
		model = template:Clone()
	else
		model = Instance.new("Model")
		model.PrimaryPart =
			part(Vector3.new(6.6, 5, 6.6), CFrame.new(0, 2.5, 0), Color3.fromRGB(124, 98, 66), Enum.Material.WoodPlanks, nil, model)
	end
	if model.PrimaryPart and not template then
		model.PrimaryPart.PivotOffset = CFrame.new(0, -2.5, 0) -- models stand on their pivot
	end
	model.Name = "SupplyCrate"
	local box = model.PrimaryPart :: BasePart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, true
			d.Anchored = d == box
			if d ~= box then
				join(box, d)
			end
		end
	end
	return model, box
end

local OLIVE, CANVAS, LINE = Color3.fromRGB(92, 98, 74), Color3.fromRGB(206, 200, 182), Color3.fromRGB(34, 36, 40)

-- Eight panels in two colours round a middle, with their lines.
local function parachute(box: BasePart, model: Model): Model
	local chute = Instance.new("Model")
	chute.Name = "Parachute"
	local middle = box.CFrame.Rotation + model:GetPivot().Position
	for i = 1, 8 do
		local round = CFrame.Angles(0, math.rad(i * 45), 0)
		local turn = middle * CFrame.new(0, 22, 0) * round
		local color = if i % 2 == 0 then OLIVE else CANVAS
		part(Vector3.new(6.4, 0.35, 7), turn * CFrame.new(0, 0.6, -3.4) * CFrame.Angles(math.rad(-14), 0, 0), color, Enum.Material.Fabric, nil, chute)
		part(Vector3.new(8.6, 0.35, 5), turn * CFrame.new(0, -2.2, -8.4) * CFrame.Angles(math.rad(-44), 0, 0), color, Enum.Material.Fabric, nil, chute)
		local rim, hook = Vector3.new(0, 18, -10), Vector3.new(0, 5.2, -2)
		part(Vector3.new(0.12, 0.12, (rim - hook).Magnitude), middle * round * CFrame.lookAt((rim + hook) / 2, rim), LINE, Enum.Material.Fabric, nil, chute)
	end
	for _, p in chute:GetChildren() do
		local sheet = p :: BasePart
		sheet.CanCollide, sheet.CanTouch, sheet.CanQuery, sheet.Massless, sheet.Anchored = false, false, false, true, false
		join(box, sheet)
	end
	chute.Parent = model
	return chute
end

local function setState(crate: Crate, state: string)
	crate.state = state
	crate.model:SetAttribute("State", state)
end

local function forget(crate: Crate)
	local index = table.find(list, crate)
	if index then
		table.remove(list, index)
	end
	if CrateMath.isLoud(crate.kind.Rank) and not crate.first then
		mark(nil)
	end
	task.delay(0.8, function()
		crate.model:Destroy()
	end)
end

local function standOn(crate: Crate, ground: Vector3)
	crate.at = ground
	crate.model:ScaleTo(1)
	local yaw = random:NextNumber(0, math.pi * 2)
	crate.model:PivotTo(CFrame.new(ground) * CFrame.Angles(0, yaw, 0))
end

local function take(crate: Crate, player: Player, car: Model, body: BasePart)
	-- No police, no crate: right after a bust they leave you alone, and it would open by itself.
	Police.SetStars(player, math.max(Police.GetStars(player), crate.kind.Stars))
	if Police.GetStars(player) == 0 then
		return
	end
	crate.carrier, crate.car, crate.since, crate.calm, crate.busted, crate.first = player, car, os.clock(), 0, false, false
	local chute = crate.model:FindFirstChild("Parachute")
	if chute then
		chute:Destroy()
	end
	-- On the roof, where everybody sees it. (Not inside the car model: its size is read elsewhere.)
	local frame, size = car:GetBoundingBox()
	crate.model:ScaleTo(CARRIED_SCALE)
	local roof = body.CFrame:ToObjectSpace(frame * CFrame.new(0, size.Y / 2 - 0.1, 0)).Position
	local weld = join(body, crate.box)
	weld.Name = "Roof"
	weld.C0 = CFrame.new(roof) * crate.box.PivotOffset:Inverse()
	crate.box.Anchored = false
	player:SetAttribute("AbdurCrate", true) -- no safe zone while you have it (Server/Police)
	setState(crate, "Carried")
	tell("Taken", crate, player)
end

local function letGo(crate: Crate, player: Player)
	player:SetAttribute("AbdurCrate", nil)
	crate.box.Anchored = true
	local weld = crate.box:FindFirstChild("Roof")
	if weld then
		weld:Destroy()
	end
end

local function lose(crate: Crate)
	local player = crate.carrier :: Player
	crate.carrier = nil
	crate.lostBy, crate.lostAt = player.UserId, os.clock()
	crate.endsAt = os.clock() + CrateMath.DropLife
	letGo(crate, player)
	standOn(crate, crate.at)
	setState(crate, "Road")
	tell("Dropped", crate, player)
end

local function open(crate: Crate)
	local player = crate.carrier :: Player
	crate.carrier = nil
	letGo(crate, player)
	setState(crate, "Open")
	forget(crate)
	Contract.GrantBoxKeys(player, crate.key, 1)
	tell("Opened", crate, player)
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function carry(crate: Crate, dt: number)
	local player = crate.carrier :: Player
	local car, body = carOf(player)
	if crate.busted or not car or not body or car ~= crate.car then
		lose(crate)
		return
	end
	params.FilterDescendantsInstances = { car, crate.model, player.Character :: any }
	local hit = workspace:Raycast(body.Position + Vector3.new(0, 2, 0), Vector3.new(0, -60, 0), params)
	if hit then
		crate.at = hit.Position
	end
	if car:GetAttribute(Contract.Attributes.Wrecked) then
		lose(crate)
		return
	end
	crate.calm = if Police.GetStars(player) == 0 then crate.calm + dt else 0
	if crate.calm > 1 and os.clock() - crate.since > 4 then
		open(crate)
	end
end

local function lie(crate: Crate)
	local now = os.clock()
	if now > crate.endsAt then
		setState(crate, "Open")
		forget(crate)
		return
	end
	local best, bestCar, bestBody, nearest = nil :: Player?, nil :: Model?, nil :: BasePart?, CrateMath.Range
	for _, player in Players:GetPlayers() do
		local car, body = carOf(player)
		if
			car
			and body
			and not car:GetAttribute(Contract.Attributes.Wrecked)
			and math.abs(body.Position.Y - crate.at.Y) < 9
			and CrateMath.mayTake(player.UserId, crate.lostBy, crate.lostAt, now)
			and not Crates.Carrying(player)
		then
			local gap = ((body.Position - crate.at) * FLAT).Magnitude
			if gap < nearest then
				best, bestCar, bestBody, nearest = player, car, body, gap
			end
		end
	end
	if best and bestCar and bestBody then
		take(crate, best, bestCar, bestBody)
	end
end

function Crates.Carrying(player: Player): boolean
	for _, crate in list do
		if crate.carrier == player then
			return true
		end
	end
	return false
end

function Crates.HasRoom(): boolean
	return #list < CrateMath.Most
end

-- Brings one down at `at` (road level) and waits until somebody has it or it is gone.
function Crates.Land(at: Vector3, rank: string?)
	local kind = (rank and CrateMath.kind(rank)) or CrateMath.pick(random:NextNumber())
	local model, box = build(kind.Rank)
	local crate: Crate = {
		kind = kind,
		key = CrateMath.key(kind, random:NextNumber()),
		model = model,
		box = box,
		state = "Falling",
		at = at,
		endsAt = os.clock() + CrateMath.Fall + CrateMath.Life,
		carrier = nil,
		car = nil,
		since = 0,
		calm = 0,
		busted = false,
		lostBy = nil,
		lostAt = 0,
		first = true,
	}
	standOn(crate, at)
	local ground = box.CFrame
	parachute(box, model)
	box.CFrame = ground + Vector3.new(0, 150, 0)
	model:SetAttribute("Rank", kind.Rank)
	model:SetAttribute("State", "Falling")
	CollectionService:AddTag(model, "SupplyCrate")
	model.Parent = folder
	tell("Land", crate, nil)
	TweenService:Create(box, TweenInfo.new(CrateMath.Fall, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = ground })
		:Play()
	task.wait(CrateMath.Fall)
	local chute = model:FindFirstChild("Parachute")
	if chute then
		chute:Destroy()
	end
	setState(crate, "Road")
	table.insert(list, crate)
	while crate.first and table.find(list, crate) do
		task.wait(0.2)
	end
end

function Crates.Start(eventRemote: RemoteEvent, parent: Folder)
	remote, folder = eventRemote, parent
	Police.ChaseEnded:Connect(function(player, result)
		if result == "Busted" then
			for _, crate in list do
				if crate.carrier == player then
					crate.busted = true
				end
			end
		end
	end)
	task.spawn(function()
		local sinceMark = 0
		while true do
			local dt = task.wait(TICK)
			sinceMark += dt
			for _, crate in table.clone(list) do
				if crate.state == "Carried" then
					carry(crate, dt)
				elseif crate.state == "Road" then
					lie(crate)
				end
			end
			if sinceMark > 1 then
				sinceMark = 0
				for _, crate in list do
					if CrateMath.isLoud(crate.kind.Rank) and not crate.first then
						mark(crate)
						break
					end
				end
			end
		end
	end)
end

return Crates
