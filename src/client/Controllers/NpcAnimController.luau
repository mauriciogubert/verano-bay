--!strict
-- NpcAnimController: plays NpcClips keyframe clips on every NPC rig tagged "AnimNpc" (pedestrians,
-- clerks, officers, seated drivers) by writing Motor6D.Transform in RunService.PreSimulation, like
-- AnimController does for players. NPC rigs run no Animator tracks, so the transforms are written
-- directly. The server only tags rigs and sets the "NpcAnim" attribute; walking and idling are
-- inferred here from the rig's own velocity.
--   NpcAnim:  "" (idle / walk / jog from speed), "flee", "cower", "handsUp", "drive", "sit", "slump".
--             "sit" and "drive" are small additive offsets over the server's seated C0 pose; "slump" is
--             left to the server's C0 pose (the joints are released).
--   NpcSeed:  per-NPC variation (walk style, idle style, arm swing amplitude, tempo).
--   NpcDown / PlatformStand (outside drive, sit, slump): ragdoll or tumble owns the rig, so it is released.
--   Layers:   base clip crossfaded over 0.22 s as a dead blend (the outgoing pose carries on at its last
--             velocity, decaying, so no limb stops dead on the switch; stride clips advance by distance), an idle
--             fidget on top,
--             head awareness of the local player, tremble, steering and breathing as additive offsets.
--   Armed:    a rig holding a Tool with a "WeaponId" attribute (or a police officer) uses the player's pistol
--             hold: the right arm straight forward, the left arm free. It runs the "Chase" gait (pistol forward)
--             and steadies the arm on the target (with a recoil flick) when "NpcShotAt" changes.
--   Hit:      a change of "HitAt" adds a 0.35 s stagger (lean back, arms flung out) over any layer.
--   Lean:     a rig on the move tips toward where it is going and pivots at the feet (shared/Anim/Lean.luau),
--             the same way players do.
--   Budget:  nothing beyond 130 studs from the camera, the 72 nearest at most; every frame within 85 studs
--             (a half-rate rig close by reads as 30 fps), every other frame further out.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Lean = require(ReplicatedStorage.Shared.Anim.Lean)
local Injury = require(ReplicatedStorage.Shared.Anim.Injury)
local Rig6 = require(ReplicatedStorage.Shared.Anim.Rig6)
local NpcClips = require(ReplicatedStorage.Shared.Anim.NpcClips)
local Sampler = require(ReplicatedStorage.Shared.Anim.Sampler)
local Stance = require(ReplicatedStorage.Shared.Anim.Stance)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

type Pose = Sampler.Pose
type Actor = {
	rig: Model,
	humanoid: Humanoid,
	root: BasePart,
	joints: { [string]: Motor6D },
	seed: number,
	walkName: string,
	idleName: string,
	amp: number, -- arm swing and torso twist scale of the walk styles
	tempo: number, -- speed of the time-driven clips
	dist: number, -- from the camera, this frame
	released: boolean,
	owed: number, -- frame time of the skipped frames (half rate far away)
	-- Base layer.
	cur: string,
	curTime: number,
	phase: number, -- stride cycle 0..1, shared by the walk, jog and flee clips
	fade: number,
	fadeT: number, -- seconds into the current crossfade
	outPrev: { number }?, -- last frame's base pose, flattened (Sampler.flatten)
	outVel: { number }, -- its velocity per channel (degrees or studs per second)
	deadFrom: { number }?, -- the crossfade's source: the base pose on the switch frame (nil: no blend)
	deadVel: { number }?, -- and its velocity then
	-- Fidgets.
	fidget: string?,
	fidgetT: number,
	fidgetW: number,
	nextFidget: number,
	-- Head awareness.
	lookYaw: number,
	lookPitch: number,
	glancing: boolean,
	glanceLeft: number,
	lean: number, -- 0..1, leaning back from an armed player
	travelPitch: number, -- eased lean toward the direction of travel, degrees
	travelRoll: number,
	plantW: number, -- how far the root tilt turns about the feet
	-- Driving.
	steer: number,
	headTurnAt: number,
	headT: number, -- seconds into the current head turn, -1 when idle
	headDir: number,
	-- Armed, firing and hit layers.
	armW: number, -- 0..1, the low-ready arm pose
	swingW: number, -- 0..1, how far that arm swings with the walk
	shotW: number, -- 0..1, the firing pose
	shotSeen: number, -- last NpcShotAt value handled
	recoil: number, -- degrees on the right arm, decaying
	hitSeen: number, -- last HitAt value handled
	hitT: number, -- seconds into the hit stagger, -1 when none
}

local TAG = "AnimNpc"
local RANGE = 130 -- studs from the camera: beyond it the rig is released
local MAX_ANIMATED = 72
local HALF_RATE = 85 -- studs: beyond it a rig is posed every other frame
local RETRY_SECONDS = 1 -- between joint searches for a rig that lacks them
local MAX_DT = 0.1
local FADE = 0.22
-- Dead blend: the outgoing pose keeps moving at its last velocity, which halves every DEAD_HALF_LIFE seconds.
local DEAD_HALF_LIFE = 0.03
local DEAD_MAX_TURN = 720 -- degrees/s: the measured velocity is clamped to this (angle channels)
local DEAD_MAX_MOVE = 8 -- studs/s (root position channels)
local MIN_DT = 1 / 240 -- floor for divisions by dt
local WALK_MAX = 11 -- studs/s: faster than this is a jog
local IDLE_SPEED = 0.6
local FIDGET_MIN, FIDGET_MAX = 6, 14 -- seconds between fidgets
local FIDGET_IN, FIDGET_OUT, FIDGET_CANCEL = 0.25, 0.3, 0.15
local LOOK_RANGE = 16
local LOOK_CONE = 100 -- degrees either side of the NPC's facing
local LOOK_YAW_MAX = 55
local LOOK_PITCH_MAX = 15
local LOOK_TAU = 0.25
local GLANCE_SECONDS = 1.6
local GLANCE_AWAY_MIN, GLANCE_AWAY_MAX = 3, 6
local LEAN_BACK_DEG = 5
local STEER_TAU = 0.15
local HEAD_TURN_MIN, HEAD_TURN_MAX = 5, 9
local HEAD_TURN_DEG = 30
local HEAD_TURN_EASE, HEAD_TURN_HOLD = 0.5, 1
local BREATH_STUDS = 0.012 -- studs
local BREATH_HZ = 0.28
-- Armed NPCs. A pistol: the right arm straight forward, a little inward, while standing; swinging with the walk
-- (Stance.swingArm); steadied on the target for a moment after each shot; the left arm is the clip's own. A long gun
-- is always in both hands: low across the body, raised to fire.
local READY_RIGHT = { pitch = 90, roll = -10, yaw = 0 }
local FIRE_RIGHT = { pitch = 88, roll = -4, yaw = 0 }
local LONG_READY = { pitch = 62, roll = -20, yaw = 0 }
local LONG_BOB = 0.06 -- share of the clip's arm swing the long gun moves with
local READY_FADE = 0.2 -- seconds to raise or lower the held arm
local FIRE_HOLD = 1.2 -- seconds the firing pose lasts after a shot
local FIRE_IN, FIRE_OUT = 0.12, 0.25
local RECOIL_DEG = 9
local RECOIL_HALF_LIFE = 0.04
-- Hit stagger: eased additive lean back and arms flung out.
local HIT_SECONDS = 0.35
local HIT_ARMS_HOLD = 0.15
local HIT_ARMS_IN = 0.04
local HIT_BODY_IN = 0.08
local HIT_ROOT_PITCH = -15
local HIT_ARM_ROLL = 30
local HIT_ARM_PITCH = 20
local HIT_NECK_PITCH = 10

local SEATED_STATES: { [string]: boolean } = { drive = true, sit = true, slump = true, sitTalk = true, sitText = true }

-- A number attribute, or 0 when it is missing.
local function numberAttr(inst: Instance, name: string): number
	local value: any = inst:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- The long gun this rig holds in both hands, if any.
local function longGunOf(rig: Model): Weapons.WeaponDef?
	local gun = rig:FindFirstChild("HeldGun")
	local id = gun and gun:GetAttribute("WeaponId")
	local def = if type(id) == "string" then Weapons.list[id] else nil
	return if def ~= nil and Weapons.longClasses[def.class] then def else nil
end

-- True for police officers (they carry a weapon without a Tool) or while the rig holds a weapon Tool.
local function isArmed(rig: Model): boolean
	local tool = rig:FindFirstChildOfClass("Tool")
	return CollectionService:HasTag(rig, "PoliceOfficer")
		or rig:FindFirstChild("HeldGun") ~= nil
		or (tool ~= nil and tool:GetAttribute("WeaponId") ~= nil)
end

local NpcAnimController = {}

local rigs: { [Model]: boolean } = {}
local actors: { [Model]: Actor } = setmetatable({}, { __mode = "k" }) :: any
local retryAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local rng = Random.new()
local candidates: { Actor } = {} -- reused every frame
local warned = false -- one warning is enough; the pcall keeps the loop alive

-- The local player this frame: where the head is, and whether a weapon is held.
local localPos: Vector3? = nil
local localHeadY = 0
local localArmed = false

-- Rig ----------------------------------------------------------------------------------------------

local function findJoint(rig: Model, name: string): Motor6D?
	local inst = rig:FindFirstChild(name, true)
	if inst ~= nil and inst:IsA("Motor6D") then
		return inst
	end
	return nil
end

local function buildActor(rig: Model, now: number): Actor?
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local rootInst = rig:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or rootInst == nil or not rootInst:IsA("BasePart") then
		return nil
	end
	local joints: { [string]: Motor6D } = {}
	for _, key in Rig6.KEYS do
		local joint = findJoint(rig, Rig6.JOINTS[key])
		if joint == nil then
			return nil -- not R6, or not fully streamed in yet
		end
		joints[key] = joint
	end
	local seedValue: any = rig:GetAttribute("NpcSeed")
	local seed = if type(seedValue) == "number" then math.floor(seedValue) else 0
	return {
		rig = rig,
		humanoid = humanoid,
		root = rootInst,
		joints = joints,
		seed = seed,
		walkName = NpcClips.walkStyle(seed),
		idleName = NpcClips.idleStyle(seed),
		amp = 0.88 + ((seed // 9) % 25) / 100,
		tempo = 0.9 + (seed % 21) / 100,
		dist = 0,
		released = true,
		owed = 0,
		cur = "",
		curTime = 0,
		phase = 0,
		fade = 1,
		fadeT = 0,
		outPrev = nil,
		outVel = table.create(Sampler.CHANNELS, 0),
		deadFrom = nil,
		deadVel = nil,
		fidget = nil,
		fidgetT = 0,
		fidgetW = 0,
		nextFidget = now + rng:NextNumber(FIDGET_MIN, FIDGET_MAX),
		lookYaw = 0,
		lookPitch = 0,
		glancing = true,
		glanceLeft = GLANCE_SECONDS,
		lean = 0,
		travelPitch = 0,
		travelRoll = 0,
		plantW = 0,
		steer = 0,
		headTurnAt = now + rng:NextNumber(HEAD_TURN_MIN, HEAD_TURN_MAX),
		headT = -1,
		headDir = 0,
		armW = 0,
		swingW = 0,
		shotW = 0,
		shotSeen = numberAttr(rig, "NpcShotAt"),
		recoil = 0,
		hitSeen = numberAttr(rig, "HitAt"),
		hitT = -1,
	}
end

local function actorValid(actor: Actor): boolean
	for _, joint in actor.joints do
		if joint.Parent == nil then
			return false
		end
	end
	return actor.humanoid.Parent ~= nil and actor.root.Parent ~= nil
end

local function actorFor(rig: Model, now: number): Actor?
	local actor = actors[rig]
	if actor ~= nil then
		if actorValid(actor) then
			return actor
		end
		actors[rig] = nil
	end
	local retry = retryAt[rig]
	if retry ~= nil and now < retry then
		return nil
	end
	actor = buildActor(rig, now)
	if actor == nil then
		retryAt[rig] = now + RETRY_SECONDS
		return nil
	end
	actors[rig] = actor
	return actor
end

-- Identity on all six joints, once; the next animated frame starts the clips afresh.
local function releaseActor(actor: Actor)
	if actor.released then
		return
	end
	actor.released = true
	actor.cur = ""
	actor.outPrev = nil
	actor.deadFrom = nil
	actor.deadVel = nil
	for c = 1, Sampler.CHANNELS do
		actor.outVel[c] = 0
	end
	actor.fidget = nil
	actor.travelPitch = 0
	actor.travelRoll = 0
	actor.plantW = 0
	for _, joint in actor.joints do
		joint.Transform = CFrame.identity
	end
end

-- Poses --------------------------------------------------------------------------------------------

local function scaleArm(angles: Rig6.Angles?, amp: number): Rig6.Angles?
	if angles == nil then
		return nil
	end
	return { pitch = (angles.pitch or 0) * amp, roll = angles.roll, yaw = angles.yaw }
end

-- A walk pose with the arm swing and the torso twist scaled by this NPC's amplitude.
local function scaleWalk(pose: Pose, amp: number): Pose
	local r = pose.root
	local root = r
	if r ~= nil then
		root = { pitch = r.pitch, roll = r.roll, yaw = (r.yaw or 0) * amp, pos = r.pos }
	end
	return {
		root = root,
		neck = pose.neck,
		rightArm = scaleArm(pose.rightArm, amp),
		leftArm = scaleArm(pose.leftArm, amp),
		rightLeg = pose.rightLeg,
		leftLeg = pose.leftLeg,
	}
end

local function chooseClip(actor: Actor, state: string, speed: number, armed: boolean): string
	local ambient = NpcClips.AMBIENT[state]
	if ambient ~= nil then
		return ambient
	elseif state == "cower" then
		return "Cower"
	elseif state == "handsUp" then
		return "HandsUp"
	elseif state == "drive" then
		return "DriveIdle"
	elseif state == "sit" then
		return "SitIdle"
	elseif state == "flee" then
		return if speed >= 1 then "Flee" else actor.idleName
	end
	if speed < IDLE_SPEED then
		return actor.idleName
	elseif speed < WALK_MAX then
		return actor.walkName
	end
	return if armed then "Chase" else "Jog"
end

local function switchClip(actor: Actor, name: string)
	actor.deadFrom = actor.outPrev
	actor.deadVel = table.clone(actor.outVel)
	actor.cur = name
	actor.curTime = 0
	actor.fade = 0
	actor.fadeT = 0
end

-- The base pose's velocity per channel, measured from last frame's (angle steps wrapped), for the next switch.
local function trackOutput(actor: Actor, pose: Pose, dt: number)
	local flat = Sampler.flatten(pose)
	local last = actor.outPrev
	local inv = 1 / math.max(dt, MIN_DT)
	for c = 1, Sampler.CHANNELS do
		local isPos = c >= 4 and c <= 6
		local step = 0
		if last ~= nil then
			step = if isPos then flat[c] - last[c] else Sampler.wrapDeg(flat[c] - last[c])
		end
		local limit = if isPos then DEAD_MAX_MOVE else DEAD_MAX_TURN
		actor.outVel[c] = math.clamp(step * inv, -limit, limit)
	end
	actor.outPrev = flat
end

-- The crossfade's source pose `t` seconds after the switch: the outgoing pose carried on at its velocity.
local function deadPose(from: { number }, vel: { number }, t: number): Pose
	local values = table.create(Sampler.CHANNELS, 0)
	for c = 1, Sampler.CHANNELS do
		values[c] = Sampler.extrapolate(from[c], vel[c], t, DEAD_HALF_LIFE)
	end
	return Sampler.unflatten(values)
end

-- Fidgets: one clip at a time, only over an idle, ramped in and out.
local function updateFidget(actor: Actor, pose: Pose, state: string, dt: number, now: number): Pose
	local idling = state == "" and actor.cur == actor.idleName
	local name = actor.fidget
	if name == nil then
		if idling and now >= actor.nextFidget then
			actor.fidget = NpcClips.FIDGETS[rng:NextInteger(1, #NpcClips.FIDGETS)]
			actor.fidgetT = 0
			actor.fidgetW = 0
		elseif not idling then
			-- The wait starts when the idle does, so nobody fidgets the moment they stop walking.
			actor.nextFidget = math.max(actor.nextFidget, now + FIDGET_MIN)
		end
		return pose
	end
	local clip = NpcClips.clips[name]
	actor.fidgetT += dt
	if idling then
		local remaining = clip.length - actor.fidgetT
		actor.fidgetW = math.clamp(math.min(actor.fidgetT / FIDGET_IN, remaining / FIDGET_OUT), 0, 1)
		if remaining <= 0 then
			actor.fidget = nil
		end
	else
		actor.fidgetW = Sampler.stepWeight(actor.fidgetW, 0, dt, FIDGET_CANCEL)
		if actor.fidgetW <= 0 then
			actor.fidget = nil
		end
	end
	if actor.fidget == nil then
		actor.nextFidget = now + rng:NextNumber(FIDGET_MIN, FIDGET_MAX)
		return pose
	end
	-- Not filled: a joint the fidget does not drive keeps the idle's own value.
	return Sampler.blend(pose, Sampler.sample(clip, actor.fidgetT), actor.fidgetW)
end

-- Head awareness: eases the look offsets toward the local player and returns whether to lean back.
local function updateLook(actor: Actor, state: string, dt: number): boolean
	local targetYaw, targetPitch = 0, 0
	local leaning = false
	local player = localPos
	if player ~= nil and (state == "" or state == "handsUp") then
		local rel = actor.root.CFrame:PointToObjectSpace(player)
		local flat = math.sqrt(rel.X * rel.X + rel.Z * rel.Z)
		local bearing = math.deg(math.atan2(-rel.X, -rel.Z)) -- left positive
		if flat <= LOOK_RANGE and flat > 0.5 and math.abs(bearing) <= LOOK_CONE then
			local looking = true
			if state == "" then
				if localArmed then
					leaning = true
				else
					actor.glanceLeft -= dt
					if actor.glanceLeft <= 0 then
						actor.glancing = not actor.glancing
						actor.glanceLeft = GLANCE_SECONDS
						if not actor.glancing then
							actor.glanceLeft = rng:NextNumber(GLANCE_AWAY_MIN, GLANCE_AWAY_MAX)
						end
					end
					looking = actor.glancing
				end
			end
			if looking then
				targetYaw = math.clamp(bearing, -LOOK_YAW_MAX, LOOK_YAW_MAX)
				local rise = localHeadY - (actor.root.Position.Y + 1.5)
				targetPitch = math.clamp(math.deg(math.atan2(rise, flat)), -LOOK_PITCH_MAX, LOOK_PITCH_MAX)
			end
		else
			actor.glancing = true
			actor.glanceLeft = GLANCE_SECONDS
		end
	end
	local k = 1 - math.exp(-dt / LOOK_TAU)
	actor.lookYaw += (targetYaw - actor.lookYaw) * k
	actor.lookPitch += (targetPitch - actor.lookPitch) * k
	actor.lean += ((if leaning then 1 else 0) - actor.lean) * k
	return leaning
end

-- Steering input and the idle head turn of a seated driver: returns the smoothed steer and the head yaw.
local function updateDrive(actor: Actor, dt: number, now: number): (number, number)
	local parent = actor.rig.Parent
	local car: BasePart? = nil
	if parent ~= nil and parent:IsA("Model") then
		car = parent.PrimaryPart
		if car == nil then
			local chassis = parent:FindFirstChild("Chassis")
			if chassis ~= nil and chassis:IsA("BasePart") then
				car = chassis
			end
		end
	end
	local target = 0
	local stopped = true
	if car ~= nil then
		target = math.clamp(car.AssemblyAngularVelocity.Y * 0.6, -1, 1)
		stopped = car.AssemblyLinearVelocity.Magnitude < 1
	end
	actor.steer += (target - actor.steer) * (1 - math.exp(-dt / STEER_TAU))

	if actor.headT < 0 then
		if stopped and now >= actor.headTurnAt then
			actor.headT = 0
			actor.headDir = if rng:NextNumber() < 0.5 then -HEAD_TURN_DEG else HEAD_TURN_DEG
		end
		return actor.steer, 0
	end
	actor.headT += dt
	local t = actor.headT
	local total = HEAD_TURN_EASE * 2 + HEAD_TURN_HOLD
	if t >= total then
		actor.headT = -1
		actor.headTurnAt = now + rng:NextNumber(HEAD_TURN_MIN, HEAD_TURN_MAX)
		return actor.steer, 0
	end
	local w = 1
	if t < HEAD_TURN_EASE then
		w = Sampler.ease("sine", t / HEAD_TURN_EASE)
	elseif t > HEAD_TURN_EASE + HEAD_TURN_HOLD then
		w = 1 - Sampler.ease("sine", (t - HEAD_TURN_EASE - HEAD_TURN_HOLD) / HEAD_TURN_EASE)
	end
	return actor.steer, actor.headDir * w
end

local function writePose(actor: Actor, pose: Pose)
	local poseAny = pose :: any
	for _, key in Rig6.KEYS do
		local angles = poseAny[key]
		local pos: Vector3? = nil
		if key == "root" and angles ~= nil then
			pos = angles.pos
			if actor.plantW > 0 then
				-- The tilt turns about the soles, not the middle of the torso.
				local offset = Lean.plant(angles.pitch or 0, angles.roll or 0) * actor.plantW
				pos = (pos or Vector3.zero) + offset
			end
		end
		actor.joints[key].Transform = Rig6.toTransform(key, angles, pos)
	end
end

-- Frame -------------------------------------------------------------------------------------------

-- Armed layer: the pistol hold while standing or walking (Chase already carries it) and the arm steadied
-- on the target for FIRE_HOLD seconds after each NpcShotAt change, with a recoil flick.
local function applyArmed(actor: Actor, pose: Pose, state: string, armed: boolean, long: boolean, dt: number): Pose
	local active = armed and state == ""
	local shotAt = numberAttr(actor.rig, "NpcShotAt")
	if shotAt ~= actor.shotSeen then
		actor.shotSeen = shotAt
		actor.recoil = RECOIL_DEG
	end
	local firing = active and shotAt > 0 and Workspace:GetServerTimeNow() - shotAt < FIRE_HOLD
	local ready = active and (long or not NpcClips.RUN_CLIPS[actor.cur])
	actor.armW = Sampler.stepWeight(actor.armW, if ready then 1 else 0, dt, READY_FADE)
	actor.shotW = Sampler.stepWeight(actor.shotW, if firing then 1 else 0, dt, if firing then FIRE_IN else FIRE_OUT)
	actor.recoil *= 0.5 ^ (dt / RECOIL_HALF_LIFE)
	if actor.armW > 0 then
		-- Walking, the pistol swings with the arm; standing, it is held forward.
		local walking = NpcClips.clips[actor.cur].stride ~= nil
		actor.swingW = Sampler.stepWeight(actor.swingW, if walking then 1 else 0, dt, READY_FADE)
		local held: Pose = { rightArm = READY_RIGHT }
		if long then
			local swing = if pose.rightArm ~= nil then pose.rightArm.pitch or 0 else 0
			held = { rightArm = { pitch = LONG_READY.pitch + LONG_BOB * swing, roll = LONG_READY.roll, yaw = 0 } }
		elseif pose.rightArm ~= nil and actor.swingW > 0 then
			local swung = { rightArm = Stance.swingArm(pose.rightArm) }
			held = Sampler.blend(held, swung, Sampler.ease("sine", actor.swingW))
		end
		pose = Sampler.overlay(pose, held, Sampler.ease("sine", actor.armW))
	end
	if actor.shotW > 0 then
		pose = Sampler.overlay(pose, { rightArm = FIRE_RIGHT }, Sampler.ease("sine", actor.shotW))
	end
	return pose
end

-- Hit stagger: restarts when HitAt changes. Returns the body and arm weights (0..1) of the additive pose.
local function updateStagger(actor: Actor, state: string, dt: number): (number, number)
	local hitAt = numberAttr(actor.rig, "HitAt")
	if hitAt ~= actor.hitSeen then
		actor.hitSeen = hitAt
		if not SEATED_STATES[state] and Workspace:GetServerTimeNow() - hitAt < HIT_SECONDS then
			actor.hitT = 0
		end
	end
	if actor.hitT < 0 then
		return 0, 0
	end
	local t = actor.hitT
	actor.hitT += dt
	if actor.hitT >= HIT_SECONDS then
		actor.hitT = -1
	end
	local body = if t < HIT_BODY_IN
		then Sampler.ease("sine", t / HIT_BODY_IN)
		else 1 - Sampler.ease("sine", (t - HIT_BODY_IN) / (HIT_SECONDS - HIT_BODY_IN))
	local arms = 1
	if t < HIT_ARMS_IN then
		arms = Sampler.ease("sine", t / HIT_ARMS_IN)
	elseif t > HIT_ARMS_HOLD then
		arms = 1 - Sampler.ease("sine", (t - HIT_ARMS_HOLD) / (HIT_SECONDS - HIT_ARMS_HOLD))
	end
	return body, arms
end

local function animate(actor: Actor, state: string, dt: number, now: number)
	actor.released = false -- the clips start afresh (cur is "" after a release)
	-- An anchored crowd figure has no velocity of its own: its controller writes the speed.
	local given: any = actor.rig:GetAttribute("NpcSpeed")
	local v = if type(given) == "number"
		then actor.root.CFrame.LookVector * given
		else actor.root.AssemblyLinearVelocity
	local speed = math.sqrt(v.X * v.X + v.Z * v.Z)

	-- Base layer.
	local armed = isArmed(actor.rig)
	local desired = chooseClip(actor, state, speed, armed)
	if desired ~= actor.cur then
		switchClip(actor, desired)
	end
	local clip = NpcClips.clips[actor.cur]
	local time: number
	if clip.stride ~= nil then
		actor.phase = Sampler.advancePhase(actor.phase, speed, dt, clip.stride)
		time = actor.phase * clip.length
	else
		actor.curTime += dt * actor.tempo
		time = actor.curTime
	end
	actor.fade = math.min(1, actor.fade + dt / FADE)
	actor.fadeT += dt
	local pose = Sampler.filled(Sampler.sample(clip, time))
	if actor.cur == actor.walkName then
		pose = scaleWalk(pose, actor.amp)
	end
	local deadFrom, deadVel = actor.deadFrom, actor.deadVel
	if deadFrom ~= nil and deadVel ~= nil then
		if actor.fade >= 1 then
			actor.deadFrom = nil
			actor.deadVel = nil
		else
			pose = Sampler.blend(deadPose(deadFrom, deadVel, actor.fadeT), pose, Sampler.ease("sine", actor.fade))
		end
	end
	trackOutput(actor, pose, dt)

	-- Fidget over an idle.
	pose = updateFidget(actor, pose, state, dt, now)

	-- Armed arms: low-ready, firing.
	local long = if armed then longGunOf(actor.rig) else nil
	pose = applyArmed(actor, pose, state, armed, long ~= nil, dt)

	-- Additive offsets: look, lean, tremble, steering, breathing.
	local leaning = updateLook(actor, state, dt)
	local neckPitch, neckYaw = actor.lookPitch, actor.lookYaw
	local armPitchR, armPitchL, armRollR, armRollL = 0, 0, 0, 0
	local rootPitch, rootRoll, rootY = 0, 0, 0
	if armed and state == "" then
		armPitchR += actor.recoil
	end
	local hitBody, hitArms = updateStagger(actor, state, dt)
	if hitBody > 0 then
		rootPitch += HIT_ROOT_PITCH * hitBody
		neckPitch += HIT_NECK_PITCH * hitBody
		armPitchR += HIT_ARM_PITCH * hitArms
		armPitchL += HIT_ARM_PITCH * hitArms
		armRollR += HIT_ARM_ROLL * hitArms
		armRollL += HIT_ARM_ROLL * hitArms
	end
	if leaning or actor.lean > 0.001 then
		rootPitch -= LEAN_BACK_DEG * actor.lean
	end
	-- Travel lean: only the stride clips (walks, jog, chase, flee) take it and stand planted on their feet.
	local striding = clip.stride ~= nil
	local localV = actor.root.CFrame:VectorToObjectSpace(Vector3.new(v.X, 0, v.Z))
	local leanPitch, leanRoll = Lean.target(-localV.Z, localV.X, if striding then 1 else 0)
	actor.travelPitch = Sampler.damp(actor.travelPitch, leanPitch, dt, Lean.TAU)
	actor.travelRoll = Sampler.damp(actor.travelRoll, leanRoll, dt, Lean.TAU)
	actor.plantW = Sampler.stepWeight(actor.plantW, if striding then 1 else 0, dt, FADE)
	rootPitch += actor.travelPitch
	rootRoll += actor.travelRoll
	if state == "cower" then
		local shake = 1.5 * math.sin(2 * math.pi * 9 * now + actor.seed)
		armPitchR += shake
		armPitchL += shake
		neckPitch += shake
	else
		rootY += BREATH_STUDS * math.sin(2 * math.pi * BREATH_HZ * now + actor.seed)
	end
	if state == "handsUp" then
		local shakePitch = 1.2 * math.sin(2 * math.pi * 8 * now + actor.seed)
		local shakeRoll = 0.8 * math.sin(2 * math.pi * 6.3 * now + actor.seed)
		armPitchR += shakePitch
		armPitchL += shakePitch
		armRollR += shakeRoll
		armRollL += shakeRoll
	elseif state == "drive" then
		local steer, headYaw = updateDrive(actor, dt, now)
		armPitchR += 10 * steer
		armPitchL -= 10 * steer
		neckYaw += 22 * steer + headYaw
		rootRoll -= 4 * steer
	end
	pose = Sampler.add(pose, {
		root = { pitch = rootPitch, roll = rootRoll, yaw = 0, pos = Vector3.new(0, rootY, 0) },
		neck = { pitch = neckPitch, roll = 0, yaw = neckYaw },
		rightArm = { pitch = armPitchR, roll = armRollR, yaw = 0 },
		leftArm = { pitch = armPitchL, roll = armRollL, yaw = 0 },
	})
	local hurt = Injury.read(actor.rig:GetAttribute("Broken"))
	if hurt ~= nil and not SEATED_STATES[state] then
		pose = Injury.walk(pose, hurt, actor.phase, speed, now)
		if hurt.crawl then
			actor.plantW = 0
		end
	end
	local bothHands = hurt == nil or not (hurt.rightArm or hurt.leftArm or hurt.crawl)
	if bothHands and long ~= nil and actor.armW > 0 and pose.rightArm ~= nil and pose.leftArm ~= nil then
		-- The left hand goes on the gun, wherever the right arm has it this frame.
		local arm = actor.joints.rightArm
		local gun = arm.C0 * Rig6.toTransform("rightArm", pose.rightArm) * arm.C1:Inverse() * Stance.npcGun(long.size)
		local support = Stance.supportArm(gun, long.size.Z, 0)
		pose = Sampler.overlay(pose, { leftArm = support }, Sampler.ease("sine", actor.armW))
	end
	writePose(actor, pose)
end

local function step(actor: Actor, now: number, dt: number)
	local stateValue: any = actor.rig:GetAttribute("NpcAnim")
	local state = if type(stateValue) == "string" then stateValue else ""
	if state == "slump" then
		releaseActor(actor) -- the server's slump C0 pose shows as it is
		return
	end
	if state == "drive" then
		actor.released = true
		return -- DriverController moves whoever is at the wheel
	end
	animate(actor, state, dt, now)
end

local function byDistance(a: Actor, b: Actor): boolean
	return a.dist < b.dist
end

local function readLocalPlayer()
	localPos = nil
	localArmed = false
	local char = Players.LocalPlayer.Character
	if char == nil then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	localPos = root.Position
	localHeadY = root.Position.Y + 1.5
	local head = char:FindFirstChild("Head")
	if head ~= nil and head:IsA("BasePart") then
		localHeadY = head.Position.Y
	end
	local tool = char:FindFirstChildOfClass("Tool")
	localArmed = tool ~= nil and tool:GetAttribute("WeaponId") ~= nil
end

local function onFrame(frameDt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local camPos = camera.CFrame.Position
	local now = os.clock() -- clock for the fidget and head-turn timers
	-- The engine's frame step (not an os.clock difference), so the clips advance with the frame.
	local dt = math.min(frameDt, MAX_DT)
	table.clear(candidates)
	for rig in rigs do
		local actor = actorFor(rig, now)
		if actor == nil then
			continue
		end
		local rootPos = actor.root.Position
		actor.dist = (rootPos - camPos).Magnitude
		local stateValue: any = rig:GetAttribute("NpcAnim")
		local seated = type(stateValue) == "string" and SEATED_STATES[stateValue] == true
		local skip = not rig:IsDescendantOf(Workspace)
			or actor.dist > RANGE
			or rig:GetAttribute("NpcDown") == true
			or actor.humanoid.Health <= 0
			or (actor.humanoid.PlatformStand and not seated)
		if skip then
			releaseActor(actor)
		else
			table.insert(candidates, actor)
		end
	end
	table.sort(candidates, byDistance)
	readLocalPlayer()
	for i, actor in candidates do
		if i > MAX_ANIMATED then
			releaseActor(actor)
		else
			if actor.dist > HALF_RATE and actor.owed == 0 then
				actor.owed = dt
				continue
			end
			local stepDt = math.min(dt + actor.owed, MAX_DT)
			actor.owed = 0
			-- One broken rig must not stop the others, or the next frame's poses.
			local ok, err = pcall(step, actor, now, stepDt)
			if not ok and not warned then
				warned = true
				warn(`[NpcAnimController] {actor.rig.Name}: {err}`)
			end
		end
	end
end

local function addRig(inst: Instance)
	if inst:IsA("Model") then
		rigs[inst] = true
	end
end

local function removeRig(inst: Instance)
	if inst:IsA("Model") then
		rigs[inst] = nil
		actors[inst] = nil
		retryAt[inst] = nil
	end
end

function NpcAnimController:Start()
	for _, inst in CollectionService:GetTagged(TAG) do
		addRig(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(addRig)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(removeRig)

	RunService.PreSimulation:Connect(onFrame)
end

return NpcAnimController
