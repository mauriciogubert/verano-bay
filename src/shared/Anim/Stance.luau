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
Stance.TWIST_PISTOL_MOVING = 12
Stance.TWIST_PISTOL_STANDING = 24
Stance.TWIST_PISTOL_AIMING = 30
Stance.TWIST_RIFLE_MOVING = -10
Stance.TWIST_RIFLE_STILL = -18 -- standing or aiming

Stance.NECK_COUNTER = -0.9 -- neck yaw per degree of twist, so the head keeps facing where the camera looks
Stance.TWIST_TAU = 0.12 -- seconds: the twist eases with this time constant
Stance.CAM_PITCH_TAU = 0.12 -- seconds: the camera pitch an unarmed local player's head follows
Stance.AIM_YAW_TAU = 0.06 -- seconds: lag of the barrel yaw against the camera
Stance.FIRE_SECONDS = 0.25 -- a shot this recent counts as aiming: the hip-fire snap drops back after it
Stance.AIM_IN = 0.1 -- seconds to bring the gun up to the aim (aim or hip fire)
Stance.AIM_OUT = 0.25 -- seconds to drop it back
Stance.REVOLVER_AIM_OUT = 0.3 -- the revolver returns up beside the head more slowly
Stance.MOVING_SPEED = 1 -- studs/s: at or above this the actor counts as moving
Stance.PUMP_SECONDS = 0.5 -- shotgun pump after each shot
Stance.THROW_RELEASE = 0.65 -- seconds into the grenade throw clip where the grenade leaves the hand
Stance.GRENADE_LEAN_MAX = 40 -- degrees: the torso pitches forward with the look down, up to this

-- A free arm with no clip arm to follow hangs here (plus the tilt).
Stance.REST = { pitch = 0, roll = 3 }
-- pistol: the right arm straight forward "in the middle", pitch 90 plus the aim pitch, adducted inward.
Stance.PISTOL_LOW = { yaw = 10 } -- armToward yaw, degrees left of the camera
Stance.PISTOL_SPRINT = { pitch = 82.5, roll = -10, pump = 12.5 } -- forward, pumping 70..95 with the stride
-- revolver: barrel up beside the head, the gun continuing the arm line; the free left arm spreads.
Stance.REVOLVER_UP = { pitch = 145, roll = 9 }
Stance.REVOLVER_SPRINT = { pitch = 130, roll = 9, rock = 5 }
Stance.REVOLVER_SPREAD = 15
-- rifle: low ready, muzzle down in front; the left arm hangs free and swings with the stride.
Stance.RIFLE_LOW_RIGHT = { pitch = 60, roll = 30 }
Stance.RIFLE_LEFT_ROLL = 8
Stance.RIFLE_SPRINT = { pitch = 75, roll = -15, bob = 3, leftFwd = 20, leftBack = -35, leftRoll = 10 }
Stance.RIFLE_AIR_RIGHT = { pitch = 110, roll = -15 } -- high port in a jump: the gun at head height
Stance.RIFLE_AIR_LEFT = { pitch = 60, roll = -30 }
Stance.RIFLE_AIM_LEFT = { yaw = -43, lift = 0 } -- the left arm reaches across to the fore-end
-- sniper: carried across the chest, both forearms together on the right.
Stance.SNIPER_RIGHT = { pitch = 70, roll = -10 }
Stance.SNIPER_LEFT = { pitch = 75, roll = -35 }
-- shotgun: high ready, both forearms raised in front of the chest.
Stance.SHOTGUN_RIGHT = { pitch = 100, roll = -15 }
Stance.SHOTGUN_LEFT = { pitch = 95, roll = -30 }
Stance.SHOTGUN_AIM_LEFT = { yaw = -48, lift = -2 }
Stance.SHOTGUN_PUMP_PULL = 25 -- degrees the left arm draws back at the middle of the pump
-- grenade: the right arm up-forward holding the grenade, rock steady; the left arm is the clip's.
Stance.GRENADE_RIGHT = { pitch = 130, roll = 0 }
-- dive with a long gun: both arms straight ahead of the plank body, the gun along it (body space, no tilt).
Stance.DIVE_LONG = { pitch = 170, roll = 0 }

-- Clips (by name in Clips.luau) the classes use: the sprint hold and the draw.
Stance.SPRINT_CLIP = {
	pistol = "PistolSprint",
	revolver = "RevolverSprint",
	rifle = "RifleSprint",
} :: { [string]: string }
Stance.DRAW_CLIP = { pistol = "PistolDraw", revolver = "RevolverDraw" } :: { [string]: string }

-- Barrel directions in torso space (x right, y up, z back) for the classes whose gun does not simply continue
-- the arm line (the engine's RightGrip). AnimController turns the RightGrip weld to point the barrel there.
Stance.GRIP = {
	-- low ready 65 below the horizontal, straight ahead; sprint and jump high across the chest, muzzle up-forward
	rifle = {
		low = Vector3.new(0, -0.906, -0.423),
		sprint = Vector3.new(-0.45, 0.55, -0.7),
		air = Vector3.new(-0.45, 0.55, -0.7),
	},
	sniper = { low = Vector3.new(-0.1, 0.208, -0.973) }, -- 12 above the horizontal
	-- 55 above the horizontal; the pump turns it across the body
	shotgun = { low = Vector3.new(-0.1, 0.819, -0.565), pump = Vector3.new(-0.75, 0.35, -0.56) },
} :: { [string]: GripDirs }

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

-- Whether the class has an aim pose (the grenade and empty hands do not).
function Stance.canAim(class: string): boolean
	return Stance.isClass(class) and class ~= "grenade"
end

-- Seconds the aim weight takes to reach `rising` (true: up to the aim, false: back down).
function Stance.aimFade(class: string, rising: boolean): number
	if rising then
		return Stance.AIM_IN
	end
	return if class == "revolver" then Stance.REVOLVER_AIM_OUT else Stance.AIM_OUT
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

-- How far the torso turns (degrees, positive = left).
function Stance.twistFor(class: string, moving: boolean, aiming: boolean): number
	if Stance.isLong(class) then
		return if moving and not aiming then Stance.TWIST_RIFLE_MOVING else Stance.TWIST_RIFLE_STILL
	elseif class == "pistol" or class == "revolver" then
		if aiming then
			return Stance.TWIST_PISTOL_AIMING
		end
		return if moving then Stance.TWIST_PISTOL_MOVING else Stance.TWIST_PISTOL_STANDING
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

-- The free off hand with its roll set (the revolver spreads it, the rifle lets it hang a little out).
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
		return fixed(Stance.RIFLE_LOW_RIGHT, tilt), offArmRolled(swing, tilt, Stance.RIFLE_LEFT_ROLL)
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
