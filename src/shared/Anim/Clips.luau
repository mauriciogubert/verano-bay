--!strict
-- R6 keyframe clips (docs/plans/r6-animation.md, "Clip numbers": starting values, tuned later in playtests).
-- All angles are degrees in Rig6's anatomical space. A clip is { length, loop, stride?, keys }, where a key
-- is { t, ease, pose } and `ease` shapes the segment that starts at the key. A joint a clip leaves out is
-- not driven by it. Cycles (Walk, Run, PistolSprint, RifleSprint, Crawl) have length 1: the player maps a
-- distance-driven phase 0..1 onto it, and `stride` is the studs travelled per cycle.
-- Notes on how the plan's wording maps to joint fields:
--   * An arm "yaw inward" is a sideways swing of the raised arm: a negative roll (roll + = out).
--   * "Right" in a cycle's first key means the right leg is the forward one.

local Rig6 = require("./Rig6")

export type Pose = Rig6.Pose
export type Key = { t: number, ease: string, pose: Pose }
export type Clip = { length: number, loop: boolean, stride: number?, keys: { Key } }

local function key(t: number, ease: string, pose: Pose): Key
	return { t = t, ease = ease, pose = pose }
end

-- A walk or run cycle: 4 keys at 0, 0.25, 0.5, 0.75 of the cycle and the first repeated at the end.
-- legFwd / legBack: the right leg's pitch at key 0 and the left leg's (swapped at 0.5); legMid: both at the
-- passing keys. Arms swing opposite their legs (unarmed). yawAmp turns the torso against the legs.
type Cycle = {
	legFwd: number,
	legBack: number,
	legMid: number,
	armSwing: number,
	rootPitch: number,
	yawAmp: number,
	bob: number,
	neckPitch: number,
}

local function cycle(c: Cycle): { Key }
	local function contact(t: number, rightLeg: number, leftLeg: number, sign: number): Key
		return key(t, "sine", {
			root = { pitch = c.rootPitch, yaw = c.yawAmp * sign, pos = Vector3.new(0, 0, 0) },
			neck = { pitch = c.neckPitch },
			rightLeg = { pitch = rightLeg },
			leftLeg = { pitch = leftLeg },
			rightArm = { pitch = -c.armSwing * sign },
			leftArm = { pitch = c.armSwing * sign },
		})
	end
	local function passing(t: number): Key
		return key(t, "sine", {
			root = { pitch = c.rootPitch, yaw = 0, pos = Vector3.new(0, c.bob, 0) },
			neck = { pitch = c.neckPitch },
			rightLeg = { pitch = c.legMid },
			leftLeg = { pitch = c.legMid },
			rightArm = { pitch = 0 },
			leftArm = { pitch = 0 },
		})
	end
	return {
		contact(0, c.legFwd, c.legBack, 1),
		passing(0.25),
		contact(0.5, c.legBack, c.legFwd, -1),
		passing(0.75),
		contact(1, c.legFwd, c.legBack, 1),
	}
end

-- A hold clip's arms over one cycle: pitch bobs by +-bob twice a cycle (up at 0.25 and 0.75, with Run's bob).
local function holdKeys(right: Rig6.Angles, left: Rig6.Angles, bob: number): { Key }
	local function at(t: number, delta: number): Key
		return key(t, "sine", {
			rightArm = { pitch = (right.pitch or 0) + delta, roll = right.roll, yaw = right.yaw },
			leftArm = { pitch = (left.pitch or 0) + delta, roll = left.roll, yaw = left.yaw },
		})
	end
	return { at(0, -bob), at(0.25, bob), at(0.5, -bob), at(0.75, bob), at(1, -bob) }
end

local Clips: { [string]: Clip } = {}

Clips.Idle = {
	length = 3,
	loop = true,
	keys = {
		key(0, "sine", {
			root = { pitch = 0 },
			neck = { pitch = 0 },
			rightLeg = { pitch = 0, roll = 4 },
			leftLeg = { pitch = 0, roll = 4 },
			rightArm = { pitch = 6, roll = 6 },
			leftArm = { pitch = 6, roll = 6 },
		}),
		key(1.5, "sine", {
			root = { pitch = 1.2 },
			neck = { pitch = 0 },
			rightLeg = { pitch = 0, roll = 4 },
			leftLeg = { pitch = 0, roll = 4 },
			rightArm = { pitch = 6, roll = 6 },
			leftArm = { pitch = 6, roll = 6 },
		}),
		key(3, "sine", {
			root = { pitch = 0 },
			neck = { pitch = 0 },
			rightLeg = { pitch = 0, roll = 4 },
			leftLeg = { pitch = 0, roll = 4 },
			rightArm = { pitch = 6, roll = 6 },
			leftArm = { pitch = 6, roll = 6 },
		}),
	},
}

Clips.Walk = {
	length = 1,
	loop = true,
	stride = 9,
	keys = cycle({
		legFwd = 30,
		legBack = -30,
		legMid = 0,
		armSwing = 25,
		rootPitch = 3,
		yawAmp = 4,
		bob = 0.06,
		neckPitch = 0,
	}),
}

Clips.Run = {
	length = 1,
	loop = true,
	stride = 14,
	keys = cycle({
		legFwd = 55,
		legBack = -45,
		legMid = 5,
		armSwing = 45,
		rootPitch = 12,
		yawAmp = 6,
		bob = 0.12,
		-- DEVIATION: the plan says -12, but a positive neck pitch looks up in Rig6, and the lean is forward.
		neckPitch = 12,
	}),
}

Clips.PistolSprint = {
	length = 1,
	loop = true,
	keys = holdKeys({ pitch = 45, roll = 10 }, { pitch = 45, roll = -30 }, 3),
}

Clips.RifleSprint = {
	length = 1,
	loop = true,
	keys = holdKeys({ pitch = 35, roll = -15 }, { pitch = 105, roll = -45 }, 3),
}

Clips.Air = {
	length = 0.6,
	loop = true,
	keys = {
		key(0, "sine", {
			rightLeg = { pitch = 30 },
			leftLeg = { pitch = -15 },
			rightArm = { pitch = 40, roll = 25 },
			leftArm = { pitch = 40, roll = 25 },
		}),
		key(0.3, "sine", {
			rightLeg = { pitch = -15 },
			leftLeg = { pitch = 30 },
			rightArm = { pitch = 40, roll = 25 },
			leftArm = { pitch = 40, roll = 25 },
		}),
		key(0.6, "sine", {
			rightLeg = { pitch = 30 },
			leftLeg = { pitch = -15 },
			rightArm = { pitch = 40, roll = 25 },
			leftArm = { pitch = 40, roll = 25 },
		}),
	},
}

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
	keys = {
		key(0, "linear", {
			root = { pitch = 0 },
			rightArm = { pitch = 165 },
			leftArm = { pitch = 165 },
			rightLeg = { pitch = 0 },
			leftLeg = { pitch = 0 },
		}),
		key(0.25, "linear", {
			root = { pitch = 20 },
			rightArm = { pitch = 102.5 },
			leftArm = { pitch = 102.5 },
			rightLeg = { pitch = 80 },
			leftLeg = { pitch = 0 },
		}),
		key(0.5, "linear", {
			root = { pitch = 0 },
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
