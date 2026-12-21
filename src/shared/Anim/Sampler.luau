--!strict
-- Pure clip sampling and pose blending (no Instances), so Lune can test it.
-- A clip is { length, loop, stride?, keys = { { t, ease, pose } } }; `ease` shapes the segment that
-- starts at that key. Poses are partial: a joint a pose leaves out is not driven by it.
-- "cubic" segments are a monotone cubic Hermite spline through the neighbouring keys (PCHIP,
-- Fritsch-Butland slopes): the motion is C1 across keys, never overshoots between two keys, and only
-- stops at a real extreme. Every other ease shapes its segment alone, so the limb stops at both keys.

local Rig6 = require("./Rig6")

export type Pose = Rig6.Pose
export type Key = { t: number, ease: string, pose: Pose }
export type Clip = { length: number, loop: boolean, stride: number?, keys: { Key } }

local Sampler = {}

-- The scalar channels of a pose, in a fixed order: root pitch, roll, yaw, pos X, Y, Z, then pitch, roll
-- and yaw of each joint in LIMBS order (flatten, unflatten and the cubic ease all use this order).
Sampler.CHANNELS = 21
local CHANNELS = Sampler.CHANNELS
local ANGLE_FIELDS = { "pitch", "roll", "yaw" }
local LIMBS = { "neck", "rightArm", "leftArm", "rightLeg", "leftLeg" }
-- The channel just before each joint's pitch.
local LIMB_BASE: { [string]: number } = { neck = 6, rightArm = 9, leftArm = 12, rightLeg = 15, leftLeg = 18 }

-- Eases a in 0..1. kind: "linear", "sine" (in-out), "out" (cubic out), "in" (cubic in) or "cubic"
-- (smoothstep here; inside a clip "cubic" is the spline through the neighbouring keys).
function Sampler.ease(kind: string, a: number): number
	local x = math.clamp(a, 0, 1)
	if kind == "sine" then
		return (1 - math.cos(math.pi * x)) / 2
	elseif kind == "cubic" then
		return x * x * (3 - 2 * x)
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

-- Cubic ease ----------------------------------------------------------------------------------------

-- The value a pose gives channel c, or nil if it does not drive that channel.
local function channelValue(pose: Pose, c: number): number?
	if c <= 6 then
		local root = pose.root
		if root == nil then
			return nil
		end
		if c <= 3 then
			return (root :: any)[ANGLE_FIELDS[c]]
		end
		local pos = root.pos
		if pos == nil then
			return nil
		end
		return if c == 4 then pos.X elseif c == 5 then pos.Y else pos.Z
	end
	local angles = (pose :: any)[LIMBS[(c - 7) // 3 + 1]]
	if angles == nil then
		return nil
	end
	return angles[ANGLE_FIELDS[(c - 7) % 3 + 1]]
end

-- The slope at a key from the secants on either side (d0 over a span h0 before it, d1 over h1 after).
local function pchipSlope(d0: number, d1: number, h0: number, h1: number): number
	if d0 == 0 or d1 == 0 or (d0 > 0) ~= (d1 > 0) then
		return 0 -- an extreme or a flat: the limb turns around (or holds) here
	end
	local w1, w2 = 2 * h1 + h0, h1 + 2 * h0
	return (w1 + w2) / (w1 / d0 + w2 / d1) -- weighted harmonic mean (Fritsch-Butland)
end

-- Per clip, per key, per channel: the slope (units per second of clip time). Filled on the first cubic
-- sample of a clip, so a clip table must not be mutated after it has been sampled. Weak keys: a clip
-- that is dropped takes its slopes with it.
local slopeCache: { [Clip]: { { number } } } = setmetatable({}, { __mode = "k" }) :: any

local function slopesFor(clip: Clip): { { number } }
	local cached = slopeCache[clip]
	if cached ~= nil then
		return cached
	end
	local keys = clip.keys
	local count = #keys
	-- A loop whose last key closes the cycle (t = length, as every loop clip does) wraps: the key before
	-- key 1 is key count-1 one length earlier, the key after the last is key 2 one length later, so the
	-- first and last keys get the same slope. One-shots start and settle at rest: slope 0 at both ends.
	local wraps = clip.loop and count >= 3 and keys[1].t == 0 and keys[count].t == clip.length
	local slopes: { { number } } = {}
	for i = 1, count do
		local row = table.create(CHANNELS, 0)
		local before: Key?, after: Key? = nil, nil
		local beforeT, afterT = 0, 0
		if i > 1 then
			before, beforeT = keys[i - 1], keys[i - 1].t
		elseif wraps then
			before, beforeT = keys[count - 1], keys[count - 1].t - clip.length
		end
		if i < count then
			after, afterT = keys[i + 1], keys[i + 1].t
		elseif wraps then
			after, afterT = keys[2], keys[2].t + clip.length
		end
		local h0, h1 = keys[i].t - beforeT, afterT - keys[i].t
		if before ~= nil and after ~= nil and h0 > 0 and h1 > 0 then
			for c = 1, CHANNELS do
				local v = channelValue(keys[i].pose, c)
				local a = channelValue(before.pose, c)
				local b = channelValue(after.pose, c)
				-- A neighbour without the channel counts as a flat secant: slope 0 (the old stop).
				if v ~= nil and a ~= nil and b ~= nil then
					row[c] = pchipSlope((v - a) / h0, (b - v) / h1, h0, h1)
				end
			end
		end
		slopes[i] = row
	end
	slopeCache[clip] = slopes
	return slopes
end

-- One Hermite segment of span h at s in 0..1. Written so that equal endpoints with zero slopes give
-- exactly p0 (a held key stays exact).
local function hermite(p0: number, p1: number, m0: number, m1: number, h: number, s: number): number
	local s2, s3 = s * s, s * s * s
	return p0 + (p1 - p0) * (3 * s2 - 2 * s3) + h * (m0 * (s3 - 2 * s2 + s) + m1 * (s3 - s2))
end

local function cubicField(
	c: number,
	a: number?,
	b: number?,
	m0: { number },
	m1: { number },
	h: number,
	s: number
): number?
	if a == nil and b == nil then
		return nil
	end
	return hermite(a or 0, b or 0, m0[c], m1[c], h, s)
end

-- The same joint rules as blend: a joint only one key drives passes through, a missing field counts as 0.
local function cubicAngles(
	a: Rig6.Angles?,
	b: Rig6.Angles?,
	base: number,
	m0: { number },
	m1: { number },
	h: number,
	s: number
): Rig6.Angles?
	if a == nil then
		return b
	end
	if b == nil then
		return a
	end
	return {
		pitch = cubicField(base + 1, a.pitch, b.pitch, m0, m1, h, s),
		roll = cubicField(base + 2, a.roll, b.roll, m0, m1, h, s),
		yaw = cubicField(base + 3, a.yaw, b.yaw, m0, m1, h, s),
	}
end

local function cubicRoot(
	a: Rig6.RootAngles?,
	b: Rig6.RootAngles?,
	m0: { number },
	m1: { number },
	h: number,
	s: number
): Rig6.RootAngles?
	if a == nil then
		return b
	end
	if b == nil then
		return a
	end
	local pos: Vector3? = nil
	if a.pos ~= nil or b.pos ~= nil then
		local p0, p1 = a.pos or Vector3.new(), b.pos or Vector3.new()
		pos = Vector3.new(
			hermite(p0.X, p1.X, m0[4], m1[4], h, s),
			hermite(p0.Y, p1.Y, m0[5], m1[5], h, s),
			hermite(p0.Z, p1.Z, m0[6], m1[6], h, s)
		)
	end
	return {
		pitch = cubicField(1, a.pitch, b.pitch, m0, m1, h, s),
		roll = cubicField(2, a.roll, b.roll, m0, m1, h, s),
		yaw = cubicField(3, a.yaw, b.yaw, m0, m1, h, s),
		pos = pos,
	}
end

-- The pose on the cubic segment from key i to key i+1 (span h) at s in 0..1.
local function cubicSegment(clip: Clip, i: number, s: number, h: number): Pose
	local slopes = slopesFor(clip)
	local p0, p1 = clip.keys[i].pose, clip.keys[i + 1].pose
	local m0, m1 = slopes[i], slopes[i + 1]
	return {
		root = cubicRoot(p0.root, p1.root, m0, m1, h, s),
		neck = cubicAngles(p0.neck, p1.neck, LIMB_BASE.neck, m0, m1, h, s),
		rightArm = cubicAngles(p0.rightArm, p1.rightArm, LIMB_BASE.rightArm, m0, m1, h, s),
		leftArm = cubicAngles(p0.leftArm, p1.leftArm, LIMB_BASE.leftArm, m0, m1, h, s),
		rightLeg = cubicAngles(p0.rightLeg, p1.rightLeg, LIMB_BASE.rightLeg, m0, m1, h, s),
		leftLeg = cubicAngles(p0.leftLeg, p1.leftLeg, LIMB_BASE.leftLeg, m0, m1, h, s),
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
			if k0.ease == "cubic" then
				return cubicSegment(clip, i, a, span)
			end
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

-- Smoothstep on x clamped to 0..1: a crossfade weight with no velocity jump at either end.
function Sampler.smooth(x: number): number
	local a = math.clamp(x, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Position after t seconds of a value at x0 moving at v0 whose speed halves every `halfLife` seconds
-- (the outgoing motion a dead blend carries on). halfLife <= 0 stops it dead.
function Sampler.extrapolate(x0: number, v0: number, t: number, halfLife: number): number
	if halfLife <= 0 then
		return x0
	end
	local lambda = math.log(2) / halfLife
	return x0 + v0 * (1 - math.exp(-lambda * t)) / lambda
end

-- The pose as CHANNELS numbers in the fixed channel order; anything the pose leaves out is 0.
function Sampler.flatten(pose: Pose): { number }
	local out = table.create(CHANNELS, 0)
	local root = pose.root
	if root ~= nil then
		out[1], out[2], out[3] = root.pitch or 0, root.roll or 0, root.yaw or 0
		local pos = root.pos
		if pos ~= nil then
			out[4], out[5], out[6] = pos.X, pos.Y, pos.Z
		end
	end
	for _, name in LIMBS do
		local angles: Rig6.Angles? = (pose :: any)[name]
		if angles ~= nil then
			local base = LIMB_BASE[name]
			out[base + 1], out[base + 2], out[base + 3] = angles.pitch or 0, angles.roll or 0, angles.yaw or 0
		end
	end
	return out
end

-- A full pose (every joint and field set) from CHANNELS numbers in the fixed order; missing numbers are 0.
function Sampler.unflatten(values: { number }): Pose
	local function angles(base: number): Rig6.Angles
		return { pitch = values[base + 1] or 0, roll = values[base + 2] or 0, yaw = values[base + 3] or 0 }
	end
	return {
		root = {
			pitch = values[1] or 0,
			roll = values[2] or 0,
			yaw = values[3] or 0,
			pos = Vector3.new(values[4] or 0, values[5] or 0, values[6] or 0),
		},
		neck = angles(LIMB_BASE.neck),
		rightArm = angles(LIMB_BASE.rightArm),
		leftArm = angles(LIMB_BASE.leftArm),
		rightLeg = angles(LIMB_BASE.rightLeg),
		leftLeg = angles(LIMB_BASE.leftLeg),
	}
end

-- Keep Rig6 a real dependency: the pose keys every sampler loop agrees on.
Sampler.KEYS = Rig6.KEYS

return Sampler
