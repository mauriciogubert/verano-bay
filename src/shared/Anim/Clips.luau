--!strict
-- R6 keyframe clips (docs/plans/reference-video-2.md section 1, measured from the reference video).
-- All angles are degrees in Rig6's anatomical space. A clip is { length, loop, stride?, keys }, where a key
-- is { t, ease, pose } and `ease` shapes the segment that starts at the key. A joint a clip leaves out is
-- not driven by it. Cycles (Walk, Run, WalkBack, Strafe*, CrouchWalk, the *Sprint holds, Crawl) have length 1:
-- the player maps a distance-driven phase 0..1 onto it, and `stride` is the studs travelled per cycle
-- (stride = speed * cycle seconds).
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

-- Piecewise-linear value of { { t, value }, ... } at t (clamped at both ends).
local function track(points: { { number } }, t: number): number
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		if t <= b[1] then
			local span = b[1] - a[1]
			local w = if span > 0 then math.clamp((t - a[1]) / span, 0, 1) else 1
			return a[2] + (b[2] - a[2]) * w
		end
	end
	return points[#points][2]
end

-- An 8-phase gait cycle: 9 keys at the eighths (contact, down, passing, up, then the mirror), the last
-- equal to the first. In the first half the right leg is forward at t = 0; the second half swaps the legs
-- and negates the root yaw and roll. Arms swing opposite their own-side leg and lag it by armLag cycles.
-- `kick` is the push-off leg one eighth after its contact: past legBack it follows through behind the body
-- (the R6 leg has no knee, so the kick is the whole leg) before it whips forward through legPass.
type Gait = {
	legFwd: number,
	legBack: number,
	kick: number,
	legPass: number,
	legLift: number,
	armFwd: number,
	armBack: number,
	armRoll: number,
	rootPitch: number,
	yawAmp: number,
	rollAmp: number,
	bobDown: number,
	bobUp: number,
	neckPitch: number,
	armLag: number,
}

local function gait(g: Gait): { Key }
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
		return key(i / 8, "sine", {
			root = { pitch = g.rootPitch, roll = roll * sign, yaw = rootYaw, pos = Vector3.new(0, y, 0) },
			neck = { pitch = g.neckPitch, yaw = -0.6 * rootYaw },
			rightLeg = { pitch = rightLeg },
			leftLeg = { pitch = leftLeg },
			rightArm = { pitch = rightArm, roll = g.armRoll },
			leftArm = { pitch = leftArm, roll = g.armRoll },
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
			key(i / 8, "sine", {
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
		return key(t, "sine", {
			rightArm = { pitch = (right.pitch or 0) + delta, roll = right.roll, yaw = right.yaw },
			leftArm = leftArm,
		})
	end
	return { at(0, -bob), at(0.25, bob), at(0.5, -bob), at(0.75, bob), at(1, -bob) }
end

local Clips: { [string]: Clip } = {}

do
	-- Idle: torso and neck exactly upright, the arms hanging barely off the body (roll 3). A 2 s breath: the arms
	-- move +-2 degrees and the chest rises 0.05 studs.
	local function idleKey(t: number, arm: number, rise: number): Key
		return key(t, "sine", {
			root = { pitch = 0, pos = Vector3.new(0, rise, 0) },
			neck = { pitch = 0 },
			rightLeg = { pitch = 0, roll = 3 },
			leftLeg = { pitch = 0, roll = 3 },
			rightArm = { pitch = arm, roll = 3 },
			leftArm = { pitch = arm, roll = 3 },
		})
	end
	Clips.Idle = {
		length = 2,
		loop = true,
		keys = { idleKey(0, -2, 0), idleKey(1, 2, 0.05), idleKey(2, -2, 0) },
	}
end

-- Walk: a 1.05 s cycle at walk speed 16, upright, arms swinging +-32 in opposition with no spread.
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
		armBack = -32,
		armRoll = 0,
		rootPitch = 0,
		yawAmp = 2,
		rollAmp = 2,
		bobDown = 0.05,
		bobUp = 0.05,
		neckPitch = 0,
		armLag = 0.06,
	}),
}

-- Run (sprint): a 0.52 s cycle at sprint speed 25. The arms pump hard (the hand reaches head height), the
-- push-off leg kicks out nearly flat behind, and the torso leans 12 here plus the travel lean (about 18 in all).
Clips.Run = {
	length = 1,
	loop = true,
	stride = 13,
	keys = gait({
		legFwd = 45,
		legBack = -60,
		kick = -65, -- with the body pitched forward this puts the back leg near level with the ground
		legPass = -10,
		legLift = 10,
		armFwd = 100,
		armBack = -75,
		armRoll = 15,
		rootPitch = 12,
		yawAmp = 15,
		rollAmp = 7,
		bobDown = 0.12,
		bobUp = 0.12,
		neckPitch = 12, -- a positive neck pitch looks up: it gives the lean back so the head looks ahead
		armLag = 0.06,
	}),
}

-- WalkBack: the walk backwards, a 1.0 s cycle at walk speed, arms +-30.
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
		armFwd = 30,
		armBack = -30,
		armRoll = 0,
		rootPitch = 0,
		yawAmp = 2,
		rollAmp = 2,
		bobDown = 0.05,
		bobUp = 0.05,
		neckPitch = 0,
		armLag = 0.06,
	}),
}

-- Strafes: only seen while the body faces the camera (aiming, firing, a grenade): sideways steps.
Clips.StrafeRight = { length = 1, loop = true, stride = 8, keys = strafeKeys(false) }
Clips.StrafeLeft = { length = 1, loop = true, stride = 8, keys = strafeKeys(true) }

-- Sprint holds (arms only, played on the run's phase).
Clips.PistolSprint = {
	length = 1,
	loop = true,
	-- The pistol stays forward, pumping 70..95 with the steps; the left arm keeps the base clip's run swing.
	keys = holdKeys(
		{ pitch = Stance.PISTOL_SPRINT.pitch, roll = Stance.PISTOL_SPRINT.roll },
		nil,
		Stance.PISTOL_SPRINT.pump
	),
}

Clips.RevolverSprint = {
	length = 1,
	loop = true,
	-- The revolver stays up, a little lower, rocking +-5 with each step; the left arm keeps the run swing.
	keys = holdKeys(
		{ pitch = Stance.REVOLVER_SPRINT.pitch, roll = Stance.REVOLVER_SPRINT.roll },
		nil,
		Stance.REVOLVER_SPRINT.rock
	),
}

do
	-- Rifle high carry: the gun across the chest, muzzle up-forward (the grip turns it); the left arm pumps with
	-- the stride, forward while the right leg is (t = 0, as the run's left arm).
	local hold = Stance.RIFLE_SPRINT
	local function rifleKey(t: number, bob: number, left: number): Key
		return key(t, "sine", {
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
	length = 0.3,
	loop = false,
	keys = {
		key(0, "out", { rightArm = { pitch = 60, roll = 0 } }),
		key(0.07, "linear", { rightArm = { pitch = 150, roll = -5 } }),
		key(0.15, "sine", { rightArm = { pitch = 150, roll = -5 } }),
		key(0.3, "linear", { rightArm = { pitch = 90, roll = -10 } }),
	},
}

Clips.RevolverDraw = {
	length = 0.4,
	loop = false,
	-- The arm sweeps 30 -> 90 -> 150 with a small overshoot, then settles beside the head.
	keys = {
		key(0, "linear", { rightArm = { pitch = 30, roll = 5 } }),
		key(0.15, "linear", { rightArm = { pitch = 90, roll = 8 } }),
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
		key(0, "sine", { rightArm = { pitch = -5, roll = -5 } }),
		key(0.9, "sine", { rightArm = { pitch = 5, roll = 5 } }),
		key(2.4, "sine", { rightArm = { pitch = -5, roll = -5 } }),
	},
}

do
	-- Grenade throw, an underarm windmill of 1.15 s from LocalThrowAt / ThrowAt. The grenade leaves the hand at
	-- 0.65 s (Stance.THROW_RELEASE). Root yaw is the torso twist of the follow-through (added to the stance).
	local function throwKey(t: number, right: { number }, left: { number }, yaw: number): Key
		return key(t, "sine", {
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
-- forward with the left back, both open into a T over the apex; legs straight and together, one 15 back.
local function airKey(t: number, right: Rig6.Angles, left: Rig6.Angles, backLeg: number): Key
	return key(t, "sine", {
		root = { pitch = 2 },
		neck = { pitch = 0 },
		rightArm = right,
		leftArm = left,
		rightLeg = { pitch = 0 },
		leftLeg = { pitch = backLeg },
	})
end

local T_ARMS: Rig6.Angles = { pitch = 15, roll = 85 }

Clips.AirUp = {
	length = 0.45,
	loop = false,
	keys = {
		airKey(0, { pitch = 100, roll = 20 }, { pitch = -20, roll = 8 }, -15),
		airKey(0.1, { pitch = 140, roll = 30 }, { pitch = -30, roll = 10 }, -15),
		airKey(0.18, { pitch = 140, roll = 30 }, { pitch = -30, roll = 10 }, -8),
		airKey(0.28, T_ARMS, T_ARMS, 0),
		airKey(0.45, T_ARMS, T_ARMS, 0),
	},
}

-- After the apex of a jump: the arms come down to roll 25, legs straight and together.
local function airDownKey(t: number, roll: number): Key
	return key(t, "sine", {
		root = { pitch = 2 },
		neck = { pitch = 0 },
		rightArm = { pitch = 10, roll = roll },
		leftArm = { pitch = 10, roll = roll },
		rightLeg = { pitch = 2 },
		leftLeg = { pitch = -2 },
	})
end

Clips.AirDown = {
	length = 0.6,
	loop = true,
	keys = { airDownKey(0, 25), airDownKey(0.3, 29), airDownKey(0.6, 25) },
}

-- Falling with no jump (stepped off a ledge): the arms thrown out in a T.
local function fallKey(t: number, roll: number, leg: number): Key
	return key(t, "sine", {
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
	local function slideKey(t: number, leg: number): Key
		return key(t, "sine", {
			rightLeg = { pitch = leg, roll = 0 },
			leftLeg = { pitch = leg + 2, roll = 0 },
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

-- Dive takeoff (the first 0.2 s of a dive): the right arm reaches up-forward, the left out to the side.
Clips.DiveStart = {
	length = 0.2,
	loop = false,
	keys = {
		key(0, "out", {
			neck = { pitch = 20 },
			rightArm = { pitch = 120, roll = 10 },
			leftArm = { pitch = 10, roll = 60 },
			rightLeg = { pitch = 0 },
			leftLeg = { pitch = -15 },
		}),
		key(0.2, "sine", {
			neck = { pitch = 20 },
			rightArm = { pitch = 140, roll = 10 },
			leftArm = { pitch = 20, roll = 80 },
			rightLeg = { pitch = 0 },
			leftLeg = { pitch = -20 },
		}),
	},
}

do
	-- Dive flight: MovementController holds the body as a face-down plank. Head in line, legs straight back and
	-- together, the arms wide, sweeping over 1.2 s between straight out to the sides and forward.
	local function diveKey(t: number, armPitch: number, armRoll: number, leg: number): Key
		return key(t, "sine", {
			neck = { pitch = 10 },
			rightArm = { pitch = armPitch, roll = armRoll },
			leftArm = { pitch = armPitch, roll = armRoll },
			rightLeg = { pitch = -4 + leg, roll = 0 },
			leftLeg = { pitch = -4 - leg, roll = 0 },
		})
	end
	Clips.Dive = {
		length = 1.2,
		loop = true,
		keys = { diveKey(0, 0, 90, 2), diveKey(0.6, 130, 70, -2), diveKey(1.2, 0, 90, 2) },
	}
end

local function proneKey(t: number, y: number): Key
	return key(t, "sine", {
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
		return key(t, "sine", {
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
	-- Roll: a forward somersault in 0.5 s. The root turns at a steady rate to 375 at 0.42 s and ends at 390, a
	-- 30 degree crouch (AnimController wraps the pitch). Entry: arms straight out to the sides; inverted
	-- (0.2-0.3 s): legs straight together, arms beside the head; exit: a low crouch with the arms forward.
	local spin = { { 0, 0 }, { 0.42, 375 }, { 0.5, 390 } }
	local drop = { { 0, 0 }, { 0.25, -1.5 }, { 0.4, -0.8 }, { 0.5, -0.8 } }
	local armPitch = { { 0, 0 }, { 0.1, 20 }, { 0.2, 170 }, { 0.3, 170 }, { 0.4, 30 }, { 0.5, 30 } }
	local armRoll = { { 0, 5 }, { 0.1, 80 }, { 0.2, 10 }, { 0.3, 10 }, { 0.4, 5 }, { 0.5, 5 } }
	local legs = { { 0, 0 }, { 0.1, 30 }, { 0.2, 0 }, { 0.3, 0 }, { 0.4, 80 }, { 0.5, 80 } }
	local neck = { { 0, 0 }, { 0.1, -30 }, { 0.3, -30 }, { 0.4, 20 }, { 0.5, 20 } }
	local keys: { Key } = {}
	for i = 0, 10 do
		local t = i * 0.05
		local arm = { pitch = track(armPitch, t), roll = track(armRoll, t) }
		local leg = track(legs, t)
		table.insert(
			keys,
			key(t, "linear", {
				root = { pitch = track(spin, t), pos = Vector3.new(0, track(drop, t), 0) },
				neck = { pitch = track(neck, t) },
				rightArm = arm,
				leftArm = { pitch = arm.pitch, roll = arm.roll },
				rightLeg = { pitch = leg },
				leftLeg = { pitch = leg },
			})
		)
	end
	Clips.Roll = { length = 0.5, loop = false, keys = keys }
end

do
	-- Crouch: the torso pitched 40 forward and lowered so the head drops about 1.3 studs; the arms hang
	-- world-vertical (pitch 40 against the torso), the legs fold forward under the body, and the body turns 20
	-- to the right of the camera (the neck turns the head back).
	local function crouchKey(t: number, y: number): Key
		return key(t, "sine", {
			root = { pitch = 40, yaw = -20, pos = Vector3.new(0, y, 0) },
			neck = { pitch = 30, yaw = 18 },
			rightArm = { pitch = 40, roll = 3 },
			leftArm = { pitch = 40, roll = 3 },
			rightLeg = { pitch = 92, roll = 4 },
			leftLeg = { pitch = 88, roll = 4 },
		})
	end
	Clips.Crouch = {
		length = 2.4,
		loop = true,
		keys = { crouchKey(0, -0.95), crouchKey(1.2, -0.92), crouchKey(2.4, -0.95) },
	}

	-- CrouchWalk: the same upper body, short steps (legs 90 +-15) on a 0.9 s cycle at crouch speed 8, the arms
	-- swinging +-6; the root rises a little at the passing keys.
	local function crouchWalkKey(t: number, step: number, y: number): Key
		return key(t, "sine", {
			root = { pitch = 40, yaw = -20 + 3 * step, pos = Vector3.new(0, y, 0) },
			neck = { pitch = 30, yaw = 18 },
			rightArm = { pitch = 40 - 6 * step, roll = 3 },
			leftArm = { pitch = 40 + 6 * step, roll = 3 },
			rightLeg = { pitch = 90 + 15 * step, roll = 4 },
			leftLeg = { pitch = 90 - 15 * step, roll = 4 },
		})
	end
	Clips.CrouchWalk = {
		length = 1,
		loop = true,
		stride = 7.2,
		keys = {
			crouchWalkKey(0, 1, -0.95),
			crouchWalkKey(0.25, 0, -0.88),
			crouchWalkKey(0.5, -1, -0.95),
			crouchWalkKey(0.75, 0, -0.88),
			crouchWalkKey(1, 1, -0.95),
		},
	}
end

Clips.Vault = {
	length = 0.35,
	loop = false,
	keys = {
		key(0, "sine", {
			root = { roll = 0, yaw = 0 },
			rightLeg = { roll = 0 },
			leftLeg = { roll = 0 },
			leftArm = { pitch = 0 },
		}),
		key(0.175, "sine", {
			root = { roll = 35, yaw = 25 },
			-- Both legs swing to the same side: the left leg crosses in front of the right (roll < 0 is across).
			rightLeg = { roll = 55 },
			leftLeg = { roll = -55 },
			leftArm = { pitch = 60 },
		}),
		key(0.35, "sine", {
			root = { roll = 0, yaw = 0 },
			rightLeg = { roll = 0 },
			leftLeg = { roll = 0 },
			leftArm = { pitch = 0 },
		}),
	},
}

do
	-- Ledge grab (Vault with VaultKind "mantle"), 0.9 s: hang with both arms straight up against the wall
	-- (0-0.15), pull (the right forearm on the top, the torso pitching to 70), over the top (pitch back to 35,
	-- arms 30 down, legs tucked), then a crouch (pitch 35, 0.8 down) that stands up by 0.9 s.
	local function mantleKey(
		t: number,
		ease: string,
		root: number,
		y: number,
		right: number,
		left: number,
		legs: number,
		neck: number
	): Key
		return key(t, ease, {
			root = { pitch = root, pos = Vector3.new(0, y, 0) },
			neck = { pitch = neck },
			rightArm = { pitch = right, roll = 5 },
			leftArm = { pitch = left, roll = 5 },
			rightLeg = { pitch = legs },
			leftLeg = { pitch = legs },
		})
	end
	Clips.Mantle = {
		length = 0.9,
		loop = false,
		keys = {
			mantleKey(0, "linear", 0, 0, 175, 175, 0, 15),
			mantleKey(0.15, "sine", 0, 0, 175, 175, 0, 15),
			mantleKey(0.35, "sine", 70, 0, 90, 120, 40, 40),
			mantleKey(0.5, "sine", 45, -0.4, 30, 30, 70, 30),
			mantleKey(0.6, "sine", 35, -0.8, 30, 30, 85, 25),
			mantleKey(0.9, "linear", 0, 0, 0, 0, 0, 0),
		},
	}
end

do
	-- Wall run: the whole body rolled 35 with the feet toward the wall, pitched 10 forward; the legs alternate
	-- +-40 every 0.25 s. The outside arm hangs world-vertical (roll 35 out against the rolled body) and swings
	-- +-10; the wall-side arm is forward at pitch 30. `side` 1 = wall on the right.
	local function wallRunKeys(side: number): { Key }
		local function at(t: number, step: number): Key
			local wallArm = { pitch = 30, roll = 10 }
			local outArm = { pitch = 10 + 10 * step, roll = 35 }
			return key(t, "sine", {
				root = { pitch = 10, roll = -35 * side },
				neck = { roll = 17 * side },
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
			return key(t, "sine", {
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
