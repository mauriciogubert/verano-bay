--!strict
-- R6 keyframe clips (docs/plans/reference-video-2.md section 1, measured from the reference video).
-- All angles are degrees in Rig6's anatomical space. A clip is { length, loop, stride?, keys }, where a key
-- is { t, ease, pose } and `ease` shapes the segment that starts at the key. A joint a clip leaves out is
-- not driven by it. Cycles (Walk, Run, WalkBack, RunBack, Strafe*, CrouchWalk, the *Sprint holds, Crawl) have
-- length 1: the player maps a distance-driven phase 0..1 onto it, and `stride` is the studs travelled per cycle
-- (stride = speed * cycle seconds).
-- Most keys use the "cubic" ease (Sampler: a spline through the neighbouring keys), so a limb only stops at
-- a real extreme or hold. "out" and "linear" keys are deliberate snaps (draws, takeoffs, the landing dip).
-- Notes on how the plan's wording maps to joint fields:
--   * An arm "yaw inward" is a sideways swing of the raised arm: a negative roll (roll + = out).
--   * "Right" in a cycle's first key means the right leg is the forward one.
--   * Clips named *Right / *Left are mirrors: WallRunRight has the wall on the right, SidestepRight steps right.
--   * RevolverIdle is ADDITIVE (offsets on the revolver hold); PistolDraw, RevolverDraw and GrenadeThrow are
--     upper-body one-shots the AnimController lays over the hold.

local Rig6 = require("./Rig6")
local Stance = require("./Stance")

export type Pose = Rig6.Pose
export type Key = { t: number, ease: string, pose: Pose }
export type Clip = { length: number, loop: boolean, stride: number?, keys: { Key } }

local function key(t: number, ease: string, pose: Pose): Key
	return { t = t, ease = ease, pose = pose }
end

-- An 8-phase gait cycle: 9 keys at the eighths (contact, down, passing, up, then the mirror), the last
-- equal to the first. In the first half the right leg is forward at t = 0; the second half swaps the legs
-- and negates the root yaw and roll. Arms swing opposite their own-side leg and lag it by armLag cycles (keep
-- it 0: a lag puts the arm extremes between keys, which clips the swing and flattens its peaks).
-- `kick` is the push-off leg one eighth after its contact: past legBack it follows through behind the body
-- (the R6 leg has no knee, so the kick is the whole leg) before it whips forward through legPass.
-- The arms spread armRoll, plus armRollBack scaled by how far back the arm is (most at the back peak).
type Gait = {
	legFwd: number,
	legBack: number,
	kick: number,
	legPass: number,
	legLift: number,
	armFwd: number,
	armBack: number,
	armRoll: number,
	armRollBack: number,
	rootPitch: number,
	yawAmp: number,
	rollAmp: number,
	bobDown: number,
	bobUp: number,
	neckPitch: number,
	armLag: number,
}

local function gait(g: Gait): { Key }
	-- "Back" is the lower arm pitch, so RunBack (whose armFwd / armBack names are swapped) splays the arm that
	-- really swings back.
	local high, low = math.max(g.armFwd, g.armBack), math.min(g.armFwd, g.armBack)
	local function armRoll(pitch: number): number
		local back = if high > low then (high - pitch) / (high - low) else 0
		return g.armRoll + g.armRollBack * back
	end
	local function at(i: number): Key
		local j = i % 8
		local half = j // 4
		local sign = if half == 0 then 1 else -1
		local phase = j % 4
		local lead: number -- the leg that is forward in this half
		local trail: number
		local yaw: number
		local roll: number
		local y: number
		if phase == 0 then
			lead, trail, yaw, roll, y = g.legFwd, g.legBack, g.yawAmp, 0, 0
		elseif phase == 1 then
			lead, trail, yaw, roll, y = g.legFwd * 0.55, g.kick, g.yawAmp * 0.6, g.rollAmp, -g.bobDown
		elseif phase == 2 then
			lead, trail, yaw, roll, y = 0, g.legPass, 0, g.rollAmp * 0.5, 0
		else
			lead, trail, yaw, roll, y = g.legBack * 0.6, g.legFwd * 0.7 + g.legLift, -g.yawAmp * 0.6, 0, g.bobUp
		end
		local rightLeg = if half == 0 then lead else trail
		local leftLeg = if half == 0 then trail else lead
		local rootYaw = yaw * sign
		-- The right arm is back when the right leg is forward (t = 0), one lag later; the left is half a cycle on.
		local swing = (1 - math.cos(2 * math.pi * (j / 8 - g.armLag))) / 2
		local rightArm = g.armBack + (g.armFwd - g.armBack) * swing
		local leftArm = g.armFwd + (g.armBack - g.armFwd) * swing
		return key(i / 8, "cubic", {
			root = { pitch = g.rootPitch, roll = roll * sign, yaw = rootYaw, pos = Vector3.new(0, y, 0) },
			neck = { pitch = g.neckPitch, yaw = -0.6 * rootYaw },
			rightLeg = { pitch = rightLeg },
			leftLeg = { pitch = leftLeg },
			rightArm = { pitch = rightArm, roll = armRoll(rightArm) },
			leftArm = { pitch = leftArm, roll = armRoll(leftArm) },
		})
	end
	local keys: { Key } = {}
	for i = 0, 8 do
		table.insert(keys, at(i))
	end
	return keys
end

-- Sideways step cycle. Per quarter key (t 0, 0.25, 0.5, 0.75) the legs' { roll, pitch }; the eighth keys are
-- the average of their neighbours. `mirror` swaps the limbs and negates the root roll and yaw and neck yaw.
local STRAFE_RIGHT_LEG = { { 22, 6 }, { 8, 0 }, { -4, -4 }, { 8, 10 } }
local STRAFE_LEFT_LEG = { { -4, -4 }, { 8, 10 }, { 20, 6 }, { 8, 0 } }
local STRAFE_ARM_PITCH = { 8, -8, 8, -8 } -- right arm; the left arm is opposite
local STRAFE_BOB = { 0, -0.05, 0, 0.04, 0, -0.05, 0, 0.04 }

local function strafeKeys(mirror: boolean): { Key }
	local function legAt(list: { { number } }, j: number, field: number): number
		if j % 2 == 0 then
			return list[j // 2 + 1][field]
		end
		return (list[(j - 1) // 2 + 1][field] + list[((j + 1) // 2) % 4 + 1][field]) / 2
	end
	local keys: { Key } = {}
	for i = 0, 8 do
		local j = i % 8
		local sign = if mirror then -1 else 1
		local arm = if j % 2 == 0 then STRAFE_ARM_PITCH[j // 2 + 1] else 0
		local right = { pitch = legAt(STRAFE_RIGHT_LEG, j, 2), roll = legAt(STRAFE_RIGHT_LEG, j, 1) }
		local left = { pitch = legAt(STRAFE_LEFT_LEG, j, 2), roll = legAt(STRAFE_LEFT_LEG, j, 1) }
		local rightArm = { pitch = arm, roll = 3 }
		local leftArm = { pitch = -arm, roll = 3 }
		table.insert(
			keys,
			key(i / 8, "cubic", {
				-- Upright like the walk; the travel lean adds the bank into the step.
				root = { pitch = 0, roll = 4 * sign, yaw = -10 * sign, pos = Vector3.new(0, STRAFE_BOB[j + 1], 0) },
				neck = { yaw = 6 * sign },
				rightLeg = if mirror then left else right,
				leftLeg = if mirror then right else left,
				rightArm = if mirror then leftArm else rightArm,
				leftArm = if mirror then rightArm else leftArm,
			})
		)
	end
	return keys
end

-- A hold clip's arms over one cycle: pitch bobs by +-bob twice a cycle (up at 0.25 and 0.75, with Run's bob).
-- A nil `left` leaves the left arm to the base clip.
local function holdKeys(right: Rig6.Angles, left: Rig6.Angles?, bob: number): { Key }
	local function at(t: number, delta: number): Key
		local leftArm: Rig6.Angles? = nil
		if left ~= nil then
			leftArm = { pitch = (left.pitch or 0) + delta, roll = left.roll, yaw = left.yaw }
		end
		return key(t, "cubic", {
			rightArm = { pitch = (right.pitch or 0) + delta, roll = right.roll, yaw = right.yaw },
			leftArm = leftArm,
		})
	end
	return { at(0, -bob), at(0.25, bob), at(0.5, -bob), at(0.75, bob), at(1, -bob) }
end

local Clips: { [string]: Clip } = {}

do
	-- Idle: torso and neck exactly upright, the arms hanging barely off the body. A 2 s breath seen from behind:
	-- the chest rises 0.05 studs and the arms come in 1.5 degrees on the inhale (roll 4.5 -> 3), no fore-aft.
	local function idleKey(t: number, arm: number, rise: number): Key
		return key(t, "cubic", {
			root = { pitch = 0, pos = Vector3.new(0, rise, 0) },
			neck = { pitch = 0 },
			rightLeg = { pitch = 0, roll = 3 },
			leftLeg = { pitch = 0, roll = 3 },
			rightArm = { pitch = 0, roll = arm },
			leftArm = { pitch = 0, roll = arm },
		})
	end
	Clips.Idle = {
		length = 2,
		loop = true,
		keys = { idleKey(0, 4.5, 0), idleKey(1, 3, 0.05), idleKey(2, 4.5, 0) },
	}
end

-- Walk: a 1.05 s cycle at walk speed 16, upright, arms swinging +32 / -36 in opposition with no spread.
Clips.Walk = {
	length = 1,
	loop = true,
	stride = 17,
	keys = gait({
		legFwd = 28,
		legBack = -28,
		kick = -28,
		legPass = 4,
		legLift = 4,
		armFwd = 32,
		armBack = -36,
		armRoll = 0,
		armRollBack = 0,
		rootPitch = 0,
		yawAmp = 2,
		rollAmp = 2,
		bobDown = 0.05,
		bobUp = 0.05,
		neckPitch = 0,
		armLag = 0,
	}),
}

-- Run (sprint): a 0.5 s cycle at sprint speed 25. The arms pump hard (the forward hand reaches beside the head,
-- the back arm points down-back), splaying 15 forward and 30 at the back peak; the torso twists with the arms (the
-- shoulder of the back-swinging arm comes back), the push-off leg kicks out nearly flat behind, and the torso
-- leans 12 here plus the travel lean (about 18 in all).
Clips.Run = {
	length = 1,
	loop = true,
	stride = 12.5,
	keys = gait({
		legFwd = 45,
		legBack = -60,
		kick = -65, -- with the body pitched forward this puts the back leg near level with the ground
		legPass = -10,
		legLift = 10,
		armFwd = 130,
		armBack = -50,
		armRoll = 15,
		armRollBack = 15,
		rootPitch = 12,
		yawAmp = -20, -- negative: the twist follows the arms, not the legs
		rollAmp = 3,
		bobDown = 0.12,
		bobUp = 0.12,
		neckPitch = 12, -- a positive neck pitch looks up: it gives the lean back so the head looks ahead
		armLag = 0,
	}),
}

-- WalkBack: the walk backwards, a 1.0 s cycle at walk speed, arms +-30. The arm names are swapped on purpose:
-- at t = 0 the right leg is back, so the right arm must be forward (each arm opposite its own-side leg).
Clips.WalkBack = {
	length = 1,
	loop = true,
	stride = 16,
	keys = gait({
		legFwd = -28,
		legBack = 28,
		kick = 21,
		legPass = -6,
		legLift = 0,
		armFwd = -30,
		armBack = 30,
		armRoll = 0,
		armRollBack = 0,
		rootPitch = 0,
		yawAmp = 2,
		rollAmp = 2,
		bobDown = 0.05,
		bobUp = 0.05,
		neckPitch = 0,
		armLag = 0,
	}),
}

-- RunBack: the sprint pump while back-pedalling (reference r5a_041 49.6-50.9): a 0.5 s cycle at 20 studs/s.
-- The arm names are swapped like WalkBack's (the right arm is forward while the right leg is back, t = 0); the
-- positive yawAmp still brings the back-swinging arm's shoulder back.
Clips.RunBack = {
	length = 1,
	loop = true,
	stride = 10,
	keys = gait({
		legFwd = -35,
		legBack = 40,
		kick = 30,
		legPass = 5,
		legLift = 0,
		armFwd = -50,
		armBack = 115,
		armRoll = 15,
		armRollBack = 15,
		rootPitch = 6,
		yawAmp = 22,
		rollAmp = 3,
		bobDown = 0.1,
		bobUp = 0.1,
		neckPitch = 6,
		armLag = 0,
	}),
}

-- Strafes: only seen while the body faces the camera (aiming, firing, a grenade): sideways steps.
Clips.StrafeRight = { length = 1, loop = true, stride = 8, keys = strafeKeys(false) }
Clips.StrafeLeft = { length = 1, loop = true, stride = 8, keys = strafeKeys(true) }

-- Sprint holds (arms only, played on the run's phase).
do
	-- The pistol stays forward, bobbing by the stance's pump with the steps. The free left arm hangs close and
	-- swings small (a one-handed sidearm run: +20 / -22, spread 8; ref6 93.9-94.7), never the run clip's full
	-- pump; it is forward at t = 0, when the right leg is. The revolver run shares it.
	local LEFT_PITCH = { 20, -2, -22, -2, 20 } -- at t 0, 0.25, 0.5, 0.75, 1
	local keys = holdKeys(
		{ pitch = Stance.PISTOL_SPRINT.pitch, roll = Stance.PISTOL_SPRINT.roll },
		nil,
		Stance.PISTOL_SPRINT.pump
	)
	for i, k in keys do
		k.pose.leftArm = { pitch = LEFT_PITCH[i], roll = 8 }
	end
	Clips.PistolSprint = { length = 1, loop = true, keys = keys }

	-- The revolver stays up, a little lower, rocking +-rock with each step; the free left arm swings as small and
	-- low as the pistol's (ref6 55.0-57.0, r5 359.1-360.5), never the run clip's full pump.
	local revolverKeys = holdKeys(
		{ pitch = Stance.REVOLVER_SPRINT.pitch, roll = Stance.REVOLVER_SPRINT.roll },
		nil,
		Stance.REVOLVER_SPRINT.rock
	)
	for i, k in revolverKeys do
		k.pose.leftArm = { pitch = LEFT_PITCH[i], roll = 8 }
	end
	Clips.RevolverSprint = { length = 1, loop = true, keys = revolverKeys }
end

do
	-- Rifle high carry: the gun across the chest, muzzle up-forward (the grip turns it); the left arm pumps with
	-- the stride, forward while the right leg is (t = 0, as the run's left arm).
	local hold = Stance.RIFLE_SPRINT
	local function rifleKey(t: number, bob: number, left: number): Key
		return key(t, "cubic", {
			rightArm = { pitch = hold.pitch + bob, roll = hold.roll },
			leftArm = { pitch = left, roll = hold.leftRoll },
		})
	end
	local mid = (hold.leftFwd + hold.leftBack) / 2
	Clips.RifleSprint = {
		length = 1,
		loop = true,
		keys = {
			rifleKey(0, -hold.bob, hold.leftFwd),
			rifleKey(0.25, hold.bob, mid),
			rifleKey(0.5, -hold.bob, hold.leftBack),
			rifleKey(0.75, hold.bob, mid),
			rifleKey(1, -hold.bob, hold.leftFwd),
		},
	}
end

-- Gun draws (right arm only, laid over the hold; the last key is the hold itself).
Clips.PistolDraw = {
	length = 0.6,
	loop = false,
	-- A low-forward rise, not the revolver's arm overhead: the arm comes out low (about 50 for 0.2 s), rises to just
	-- past level (106 at 0.45) and settles on the hold at 0.6. The muzzle flick is the gun on the wrist (Stance).
	keys = {
		key(0, "out", { rightArm = { pitch = 30, roll = 5 } }),
		key(0.1, "cubic", { rightArm = { pitch = 50, roll = 0 } }), -- low-forward, pistol level
		key(0.2, "cubic", { rightArm = { pitch = 62, roll = -4 } }),
		key(0.32, "cubic", { rightArm = { pitch = 98, roll = -8 } }),
		key(0.45, "sine", { rightArm = { pitch = 106, roll = -8 } }), -- top of the rise
		key(0.6, "linear", { rightArm = { pitch = 90, roll = -10 } }), -- the hold
	},
}

Clips.RevolverDraw = {
	length = 0.4,
	loop = false,
	-- The arm sweeps 30 -> 90 -> 150 in one arc with a small overshoot, then settles beside the head.
	keys = {
		key(0, "cubic", { rightArm = { pitch = 30, roll = 5 } }),
		key(0.15, "cubic", { rightArm = { pitch = 90, roll = 8 } }),
		key(0.3, "sine", { rightArm = { pitch = 156, roll = 9 } }),
		key(0.4, "linear", { rightArm = { pitch = Stance.REVOLVER_UP.pitch, roll = Stance.REVOLVER_UP.roll } }),
	},
}

-- ADDITIVE: the revolver's idle wobble, rising over 0.9 s and falling over 1.5 s, +-5 degrees, the muzzle
-- wandering 10 degrees sideways.
Clips.RevolverIdle = {
	length = 2.4,
	loop = true,
	keys = {
		key(0, "cubic", { rightArm = { pitch = -5, roll = -5 } }),
		key(0.9, "cubic", { rightArm = { pitch = 5, roll = 5 } }),
		key(2.4, "cubic", { rightArm = { pitch = -5, roll = -5 } }),
	},
}

do
	-- Grenade throw, an underarm windmill of 1.15 s from LocalThrowAt / ThrowAt. The grenade leaves the hand at
	-- 0.65 s (Stance.THROW_RELEASE). Root yaw is the torso twist of the follow-through (added to the stance).
	local function throwKey(t: number, right: { number }, left: { number }, yaw: number): Key
		return key(t, "cubic", {
			root = { yaw = yaw },
			rightArm = { pitch = right[1], roll = right[2] },
			leftArm = { pitch = left[1], roll = left[2] },
		})
	end
	local hold = Stance.GRENADE_RIGHT
	local rest = { Stance.REST.pitch, Stance.REST.roll }
	Clips.GrenadeThrow = {
		length = 1.15,
		loop = false,
		keys = {
			throwKey(0, { hold.pitch, hold.roll }, rest, 0),
			throwKey(0.1, { 120, 60 }, rest, 0), -- tilts out
			throwKey(0.25, { 10, 90 }, rest, 0), -- out sideways, level
			throwKey(0.4, { -45, 15 }, rest, 0), -- down and back
			throwKey(0.5, { -45, 15 }, rest, 0),
			throwKey(0.6, { 40, 5 }, rest, 0), -- swinging through down-forward
			throwKey(0.7, { 90, 0 }, rest, 3), -- level forward: released at 0.65
			throwKey(0.95, { 135, 0 }, { -40, 10 }, 15), -- follow-through, left arm back, torso twisted left
			throwKey(1.15, { hold.pitch, hold.roll }, rest, 0),
		},
	}
end

-- Jump: timed from takeoff (AnimController samples it at the time since the jump). The right arm swings up
-- forward (hand just above the shoulder) at 0.15 with the left back and the right leg trailing, both arms open
-- into a T at 0.34 (the right arm about 20 forward and level, the left about 10 low and slightly back) and stay
-- spread through touchdown at about 0.55; the landing fade lowers them. The pose holds to 0.7 so AirDown only shows
-- on longer air time. The "out" key snaps the reach open.
local function airKey(
	t: number,
	ease: string,
	right: Rig6.Angles,
	left: Rig6.Angles,
	rightLeg: number,
	leftLeg: number
): Key
	return key(t, ease, {
		root = { pitch = 2 },
		neck = { pitch = 0 },
		rightArm = right,
		leftArm = left,
		rightLeg = { pitch = rightLeg },
		leftLeg = { pitch = leftLeg },
	})
end

do
	local tRight: Rig6.Angles = { pitch = 80, roll = 70 }
	local tLeft: Rig6.Angles = { pitch = -30, roll = 78 }
	local tLeftLow: Rig6.Angles = { pitch = -30, roll = 62 } -- the left sags about 25 by touchdown
	Clips.AirUp = {
		length = 0.7,
		loop = false,
		keys = {
			airKey(0, "cubic", { pitch = 15, roll = 10 }, { pitch = -8, roll = 8 }, -30, 0), -- takeoff: arms still low
			airKey(0.15, "cubic", { pitch = 120, roll = 30 }, { pitch = -30, roll = 12 }, -30, 0), -- reach
			airKey(0.25, "out", { pitch = 120, roll = 30 }, { pitch = -28, roll = 18 }, -15, 0), -- snap open
			airKey(0.34, "cubic", tRight, tLeft, 0, 0), -- T
			airKey(0.42, "cubic", tRight, tLeft, 0, 0), -- T held
			airKey(0.55, "cubic", tRight, tLeftLow, 0, 0), -- touchdown, still spread
			airKey(0.7, "cubic", tRight, tLeftLow, 0, 0), -- then AirDown (spread) takes over on long air time
		},
	}
end

-- Long air time (after AirUp's 0.7 s): the arms stay spread, the right a little forward, rocking 4 degrees;
-- legs straight and together.
local function airDownKey(t: number, rightRoll: number, leftRoll: number): Key
	return key(t, "cubic", {
		root = { pitch = 2 },
		neck = { pitch = 0 },
		rightArm = { pitch = 60, roll = rightRoll },
		leftArm = { pitch = 10, roll = leftRoll },
		rightLeg = { pitch = 2 },
		leftLeg = { pitch = -2 },
	})
end

Clips.AirDown = {
	length = 0.6,
	loop = true,
	keys = { airDownKey(0, 70, 78), airDownKey(0.3, 66, 74), airDownKey(0.6, 70, 78) },
}

-- Falling with no jump (stepped off a ledge): the arms thrown out in a T.
local function fallKey(t: number, roll: number, leg: number): Key
	return key(t, "cubic", {
		root = { pitch = 0 },
		neck = { pitch = 0 },
		rightArm = { pitch = 10, roll = roll },
		leftArm = { pitch = 10, roll = roll },
		rightLeg = { pitch = leg },
		leftLeg = { pitch = -leg },
	})
end

Clips.Fall = {
	length = 0.6,
	loop = true,
	keys = { fallKey(0, 80, 6), fallKey(0.3, 76, -6), fallKey(0.6, 80, 6) },
}

-- The old name stays: the same table as AirUp.
Clips.Air = Clips.AirUp

local function landKey(t: number, dip: number, legs: number): Key
	return key(t, "out", {
		root = { pos = Vector3.new(0, dip, 0) },
		rightLeg = { pitch = legs },
		leftLeg = { pitch = legs },
	})
end

Clips.Land = {
	length = 0.25,
	loop = false,
	keys = { landKey(0, 0, 25), landKey(0.06, -0.5, 25), landKey(0.25, 0, 0) },
}

do
	-- Slide on the back, feet first: MovementController tilts the body 80 back (AnimController TILT.Slide); here
	-- the legs lie straight and together along the body, the right arm across the chest, the left out by the head.
	-- The legs splay 3 each, leaving a small gap at the feet.
	local function slideKey(t: number, leg: number): Key
		return key(t, "cubic", {
			rightLeg = { pitch = leg, roll = 3 },
			leftLeg = { pitch = leg + 2, roll = 3 },
			neck = { pitch = -50 },
			rightArm = { pitch = 70, roll = -60 },
			leftArm = { pitch = 150, roll = 40 },
		})
	end
	Clips.Slide = {
		length = 0.4,
		loop = true,
		keys = { slideKey(0, 10), slideKey(0.2, 12), slideKey(0.4, 10) },
	}
end

-- Dive takeoff (the first 0.2 s of a dive): both arms out-down, 45 below level, held while the body pitches over
-- (r5b 149.42-149.52), then opening nearly to the T (85) the flight starts from as it goes flat (149.62).
-- (The jump itself carries the forward-up right arm.)
Clips.DiveStart = {
	length = 0.2,
	loop = false,
	keys = {
		key(0, "cubic", {
			neck = { pitch = 20 },
			rightArm = { pitch = 0, roll = 45 },
			leftArm = { pitch = 0, roll = 45 },
			rightLeg = { pitch = 0 },
			leftLeg = { pitch = -15 },
		}),
		key(0.1, "cubic", {
			neck = { pitch = 18 },
			rightArm = { pitch = 0, roll = 45 },
			leftArm = { pitch = 0, roll = 45 },
			rightLeg = { pitch = -1 },
			leftLeg = { pitch = -12 },
		}),
		key(0.2, "cubic", {
			neck = { pitch = 15 },
			rightArm = { pitch = 0, roll = 85 },
			leftArm = { pitch = 0, roll = 85 },
			rightLeg = { pitch = -2 },
			leftLeg = { pitch = -10 },
		}),
	},
}

do
	-- Dive flight: MovementController holds the body as a face-down plank. Head in line, legs straight back and
	-- together, the arms in a T that sweeps 40 toward the head by 0.4 s (roll 130 in the plane of the back,
	-- pitch 10 lifting them a little toward the sky), then back. Rig6 applies pitch outside roll, so on a
	-- sideways arm the sweep has to be roll.
	local function diveKey(t: number, armPitch: number, armRoll: number, leg: number): Key
		return key(t, "cubic", {
			neck = { pitch = 10 },
			rightArm = { pitch = armPitch, roll = armRoll },
			leftArm = { pitch = armPitch, roll = armRoll },
			rightLeg = { pitch = -4 + leg, roll = 0 },
			leftLeg = { pitch = -4 - leg, roll = 0 },
		})
	end
	Clips.Dive = {
		length = 0.8,
		loop = true,
		keys = { diveKey(0, 0, 90, 2), diveKey(0.4, 10, 130, -2), diveKey(0.8, 0, 90, 2) },
	}
end

-- A normal air dive rights itself in the air and lands on its feet (0.3 s, played from the state change Dive ->
-- Walk/Sprint). Root pitch stands in for the physical tilt MovementController has just removed: it starts at the
-- plank's 80, passes a half-pitched frame (45 at 0.1) and is upright by 0.3 s, the arms coming down from the T,
-- the legs swinging under the body.
Clips.DiveRecover = {
	length = 0.3,
	loop = false,
	keys = {
		key(0, "cubic", {
			root = { pitch = 80 },
			neck = { pitch = 10 },
			rightArm = { pitch = 0, roll = 90 },
			leftArm = { pitch = 0, roll = 90 },
			rightLeg = { pitch = -4 },
			leftLeg = { pitch = -4 },
		}),
		key(0.1, "cubic", {
			root = { pitch = 45 },
			neck = { pitch = 5 },
			rightArm = { pitch = 20, roll = 50 },
			leftArm = { pitch = 20, roll = 50 },
			rightLeg = { pitch = 10 },
			leftLeg = { pitch = 10 },
		}),
		key(0.2, "cubic", {
			root = { pitch = 15 },
			neck = { pitch = 0 },
			rightArm = { pitch = 35, roll = 40 },
			leftArm = { pitch = 35, roll = 40 },
			rightLeg = { pitch = 30 },
			leftLeg = { pitch = 30 },
		}),
		key(0.3, "cubic", {
			root = { pitch = 0 },
			neck = { pitch = 0 },
			rightArm = { pitch = 30, roll = 20 },
			leftArm = { pitch = 30, roll = 20 },
			rightLeg = { pitch = 20 },
			leftLeg = { pitch = 20 },
		}),
	},
}

-- ProneBack: a dive that hit the ground almost at once lies on its BACK, feet first along the travel
-- (MovementController tilts the body face-up). Both arms point at the sky and sag slowly; legs straight together.
local function proneBackKey(t: number, sag: number): Key
	return key(t, "cubic", {
		root = { pos = Vector3.new() },
		neck = { pitch = 5 },
		rightArm = { pitch = 90 - sag, roll = 8 + sag / 2 },
		leftArm = { pitch = 80 - sag, roll = 18 + sag / 2 },
		rightLeg = { pitch = 0, roll = 3 },
		leftLeg = { pitch = 0, roll = 3 },
	})
end

Clips.ProneBack = {
	length = 1.6,
	loop = true,
	keys = { proneBackKey(0, 0), proneBackKey(0.8, 8), proneBackKey(1.6, 0) },
}

do
	-- GetUpBack: from lying face-up to standing in 0.45 s (Config.prone.standUp), played once the root is upright
	-- again, so root pitch and drop carry the lying body: it sits up with the legs flat forward and the hands
	-- planted behind (0.15), reaches a crouch (0.3) and stands (0.45). Negative root pitch leans back; pos y is
	-- studs down from standing. The first key equals the lying pose, so it needs no fade in.
	local function getUpKey(
		t: number,
		root: Rig6.RootAngles,
		neck: Rig6.Angles,
		arm: Rig6.Angles,
		legs: { Rig6.Angles }
	): Key
		return key(t, "cubic", {
			root = root,
			neck = neck,
			rightArm = arm,
			leftArm = { pitch = arm.pitch, roll = arm.roll },
			rightLeg = legs[1],
			leftLeg = legs[2],
		})
	end
	Clips.GetUpBack = {
		length = 0.45,
		loop = false,
		keys = {
			getUpKey(
				0,
				{ pitch = -90, yaw = 0, pos = Vector3.new(0, -2.4, 0) },
				{ pitch = 5, yaw = 0 },
				{ pitch = 85, roll = 8 },
				{ { pitch = 0, roll = 3 }, { pitch = 0, roll = 3 } }
			),
			getUpKey(
				0.15,
				{ pitch = -15, yaw = 0, pos = Vector3.new(0, -1.6, 0) },
				{ pitch = -25, yaw = 0 },
				{ pitch = -35, roll = 25 }, -- hands planted behind
				{ { pitch = 100, roll = 3 }, { pitch = 100, roll = 3 } } -- flat forward on the floor
			),
			getUpKey(
				0.3,
				{ pitch = 40, yaw = -20, pos = Vector3.new(0, -0.95, 0) },
				{ pitch = 30, yaw = 18 },
				{ pitch = 40, roll = 3 },
				{ { pitch = 92, roll = 4 }, { pitch = 88, roll = 4 } } -- legs folded under
			),
			getUpKey(
				0.45,
				{ pitch = 0, yaw = 0, pos = Vector3.new() },
				{ pitch = 0, yaw = 0 },
				{ pitch = 0, roll = 3 },
				{ { pitch = 0, roll = 0 }, { pitch = 0, roll = 0 } }
			),
		},
	}
end

local function proneKey(t: number, y: number): Key
	return key(t, "cubic", {
		root = { pos = Vector3.new(0, y, 0) },
		neck = { pitch = 70 },
		rightArm = { pitch = 160, roll = -20 },
		leftArm = { pitch = 160, roll = -20 },
		rightLeg = { pitch = 0, roll = 8 },
		leftLeg = { pitch = 0, roll = 8 },
	})
end

Clips.Prone = {
	length = 2.5,
	loop = true,
	keys = { proneKey(0, 0), proneKey(1.25, 0.03), proneKey(2.5, 0) },
}

do
	-- Crawl: the right leg and left arm reach together (key 0), then swap (key 0.5).
	local function crawlKey(t: number, s: number): Key
		-- s: +1 right leg forward, 0 mid, -1 left leg forward.
		local r = (s + 1) / 2 -- 1 for the reaching right leg
		local l = 1 - r
		return key(t, "cubic", {
			root = { yaw = 6 * s },
			rightLeg = { pitch = 20 * r, roll = 8 + 17 * r },
			leftLeg = { pitch = 20 * l, roll = 8 + 17 * l },
			rightArm = { pitch = 140 + 35 * l },
			leftArm = { pitch = 140 + 35 * r },
		})
	end
	Clips.Crawl = {
		length = 1,
		loop = true,
		stride = 3,
		keys = { crawlKey(0, 1), crawlKey(0.25, 0), crawlKey(0.5, -1), crawlKey(0.75, 0), crawlKey(1, 1) },
	}
end

do
	-- Roll: a forward somersault in 0.6 s, slower on the shoulders and whipping up at the end: 370 at 0.55 s and
	-- 400 at 0.6, a 40 degree hip-hinge crouch with the root 0.4 down (head about 0.75 down; r5b 154.22, r5a 110.52;
	-- AnimController wraps the pitch). The body sinks onto its shoulders (2.05 down inverted). Entry: arms flaring
	-- to a T by 0.08 s, legs still under the body; 0.18: an arm reaching down to the ground, legs bent down and
	-- back; inverted (0.38): legs straight up and together, forearms flat beside the head; on the back (0.47):
	-- arms reaching forward along the body; exit: the hip-hinge crouch.
	-- Config.movement roll.duration must match the 0.6 s.
	-- Breakpoints: t, spin, drop, arm pitch, arm roll, legs, neck.
	local ROWS = {
		{ 0, 0, 0, 0, 5, 0, 0 },
		{ 0.04, 30, -0.075, 15, 70, 22.5, -5 },
		{ 0.08, 60, -0.15, 15, 85, 45, -10 },
		{ 0.18, 112, -1.2, 80, 25, 70, -45 },
		{ 0.28, 160, -1.9, 80, 15, 25, -50 },
		{ 0.38, 210, -2.05, 120, 15, 20, -55 },
		{ 0.47, 290, -1.9, 35, 12, 30, -25 },
		{ 0.55, 370, -0.5, 40, 8, 30, -15 },
		{ 0.6, 400, -0.4, 40, 8, 40, -10 },
	}
	-- One key per breakpoint: the monotone cubic passes through each row and never overshoots between them.
	local keys: { Key } = {}
	for _, row in ROWS do
		local arm = { pitch = row[4], roll = row[5] }
		table.insert(
			keys,
			key(row[1], "cubic", {
				root = { pitch = row[2], pos = Vector3.new(0, row[3], 0) },
				neck = { pitch = row[7] },
				rightArm = arm,
				leftArm = { pitch = arm.pitch, roll = arm.roll },
				rightLeg = { pitch = row[6] },
				leftLeg = { pitch = row[6] },
			})
		)
	end
	Clips.Roll = { length = 0.6, loop = false, keys = keys }
end

do
	-- Crouch: a straight-leg hip hinge, not a squat. The torso pitches 50 forward and the head droops with it (the
	-- top of the hair to the camera); the root drops 0.42, so the head drops about 0.96 studs and the feet stay on
	-- the ground. The arms hang about world-vertical (the left a little out and back), the legs hang nearly
	-- straight down (world -12 / -20), and the body turns 20 to the right of the camera.
	local function crouchKey(t: number, y: number): Key
		return key(t, "cubic", {
			root = { pitch = 50, yaw = -20, pos = Vector3.new(0, y, 0) },
			neck = { pitch = -5, yaw = 12 },
			rightArm = { pitch = 50, roll = 4 },
			leftArm = { pitch = 42, roll = 14 },
			rightLeg = { pitch = 38, roll = 4 },
			leftLeg = { pitch = 30, roll = 8 },
		})
	end
	Clips.Crouch = {
		length = 2.4,
		loop = true,
		keys = { crouchKey(0, -0.42), crouchKey(1.2, -0.39), crouchKey(2.4, -0.42) },
	}

	-- CrouchWalk: the same upper body, short steps (legs 34 +-22, so the back foot trails toward the camera) on a
	-- 0.9 s cycle at crouch speed 8, the arms swinging +-8; the root barely rises at the passing keys.
	local function crouchWalkKey(t: number, step: number, y: number): Key
		return key(t, "cubic", {
			root = { pitch = 50, yaw = -20 + 3 * step, pos = Vector3.new(0, y, 0) },
			neck = { pitch = -5, yaw = 12 },
			rightArm = { pitch = 50 - 8 * step, roll = 4 },
			leftArm = { pitch = 42 + 8 * step, roll = 14 },
			rightLeg = { pitch = 34 + 22 * step, roll = 4 },
			leftLeg = { pitch = 34 - 22 * step, roll = 6 },
		})
	end
	Clips.CrouchWalk = {
		length = 1,
		loop = true,
		stride = 7.2,
		keys = {
			crouchWalkKey(0, 1, -0.42),
			crouchWalkKey(0.25, 0, -0.40),
			crouchWalkKey(0.5, -1, -0.42),
			crouchWalkKey(0.75, 0, -0.40),
			crouchWalkKey(1, 1, -0.42),
		},
	}
end

Clips.Vault = {
	length = 0.35,
	loop = false,
	keys = {
		key(0, "cubic", {
			root = { roll = 0, yaw = 0 },
			rightLeg = { roll = 0 },
			leftLeg = { roll = 0 },
			leftArm = { pitch = 0 },
		}),
		key(0.175, "cubic", {
			root = { roll = 35, yaw = 25 },
			-- Both legs swing to the same side: the left leg crosses in front of the right (roll < 0 is across).
			rightLeg = { roll = 55 },
			leftLeg = { roll = -55 },
			leftArm = { pitch = 60 },
		}),
		key(0.35, "cubic", {
			root = { roll = 0, yaw = 0 },
			rightLeg = { roll = 0 },
			leftLeg = { roll = 0 },
			leftArm = { pitch = 0 },
		}),
	},
}

do
	-- Ledge grab (Vault with VaultKind "mantle"), 0.7 s: hang with both arms straight up against the wall, a
	-- little out (0-0.1); pull (0.17: the right forearm on the top, the left arm swinging out and down); over the
	-- top (0.24: torso 65, the arms pushing down on the cap, the right knee up, the left leg trailing); a low
	-- crouch on the top with the arms 30 out (0.38-0.48); standing by 0.7. With a move key held MovementController
	-- hands back to Walk/Sprint at 0.3 s (Config vault.moveAfter).
	local function mantleKey(
		t: number,
		ease: string,
		root: number,
		y: number,
		rightPitch: number,
		rightRoll: number,
		leftPitch: number,
		leftRoll: number,
		rightLeg: number,
		leftLeg: number,
		neck: number
	): Key
		return key(t, ease, {
			root = { pitch = root, pos = Vector3.new(0, y, 0) },
			neck = { pitch = neck },
			rightArm = { pitch = rightPitch, roll = rightRoll },
			leftArm = { pitch = leftPitch, roll = leftRoll },
			rightLeg = { pitch = rightLeg },
			leftLeg = { pitch = leftLeg },
		})
	end
	Clips.Mantle = {
		length = 0.7,
		loop = false,
		keys = {
			mantleKey(0, "linear", 0, 0, 175, 10, 175, 10, 0, 0, 15), -- hang
			mantleKey(0.1, "cubic", 0, 0, 175, 10, 175, 10, 0, 0, 15), -- hang end
			mantleKey(0.17, "cubic", 25, 0, 110, 10, 40, 55, 30, 10, 30), -- pull
			mantleKey(0.24, "cubic", 65, -0.3, 15, 15, 25, 40, 90, -25, 40), -- over the top
			mantleKey(0.38, "cubic", 35, -1.0, 25, 30, 25, 30, 90, 85, 25), -- low crouch on the top
			mantleKey(0.48, "cubic", 30, -0.9, 25, 30, 25, 30, 85, 80, 22), -- hold
			mantleKey(0.7, "linear", 0, 0, 0, 0, 0, 0, 0, 0, 0), -- standing
		},
	}
end

do
	-- Wall run: the whole body rolled 35 with the feet toward the wall, pitched 22 forward (about the sprint's
	-- lean); the legs alternate +-40 every 0.25 s. The outside arm hangs world-vertical (pitch 22 against the
	-- lean, roll 35 out against the rolled body) and swings +-8; the wall-side arm is forward at pitch 30. The
	-- head looks up 18 against the lean. `side` 1 = wall on the right.
	local function wallRunKeys(side: number): { Key }
		local function at(t: number, step: number): Key
			local wallArm = { pitch = 30, roll = 10 }
			local outArm = { pitch = 22 + 8 * step, roll = 35 }
			return key(t, "cubic", {
				root = { pitch = 22, roll = -35 * side },
				neck = { pitch = 18, roll = 17 * side },
				rightArm = if side > 0 then wallArm else outArm,
				leftArm = if side > 0 then outArm else wallArm,
				rightLeg = { pitch = 40 * step },
				leftLeg = { pitch = -40 * step },
			})
		end
		return { at(0, 1), at(0.25, -1), at(0.5, 1) }
	end
	Clips.WallRunRight = { length = 0.5, loop = true, keys = wallRunKeys(1) }
	Clips.WallRunLeft = { length = 0.5, loop = true, keys = wallRunKeys(-1) }
end

do
	-- Sidestep, 0.3 s: the root rolls 30 into the step and drops 0.6, the trailing arm flies out (roll 60) and
	-- the trailing leg swings out 25; at the ends the arms are in the "broken hold" (gun arm down at 15, off arm
	-- spread 30), which AnimController blends the hold into and out of. `side` 1 = a step to the right.
	local function sidestepKeys(side: number): { Key }
		local rightTrails = if side < 0 then 1 else 0 -- stepping left, the right (gun) side trails
		local leftTrails = 1 - rightTrails
		local function at(t: number, w: number): Key
			return key(t, "cubic", {
				root = { roll = 30 * side * w, pos = Vector3.new(0, -0.6 * w, 0) },
				rightArm = { pitch = 15, roll = 5 + 55 * w * rightTrails },
				leftArm = { pitch = 5, roll = 30 + 30 * w * leftTrails },
				rightLeg = { pitch = 0, roll = 25 * w * rightTrails },
				leftLeg = { pitch = 0, roll = 25 * w * leftTrails },
			})
		end
		return { at(0, 0), at(0.12, 1), at(0.2, 1), at(0.3, 0) }
	end
	Clips.SidestepRight = { length = 0.3, loop = false, keys = sidestepKeys(1) }
	Clips.SidestepLeft = { length = 0.3, loop = false, keys = sidestepKeys(-1) }
end

-- Load-time check: keys sorted, every pose key a real joint, every clip a class names exists.
for name, clip in Clips do
	local previous = -1
	for _, k in clip.keys do
		assert(k.t >= previous, `Clips.{name}: keys out of order`)
		previous = k.t
		for poseKey in k.pose :: any do
			assert(Rig6.JOINTS[poseKey] ~= nil, `Clips.{name}: unknown pose key {poseKey}`)
		end
	end
end
for _, names in { Stance.SPRINT_CLIP, Stance.DRAW_CLIP } do
	for class, name in names do
		assert(Clips[name] ~= nil, `Clips: {class} needs a clip named {name}`)
	end
end

return Clips
