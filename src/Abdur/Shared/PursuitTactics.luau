--!strict
-- How police cars work together round a player (Abdur 2026-12-23: "know how to box a player in,
-- crash into him, block his path ... instead of phasing through everything and shoving").
-- Pure maths, no Roblox APIs, so Lune can simulate whole chases (Dev/tests/PursuitTactics.spec).
--
-- Everything is in the player's own frame: x = studs to their right, y = studs ahead of them.
--
--   Chase    cruisers hold formation and take turns attacking (Bump, Slam, Pit)
--   Form     they spread to the front, the sides and the rear while everyone keeps moving
--   Squeeze  the front car brakes, the others close in: a rolling road block
--   Pin      the player is slow or has crashed: straight to a tight box

local PursuitTactics = {}

export type Tactics = {
	BoxEvery: { number },
	FormTime: number,
	SqueezeTime: number,
	BoxBrake: number,
	BoxMinSpeed: number,
	FormFrontGap: number,
	FormSideGap: number,
	FormRearGap: number,
	TightFrontGap: number,
	TightSideGap: number,
	TightRearGap: number,
	ReadyWithin: number,
	HoldClosing: number,
	BumpClosing: number,
	SlamExtra: number,
	Attackers: { number },
	BumpFromStars: number,
	SlamFromStars: number,
	PitFromStars: number,
}
export type State = {
	phase: string, -- "Chase" | "Form" | "Squeeze" | "Pin"
	since: number,
	nextBox: number,
	startSpeed: number,
}
export type Slot = { role: string, x: number, y: number }
export type Size = { halfWidth: number, halfLength: number }

function PursuitTactics.new(now: number): State
	return { phase = "Chase", since = now, nextBox = now + 4, startSpeed = 0 }
end

local function enter(state: State, phase: string, now: number, speed: number)
	state.phase, state.since, state.startSpeed = phase, now, speed
end

-- One police tick. `near` = cruisers close enough to take part, `placed` = how many of them are
-- in their slots, `frontPlaced` = the front one is, `slow` = the player slowed, spun or crashed.
function PursuitTactics.step(
	config: Tactics,
	state: State,
	now: number,
	stars: number,
	near: number,
	placed: number,
	frontPlaced: boolean,
	slow: boolean,
	playerSpeed: number
)
	local every = config.BoxEvery[math.clamp(stars, 1, #config.BoxEvery)]
	local held = now - state.since
	if slow then
		if state.phase ~= "Pin" then
			enter(state, "Pin", now, playerSpeed)
		end
	elseif state.phase == "Pin" then
		-- Got away: a moment of plain chasing before they try again.
		enter(state, "Chase", now, playerSpeed)
		state.nextBox = now + every * 0.5
	elseif near < 1 then
		if state.phase ~= "Chase" then
			enter(state, "Chase", now, playerSpeed)
			state.nextBox = now + every * 0.5
		end
	elseif state.phase == "Chase" then
		if now >= state.nextBox then
			enter(state, "Form", now, playerSpeed)
		end
	elseif state.phase == "Form" then
		-- One car in front is a block already: don't wait long for stragglers.
		if frontPlaced and (placed >= math.min(near, 2) or held > config.FormTime * 0.5) then
			enter(state, "Squeeze", now, playerSpeed)
		elseif held > config.FormTime then
			enter(state, "Chase", now, playerSpeed)
			state.nextBox = now + every * 0.6
		end
	elseif held > config.SqueezeTime then
		enter(state, "Chase", now, playerSpeed)
		state.nextBox = now + every
	end
end

-- Where the front car's speed is heading during a squeeze (studs/s): down steadily.
function PursuitTactics.boxSpeed(config: Tactics, state: State, now: number): number
	return math.max(config.BoxMinSpeed, state.startSpeed - (now - state.since) * config.BoxBrake)
end

-- The places to fill for `count` cruisers, most important first. `openSide` is the side the
-- player could escape to (-1 left, 1 right); a wall or kerb guards the other one. `lead` pushes
-- the front car further out (network delay: the player's own screen is a little ahead).
function PursuitTactics.slots(
	config: Tactics,
	phase: string,
	count: number,
	player: Size,
	cop: Size,
	openSide: number,
	lead: number
): { Slot }
	local tight = phase ~= "Form"
	local side = player.halfWidth + cop.halfWidth + (if tight then config.TightSideGap else config.FormSideGap)
	local front = player.halfLength
		+ cop.halfLength
		+ (if tight then config.TightFrontGap else config.FormFrontGap)
		+ lead
	local rear = player.halfLength + cop.halfLength + (if tight then config.TightRearGap else config.FormRearGap)
	local all = {
		{ role = "Front", x = 0, y = front },
		{ role = "Rear", x = 0, y = -rear },
		{ role = "Side", x = side * openSide, y = 1 },
		{ role = "Side", x = -side * openSide, y = 1 },
		{ role = "Corner", x = side * openSide, y = -rear - 3 },
		{ role = "Corner", x = -side * openSide, y = -rear - 3 },
	}
	local result = {}
	for i = 1, math.min(count, #all) do
		result[i] = all[i]
	end
	return result
end

-- Slot index per cruiser. `cops` are { x, y }. Every slot in the list gets filled (it is as
-- long as the number of cruisers); the way round the player counts, not the straight line.
function PursuitTactics.assign(cops: { { number } }, slots: { Slot }): { [number]: number }
	local options = {}
	for i, c in cops do
		for j, s in slots do
			local cost = math.sqrt((c[1] - s.x) ^ 2 + (c[2] - s.y) ^ 2)
			if c[1] * s.x < 0 then
				cost += 12 -- has to go round to the other side
			end
			table.insert(options, { i = i, j = j, cost = cost })
		end
	end
	table.sort(options, function(a, b)
		if a.cost ~= b.cost then
			return a.cost < b.cost
		end
		return a.i * 100 + a.j < b.i * 100 + b.j
	end)
	local result: { [number]: number }, taken: { [number]: boolean } = {}, {}
	for _, option in options do
		if not result[option.i] and not taken[option.j] then
			result[option.i] = option.j
			taken[option.j] = true
		end
	end
	return result
end

-- In its place? The front car counts as soon as it is clear of the player's bumper.
function PursuitTactics.ready(config: Tactics, slot: Slot, x: number, y: number): boolean
	local short = if slot.role == "Front" then config.FormFrontGap - 2 else config.ReadyWithin
	return math.abs(x - slot.x) < config.ReadyWithin and y > slot.y - short and y < slot.y + config.ReadyWithin
end

-- Never drive through the player to reach a slot: swing out beside them first. Returns the
-- point to aim at now.
function PursuitTactics.approach(
	x: number,
	y: number,
	slotX: number,
	slotY: number,
	player: Size,
	cop: Size
): (number, number)
	local clearX = player.halfWidth + cop.halfWidth + 2.5
	local clearY = player.halfLength + cop.halfLength + 1.5
	local crosses = (y < clearY and slotY >= clearY) or (y > -clearY and slotY <= -clearY)
	local otherSide = math.abs(y) < clearY and x * slotX < 0 and math.abs(slotX) > 1
	if otherSide then
		-- Alongside but wanted on the other side: drop back behind them first.
		return x, -clearY - 6
	end
	if crosses then
		local side = if x >= 0 then 1 else -1
		if math.abs(x) < clearX - 1.5 then
			-- Not beside them yet: move over before passing.
			local hold = if y < 0 then math.min(y + 6, -clearY) else math.max(y - 6, clearY)
			return side * clearX, if math.abs(y) < clearY then y else hold
		end
		return side * clearX, slotY
	end
	return slotX, slotY
end

-- Really in front (not still beside the bumper): only then may the front car hold the player up.
function PursuitTactics.inFront(x: number, y: number, player: Size, cop: Size): boolean
	return y > player.halfLength + cop.halfLength - 1 and math.abs(x) < player.halfWidth + 1.5
end

-- Close enough to its place round a (nearly) stopped car to stop shuffling and park.
function PursuitTactics.parked(errorX: number, errorY: number, playerSpeed: number): boolean
	return math.abs(playerSpeed) < 12 and math.abs(errorX) < 2.5 and math.abs(errorY) < 4
end

-- The attack a cruiser tries next, or nil. `roll` is 0..1.
function PursuitTactics.pickAttack(config: Tactics, stars: number, roll: number): string?
	if stars >= config.PitFromStars and roll < 0.45 then
		return "Pit"
	elseif stars >= config.SlamFromStars and roll < 0.75 then
		return "Slam"
	elseif stars >= config.BumpFromStars then
		return "Bump"
	end
	return nil
end

-- Where to aim for an attack, and whether it is lined up (then `pushing` starts the hit).
function PursuitTactics.attack(
	mode: string,
	pushing: boolean,
	side: number,
	x: number,
	y: number,
	player: Size,
	cop: Size
): (number, number, boolean)
	local beside = player.halfWidth + cop.halfWidth
	if mode == "Bump" then
		return 0, -(player.halfLength + cop.halfLength) + 2.5, true
	end
	-- Pit: front bumper level with the rear wheel. Slam: door to door.
	local along = if mode == "Pit" then -(player.halfLength + cop.halfLength) * 0.55 else 0
	if pushing then
		return side * (beside - 5), along, true
	end
	local lineX = side * (beside + 1.2)
	return lineX, along, math.abs(y - along) < 4.5 and math.abs(x - lineX) < 2.5
end

-- The same boxes as `gap` below, both ways at once: studs apart sideways and lengthways (under 0 =
-- overlapping that way) and which side the second one is on.
function PursuitTactics.gaps(x: number, y: number, yaw: number, own: Size, other: Size): (number, number, number, number)
	local c, s = math.abs(math.cos(yaw)), math.abs(math.sin(yaw))
	local gapX = math.abs(x) - own.halfWidth - (other.halfWidth * c + other.halfLength * s)
	local gapY = math.abs(y) - own.halfLength - (other.halfLength * c + other.halfWidth * s)
	return gapX, gapY, if x >= 0 then 1 else -1, if y >= 0 then 1 else -1
end

-- Gap between the player's box and a cruiser's, and the way out of it (unit vector from the
-- player to the cruiser along the axis they are apart on). `yaw` = the cruiser's heading
-- relative to the player's.
function PursuitTactics.gap(x: number, y: number, yaw: number, player: Size, cop: Size): (number, number, number)
	local c, s = math.abs(math.cos(yaw)), math.abs(math.sin(yaw))
	local gapX = math.abs(x) - player.halfWidth - (cop.halfWidth * c + cop.halfLength * s)
	local gapY = math.abs(y) - player.halfLength - (cop.halfLength * c + cop.halfWidth * s)
	if gapX > gapY then
		return gapX, if x >= 0 then 1 else -1, 0
	end
	return gapY, 0, if y >= 0 then 1 else -1
end

-- Fastest a cruiser may close the last bit of `gap` (studs/s): a chosen hit speed while it is
-- attacking, otherwise it rolls up and stops against the car instead of pushing it along.
function PursuitTactics.closingLimit(config: Tactics, gap: number, hitSpeed: number?): number
	if hitSpeed then
		return hitSpeed + math.max(gap - 1, 0) * 6
	end
	if gap < 0 then
		return gap * 6 -- ended up overlapping: ease back out
	end
	return math.max(gap - 0.5, 0) * config.HoldClosing
end

return PursuitTactics
