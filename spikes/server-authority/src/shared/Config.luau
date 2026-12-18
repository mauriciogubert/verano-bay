--!strict
-- Spike car tuning (throwaway; deleted after Phase 1).
-- Chassis axes: X = width, Y = height, Z = length; forward is -Z (LookVector).
return {
	chassisSize = Vector3.new(7.5, 5, 16), -- 16 long x 5 tall x 7.5 wide
	density = 0.7, -- default plastic
	restLength = 2.5,
	wheelRadius = 1.5,
	wheelInset = Vector3.new(0.6, 0, 2.2), -- wheel mounts sit this far in from the chassis corners
	-- Drop test (tools/dropsim.luau): settles in ~0.72 s from 3 studs, 1 bounce, 1.03 studs static sag.
	springK = 20000,
	damperC = 1500,
	gripMu = 1.2, -- sideways grip is capped at load x 1.2
	gripGain = 0.8, -- fraction of sideways velocity removed per step (before the cap)
	maxSteerDeg = 30,
	driveForcePerWheel = 6500, -- rear wheels; top speed ~100 studs/s with the drag below
	rollingResistance = 0.1,
	dragCoefficient = 0.8,
	npcCount = 20,
	npcColumns = 5,
	npcSpacing = 120,
	npcThrottle = 0.6,
	npcSteer = 0.5,
	snapSlackStuds = 4, -- a frame is a snap if the car moves more than speed x dt + this
	logIntervalSeconds = 120,
	serverHzWindowSeconds = 60,
}
