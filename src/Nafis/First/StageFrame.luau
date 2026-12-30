--!strict
-- Where the camera has to look so that the hero of a shot stands in the free part of the loading screen:
-- under the title and above the bar, on any screen. Pure arithmetic, nothing of the game in it (tested in
-- tools/stage/check.luau without Studio).
local M = {}

-- The free part, as shares of the loading screen's own 1920 x 1080 canvas (LoadingScreen: the title's
-- subtitle ends at 0.437, the status line starts at 0.845).
M.Top, M.Bottom, M.Side = 0.462, 0.826, 0.07

export type Rect = { x0: number, x1: number, y0: number, y1: number } -- shares of the whole screen, y down

-- The canvas keeps 16:9 and sits in the middle; on a wide screen the cars may use the room beside it.
function M.Free(view: Vector2): Rect
	local scale = math.min(view.X / 1920, view.Y / 1080)
	local high, wide = 1080 * scale / view.Y, 1920 * scale / view.X
	local top = (1 - high) / 2
	local side = math.max((1 - wide) / 2 * 0.6, 0) + M.Side
	return { x0 = side, x1 = 1 - side, y0 = top + high * M.Top, y1 = top + high * M.Bottom }
end

local function aim(yaw: number, pitch: number): CFrame
	return CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
end

-- The box the points fill on the screen: centre and half size, in screen units (-1 .. 1, y up).
local function box(eye: Vector3, turn: CFrame, points: { Vector3 }, tall: number, wide: number): (number, number, number, number)
	local ax, bx, ay, by = math.huge, -math.huge, math.huge, -math.huge
	for _, p in points do
		local q = turn:PointToObjectSpace(p - eye)
		local z = math.max(-q.Z, 0.6)
		local x, y = q.X / z / wide, q.Y / z / tall
		ax, bx, ay, by = math.min(ax, x), math.max(bx, x), math.min(ay, y), math.max(by, y)
	end
	return (ax + bx) / 2, (ay + by) / 2, (bx - ax) / 2, (by - ay) / 2
end
M.Box = box

-- Turns the camera (never rolls it) until the middle of the points is in the middle of the free part.
function M.Look(eye: Vector3, points: { Vector3 }, fov: number, view: Vector2, free: Rect): CFrame
	local tall = math.tan(math.rad(fov) / 2)
	local wide = tall * view.X / view.Y
	local middle = Vector3.new()
	for _, p in points do
		middle += p / #points
	end
	local d = (middle - eye).Unit
	local yaw, pitch = math.atan2(-d.X, -d.Z), math.asin(math.clamp(d.Y, -1, 1))
	local wantX, wantY = free.x0 + free.x1 - 1, 1 - (free.y0 + free.y1)
	for _ = 1, 7 do
		local x, y = box(eye, aim(yaw, pitch), points, tall, wide)
		yaw -= math.atan(x * wide) - math.atan(wantX * wide)
		pitch += math.atan(y * tall) - math.atan(wantY * tall)
		pitch = math.clamp(pitch, -1.2, 1.2)
	end
	return CFrame.new(eye) * aim(yaw, pitch)
end

-- The smallest field of view that keeps the points inside the free part. Works together with Look, because
-- turning the camera changes how large things are at the edge.
function M.Fov(eye: Vector3, points: { Vector3 }, view: Vector2, free: Rect, low: number, high: number): number
	local fov = (low + high) / 2
	for _ = 1, 9 do
		local tall = math.tan(math.rad(fov) / 2)
		local wide = tall * view.X / view.Y
		local turn = M.Look(eye, points, fov, view, free)
		local _, _, w, h = box(eye, turn - turn.Position, points, tall, wide)
		local over = math.max(w / (free.x1 - free.x0), h / (free.y1 - free.y0))
		fov = math.clamp(math.deg(math.atan(tall * over)) * 2, low, high)
	end
	return fov
end

return M
