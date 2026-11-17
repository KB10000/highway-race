-- Pose buffer maths for smoothing server-moved (anchored) city cars on clients.
-- Pure: values are opaque (CFrames in the game, numbers in tests); the caller lerps.
-- Server: CityTraffic steps at STEP. Client: TrafficSmoothing pushes each new server
-- pose with its arrival time and renders a little in the past (DELAY), lerping
-- between the two samples around that time. No extrapolation: past the newest
-- sample the car holds still.

local TrafficInterp = {}

TrafficInterp.STEP = 1 / 20 -- CityTraffic server step (seconds)
TrafficInterp.DELAY = TrafficInterp.STEP * 1.8 -- render this far behind the newest pose
TrafficInterp.MAX_SAMPLES = 8

local SMOOTH = 0.15 -- how fast sample times follow arrival jitter (0 = fixed spacing)

export type Sample = { t: number, v: any }

-- Adds a server pose that arrived at `now`. Arrival times are jittery, so a sample
-- that arrives about one step after the previous one is timed one step later, nudged a
-- little toward its real arrival. After a long gap (the car was standing still, so
-- nothing replicated) a hold sample keeps it still until just before the new pose.
function TrafficInterp.Push(buffer: { Sample }, now: number, value: any, step: number)
	local last = buffer[#buffer]
	local t = now
	if last then
		local expected = last.t + step
		local err = now - expected
		if err > step * 2 then
			table.insert(buffer, { t = now - step, v = last.v })
		else
			t = math.max(expected + err * SMOOTH, last.t + step * 0.25)
		end
	end
	table.insert(buffer, { t = t, v = value })
	while #buffer > TrafficInterp.MAX_SAMPLES do
		table.remove(buffer, 1)
	end
end

-- The two values to lerp between at `renderTime` and the blend (0..1).
-- Drops samples that are no longer needed. Returns nil for an empty buffer.
function TrafficInterp.Sample(buffer: { Sample }, renderTime: number): (any, any, number)
	local n = #buffer
	if n == 0 then
		return nil, nil, 0
	end
	while #buffer > 2 and buffer[2].t <= renderTime do
		table.remove(buffer, 1)
	end
	n = #buffer
	local first = buffer[1]
	if renderTime <= first.t then
		return first.v, first.v, 0
	end
	for i = 1, n - 1 do
		local a, b = buffer[i], buffer[i + 1]
		if renderTime < b.t then
			local span = b.t - a.t
			local alpha = if span > 0 then math.clamp((renderTime - a.t) / span, 0, 1) else 1
			return a.v, b.v, alpha
		end
	end
	local newest = buffer[n]
	return newest.v, newest.v, 0
end

return TrafficInterp
