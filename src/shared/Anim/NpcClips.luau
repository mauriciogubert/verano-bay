--!strict
-- NPC keyframe clips for NpcAnimController: gaits, idles, fidgets, panic and seated loops.
-- Same shape as Clips.luau ({ length, loop, stride?, keys }, angles in degrees, Rig6 pose space).
-- Walk styles, Jog, Chase and Flee are cycles of length 1 with a stride (studs per cycle). Idles and
-- Cower / HandsUp loop by time. Fidgets are one-shots that start and end on neutral zeros, so they
-- blend over an idle cleanly. DriveIdle and SitIdle are ADDITIVE: small offsets on top of the seated
-- C0 pose the server keeps (NpcRig "sit").
-- Gaits follow the player's (docs/plans/reference-video-2.md section 1): walks upright with the arms swinging
-- +-30 and no spread on a cycle near 1.05 s; runs are the player's sprint (arms +130 / -50, spread 15 forward and
-- 30 at the back peak, the torso twisting with the arms, a 0.55 s cycle); an armed runner (Chase) holds the
-- pistol forward the way the player's pistol sprint does.
-- Every key uses the "cubic" ease (Sampler: a spline through the neighbouring keys), so limbs sweep through the
-- keys instead of stopping at each one. Pure: no Instances, so Lune can test it.

local Rig6 = require("./Rig6")
local Stance = require("./Stance")

export type Pose = Rig6.Pose
export type Key = { t: number, ease: string, pose: Pose }
export type Clip = { length: number, loop: boolean, stride: number?, keys: { Key } }

-- Speeds the services give NPCs (studs/s), and the seconds per gait cycle (two steps): stride = speed * cycle.
local WALK_SPEED = 7 -- PedestrianService WALK_SPEED
local RUN_SPEED = 20 -- PedestrianService RUN_SPEED (jog and flee)
local OFFICER_RUN_SPEED = 17 -- Police.officerRunSpeed (Config/Police.luau)
local WALK_CYCLE = 1.05
local RUN_CYCLE = 0.55

local function key(t: number, pose: Pose): Key
	return { t = t, ease = "cubic", pose = pose }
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
	armRollBack: number?, -- extra spread at the back peak, scaled by how far back the arm is (0 when left out)
	hold: boolean?, -- the right arm holds the pistol forward (Stance.PISTOL_SPRINT) instead of swinging
	rootPitch: number,
	yawAmp: number,
	rollAmp: number,
	bobDown: number,
	bobUp: number,
	neckPitch: number,
}

-- One walk or run cycle: 9 keys at i / 8 (contact, down, passing, up, then the mirror), last = first.
-- Arms swing opposite their own-side leg with no lag, so their extremes land on keys 0 and 4 (a lag would put
-- them between keys and clip the swing). With `hold` the right arm holds the pistol forward, pumping with the
-- stride, and only the left arm swings.
local function gait(g: Gait): Clip
	local rollBack = g.armRollBack or 0
	local function armRoll(w: number): number -- w: 0 with the arm forward, 1 with it back
		return g.armRoll + rollBack * w
	end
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
		local w = (1 - math.cos(2 * math.pi * phase)) / 2 -- 0 at the right leg's contact: the right arm back
		local rightArm = g.armBack + (g.armFwd - g.armBack) * w
		local rightRoll = armRoll(1 - w)
		if g.hold == true then
			local held = Stance.PISTOL_SPRINT
			rightArm = held.pitch + held.pump * (2 * w - 1)
			rightRoll = held.roll
		end
		local leftArm = g.armFwd + (g.armBack - g.armFwd) * w
		keys[i + 1] = key(i / 8, {
			root = { pitch = g.rootPitch, roll = roll * sign, yaw = rootYaw, pos = up(bob) },
			neck = ang(g.neckPitch, 0, -0.6 * rootYaw),
			rightArm = ang(rightArm, rightRoll, 0),
			leftArm = ang(leftArm, armRoll(w), 0),
			rightLeg = ang(rightLeg, 0, 0),
			leftLeg = ang(leftLeg, 0, 0),
		})
	end
	return { length = 1, loop = true, stride = g.stride, keys = keys }
end

-- Clips ----------------------------------------------------------------------------------------

local clips: { [string]: Clip } = {}

-- Walks: upright (no forward lean), arms +-30 with no spread; the styles differ in the legs and the tempo.
local WALK_ARM = 30
clips.Stroll = gait({
	stride = WALK_SPEED * WALK_CYCLE,
	legFwd = 26,
	legBack = -24,
	legPass = 10,
	armFwd = WALK_ARM,
	armBack = -WALK_ARM,
	armRoll = 0,
	rootPitch = 0,
	yawAmp = 4,
	rollAmp = 3,
	bobDown = 0.06,
	bobUp = 0.05,
	neckPitch = 0,
})
clips.Brisk = gait({
	stride = WALK_SPEED * WALK_CYCLE * 1.06,
	legFwd = 30,
	legBack = -30,
	legPass = 14,
	armFwd = WALK_ARM,
	armBack = -WALK_ARM,
	armRoll = 0,
	rootPitch = 0,
	yawAmp = 3,
	rollAmp = 1.5,
	bobDown = 0.07,
	bobUp = 0.06,
	neckPitch = 0,
})
clips.Slouch = gait({
	stride = WALK_SPEED * WALK_CYCLE * 0.94,
	legFwd = 22,
	legBack = -20,
	legPass = 8,
	armFwd = WALK_ARM,
	armBack = -WALK_ARM,
	armRoll = 0,
	rootPitch = 0,
	yawAmp = 2,
	rollAmp = 2.5,
	bobDown = 0.05,
	bobUp = 0.03,
	neckPitch = 0,
})

-- Runs: the player's sprint. The torso leans 13 here and the travel lean (Lean.luau) adds about 5 at run speed,
-- about 18 in all; the neck gives the clip's lean back so the head looks ahead. A negative yawAmp twists the
-- torso with the arms (the back-swinging arm's shoulder comes back), as the player's run does.
local RUN_LEAN = 13
local function run(stride: number, hold: boolean): Clip
	return gait({
		stride = stride,
		legFwd = 45,
		legBack = -60,
		kick = -65, -- the back leg follows through nearly flat behind the body, as the player's run does
		legPass = -10,
		armFwd = 130,
		armBack = -50,
		armRoll = 15,
		armRollBack = 15,
		hold = hold,
		rootPitch = RUN_LEAN,
		yawAmp = -20,
		rollAmp = 3,
		bobDown = 0.12,
		bobUp = 0.12,
		neckPitch = RUN_LEAN,
	})
end
clips.Jog = run(RUN_SPEED * RUN_CYCLE, false)
-- Officers and armed NPCs run at their own speed with the pistol held forward.
clips.Chase = run(OFFICER_RUN_SPEED * RUN_CYCLE, true)
-- Panic: the sprint with a deeper lean and more shoulder swing and side rock.
clips.Flee = gait({
	stride = RUN_SPEED * RUN_CYCLE,
	legFwd = 48,
	legBack = -60,
	kick = -65,
	legPass = -12,
	armFwd = 130,
	armBack = -50,
	armRoll = 15,
	armRollBack = 15,
	rootPitch = 16,
	yawAmp = -18,
	rollAmp = 8,
	bobDown = 0.14,
	bobUp = 0.13,
	neckPitch = 16,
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

-- The crowd (AmbientCrowdController): talking, phones, stalls, work, dancing. Loops; the Sit* ones are additive.
local function crowd(length: number, frames: { { number } }): Clip
	-- each frame: root pitch, yaw, y | neck pitch, yaw | right arm pitch, roll | left arm pitch, roll | right leg, left leg
	local keys: { Key } = {}
	for i = 0, #frames do
		local f = frames[i % #frames + 1]
		keys[i + 1] = key(length * i / #frames, {
			root = { pitch = f[1], roll = 0, yaw = f[2], pos = up(f[3]) },
			neck = ang(f[4], 0, f[5]),
			rightArm = ang(f[6], f[7], 0),
			leftArm = ang(f[8], f[9], 0),
			rightLeg = ang(f[10], 4, 0),
			leftLeg = ang(f[11], 4, 0),
		})
	end
	return { length = length, loop = true, keys = keys }
end
clips.Talk = crowd(3.6, {
	{ 3, 0, 0, 2, 0, 46, 8, 10, 4, 0, 4 },
	{ 5, 6, 0.02, -4, 6, 72, 16, 38, 10, 0, 4 },
	{ 2, -5, 0, 5, -4, 50, 24, 62, 18, 2, 2 },
	{ 5, 3, 0.02, -2, 3, 80, 4, 20, 6, 0, 4 },
})
clips.Listen = crowd(4.4, {
	{ 6, 0, 0, 0, 0, 38, -22, 34, -24, 0, 0 },
	{ 6, 2, 0.01, -9, 4, 38, -22, 34, -24, 0, 0 },
	{ 7, -2, 0, 3, -3, 39, -22, 35, -24, 0, 0 },
	{ 6, 0, 0.01, -8, 0, 38, -22, 34, -24, 0, 0 },
})
clips.Text = crowd(4, {
	{ 5, 0, 0, -24, 0, 62, -16, 6, 5, 0, 5 },
	{ 5, 1, 0.01, -26, 2, 65, -17, 6, 5, 0, 5 },
	{ 6, 0, 0, -22, -2, 61, -15, 7, 6, 0, 5 },
})
clips.Call = crowd(2.4, {
	{ 4, 0, 0, -4, -10, 148, -26, 6, 5, 0, 5 },
	{ 7, 8, 0.02, 4, -16, 151, -26, 58, 12, 0, 5 },
	{ 3, -6, 0, -6, -6, 147, -26, 84, 4, 2, 3 },
})
clips.Drink = crowd(5, {
	{ 4, 0, 0, 0, 0, 48, -10, 6, 5, 0, 5 },
	{ 4, 4, 0, 2, 8, 50, -10, 6, 5, 0, 5 },
	{ -3, 0, 0, 14, 0, 128, -18, 6, 5, 0, 5 },
	{ 4, -4, 0, 0, -6, 50, -10, 6, 5, 0, 5 },
})
clips.Serve = crowd(3, {
	{ 10, 0, 0, -10, 0, 52, -8, 66, -6, 0, 0 },
	{ 12, 10, 0, -12, 6, 74, 4, 48, -10, 0, 0 },
	{ 6, 0, 0.02, 4, 0, 56, -8, 60, -6, 0, 0 },
	{ 12, -10, 0, -12, -6, 48, -10, 76, 4, 0, 0 },
})
clips.Browse = crowd(5.2, {
	{ 8, 0, 0, -10, 10, -10, 22, -10, 22, 0, 0 },
	{ 12, 8, -0.02, -14, 16, 58, 4, -8, 20, 0, 0 },
	{ 10, 4, 0, -8, -4, 40, 6, -8, 20, 0, 0 },
	{ 7, -8, 0, -6, -16, -10, 22, -10, 22, 0, 0 },
})
clips.Work = crowd(1.3, {
	{ 26, 6, -0.05, -8, 0, 150, -6, 132, -10, 8, -8 },
	{ 40, -4, -0.12, 6, 0, 52, -8, 44, -12, 10, -8 },
	{ 34, 0, -0.08, 0, 0, 84, -8, 72, -12, 9, -8 },
})
clips.Dance = crowd(1.04, {
	{ 2, 14, -0.12, 6, -8, 120, 30, 40, 26, 14, -6 },
	{ 6, 0, 0.1, -4, 0, 84, 16, 84, 16, 0, 0 },
	{ 2, -14, -0.12, 6, 8, 40, 26, 120, 30, -6, 14 },
	{ 6, 0, 0.1, -4, 0, 84, 16, 84, 16, 0, 0 },
})
clips.DanceB = crowd(1.04, {
	{ -2, 10, -0.08, 10, 0, 168, 16, 168, 16, 6, 0 },
	{ 4, 0, 0.14, 0, 0, 140, 26, 140, 26, 0, 6 },
	{ -2, -10, -0.08, 10, 0, 168, 16, 168, 16, 0, 6 },
	{ 4, 0, 0.14, 0, 0, 140, 26, 140, 26, 6, 0 },
})
clips.Cheer = crowd(2.2, {
	{ 0, 0, 0, 4, 0, 24, 8, 24, 8, 0, 0 },
	{ -4, 4, 0.2, 10, 0, 170, 18, 164, 18, 0, 0 },
	{ -2, -4, 0, 8, 0, 150, 24, 150, 24, 0, 0 },
	{ 4, 0, 0, 0, 0, 64, -20, 64, -20, 0, 0 },
})
clips.Wave = crowd(1.8, {
	{ 2, 0, 0, 4, 0, 160, 10, 4, 5, 0, 3 },
	{ 2, 2, 0, 4, 0, 160, 34, 4, 5, 0, 3 },
})
clips.SitTalk = crowd(3.2, {
	{ 0, 0, 0, 0, 10, -10, 4, -26, 0, 0, 0 },
	{ 4, 4, 0, -6, -8, 24, 10, -20, 0, 0, 0 },
	{ 1, -3, 0, 5, 6, 4, 14, 14, 8, 0, 0 },
})
clips.SitText = crowd(4, {
	{ 4, 0, 0, -24, 0, 6, -16, -30, 0, 0, 0 },
	{ 5, 0, 0.01, -26, 2, 8, -17, -30, 0, 0, 0 },
})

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
NpcClips.WALK_CYCLE = WALK_CYCLE
NpcClips.RUN_CYCLE = RUN_CYCLE

-- The run clips: the armed hold overlay does not apply to them (Chase already holds the pistol forward).
NpcClips.RUN_CLIPS = { Jog = true, Chase = true, Flee = true } :: { [string]: boolean }

NpcClips.FIDGETS = { "CheckWatch", "ScratchHead", "LookAround", "Stretch" } :: { string }

-- NpcAnim states of the crowd and the clip each plays.
NpcClips.AMBIENT = {
	talk = "Talk",
	listen = "Listen",
	text = "Text",
	call = "Call",
	drink = "Drink",
	serve = "Serve",
	browse = "Browse",
	work = "Work",
	dance = "Dance",
	danceB = "DanceB",
	cheer = "Cheer",
	wave = "Wave",
	sitTalk = "SitTalk",
	sitText = "SitText",
} :: { [string]: string }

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
