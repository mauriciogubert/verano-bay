--!strict
-- R6 keyframe clips (docs/plans/r6-animation.md, "Clip numbers": starting values, tuned later in playtests).
-- All angles are degrees in Rig6's anatomical space. A clip is { length, loop, stride?, keys }, where a key
-- is { t, ease, pose } and `ease` shapes the segment that starts at the key. A joint a clip leaves out is
-- not driven by it. Cycles (Walk, Run, WalkBack, Strafe*, CrouchWalk, PistolSprint, RifleSprint, Crawl) have length 1:
-- the player maps a distance-driven phase 0..1 onto it, and `stride` is the studs travelled per cycle.
-- Notes on how the plan's wording maps to joint fields:
--   * An arm "yaw inward" is a sideways swing of the raised arm: a negative roll (roll + = out).
--   * "Right" in a cycle's first key means the right leg is the forward one.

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
		local rightArm = { pitch = arm, roll = 8 }
		local leftArm = { pitch = -arm, roll = 8 }
		table.insert(
			keys,
			key(i / 8, "sine", {
				root = { pitch = 10, roll = 4 * sign, yaw = -10 * sign, pos = Vector3.new(0, STRAFE_BOB[j + 1], 0) },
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
	-- Idle: a slow chest rise (root pitch and height) with the arms opening a touch at the top of the breath.
	local function idleKey(t: number, pitch: number, rise: number, arm: Rig6.Angles, neck: number): Key
		return key(t, "sine", {
			-- The committed hunch: root pitch 10 and neck pitch 7, the breath on top.
			root = { pitch = 10 + pitch, pos = Vector3.new(0, rise, 0) },
			neck = { pitch = 7 + neck },
			rightLeg = { pitch = 0, roll = 4 },
			leftLeg = { pitch = 0, roll = 4 },
			rightArm = arm,
			leftArm = arm,
		})
	end
	local lo: Rig6.Angles = { pitch = 6, roll = 6 }
	local mid: Rig6.Angles = { pitch = 6.5, roll = 6.8 }
	local hi: Rig6.Angles = { pitch = 7, roll = 7.5 }
	Clips.Idle = {
		length = 3,
		loop = true,
		keys = {
			idleKey(0, 0, 0, lo, 0),
			idleKey(0.75, 0.6, 0.012, mid, -0.5),
			idleKey(1.5, 1.2, 0.025, hi, -1),
			idleKey(2.25, 0.6, 0.012, mid, -0.5),
			idleKey(3, 0, 0, lo, 0),
		},
	}
end

-- Walk and Run follow the reference footage: long stiff strides, the push-off leg kicking out behind, a quick
-- step rate and a forward pitch that the travel lean (Lean.luau) deepens.
Clips.Walk = {
	length = 1,
	loop = true,
	stride = 10,
	keys = gait({
		legFwd = 40,
		legBack = -34,
		kick = -40,
		legPass = 4,
		legLift = 6,
		armFwd = 22,
		armBack = -18,
		armRoll = 4,
		rootPitch = 14,
		yawAmp = 6,
		rollAmp = 3,
		bobDown = 0.09,
		bobUp = 0.06,
		neckPitch = 10,
		armLag = 0.06,
	}),
}

Clips.Run = {
	length = 1,
	loop = true,
	stride = 11,
	keys = gait({
		legFwd = 60,
		legBack = -48,
		kick = -62, -- with the body pitched forward this puts the back leg level with the ground
		legPass = -12,
		legLift = 10,
		armFwd = 50,
		armBack = -38,
		armRoll = 7,
		rootPitch = 27,
		yawAmp = 9,
		rollAmp = 4,
		bobDown = 0.16,
		bobUp = 0.14,
		-- DEVIATION: the plan says -12, but a positive neck pitch looks up in Rig6: the head is raised against
		-- the hunched lean so the eyes stay on the horizon.
		neckPitch = 20,
		armLag = 0.06,
	}),
}

Clips.WalkBack = {
	length = 1,
	loop = true,
	stride = 7,
	keys = gait({
		legFwd = -24,
		legBack = 22,
		kick = 16.5,
		legPass = -8,
		legLift = 0,
		armFwd = 12,
		armBack = -12,
		armRoll = 5,
		rootPitch = 6,
		yawAmp = 3,
		rollAmp = 2,
		bobDown = 0.05,
		bobUp = 0.04,
		neckPitch = -2,
		armLag = 0.06,
	}),
}

Clips.StrafeRight = { length = 1, loop = true, stride = 8, keys = strafeKeys(false) }
Clips.StrafeLeft = { length = 1, loop = true, stride = 8, keys = strafeKeys(true) }

Clips.PistolSprint = {
	length = 1,
	loop = true,
	-- Pistol up beside the head, muzzle up; the left arm is not driven and keeps the base clip's run swing.
	keys = holdKeys(
		{ pitch = Stance.PISTOL_SPRINT.pitch, roll = Stance.PISTOL_SPRINT.roll },
		nil,
		Stance.PISTOL_SPRINT.pump
	),
}

Clips.RifleSprint = {
	length = 1,
	loop = true,
	keys = holdKeys({ pitch = 35, roll = -15 }, { pitch = 105, roll = -45 }, 3),
}

-- Rising: legs split, arms up and out. Falling: legs reach down, arms spread wide.
local function airUpKey(t: number, leg: number, back: number, arm: number, out: number): Key
	return key(t, "sine", {
		root = { pitch = 4 },
		neck = { pitch = 6 },
		rightLeg = { pitch = leg },
		leftLeg = { pitch = back },
		rightArm = { pitch = arm, roll = out },
		leftArm = { pitch = arm, roll = out },
	})
end

Clips.AirUp = {
	length = 0.6,
	loop = true,
	keys = { airUpKey(0, 38, -10, 55, 22), airUpKey(0.3, 32, -4, 50, 26), airUpKey(0.6, 38, -10, 55, 22) },
}

local function airDownKey(t: number, leg: number, back: number, legRoll: number, arm: number, out: number): Key
	return key(t, "sine", {
		root = { pitch = -4 },
		neck = { pitch = -8 },
		rightLeg = { pitch = leg, roll = legRoll },
		leftLeg = { pitch = back, roll = legRoll },
		rightArm = { pitch = arm, roll = out },
		leftArm = { pitch = arm, roll = out },
	})
end

Clips.AirDown = {
	length = 0.5,
	loop = true,
	keys = {
		airDownKey(0, 14, -8, 10, 25, 50),
		airDownKey(0.25, 20, -14, 12, 32, 58),
		airDownKey(0.5, 14, -8, 10, 25, 50),
	},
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

Clips.Slide = {
	length = 0.4,
	loop = true,
	keys = {
		key(0, "sine", {
			rightLeg = { pitch = 17 },
			leftLeg = { pitch = 68, roll = 12 },
			neck = { pitch = -55 },
			rightArm = { pitch = 30, roll = 35 },
			leftArm = { pitch = 30, roll = 35 },
		}),
		key(0.2, "sine", {
			rightLeg = { pitch = 13 },
			leftLeg = { pitch = 72, roll = 12 },
			neck = { pitch = -55 },
			rightArm = { pitch = 30, roll = 35 },
			leftArm = { pitch = 30, roll = 35 },
		}),
		key(0.4, "sine", {
			rightLeg = { pitch = 17 },
			leftLeg = { pitch = 68, roll = 12 },
			neck = { pitch = -55 },
			rightArm = { pitch = 30, roll = 35 },
			leftArm = { pitch = 30, roll = 35 },
		}),
	},
}

Clips.Dive = {
	length = 0.5,
	loop = true,
	keys = {
		key(0, "sine", {
			rightLeg = { pitch = -2 },
			leftLeg = { pitch = -14 },
			neck = { pitch = 60 },
			rightArm = { pitch = 170 },
			leftArm = { pitch = 170 },
		}),
		key(0.25, "sine", {
			rightLeg = { pitch = -14 },
			leftLeg = { pitch = -2 },
			neck = { pitch = 60 },
			rightArm = { pitch = 170 },
			leftArm = { pitch = 170 },
		}),
		key(0.5, "sine", {
			rightLeg = { pitch = -2 },
			leftLeg = { pitch = -14 },
			neck = { pitch = 60 },
			rightArm = { pitch = 170 },
			leftArm = { pitch = 170 },
		}),
	},
}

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
	-- Roll: a 360 degree forward spin with the sine in-out of the plan, written as linear keys every 0.05 s.
	local keys: { Key } = {}
	for i = 0, 10 do
		local t = i * 0.05
		local spin = 360 * (1 - math.cos(math.pi * t / 0.5)) / 2
		local dip = -1.2 * math.sin(math.pi * t / 0.5)
		local tuck: number
		if t < 0.05 then
			tuck = 95 * t / 0.05
		elseif t <= 0.4 + 1e-9 then
			tuck = 95
		else
			tuck = 95 * (0.5 - t) / 0.1
		end
		table.insert(
			keys,
			key(t, "linear", {
				root = { pitch = spin, pos = Vector3.new(0, dip, 0) },
				neck = { pitch = -40 },
				rightArm = { pitch = 70 },
				leftArm = { pitch = 70 },
				rightLeg = { pitch = tuck },
				leftLeg = { pitch = tuck },
			})
		)
	end
	Clips.Roll = { length = 0.5, loop = false, keys = keys }
end

do
	-- Crouch: a deep hunch, one leg forward, the chest breathing +-0.02 studs.
	local function crouchKey(t: number, y: number): Key
		return key(t, "sine", {
			root = { pitch = 40, pos = Vector3.new(0, y, 0) },
			neck = { pitch = 30 },
			rightLeg = { pitch = 52, roll = 3 },
			leftLeg = { pitch = -48, roll = 3 },
		})
	end
	Clips.Crouch = {
		length = 2.4,
		loop = true,
		keys = { crouchKey(0, -0.74), crouchKey(1.2, -0.70), crouchKey(2.4, -0.74) },
	}

	-- CrouchWalk: the legs swap at the contact keys (0, 0.5, 1) and cross at +-10 at the passing keys, with
	-- the root a little higher there; the root yaw turns against the legs.
	local function crouchWalkKey(t: number, right: number, left: number, y: number, yaw: number): Key
		return key(t, "sine", {
			root = { pitch = 40, yaw = yaw, pos = Vector3.new(0, y, 0) },
			neck = { pitch = 30 },
			rightLeg = { pitch = right, roll = 3 },
			leftLeg = { pitch = left, roll = 3 },
		})
	end
	Clips.CrouchWalk = {
		length = 1,
		loop = true,
		stride = 6,
		keys = {
			crouchWalkKey(0, 52, -48, -0.72, 4),
			crouchWalkKey(0.25, 10, -10, -0.6, 0),
			crouchWalkKey(0.5, -48, 52, -0.72, -4),
			crouchWalkKey(0.75, -10, 10, -0.6, 0),
			crouchWalkKey(1, 52, -48, -0.72, 4),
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

Clips.Mantle = {
	length = 0.5,
	loop = false,
	-- The right arm holds the ledge at pitch 170 for the first 0.3 s (0.3 of 0.5), then comes down; the root
	-- pitches 0 -> 20 -> 50 for the drop at the end. The 0.3 key sits on the straight line between its neighbours.
	keys = {
		key(0, "linear", {
			root = { pitch = 0 },
			rightArm = { pitch = 170 },
			leftArm = { pitch = 165 },
			rightLeg = { pitch = 0 },
			leftLeg = { pitch = 0 },
		}),
		key(0.25, "linear", {
			root = { pitch = 20 },
			rightArm = { pitch = 170 },
			leftArm = { pitch = 102.5 },
			rightLeg = { pitch = 80 },
			leftLeg = { pitch = 0 },
		}),
		key(0.3, "linear", {
			root = { pitch = 26 },
			rightArm = { pitch = 170 },
			leftArm = { pitch = 90 },
			rightLeg = { pitch = 64 },
			leftLeg = { pitch = 0 },
		}),
		key(0.5, "linear", {
			root = { pitch = 50 },
			rightArm = { pitch = 40 },
			leftArm = { pitch = 40 },
			rightLeg = { pitch = 0 },
			leftLeg = { pitch = 0 },
		}),
	},
}

-- Load-time check: keys sorted, every pose key a real joint.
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

return Clips
