--!strict
-- The committed, gun-ready stance (docs/plans/video-look.md): numbers and arm maths for the upper layer of
-- AnimController. Every arm direction is given in CAMERA-FORWARD terms; the torso is twisted by `twist`
-- degrees (positive = turned left), so the yaw handed to armToward is the camera-forward yaw minus the twist.
-- Pure: only Rig6, so Lune can test it.

local Rig6 = require("./Rig6")

export type Angles = Rig6.Angles

local Stance = {}

-- Torso twist (degrees, added to the root yaw). Pistol and unarmed turn left (the right shoulder leads),
-- the rifle turns right.
Stance.TWIST_PISTOL_MOVING = 12
Stance.TWIST_PISTOL_STANDING = 24
Stance.TWIST_PISTOL_AIMING = 30
Stance.TWIST_RIFLE_MOVING = -10
Stance.TWIST_RIFLE_STILL = -18 -- standing or aiming

Stance.NECK_COUNTER = -0.9 -- neck yaw per degree of twist, so the head keeps facing where the camera looks
Stance.TWIST_TAU = 0.12 -- seconds: the twist eases with this time constant
Stance.CAM_PITCH_TAU = 0.12 -- seconds: the camera pitch an unarmed local player's head follows
Stance.AIM_YAW_TAU = 0.06 -- seconds: lag of the barrel yaw against the camera
Stance.AIM_SECONDS = 1.2 -- a shot this recent counts as aiming
Stance.MOVING_SPEED = 1 -- studs/s: at or above this the actor counts as moving

-- Arm targets. Plain limb angles are in torso space; armToward targets are camera-forward.
Stance.PISTOL_AIM_LEFT = { pitch = 18, roll = 6 } -- the off hand hangs while the right arm aims
Stance.PISTOL_SPRINT = { pitch = 118, roll = -8, pump = 4 } -- held up beside the head, muzzle up
-- Ready: the gun stays up at shoulder height, just under the line of sight, so it reads on screen from behind.
Stance.PISTOL_LOW = { yaw = 4, pitch = -8, gain = 0.85 } -- armToward inputs, gain on the aim pitch
Stance.PISTOL_LOW_LEFT = { pitch = 14, roll = 5 }
Stance.RIFLE_AIM_LEFT = { yaw = -38, lift = 6 } -- the left arm reaches across to the fore-end
Stance.RIFLE_LOW_RIGHT = { pitch = 55, roll = -12 }
Stance.RIFLE_LOW_LEFT = { pitch = 70, roll = -40 }
Stance.UNARMED_SPRINT = { pitch = 35, gain = 0.5, roll = -8 } -- plus gain * the base clip's arm pitch
Stance.UNARMED_RIGHT = { pitch = 48, roll = -12 }
Stance.UNARMED_LEFT = { pitch = 40, roll = -12 }

-- Limb angles that point the arm toward `yawDeg` to the left of straight ahead and `pitchDeg` above the
-- horizontal (0 = straight ahead, 90 = straight up, -90 = straight down), in torso space.
-- Derivation from Rig6's axis table: the arm hangs along torso -Y at zero, and with the stock R6 joint frames
-- the joint Z axis is torso +X (right, pitch) and the joint X axis is torso -Z (right limb) or +Z (left limb).
-- Transform = Rpitch * Rroll * Ryaw, so the arm direction is Rx(pitch) * (+-sin(roll), -cos(roll), 0):
--   right limb: d = ( sin r, -cos r * cos p, -cos r * sin p)
--   left limb:  d = (-sin r, -cos r * cos p, -cos r * sin p)
-- (torso +X is right, -Z is forward). Yaw about the limb's own length does not move the arm, so it stays 0.
function Stance.armToward(side: "right" | "left", yawDeg: number, pitchDeg: number): Angles
	local yaw, pitch = math.rad(yawDeg), math.rad(pitchDeg)
	local cp = math.cos(pitch)
	local x = -cp * math.sin(yaw)
	local y = math.sin(pitch)
	local z = -cp * math.cos(yaw)
	local sinRoll = if side == "right" then x else -x
	local roll = math.asin(math.clamp(sinRoll, -1, 1))
	local limbPitch = 0
	if math.abs(y) + math.abs(z) > 1e-9 then
		limbPitch = math.atan2(-z, -y)
	end
	return { pitch = math.deg(limbPitch), roll = math.deg(roll), yaw = 0 }
end

-- How far the torso turns (degrees, positive = left): `class` is "pistol", "rifle" or "unarmed".
function Stance.twistFor(class: string, moving: boolean, aiming: boolean): number
	if class == "rifle" then
		return if moving and not aiming then Stance.TWIST_RIFLE_MOVING else Stance.TWIST_RIFLE_STILL
	end
	if aiming then
		return Stance.TWIST_PISTOL_AIMING
	end
	return if moving then Stance.TWIST_PISTOL_MOVING else Stance.TWIST_PISTOL_STANDING
end

-- Low-ready (or guard) arms: (right, left).
function Stance.lowArms(class: string, aimDeg: number, tilt: number, twist: number): (Angles, Angles)
	if class == "pistol" then
		local low = Stance.PISTOL_LOW
		local right = Stance.armToward("right", low.yaw - twist, low.pitch + low.gain * aimDeg + tilt)
		local left = Stance.PISTOL_LOW_LEFT
		return right, { pitch = left.pitch + tilt, roll = left.roll }
	elseif class == "rifle" then
		local right, left = Stance.RIFLE_LOW_RIGHT, Stance.RIFLE_LOW_LEFT
		return { pitch = right.pitch + tilt, roll = right.roll }, { pitch = left.pitch + tilt, roll = left.roll }
	end
	local right, left = Stance.UNARMED_RIGHT, Stance.UNARMED_LEFT
	return { pitch = right.pitch + tilt, roll = right.roll }, { pitch = left.pitch + tilt, roll = left.roll }
end

-- Aiming arms: (right, left). The right arm points where the camera looks (aimYaw is the barrel's yaw off the
-- camera, positive = left); unarmed never aims and gets the guard.
function Stance.aimArms(class: string, aimYaw: number, aimDeg: number, tilt: number, twist: number): (Angles, Angles)
	if class == "pistol" then
		local right = Stance.armToward("right", aimYaw - twist, aimDeg + tilt)
		local left = Stance.PISTOL_AIM_LEFT
		return right, { pitch = left.pitch + tilt, roll = left.roll }
	elseif class == "rifle" then
		local across = Stance.RIFLE_AIM_LEFT
		local right = Stance.armToward("right", aimYaw - twist, aimDeg + tilt)
		local left = Stance.armToward("left", aimYaw - twist + across.yaw, aimDeg + tilt + across.lift)
		return right, left
	end
	return Stance.lowArms(class, aimDeg, tilt, twist)
end

-- Unarmed sprint arms: a compact pump in front of the body, half of the base clip's own swing on top.
function Stance.unarmedSprint(baseRight: Angles?, baseLeft: Angles?): (Angles, Angles)
	local s = Stance.UNARMED_SPRINT
	local r = if baseRight ~= nil then (baseRight.pitch or 0) else 0
	local l = if baseLeft ~= nil then (baseLeft.pitch or 0) else 0
	return { pitch = s.pitch + s.gain * r, roll = s.roll }, { pitch = s.pitch + s.gain * l, roll = s.roll }
end

return Stance
