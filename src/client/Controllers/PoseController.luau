--!strict
-- PoseController (combat-movement plan, Group B): procedural limb poses for every nearby
-- character, written as Transform offsets in RunService.PreSimulation (never C0/C1).
--   Armed:  one-handed P9 / STUN raise the right arm to the aim; two-handed MX / R12 / K7 bring both
--           arms toward a point ahead; the neck follows half the aim pitch.
--   Moving: Sprint leans and lowers the gun, Slide lifts the legs, Dive and Prone stretch the arms
--           forward, Roll spins the RootJoint a full turn forward in half a second.
-- The local player reads LocalMove / LocalAimPitch / LocalShotAt (player attributes set by
-- MovementController and WeaponController); other players are read from their character's
-- MoveState / AimPitch attributes (set by MovementService).
-- Limb offsets are worked out against the animator's own rotation, so a limb ends at the same
-- angle whether or not the default animations are moving it.
-- R6 joint maths (Motor6D C0 rotations): rotation about a shoulder or hip joint's Z axis raises
-- the right limb forward and lowers the left one, so left joints use the opposite sign; the Neck
-- and RootJoint pitch about their X axis (positive = forward for RootJoint, looking down for Neck).
-- R15 joint maths (joints named LeftShoulder, Root and so on, frames with roughly identity rotation):
-- rotation about X raises a shoulder or hip forward on both sides, positive X on the Neck looks up,
-- and negative X on Root tilts the torso forward.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

type Joint = Motor6D | AnimationConstraint
type Entry = { lastWritten: CFrame, lastBase: CFrame }
type Rig = {
	humanoid: Humanoid,
	animator: Animator?,
	neck: Joint,
	leftShoulder: Joint,
	rightShoulder: Joint,
	leftHip: Joint,
	rightHip: Joint,
	root: Joint,
	r15: boolean,
	entries: { [Joint]: Entry },
	state: string,
	stateSince: number,
}

local RANGE = 150 -- studs from the camera
local RETRY_SECONDS = 1 -- between rig searches for a character that lacks the joints
local RECENT_SHOT_SECONDS = 0.4
local SPRINT_LEAN = math.rad(10)
local ROLL_SECONDS = 0.5
local SLIDE_BODY_PITCH = math.rad(70) -- MovementController tilts a sliding body back this far
local TWO_HAND_YAW = 0.45 -- radians each arm turns inward
local MAX_RAISE_DELTA = 3.5
local STRETCH_RAISE = 2.7 -- arms ahead of a body lying face down
local LOWERED_ONE_HAND = 0.7
local LOWERED_TWO_HAND = 0.9

local ONE_HANDED: { [string]: boolean } = { P9 = true, STUN = true }
local TWO_HANDED: { [string]: boolean } = { MX = true, R12 = true, K7 = true }

local PoseController = {}

local player = Players.LocalPlayer
local rigs: { [Model]: Rig } = setmetatable({}, { __mode = "k" }) :: any
local retryAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local throttleSupport: { [Animator]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function findJoint(char: Model, name: string): Joint?
	local inst = char:FindFirstChild(name, true)
	if inst and (inst:IsA("Motor6D") or inst:IsA("AnimationConstraint")) then
		return (inst :: any) :: Joint
	end
	return nil
end

local function buildRig(char: Model): Rig?
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local neck = findJoint(char, "Neck")
	local leftShoulder = findJoint(char, "Left Shoulder") or findJoint(char, "LeftShoulder")
	local rightShoulder = findJoint(char, "Right Shoulder") or findJoint(char, "RightShoulder")
	local leftHip = findJoint(char, "Left Hip") or findJoint(char, "LeftHip")
	local rightHip = findJoint(char, "Right Hip") or findJoint(char, "RightHip")
	local root = findJoint(char, "RootJoint") or findJoint(char, "Root")
	if humanoid == nil or neck == nil or leftShoulder == nil or rightShoulder == nil then
		return nil
	end
	if leftHip == nil or rightHip == nil or root == nil then
		return nil
	end
	return {
		humanoid = humanoid,
		animator = humanoid:FindFirstChildOfClass("Animator"),
		neck = neck,
		leftShoulder = leftShoulder,
		rightShoulder = rightShoulder,
		leftHip = leftHip,
		rightHip = rightHip,
		root = root,
		r15 = root.Name == "Root",
		entries = {},
		state = "Walk",
		stateSince = os.clock(),
	}
end

local function rigValid(rig: Rig): boolean
	return rig.root.Parent ~= nil
		and rig.neck.Parent ~= nil
		and rig.leftShoulder.Parent ~= nil
		and rig.rightShoulder.Parent ~= nil
		and rig.leftHip.Parent ~= nil
		and rig.rightHip.Parent ~= nil
end

local function rigFor(char: Model, now: number): Rig?
	local rig = rigs[char]
	if rig ~= nil then
		if rigValid(rig) then
			return rig
		end
		rigs[char] = nil
	end
	local retry = retryAt[char]
	if retry ~= nil and now < retry then
		return nil
	end
	rig = buildRig(char)
	if rig == nil then
		retryAt[char] = now + RETRY_SECONDS
		return nil
	end
	rigs[char] = rig
	return rig
end

-- The animator's own Transform for this frame: ours is only ever on top of it. When the joint
-- still holds what we wrote last frame the animator did not rewrite it, so use the base we saved.
local function baseOf(entries: { [Joint]: Entry }, joint: Joint): CFrame
	local entry = entries[joint]
	local current = joint.Transform
	if entry ~= nil and current == entry.lastWritten then
		return entry.lastBase
	end
	return current
end

local function commit(entries: { [Joint]: Entry }, joint: Joint, base: CFrame, offset: CFrame)
	joint.Transform = offset * base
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
local function release(entries: { [Joint]: Entry }, joint: Joint)
	local entry = entries[joint]
	if entry == nil then
		return
	end
	if joint.Transform == entry.lastWritten then
		joint.Transform = entry.lastBase
	end
	entries[joint] = nil
end

local function releaseAll(rig: Rig)
	release(rig.entries, rig.neck)
	release(rig.entries, rig.leftShoulder)
	release(rig.entries, rig.rightShoulder)
	release(rig.entries, rig.leftHip)
	release(rig.entries, rig.rightHip)
	release(rig.entries, rig.root)
end

-- Offset that leaves a shoulder or hip raised `target` radians forward (0 = hanging down),
-- turned `yawIn` radians inward. sign is +1 for right-side joints, -1 for left-side joints.
local function raiseOffset(base: CFrame, sign: number, target: number, yawIn: number, r15: boolean): CFrame
	local rx, _, rz = base:ToEulerAnglesXYZ()
	if r15 then
		-- Same raise direction on both sides; the yaw is applied after the raise, as for R6.
		local r15Delta = math.clamp(target - rx, -MAX_RAISE_DELTA, MAX_RAISE_DELTA)
		return CFrame.Angles(0, sign * yawIn, 0) * CFrame.Angles(r15Delta, 0, 0)
	end
	local delta = math.clamp(sign * target - rz, -MAX_RAISE_DELTA, MAX_RAISE_DELTA)
	return CFrame.Angles(0, sign * yawIn, 0) * CFrame.Angles(0, 0, delta)
end

local function limb(rig: Rig, joint: Joint, sign: number, target: number?, yawIn: number)
	if target == nil then
		release(rig.entries, joint)
		return
	end
	local base = baseOf(rig.entries, joint)
	local clamped = math.clamp(target, 0.2, math.pi - 0.1)
	commit(rig.entries, joint, base, raiseOffset(base, sign, clamped, yawIn, rig.r15))
end

local function plain(rig: Rig, joint: Joint, offset: CFrame?)
	if offset == nil then
		release(rig.entries, joint)
		return
	end
	commit(rig.entries, joint, baseOf(rig.entries, joint), offset)
end

local function weaponClass(char: Model): string?
	local tool = char:FindFirstChildOfClass("Tool")
	if tool == nil then
		return nil
	end
	local id = tool:GetAttribute("WeaponId")
	if type(id) ~= "string" then
		return nil
	end
	if ONE_HANDED[id] then
		return "one"
	elseif TWO_HANDED[id] then
		return "two"
	end
	return nil
end

-- Animator.EvaluationThrottled may not exist: probe it once per animator, inside a pcall.
local function throttled(rig: Rig): boolean
	local animator = rig.animator
	if animator == nil or animator.Parent == nil then
		animator = rig.humanoid:FindFirstChildOfClass("Animator")
		rig.animator = animator
		if animator == nil then
			return false
		end
	end
	local supported = throttleSupport[animator]
	if supported == nil then
		supported = (pcall(function()
			return (animator :: any).EvaluationThrottled
		end))
		throttleSupport[animator] = supported
	end
	if not supported then
		return false
	end
	return (animator :: any).EvaluationThrottled == true
end

local function pose(owner: Player, char: Model, rig: Rig, now: number)
	local isLocal = owner == player
	local stateValue: any
	local pitchValue: any
	local shotAt: any = nil
	if isLocal then
		stateValue = player:GetAttribute("LocalMove")
		pitchValue = player:GetAttribute("LocalAimPitch")
		shotAt = player:GetAttribute("LocalShotAt")
	else
		stateValue = char:GetAttribute("MoveState")
		pitchValue = char:GetAttribute("AimPitch")
		shotAt = char:GetAttribute("FxShotAt")
	end
	local state = if type(stateValue) == "string" then stateValue else "Walk"
	local pitch = if type(pitchValue) == "number" then math.clamp(pitchValue, -1.5, 1.5) else 0
	if rig.state ~= state then
		rig.state = state
		rig.stateSince = now
	end
	local recentShot = type(shotAt) == "number" and now - shotAt < RECENT_SHOT_SECONDS
	local class = weaponClass(char)

	-- Arms.
	local rightRaise: number? = nil
	local leftRaise: number? = nil
	local yawIn = 0
	local tilt = if state == "Slide" then SLIDE_BODY_PITCH else 0
	local lowered = state == "Sprint" and not recentShot
	if state == "Dive" or state == "Prone" then
		rightRaise, leftRaise = STRETCH_RAISE, STRETCH_RAISE
	elseif state == "Roll" then
		rightRaise, leftRaise = nil, nil
	elseif class == "one" then
		rightRaise = if lowered then LOWERED_ONE_HAND else math.pi / 2 + pitch + tilt
	elseif class == "two" then
		local raise = if lowered then LOWERED_TWO_HAND else math.pi / 2 + pitch + tilt
		rightRaise, leftRaise, yawIn = raise, raise, TWO_HAND_YAW
	end
	limb(rig, rig.rightShoulder, 1, rightRaise, yawIn)
	limb(rig, rig.leftShoulder, -1, leftRaise, yawIn)

	-- Legs.
	if state == "Slide" then
		limb(rig, rig.rightHip, 1, 0.5, 0)
		limb(rig, rig.leftHip, -1, 0.9, 0)
	else
		limb(rig, rig.rightHip, 1, nil, 0)
		limb(rig, rig.leftHip, -1, nil, 0)
	end

	-- Neck follows half the aim pitch while the body is upright.
	local upright = state == "Walk" or state == "Sprint" or state == "Vault"
	if class ~= nil and upright and math.abs(pitch) > 0.01 then
		local neckPitch = if rig.r15 then pitch / 2 else -pitch / 2
		plain(rig, rig.neck, CFrame.Angles(neckPitch, 0, 0))
	else
		plain(rig, rig.neck, nil)
	end

	-- Root: sprint lean or the roll spin.
	local rootOffset: CFrame? = nil
	if state == "Sprint" then
		rootOffset = CFrame.Angles(if rig.r15 then -SPRINT_LEAN else SPRINT_LEAN, 0, 0)
	elseif state == "Roll" then
		local progress = math.clamp((now - rig.stateSince) / ROLL_SECONDS, 0, 1)
		local spin = 2 * math.pi * progress
		rootOffset = CFrame.Angles(if rig.r15 then -spin else spin, 0, 0)
	end
	plain(rig, rig.root, rootOffset)
end

local function step(owner: Player, char: Model, camPos: Vector3, now: number)
	local rig = rigFor(char, now)
	if rig == nil then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local skip = root == nil
		or not root:IsA("BasePart")
		or (root.Position - camPos).Magnitude > RANGE
		or owner:GetAttribute("Downed") == true
		or rig.humanoid.Health <= 0
		or throttled(rig)
	if skip then
		releaseAll(rig)
		return
	end
	pose(owner, char, rig, now)
end

function PoseController:Start()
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
				local ok, err = pcall(step, other, char, camPos, now)
				if not ok and not warned then
					warned = true
					warn(`[PoseController] {other.Name}: {err}`)
				end
			end
		end
	end)
end

return PoseController
