-- Scratch test place only (exotic_test.project.json): stands in for Nafis's SafeZones.
-- Nothing is a safe zone in the test place.
return {
	IsSafe = function(_position: Vector3): boolean
		return false
	end,
}
