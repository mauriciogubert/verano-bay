--!strict
-- On-foot camera feel (docs/plans/video-look.md). Angles are degrees, times are seconds, distances are studs.

local Camera = {
	baseFov = 84,
	sprintFov = 92,
	aimFovScale = 0.82, -- aiming multiplies the base field of view by this
	fovSpeed = 9, -- per second; the field of view eases by min(1, dt * fovSpeed)

	zoomNormal = 3.6,
	zoomFiring = 3.1,
	zoomSprint = 4.2,
	zoomClimb = 5.6, -- state Vault, or falling faster than climbFallSpeed
	zoomDive = 7.2, -- state Dive: pulled back and above, so the whole body shows head first
	climbFallSpeed = 30, -- studs/s
	zoomTau = 0.14,

	rollPerYawRate = 0.05, -- degrees of roll per degree/second of camera yaw rate
	rollStrafe = 7, -- degrees at full sideways walk speed
	strafeSpeed = 16, -- studs/s that count as full sideways speed
	strafeCap = 1.5, -- the strafe term is clamped to this multiple
	rollSlide = 8,
	rollDrop = 10,
	rollDive = 18,
	rollRoll = 10,
	rollMax = 28,
	rollTau = 0.11,

	lagTau = 0.07,
	lagMax = 2.2, -- studs the camera may trail the body
	lagResetDistance = 12, -- studs; a bigger gap means a teleport

	kickPerRecoilDeg = 0.6,
	kickMax = 2.2,
	kickYawFraction = 0.3,
	kickDecay = 14, -- per second
	fireHold = 0.35, -- how long after a shot the camera stays pushed in

	sprintBlurSpeed = 23, -- studs/s: a sprint at least this fast, held for sprintBlurDelay, adds blurSprint
	sprintBlurDelay = 0.4,
	blurPerYawRate = 1 / 60, -- blur size per degree/second of yaw rate
	blurMax = 6,
	blurSprint = 1.5,

	dof = {
		farIntensity = 0.22,
		focusDistance = 45,
		inFocusRadius = 70,
		nearIntensity = 0.12,
	},

	bodyYawTau = 0.06,
	bodyYawMaxLag = 40,
}

return Camera
