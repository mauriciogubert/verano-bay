--!strict
-- AnimController (docs/plans/r6-animation.md, docs/plans/reference-video-2.md section 1): plays authored R6
-- keyframe clips on every nearby character with our own clip player, written as Motor6D Transforms in
-- RunService.PreSimulation (never C0/C1; the one exception is the held gun's RightGrip weld, see writeGrip).
--   Base layer:  one clip chosen from the move state, horizontal speed, the direction of travel in the body's
--                frame (the local player: the frame the body is turning to, LocalFaceYaw) and the air state,
--                crossfaded with per-clip times (FADE_IN / FADE_OUT) and a smoothstep weight. A switch between
--                two stride cycles blends them live at the shared phase; any other switch is a dead blend: the
--                outgoing pose carries on at its last velocity (decaying) while the new clip fades in, so no
--                limb stops dead on the switch frame.
--                Walk, Run, WalkBack, RunBack, Strafe* and CrouchWalk advance by distance. A jump plays AirUp
--                from takeoff, then AirDown; stepping off a ledge plays Fall. WallRun and Sidestep have mirrored
--                clips for the wall side and the step side. A dive that lands on its feet plays DiveRecover; a
--                dive that flops lies face-up (ProneBack) and sits up with GetUpBack once the root stands.
--   Upper layer: the weapon class hold (shared/Anim/Stance.luau; the class is Config/Weapons def.class of the
--                held Tool's WeaponId). Empty hands have no hold: the clip's own arms show. Each class has a
--                low hold, optional sprint and jump holds, an aim pose (aim or hip fire) and its one-shots
--                (draw, shotgun pump, grenade throw), blended with eased weights; a torso twist is added to the
--                root yaw and the neck counter-turns it. Dive, ledge grab and sidestep hand the arms back to
--                the clip. The barrel direction is set by turning the RightGrip weld (Stance.GRIP).
--   Additive:    gun recoil (a 0.025 s rise, then a half-life of 0.035 s), then the "life" layer, eased in and
--                out as a whole: turn lean, head lead, sprint acceleration lean, skid stop, winded breathing
--                after a long sprint, fast-fall lean, armed sway and step bob, and with a gun up the idle weight
--                shift and look-around (an empty-handed idle stands still).
--   Travel lean: the body tips toward where it is going (forward, back or sideways; shared/Anim/Lean.luau),
--                and on the ground the tilt turns about the feet, so the whole figure leans like a plank.
--   Writing:     the Rig6 transform is blended with the default Animate script's own Transform by a master
--                weight (lastWritten / lastBase detection, base:Lerp(ours, weight)); at weight 0 the base is
--                put back once, so sitting, climbing and swimming stay with Animate.
-- Inputs: the local player reads LocalMove / LocalVaultKind / LocalAimPitch / LocalShotAt / Aiming /
-- LocalWallSide / LocalStepSide / LocalThrowAt / LocalPumpAt / LocalFaceYaw (player attributes). Other players
-- are read from their character's MoveState / VaultKind / AimPitch / FxShotAt / ThrowAt (server time); their
-- wall side comes from rays to each side and their step side from the velocity. Models tagged "AnimDummy"
-- (Studio only) read their own attributes MoveState, VaultKind, AimPitch (radians), Armed (a class name:
-- "pistol", "revolver", "rifle", "sniper", "shotgun", "grenade", or "" for none), Speed (studs/s), ShotAt and
-- ThrowAt (os.clock), WallSide and StepSide (-1 / 1), so clips can be previewed on R6 dummies without playing.
-- Two more are optional: MoveAngle (degrees, 0 = forward, 90 = to its right) is the direction it counts as
-- travelling, and Phase (0..1) freezes the stride cycle there.
-- R6 only: a character without the R6 joints is skipped.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AimState = require(ReplicatedStorage.Shared.Util.AimState)
local Injury = require(ReplicatedStorage.Shared.Anim.Injury)
local Rig6 = require(ReplicatedStorage.Shared.Anim.Rig6)
local Clips = require(ReplicatedStorage.Shared.Anim.Clips)
local Lean = require(ReplicatedStorage.Shared.Anim.Lean)
local Sampler = require(ReplicatedStorage.Shared.Anim.Sampler)
local Stance = require(ReplicatedStorage.Shared.Anim.Stance)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local PeopleSound = require(script.Parent.PeopleSoundController)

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
	weight: number, -- master weight against the default Animate pose
	-- Move state.
	stateName: string,
	prevState: string, -- the move state before the current one
	stateAt: number, -- when the current move state began
	wallSide: number, -- 1 wall on the right, -1 on the left (kept from the last wall run)
	wallCheckAt: number, -- next time the side rays may run (other players)
	stepSide: number, -- the current sidestep's side, 0 until known
	proneLaid: boolean, -- this Prone has lain face-up (so an upright root afterwards is the get-up)
	standUpAt: number?, -- when this Prone's root stood up (GetUpBack plays), nil while lying
	lowY: number?, -- root height in the last lying (Prone, Dive) frame
	getUpPitch: number, -- root pitch carried over from a lying body the Humanoid stood up in one step
	getUpAt: number,
	-- Base layer.
	cur: string,
	curTime: number,
	prev: string?,
	prevTime: number,
	fade: number, -- linear weight of `cur` while `prev` fades out (used through Sampler.smooth)
	fadeT: number, -- seconds into the current crossfade
	outPrev: { number }?, -- last frame's base pose, flattened (Sampler.flatten)
	outVel: { number }, -- its velocity per channel (degrees or studs per second)
	deadFrom: { number }?, -- the dead blend's source: the base pose on the switch frame, nil for a synced blend
	deadVel: { number }?, -- and its velocity then
	fadeDur: number,
	phase: number, -- stride cycle phase 0..1, shared by Walk, Run, WalkBack, RunBack, Strafe* and CrouchWalk
	dirClass: string, -- "forward" | "back" | "left" | "right": direction of travel in the body's frame
	holdPhase: number,
	-- Upper layer.
	upperW: number,
	upperClass: string?, -- last stance class (a Stance class or "unarmed"), kept while the layer fades out
	classPrev: string?, -- the class the arms are crossfading away from
	classFade: number, -- weight of `upperClass` while `classPrev` fades out
	heldClass: string, -- the class in the hands this frame (a change plays the draw)
	drawAt: number, -- when the held class came out (the draw one-shot)
	holdMix: number, -- weight of the sprint hold (0 low hold)
	swingMix: number, -- how far a handgun swings with the walk and run instead of staying in its low hold
	airMix: number, -- weight of the jump hold
	aimMix: number, -- weight of the aim pose, over the other holds
	barrelMix: number, -- how far the gun follows the barrel: as aimMix, but a long gun's draw does not raise it
	hipFire: boolean, -- the aim pose was raised by the hip-fire window alone (no aim held)
	rootYawOff: number, -- eased yaw of a slide or dive against the camera (degrees)
	clipRightW: number, -- how far the arms are handed back to the base clip (dive, ledge grab)
	diveReach: boolean, -- a dive's arms are still handed over: a long gun keeps its straight reach through the landing
	clipLeftW: number,
	twist: number, -- eased torso twist (degrees, positive = turned left)
	lookYawW: number, -- eased yaw of the head against the body (degrees, positive = left)
	camPitch: number, -- eased camera look pitch (degrees, up positive): an unarmed local head follows it
	tilt: number, -- eased TILT for the current state
	armLift: number, -- eased forward pitch of the body in the upright clips: the held arms are raised by it
	grenadeLean: number, -- eased forward pitch of the torso while holding a grenade
	gripWeld: Weld?, -- the RightGrip weld whose C0 the hold turns
	gripC0: CFrame?, -- its C0 as the engine made it
	-- Shots and air.
	lastShotAttr: number,
	lastShot: number,
	recoil: number, -- degrees the kick rises to, RECOIL_ONSET after recoilAt
	recoilFrom: number, -- degrees at recoilAt (what was left of the last kick)
	recoilAt: number,
	wasAir: boolean,
	landAt: number, -- when it last touched down
	landHit: number, -- 0..1, how hard
	fallSpeed: number, -- studs/s downward in the last airborne frame
	airAt: number, -- when the actor last left the ground
	airJumped: boolean, -- this air time began with a jump
	jumpAt: number,
	-- Life layer.
	phaseOffset: number, -- per-actor offset so players do not breathe or sway in unison
	lifeW: number, -- weight of the whole life layer (eases in and out with the clips that take it)
	lastYaw: number?, -- root yaw (degrees) last frame
	lastSpeed: number?,
	speedF: number, -- filtered speed: the acceleration lean differentiates this, not the noisy raw speed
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
local FADE = 0.14 -- base crossfade when neither clip has its own time
-- Crossfade times (seconds) into and out of a clip; a switch takes the shorter of the two that apply.
local FADE_IN: { [string]: number } = {
	Walk = 0.3, -- the walk reaches full swing in 0.3 s
	Run = 0.15,
	RunBack = 0.15,
	AirUp = 0.14,
	AirDown = 0.12, -- AirUp ends on its first key
	Fall = 0.3, -- off a ledge the arms sweep up
	Crouch = 0.08, -- near a cut
	CrouchWalk = 0.08,
	Roll = 0.06, -- the arms flare at once
	DiveStart = 0.1,
	DiveRecover = 0.03, -- its first key stands in for the physical tilt that was just removed
	ProneBack = 0.12,
	GetUpBack = 0, -- its first key is the lying pose
	Slide = 0.15,
	Mantle = 0.08,
	WallRunRight = 0.12, -- the pose is set 0.25 s after the takeoff
	WallRunLeft = 0.12,
	SidestepRight = 0.06,
	SidestepLeft = 0.06,
}
local FADE_OUT: { [string]: number } = {
	Walk = 0.3, -- back to hanging in 0.3 s
	Run = 0.2, -- the arms hang 0.2 s after the last full swing
	RunBack = 0.25,
	WalkBack = 0.3, -- back to hanging in 0.3 s, as Walk
	Crouch = 0.15, -- standing up from a crouch: half done 0.1 s in, upright by 0.2 s (r5a 108.02-108.22)
	CrouchWalk = 0.15,
	Roll = 0.28, -- the roll's end crouch holds, then rises into the run (fadeFor lets it win over FADE_IN)
	DiveRecover = 0.1,
	GetUpBack = 0.12,
	Slide = 0.08, -- snaps straight back to the run
	Mantle = 0.15, -- a move key held runs straight off the top
	WallRunRight = 0.15,
	WallRunLeft = 0.15,
	SidestepRight = 0.1,
	SidestepLeft = 0.1,
}
-- Dead blend: the outgoing pose keeps moving at its last velocity, which halves every DEAD_HALF_LIFE seconds.
local DEAD_HALF_LIFE = 0.03
local DEAD_MAX_TURN = 720 -- degrees/s: the measured velocity is clamped to this (angle channels)
local DEAD_MAX_MOVE = 8 -- studs/s (root position channels)
local WALK_START_PHASE = 0.54 -- a walk from standing starts just past the right arm's forward peak
local DIVE_RECOVER_SECONDS = 0.35 -- after a dive lands on its feet, DiveRecover plays while airborne this long
local DIVE_ROLL_START = 0.12 -- Dive -> Roll starts the roll this far in: its spin (about 81) matches the plank
local DIVE_ROLL_FADE = 0.03
local GETUP_SECONDS = 0.3 -- a lying body stood up by the Humanoid in one step is eased upright over this
local UPPER_FADE = 0.12 -- raising the gun: quick
local CLASS_SWING_FADE = 0.2 -- a handgun going from its standing hold into the walk's swing and back
local UPPER_FADE_OUT = 0.22 -- lowering it (unequip): slower, so the arms do not snap
local LONG_DRAW_DROP = 0.35 -- a long gun's drop from the draw's shoulder to its carry (r5d 393.02-393.42)
local ROLL_UPPER_FADE = 0.08 -- a roll hands the arms to its flare at once
local CLIP_ARM_FADE = 0.1 -- handing the arms to the clip (dive, ledge grab) and back
local DIVE_ARM_OUT = 0.2 -- slower out of a dive: the arms come down from overhead while the body rights itself
local DRAW_IN = 0.05 -- the draw one-shot eases in from the hold over its first DRAW_IN seconds
local DRAW_OUT = 0.1 -- and fades into the hold over its last DRAW_OUT seconds
local THROW_IN = 0.08 -- the throw one-shot fades in this fast (other players start it at the release)
local MASTER_FADE = 0.18
local UP = Vector3.yAxis
local HEAD_YAW, HEAD_PITCH = 78, 62 -- degrees the head can turn
local HEAD_TAU = 0.05
local RECENT_SHOT_SECONDS = 0.4
local FALL_DELAY = 0.12 -- seconds off the ground with no jump before the Fall pose (steps and slopes do not)
local JUMP_RISE = 10 -- studs/s upward within FALL_DELAY of leaving the ground: counts as a jump
local DIVE_START_SECONDS = 0.2
local SKID_SECONDS = 0.32
local SKID_RISE = 0.15 -- share of SKID_SECONDS the skid lean takes to arrive (no one-frame jump)
local SKID_FAST = 10 -- studs/s: faster than this counts as running
local SKID_STOP = 1.5 -- studs/s: slower than this is stopped
local SKID_WINDOW = 0.3 -- the fast-to-stopped drop must happen within this
-- studs/s: with no move input, slower than this is already a stop (the Humanoid brakes its last studs/s over
-- ~0.25 s, and a distance-driven cycle would freeze mid-swing; r5a_040 48.62 -> 48.82)
local STOP_SPEED = 10
local WINDED_SPRINT = 3 -- seconds of Run that leave the actor winded
local WINDED_SECONDS = 4
local WINDED_FADE = 1.5
local WINDED_RAMP = 0.25
local LIFE_TAU = 0.06 -- seconds: the life layer eases in and out with the clips that take it
local SPEED_TAU = 0.04 -- seconds: filter on the speed the acceleration lean differentiates
local DIR_FORWARD = 55 -- degrees off straight ahead that still counts as forward
local DIR_BACK = 125 -- degrees off straight ahead from which it counts as backward
local DIR_HYSTERESIS = 10
local MIN_DT = 1 / 240 -- floor for divisions by dt
local RECOIL_PER_DEG = 1.5 -- arm kick per degree of the gun's recoilDeg: about 2 degrees, barely visible
local RECOIL_ONSET = 0.025 -- seconds the kick takes to arrive (smoothstep), so it never lands in one frame
local RECOIL_HALF_LIFE = 0.035
local RECOIL_MAX = 16 -- degrees
local FALL_LEAN_SPEED = 60 -- studs/s downward: a faster fall pitches the body forward (a jump lands at 53)
local FALL_LEAN_MAX = 12 -- degrees of root pitch
local FALL_LEAN_RANGE = 30 -- studs/s above FALL_LEAN_SPEED that reach the full lean
local FALL_LEAN_TAU = 0.15
local MAX_CAM_PITCH = 80 -- degrees
local MAX_ROOT_YAW = 35 -- degrees
local ROOT_YAW_TAU = 0.06 -- seconds: the slide and dive yaw against the camera eases in and out
local WALL_RAY = 3.5 -- studs to each side of the root: other players' wall side (the body runs 2.4 off the wall)
local WALL_CHECK_SECONDS = 0.1
local PUMP_DELAY = 0.15 -- seconds after a shotgun shot the pump starts (other players, from the shot)
local REST: Angles = { pitch = Stance.REST.pitch, roll = Stance.REST.roll }
-- The sprint hold clips keep the run's step rate.
local RUN_STRIDE: number = Clips.Run.stride or 13

-- How far the physics tilts the body (degrees, positive = pitched forward): arms are posed relative to it.
-- These match MovementController's AlignOrientation tilt (Slide and Prone lie face-up, Dive face-down).
local TILT: { [string]: number } = { Slide = -80, Dive = 80, Prone = -90 }
-- The base clips the life layer runs over (it skips Slide, Dive, Prone, Roll, Vault, Mantle, ...).
local LIFE_CLIPS: { [string]: boolean } = {
	Idle = true,
	Walk = true,
	Run = true,
	WalkBack = true,
	RunBack = true,
	StrafeRight = true,
	StrafeLeft = true,
	AirUp = true,
	AirDown = true,
	Fall = true,
}
-- The stride cycles: a switch between two of them blends both live at the shared phase.
local CYCLE_CLIPS: { [string]: boolean } = {
	Walk = true,
	Run = true,
	WalkBack = true,
	RunBack = true,
	StrafeRight = true,
	StrafeLeft = true,
}
-- How much of the travel lean each base clip takes (a clip left out takes none).
local LEAN_SCALE: { [string]: number } = {
	Walk = 1,
	Run = 1,
	WalkBack = 1,
	RunBack = 1,
	StrafeRight = 1,
	StrafeLeft = 1,
	AirUp = 1,
	AirDown = 1,
	Fall = 1,
	CrouchWalk = 0.5,
}
-- The clips whose forward pitch the held arms follow (as well as every LEAN_SCALE clip).
local LIFT_CLIPS: { [string]: boolean } = { Idle = true, Crouch = true }
-- The clips that stand on their feet: their root tilt pivots at the soles. The air clips pivot there too, so
-- takeoff and landing do not move the pivot (the torso would surge).
local PLANT_CLIPS: { [string]: boolean } = {
	Idle = true,
	Walk = true,
	Run = true,
	WalkBack = true,
	RunBack = true,
	StrafeRight = true,
	StrafeLeft = true,
	AirUp = true,
	AirDown = true,
	Fall = true,
}
-- While a planted clip fades into one that is not, its pivot shift uses the pitch clamped to this (degrees):
-- a roll or crouch pitch would otherwise throw the body forward and down for the length of the fade.
local PLANT_FADE_CAP = 20
local LAND_FADE = 0.3 -- seconds from the air into standing, walking or running
-- Touchdown: the body sinks and tips forward a little and comes back up, the more the harder it hit.
local LAND_SECONDS = 0.32
local LAND_RISE = 0.3 -- share of it going down
local LAND_SOFT, LAND_HARD = 15, 75 -- studs/s of fall: nothing below the first, all of it from the second
local LAND_DIP, LAND_TIP = 0.28, 9 -- studs, degrees
local AIR_CLIPS: { [string]: boolean } = { AirUp = true, AirDown = true, Fall = true }
local SIDESTEP_CLIPS: { [string]: boolean } = { SidestepRight = true, SidestepLeft = true }
local LEAN_NECK = 1 -- the neck gives back this share of the lean, so the head keeps looking ahead
local LEAN_OUT_TAU = 0.05 -- seconds: how fast the lean leaves a clip that takes none
-- States whose clip owns the torso: no stance twist.
local OWN_STATES: { [string]: boolean } = { Slide = true, Dive = true, Prone = true, Vault = true, WallRun = true }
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
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude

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
		weight = 0,
		stateName = "",
		prevState = "",
		stateAt = now,
		wallSide = 1,
		wallCheckAt = -math.huge,
		stepSide = 0,
		proneLaid = false,
		standUpAt = nil,
		lowY = nil,
		getUpPitch = 0,
		getUpAt = -math.huge,
		cur = "Idle",
		curTime = 0,
		prev = nil,
		prevTime = 0,
		fade = 1,
		fadeT = 0,
		outPrev = nil,
		outVel = table.create(Sampler.CHANNELS, 0),
		deadFrom = nil,
		deadVel = nil,
		fadeDur = FADE,
		phase = 0,
		dirClass = "forward",
		holdPhase = 0,
		upperW = 0,
		upperClass = nil,
		classPrev = nil,
		classFade = 1,
		heldClass = "unarmed",
		drawAt = -math.huge,
		holdMix = 0,
		swingMix = 0,
		airMix = 0,
		aimMix = 0,
		barrelMix = 0,
		hipFire = false,
		rootYawOff = 0,
		clipRightW = 0,
		diveReach = false,
		clipLeftW = 0,
		twist = 0,
		lookYawW = 0,
		camPitch = 0,
		tilt = 0,
		armLift = 0,
		grenadeLean = 0,
		gripWeld = nil,
		gripC0 = nil,
		lastShotAttr = if type(shotAttr) == "number" then shotAttr else 0,
		lastShot = -math.huge,
		recoil = 0,
		recoilFrom = 0,
		recoilAt = -math.huge,
		wasAir = false,
		landAt = -math.huge,
		landHit = 0,
		fallSpeed = 0,
		airAt = -math.huge,
		airJumped = false,
		jumpAt = -math.huge,
		phaseOffset = math.random() * 6.28,
		lifeW = 0,
		lastYaw = nil,
		lastSpeed = nil,
		speedF = 0,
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

-- Points the held gun's barrel along `dir` (torso space) by `mix` (0 leaves the engine grip as it is). The engine
-- RightGrip runs the barrel down the arm line; the weld's C0 is in the arm's frame, so the torso direction is
-- carried into the arm's frame through the shoulder as it stands this frame (C0 * Transform * C1:Inverse()).
-- Runs after writePose, so the shoulder's Transform is this frame's. `flip` cocks the engine grip's
-- muzzle up about the grip point (degrees: the pistol draw's wrist flick). `shoulder` then moves the whole gun
-- in arm space (an aimed or carried long gun rides on top of the arm, butt at the shoulder).
-- ASSUMPTION: the flip's sign (positive raises the muzzle with the arm forward) is unverified in Studio.
-- `up` is torso space too. `left`: the right arm is broken, so the gun sits mirrored in the left hand; the weld stays on
-- the right arm and its C0 bridges the two.
local function writeGrip(
	actor: Actor,
	char: Model,
	dir: Vector3?,
	up: Vector3,
	mix: number,
	shoulder: Vector3?,
	flip: number,
	left: boolean
)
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
	local function armIn(key: string): CFrame
		local joint = actor.joints[key]
		return joint.C0 * joint.Transform * joint.C1:Inverse()
	end
	local holding = armIn(if left then "leftArm" else "rightArm")
	if left then
		c0 = CFrame.new(-c0.X, c0.Y, c0.Z) * c0.Rotation
		if shoulder ~= nil then
			shoulder = Vector3.new(-shoulder.X, shoulder.Y, shoulder.Z)
		end
	end
	local base = if flip > 0.1 then CFrame.new(c0.Position) * CFrame.Angles(math.rad(flip), 0, 0) * c0.Rotation else c0
	local grip = base
	if dir ~= nil and mix > 0.001 then
		local look = holding:VectorToObjectSpace(dir)
		local top = holding:VectorToObjectSpace(up)
		grip = base:Lerp(CFrame.new(c0.Position) * CFrame.lookAt(Vector3.zero, look, top), math.min(mix, 1))
	end
	if shoulder ~= nil then
		grip = CFrame.new(shoulder) * grip
	end
	if left then
		grip = armIn("rightArm"):Inverse() * holding * grip
	end
	weld.C0 = grip
end

-- Inputs -------------------------------------------------------------------------------------------

type Inputs = {
	state: string,
	speed: number,
	braking: boolean, -- local player: no move input (Humanoid.MoveDirection ~ 0); false for everyone else
	aimPitch: number, -- radians
	class: string?, -- the held weapon's Stance class, nil for none
	weaponId: string?,
	shotAt: number?,
	localVel: Vector3, -- horizontal velocity in the root's frame (forward is -Z, right is +X)
	-- The same velocity in the frame the direction class is judged in: for the local player the yaw the body is
	-- turning to (LocalFaceYaw), so a body still turning does not flip Walk -> Strafe -> Walk; else the root's.
	dirVel: Vector3,
	vertical: number, -- the root's vertical velocity
	yawDeg: number, -- the root's yaw, degrees (positive = turned left)
	aiming: boolean, -- the local player's "Aiming" attribute (false for everyone else)
	lookYawDeg: number?, -- world yaw the player looks along, degrees, nil when unknown
	mantle: boolean, -- a Vault that climbs a ledge
	wallSide: number?, -- known wall side (local player, dummy), nil to cast for it
	stepSide: number?, -- known sidestep side (local player, dummy), nil to read the velocity
	throwT: number?, -- seconds into the grenade throw clip, nil for none
	throwStart: number, -- the clip time this actor's throw is first seen at (other players: the release)
	pumpT: number?, -- seconds into the shotgun pump (local player only; others are timed from the shot)
}

local function numberOf(value: any): number?
	return if type(value) == "number" then value else nil
end

local function sideOf(value: any): number?
	local n = numberOf(value)
	if n == nil or n == 0 then
		return nil
	end
	return if n > 0 then 1 else -1
end

local function readInputs(actor: Actor, char: Model, root: BasePart, now: number): Inputs
	local stateValue: any
	local pitchValue: any
	local shotValue: any
	local class: string? = nil
	local weaponId: string? = nil
	local speed: number
	local localVel = Vector3.new(0, 0, -1) -- AnimDummy models count as moving forward
	local aiming = false
	local mantle = char:GetAttribute("VaultKind") == "mantle"
	local wallSide: number? = nil
	local stepSide: number? = nil
	local throwT: number? = nil
	local throwStart = 0
	local pumpT: number? = nil
	local faceYaw: number? = nil
	local braking = false
	local lookYawDeg: number? = nil
	local v = root.AssemblyLinearVelocity
	if actor.dummy then
		stateValue = char:GetAttribute("MoveState")
		pitchValue = char:GetAttribute("AimPitch")
		shotValue = char:GetAttribute("ShotAt")
		local armed: any = char:GetAttribute("Armed")
		if type(armed) == "string" and Stance.isClass(armed) then
			class = armed
		end
		local s = numberOf(char:GetAttribute("Speed"))
		speed = s or 0
		local angle = numberOf(char:GetAttribute("MoveAngle"))
		local heading = if angle ~= nil then math.rad(angle) else 0
		localVel = Vector3.new(math.sin(heading), 0, -math.cos(heading)) * math.max(speed, 1)
		wallSide = sideOf(char:GetAttribute("WallSide"))
		stepSide = sideOf(char:GetAttribute("StepSide"))
		local thrown = numberOf(char:GetAttribute("ThrowAt"))
		throwT = if thrown ~= nil then now - thrown else nil
	else
		if actor.owner == player then
			stateValue = player:GetAttribute("LocalMove")
			mantle = player:GetAttribute("LocalVaultKind") == "mantle"
			pitchValue = player:GetAttribute("LocalAimPitch")
			shotValue = player:GetAttribute("LocalShotAt")
			aiming = player:GetAttribute("Aiming") == true or player:GetAttribute("LocalReady") == true
			wallSide = sideOf(player:GetAttribute("LocalWallSide"))
			stepSide = sideOf(player:GetAttribute("LocalStepSide"))
			local thrown = numberOf(player:GetAttribute("LocalThrowAt"))
			throwT = if thrown ~= nil then now - thrown else nil
			local pumped = numberOf(player:GetAttribute("LocalPumpAt"))
			pumpT = if pumped ~= nil then now - pumped else nil
			faceYaw = numberOf(player:GetAttribute("LocalFaceYaw"))
			braking = actor.humanoid.MoveDirection.Magnitude < 0.05
			local camera = Workspace.CurrentCamera
			if camera ~= nil then
				local look = camera.CFrame.LookVector
				lookYawDeg = math.deg(math.atan2(-look.X, -look.Z))
			end
		else
			stateValue = char:GetAttribute("MoveState")
			pitchValue = char:GetAttribute("AimPitch")
			shotValue = char:GetAttribute("FxShotAt")
			local looking = numberOf(char:GetAttribute("LookYaw"))
			lookYawDeg = if looking ~= nil then math.deg(looking) else nil
			-- ThrowAt is the server's time of the release: the clip starts there, at the release.
			local thrown = numberOf(char:GetAttribute("ThrowAt"))
			if thrown ~= nil then
				throwStart = Stance.THROW_RELEASE
				throwT = Workspace:GetServerTimeNow() - thrown + throwStart
			end
		end
		local tool = char:FindFirstChildOfClass("Tool")
		local id = if tool ~= nil then tool:GetAttribute("WeaponId") else nil
		if type(id) == "string" then
			class = Stance.classFor(id)
			weaponId = id
		end
		speed = math.sqrt(v.X * v.X + v.Z * v.Z)
		localVel = root.CFrame:VectorToObjectSpace(Vector3.new(v.X, 0, v.Z))
	end
	local _, yaw = root.CFrame:ToOrientation()
	local dirVel = localVel
	if faceYaw ~= nil then
		dirVel = CFrame.Angles(0, faceYaw, 0):VectorToObjectSpace(Vector3.new(v.X, 0, v.Z))
	end
	return {
		state = if type(stateValue) == "string" then stateValue else "Walk",
		speed = speed,
		braking = braking,
		aimPitch = if type(pitchValue) == "number" then math.clamp(pitchValue, -1.5, 1.5) else 0,
		class = class,
		weaponId = weaponId,
		shotAt = numberOf(shotValue),
		localVel = localVel,
		dirVel = dirVel,
		vertical = v.Y,
		yawDeg = math.deg(yaw),
		aiming = aiming,
		lookYawDeg = lookYawDeg,
		mantle = mantle,
		wallSide = wallSide,
		stepSide = stepSide,
		throwT = throwT,
		throwStart = throwStart,
		pumpT = pumpT,
	}
end

-- The held weapon's def, or the first weapon of the class in the shop order (dummies hold no Tool).
local function heldDef(inputs: Inputs): Weapons.WeaponDef?
	local id = inputs.weaponId
	if id == nil and inputs.class ~= nil then
		for _, candidate in Weapons.order do
			local def = Weapons.list[candidate]
			if def ~= nil and def.class == inputs.class then
				id = candidate
				break
			end
		end
	end
	return if id ~= nil then Weapons.list[id] else nil
end

local function recoilKick(inputs: Inputs): number
	local def = heldDef(inputs)
	return if def ~= nil then def.recoilDeg else 1
end

-- The arm kick now: it rises from what was left (recoilFrom) to its peak over RECOIL_ONSET, then decays.
local function recoilNow(actor: Actor, now: number): number
	if actor.recoil <= 0 then
		return 0
	end
	local age = now - actor.recoilAt
	local rise = actor.recoilFrom + (actor.recoil - actor.recoilFrom) * Sampler.smooth(age / RECOIL_ONSET)
	return rise * 0.5 ^ (math.max(0, age - RECOIL_ONSET) / RECOIL_HALF_LIFE)
end

-- The wall side during a wall run: known for the local player and dummies, else a ray WALL_RAY studs to each
-- side of the root at most every WALL_CHECK_SECONDS (both hit: the nearer wall). Keeps the last side on a miss.
local function updateWallSide(actor: Actor, char: Model, root: BasePart, inputs: Inputs, now: number)
	local known = inputs.wallSide
	if known ~= nil then
		actor.wallSide = known
		return
	end
	if actor.owner == player or actor.dummy or now < actor.wallCheckAt then
		return
	end
	actor.wallCheckAt = now + WALL_CHECK_SECONDS
	wallParams.FilterDescendantsInstances = { char }
	local right = root.CFrame.RightVector * WALL_RAY
	local hitRight = Workspace:Raycast(root.Position, right, wallParams)
	local hitLeft = Workspace:Raycast(root.Position, -right, wallParams)
	if hitRight ~= nil and (hitLeft == nil or hitRight.Distance <= hitLeft.Distance) then
		actor.wallSide = 1
	elseif hitLeft ~= nil then
		actor.wallSide = -1
	end
end

-- The sidestep's side, fixed once known: the local player's (or dummy's) attribute, else the sign of the
-- sideways velocity once it is clear.
local function updateStepSide(actor: Actor, inputs: Inputs)
	if actor.stepSide ~= 0 then
		return
	end
	local known = inputs.stepSide
	if known ~= nil then
		actor.stepSide = known
	elseif math.abs(inputs.localVel.X) > 1 then
		actor.stepSide = if inputs.localVel.X > 0 then 1 else -1
	end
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

-- Every name returned here must be a clip in Clips.luau: an unknown name would freeze the actor.
local function chooseClip(actor: Actor, inputs: Inputs, airborne: boolean, now: number): string
	local state, speed = inputs.state, inputs.speed
	if state == "Vault" then
		return if inputs.mantle then "Mantle" else "Vault"
	elseif state == "WallRun" then
		return if actor.wallSide < 0 then "WallRunLeft" else "WallRunRight"
	elseif state == "Sidestep" then
		return if actor.stepSide < 0 then "SidestepLeft" else "SidestepRight"
	elseif state == "Slide" then
		return "Slide"
	elseif state == "Dive" then
		return if now - actor.stateAt < DIVE_START_SECONDS then "DiveStart" else "Dive"
	elseif state == "Roll" then
		return "Roll"
	elseif state == "Prone" then
		-- Face-up and still (only the dive momentum slides it); GetUpBack once the root has stood up.
		return if actor.standUpAt ~= nil then "GetUpBack" else "ProneBack"
	elseif
		actor.prevState == "Dive"
		and now - actor.stateAt < DIVE_RECOVER_SECONDS
		and (airborne or now - actor.stateAt < Clips.DiveRecover.length)
	then
		-- A dive landing on its feet: the root was stood upright on the switch frame, the clip turns the body up.
		return "DiveRecover"
	elseif airborne and actor.airJumped then
		return if now - actor.jumpAt < Clips.AirUp.length then "AirUp" else "AirDown"
	elseif airborne and now - actor.airAt >= FALL_DELAY then
		return "Fall"
	elseif state == "Crouch" then
		return if speed < 1 then "Crouch" else "CrouchWalk"
	elseif speed < 1 or (inputs.braking and speed < STOP_SPEED) then
		-- With no move input the Humanoid's braking tail is already a stop: the cycle would freeze mid-swing.
		return "Idle"
	end
	local lv = inputs.dirVel
	actor.dirClass = directionClass(actor.dirClass, math.deg(math.atan2(lv.X, -lv.Z)))
	local sideways = actor.dirClass == "right" or actor.dirClass == "left"
	if actor.dirClass == "back" then
		return if state == "Sprint" then "RunBack" else "WalkBack"
	elseif sideways and inputs.class == nil and not inputs.aiming then
		-- Empty hands always turn to their travel: a sideways velocity is only a body still turning.
		return if state == "Sprint" then "Run" else "Walk"
	elseif actor.dirClass == "right" then
		return "StrafeRight"
	elseif actor.dirClass == "left" then
		return "StrafeLeft"
	end
	return if state == "Sprint" then "Run" else "Walk"
end

-- The crossfade time from one clip to another: the shorter of the out time of `from` and the in time of `to`
-- (a roll always takes its own out time into a ground move; a jump out of it keeps the quick blend).
local function fadeFor(from: string, to: string): number
	if from == "Roll" and FADE_OUT.Roll ~= nil and not AIR_CLIPS[to] then
		return FADE_OUT.Roll -- the end crouch holds, then rises into the run (r5a 110.52-110.72, r5b 116.72-117.02)
	end
	if AIR_CLIPS[from] and (CYCLE_CLIPS[to] or to == "Idle") then
		return LAND_FADE -- the raised arms come down through the frames between, however quick the next clip's own fade is
	end
	local fadeIn, fadeOut = FADE_IN[to], FADE_OUT[from]
	if fadeIn ~= nil and fadeOut ~= nil then
		return math.min(fadeIn, fadeOut)
	end
	return fadeIn or fadeOut or FADE
end

local function switchClip(actor: Actor, name: string)
	local from = actor.cur
	-- Cycle to cycle (Walk <-> Run, ...) with no fade under way: both are sampled live at the shared stride
	-- phase, so the legs keep travelling the same way. Anything else dead-blends from this frame's output.
	if CYCLE_CLIPS[from] and CYCLE_CLIPS[name] and actor.prev == nil then
		actor.deadFrom = nil
		actor.deadVel = nil
	else
		actor.deadFrom = actor.outPrev
		actor.deadVel = table.clone(actor.outVel)
	end
	-- A walk from standing starts with the right arm swinging back, as the reference always does.
	if (name == "Walk" or name == "WalkBack") and not CYCLE_CLIPS[from] and from ~= "CrouchWalk" then
		actor.phase = WALK_START_PHASE
	end
	actor.prev = from
	actor.prevTime = actor.curTime
	actor.fadeDur = fadeFor(from, name)
	actor.cur = name
	actor.curTime = 0
	actor.fade = 0
	actor.fadeT = 0
	if name == "Roll" and (from == "Dive" or from == "DiveStart") then
		-- F held through a dive landing: carry on the plank's rotation instead of starting the roll upright.
		actor.curTime = DIVE_ROLL_START
		actor.fadeDur = DIVE_ROLL_FADE
	end
end

local function sampleClip(name: string, time: number, phase: number): Pose
	local clip = Clips[name]
	local t = if clip.stride ~= nil then Sampler.phaseTime(clip, phase) else time
	local pose = Sampler.sample(clip, t)
	local r = pose.root
	if name == "Roll" and r ~= nil and r.pitch ~= nil then
		-- Roll ends past a full turn: wrap it so a crossfade out of it never spins the body through upside down.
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
	swingMix: number,
	airMix: number,
	aimMix: number,
	holdPhase: number,
	wobbleT: number, -- clock of the revolver idle wobble
	drawT: number, -- seconds since this class came out (negative: no draw)
	pumpW: number, -- shotgun pump weight, 0..1
	throwT: number?, -- seconds into the grenade throw
	throwStart: number,
}

-- `a` blended toward `b` by w (a missing `b` leaves `a`).
local function mixAngles(a: Angles, b: Angles?, w: number): Angles
	if b == nil or w <= 0.001 then
		return a
	end
	return Sampler.blend({ rightArm = a }, { rightArm = b }, math.min(w, 1)).rightArm or a
end

local function raised(angles: Angles, lift: number): Angles
	return { pitch = (angles.pitch or 0) + lift, roll = angles.roll, yaw = angles.yaw }
end

-- The sprint hold clip's pose for a class, or nil for a class that keeps its low hold in a sprint.
local function holdPose(class: string, phase: number): Pose?
	local name = Stance.SPRINT_CLIP[class]
	if name == nil then
		return nil
	end
	local clip = Clips[name]
	return Sampler.sample(clip, Sampler.phaseTime(clip, phase))
end

-- How far the grenade throw clip takes over the left arm: only around the follow-through, where it swings back.
local function throwLeftWeight(t: number): number
	if t < 0.6 then
		return 0
	elseif t < 0.7 then
		return Sampler.smooth((t - 0.6) / 0.1)
	elseif t < 1 then
		return 1
	end
	return Sampler.smooth((1.15 - t) / 0.15)
end

-- Both arms for one class: the low hold, toward the sprint hold by holdMix and the jump hold by airMix, toward
-- the aim by aimMix (aiming wins), then the class one-shots (draw, pump, throw). `base` is the base clip's pose;
-- a hold that leaves an arm free (and every arm of "unarmed") takes the clip's own arm. The ctx weights arrive
-- already eased (smoothstep), so no blend starts or stops at full speed.
local function armsFor(class: string, ctx: ArmCtx, base: Pose): (Angles, Angles)
	local baseRight = base.rightArm or REST
	local baseLeft = base.leftArm or REST
	local lowRight, lowLeft = Stance.lowArms(class, ctx.aimDeg, ctx.tilt, ctx.twist, base.leftArm)
	local right = lowRight or baseRight
	local left = lowLeft or baseLeft
	if not Stance.isClass(class) then
		return right, left
	end
	if class == "revolver" then
		local wobble = Sampler.sample(Clips.RevolverIdle, ctx.wobbleT).rightArm
		if wobble ~= nil then
			right = {
				pitch = (right.pitch or 0) + (wobble.pitch or 0),
				roll = (right.roll or 0) + (wobble.roll or 0),
				yaw = right.yaw,
			}
		end
	end
	if Stance.isHandgun(class) then
		right = mixAngles(right, Stance.swingArm(baseRight), ctx.swingMix)
	end
	if ctx.holdMix > 0.001 then
		local hold = holdPose(class, ctx.holdPhase)
		local lift = HOLD_LIFT * ctx.lift
		if hold ~= nil and hold.rightArm ~= nil then
			right = mixAngles(right, raised(hold.rightArm, lift), ctx.holdMix)
		end
		if hold ~= nil and hold.leftArm ~= nil then
			left = mixAngles(left, raised(hold.leftArm, lift), ctx.holdMix)
		end
	end
	if ctx.airMix > 0.001 then
		local airRight, airLeft = Stance.airArms(class, ctx.tilt)
		right = mixAngles(right, airRight, ctx.airMix)
		left = mixAngles(left, airLeft, ctx.airMix)
	end
	if ctx.aimMix > 0.001 then
		local aimRight, aimLeft = Stance.aimArms(class, ctx.aimYaw, ctx.aimDeg, ctx.tilt, ctx.twist, base.leftArm)
		right = mixAngles(right, aimRight or baseRight, ctx.aimMix)
		left = mixAngles(left, aimLeft or baseLeft, ctx.aimMix)
	end
	local drawName = Stance.DRAW_CLIP[class]
	if drawName ~= nil and ctx.drawT >= 0 then
		local draw = Clips[drawName]
		if ctx.drawT < draw.length then
			-- Eased in from the hold (the arm never teleports to the clip's first key), out over DRAW_OUT.
			local fadeIn = Sampler.smooth(ctx.drawT / DRAW_IN)
			local w = fadeIn * math.clamp((draw.length - ctx.drawT) / DRAW_OUT, 0, 1) * (1 - ctx.aimMix)
			right = mixAngles(right, Sampler.sample(draw, ctx.drawT).rightArm, w)
		end
	end
	if class == "shotgun" and ctx.pumpW > 0 then
		-- The fore-end is drawn back and the gun turns across the body (the grip turn is in Stance.GRIP).
		local pull = Stance.SHOTGUN_PUMP_PULL * ctx.pumpW
		left = { pitch = (left.pitch or 0) - pull, roll = left.roll, yaw = left.yaw }
		right = { pitch = right.pitch, roll = (right.roll or 0) - 0.4 * pull, yaw = right.yaw }
	end
	local throwT = ctx.throwT
	if class == "grenade" and throwT ~= nil and throwT >= ctx.throwStart and throwT < Clips.GrenadeThrow.length then
		local thrown = Sampler.sample(Clips.GrenadeThrow, throwT)
		local w = Sampler.smooth((throwT - ctx.throwStart) / THROW_IN)
		right = mixAngles(right, thrown.rightArm, w)
		left = mixAngles(left, thrown.leftArm, w * throwLeftWeight(throwT))
	end
	return right, left
end

-- The torso yaw of the grenade throw's follow-through (degrees, positive = left), 0 outside a throw.
local function throwYaw(class: string?, inputs: Inputs): number
	local t = inputs.throwT
	if class ~= "grenade" or t == nil or t < inputs.throwStart or t >= Clips.GrenadeThrow.length then
		return 0
	end
	local root = Sampler.sample(Clips.GrenadeThrow, t).root
	local w = Sampler.smooth((t - inputs.throwStart) / THROW_IN)
	return if root ~= nil then (root.yaw or 0) * w else 0
end

-- The arms weight the sidestep clip takes over the hold: eased in over 0.1 s, held, out over the last 0.1 s.
local function sidestepWeight(t: number): number
	if t < 0.1 then
		return Sampler.smooth(t / 0.1)
	elseif t < 0.2 then
		return 1
	end
	return Sampler.smooth((0.3 - t) / 0.1)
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
	actor.speedF = 0
	actor.lifeW = 0
	actor.rootYawOff = 0
	actor.hipFire = false
	actor.getUpAt = -math.huge
	-- The base pose's history is stale: the next switch starts from a live sample, at rest.
	actor.outPrev = nil
	for c = 1, Sampler.CHANNELS do
		actor.outVel[c] = 0
	end
	actor.deadFrom = nil
	actor.deadVel = nil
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
	actor.barrelMix = 0
	actor.airMix = 0
	actor.swingMix = 0
	actor.clipRightW = 0
	actor.diveReach = false
	actor.clipLeftW = 0
	actor.grenadeLean = 0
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
	actor.wasAir = false
	actor.airJumped = false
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
-- it runs every frame. The idle breath and the jump are in the clips themselves.
local function lifePose(actor: Actor, inputs: Inputs, now: number, dt: number): Pose?
	local cur = actor.cur
	local on = LIFE_CLIPS[cur] == true
	local safeDt = math.max(dt, MIN_DT)
	local speed = inputs.speed
	local offset = actor.phaseOffset
	-- The whole layer eases in and out, so entering a slide or roll mid-turn does not drop it in one frame.
	actor.lifeW = Sampler.damp(actor.lifeW, if on then 1 else 0, dt, LIFE_TAU)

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

	-- b. Acceleration lean, sprint only: the walk stays upright (under 5 degrees of lean in all). It differentiates
	-- a filtered speed: the raw speed's ground-contact noise would jitter the lean by about 2 degrees.
	local lastSpeed = actor.lastSpeed
	local lastF = if lastSpeed ~= nil then actor.speedF else speed
	actor.speedF = Sampler.damp(lastF, speed, dt, SPEED_TAU)
	local accel = if lastSpeed ~= nil then (actor.speedF - lastF) / safeDt else 0
	actor.lastSpeed = speed
	local accelTarget = if cur == "Run" then math.clamp(accel * 0.12, -7, 8) else 0
	actor.accelPitch = Sampler.damp(actor.accelPitch, accelTarget, dt, 0.18)

	-- b2. Fast fall: the body pitches forward as the downward speed passes FALL_LEAN_SPEED.
	local down = -inputs.vertical
	local fallTarget = 0
	if (cur == "AirDown" or cur == "Fall") and down > FALL_LEAN_SPEED then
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
	elseif not AIR_CLIPS[cur] then
		if actor.sprintTime >= WINDED_SPRINT then
			actor.windedUntil = now + WINDED_SECONDS
		end
		actor.sprintTime = 0
	end

	-- e. Idle bookkeeping (runs while skipped too, so a return to Idle starts clean). Only a gun-up idle sways
	-- and looks around: the reference's empty-handed idle only breathes.
	actor.idleTime = if cur == "Idle" then actor.idleTime + dt else 0
	local idleSettled = cur == "Idle" and actor.idleTime > 1.5 and gunUp(actor)
	actor.idleLifeW = Sampler.damp(actor.idleLifeW, if idleSettled then 1 else 0, dt, 0.3)
	stepLook(actor, idleSettled and on, dt)

	local w = actor.lifeW -- every field below is scaled by it
	if w < 0.001 then
		return nil
	end

	local rootPitch, rootRoll, rootX, rootY = 0, 0, 0, 0
	local neckPitch, neckYaw, neckRoll = 0, 0, 0
	local armPitch, armRoll = 0, 0
	local rightLegRoll, leftLegRoll = 0, 0

	rootRoll += actor.leanRoll
	rootPitch += actor.fallPitch + actor.accelPitch
	neckYaw += actor.headYaw
	neckRoll += -0.5 * actor.leanRoll

	-- Skid stop: a small settle back, eased in (no one-frame jump); the arms just drop to hanging.
	local skid = (now - actor.skidAt) / SKID_SECONDS
	if skid >= 0 and skid < 1 then
		local env = if skid < SKID_RISE
			then Sampler.smooth(skid / SKID_RISE)
			else 1 - Sampler.ease("out", (skid - SKID_RISE) / (1 - SKID_RISE))
		rootPitch += -2 * env
		rootY += -0.05 * math.sin(math.pi * skid)
	end

	local landed = (now - actor.landAt) / LAND_SECONDS
	if landed >= 0 and landed < 1 and not AIR_CLIPS[cur] then
		local env = if landed < LAND_RISE
			then Sampler.smooth(landed / LAND_RISE)
			else 1 - Sampler.smooth((landed - LAND_RISE) / (1 - LAND_RISE))
		rootPitch += LAND_TIP * actor.landHit * env
		neckPitch += LAND_TIP * actor.landHit * env
		rootY -= LAND_DIP * actor.landHit * env
	end

	-- Winded breathing (faster and deeper than the idle clip's own breath).
	local winded = math.clamp((actor.windedUntil - now) / WINDED_FADE, 0, 1)
		* math.clamp((now - (actor.windedUntil - WINDED_SECONDS)) / WINDED_RAMP, 0, 1)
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

	-- Armed sway and step bob.
	if gunUp(actor) then
		armPitch += 0.6 * math.sin(2 * math.pi * 0.35 * now + offset)
		armRoll += 0.4 * math.sin(2 * math.pi * 0.7 * now + offset)
		if CYCLE_CLIPS[cur] == true then
			armPitch += 1.2 * math.sin(4 * math.pi * actor.phase) * moveFactor
		end
	end

	return {
		root = { pitch = rootPitch * w, roll = rootRoll * w, pos = Vector3.new(rootX, rootY, 0) * w },
		neck = { pitch = neckPitch * w, roll = neckRoll * w, yaw = neckYaw * w },
		rightArm = { pitch = armPitch * w, roll = armRoll * w },
		leftArm = { pitch = armPitch * w, roll = armRoll * w },
		rightLeg = { roll = rightLegRoll * w },
		leftLeg = { roll = leftLegRoll * w },
	}
end

-- Eases the travel lean toward the direction the body is moving in, in its own frame.
local function stepLean(actor: Actor, inputs: Inputs, dt: number)
	local lv = inputs.localVel
	local scale = LEAN_SCALE[actor.cur] or 0
	local pitch, roll = Lean.target(-lv.Z, lv.X, scale)
	if inputs.class == nil and actor.cur == "Walk" then
		-- Empty hands walk where they face: sideways speed is only a body still turning (or the side-on back-pedal),
		-- and a bank would tip the head toward the camera (r5a_014 16.82-17.32 shows none).
		roll = 0
	end
	-- A clip that takes no lean (a slide, a dive, a roll) sheds what is left of it quickly.
	local tau = if scale > 0 then Lean.TAU else LEAN_OUT_TAU
	actor.travelPitch = Sampler.damp(actor.travelPitch, pitch, dt, tau)
	actor.travelRoll = Sampler.damp(actor.travelRoll, roll, dt, tau)
end

-- Moves the root so its tilt turns about the soles, by weight w; `cap` (degrees) limits the pitch the shift is
-- taken from.
local function planted(pose: Pose, w: number, cap: number?): Pose
	local r = pose.root
	if r == nil then
		return pose
	end
	local out = table.clone(pose)
	local pitch = r.pitch or 0
	if cap ~= nil then
		pitch = math.clamp(pitch, -cap, cap)
	end
	local offset = Lean.plant(pitch, r.roll or 0) * w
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

local function writeJoint(actor: Actor, key: string, angles: any)
	local w = Sampler.smooth(actor.weight)
	local joint = actor.joints[key]
	local base = baseOf(actor.entries, joint)
	local ours = Rig6.toTransform(key, angles, if key == "root" then angles.pos else nil)
	commit(actor.entries, joint, base, if w >= 0.999 then ours else base:Lerp(ours, w))
end

local function writePose(actor: Actor, pose: Pose)
	local poseAny = pose :: any
	for _, key in Rig6.KEYS do
		local joint = actor.joints[key]
		local angles = poseAny[key]
		if angles == nil then
			release(actor.entries, joint)
			continue
		end
		writeJoint(actor, key, angles)
	end
end

-- Air bookkeeping: when the actor left the ground and whether it jumped (AirUp is timed from the takeoff). A
-- jump is the Jumping state, or (other players, whose replicated state may skip Jumping) a fast rise right
-- after leaving the ground; stepping off a ledge is neither.
local function stepAir(actor: Actor, humanoid: Humanoid, vertical: number, now: number): boolean
	local hs = humanoid:GetState()
	local airborne = hs == Enum.HumanoidStateType.Freefall or hs == Enum.HumanoidStateType.Jumping
	if airborne and not actor.wasAir then
		actor.airAt = now
		actor.airJumped = false
	end
	if not actor.airJumped then
		if hs == Enum.HumanoidStateType.Jumping then
			actor.airJumped = true
			actor.jumpAt = now
		elseif airborne and vertical > JUMP_RISE and now - actor.airAt < FALL_DELAY then
			actor.airJumped = true
			actor.jumpAt = actor.airAt
		end
	end
	if airborne then
		actor.fallSpeed = -vertical
	else
		if actor.wasAir then
			actor.landAt = now
			actor.landHit = math.clamp((actor.fallSpeed - LAND_SOFT) / (LAND_HARD - LAND_SOFT), 0, 1)
		end
		actor.airJumped = false
	end
	actor.wasAir = airborne
	return airborne
end

-- The base pose's velocity per channel, measured from last frame's (angle steps wrapped, so the roll's wrap
-- at 180 is not a spin), for the next dead blend.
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

-- The dead blend's source pose `t` seconds after the switch: the outgoing pose carried on at its velocity.
local function deadPose(from: { number }, vel: { number }, t: number): Pose
	local values = table.create(Sampler.CHANNELS, 0)
	for c = 1, Sampler.CHANNELS do
		values[c] = Sampler.extrapolate(from[c], vel[c], t, DEAD_HALF_LIFE)
	end
	return Sampler.unflatten(values)
end

local function plantOf(name: string?): number
	return if name ~= nil and PLANT_CLIPS[name] then 1 else 0
end

local function animate(actor: Actor, char: Model, root: BasePart, now: number, dt: number)
	local humanoid = actor.humanoid

	actor.weight = Sampler.stepWeight(actor.weight, if suppressed(humanoid) then 0 else 1, dt, MASTER_FADE)
	if actor.weight <= 0 then
		if actor.owner == player and not actor.dummy then
			AimState.raised = 0 -- swimming, climbing: the arms are the default animation's
		end
		releaseAll(actor)
		resetLife(actor)
		return
	end

	local inputs = readInputs(actor, char, root, now)
	local state = inputs.state
	if state ~= actor.stateName then
		local was = actor.stateName
		PeopleSound:Move(char, was, state)
		if was == "Prone" and state == "Roll" and actor.standUpAt == nil then
			-- F while lying: the Humanoid stands the root up in about one step and no clip carries the body,
			-- so the lying pitch (and height, below) eases out over GETUP_SECONDS instead.
			actor.getUpPitch = TILT.Prone
			actor.getUpAt = now
		end
		actor.prevState = was
		actor.stateName = state
		actor.stateAt = now
		actor.stepSide = 0
		actor.standUpAt = nil
		actor.proneLaid = false
	end
	if state == "Prone" and actor.standUpAt == nil then
		-- The get-up stands the root upright at standing height while the state is still Prone. It counts only
		-- once the body has lain face-up: the flop from the dive passes through upright on its way down.
		local cf = root.CFrame
		if cf.LookVector.Y > 0.7 then
			actor.proneLaid = true
		elseif actor.proneLaid and cf.UpVector.Y > 0.9 then
			actor.standUpAt = now
		end
	end
	if state == "Prone" or state == "Dive" then
		actor.lowY = root.Position.Y
	end
	if state == "WallRun" then
		updateWallSide(actor, char, root, inputs, now)
	elseif state == "Sidestep" then
		updateStepSide(actor, inputs)
	end

	-- Shots: a changed shot time kicks the recoil and keeps a sprinting gun raised. The kick rises from what is
	-- left of the last one, so rapid fire never drops back first.
	if inputs.shotAt ~= nil and inputs.shotAt ~= actor.lastShotAttr then
		actor.lastShotAttr = inputs.shotAt
		actor.lastShot = now
		local left = recoilNow(actor, now)
		actor.recoilFrom = left
		actor.recoil = math.min(RECOIL_MAX, left + recoilKick(inputs) * RECOIL_PER_DEG)
		actor.recoilAt = now
	end
	local recentShot = now - actor.lastShot < RECENT_SHOT_SECONDS
	local wasAir, jumped = actor.wasAir, actor.airJumped
	local airborne = stepAir(actor, humanoid, inputs.vertical, now)
	if actor.airJumped and not jumped then
		PeopleSound:Jump(char)
	elseif wasAir and not airborne then
		PeopleSound:Land(char, actor.fallSpeed, state)
	end

	-- Base layer.
	local desired = chooseClip(actor, inputs, airborne, now)
	if desired ~= actor.cur then
		switchClip(actor, desired)
	end
	local curClip = Clips[actor.cur]
	actor.curTime += dt
	actor.prevTime += dt
	if actor.cur == "AirUp" then
		actor.curTime = now - actor.jumpAt -- the jump's arm sequence runs from the takeoff
	end
	if curClip.stride ~= nil then
		actor.phase = Sampler.advancePhase(actor.phase, inputs.speed, dt, curClip.stride)
	end
	if actor.cur == "Run" then
		actor.holdPhase = actor.phase
	else
		actor.holdPhase = Sampler.advancePhase(actor.holdPhase, inputs.speed, dt, RUN_STRIDE)
	end
	if actor.dummy then
		local frozen = numberOf(char:GetAttribute("Phase"))
		if frozen ~= nil then
			actor.phase = frozen % 1
			actor.holdPhase = actor.phase
		end
	end
	actor.fade = if actor.fadeDur > 0 then math.min(1, actor.fade + dt / actor.fadeDur) else 1
	actor.fadeT += dt
	local pose = Sampler.filled(sampleClip(actor.cur, actor.curTime, actor.phase))
	local prev = actor.prev
	local fadeW = Sampler.smooth(actor.fade)
	-- The feet pivot follows the base crossfade, so it never runs on its own clock against the pose.
	actor.plantW = plantOf(actor.cur)
	if prev ~= nil then
		if actor.fade >= 1 then
			actor.prev = nil
			actor.deadFrom = nil
			actor.deadVel = nil
		else
			local deadFrom, deadVel = actor.deadFrom, actor.deadVel
			local from = if deadFrom ~= nil and deadVel ~= nil
				then deadPose(deadFrom, deadVel, actor.fadeT)
				else Sampler.filled(sampleClip(prev, actor.prevTime, actor.phase))
			pose = Sampler.blend(from, pose, fadeW)
			actor.plantW = plantOf(prev) + (actor.plantW - plantOf(prev)) * fadeW
		end
	end
	trackOutput(actor, pose, dt)

	-- Upper layer: the class hold. "unarmed" without a weapon (its arms are the clip's). It runs at full weight
	-- in every state but Roll.
	local hurt = Injury.read(char:GetAttribute("Broken"))
	local crawling = hurt ~= nil and hurt.crawl
	local gunClass = inputs.class
	local stanceClass = gunClass or "unarmed"
	if stanceClass ~= actor.heldClass then
		actor.heldClass = stanceClass
		actor.drawAt = now -- a new weapon came out: its draw one-shot plays (a roll does not redraw)
	end
	local upperTarget = if state ~= "Roll" then 1 else 0
	local upperFade = UPPER_FADE_OUT
	if upperTarget > actor.upperW then
		upperFade = UPPER_FADE
	elseif state == "Roll" then
		upperFade = ROLL_UPPER_FADE -- the roll's arm flare must not be half gun hold
	end
	actor.upperW = Sampler.stepWeight(actor.upperW, upperTarget, dt, upperFade)
	-- A Prone body that has stood up (the get-up) is upright again.
	local tiltTarget = if crawling
		then Injury.CRAWL_TILT
		elseif state == "Prone" and actor.standUpAt ~= nil then 0
		else TILT[state] or 0
	actor.tilt += (tiltTarget - actor.tilt) * (1 - math.exp(-dt / TILT_TAU))
	-- The upright clips and the travel lean pitch the whole body forward. The held arms are aimed in world terms,
	-- so they come up by the same amount: the gun stays where it was however the body leans.
	local baseRoot = pose.root
	local liftTarget = 0
	if baseRoot ~= nil and (LEAN_SCALE[actor.cur] ~= nil or LIFT_CLIPS[actor.cur]) then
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

	-- Aiming: the local player's attribute or a recent shot (the hip-fire snap); a shot alone for everyone else.
	-- Otherwise the gun rests in its carry pose. In the wrong hand (right arm broken) or on a crawling body it has
	-- none, so it always points where its owner looks.
	-- A long gun also comes out shouldered (pose only: no twist, no camera), then drops to its carry.
	local armless = hurt ~= nil and hurt.rightArm and hurt.leftArm
	local canAim = gunClass ~= nil and Stance.canAim(gunClass) and not armless
	local firing = now - actor.lastShot < Stance.fireSeconds(stanceClass)
	local noCarry = hurt ~= nil and (hurt.rightArm or crawling)
	local aiming = canAim and (inputs.aiming or firing or noCarry)
	local drawHold = canAim
		and gunClass ~= nil
		and Stance.isLong(gunClass)
		and now - actor.drawAt < Stance.LONG_DRAW_HOLD
	local poseAim = aiming or drawHold
	if poseAim then
		actor.hipFire = aiming and not inputs.aiming -- raised by the hip-fire window alone
	end
	local aimFade = Stance.aimFade(upperClass or stanceClass, poseAim, actor.hipFire)
	local drawDrop = gunClass ~= nil and Stance.isLong(gunClass) and now - actor.drawAt < Stance.LONG_DRAW_HOLD + 0.4
	if drawDrop and not poseAim and not actor.hipFire then
		aimFade = LONG_DRAW_DROP -- the drop that ends the draw, not an aim release
	end
	actor.aimMix = Sampler.stepWeight(actor.aimMix, if poseAim then 1 else 0, dt, aimFade)
	actor.barrelMix = Sampler.stepWeight(actor.barrelMix, if aiming then 1 else 0, dt, aimFade)
	local holdTarget = if state == "Sprint" and not aiming and not recentShot then 1 else 0
	actor.holdMix = Sampler.stepWeight(actor.holdMix, holdTarget, dt, UPPER_FADE)
	-- A handgun swings with the arms on the move and goes up with them in the air, until it is aimed or fired.
	local swingTarget = if (CYCLE_CLIPS[actor.cur] or AIR_CLIPS[actor.cur])
			and not aiming
			and not recentShot
		then 1
		else 0
	actor.swingMix = Sampler.stepWeight(actor.swingMix, swingTarget, dt, CLASS_SWING_FADE)
	local airTarget = if AIR_CLIPS[actor.cur] and not aiming then 1 else 0
	actor.airMix = Sampler.stepWeight(actor.airMix, airTarget, dt, UPPER_FADE)
	-- The stored weights ramp linearly; every use reads them eased, so no blend starts or stops at full speed.
	local upperW = Sampler.smooth(actor.upperW)
	local aimW = Sampler.smooth(actor.aimMix)
	local holdW = Sampler.smooth(actor.holdMix)
	local airW = Sampler.smooth(actor.airMix)

	-- The torso twist, eased.
	local twistTarget = 0
	if upperTarget > 0 and not OWN_STATES[state] and not crawling then
		twistTarget = Stance.twistFor(stanceClass, inputs.speed >= Stance.MOVING_SPEED, aiming)
		if hurt ~= nil and hurt.rightArm then
			twistTarget = -twistTarget -- the other shoulder leads
		end
	end
	actor.twist = Sampler.damp(actor.twist, twistTarget, dt, Stance.TWIST_TAU)
	actor.rootYawOff = Sampler.damp(actor.rootYawOff, rootYawFor(actor, inputs, root), dt, ROOT_YAW_TAU)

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

	-- The shotgun pump: the local player's LocalPumpAt, everyone else PUMP_DELAY after the shot.
	local pumpT = inputs.pumpT
	if pumpT == nil and actor.owner ~= player then
		pumpT = now - (actor.lastShot + PUMP_DELAY)
	end
	local pumpW = if upperClass == "shotgun" then Stance.pumpWeight(pumpT) else 0

	-- Arms handed back to the clip: a dive (a long gun reaches straight ahead with both arms instead), and a
	-- vault's off hand or both hands on a ledge. A dive with a handgun still aims.
	local isLong = upperClass ~= nil and Stance.isLong(upperClass)
	local clipRightTarget, clipLeftTarget = 0, 0
	if state == "Dive" then
		clipLeftTarget = if isLong then 1 else 1 - aimW
		clipRightTarget = clipLeftTarget
	elseif state == "Vault" then
		clipLeftTarget = 1
		clipRightTarget = if inputs.mantle then 1 else 0
	end
	if state == "Dive" then
		actor.diveReach = true
	elseif state == "Vault" or (actor.clipRightW <= 0 and actor.clipLeftW <= 0) then
		actor.diveReach = false
	end
	local clipFade = if actor.diveReach and state ~= "Dive" then DIVE_ARM_OUT else CLIP_ARM_FADE
	actor.clipRightW = Sampler.stepWeight(actor.clipRightW, clipRightTarget, dt, clipFade)
	actor.clipLeftW = Sampler.stepWeight(actor.clipLeftW, clipLeftTarget, dt, clipFade)
	local sidestepW = if SIDESTEP_CLIPS[actor.cur] then sidestepWeight(actor.curTime) else 0
	local handRight = math.max(Sampler.smooth(actor.clipRightW), sidestepW)
	local handLeft = math.max(Sampler.smooth(actor.clipLeftW), sidestepW)

	local grenadeTarget = if upperClass == "grenade" then Stance.grenadeLean(aimDeg) * actor.upperW else 0
	actor.grenadeLean = Sampler.damp(actor.grenadeLean, grenadeTarget, dt, Stance.TWIST_TAU)

	if upperClass ~= nil and actor.upperW > 0 then
		local ctx: ArmCtx = {
			aimYaw = 0, -- the barrel is solved in the world below
			aimDeg = aimDeg,
			tilt = actor.tilt + actor.armLift,
			lift = actor.armLift,
			twist = actor.twist,
			holdMix = holdW,
			swingMix = Sampler.smooth(actor.swingMix),
			airMix = airW,
			aimMix = aimW,
			holdPhase = actor.holdPhase,
			wobbleT = now + actor.phaseOffset,
			drawT = now - actor.drawAt,
			pumpW = pumpW,
			throwT = inputs.throwT,
			throwStart = inputs.throwStart,
		}
		local rightArm, leftArm = armsFor(upperClass, ctx, pose)
		local classPrev = actor.classPrev
		if classPrev ~= nil then
			local prevCtx = table.clone(ctx)
			prevCtx.drawT = -1
			prevCtx.pumpW = 0
			prevCtx.throwT = nil
			local oldRight, oldLeft = armsFor(classPrev, prevCtx, pose)
			local classW = Sampler.smooth(actor.classFade)
			rightArm = mixAngles(oldRight, rightArm, classW)
			leftArm = mixAngles(oldLeft, leftArm, classW)
		end
		local clipRight: Angles? = pose.rightArm
		local clipLeft: Angles? = pose.leftArm
		if actor.diveReach and isLong then
			clipRight = Stance.DIVE_LONG
			clipLeft = Stance.DIVE_LONG
		end
		rightArm = mixAngles(rightArm, clipRight, handRight)
		leftArm = mixAngles(leftArm, clipLeft, handLeft)
		local baseNeck = pose.neck
		local rootYaw = actor.rootYawOff + actor.twist + throwYaw(upperClass, inputs)
		local upper: Pose = {
			rightArm = rightArm,
			leftArm = leftArm,
			neck = {
				pitch = (if baseNeck ~= nil then (baseNeck.pitch or 0) else 0) + aimDeg / 2,
				yaw = (if baseNeck ~= nil then (baseNeck.yaw or 0) else 0) + Stance.NECK_COUNTER * actor.twist,
				-- Carried through: the wall run keeps the head level with a neck roll against the body roll.
				roll = if baseNeck ~= nil then baseNeck.roll else nil,
			},
			root = { yaw = rootYaw },
		}
		pose = Sampler.overlay(pose, upper, upperW)
		local r = pose.root
		-- The torso yaw axis is not world up while the body is tilted: turn about the body long axis instead, by
		-- how far the (eased) tilt has gone, so the swap is continuous both ways (ASSUMPTION: unverified in
		-- Studio). Dive points the body long axis down, so the same turn needs the opposite roll sign.
		local k = math.clamp(math.abs(actor.tilt) / 80, 0, 1)
		if k > 0.001 and r ~= nil and r.yaw ~= nil then
			local sign = if actor.tilt > 0 then -1 else 1
			pose.root = { pitch = r.pitch, roll = (r.roll or 0) + sign * r.yaw * k, yaw = r.yaw * (1 - k), pos = r.pos }
		end
	end

	-- Additive layer: recoil (the free hand of a handgun does not kick), the grenade lean, then the life layer
	-- (turn lean, winded breathing, skid, ...).
	local steered = actor.owner == player and not actor.dummy and AimState.on -- its recoil is in the barrel already
	local recoilDeg = if actor.upperW > 0 and not steered then recoilNow(actor, now) * actor.upperW else 0
	if recoilDeg > 0.01 then
		local kick: Pose = { rightArm = { pitch = recoilDeg } }
		if isLong then
			kick.leftArm = { pitch = recoilDeg }
		end
		pose = Sampler.add(pose, kick)
	end
	if actor.grenadeLean > 0.01 then
		pose = Sampler.add(pose, { root = { pitch = actor.grenadeLean } })
	end
	local life = lifePose(actor, inputs, now, dt)
	if life ~= nil then
		pose = Sampler.add(pose, life)
	end

	-- Travel lean, then the pivot at the feet for the clips that stand on them. While a planted clip fades
	-- into one that is not (a roll, a crouch), the pivot shift reads a capped pitch.
	stepLean(actor, inputs, dt)
	local leanPitch, leanRoll = actor.travelPitch, actor.travelRoll
	if math.abs(leanPitch) > 0.01 or math.abs(leanRoll) > 0.01 then
		pose = Sampler.add(pose, {
			root = { pitch = leanPitch, roll = leanRoll },
			neck = { pitch = LEAN_NECK * leanPitch, roll = -LEAN_NECK * leanRoll },
		})
	end
	if actor.plantW > 0 then
		pose = planted(pose, actor.plantW, if PLANT_CLIPS[actor.cur] then nil else PLANT_FADE_CAP)
	end

	-- Get-up carry-over (not planted: it turns about the torso, where physics last had the lying body).
	local getUp = 1 - Sampler.smooth((now - actor.getUpAt) / GETUP_SECONDS)
	if getUp > 0 then
		local drop = math.clamp((actor.lowY or root.Position.Y) - root.Position.Y, -3, 0)
		pose = Sampler.add(pose, { root = { pitch = actor.getUpPitch * getUp, pos = Vector3.new(0, drop * getUp, 0) } })
	end

	if hurt ~= nil then
		pose = Injury.walk(pose, hurt, actor.phase, inputs.speed, now)
	end

	-- Last of all, what must point somewhere in the world, solved against the torso as it ends up this frame.
	local rootJoint = actor.joints.root
	local rootAngles = pose.root
	local rootTransform = if rootAngles ~= nil
		then Rig6.toTransform("root", rootAngles, rootAngles.pos)
		else rootJoint.Transform
	local torso = root.CFrame * rootJoint.C0 * rootTransform * rootJoint.C1:Inverse()
	local leftHanded = hurt ~= nil and hurt.rightArm
	-- Not gated by `aiming`: the arm follows the barrel all the way down as the aim weight eases out.
	local barrelW = 0
	if canAim and upperClass == gunClass then
		barrelW = upperW * math.min(aimW, Sampler.smooth(actor.barrelMix)) * (1 - handRight)
	end
	if steered then
		AimState.raised = barrelW * Sampler.smooth(actor.weight)
	end
	local barrelTorso: Vector3? = nil
	if barrelW > 0.001 then
		local yaw = if steered then AimState.yaw else math.rad(inputs.lookYawDeg or inputs.yawDeg)
		local pitch = if steered then AimState.pitch else inputs.aimPitch + math.rad(recoilDeg)
		local along = torso:VectorToObjectSpace(CFrame.fromEulerAnglesYXZ(pitch, yaw, 0).LookVector)
		barrelTorso = along
		if leftHanded then
			pose.leftArm = mixAngles(pose.leftArm or REST, Stance.armAlong("left", along), barrelW)
		else
			pose.rightArm = mixAngles(pose.rightArm or REST, Stance.armAlong("right", along), barrelW)
		end
	end
	-- The head looks where the camera does.
	local lookDeg = inputs.lookYawDeg
	if lookDeg ~= nil and upperW > 0 then
		local off = (lookDeg - inputs.yawDeg + 180) % 360 - 180
		local turned = actor.rootYawOff + actor.twist -- the neck turns from the torso, not from the root
		local offMax = math.clamp(off, turned - HEAD_YAW, turned + HEAD_YAW)
		actor.lookYawW = Sampler.damp(actor.lookYawW, offMax, dt, HEAD_TAU)
		local up = math.clamp(
			if actor.owner == player and not actor.dummy then actor.camPitch else math.deg(inputs.aimPitch),
			-HEAD_PITCH,
			HEAD_PITCH
		)
		local look = CFrame.fromEulerAnglesYXZ(math.rad(up), math.rad(inputs.yawDeg + actor.lookYawW), 0).LookVector
		local d = torso:VectorToObjectSpace(look)
		if d.Z < 0.2 then
			-- Level with the ground however an upright body leans; along with the body once it lies down.
			local worldUp = torso:VectorToObjectSpace(Vector3.yAxis)
			local crown = UP:Lerp(worldUp, math.clamp((worldUp.Y - 0.5) / 0.35, 0, 1))
			pose.neck = mixAngles(pose.neck or REST, Stance.neckAlong(d, crown), upperW)
		end
	end
	writePose(actor, pose)
	-- The barrel direction: the class grip for the low, sprint, jump and pump holds; the plain engine grip
	-- (along the arm) while aiming, drawing or with the arms handed to the clip.
	local gripDir: Vector3? = nil
	local gripMix = 0
	local shoulder: Vector3? = nil
	local flip = 0
	if upperClass ~= nil then
		gripDir = Stance.gripDir(upperClass, holdW, airW, pumpW)
		-- A shotgun pump turns the gun across the body even while aiming.
		gripMix = upperW * math.max(1 - aimW, pumpW) * (1 - handRight)
		local shoulderW = upperW * aimW * (1 - handRight)
		local carry: Vector3? = nil
		if Stance.CARRY_ON_ARM[upperClass] then
			-- the reference's carried rifle rides on the arm too, and stays on top of the straight arms in a dive
			-- (r5b 217.42-217.72); any lower and the left hand could not reach it
			shoulderW = upperW * (if actor.diveReach then 1 else 1 - handRight)
			-- not aimed, the butt sits at the arm's inner edge beside the neck (r5c 245.22, r5b 216.72)
			local carryW = upperW * (1 - aimW) * (1 - handRight)
			if carryW > 0.001 then
				local def = heldDef(inputs)
				carry = Stance.carryOffset(if def ~= nil then def.size.Z else 2.2) * carryW
			end
		end
		if Stance.GRIP_SHOULDER[upperClass] and shoulderW > 0.001 then
			local def = heldDef(inputs)
			shoulder = Stance.shoulderOffset(if def ~= nil then def.size.Z else 2.2) * shoulderW
		end
		if carry ~= nil then
			shoulder = (shoulder or Vector3.zero) + carry
		end
		if upperClass == "pistol" then
			flip = Stance.pistolFlip(now - actor.drawAt) * upperW * (1 - aimW)
		end
	end
	local gripUp = Vector3.yAxis
	if barrelTorso ~= nil then
		-- Half raised, the gun is half way between the class's carry direction and the barrel.
		local barrelUp = torso:VectorToObjectSpace(Vector3.yAxis)
		local carryW = if gripDir ~= nil then upperW * (1 - aimW) * (1 - handRight) else 0
		local share = barrelW / (barrelW + carryW)
		if gripDir ~= nil and share < 1 then
			local mixed = gripDir:Lerp(barrelTorso, share)
			gripDir = if mixed.Magnitude > 1e-3 then mixed.Unit else barrelTorso
			gripUp = UP:Lerp(barrelUp, share)
		else
			gripDir, gripUp = barrelTorso, barrelUp
		end
		gripMix = barrelW + carryW
	end
	writeGrip(actor, char, gripDir, gripUp, gripMix, shoulder, flip, leftHanded)

	-- A long gun is held in both hands: now that the gun is where it will be this frame, the left hand goes on it.
	if isLong and not (hurt ~= nil and (hurt.rightArm or hurt.leftArm or hurt.crawl)) then
		local supportW = upperW * (1 - handLeft)
		local classPrev = actor.classPrev
		if classPrev ~= nil and not Stance.isLong(classPrev) then
			supportW *= Sampler.smooth(actor.classFade) -- from a handgun: the free hand comes up to it
		end
		local weld = actor.gripWeld
		local def = heldDef(inputs)
		if weld ~= nil and def ~= nil and supportW > 0.001 then
			local arm = actor.joints.rightArm
			local gun = arm.C0 * arm.Transform * arm.C1:Inverse() * weld.C0 * weld.C1:Inverse()
			local support = Stance.supportArm(gun, def.size.Z, Stance.PUMP_SLIDE * pumpW)
			writeJoint(actor, "leftArm", mixAngles(pose.leftArm or REST, support, supportW))
		end
	end
end

local function step(owner: Player?, char: Model, dummy: boolean, camPos: Vector3, now: number, dt: number)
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
		return
	end
	animate(actor, char, root :: BasePart, now, dt)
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
	RunService.PreSimulation:Connect(function(frameDt: number)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local camPos = camera.CFrame.Position
		local now = os.clock() -- clock for the attribute timestamps (ShotAt, ThrowAt, ... are os.clock)
		-- The engine's frame step (not a per-actor os.clock difference), so the clips advance with the frame.
		local dt = math.min(frameDt, MAX_DT)
		for _, other in Players:GetPlayers() do
			local char = other.Character
			if char ~= nil then
				-- One broken character must not stop the others, or the next frame's poses.
				local ok, err = pcall(step, other, char, false, camPos, now, dt)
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
			local ok, err = pcall(step, nil, dummy, true, camPos, now, dt)
			if not ok and not warned then
				warned = true
				warn(`[AnimController] {dummy.Name}: {err}`)
			end
		end
	end)
end

return AnimController
