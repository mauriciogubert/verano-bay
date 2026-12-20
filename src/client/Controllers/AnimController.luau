--!strict
-- AnimController (docs/plans/r6-animation.md): plays authored R6 keyframe clips on every nearby character
-- with our own clip player, written as Motor6D Transforms in RunService.PreSimulation (never C0/C1).
--   Base layer:  one clip chosen from the move state, horizontal speed, the air state and armed or not,
--                crossfaded over 0.18 s (0.1 s into Roll and Dive). Walk, Run and Crawl advance by distance.
--   Upper layer: arms, neck and root yaw. The aim pose is procedural so it tracks the barrel exactly; a
--                sprinting gunman uses the PistolSprint / RifleSprint hold clip unless he fired in the last 0.4 s.
--   Additive:    gun recoil (decays with a half-life of 0.06 s), breathing while Idle, and the Land dip.
--   Writing:     the Rig6 transform is blended with the default Animate script's own Transform by a master
--                weight (lastWritten / lastBase detection, base:Lerp(ours, weight)); at weight 0 the base is
--                put back once, so sitting, climbing and swimming stay with Animate.
-- Inputs: the local player reads LocalMove / LocalAimPitch / LocalShotAt (player attributes); other players are
-- read from their character's MoveState / AimPitch / FxShotAt. Models tagged "AnimDummy" (Studio only) read
-- their own attributes MoveState, AimPitch (radians), Armed ("pistol" | "rifle" | ""), Speed (studs/s) and
-- ShotAt (os.clock), so clips can be previewed on R6 dummies without playing.
-- R6 only: a character without the R6 joints is skipped.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Rig6 = require(ReplicatedStorage.Shared.Anim.Rig6)
local Clips = require(ReplicatedStorage.Shared.Anim.Clips)
local Sampler = require(ReplicatedStorage.Shared.Anim.Sampler)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

type Pose = Sampler.Pose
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
	phase: number, -- stride cycle phase 0..1, shared by Walk, Run and Crawl
	holdPhase: number,
	-- Upper layer.
	upperW: number,
	upperClass: string?, -- last armed class, kept while the upper layer fades out
	holdMix: number, -- 0 aim pose, 1 sprint hold clip
	tilt: number, -- eased TILT for the current state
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
}

local DOWNED_ATTR = "Downed"
local TAG = "AnimDummy"
local RANGE = 150 -- studs from the camera
local RETRY_SECONDS = 1 -- between rig searches for a character that lacks the joints
local MAX_DT = 0.1
local FADE = 0.18
local FAST_FADE = 0.1 -- into Roll and Dive
local UPPER_FADE = 0.12 -- raising the gun: quick
local UPPER_FADE_OUT = 0.22 -- lowering it (unequip, Roll): slower, so the arms do not snap
local MASTER_FADE = 0.18
local RECENT_SHOT_SECONDS = 0.4
local HARD_LAND_SPEED = 35 -- studs/s downward
local LAND_SECONDS = 0.25
local RECOIL_PER_DEG = 3
local RECOIL_HALF_LIFE = 0.06
local RECOIL_MAX = 30 -- degrees
local BREATH_DEG = 1.2
local BREATH_HZ = 0.3
local MAX_ROOT_YAW = 35 -- degrees
local RUN_STRIDE = 14
-- Rifle high port. The tool barrel runs along the arm (RightGrip C0 turns the handle -Z down the arm),
-- so arm angles alone cannot carry a rifle diagonally across the chest: the sprint hold also turns the
-- grip weld so the muzzle points up, left and forward (arm space; derived for the RifleSprint arm
-- angles, pitch 35 and roll -15).
local HIGH_PORT = CFrame.lookAt(Vector3.zero, Vector3.new(-0.56, 0.25, -0.79), Vector3.new(0, 0, -1))

local WEAPON_CLASS: { [string]: string } = { P9 = "pistol", STUN = "pistol", MX = "rifle", R12 = "rifle", K7 = "rifle" }
local INWARD: { [string]: number } = { pistol = 28, rifle = 38 } -- the left arm's swing toward the right hand
local LIFT: { [string]: number } = { pistol = 0, rifle = 6 }
local DUMMY_RECOIL: { [string]: number } = { pistol = 1.2, rifle = 0.7 }
-- How far the physics tilts the body (degrees, positive = pitched forward): arms are posed relative to it.
local TILT: { [string]: number } = { Slide = -70, Dive = 80, Prone = 90 }
-- The body reaches its tilt over time (MovementController's AlignOrientation), so the compensation eases too:
-- a state change would otherwise jump the aiming arms by up to 90 degrees in one frame.
local TILT_TAU = 0.08 -- seconds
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
		holdPhase = 0,
		upperW = 0,
		upperClass = nil,
		holdMix = 0,
		tilt = 0,
		gripWeld = nil,
		gripC0 = nil,
		lastShotAttr = if type(shotAttr) == "number" then shotAttr else 0,
		lastShot = -math.huge,
		recoil = 0,
		recoilAt = -math.huge,
		wasAir = false,
		fallSpeed = 0,
		landAt = -math.huge,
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
}

local function readInputs(actor: Actor, char: Model, root: BasePart): Inputs
	local stateValue: any
	local pitchValue: any
	local shotValue: any
	local class: string? = nil
	local weaponId: string? = nil
	local speed: number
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
	else
		if actor.owner == player then
			stateValue = player:GetAttribute("LocalMove")
			pitchValue = player:GetAttribute("LocalAimPitch")
			shotValue = player:GetAttribute("LocalShotAt")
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
		local v = root.AssemblyLinearVelocity
		speed = math.sqrt(v.X * v.X + v.Z * v.Z)
	end
	return {
		state = if type(stateValue) == "string" then stateValue else "Walk",
		speed = speed,
		aimPitch = if type(pitchValue) == "number" then math.clamp(pitchValue, -1.5, 1.5) else 0,
		class = class,
		weaponId = weaponId,
		shotAt = if type(shotValue) == "number" then shotValue else nil,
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

local function chooseClip(actor: Actor, inputs: Inputs, airborne: boolean): string
	local state, speed = inputs.state, inputs.speed
	if state == "Vault" then
		if actor.owner == player and player:GetAttribute("LocalVaultKind") == "mantle" then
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
		return "Air"
	elseif state == "Sprint" and speed >= 1 then
		return "Run"
	end
	return if speed < 1 then "Idle" else "Walk"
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

local function clampPitch(p: number): number
	return math.clamp(p, 0, 180)
end

-- The procedural aim pose: both arms at the barrel's pitch (relative to the physically tilted body), the left
-- arm swung inward to meet the right hand, the neck at half the aim pitch plus the base clip's own neck.
local function aimPose(class: string, aimDeg: number, tilt: number, baseNeck: number, rootYaw: number): Pose
	local pitch = 90 + aimDeg + tilt
	return {
		rightArm = { pitch = clampPitch(pitch), roll = 0 },
		leftArm = { pitch = clampPitch(pitch + LIFT[class]), roll = -INWARD[class] },
		neck = { pitch = baseNeck + aimDeg / 2 },
		root = { yaw = rootYaw },
	}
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
	if airborne then
		actor.fallSpeed = math.max(0, -root.AssemblyLinearVelocity.Y)
	elseif actor.wasAir then
		if actor.fallSpeed > HARD_LAND_SPEED and state ~= "Roll" then
			actor.landAt = now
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

	-- Upper layer.
	local class = inputs.class
	local upperTarget = if class ~= nil and state ~= "Roll" then 1 else 0
	local upperFade = if upperTarget > actor.upperW then UPPER_FADE else UPPER_FADE_OUT
	actor.upperW = Sampler.stepWeight(actor.upperW, upperTarget, dt, upperFade)
	actor.tilt += ((TILT[state] or 0) - actor.tilt) * (1 - math.exp(-dt / TILT_TAU))
	if class ~= nil then
		actor.upperClass = class
	elseif actor.upperW <= 0 then
		actor.upperClass = nil
	end
	local upperClass = class or actor.upperClass
	local holdTarget = if class ~= nil and state == "Sprint" and not recentShot then 1 else 0
	actor.holdMix = Sampler.stepWeight(actor.holdMix, holdTarget, dt, UPPER_FADE)
	if upperClass ~= nil and actor.upperW > 0 then
		local baseNeck = if pose.neck ~= nil then (pose.neck.pitch or 0) else 0
		local rootYaw = rootYawFor(actor, inputs, root)
		local upper = aimPose(upperClass, math.deg(inputs.aimPitch), actor.tilt, baseNeck, rootYaw)
		if actor.holdMix > 0 then
			local holdName = if upperClass == "rifle" then "RifleSprint" else "PistolSprint"
			local hold = Sampler.sample(Clips[holdName], Sampler.phaseTime(Clips[holdName], actor.holdPhase))
			upper.rightArm = Sampler.blend({ rightArm = upper.rightArm }, hold, actor.holdMix).rightArm
			upper.leftArm = Sampler.blend({ leftArm = upper.leftArm }, hold, actor.holdMix).leftArm
		end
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

	-- Additive layer: recoil, Idle breathing, the hard-landing dip.
	local recoilDeg = if actor.upperW > 0 then recoilNow(actor, now) * actor.upperW else 0
	if recoilDeg > 0.01 then
		pose = Sampler.add(pose, { rightArm = { pitch = recoilDeg }, leftArm = { pitch = recoilDeg } })
	end
	local idleWeight = 0
	if actor.cur == "Idle" then
		idleWeight = actor.fade
	elseif actor.prev == "Idle" then
		idleWeight = 1 - actor.fade
	end
	if idleWeight > 0 then
		local breath = BREATH_DEG * math.sin(2 * math.pi * BREATH_HZ * now) * idleWeight
		pose = Sampler.add(pose, { root = { pitch = breath } })
	end
	local sinceLand = now - actor.landAt
	if sinceLand < LAND_SECONDS and (actor.cur == "Idle" or actor.cur == "Walk" or actor.cur == "Run") then
		pose = Sampler.add(pose, Sampler.sample(Clips.Land, sinceLand))
	end

	local gripMix = if actor.upperClass == "rifle" then actor.holdMix * actor.upperW else 0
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
