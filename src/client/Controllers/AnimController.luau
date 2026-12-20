--!strict
-- AnimController (docs/plans/r6-animation.md): plays authored R6 keyframe clips on every nearby character
-- with our own clip player, written as Motor6D Transforms in RunService.PreSimulation (never C0/C1).
--   Base layer:  one clip chosen from the move state, horizontal speed, the direction of travel in the body's
--                frame and the air state, crossfaded over 0.14 s (0.1 s into Roll and Dive).
--                Walk, Run, WalkBack, Strafe*, CrouchWalk and Crawl advance by distance.
--   Upper layer: the committed stance (shared/Anim/Stance.luau), always on foot, with or without a gun: arms,
--                neck and a torso twist added to the root yaw. Class "pistol", "rifle" or "unarmed"; each has
--                an aim, a sprint and a low-ready target, blended with eased weights. The aim arms are
--                procedural (Stance.armToward) so they track the barrel; a sprinting gunman uses the
--                PistolSprint / RifleSprint hold clip unless he is aiming. The neck counter-turns the twist.
--   Additive:    gun recoil (decays with a half-life of 0.035 s), then the "life" layer: turn lean, head lead,
--                acceleration lean, skid stop, breathing (winded after a long sprint), idle weight shift and
--                look-around, impact-scaled landing dip, jump stretch, armed sway and step bob.
--   Travel lean: the body tips toward where it is going (forward, back or sideways; shared/Anim/Lean.luau),
--                and on the ground the tilt turns about the feet, so the whole figure leans like a plank.
--   Writing:     the Rig6 transform is blended with the default Animate script's own Transform by a master
--                weight (lastWritten / lastBase detection, base:Lerp(ours, weight)); at weight 0 the base is
--                put back once, so sitting, climbing and swimming stay with Animate.
-- Inputs: the local player reads LocalMove / LocalAimPitch / LocalShotAt / Aiming / LocalAimYaw (player
-- attributes); other players are read from their character's MoveState / AimPitch / FxShotAt. Models tagged
-- "AnimDummy" (Studio only) read
-- their own attributes MoveState, AimPitch (radians), Armed ("pistol" | "rifle" | ""), Speed (studs/s) and
-- ShotAt (os.clock), so clips can be previewed on R6 dummies without playing. Two more are optional:
-- MoveAngle (degrees, 0 = forward, 90 = to its right) is the direction it counts as travelling, and Phase
-- (0..1) freezes the stride cycle there.
-- R6 only: a character without the R6 joints is skipped.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Rig6 = require(ReplicatedStorage.Shared.Anim.Rig6)
local Clips = require(ReplicatedStorage.Shared.Anim.Clips)
local Lean = require(ReplicatedStorage.Shared.Anim.Lean)
local Sampler = require(ReplicatedStorage.Shared.Anim.Sampler)
local Stance = require(ReplicatedStorage.Shared.Anim.Stance)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

type Pose = Sampler.Pose
type Angles = Rig6.Angles
type Entry = { lastWritten: CFrame, lastBase: CFrame }
type Actor = {
	owner: Player?,
	dummy: boolean,
	humanoid: Humanoid,
	animator: Animator?,
	joints: { [string]: Motor6D },
	entries: { [Motor6D]: Entry },
	lastTime: number,
	weight: number, -- master weight against the default Animate pose
	-- Base layer.
	cur: string,
	curTime: number,
	prev: string?,
	prevTime: number,
	fade: number, -- weight of `cur` while `prev` fades out
	basePose: Pose?, -- last blended base pose, the source of the next crossfade
	fromPose: Pose?, -- frozen snapshot the current crossfade starts from
	fadeDur: number,
	phase: number, -- stride cycle phase 0..1, shared by Walk, Run, WalkBack, Strafe* and Crawl
	dirClass: string, -- "forward" | "back" | "left" | "right": direction of travel in the body's frame
	holdPhase: number,
	-- Upper layer.
	upperW: number,
	upperClass: string?, -- last stance class ("pistol" | "rifle" | "unarmed"), kept while the layer fades out
	classPrev: string?, -- the class the arms are crossfading away from
	classFade: number, -- weight of `upperClass` while `classPrev` fades out
	holdMix: number, -- weight of the sprint hold (0 low ready)
	aimMix: number, -- weight of the aim pose, over the hold and the low ready
	twist: number, -- eased torso twist (degrees, positive = turned left)
	aimYaw: number, -- eased barrel yaw off the camera (degrees, positive = left)
	camPitch: number, -- eased camera look pitch (degrees, up positive): an unarmed local head follows it
	tilt: number, -- eased TILT for the current state
	armLift: number, -- eased forward pitch of the body in the stride clips: the held arms are raised by it
	gripWeld: Weld?, -- the RightGrip weld whose C0 the high port turns
	gripC0: CFrame?, -- its C0 as the engine made it
	-- Shots and landing.
	lastShotAttr: number,
	lastShot: number,
	recoil: number, -- degrees at recoilAt
	recoilAt: number,
	wasAir: boolean,
	fallSpeed: number,
	landAt: number,
	landK: number, -- impact scale of the current landing dip
	jumpAt: number,
	-- Life layer.
	phaseOffset: number, -- per-actor offset so players do not breathe or sway in unison
	lastYaw: number?, -- root yaw (degrees) last frame
	lastSpeed: number?,
	leanRoll: number,
	travelPitch: number, -- eased lean toward the direction of travel
	travelRoll: number,
	plantW: number, -- how far the tilt turns about the feet instead of the middle of the torso
	headYaw: number,
	accelPitch: number,
	fallPitch: number, -- eased forward lean of a fast fall
	lastFastAt: number, -- last time the speed was above SKID_FAST
	skidAt: number,
	sprintTime: number, -- seconds continuously in Run
	windedUntil: number,
	idleTime: number, -- seconds the base clip has been Idle
	idleLifeW: number, -- weight of the idle weight shift
	lookState: string, -- "wait" | "in" | "hold" | "out"
	lookT: number,
	lookLen: number,
	lookTargetYaw: number,
	lookTargetPitch: number,
	lookYaw: number,
	lookPitch: number,
}

local DOWNED_ATTR = "Downed"
local TAG = "AnimDummy"
local RANGE = 150 -- studs from the camera
local RETRY_SECONDS = 1 -- between rig searches for a character that lacks the joints
local MAX_DT = 0.1
local FADE = 0.14
local FAST_FADE = 0.1 -- into Roll and Dive
local UPPER_FADE = 0.12 -- raising the gun: quick
local UPPER_FADE_OUT = 0.22 -- lowering it (unequip, Roll): slower, so the arms do not snap
local MASTER_FADE = 0.18
local RECENT_SHOT_SECONDS = 0.4
local LAND_MIN_SPEED = 12 -- studs/s downward: slower landings play no dip
local LAND_REF_SPEED = 35 -- the fall speed that gives a dip scale of 1
local LAND_SECONDS = 0.3
local JUMP_SECONDS = 0.18
local SKID_SECONDS = 0.32
local SKID_FAST = 10 -- studs/s: faster than this counts as running
local SKID_STOP = 1.5 -- studs/s: slower than this is stopped
local SKID_WINDOW = 0.3 -- the fast-to-stopped drop must happen within this
local WINDED_SPRINT = 3 -- seconds of Run that leave the actor winded
local WINDED_SECONDS = 4
local WINDED_FADE = 1.5
local WINDED_RAMP = 0.25
local DIR_FORWARD = 55 -- degrees off straight ahead that still counts as forward
local DIR_BACK = 125 -- degrees off straight ahead from which it counts as backward
local DIR_HYSTERESIS = 10
local MIN_DT = 1 / 240 -- floor for divisions by dt
local RECOIL_PER_DEG = 6
local RECOIL_HALF_LIFE = 0.035
local RECOIL_MAX = 16 -- degrees
local FALL_LEAN_SPEED = 30 -- studs/s downward: a faster fall pitches the body forward
local FALL_LEAN_MAX = 35 -- degrees of root pitch
local FALL_LEAN_RANGE = 30 -- studs/s above FALL_LEAN_SPEED that reach the full lean
local FALL_LEAN_TAU = 0.15
local MAX_CAM_PITCH = 80 -- degrees
local BREATH_DEG = 1.2
local BREATH_HZ = 0.3
local MAX_ROOT_YAW = 35 -- degrees
local RUN_STRIDE = 11 -- Clips.Run.stride: the sprint hold clips keep the run's step rate
-- Rifle high port. The tool barrel runs along the arm (RightGrip C0 turns the handle -Z down the arm),
-- so arm angles alone cannot carry a rifle diagonally across the chest: the sprint hold also turns the
-- grip weld so the muzzle points up, left and forward (arm space; derived for the RifleSprint arm
-- angles, pitch 35 and roll -15).
local HIGH_PORT = CFrame.lookAt(Vector3.zero, Vector3.new(-0.56, 0.25, -0.79), Vector3.new(0, 0, -1))

local WEAPON_CLASS: { [string]: string } = { P9 = "pistol", STUN = "pistol", MX = "rifle", R12 = "rifle", K7 = "rifle" }
local DUMMY_RECOIL: { [string]: number } = { pistol = 1.2, rifle = 0.7 }
-- How far the physics tilts the body (degrees, positive = pitched forward): arms are posed relative to it.
local TILT: { [string]: number } = { Slide = -70, Dive = 80, Prone = 90 }
-- The base clips the life layer runs over (it skips Slide, Dive, Prone, Crawl, Roll, Vault and Mantle).
local LIFE_CLIPS: { [string]: boolean } = {
	Idle = true,
	Walk = true,
	Run = true,
	WalkBack = true,
	StrafeRight = true,
	StrafeLeft = true,
	AirUp = true,
	AirDown = true,
}
local CYCLE_CLIPS: { [string]: boolean } = {
	Walk = true,
	Run = true,
	WalkBack = true,
	StrafeRight = true,
	StrafeLeft = true,
}
-- How much of the travel lean each base clip takes (a clip left out takes none).
local LEAN_SCALE: { [string]: number } = {
	Walk = 1,
	Run = 1,
	WalkBack = 1,
	StrafeRight = 1,
	StrafeLeft = 1,
	AirUp = 1,
	AirDown = 1,
	CrouchWalk = 0.5,
}
-- The clips that stand on their feet: their root tilt pivots at the soles.
local PLANT_CLIPS: { [string]: boolean } = {
	Idle = true,
	Walk = true,
	Run = true,
	WalkBack = true,
	StrafeRight = true,
	StrafeLeft = true,
}
local LEAN_NECK = 0.5 -- the neck gives back this share of the lean, so the head stays nearer level
local LEAN_OUT_TAU = 0.05 -- seconds: how fast the lean leaves a clip that takes none
-- States whose clip owns the torso: no stance twist.
local OWN_STATES: { [string]: boolean } = { Slide = true, Dive = true, Prone = true, Vault = true }
-- The body reaches its tilt over time (MovementController's AlignOrientation), so the compensation eases too:
-- a state change would otherwise jump the aiming arms by up to 90 degrees in one frame.
local TILT_TAU = 0.08 -- seconds
-- How much of the body's forward lean the sprint hold is raised by: the gun hand stays up by the head.
local HOLD_LIFT = 0.6
-- The upper layer's root yaw is only used where the body cannot face the camera.
local YAW_STATES: { [string]: boolean } = { Slide = true, Dive = true }

local AnimController = {}

local player = Players.LocalPlayer
local actors: { [Model]: Actor } = setmetatable({}, { __mode = "k" }) :: any
local retryAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local dummies: { [Model]: boolean } = {}

-- Rig ----------------------------------------------------------------------------------------------

local function findJoint(char: Model, name: string): Motor6D?
	local inst = char:FindFirstChild(name, true)
	if inst ~= nil and inst:IsA("Motor6D") then
		return inst
	end
	return nil
end

local function buildActor(char: Model, owner: Player?, dummy: boolean, now: number): Actor?
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return nil
	end
	local joints: { [string]: Motor6D } = {}
	for _, key in Rig6.KEYS do
		local joint = findJoint(char, Rig6.JOINTS[key])
		if joint == nil then
			return nil -- not R6 (R15 has no "Right Shoulder")
		end
		joints[key] = joint
	end
	local shotAttr: any
	if dummy then
		shotAttr = char:GetAttribute("ShotAt")
	elseif owner == player then
		shotAttr = player:GetAttribute("LocalShotAt")
	else
		shotAttr = char:GetAttribute("FxShotAt")
	end
	return {
		owner = owner,
		dummy = dummy,
		humanoid = humanoid,
		animator = humanoid:FindFirstChildOfClass("Animator"),
		joints = joints,
		entries = {},
		lastTime = now,
		weight = 0,
		cur = "Idle",
		curTime = 0,
		prev = nil,
		prevTime = 0,
		fade = 1,
		basePose = nil,
		fromPose = nil,
		fadeDur = FADE,
		phase = 0,
		dirClass = "forward",
		holdPhase = 0,
		upperW = 0,
		upperClass = nil,
		classPrev = nil,
		classFade = 1,
		holdMix = 0,
		aimMix = 0,
		twist = 0,
		aimYaw = 0,
		camPitch = 0,
		tilt = 0,
		armLift = 0,
		gripWeld = nil,
		gripC0 = nil,
		lastShotAttr = if type(shotAttr) == "number" then shotAttr else 0,
		lastShot = -math.huge,
		recoil = 0,
		recoilAt = -math.huge,
		wasAir = false,
		fallSpeed = 0,
		landAt = -math.huge,
		landK = 1,
		jumpAt = -math.huge,
		phaseOffset = math.random() * 6.28,
		lastYaw = nil,
		lastSpeed = nil,
		leanRoll = 0,
		travelPitch = 0,
		travelRoll = 0,
		plantW = 0,
		headYaw = 0,
		accelPitch = 0,
		fallPitch = 0,
		lastFastAt = -math.huge,
		skidAt = -math.huge,
		sprintTime = 0,
		windedUntil = -math.huge,
		idleTime = 0,
		idleLifeW = 0,
		lookState = "wait",
		lookT = 0,
		lookLen = 4 + math.random() * 5,
		lookTargetYaw = 0,
		lookTargetPitch = 0,
		lookYaw = 0,
		lookPitch = 0,
	}
end

local function actorValid(actor: Actor): boolean
	for _, joint in actor.joints do
		if joint.Parent == nil then
			return false
		end
	end
	return actor.humanoid.Parent ~= nil
end

local function actorFor(char: Model, owner: Player?, dummy: boolean, now: number): Actor?
	local actor = actors[char]
	if actor ~= nil then
		if actorValid(actor) then
			return actor
		end
		actors[char] = nil
	end
	local retry = retryAt[char]
	if retry ~= nil and now < retry then
		return nil
	end
	actor = buildActor(char, owner, dummy, now)
	if actor == nil then
		retryAt[char] = now + RETRY_SECONDS
		return nil
	end
	actors[char] = actor
	return actor
end

-- The default animator's own Transform for this frame: ours is only ever on top of it. When the joint
-- still holds what we wrote last frame the animator did not rewrite it, so use the base we saved.
local function baseOf(entries: { [Motor6D]: Entry }, joint: Motor6D): CFrame
	local entry = entries[joint]
	local current = joint.Transform
	if entry ~= nil and current == entry.lastWritten then
		return entry.lastBase
	end
	return current
end

local function commit(entries: { [Motor6D]: Entry }, joint: Motor6D, base: CFrame, final: CFrame)
	joint.Transform = final
	local written = joint.Transform
	local entry = entries[joint]
	if entry == nil then
		entries[joint] = { lastWritten = written, lastBase = base }
	else
		entry.lastWritten = written
		entry.lastBase = base
	end
end

-- Puts the base back once (only if nothing else has rewritten the joint) and forgets the joint.
local function release(entries: { [Motor6D]: Entry }, joint: Motor6D)
	local entry = entries[joint]
	if entry == nil then
		return
	end
	if joint.Transform == entry.lastWritten then
		joint.Transform = entry.lastBase
	end
	entries[joint] = nil
end

local function restoreGrip(actor: Actor)
	local weld, c0 = actor.gripWeld, actor.gripC0
	if weld ~= nil and c0 ~= nil and weld.Parent ~= nil then
		weld.C0 = c0
	end
	actor.gripWeld = nil
	actor.gripC0 = nil
end

local function releaseAll(actor: Actor)
	for _, joint in actor.joints do
		release(actor.entries, joint)
	end
	restoreGrip(actor)
end

-- Turns the held tool toward the high port by `mix` (0 leaves the engine grip as it is).
local function writeGrip(actor: Actor, char: Model, mix: number)
	local arm = char:FindFirstChild("Right Arm")
	local found = if arm ~= nil then arm:FindFirstChild("RightGrip") else nil
	local weld: Weld? = if found ~= nil and found:IsA("Weld") then found :: Weld else nil
	if weld ~= actor.gripWeld then
		restoreGrip(actor)
		if weld ~= nil then
			actor.gripWeld = weld
			actor.gripC0 = weld.C0
		end
	end
	local c0 = actor.gripC0
	if weld == nil or c0 == nil then
		return
	end
	if mix <= 0.001 then
		weld.C0 = c0
	else
		weld.C0 = c0:Lerp(CFrame.new(c0.Position) * HIGH_PORT, mix)
	end
end

-- Inputs -------------------------------------------------------------------------------------------

type Inputs = {
	state: string,
	speed: number,
	aimPitch: number, -- radians
	class: string?,
	weaponId: string?,
	shotAt: number?,
	localVel: Vector3, -- horizontal velocity in the root's frame (forward is -Z, right is +X)
	vertical: number, -- the root's vertical velocity
	yawDeg: number, -- the root's yaw, degrees (positive = turned left)
	aiming: boolean, -- the local player's "Aiming" attribute (false for everyone else)
	aimYawDeg: number, -- local barrel yaw off the camera, degrees, positive = left (0 for everyone else)
	mantle: boolean, -- a Vault that climbs a ledge
}

local function readInputs(actor: Actor, char: Model, root: BasePart): Inputs
	local stateValue: any
	local pitchValue: any
	local shotValue: any
	local class: string? = nil
	local weaponId: string? = nil
	local speed: number
	local localVel = Vector3.new(0, 0, -1) -- AnimDummy models count as moving forward
	local aiming = false
	local aimYawDeg = 0
	local mantle = char:GetAttribute("VaultKind") == "mantle"
	local v = root.AssemblyLinearVelocity
	if actor.dummy then
		stateValue = char:GetAttribute("MoveState")
		pitchValue = char:GetAttribute("AimPitch")
		shotValue = char:GetAttribute("ShotAt")
		local armed = char:GetAttribute("Armed")
		if armed == "pistol" or armed == "rifle" then
			class = armed
		end
		local s = char:GetAttribute("Speed")
		speed = if type(s) == "number" then s else 0
		local angle: any = char:GetAttribute("MoveAngle")
		local heading = if type(angle) == "number" then math.rad(angle) else 0
		localVel = Vector3.new(math.sin(heading), 0, -math.cos(heading)) * math.max(speed, 1)
	else
		if actor.owner == player then
			stateValue = player:GetAttribute("LocalMove")
			mantle = player:GetAttribute("LocalVaultKind") == "mantle"
			pitchValue = player:GetAttribute("LocalAimPitch")
			shotValue = player:GetAttribute("LocalShotAt")
			aiming = player:GetAttribute("Aiming") == true
			local yawValue: any = player:GetAttribute("LocalAimYaw")
			if type(yawValue) == "number" then
				aimYawDeg = math.deg(yawValue)
			end
		else
			stateValue = char:GetAttribute("MoveState")
			pitchValue = char:GetAttribute("AimPitch")
			shotValue = char:GetAttribute("FxShotAt")
		end
		local tool = char:FindFirstChildOfClass("Tool")
		local id = if tool ~= nil then tool:GetAttribute("WeaponId") else nil
		if type(id) == "string" then
			class = WEAPON_CLASS[id]
			weaponId = id
		end
		speed = math.sqrt(v.X * v.X + v.Z * v.Z)
		localVel = root.CFrame:VectorToObjectSpace(Vector3.new(v.X, 0, v.Z))
	end
	local _, yaw = root.CFrame:ToOrientation()
	return {
		state = if type(stateValue) == "string" then stateValue else "Walk",
		speed = speed,
		aimPitch = if type(pitchValue) == "number" then math.clamp(pitchValue, -1.5, 1.5) else 0,
		class = class,
		weaponId = weaponId,
		shotAt = if type(shotValue) == "number" then shotValue else nil,
		localVel = localVel,
		vertical = v.Y,
		yawDeg = math.deg(yaw),
		aiming = aiming,
		aimYawDeg = aimYawDeg,
		mantle = mantle,
	}
end

local function recoilKick(inputs: Inputs): number
	local id = inputs.weaponId
	local def = if id ~= nil then Weapons.list[id] else nil
	if def ~= nil then
		return def.recoilDeg
	end
	return DUMMY_RECOIL[inputs.class or "pistol"] or 1
end

local function recoilNow(actor: Actor, now: number): number
	if actor.recoil <= 0 then
		return 0
	end
	return actor.recoil * 0.5 ^ ((now - actor.recoilAt) / RECOIL_HALF_LIFE)
end

-- Base clip choice --------------------------------------------------------------------------------

-- The direction class for a travel angle (0 = forward, +90 = right, 180 = backward); the current class is
-- kept until the angle is DIR_HYSTERESIS past its boundary, so it cannot flicker.
local function directionClass(current: string, ang: number): string
	local a = math.abs(ang)
	local hold = DIR_HYSTERESIS
	if current == "forward" and a <= DIR_FORWARD + hold then
		return current
	elseif current == "back" and a >= DIR_BACK - hold then
		return current
	elseif current == "right" and ang >= DIR_FORWARD - hold and ang <= DIR_BACK + hold then
		return current
	elseif current == "left" and ang <= -(DIR_FORWARD - hold) and ang >= -(DIR_BACK + hold) then
		return current
	end
	if a <= DIR_FORWARD then
		return "forward"
	elseif a >= DIR_BACK then
		return "back"
	end
	return if ang > 0 then "right" else "left"
end

local function chooseClip(actor: Actor, inputs: Inputs, airborne: boolean): string
	local state, speed = inputs.state, inputs.speed
	if state == "Vault" then
		if inputs.mantle then
			return "Mantle"
		end
		return "Vault"
	elseif state == "Slide" then
		return "Slide"
	elseif state == "Dive" then
		return "Dive"
	elseif state == "Roll" then
		return "Roll"
	elseif state == "Prone" then
		return if speed < 0.5 then "Prone" else "Crawl"
	elseif airborne then
		return if inputs.vertical > 2 then "AirUp" else "AirDown"
	elseif state == "Crouch" then
		return if speed < 1 then "Crouch" else "CrouchWalk"
	elseif speed < 1 then
		return "Idle"
	end
	local lv = inputs.localVel
	actor.dirClass = directionClass(actor.dirClass, math.deg(math.atan2(lv.X, -lv.Z)))
	if actor.dirClass == "back" then
		return "WalkBack"
	elseif actor.dirClass == "right" then
		return "StrafeRight"
	elseif actor.dirClass == "left" then
		return "StrafeLeft"
	end
	return if state == "Sprint" then "Run" else "Walk"
end

local function switchClip(actor: Actor, name: string)
	actor.fromPose = actor.basePose
	actor.prev = actor.cur
	actor.prevTime = actor.curTime
	actor.cur = name
	actor.curTime = 0
	actor.fade = 0
	actor.fadeDur = if name == "Roll" or name == "Dive" then FAST_FADE else FADE
end

local function sampleClip(name: string, time: number, phase: number): Pose
	local clip = Clips[name]
	local t = if clip.stride ~= nil then Sampler.phaseTime(clip, phase) else time
	local pose = Sampler.sample(clip, t)
	local r = pose.root
	if name == "Roll" and r ~= nil and r.pitch ~= nil then
		-- Roll ends on a full turn: wrap it so a crossfade out of it never spins the body through upside down.
		pose = table.clone(pose)
		pose.root = { pitch = (r.pitch + 180) % 360 - 180, roll = r.roll, yaw = r.yaw, pos = r.pos }
	end
	return pose
end

-- Poses --------------------------------------------------------------------------------------------

type ArmCtx = {
	aimYaw: number, -- degrees, positive = left of the camera
	aimDeg: number, -- the barrel's (or the camera's) pitch, degrees, up positive
	tilt: number, -- the body's physical tilt plus its forward lean, degrees
	lift: number, -- the forward lean alone: the sprint hold is raised by HOLD_LIFT of it
	twist: number, -- the torso twist currently applied, degrees
	holdMix: number,
	aimMix: number,
}

-- `a` blended toward `b` by w (a missing `b` leaves `a`).
local function mixAngles(a: Angles, b: Angles?, w: number): Angles
	if b == nil or w <= 0.001 then
		return a
	end
	return Sampler.blend({ rightArm = a }, { rightArm = b }, w).rightArm or a
end

-- The sprint hold clip's pose for a class. Empty hands sprint the way the pistol does.
local function holdPose(class: string, phase: number): Pose?
	local clip = Clips[if class == "rifle" then "RifleSprint" else "PistolSprint"]
	if clip == nil then
		return nil
	end
	return Sampler.sample(clip, Sampler.phaseTime(clip, phase))
end

-- Both arms for one stance class: the low ready, blended toward the sprint hold by holdMix, then toward the aim
-- by aimMix (aiming wins over sprinting). `base` is the base clip's pose: only the rifle holds its left arm.
-- With a pistol or empty hands the left arm is the clip's own, so it swings with the stride and sways at rest.
local function armsFor(class: string, ctx: ArmCtx, base: Pose, holdPhase: number): (Angles, Angles)
	local right, left = Stance.lowArms(class, ctx.aimDeg, ctx.tilt, ctx.twist, base.leftArm)
	if ctx.holdMix > 0.001 then
		local hold = holdPose(class, holdPhase)
		local lift = HOLD_LIFT * ctx.lift
		local holdRight = if hold ~= nil then hold.rightArm else nil
		if holdRight ~= nil then
			local raised = { pitch = (holdRight.pitch or 0) + lift, roll = holdRight.roll, yaw = holdRight.yaw }
			right = mixAngles(right, raised, ctx.holdMix)
		end
		local holdLeft = if hold ~= nil and class == "rifle" then hold.leftArm else nil
		if holdLeft ~= nil then
			local raised = { pitch = (holdLeft.pitch or 0) + lift, roll = holdLeft.roll, yaw = holdLeft.yaw }
			left = mixAngles(left, raised, ctx.holdMix)
		end
	end
	if ctx.aimMix > 0.001 then
		local aimRight, aimLeft = Stance.aimArms(class, ctx.aimYaw, ctx.aimDeg, ctx.tilt, ctx.twist, base.leftArm)
		right = mixAngles(right, aimRight, ctx.aimMix)
		left = mixAngles(left, aimLeft, ctx.aimMix)
	end
	return right, left
end

-- Where the local body is heading against the camera: the yaw the torso cannot turn itself.
local function rootYawFor(actor: Actor, inputs: Inputs, root: BasePart): number
	if actor.owner ~= player or not YAW_STATES[inputs.state] then
		return 0
	end
	local camera = Workspace.CurrentCamera
	local v = root.AssemblyLinearVelocity
	if camera == nil or inputs.speed < 2 then
		return 0
	end
	local look = camera.CFrame.LookVector
	local camYaw = math.atan2(-look.X, -look.Z)
	local bodyYaw = math.atan2(-v.X, -v.Z)
	local diff = (camYaw - bodyYaw + math.pi) % (2 * math.pi) - math.pi
	return math.clamp(math.deg(diff), -MAX_ROOT_YAW, MAX_ROOT_YAW)
end

-- Life layer -----------------------------------------------------------------------------------------

local function randomBetween(lo: number, hi: number): number
	return lo + math.random() * (hi - lo)
end

-- Zeroes every smoothed value and timer, so nothing jumps when the actor comes back.
local function resetLife(actor: Actor)
	actor.lastYaw = nil
	actor.lastSpeed = nil
	actor.leanRoll = 0
	actor.travelPitch = 0
	actor.travelRoll = 0
	actor.plantW = 0
	actor.armLift = 0
	actor.headYaw = 0
	actor.accelPitch = 0
	actor.fallPitch = 0
	actor.twist = 0
	actor.aimMix = 0
	actor.aimYaw = 0
	actor.lastFastAt = -math.huge
	actor.skidAt = -math.huge
	actor.sprintTime = 0
	actor.windedUntil = -math.huge
	actor.idleTime = 0
	actor.idleLifeW = 0
	actor.lookState = "wait"
	actor.lookT = 0
	actor.lookYaw = 0
	actor.lookPitch = 0
	actor.landAt = -math.huge
	actor.jumpAt = -math.huge
end

-- True while the actor holds a gun (the upper layer is up and its class is not "unarmed").
local function gunUp(actor: Actor): boolean
	return actor.upperW > 0.5 and actor.upperClass ~= "unarmed"
end

-- The look-around state machine (Idle only): wait 4..9 s, ease to a random glance in 0.6 s, hold 1.2..2.5 s,
-- ease back in 0.7 s. Anything but a settled Idle cancels it and eases the offsets back to 0.
local function stepLook(actor: Actor, active: boolean, dt: number)
	if not active then
		if actor.lookState ~= "wait" then
			actor.lookLen = randomBetween(4, 9) -- a cut-short glance starts a fresh wait
		end
		actor.lookState = "wait"
		actor.lookT = 0
		actor.lookYaw = Sampler.damp(actor.lookYaw, 0, dt, 0.1)
		actor.lookPitch = Sampler.damp(actor.lookPitch, 0, dt, 0.1)
		return
	end
	actor.lookT += dt
	local state = actor.lookState
	if state == "wait" then
		if actor.lookT >= actor.lookLen then
			local armed = gunUp(actor)
			local yawRange = if armed then 10 else 28
			local pitchRange = if armed then 3 else 6
			actor.lookTargetYaw = randomBetween(-yawRange, yawRange)
			actor.lookTargetPitch = randomBetween(-pitchRange, pitchRange)
			actor.lookState = "in"
			actor.lookT = 0
			actor.lookLen = 0.6
		end
	elseif state == "in" then
		local a = Sampler.ease("sine", actor.lookT / 0.6)
		actor.lookYaw = actor.lookTargetYaw * a
		actor.lookPitch = actor.lookTargetPitch * a
		if actor.lookT >= 0.6 then
			actor.lookState = "hold"
			actor.lookT = 0
			actor.lookLen = randomBetween(1.2, 2.5)
		end
	elseif state == "hold" then
		if actor.lookT >= actor.lookLen then
			actor.lookState = "out"
			actor.lookT = 0
			actor.lookLen = 0.7
		end
	else
		local a = 1 - Sampler.ease("sine", actor.lookT / 0.7)
		actor.lookYaw = actor.lookTargetYaw * a
		actor.lookPitch = actor.lookTargetPitch * a
		if actor.lookT >= 0.7 then
			actor.lookState = "wait"
			actor.lookT = 0
			actor.lookLen = randomBetween(4, 9)
		end
	end
end

-- The additive "life" pose for this frame (nil where the layer is skipped). Also advances the trackers, so
-- it runs every frame.
local function lifePose(actor: Actor, inputs: Inputs, now: number, dt: number): Pose?
	local cur = actor.cur
	local on = LIFE_CLIPS[cur] == true
	local safeDt = math.max(dt, MIN_DT)
	local speed = inputs.speed
	local offset = actor.phaseOffset

	-- a. Turn lean and head lead. ToOrientation yaw is positive when the body turns LEFT, so a left turn has
	-- yawRate > 0: the lean is -yawRate (root roll < 0 leans left, INTO the turn) and the head leads by +yawRate
	-- (neck yaw > 0 looks left). The neck rolls the opposite way by half the lean so the head stays level.
	local lastYaw = actor.lastYaw
	local yawRate = if lastYaw ~= nil then Sampler.wrapDeg(inputs.yawDeg - lastYaw) / safeDt else 0
	actor.lastYaw = inputs.yawDeg
	local moveFactor = math.clamp(speed / 16, 0, 1)
	local leanTarget = if on then math.clamp(-yawRate * 0.035, -9, 9) * moveFactor else 0
	actor.leanRoll = Sampler.damp(actor.leanRoll, leanTarget, dt, 0.15)
	local headTarget = if on then math.clamp(yawRate * 0.05, -25, 25) else 0
	actor.headYaw = Sampler.damp(actor.headYaw, headTarget, dt, 0.12)

	-- b. Acceleration lean.
	local lastSpeed = actor.lastSpeed
	local accel = if lastSpeed ~= nil then (speed - lastSpeed) / safeDt else 0
	actor.lastSpeed = speed
	local accelTarget = if on then math.clamp(accel * 0.12, -7, 8) else 0
	actor.accelPitch = Sampler.damp(actor.accelPitch, accelTarget, dt, 0.18)

	-- b2. Fast fall: the body pitches forward as the downward speed passes FALL_LEAN_SPEED (AirDown only).
	local down = -inputs.vertical
	local fallTarget = 0
	if cur == "AirDown" and down > FALL_LEAN_SPEED then
		fallTarget = FALL_LEAN_MAX * math.clamp((down - FALL_LEAN_SPEED) / FALL_LEAN_RANGE, 0, 1)
	end
	actor.fallPitch = Sampler.damp(actor.fallPitch, fallTarget, dt, FALL_LEAN_TAU)

	-- c. Skid stop: from running to stopped within SKID_WINDOW.
	if lastSpeed ~= nil and lastSpeed >= SKID_STOP and speed < SKID_STOP and now - actor.lastFastAt <= SKID_WINDOW then
		actor.skidAt = now
	end
	if speed > SKID_FAST then
		actor.lastFastAt = now
	end

	-- d. Winded: a sprint of WINDED_SPRINT seconds, ended on the ground, leaves the actor breathing hard.
	if cur == "Run" then
		actor.sprintTime += dt
	elseif cur ~= "AirUp" and cur ~= "AirDown" then
		if actor.sprintTime >= WINDED_SPRINT then
			actor.windedUntil = now + WINDED_SECONDS
		end
		actor.sprintTime = 0
	end

	-- e. Idle bookkeeping (runs while skipped too, so a return to Idle starts clean).
	actor.idleTime = if cur == "Idle" then actor.idleTime + dt else 0
	local idleSettled = cur == "Idle" and actor.idleTime > 1.5
	actor.idleLifeW = Sampler.damp(actor.idleLifeW, if idleSettled then 1 else 0, dt, 0.3)
	stepLook(actor, idleSettled and on, dt)

	if not on then
		return nil
	end

	local rootPitch, rootRoll, rootX, rootY = 0, 0, 0, 0
	local neckPitch, neckYaw, neckRoll = 0, 0, 0
	local armPitch, armRoll, legPitch = 0, 0, 0
	local rightLegRoll, leftLegRoll = 0, 0

	rootRoll += actor.leanRoll
	rootPitch += actor.fallPitch
	neckYaw += actor.headYaw
	neckRoll += -0.5 * actor.leanRoll

	if cur == "Walk" or cur == "Run" then
		rootPitch += actor.accelPitch
	elseif cur == "WalkBack" then
		rootPitch -= actor.accelPitch
	end

	local skid = (now - actor.skidAt) / SKID_SECONDS
	if skid >= 0 and skid < 1 then
		local rest = 1 - Sampler.ease("out", skid)
		rootPitch += -7 * rest
		armPitch += 14 * rest
		rootY += -0.12 * math.sin(math.pi * skid)
	end

	-- Breathing: the Idle values fade out as the winded breathing (faster, deeper) takes over.
	local idleWeight = 0
	if cur == "Idle" then
		idleWeight = actor.fade
	elseif actor.prev == "Idle" then
		idleWeight = 1 - actor.fade
	end
	local winded = math.clamp((actor.windedUntil - now) / WINDED_FADE, 0, 1)
		* math.clamp((now - (actor.windedUntil - WINDED_SECONDS)) / WINDED_RAMP, 0, 1)
	local idleBreath = math.sin(2 * math.pi * BREATH_HZ * now + offset) * idleWeight * (1 - winded)
	rootPitch += BREATH_DEG * idleBreath
	armRoll += 0.8 * idleBreath
	if winded > 0 then
		local breath = math.sin(2 * math.pi * 0.75 * now + offset) * winded
		rootY += 0.03 * breath
		rootPitch += 2.2 * breath
		armRoll += 1.6 * breath
	end

	-- Idle weight shift: the hips drift side to side and the legs counter it.
	local shift = math.sin(2 * math.pi * 0.11 * now + offset) * actor.idleLifeW
	rootRoll += 1.5 * shift
	rootX += 0.05 * shift
	rightLegRoll += -0.75 * shift
	leftLegRoll += 0.75 * shift
	neckYaw += actor.lookYaw
	neckPitch += actor.lookPitch

	-- f. Landing dip scaled by the impact.
	local land = (now - actor.landAt) / LAND_SECONDS
	if land >= 0 and land < 1 then
		local k = actor.landK
		local kCapped = math.min(k, 1)
		local dip = math.sin(math.pi * Sampler.ease("out", land))
		rootY += -0.5 * k * dip
		legPitch += 30 * kCapped * dip
		armRoll += 18 * dip
		rootPitch += 6 * kCapped * dip
	end

	-- g. Jump stretch.
	local jump = (now - actor.jumpAt) / JUMP_SECONDS
	if jump >= 0 and jump < 1 then
		local stretch = math.sin(math.pi * jump)
		legPitch += -12 * (1 - jump)
		armPitch += 35 * stretch
		rootY += 0.1 * stretch
	end

	-- h. Armed sway and step bob.
	if gunUp(actor) then
		armPitch += 0.6 * math.sin(2 * math.pi * 0.35 * now + offset)
		armRoll += 0.4 * math.sin(2 * math.pi * 0.7 * now + offset)
		if CYCLE_CLIPS[cur] == true then
			armPitch += 1.2 * math.sin(4 * math.pi * actor.phase) * moveFactor
		end
	end

	return {
		root = { pitch = rootPitch, roll = rootRoll, pos = Vector3.new(rootX, rootY, 0) },
		neck = { pitch = neckPitch, roll = neckRoll, yaw = neckYaw },
		rightArm = { pitch = armPitch, roll = armRoll },
		leftArm = { pitch = armPitch, roll = armRoll },
		rightLeg = { pitch = legPitch, roll = rightLegRoll },
		leftLeg = { pitch = legPitch, roll = leftLegRoll },
	}
end

-- Eases the travel lean toward the direction the body is moving in, in its own frame.
local function stepLean(actor: Actor, inputs: Inputs, dt: number)
	local lv = inputs.localVel
	local scale = LEAN_SCALE[actor.cur] or 0
	local pitch, roll = Lean.target(-lv.Z, lv.X, scale)
	-- A clip that takes no lean (a slide, a dive, a roll) sheds what is left of it quickly.
	local tau = if scale > 0 then Lean.TAU else LEAN_OUT_TAU
	actor.travelPitch = Sampler.damp(actor.travelPitch, pitch, dt, tau)
	actor.travelRoll = Sampler.damp(actor.travelRoll, roll, dt, tau)
end

-- Moves the root so its tilt turns about the soles, by weight w.
local function planted(pose: Pose, w: number): Pose
	local r = pose.root
	if r == nil then
		return pose
	end
	local out = table.clone(pose)
	local offset = Lean.plant(r.pitch or 0, r.roll or 0) * w
	out.root = { pitch = r.pitch, roll = r.roll, yaw = r.yaw, pos = (r.pos or Vector3.zero) + offset }
	return out
end

-- Frame -------------------------------------------------------------------------------------------

local function suppressed(humanoid: Humanoid): boolean
	local hs = humanoid:GetState()
	return hs == Enum.HumanoidStateType.Seated
		or hs == Enum.HumanoidStateType.Swimming
		or hs == Enum.HumanoidStateType.Climbing
		or hs == Enum.HumanoidStateType.Dead
		or humanoid.SeatPart ~= nil
end

local function writePose(actor: Actor, pose: Pose)
	local w = actor.weight
	local poseAny = pose :: any
	for _, key in Rig6.KEYS do
		local joint = actor.joints[key]
		local angles = poseAny[key]
		if angles == nil then
			release(actor.entries, joint)
			continue
		end
		local base = baseOf(actor.entries, joint)
		local ours = Rig6.toTransform(key, angles, if key == "root" then angles.pos else nil)
		commit(actor.entries, joint, base, if w >= 0.999 then ours else base:Lerp(ours, w))
	end
end

local function animate(actor: Actor, char: Model, root: BasePart, now: number)
	local dt = math.clamp(now - actor.lastTime, 0, MAX_DT)
	actor.lastTime = now
	local humanoid = actor.humanoid

	actor.weight = Sampler.stepWeight(actor.weight, if suppressed(humanoid) then 0 else 1, dt, MASTER_FADE)
	if actor.weight <= 0 then
		releaseAll(actor)
		resetLife(actor)
		return
	end

	local inputs = readInputs(actor, char, root)
	local state = inputs.state

	-- Shots: a changed shot time kicks the recoil and keeps a sprinting gun raised.
	if inputs.shotAt ~= nil and inputs.shotAt ~= actor.lastShotAttr then
		actor.lastShotAttr = inputs.shotAt
		actor.lastShot = now
		actor.recoil = math.min(RECOIL_MAX, recoilNow(actor, now) + recoilKick(inputs) * RECOIL_PER_DEG)
		actor.recoilAt = now
	end
	local recentShot = now - actor.lastShot < RECENT_SHOT_SECONDS

	-- Air and landing.
	local hs = humanoid:GetState()
	local airborne = hs == Enum.HumanoidStateType.Freefall or hs == Enum.HumanoidStateType.Jumping
	if hs == Enum.HumanoidStateType.Jumping and not actor.wasAir then
		actor.jumpAt = now -- leaving the ground by jumping
	end
	if airborne then
		actor.fallSpeed = math.max(0, -root.AssemblyLinearVelocity.Y)
	elseif actor.wasAir then
		if actor.fallSpeed > LAND_MIN_SPEED and state ~= "Roll" then
			actor.landAt = now
			actor.landK = math.clamp(actor.fallSpeed / LAND_REF_SPEED, 0.25, 1.6)
		end
		actor.fallSpeed = 0
	end
	actor.wasAir = airborne

	-- Base layer.
	local desired = chooseClip(actor, inputs, airborne)
	if desired ~= actor.cur then
		switchClip(actor, desired)
	end
	local curClip = Clips[actor.cur]
	actor.curTime += dt
	actor.prevTime += dt
	if curClip.stride ~= nil then
		actor.phase = Sampler.advancePhase(actor.phase, inputs.speed, dt, curClip.stride)
	end
	if actor.cur == "Run" then
		actor.holdPhase = actor.phase
	else
		actor.holdPhase = Sampler.advancePhase(actor.holdPhase, inputs.speed, dt, RUN_STRIDE)
	end
	if actor.dummy then
		local frozen: any = char:GetAttribute("Phase")
		if type(frozen) == "number" then
			actor.phase = frozen % 1
			actor.holdPhase = actor.phase
		end
	end
	actor.fade = math.min(1, actor.fade + dt / actor.fadeDur)
	local pose = Sampler.filled(sampleClip(actor.cur, actor.curTime, actor.phase))
	local prev = actor.prev
	if prev ~= nil then
		if actor.fade >= 1 then
			actor.prev = nil
			actor.fromPose = nil
		else
			local from = actor.fromPose or Sampler.filled(sampleClip(prev, actor.prevTime, actor.phase))
			pose = Sampler.blend(from, pose, actor.fade)
		end
	end
	actor.basePose = pose

	-- Upper layer: the stance. A gun class when a gun Tool is out, else "unarmed" (which never aims). It runs at
	-- full weight in every state but Roll.
	local gunClass = inputs.class
	local stanceClass = gunClass or "unarmed"
	local upperTarget = if state ~= "Roll" then 1 else 0
	local upperFade = if upperTarget > actor.upperW then UPPER_FADE else UPPER_FADE_OUT
	actor.upperW = Sampler.stepWeight(actor.upperW, upperTarget, dt, upperFade)
	actor.tilt += ((TILT[state] or 0) - actor.tilt) * (1 - math.exp(-dt / TILT_TAU))
	-- The stride clips and the travel lean pitch the whole body forward. The held arms are aimed in world terms,
	-- so they come up by the same amount: the pistol hand stays up however hard the body leans into a run.
	local baseRoot = pose.root
	local liftTarget = 0
	if baseRoot ~= nil and (LEAN_SCALE[actor.cur] ~= nil or actor.cur == "Idle") then
		liftTarget = (baseRoot.pitch or 0) + actor.travelPitch
	end
	actor.armLift = Sampler.damp(actor.armLift, liftTarget, dt, TILT_TAU)
	if upperTarget > 0 then
		if actor.upperClass ~= stanceClass then
			if actor.upperClass ~= nil and actor.upperW > 0 then
				actor.classPrev = actor.upperClass
				actor.classFade = 0
			end
			actor.upperClass = stanceClass
		end
	elseif actor.upperW <= 0 then
		actor.upperClass = nil
		actor.classPrev = nil
	end
	actor.classFade = Sampler.stepWeight(actor.classFade, 1, dt, UPPER_FADE)
	if actor.classFade >= 1 then
		actor.classPrev = nil
	end
	local upperClass = actor.upperClass

	-- Aiming: the local player's attribute or a recent shot; a shot alone for everyone else. Unarmed never aims.
	local aiming = gunClass ~= nil and (inputs.aiming or now - actor.lastShot < Stance.AIM_SECONDS)
	actor.aimMix =
		Sampler.stepWeight(actor.aimMix, if aiming then 1 else 0, dt, if aiming then UPPER_FADE else UPPER_FADE_OUT)
	local holdTarget = if state == "Sprint" and not aiming and not recentShot then 1 else 0
	actor.holdMix = Sampler.stepWeight(actor.holdMix, holdTarget, dt, UPPER_FADE)

	-- The torso twist and the barrel's lag behind the camera, both eased.
	local twistTarget = 0
	if upperTarget > 0 and not OWN_STATES[state] then
		twistTarget = Stance.twistFor(stanceClass, inputs.speed >= Stance.MOVING_SPEED, aiming)
	end
	actor.twist = Sampler.damp(actor.twist, twistTarget, dt, Stance.TWIST_TAU)
	actor.aimYaw = Sampler.damp(actor.aimYaw, inputs.aimYawDeg, dt, Stance.AIM_YAW_TAU)

	-- The pitch the arms and head follow: the barrel with a gun out, else the camera (local player only).
	local camera = Workspace.CurrentCamera
	if actor.owner == player and not actor.dummy and camera ~= nil then
		local look = math.clamp(camera.CFrame.LookVector.Y, -1, 1)
		local camTarget = math.clamp(math.deg(math.asin(look)), -MAX_CAM_PITCH, MAX_CAM_PITCH)
		actor.camPitch = Sampler.damp(actor.camPitch, camTarget, dt, Stance.CAM_PITCH_TAU)
	end
	local aimDeg = 0
	if gunClass ~= nil then
		aimDeg = math.deg(inputs.aimPitch)
	elseif actor.owner == player and not actor.dummy then
		aimDeg = actor.camPitch
	end

	if upperClass ~= nil and actor.upperW > 0 then
		local ctx: ArmCtx = {
			aimYaw = actor.aimYaw,
			aimDeg = aimDeg,
			tilt = actor.tilt + actor.armLift,
			lift = actor.armLift,
			twist = actor.twist,
			holdMix = actor.holdMix,
			aimMix = actor.aimMix,
		}
		local rightArm, leftArm = armsFor(upperClass, ctx, pose, actor.holdPhase)
		if state == "Dive" then
			-- A dive reaches forward: the off hand keeps the clip stretch, and so do both hands with no gun.
			-- Eased in with the clip crossfade.
			leftArm = mixAngles(leftArm, pose.leftArm, actor.fade)
			if upperClass == "unarmed" then
				rightArm = mixAngles(rightArm, pose.rightArm, actor.fade)
			end
		elseif state == "Vault" then
			-- A vault plants the off hand on the obstacle. A mantle holds the ledge with both hands, gun or not.
			leftArm = mixAngles(leftArm, pose.leftArm, actor.fade)
			if upperClass == "unarmed" or inputs.mantle then
				rightArm = mixAngles(rightArm, pose.rightArm, actor.fade)
			end
		end
		local classPrev = actor.classPrev
		if classPrev ~= nil then
			local oldRight, oldLeft = armsFor(classPrev, ctx, pose, actor.holdPhase)
			rightArm = mixAngles(oldRight, rightArm, actor.classFade)
			leftArm = mixAngles(oldLeft, leftArm, actor.classFade)
		end
		local baseNeck = pose.neck
		local rootYaw = rootYawFor(actor, inputs, root) + actor.twist
		local upper: Pose = {
			rightArm = rightArm,
			leftArm = leftArm,
			neck = {
				pitch = (if baseNeck ~= nil then (baseNeck.pitch or 0) else 0) + aimDeg / 2,
				yaw = (if baseNeck ~= nil then (baseNeck.yaw or 0) else 0) + Stance.NECK_COUNTER * actor.twist,
			},
			root = { yaw = rootYaw },
		}
		pose = Sampler.overlay(pose, upper, actor.upperW)
		local r = pose.root
		if YAW_STATES[state] and r ~= nil and r.yaw ~= nil then
			-- The torso yaw axis is not world up while the body is tilted: turn about the body long axis
			-- instead (ASSUMPTION: unverified in Studio).
			-- Dive points the body long axis down, so the same turn needs the opposite roll sign.
			local sign = if state == "Dive" then -1 else 1
			pose.root = { pitch = r.pitch, roll = (r.roll or 0) + sign * r.yaw, yaw = 0, pos = r.pos }
		end
	end

	-- Additive layer: recoil, then the life layer (turn lean, breathing, landing dip, ...).
	local recoilDeg = if actor.upperW > 0 then recoilNow(actor, now) * actor.upperW else 0
	if recoilDeg > 0.01 then
		pose = Sampler.add(pose, { rightArm = { pitch = recoilDeg }, leftArm = { pitch = recoilDeg } })
	end
	local life = lifePose(actor, inputs, now, dt)
	if life ~= nil then
		pose = Sampler.add(pose, life)
	end

	-- Travel lean, then the pivot at the feet for the clips that stand on them.
	stepLean(actor, inputs, dt)
	local leanPitch, leanRoll = actor.travelPitch, actor.travelRoll
	if math.abs(leanPitch) > 0.01 or math.abs(leanRoll) > 0.01 then
		pose = Sampler.add(pose, {
			root = { pitch = leanPitch, roll = leanRoll },
			neck = { pitch = LEAN_NECK * leanPitch, roll = -LEAN_NECK * leanRoll },
		})
	end
	actor.plantW = Sampler.stepWeight(actor.plantW, if PLANT_CLIPS[actor.cur] then 1 else 0, dt, FADE)
	if actor.plantW > 0 then
		pose = planted(pose, actor.plantW)
	end

	local gripMix = if actor.upperClass == "rifle" then actor.holdMix * (1 - actor.aimMix) * actor.upperW else 0
	writeGrip(actor, char, gripMix)
	writePose(actor, pose)
end

local function step(owner: Player?, char: Model, dummy: boolean, camPos: Vector3, now: number)
	local actor = actorFor(char, owner, dummy, now)
	if actor == nil then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local skip = root == nil
		or not root:IsA("BasePart")
		or (root.Position - camPos).Magnitude > RANGE
		or (owner ~= nil and owner:GetAttribute(DOWNED_ATTR) == true)
		or actor.humanoid.Health <= 0
	if skip then
		releaseAll(actor)
		resetLife(actor)
		actor.weight = 0
		actor.lastTime = now
		return
	end
	animate(actor, char, root :: BasePart, now)
end

local function addDummy(inst: Instance)
	if inst:IsA("Model") then
		dummies[inst] = true
	end
end

function AnimController:Start()
	if RunService:IsStudio() then
		for _, inst in CollectionService:GetTagged(TAG) do
			addDummy(inst)
		end
		CollectionService:GetInstanceAddedSignal(TAG):Connect(addDummy)
		CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
			if inst:IsA("Model") then
				dummies[inst] = nil
				actors[inst] = nil
				retryAt[inst] = nil
			end
		end)
	end

	Players.PlayerRemoving:Connect(function(leaving)
		local char = leaving.Character
		if char ~= nil then
			actors[char] = nil
			retryAt[char] = nil
		end
	end)

	local warned = false -- one warning is enough; the pcall keeps the loop alive
	RunService.PreSimulation:Connect(function()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local camPos = camera.CFrame.Position
		local now = os.clock()
		for _, other in Players:GetPlayers() do
			local char = other.Character
			if char ~= nil then
				-- One broken character must not stop the others, or the next frame's poses.
				local ok, err = pcall(step, other, char, false, camPos, now)
				if not ok and not warned then
					warned = true
					warn(`[AnimController] {other.Name}: {err}`)
				end
			end
		end
		for dummy in dummies do
			if dummy.Parent == nil then
				dummies[dummy] = nil
				continue
			end
			local ok, err = pcall(step, nil, dummy, true, camPos, now)
			if not ok and not warned then
				warned = true
				warn(`[AnimController] {dummy.Name}: {err}`)
			end
		end
	end)
end

return AnimController
