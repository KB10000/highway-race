-- Tuning for the player car, traffic, near misses and crashes.
-- Speeds are in mph; scripts convert with Shared.Units.

return {
	Player = {
		Size = Vector3.new(7, 2.2, 15), -- collision box (studs)
		MaxSpeedMph = 170,
		ReverseMph = 25,
		AccelMph = 40, -- mph gained per second at low speed (tapers near top speed)
		BrakeMph = 120, -- mph lost per second while braking
		CoastMph = 10, -- mph lost per second off throttle
		SteerRateLow = 2.2, -- yaw rate (rad/s) at low speed
		SteerRateHigh = 0.8, -- yaw rate (rad/s) at top speed, for stable lane changes
		SteerFullMph = 20, -- below this, steering fades out (no turning on the spot)
		StraightenRate = 4, -- how fast the car lines up with the road when you let go of steering
		GripAccel = 350, -- studs/s^2 the drive force can apply (arcade grip)
		Colors = {
			Color3.fromRGB(214, 40, 40),
			Color3.fromRGB(30, 110, 220),
			Color3.fromRGB(245, 180, 20),
			Color3.fromRGB(40, 170, 90),
			Color3.fromRGB(150, 60, 200),
			Color3.fromRGB(235, 235, 235),
		},
	},

	Traffic = {
		Size = Vector3.new(7, 2.6, 14),
		-- Each lane has one speed so traffic never rear-ends itself: lane 1 (left) is
		-- fastest, the last lane slowest.
		FastLaneMph = 70,
		SlowLaneMph = 45,
		PerPlayer = 26, -- cars kept in each player's window
		SpawnAhead = 1400, -- studs ahead of the player where new cars appear
		DespawnAhead = 1700,
		DespawnBehind = 500,
		MinGap = 70, -- studs between cars in the same lane
		PlayerClearance = 90, -- never spawn this close to a player car
		Colors = {
			Color3.fromRGB(120, 120, 125),
			Color3.fromRGB(200, 200, 205),
			Color3.fromRGB(25, 25, 30),
			Color3.fromRGB(110, 30, 30),
			Color3.fromRGB(30, 50, 100),
			Color3.fromRGB(70, 90, 70),
			Color3.fromRGB(180, 160, 120),
		},
	},

	NearMiss = {
		MinPlayerMph = 50, -- no near misses below this speed
		MaxEdgeGap = 8, -- studs between the two cars' sides to count
		CrashGrace = 1.5, -- seconds after a crash with no near misses
	},

	Crash = {
		Cooldown = 1, -- seconds between crashes
		SpeedKeep = 0.25, -- fraction of speed kept after hitting a car
		BarrierLateralMph = 18, -- sideways speed into a barrier that counts as a crash
		BarrierScrapeKeep = 0.985, -- per-touch speed kept while scraping a barrier
	},
}
