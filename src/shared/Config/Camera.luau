--!strict
-- On-foot camera feel (docs/plans/reference-video-2.md section 3). Angles are degrees, times are seconds, distances
-- are studs.

-- One camera distance. `enter` is the time to settle on it, `leave` the time to settle on the normal distance when
-- it ends. The normal distance has neither: going to it uses the leave time of the distance it comes from.
export type ZoomStop = {
	distance: number,
	enter: number?,
	leave: number?,
}

local Camera = {
	baseFov = 70,
	sprintFov = 70, -- the sprint ramp's top; equal to baseFov, so a sprint does not widen the view
	sprintFovFrom = 16, -- studs/s where the sprint ramp starts
	sprintFovTo = 25, -- studs/s where it reaches sprintFov
	aimFovScale = 0.88, -- aiming multiplies the base field of view by this
	fovSpeed = 9, -- per second; the field of view eases by min(1, dt * fovSpeed). A scope's steps come from the weapon

	-- Camera distances by situation (see CameraFeel.zoomKey for which one applies).
	zoom = {
		Normal = { distance = 3.6 }, -- walk, crouch, slide, prone, sidestep and any state not listed
		Sprint = { distance = 5.0, enter = 0.15, leave = 0.35 }, -- sprint and roll
		Aim = { distance = 1.9, enter = 0.25, leave = 0.3 },
		Dive = { distance = 6.0, enter = 0.25, leave = 0.6 },
		WallRun = { distance = 3.0, enter = 0.2, leave = 0.3 },
		Climb = { distance = 4.5, enter = 0.2, leave = 0.35 }, -- Vault (and the mantle), or falling fast
	} :: { [string]: ZoomStop },
	zoomSettle = 3, -- an enter or leave time is this many time constants (3: 95% of the way there)
	climbFallSpeed = 30, -- studs/s

	-- Horizon roll: every term is 0 (the reference never rolls the horizon). The code path stays for tuning.
	rollPerYawRate = 0, -- degrees of roll per degree/second of camera yaw rate
	rollStrafe = 0, -- degrees at full sideways walk speed
	strafeSpeed = 16, -- studs/s that count as full sideways speed
	strafeCap = 1.5, -- the strafe term is clamped to this multiple
	rollSlide = 0,
	rollDrop = 0,
	rollDive = 0,
	rollRoll = 0,
	rollMax = 28,
	rollTau = 0.11,

	lagTau = 0.07,
	lagMax = 2.2, -- studs the camera may trail the body
	lagResetDistance = 12, -- studs; a bigger gap means a teleport

	kickPerRecoilDeg = 1.0,
	kickMax = 8,
	kickYawFraction = 0.3,
	kickDecay = 14, -- per second

	-- Blur: 0 (the reference shows none). The code path stays for tuning.
	sprintBlurSpeed = 23, -- studs/s: a sprint at least this fast, held for sprintBlurDelay, adds blurSprint
	sprintBlurDelay = 0.4,
	blurPerYawRate = 0, -- blur size per degree/second of yaw rate
	blurMax = 6,
	blurSprint = 0,

	dof = {
		farIntensity = 0.22,
		focusDistance = 45,
		inFocusRadius = 70,
		nearIntensity = 0.12,
	},

	-- Body facing (read by WeaponController).
	bodyYawTau = 0.07,
	bodyYawMaxLag = 40,
}

return Camera
