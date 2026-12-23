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

	-- Camera distances by situation (see CameraFeel.zoomKey for which one applies). A roll keeps the distance it
	-- started with. The reference never pulls back in a dive or a mantle, so those use Normal.
	zoom = {
		Normal = { distance = 5.2 }, -- walk, slide, dive, prone, vault, sidestep, backward/handgun sprint, the rest
		Sprint = { distance = 5.6, enter = 0.15, leave = 0.35 }, -- forward sprint: about 0.76x the idle size
		Aim = { distance = 3.7, enter = 0.25, leave = 0.35 }, -- with the aim FOV the head grows 1.65x in place
		Crouch = { distance = 3.7, enter = 0.15, leave = 0.2 }, -- crouch and crouch-walk: the camera comes in
		WallRun = { distance = 4.1, enter = 0.2, leave = 0.3 },
		Climb = { distance = 6.5, enter = 0.2, leave = 0.6 }, -- falling fast; the catch-up after a drop takes 0.6 s
	} :: { [string]: ZoomStop },
	-- The mouse wheel or a pinch moves the camera further out than the distances above, never closer. Aiming ignores it.
	zoomFarthest = 20, -- studs from the head, walking
	zoomNotch = 1.18, -- one wheel notch multiplies the distance by this
	zoomNotchSettle = 0.18,
	-- The distance moves on a critically damped spring that covers 95% of the change in the enter (or leave) time.
	-- zoomSettle is that time in first-order time constants (3: 95%), for CameraFeel.zoomTau.
	zoomSettle = 3,
	climbFallSpeed = 60, -- studs/s; a plain or sprint jump lands at about 53, so only real drops pull back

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

	-- Lag: the reference keeps the walk size within 5% and follows a jump's height almost exactly.
	lagTau = 0.02, -- seconds, X and Z
	lagSideways = 0, -- share of the X/Z trail across the view that is applied: none, a side run keeps its framing
	lagTauY = 0, -- seconds, Y: none, so the head keeps its row in a jump (a lag leaves v * tau at take-off/landing)
	lagMax = 0.6, -- studs the camera may trail the body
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
		farIntensity = 0.06,
		focusDistance = 45,
		inFocusRadius = 70,
		nearIntensity = 0.12,
	},

	-- Body facing (read by WeaponController): a critically damped spring that covers 95% of a turn in these times.
	bodyYawSettle = 0.32, -- facing the travel direction (or the camera while standing still)
	bodyYawAimSettle = 0.18, -- facing the camera (aiming, firing, a grenade in hand, a sidestep)
	bodyYawMaxLag = 180, -- degrees; a safety clamp only (an unarmed back-pedal into a left walk turns 165)
}

return Camera
