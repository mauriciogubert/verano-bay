--!strict
-- Pure clip sampling and pose blending (no Instances), so Lune can test it.
-- A clip is { length, loop, stride?, keys = { { t, ease, pose } } }; `ease` shapes the segment that
-- starts at that key. Poses are partial: a joint a pose leaves out is not driven by it.

local Rig6 = require("./Rig6")

export type Pose = Rig6.Pose
export type Key = { t: number, ease: string, pose: Pose }
export type Clip = { length: number, loop: boolean, stride: number?, keys: { Key } }

local Sampler = {}

-- Eases a in 0..1. kind: "linear", "sine" (in-out), "out" (cubic out) or "in" (cubic in).
function Sampler.ease(kind: string, a: number): number
	local x = math.clamp(a, 0, 1)
	if kind == "sine" then
		return (1 - math.cos(math.pi * x)) / 2
	elseif kind == "out" then
		local inv = 1 - x
		return 1 - inv * inv * inv
	elseif kind == "in" then
		return x * x * x
	end
	return x
end

local function mix(a: number?, b: number?, w: number): number?
	if a == nil and b == nil then
		return nil
	end
	return (a or 0) * (1 - w) + (b or 0) * w
end

local function sum(a: number?, b: number?): number?
	if a == nil and b == nil then
		return nil
	end
	return (a or 0) + (b or 0)
end

local function blendAngles(a: Rig6.Angles?, b: Rig6.Angles?, w: number): Rig6.Angles?
	if a == nil then
		return b
	end
	if b == nil then
		return a
	end
	return { pitch = mix(a.pitch, b.pitch, w), roll = mix(a.roll, b.roll, w), yaw = mix(a.yaw, b.yaw, w) }
end

local function blendRoot(a: Rig6.RootAngles?, b: Rig6.RootAngles?, w: number): Rig6.RootAngles?
	if a == nil then
		return b
	end
	if b == nil then
		return a
	end
	local pos: Vector3? = nil
	if a.pos ~= nil or b.pos ~= nil then
		pos = (a.pos or Vector3.new()) * (1 - w) + (b.pos or Vector3.new()) * w
	end
	return {
		pitch = mix(a.pitch, b.pitch, w),
		roll = mix(a.roll, b.roll, w),
		yaw = mix(a.yaw, b.yaw, w),
		pos = pos,
	}
end

-- Per joint, per field linear blend. A joint only one pose drives is passed through unchanged;
-- when both drive it, a field one of them leaves out counts as 0.
function Sampler.blend(a: Pose, b: Pose, w: number): Pose
	local out: Pose = {}
	out.root = blendRoot(a.root, b.root, w)
	out.neck = blendAngles(a.neck, b.neck, w)
	out.rightArm = blendAngles(a.rightArm, b.rightArm, w)
	out.leftArm = blendAngles(a.leftArm, b.leftArm, w)
	out.rightLeg = blendAngles(a.rightLeg, b.rightLeg, w)
	out.leftLeg = blendAngles(a.leftLeg, b.leftLeg, w)
	return out
end

-- A pose with every joint present at zero (the standing default).
function Sampler.neutral(): Pose
	return {
		root = { pitch = 0, roll = 0, yaw = 0, pos = Vector3.new() },
		neck = { pitch = 0, roll = 0, yaw = 0 },
		rightArm = { pitch = 0, roll = 0, yaw = 0 },
		leftArm = { pitch = 0, roll = 0, yaw = 0 },
		rightLeg = { pitch = 0, roll = 0, yaw = 0 },
		leftLeg = { pitch = 0, roll = 0, yaw = 0 },
	}
end

-- Samples a clip at time t: loops wrap, one-shots clamp to their last key.
function Sampler.sample(clip: Clip, t: number): Pose
	local keys = clip.keys
	local count = #keys
	local time = t
	if clip.loop and clip.length > 0 then
		time = t % clip.length
	end
	local first = keys[1]
	local last = keys[count]
	if time <= first.t then
		return first.pose
	end
	if time >= last.t then
		return last.pose
	end
	for i = 1, count - 1 do
		local k0, k1 = keys[i], keys[i + 1]
		if time >= k0.t and time < k1.t then
			local span = k1.t - k0.t
			local a = if span > 0 then (time - k0.t) / span else 1
			return Sampler.blend(k0.pose, k1.pose, Sampler.ease(k0.ease, a))
		end
	end
	return last.pose
end

-- Cycle phase (0..1) after travelling speed * dt studs; stride = studs per cycle.
function Sampler.advancePhase(phase: number, speed: number, dt: number, stride: number): number
	if stride <= 0 then
		return phase
	end
	return (phase + speed * dt / stride) % 1
end

-- The clip time a phase (0..1) stands for.
function Sampler.phaseTime(clip: Clip, phase: number): number
	return (phase % 1) * clip.length
end

-- Moves a crossfade weight toward `target` (0 or 1) so a full fade takes `duration` seconds.
function Sampler.stepWeight(weight: number, target: number, dt: number, duration: number): number
	if duration <= 0 then
		return target
	end
	local step = dt / duration
	if weight < target then
		return math.min(target, weight + step)
	end
	return math.max(target, weight - step)
end

-- Upper layer over a base pose: arms and neck blend from the base toward `upper` by w (a base
-- joint it leaves out counts as 0), and the upper layer's root yaw adds to the base's.
function Sampler.overlay(base: Pose, upper: Pose, w: number): Pose
	local out: Pose = {
		root = base.root,
		neck = base.neck,
		rightArm = base.rightArm,
		leftArm = base.leftArm,
		rightLeg = base.rightLeg,
		leftLeg = base.leftLeg,
	}
	if upper.neck ~= nil then
		out.neck = blendAngles(base.neck or {}, upper.neck, w)
	end
	if upper.rightArm ~= nil then
		out.rightArm = blendAngles(base.rightArm or {}, upper.rightArm, w)
	end
	if upper.leftArm ~= nil then
		out.leftArm = blendAngles(base.leftArm or {}, upper.leftArm, w)
	end
	local upperRoot = upper.root
	if upperRoot ~= nil and upperRoot.yaw ~= nil then
		local baseRoot: Rig6.RootAngles = base.root or {}
		out.root = {
			pitch = baseRoot.pitch,
			roll = baseRoot.roll,
			yaw = (baseRoot.yaw or 0) + upperRoot.yaw * w,
			pos = baseRoot.pos,
		}
	end
	return out
end

local function addAngles(a: Rig6.Angles?, b: Rig6.Angles?): Rig6.Angles?
	if a == nil then
		return b
	end
	if b == nil then
		return a
	end
	return { pitch = sum(a.pitch, b.pitch), roll = sum(a.roll, b.roll), yaw = sum(a.yaw, b.yaw) }
end

-- Adds an additive pose (recoil, breathing) on top of a base pose, joint by joint.
function Sampler.add(base: Pose, delta: Pose): Pose
	local out: Pose = {
		neck = addAngles(base.neck, delta.neck),
		rightArm = addAngles(base.rightArm, delta.rightArm),
		leftArm = addAngles(base.leftArm, delta.leftArm),
		rightLeg = addAngles(base.rightLeg, delta.rightLeg),
		leftLeg = addAngles(base.leftLeg, delta.leftLeg),
	}
	local a, b = base.root, delta.root
	if a == nil then
		out.root = b
	elseif b == nil then
		out.root = a
	else
		local pos: Vector3? = nil
		if a.pos ~= nil or b.pos ~= nil then
			pos = (a.pos or Vector3.new()) + (b.pos or Vector3.new())
		end
		out.root = { pitch = sum(a.pitch, b.pitch), roll = sum(a.roll, b.roll), yaw = sum(a.yaw, b.yaw), pos = pos }
	end
	return out
end

-- Fills the joints a pose leaves out with zero, so a crossfade to it fades the missing joints out.
function Sampler.filled(pose: Pose): Pose
	local zero = Sampler.neutral()
	return {
		root = pose.root or zero.root,
		neck = pose.neck or zero.neck,
		rightArm = pose.rightArm or zero.rightArm,
		leftArm = pose.leftArm or zero.leftArm,
		rightLeg = pose.rightLeg or zero.rightLeg,
		leftLeg = pose.leftLeg or zero.leftLeg,
	}
end

-- Exponential approach of `current` to `target` with time constant `tau` (seconds); tau <= 0 jumps.
function Sampler.damp(current: number, target: number, dt: number, tau: number): number
	if tau <= 0 then
		return target
	end
	return target + (current - target) * math.exp(-dt / tau)
end

-- Wraps an angle in degrees into -180..180.
function Sampler.wrapDeg(a: number): number
	return (a + 180) % 360 - 180
end

-- Keep Rig6 a real dependency: the pose keys every sampler loop agrees on.
Sampler.KEYS = Rig6.KEYS

return Sampler
