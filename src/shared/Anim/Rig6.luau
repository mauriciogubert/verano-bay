--!strict
-- R6 joint maths: anatomical angles (degrees) to Motor6D Transform CFrames.
-- The axes, signs and composition order come from docs/plans/r6-rig-calibration.md (measured on a
-- real R6 rig). Every limb and the neck have pitch, roll and yaw; the root also has a position.
--   Limbs:  pitch = raise forward and up, roll = out to the side, yaw = twist about the limb's length.
--   Neck:   pitch = look up, roll = tilt right, yaw = look left.
--   Root:   pitch = lean forward, roll = lean right, yaw = turn left, pos = offset in studs
--           (right, up, back) in the character frame.
-- Transform = R_pitch * R_roll * R_yaw (pitch outermost), with a root translation in front.
-- Pure: no Instances, so Lune can test it.

export type Angles = { pitch: number?, roll: number?, yaw: number? }
export type RootAngles = { pitch: number?, roll: number?, yaw: number?, pos: Vector3? }
export type Pose = {
	root: RootAngles?,
	neck: Angles?,
	rightArm: Angles?,
	leftArm: Angles?,
	rightLeg: Angles?,
	leftLeg: Angles?,
}

local Rig6 = {}

-- Pose key -> R6 joint name.
Rig6.JOINTS = {
	root = "RootJoint",
	neck = "Neck",
	rightArm = "Right Shoulder",
	leftArm = "Left Shoulder",
	rightLeg = "Right Hip",
	leftLeg = "Left Hip",
} :: { [string]: string }

-- The pose keys in a fixed order (for loops that must not depend on table order).
Rig6.KEYS = { "root", "neck", "rightArm", "leftArm", "rightLeg", "leftLeg" } :: { string }

-- Per-key axis table. Each entry is the sign applied to the angle about the joint's X, Y or Z axis,
-- for pitch, roll and yaw: { axis, sign }.
-- Right limbs: pitch +Z, roll -X, yaw +Y.  Left limbs: pitch -Z, roll -X, yaw +Y.
-- ASSUMPTION: the calibration table lists left-limb roll as +X, but its own evidence (left arm +30 X
-- gives down = (+0.50, -0.87, 0), which is inward) and the C0 matrices show that left roll "out" is
-- -X, the same as the right side. Rig6 uses -X for both sides.
type Axis = { axis: string, sign: number }
type Axes = { pitch: Axis, roll: Axis, yaw: Axis }

local RIGHT_LIMB: Axes = {
	pitch = { axis = "Z", sign = 1 },
	roll = { axis = "X", sign = -1 },
	yaw = { axis = "Y", sign = 1 },
}
local LEFT_LIMB: Axes = {
	pitch = { axis = "Z", sign = -1 },
	roll = { axis = "X", sign = -1 },
	yaw = { axis = "Y", sign = 1 },
}
local NECK: Axes = {
	pitch = { axis = "X", sign = -1 },
	roll = { axis = "Y", sign = -1 },
	yaw = { axis = "Z", sign = 1 },
}
local ROOT: Axes = {
	pitch = { axis = "X", sign = 1 },
	roll = { axis = "Y", sign = -1 },
	yaw = { axis = "Z", sign = 1 },
}

local AXES: { [string]: Axes } = {
	root = ROOT,
	neck = NECK,
	rightArm = RIGHT_LIMB,
	rightLeg = RIGHT_LIMB,
	leftArm = LEFT_LIMB,
	leftLeg = LEFT_LIMB,
}

local function rotation(axis: Axis, degrees: number): CFrame
	if degrees == 0 then
		return CFrame.new()
	end
	local r = math.rad(degrees * axis.sign)
	if axis.axis == "X" then
		return CFrame.Angles(r, 0, 0)
	elseif axis.axis == "Y" then
		return CFrame.Angles(0, r, 0)
	end
	return CFrame.Angles(0, 0, r)
end

-- The Transform for one joint. `pos` (root only) is (right, up, back) studs in the character frame.
function Rig6.toTransform(key: string, angles: Angles?, pos: Vector3?): CFrame
	local axes = AXES[key]
	if axes == nil then
		error(`Rig6.toTransform: unknown pose key {key}`, 2)
	end
	local a: Angles = angles or {}
	local rot = rotation(axes.pitch, a.pitch or 0) * rotation(axes.roll, a.roll or 0) * rotation(axes.yaw, a.yaw or 0)
	if pos ~= nil and key == "root" then
		-- Character (x, y, z) = (right, up, back); RootJoint's frame has up = +Z, forward = -Y, right = -X.
		return CFrame.new(-pos.X, pos.Z, pos.Y) * rot
	end
	return rot
end

return Rig6
