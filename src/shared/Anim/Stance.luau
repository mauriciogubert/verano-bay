--!strict
-- Upper-body holds per weapon class (docs/plans/reference-video-2.md section 1): numbers and arm maths for the
-- upper layer of AnimController. Plain limb angles are in torso space (degrees, Rig6's limb convention);
-- armToward targets are CAMERA-FORWARD, with the torso twisted by `twist` degrees (positive = turned left), so
-- the yaw handed to armToward is the camera-forward yaw minus the twist.
-- A nil arm from lowArms / aimArms means "the base clip's own arm": empty hands are never posed by a stance.
-- Pure: only Rig6 and Config/Weapons, so Lune can test it.

local Rig6 = require("./Rig6")
local Weapons = require("../Config/Weapons")

export type Angles = Rig6.Angles
export type GripDirs = { low: Vector3, sprint: Vector3?, air: Vector3?, pump: Vector3? }

local Stance = {}

-- The hold classes (Config/Weapons def.class). Any other class, an unknown weapon id and no weapon at all are
-- "unarmed".
Stance.CLASSES = { "pistol", "revolver", "rifle", "sniper", "shotgun", "grenade" } :: { string }

-- Torso twist (degrees, added to the root yaw). Handguns turn left (the right shoulder leads), long guns turn
-- right; the grenade and empty hands stay square to the body facing.
Stance.TWIST_PISTOL_MOVING = 0 -- square to the way it runs: a twist would swing the free arm out to the side
Stance.TWIST_PISTOL_STANDING = 24
Stance.TWIST_REVOLVER_STANDING = 12 -- the raised revolver arm leans out 10-13 on screen (reference r5 348.6)
Stance.TWIST_PISTOL_AIMING = 30
Stance.TWIST_RIFLE_MOVING = -10
Stance.TWIST_RIFLE_STILL = -12 -- standing
Stance.TWIST_RIFLE_AIMING = -36 -- side on, so the left shoulder comes round and that hand reaches the gun

Stance.NECK_COUNTER = -0.9 -- neck yaw per degree of twist, so the head keeps facing where the camera looks
Stance.TWIST_TAU = 0.12 -- seconds: the twist eases with this time constant
Stance.CAM_PITCH_TAU = 0.12 -- seconds: the camera pitch an unarmed local player's head follows
Stance.AIM_YAW_TAU = 0.06 -- seconds: lag of the barrel yaw against the camera
Stance.FIRE_SECONDS = 0.25 -- a shot this recent counts as aiming: the hip-fire snap drops back after it
Stance.FIRE_SECONDS_LONG = 0.12 -- long guns drop back sooner (the reference lowers 0.2-0.3 s after the last shot)
Stance.AIM_IN = 0.1 -- seconds to bring the gun up to the aim (aim or hip fire)
Stance.AIM_OUT = 0.25 -- seconds to drop it back
Stance.REVOLVER_AIM_OUT = 0.3 -- the revolver returns up beside the head more slowly
Stance.HIP_SNAP = 0.06 -- a long gun's hip-fire raise: shouldered by the first shot's frame
Stance.HIP_DROP = 0.15 -- and its drop when the hip-fire window ends (not an aim release)
Stance.LONG_DRAW_HOLD = 0.6 -- seconds a long gun comes out shouldered before it drops to the low carry
Stance.MOVING_SPEED = 1 -- studs/s: at or above this the actor counts as moving
Stance.PUMP_SECONDS = 0.5 -- shotgun pump after each shot
Stance.THROW_RELEASE = 0.65 -- seconds into the grenade throw clip where the grenade leaves the hand
Stance.GRENADE_LEAN_MAX = 40 -- degrees: the torso pitches forward with the look down, up to this

-- A free arm with no clip arm to follow hangs here (plus the tilt).
Stance.REST = { pitch = 0, roll = 3 }
-- pistol: the right arm straight forward "in the middle", pitch 90 plus the aim pitch, adducted inward.
-- The arm points at the crosshair (the twist still makes the right shoulder lead).
Stance.PISTOL_LOW = { yaw = 0 } -- armToward yaw, degrees left of the camera
-- On the move (walking, running, not aiming) a handgun swings with the clip's own arm: this share of its swing, about a
-- raised middle, so the gun hand stays up in front and never swings far behind the body.
Stance.SWING_LIFT = 35
Stance.SWING_GAIN = 0.8
-- The draw's wrist flick: seconds into the draw, degrees the muzzle is cocked up off the arm line.
Stance.PISTOL_DRAW_FLIP = { { 0, 0 }, { 0.22, 0 }, { 0.32, 40 }, { 0.42, 60 }, { 0.5, 60 }, { 0.56, 25 }, { 0.6, 0 } }
-- revolver: barrel up beside the head, the gun continuing the arm line; the free left arm spreads.
Stance.REVOLVER_UP = { pitch = 145, roll = 9 }
Stance.REVOLVER_SPREAD = 4
-- rifle: low ready, the right arm forward and a little inward so the gun lies level across the chest; the left hand is on
-- the fore-end (Stance.supportArm puts it there exactly; these left arms are where it starts from).
Stance.RIFLE_LOW_RIGHT = { pitch = 80, roll = -15 }
Stance.RIFLE_LOW_LEFT = { pitch = 78, roll = -30 }
Stance.RIFLE_SPRINT = { pitch = 72, roll = -15, bob = 3, sway = 4 }
Stance.RIFLE_AIR_RIGHT = { pitch = 110, roll = -15 } -- high port in a jump: the gun at head height
Stance.RIFLE_AIR_LEFT = { pitch = 105, roll = -30 }
Stance.RIFLE_AIM_LEFT = { yaw = -43, lift = 0 } -- the left arm reaches across to the fore-end
-- sniper: carried low across the body in both hands.
Stance.SNIPER_RIGHT = { pitch = 72, roll = -12 }
Stance.SNIPER_LEFT = { pitch = 75, roll = -35 }
-- shotgun: high ready, both forearms raised in front of the chest.
Stance.SHOTGUN_RIGHT = { pitch = 76, roll = -15 }
Stance.SHOTGUN_LEFT = { pitch = 95, roll = -30 }
Stance.SHOTGUN_AIM_LEFT = { yaw = -48, lift = -2 }
Stance.SHOTGUN_PUMP_PULL = 25 -- degrees the left arm draws back at the middle of the pump
Stance.PUMP_SLIDE = 0.6 -- studs the hand slides back along the gun with it
-- grenade: the right arm up-forward holding the grenade, rock steady; the left arm is the clip's.
Stance.GRENADE_RIGHT = { pitch = 130, roll = 0 }
-- dive with a long gun: both arms straight ahead of the plank body, the gun along it (body space, no tilt).
Stance.DIVE_LONG = { pitch = 170, roll = 0 }

-- Clips (by name in Clips.luau) the classes use: the sprint hold and the draw.
Stance.SPRINT_CLIP = {
	rifle = "RifleSprint",
} :: { [string]: string }
Stance.DRAW_CLIP = { pistol = "PistolDraw", revolver = "RevolverDraw" } :: { [string]: string }

-- Barrel directions in torso space (x right, y up, z back) for the classes whose gun does not simply continue
-- the arm line (the engine's RightGrip). AnimController turns the RightGrip weld to point the barrel there.
Stance.GRIP = {
	-- low ready: level across the chest, muzzle 55 left, 6 down; sprint: 58 left, level; jump: 45 up at the
	-- right shoulder, a little across
	rifle = {
		low = Vector3.new(-0.815, -0.105, -0.57),
		sprint = Vector3.new(-0.85, 0, -0.53),
		air = Vector3.new(-0.2, 0.7, -0.68),
	},
	sniper = { low = Vector3.new(-0.8, 0.12, -0.588) }, -- across the body, 7 above the horizontal
	-- across the chest, 25 above the horizontal; the pump swings it further
	shotgun = { low = Vector3.new(-0.7, 0.423, -0.575), pump = Vector3.new(-0.75, 0.35, -0.56) },
} :: { [string]: GripDirs }

-- Aimed long guns sit on top of the arm with the butt at the shoulder (the engine grip hides them behind the arm).
-- Arm space: -X inward, +Y back toward the shoulder, -Z up while the arm is raised.
Stance.GRIP_SHOULDER = { rifle = true, sniper = true, shotgun = true } :: { [string]: boolean }
-- Classes whose low and sprint carry also ride on top of the arm, butt toward the shoulder (reference 222.2-229.5)
Stance.CARRY_ON_ARM = { rifle = true, sniper = true, shotgun = true } :: { [string]: boolean }
Stance.SHOULDER_LIFT = 0.45 -- studs the gun rises off the arm axis
Stance.SHOULDER_IN = 0.35 -- studs it moves inward, beside the cheek
Stance.SHOULDER_BUTT_Y = 0.6 -- arm-space Y the butt ends at, just in front of the arm's rear face
-- The not-aimed rifle's extra shift (arm space, studs): in to the arm's inner edge beside the neck and a little down
-- (r5c 245.22: butt at the inner edge, 0.2 above the arm top; r5b 216.72: high port between the head and the arm)
Stance.CARRY_SHIFT = Vector3.new(-0.45, 0, 0.15)
Stance.CARRY_BACK = 0.7 -- studs up the arm from the engine grip
local ENGINE_GRIP_Y = 1.44 -- how far down the arm the engine grip puts the handle centre

local CLASS_SET: { [string]: boolean } = {}
for _, class in Stance.CLASSES do
	CLASS_SET[class] = true
end

-- True for a hold class (not "unarmed").
function Stance.isClass(class: string): boolean
	return CLASS_SET[class] == true
end

-- The hold class of a weapon id (Config/Weapons def.class), or nil (unarmed) for an unknown id.
function Stance.classFor(weaponId: string?): string?
	local def = if weaponId ~= nil then Weapons.list[weaponId] else nil
	if def == nil or not Stance.isClass(def.class) then
		return nil
	end
	return def.class
end

-- Two-handed long guns (rifle, sniper, shotgun).
function Stance.isLong(class: string): boolean
	return Weapons.longClasses[class] == true
end

-- One-handed guns (pistol, revolver): they swing with the arms on the move.
function Stance.isHandgun(class: string): boolean
	return class == "pistol" or class == "revolver"
end

-- Whether the class has an aim pose (the grenade and empty hands do not).
function Stance.canAim(class: string): boolean
	return Stance.isClass(class) and class ~= "grenade"
end

-- Seconds the aim weight takes to reach `rising` (true: up to the aim, false: back down). `hip` is a raise that
-- only the hip-fire window caused (no aim held): long guns snap up faster and drop sooner.
function Stance.aimFade(class: string, rising: boolean, hip: boolean?): number
	local longHip = hip == true and Stance.isLong(class)
	if rising then
		return if longHip then Stance.HIP_SNAP else Stance.AIM_IN
	end
	if longHip then
		return Stance.HIP_DROP
	end
	return if class == "revolver" then Stance.REVOLVER_AIM_OUT else Stance.AIM_OUT
end

-- How long after a shot the class still counts as firing (the hip-fire snap).
function Stance.fireSeconds(class: string): number
	return if Stance.isLong(class) then Stance.FIRE_SECONDS_LONG else Stance.FIRE_SECONDS
end

-- The pistol draw's wrist flick (degrees, muzzle up off the arm line) `t` seconds into the draw; 0 outside it.
function Stance.pistolFlip(t: number): number
	local track = Stance.PISTOL_DRAW_FLIP
	if t < 0 or t >= track[#track][1] then
		return 0
	end
	for i = 1, #track - 1 do
		local a, b = track[i], track[i + 1]
		if t < b[1] then
			return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
		end
	end
	return 0
end

-- The aimed long gun's shift off the engine grip (arm space, studs) for a gun `sizeZ` studs long: up onto the
-- arm, in beside the cheek, and back until the butt reaches the shoulder.
function Stance.shoulderOffset(sizeZ: number): Vector3
	local back = math.max(0, Stance.SHOULDER_BUTT_Y + ENGINE_GRIP_Y - sizeZ / 2)
	return Vector3.new(-Stance.SHOULDER_IN, back, -Stance.SHOULDER_LIFT)
end

-- The handle of a long gun in an NPC's right arm (arm space): along the arm, riding on it with the butt at the shoulder.
-- The server welds the gun there (Loadout) and NpcAnimController puts the left hand on it.
function Stance.npcGun(size: Vector3): CFrame
	return CFrame.new(Stance.shoulderOffset(size.Z)) * Stance.handAlong(size)
end

-- Where a Tool's handle of this size sits in the right hand (arm space).
function Stance.handAlong(size: Vector3): CFrame
	return CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.new(0, size.Y * 0.3, -size.Z * 0.2)
end

-- The carried (not aimed) long gun's shift: CARRY_SHIFT, and a long one slides back until its front is in the left hand's
-- reach.
function Stance.carryOffset(sizeZ: number): Vector3
	local back = Stance.shoulderOffset(sizeZ).Y
	return Stance.CARRY_SHIFT + Vector3.new(0, math.max(0, Stance.CARRY_BACK - back), 0)
end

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

-- The limb angles that point an arm along a direction given in torso space (the same derivation as armToward).
function Stance.armAlong(side: "right" | "left", d: Vector3): Angles
	local sinRoll = if side == "right" then d.X else -d.X
	local pitch = if math.abs(d.Y) + math.abs(d.Z) > 1e-6 then math.atan2(-d.Z, -d.Y) else 0
	return { pitch = math.deg(pitch), roll = math.deg(math.asin(math.clamp(sinRoll, -1, 1))), yaw = 0 }
end

-- The gun arm of a handgun on the move: the base clip's right arm, raised (SWING_LIFT, SWING_GAIN).
function Stance.swingArm(clipArm: Angles): Angles
	return {
		pitch = Stance.SWING_LIFT + Stance.SWING_GAIN * (clipArm.pitch or 0),
		roll = clipArm.roll,
		yaw = clipArm.yaw,
	}
end

-- The left arm that puts its hand on a long gun's fore-end. `gun` is the handle's CFrame in torso space (muzzle along
-- its look), `length` the gun's length, `pull` how far back toward the handle the hand has slid (studs: the pump).
-- The hand goes where the gun is an arm's length from the shoulder, kept on the front part of the gun.
local LEFT_SHOULDER = Vector3.new(-1, 0.5, 0)
local HAND_OUT, HAND_DOWN = 0.5, 1.4 -- the palm from the shoulder joint, in the arm's frame (the arm hangs beside it)
local HAND_REACH = math.sqrt(HAND_OUT * HAND_OUT + HAND_DOWN * HAND_DOWN)
local HAND_ANGLE = math.deg(math.atan2(HAND_OUT, HAND_DOWN))
function Stance.supportArm(gun: CFrame, length: number, pull: number): Angles
	local front = gun.LookVector
	local from = gun.Position - gun.UpVector * 0.2 - LEFT_SHOULDER -- the hand holds it from below
	local b = from:Dot(front)
	local c = from:Dot(from) - HAND_REACH * HAND_REACH
	local along = math.clamp(math.sqrt(math.max(b * b - c, 0)) - b, 0.1 * length, 0.38 * length) - pull
	local to = from + front * along
	if to.Magnitude < 1e-3 then
		return { pitch = 90, roll = 0, yaw = 0 }
	end
	local arm = Stance.armAlong("left", to.Unit)
	return { pitch = arm.pitch, roll = (arm.roll or 0) - HAND_ANGLE, yaw = 0 }
end

-- The neck angles that make the head look along a torso-space direction (unit) with its crown toward `up` (torso space
-- too). Rig6 applies pitch outside roll outside yaw, so a head turned far to the side needs all three.
function Stance.neckAlong(d: Vector3, up: Vector3): Angles
	local side = d:Cross(up)
	if side.Magnitude < 1e-3 then
		side = Vector3.xAxis
	end
	local right = side.Unit
	local crown = right:Cross(d)
	return {
		pitch = math.deg(math.atan2(crown.Z, crown.Y)),
		roll = math.deg(math.asin(math.clamp(crown.X, -1, 1))),
		yaw = math.deg(math.atan2(-d.X, right.X)),
	}
end

-- How far the torso turns (degrees, positive = left).
function Stance.twistFor(class: string, moving: boolean, aiming: boolean): number
	if Stance.isLong(class) then
		if aiming then
			return Stance.TWIST_RIFLE_AIMING
		end
		return if moving then Stance.TWIST_RIFLE_MOVING else Stance.TWIST_RIFLE_STILL
	elseif class == "pistol" or class == "revolver" then
		if aiming then
			return Stance.TWIST_PISTOL_AIMING
		end
		if moving then
			return Stance.TWIST_PISTOL_MOVING
		end
		return if class == "revolver" then Stance.TWIST_REVOLVER_STANDING else Stance.TWIST_PISTOL_STANDING
	end
	return 0
end

-- The free off hand: the base clip's left arm as it is, or the hanging rest when the clip has none.
function Stance.offArm(swing: Angles?, tilt: number): Angles
	if swing ~= nil then
		return swing
	end
	return { pitch = Stance.REST.pitch + tilt, roll = Stance.REST.roll }
end

-- The free off hand with its roll set (the revolver spreads it).
local function offArmRolled(swing: Angles?, tilt: number, roll: number): Angles
	local free = Stance.offArm(swing, tilt)
	return { pitch = free.pitch, roll = roll, yaw = free.yaw }
end

local function fixed(angles: { pitch: number, roll: number }, tilt: number): Angles
	return { pitch = angles.pitch + tilt, roll = angles.roll }
end

-- The class hold at rest and on the move: (right, left); nil = the base clip's own arm. `swing` is the base
-- clip's left arm, which several holds leave free; `tilt` raises the held arms with the body's tilt and lean.
function Stance.lowArms(class: string, aimDeg: number, tilt: number, twist: number, swing: Angles?): (Angles?, Angles?)
	if class == "pistol" then
		local right = Stance.armToward("right", Stance.PISTOL_LOW.yaw - twist, aimDeg + tilt)
		return right, Stance.offArm(swing, tilt)
	elseif class == "revolver" then
		return fixed(Stance.REVOLVER_UP, tilt), offArmRolled(swing, tilt, Stance.REVOLVER_SPREAD)
	elseif class == "rifle" then
		return fixed(Stance.RIFLE_LOW_RIGHT, tilt), fixed(Stance.RIFLE_LOW_LEFT, tilt)
	elseif class == "sniper" then
		return fixed(Stance.SNIPER_RIGHT, tilt), fixed(Stance.SNIPER_LEFT, tilt)
	elseif class == "shotgun" then
		return fixed(Stance.SHOTGUN_RIGHT, tilt), fixed(Stance.SHOTGUN_LEFT, tilt)
	elseif class == "grenade" then
		return fixed(Stance.GRENADE_RIGHT, tilt), Stance.offArm(swing, tilt)
	end
	return nil, nil
end

-- Aiming arms (aim or hip fire): (right, left). The right arm points where the camera looks (aimYaw is the
-- barrel's yaw off the camera, positive = left); long guns shoulder with the left arm on the fore-end. Classes
-- with no aim keep their low hold.
function Stance.aimArms(
	class: string,
	aimYaw: number,
	aimDeg: number,
	tilt: number,
	twist: number,
	swing: Angles?
): (Angles?, Angles?)
	if not Stance.canAim(class) then
		return Stance.lowArms(class, aimDeg, tilt, twist, swing)
	end
	local right = Stance.armToward("right", aimYaw - twist, aimDeg + tilt)
	if class == "pistol" then
		return right, Stance.offArm(swing, tilt)
	elseif class == "revolver" then
		return right, offArmRolled(swing, tilt, Stance.REVOLVER_SPREAD)
	end
	local across = if class == "shotgun" then Stance.SHOTGUN_AIM_LEFT else Stance.RIFLE_AIM_LEFT
	local left = Stance.armToward("left", aimYaw - twist + across.yaw, aimDeg + tilt + across.lift)
	return right, left
end

-- The jump hold (rifle high port): (right, left), or nil for a class that keeps its low hold in the air.
function Stance.airArms(class: string, tilt: number): (Angles?, Angles?)
	if class == "rifle" then
		return fixed(Stance.RIFLE_AIR_RIGHT, tilt), fixed(Stance.RIFLE_AIR_LEFT, tilt)
	end
	return nil, nil
end

-- The barrel direction (torso space, unit) for the class with the sprint, jump and pump weights, or nil when the
-- gun simply continues the arm line.
function Stance.gripDir(class: string, holdMix: number, airMix: number, pumpW: number): Vector3?
	local dirs = Stance.GRIP[class]
	if dirs == nil then
		return nil
	end
	local dir = dirs.low
	local sprint, air, pump = dirs.sprint, dirs.air, dirs.pump
	if sprint ~= nil and holdMix > 0 then
		dir += (sprint - dir) * math.min(holdMix, 1)
	end
	if air ~= nil and airMix > 0 then
		dir += (air - dir) * math.min(airMix, 1)
	end
	if pump ~= nil and pumpW > 0 then
		dir += (pump - dir) * math.min(pumpW, 1)
	end
	local length = dir.Magnitude
	if length < 1e-6 then
		return nil
	end
	return dir * (1 / length)
end

-- The shotgun pump weight (0..1, a single hump over PUMP_SECONDS) at `t` seconds after the pump started.
function Stance.pumpWeight(t: number?): number
	if t == nil or t < 0 or t >= Stance.PUMP_SECONDS then
		return 0
	end
	return math.sin(math.pi * t / Stance.PUMP_SECONDS)
end

-- How far the torso pitches forward holding a grenade, for an aim pitch (degrees, up positive).
function Stance.grenadeLean(aimDeg: number): number
	return math.clamp(-aimDeg, 0, Stance.GRENADE_LEAN_MAX)
end

return Stance
