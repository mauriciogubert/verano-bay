--!strict
-- NPC keyframe clips for NpcAnimController: gaits, idles, fidgets, panic and seated loops.
-- Same shape as Clips.luau ({ length, loop, stride?, keys }, angles in degrees, Rig6 pose space).
-- Walk styles, Jog and Flee are cycles of length 1 with a stride (studs per cycle). Idles and
-- Cower / HandsUp loop by time. Fidgets are one-shots that start and end on neutral zeros, so they
-- blend over an idle cleanly. DriveIdle and SitIdle are ADDITIVE: small offsets on top of the seated
-- C0 pose the server keeps (NpcRig "sit").
-- Pure: no Instances, so Lune can test it.

local Rig6 = require("./Rig6")

export type Pose = Rig6.Pose
export type Key = { t: number, ease: string, pose: Pose }
export type Clip = { length: number, loop: boolean, stride: number?, keys: { Key } }

-- Speeds the services give NPCs (studs/s). Walk strides are one cycle (two steps) per second at the
-- walking speed; run strides give 3.5 steps a second (one cycle per 1.75 studs/s of speed).
local WALK_SPEED = 7 -- PedestrianService WALK_SPEED
local RUN_SPEED = 20 -- PedestrianService RUN_SPEED (jog and flee)
local OFFICER_RUN_SPEED = 17 -- Police.officerRunSpeed (Config/Police.luau)
local RUN_STEPS_DIVISOR = 1.75 -- run speed / this = run stride
local NECK_RATIO = 0.7 -- neck pitch as a share of the torso lean

local function key(t: number, pose: Pose): Key
	return { t = t, ease = "sine", pose = pose }
end

local function ang(pitch: number?, roll: number?, yaw: number?): Rig6.Angles
	return { pitch = pitch or 0, roll = roll or 0, yaw = yaw or 0 }
end

local function up(y: number): Vector3
	return Vector3.new(0, y, 0)
end

-- Gait -----------------------------------------------------------------------------------------

type Gait = {
	stride: number,
	legFwd: number,
	legBack: number,
	kick: number?, -- the push-off leg one eighth after contact (0.75 * legBack when left out)
	legPass: number,
	armFwd: number,
	armBack: number,
	armRoll: number,
	hold: number?, -- run gaits: the right arm is carried up at this pitch instead of swinging
	rootPitch: number,
	yawAmp: number,
	rollAmp: number,
	bobDown: number,
	bobUp: number,
	neckPitch: number,
}

local ARM_LAG = 0.06 -- cycles: the arms trail their legs
local HOLD_PUMP = 5 -- degrees the carried right arm pumps either way with the stride
local HOLD_ROLL = -6 -- a carried arm sits a little in toward the chest

-- One walk or run cycle: 9 keys at i / 8 (contact, down, passing, up, then the mirror), last = first.
-- Arms swing opposite their own-side leg. With `hold` the right arm is carried up, the way the player carries a
-- pistol, and only the left arm swings.
local function gait(g: Gait): Clip
	local keys: { Key } = {}
	for i = 0, 8 do
		local n = i % 8 -- key 8 repeats key 0
		local half = n % 4 -- position inside a half cycle
		local sign = if n < 4 then 1 else -1 -- +1 while the right leg leads
		local yaw, roll, bob = 0, 0, 0
		local lead, trail = 0, 0 -- pitch of the leg that leads this half cycle, and of the other leg
		if half == 0 then
			lead, trail = g.legFwd, g.legBack
			yaw = g.yawAmp
		elseif half == 1 then
			lead, trail = 0.55 * g.legFwd, g.kick or 0.75 * g.legBack
			yaw = 0.5 * g.yawAmp
			roll = g.rollAmp
			bob = -g.bobDown
		elseif half == 2 then
			lead, trail = 0, g.legPass
			roll = g.rollAmp / 2
		else
			lead, trail = 0.6 * g.legBack, 0.7 * g.legFwd
			yaw = -0.6 * g.yawAmp
			bob = g.bobUp
		end
		-- First half: the right leg leads. Second half the legs swap and the sides mirror.
		local rightLeg = if sign > 0 then lead else trail
		local leftLeg = if sign > 0 then trail else lead
		local rootYaw = yaw * sign
		local phase = n / 8
		local w = (1 - math.cos(2 * math.pi * (phase - ARM_LAG))) / 2 -- 0 at the right leg's contact + lag
		local rightArm = g.armBack + (g.armFwd - g.armBack) * w
		local rightRoll = g.armRoll
		if g.hold ~= nil then
			rightArm = g.hold + HOLD_PUMP * (2 * w - 1)
			rightRoll = HOLD_ROLL
		end
		local leftArm = g.armFwd + (g.armBack - g.armFwd) * w
		keys[i + 1] = key(i / 8, {
			root = { pitch = g.rootPitch, roll = roll * sign, yaw = rootYaw, pos = up(bob) },
			neck = ang(g.neckPitch, 0, -0.6 * rootYaw),
			rightArm = ang(rightArm, rightRoll, 0),
			leftArm = ang(leftArm, g.armRoll, 0),
			rightLeg = ang(rightLeg, 0, 0),
			leftLeg = ang(leftLeg, 0, 0),
		})
	end
	return { length = 1, loop = true, stride = g.stride, keys = keys }
end

-- Clips ----------------------------------------------------------------------------------------

local clips: { [string]: Clip } = {}

clips.Stroll = gait({
	stride = WALK_SPEED,
	legFwd = 26,
	legBack = -24,
	legPass = 10,
	armFwd = 26,
	armBack = -22,
	armRoll = 5,
	rootPitch = 9,
	yawAmp = 6,
	rollAmp = 3,
	bobDown = 0.06,
	bobUp = 0.05,
	neckPitch = NECK_RATIO * 9,
})
clips.Brisk = gait({
	stride = WALK_SPEED * 1.06,
	legFwd = 30,
	legBack = -30,
	legPass = 14,
	armFwd = 16,
	armBack = -14,
	armRoll = 3,
	rootPitch = 12,
	yawAmp = 4,
	rollAmp = 1.5,
	bobDown = 0.07,
	bobUp = 0.06,
	neckPitch = NECK_RATIO * 12,
})
clips.Slouch = gait({
	stride = WALK_SPEED * 0.94,
	legFwd = 22,
	legBack = -20,
	legPass = 8,
	armFwd = 9,
	armBack = -8,
	armRoll = 2,
	rootPitch = 15,
	yawAmp = 3,
	rollAmp = 2.5,
	bobDown = 0.05,
	bobUp = 0.03,
	neckPitch = NECK_RATIO * 15,
})

-- Run gaits carry themselves as the player does: the right hand up in front of the shoulder, the left arm
-- swinging loose with the stride.
local RUN_HOLD = 80
local RUN_ARM_ROLL = 6
local function jog(stride: number): Clip
	return gait({
		stride = stride,
		legFwd = 52,
		legBack = -42,
		kick = -54, -- the back leg follows through behind the body, as the player's run does
		legPass = 6,
		armFwd = 42,
		armBack = -32,
		armRoll = RUN_ARM_ROLL,
		hold = RUN_HOLD,
		rootPitch = 20,
		yawAmp = 6,
		rollAmp = 2.5,
		bobDown = 0.12,
		bobUp = 0.1,
		neckPitch = NECK_RATIO * 20,
	})
end
clips.Jog = jog(RUN_SPEED / RUN_STEPS_DIVISOR)
-- Officers run at their own speed with the jog's pose.
clips.Chase = jog(OFFICER_RUN_SPEED / RUN_STEPS_DIVISOR)
-- Panic: a wider swing, a deeper lean and a shoulder swing.
clips.Flee = gait({
	stride = RUN_SPEED / RUN_STEPS_DIVISOR,
	legFwd = 58,
	legBack = -48,
	kick = -60,
	legPass = 0,
	armFwd = 56,
	armBack = -42,
	armRoll = RUN_ARM_ROLL,
	hold = RUN_HOLD,
	rootPitch = 24,
	yawAmp = 8,
	rollAmp = 5,
	bobDown = 0.16,
	bobUp = 0.13,
	neckPitch = NECK_RATIO * 24,
})

-- Idles: relaxed stand, hands on hips, arms folded low. All share the hunch (root pitch +6, neck +4).
local IDLE_LEAN = 6
local IDLE_NECK = 4
clips.IdleA = {
	length = 4,
	loop = true,
	keys = {
		key(0, {
			root = { pitch = IDLE_LEAN, roll = 2, yaw = 0, pos = up(0) },
			neck = ang(IDLE_NECK, 0, 0),
			rightArm = ang(4, 5, 0),
			leftArm = ang(4, 5, 0),
			rightLeg = ang(0, 2, 0),
			leftLeg = ang(4, 7, 0),
		}),
		key(2, {
			root = { pitch = IDLE_LEAN + 1, roll = 2, yaw = 0, pos = up(0.02) },
			neck = ang(IDLE_NECK, 0, 0),
			rightArm = ang(5, 6, 0),
			leftArm = ang(5, 6, 0),
			rightLeg = ang(0, 2, 0),
			leftLeg = ang(4, 7, 0),
		}),
		key(4, {
			root = { pitch = IDLE_LEAN, roll = 2, yaw = 0, pos = up(0) },
			neck = ang(IDLE_NECK, 0, 0),
			rightArm = ang(4, 5, 0),
			leftArm = ang(4, 5, 0),
			rightLeg = ang(0, 2, 0),
			leftLeg = ang(4, 7, 0),
		}),
	},
}

local function idleB(t: number, pitch: number, y: number, neckYaw: number): Key
	return key(t, {
		root = { pitch = IDLE_LEAN + pitch, roll = -2, yaw = 0, pos = up(y) },
		neck = ang(IDLE_NECK, 0, neckYaw),
		rightArm = ang(-12, 26, 0),
		leftArm = ang(-12, 26, 0),
		rightLeg = ang(4, 7, 0),
		leftLeg = ang(0, 2, 0),
	})
end
clips.IdleB = {
	length = 5,
	loop = true,
	keys = { idleB(0, 0, 0, 0), idleB(2.5, 1, 0.02, 8), idleB(5, 0, 0, 0) },
}

local function idleC(t: number, pitch: number, y: number, neckPitch: number): Key
	return key(t, {
		root = { pitch = IDLE_LEAN + pitch, roll = 0, yaw = 0, pos = up(y) },
		neck = ang(IDLE_NECK + neckPitch, 0, 0),
		rightArm = ang(38, -22, 0),
		leftArm = ang(34, -24, 0),
		rightLeg = ang(0, 4, 0),
		leftLeg = ang(0, 4, 0),
	})
end
clips.IdleC = {
	length = 6,
	loop = true,
	keys = { idleC(0, 2, 0, -4), idleC(3, 3, 0.02, -2), idleC(6, 2, 0, -4) },
}

-- Fidgets (one-shots): every key drives the same joints, and the last key is all zeros.
clips.CheckWatch = {
	length = 2.4,
	loop = false,
	keys = {
		key(0, { leftArm = ang(0, 0, 0), neck = ang(0, 0, 0) }),
		key(0.5, { leftArm = ang(72, -28, 0), neck = ang(-22, 0, 18) }),
		key(1.7, { leftArm = ang(72, -28, 0), neck = ang(-24, 0, 18) }),
		key(2.4, { leftArm = ang(0, 0, 0), neck = ang(0, 0, 0) }),
	},
}

local function scratch(t: number, armPitch: number): Key
	return key(t, { rightArm = ang(armPitch, 8, 0), neck = ang(-6, 8, 0) })
end
clips.ScratchHead = {
	length = 2.0,
	loop = false,
	keys = {
		key(0, { rightArm = ang(0, 0, 0), neck = ang(0, 0, 0) }),
		scratch(0.45, 150),
		scratch(0.75, 158),
		scratch(1.05, 150),
		scratch(1.35, 158),
		key(2.0, { rightArm = ang(0, 0, 0), neck = ang(0, 0, 0) }),
	},
}

-- The hunch (root and neck pitch) is held through the look so the idle posture does not flatten;
-- the last key is neutral because the fidget weight is already 0 there.
local function lookKey(t: number, neckYaw: number, rootYaw: number, hunch: boolean): Key
	local lean = if hunch then IDLE_LEAN else 0
	local neckPitch = if hunch then IDLE_NECK else 0
	return key(t, {
		neck = ang(neckPitch, 0, neckYaw),
		root = { pitch = lean, roll = 0, yaw = rootYaw, pos = up(0) },
	})
end
clips.LookAround = {
	length = 3.2,
	loop = false,
	keys = {
		lookKey(0, 0, 0, true),
		lookKey(0.7, 42, 6, true),
		lookKey(1.5, 42, 6, true),
		lookKey(2.3, -38, -5, true),
		lookKey(2.8, -38, -5, true),
		lookKey(3.2, 0, 0, false),
	},
}

local function stretchKey(t: number, arms: number, rootPitch: number, neckPitch: number, y: number, roll: number): Key
	return key(t, {
		rightArm = ang(arms, roll, 0),
		leftArm = ang(arms, roll, 0),
		root = { pitch = rootPitch, roll = 0, yaw = 0, pos = up(y) },
		neck = ang(neckPitch, 0, 0),
	})
end
clips.Stretch = {
	length = 2.6,
	loop = false,
	keys = {
		stretchKey(0, 0, 0, 0, 0, 0),
		stretchKey(0.8, 165, -6, 16, 0.06, 14),
		stretchKey(1.6, 165, -6, 16, 0.06, 14),
		stretchKey(2.6, 0, 0, 0, 0, 0),
	},
}

-- Panic and surrender: the whole pose (the server leaves the stock C0s alone for these).
local function cowerKey(t: number, y: number, pitch: number, arms: number, neckPitch: number): Key
	return key(t, {
		root = { pitch = pitch, roll = 0, yaw = 0, pos = up(y) },
		neck = ang(neckPitch, 0, 0),
		rightArm = ang(arms, -24, 0),
		leftArm = ang(arms, -24, 0),
		rightLeg = ang(78, 0, 0),
		leftLeg = ang(78, 0, 0),
	})
end
clips.Cower = {
	length = 0.9,
	loop = true,
	keys = { cowerKey(0, -1.25, 30, 152, -30), cowerKey(0.45, -1.3, 33, 156, -34), cowerKey(0.9, -1.25, 30, 152, -30) },
}

local function handsKey(t: number, armPitch: number, armRoll: number, yaw: number, neckPitch: number): Key
	return key(t, {
		root = { pitch = -2, roll = 0, yaw = yaw, pos = up(0) },
		neck = ang(neckPitch, 0, 0),
		rightArm = ang(armPitch, armRoll, 0),
		leftArm = ang(armPitch, armRoll, 0),
		rightLeg = ang(0, 4, 0),
		leftLeg = ang(0, 4, 0),
	})
end
clips.HandsUp = {
	length = 2.4,
	loop = true,
	keys = { handsKey(0, 166, 18, 3, 4), handsKey(1.2, 162, 21, -3, 2), handsKey(2.4, 166, 18, 3, 4) },
}

-- Seated loops (additive over the server's seated C0 pose).
local function driveKey(t: number, rightPitch: number, leftPitch: number, y: number, neckPitch: number): Key
	return key(t, {
		rightArm = ang(rightPitch, -8, 0),
		leftArm = ang(leftPitch, -8, 0),
		root = { pitch = 0, roll = 0, yaw = 0, pos = up(y) },
		neck = ang(neckPitch, 0, 0),
	})
end
clips.DriveIdle = {
	length = 3,
	loop = true,
	keys = { driveKey(0, 22, 22, 0, 2), driveKey(1.5, 23, 21, 0.015, 3), driveKey(3, 22, 22, 0, 2) },
}

local function sitKey(t: number, neckYaw: number, y: number): Key
	return key(t, {
		neck = ang(0, 0, neckYaw),
		root = { pitch = 0, roll = 0, yaw = 0, pos = up(y) },
		rightArm = ang(-18, 0, 0),
		leftArm = ang(-18, 0, 0),
	})
end
clips.SitIdle = {
	length = 5,
	loop = true,
	keys = { sitKey(0, 0, 0), sitKey(2.5, 14, 0.015), sitKey(5, 0, 0) },
}

-- Load-time check: keys sorted, every pose key a real joint.
for name, clip in clips do
	local previous = -1
	for _, k in clip.keys do
		assert(k.t >= previous, `NpcClips.{name}: keys out of order`)
		previous = k.t
		for poseKey in k.pose :: any do
			assert(Rig6.JOINTS[poseKey] ~= nil, `NpcClips.{name}: unknown pose key {poseKey}`)
		end
	end
end

-- Exports -------------------------------------------------------------------------------------

local NpcClips = {}

NpcClips.clips = clips

NpcClips.WALK_SPEED = WALK_SPEED
NpcClips.RUN_SPEED = RUN_SPEED
NpcClips.OFFICER_RUN_SPEED = OFFICER_RUN_SPEED
NpcClips.RUN_STEPS_DIVISOR = RUN_STEPS_DIVISOR

-- The run clips: both arms are held in front, so the armed low-ready arm pose does not apply to them.
NpcClips.RUN_CLIPS = { Jog = true, Chase = true, Flee = true } :: { [string]: boolean }

NpcClips.FIDGETS = { "CheckWatch", "ScratchHead", "LookAround", "Stretch" } :: { string }

local WALK_STYLES = { [0] = "Stroll", [1] = "Brisk", [2] = "Slouch" } :: { [number]: string }
local IDLE_STYLES = { [0] = "IdleA", [1] = "IdleB", [2] = "IdleC" } :: { [number]: string }

-- The walk clip an NPC with this seed uses.
function NpcClips.walkStyle(seed: number): string
	return WALK_STYLES[seed % 3]
end

-- The idle clip an NPC with this seed uses.
function NpcClips.idleStyle(seed: number): string
	return IDLE_STYLES[(seed // 3) % 3]
end

return NpcClips
