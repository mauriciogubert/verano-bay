--!strict
-- MovementController (combat-movement plan, group A; reference video 2): sprint, slide, dive to
-- prone, rolls, the ledge grab, wall run and sidestep for the local character. The decisions live in
-- Shared.Logic.Movement (a pure state machine); this file feeds it sensors and input every
-- PreSimulation and applies the physics of each state on enter, destroying it on exit:
--   Slide / Dive / Prone: PlatformStand + an AlignOrientation tilting the whole body (so the
--     replicated root CFrame matches what everyone sees) + a LinearVelocity in Plane mode. A slide
--     also stops every part but the root and torso colliding, so it fits under a 3-stud gap.
--     A dive landing turns the root upright at once (the clip carries the pitch); Prone lies
--     face-up and stands the root upright on the first frame of its get-up.
--   WallRun: PlatformStand + an upright AlignOrientation along the wall + a LinearVelocity in Vector
--     mode, which holds the height against gravity.
--   Roll / Sidestep: the Humanoid stays upright; a short LinearVelocity (the spin or lean is a pose).
--   Vault (the ledge grab): the root hangs, pulls up and moves onto the top with every part non-colliding.
--   Crouch: no physics at all. The Humanoid stays upright at crouch speed with jumping off;
--     the lowered body is drawn by the animation system from LocalMove.
-- Keys: Shift or L3 sprint, F / R3 dive (a forward roll on the ground, a head-first dive in the air;
--   held through the landing it rolls out), C / LeftCtrl / B crouch and slide, Space / ButtonA jump
--   (a second press in the air grabs a ledge or leaves a wall run), A or D twice quickly sidestep.
--   The jump also arrives through JumpRequest (the touch button).
-- Touch: SPRINT (toggle), DIVE (hold to roll out) and CROUCH buttons.
-- Attributes: sets LocalMove, LocalVaultKind, LocalWallSide, LocalStepSide (LocalPlayer); reads Aiming,
--   Downed, Jailed, StunnedUntil.
-- Never writes WalkSpeed while stunned, downed or seated, and never touches PlatformStand
-- while Downed (HealthService's ragdoll owns it then).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Movement)
local Logic = require(ReplicatedStorage.Shared.Logic.Movement)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Limbs = require(ReplicatedStorage.Shared.Logic.Limbs)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)

type ClimbPlan = {
	p0: Vector3, -- root where the grab started
	hang: Vector3, -- root hanging against the wall
	p1: Vector3, -- root standing on the top
	dir: Vector3, -- flat, into the wall
}

type Rig = {
	attachment: Attachment,
	velocity: LinearVelocity,
	align: AlignOrientation?,
}

local SLIDE_PITCH = math.rad(80) -- on the back, feet first
local DIVE_PITCH = math.rad(-80) -- pitched forward, hands first
local PRONE_PITCH = math.rad(90) -- on the back, feet along the travel direction (like SLIDE_PITCH)
local TILT_RAY = 4.5 -- ground check for the tilted states: the root sits low when lying down
local FORCE_PER_MASS = 800
-- A sidestep happens with no move key held, so the Humanoid brakes against it: 800 only reaches 5 studs/s.
local STEP_FORCE_PER_MASS = 3000
local PRONE_DRAG = 35 -- studs/s^2 the dive momentum bleeds off in Prone: from 30 it slides about 0.85 s
local JUMP_REPEAT = 0.1 -- JumpRequest repeats every frame while held: only a longer gap is a new press
local FORWARD_DOT = 0.5 -- "forward": the move direction within 60 degrees of the camera's look
-- "backward": the move direction more than 110 degrees from the camera's look (Aim's BACKPEDAL_DEG).
local BACK_DOT = math.cos(math.rad(110))
local WALL_COS = math.sin(math.rad(Config.wallRun.maxAngle)) -- most |normal . travel| a runnable wall has
-- Root distance from the wall during a wall run: the rolled body's wall-side foot just reaches the wall.
local WALL_GAP = 2.4
local WALL_PULL = 4 -- studs/s of sideways correction per stud off WALL_GAP
local WALL_PULL_MAX = 6
local SIDES = { 1, -1 }
local HANG_GAP = 0.7 -- root distance from the wall while hanging on a ledge
local HANG_HEAD_DROP = 0.8 -- the head centre hangs this far below the ledge top
local HANG_SNAP = 0.06 -- seconds to move from the grab point to the hang
-- The reference is over the top 0.2 s after the grab, so the root is on it well before vault.moveAfter.
local CLIMB_RISE_END = 0.22 -- seconds into the climb when the root reaches standing height on the top
local CLIMB_OVER_START = 0.14 -- seconds into the climb when the root starts moving onto the top
local CLIMB_OVER_END = 0.26 -- ...and is on it
local SLIDE_COLLIDERS: { [string]: boolean } = { HumanoidRootPart = true, Torso = true, LowerTorso = true }
local NO_COLLIDERS: { [string]: boolean } = {}

local MovementController = {}

local player = Players.LocalPlayer
local machine: Logic.State = Logic.newState()
local character: Model? = nil
local humanoid: Humanoid? = nil
local root: BasePart? = nil
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude
local charConnections: { RBXScriptConnection } = {}

local sprintKey = false
local sprintToggle = false
local syncTouch: (() -> ())? = nil
local lastSeated = false
local crouchFlag = false
local diveFlag = false
local diveKeyHeld = false
local diveTouchHeld = false
local jumpFlag = false
local jumpHold = false -- true for the step after a jump press stood the player up from Crouch
local lastJumpRequest = -math.huge
local lastJumpEdge = -math.huge
local stepFlag = 0 -- -1 / 1 for a double-tapped A / D, consumed by the next step
local stepDir: Vector3 = Vector3.xAxis -- the sidestep direction, fixed at the tap
local lastTapLeft = -math.huge
local lastTapRight = -math.huge

local SEND_INTERVAL = 0.15 -- the server allows 8 MoveState/s (burst 12)
local lastSent = "Walk"
local lastSendTime = -math.huge
local localMove = "Walk"
local menuOpenLastFrame = false
local baseJumpHeight = 0
local landedPending = false
local landedFall = 0
local prevDown = 0
local platformOwned = false
local currentSpeed = 0
local airJump = false -- airborne from a jump (or a wall jump): a wall run may start

local rig: Rig? = nil
local actionDir: Vector3 = -Vector3.zAxis
local slideEntry = 0
local rollEntry = 0
local diveSpeed = 0
local momentum = 0
local climbPlan: ClimbPlan? = nil
local pendingPlan: ClimbPlan? = nil
local savedCollide: { [BasePart]: boolean } = {}
local wallNormal: Vector3 = Vector3.xAxis -- the wall run's wall, out of the wall
local wallDistance = 0
local wallTravel: Vector3 = -Vector3.zAxis -- travel direction when the wall was found

local sprintButton: TextButton? = nil

local function refreshSprintButton()
	local b = sprintButton
	if b then
		b.BackgroundColor3 = if sprintToggle then Color3.fromRGB(255, 140, 0) else Color3.fromRGB(40, 44, 52)
	end
end

local function flatUnit(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 0.01 then
		return nil
	end
	return f.Unit
end

local function smooth(x: number): number
	local a = math.clamp(x, 0, 1)
	return a * a * (3 - 2 * a)
end

local function isTilted(name: string): boolean
	return name == "Slide" or name == "Dive" or name == "Prone"
end

local function isUpright(name: string): boolean
	return name == "Walk" or name == "Sprint" or name == "Roll" or name == "Crouch" or name == "Sidestep"
end

-- Prone after its root stood up: the get-up clip plays in place, with no walking or jumping.
local function isGettingUp(): boolean
	return machine.name == "Prone" and machine.standing
end

local function cameraYawDir(): Vector3
	local camera = Workspace.CurrentCamera
	if camera then
		local flat = flatUnit(camera.CFrame.LookVector)
		if flat then
			return flat
		end
	end
	return actionDir
end

-- Moving more than 110 degrees away from the camera's look (sprinting backward is slower).
local function movingBackward(h: Humanoid): boolean
	local move = h.MoveDirection
	return move.Magnitude > 0.1 and move.Unit:Dot(cameraYawDir()) < BACK_DOT
end

local function isBlocked(h: Humanoid): boolean
	if h.Health <= 0 or h.SeatPart ~= nil then
		return true
	end
	-- PlatformStand we did not set is the server's (stun or ragdoll): stay blocked until it lets go.
	if h.PlatformStand and not platformOwned then
		return true
	end
	if player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true then
		return true
	end
	local stunnedUntil = player:GetAttribute("StunnedUntil")
	return type(stunnedUntil) == "number" and stunnedUntil > Workspace:GetServerTimeNow()
end

-- Worn shoes speed up walking and sprinting (attribute SpeedMul), a soda sprinting (until SprintBoostUntil).
local SODA_BOOST = ((Items.list.soda.effect :: Items.Effect).boost :: number?) or 1

-- What the legs are still good for (Logic/Limbs): 1, less with a broken leg, a crawl with two.
local function legs(): number
	return Limbs.pace(tostring(character and character:GetAttribute("Broken") or ""))
end

local function gearSpeed(sprinting: boolean): number
	local shoes = player:GetAttribute("SpeedMul")
	local mul = if type(shoes) == "number" then shoes else 1
	local boosted = player:GetAttribute("SprintBoostUntil")
	if sprinting and type(boosted) == "number" and boosted > Workspace:GetServerTimeNow() then
		mul *= SODA_BOOST
	end
	return mul
end

-- Every frame while not blocked: WalkSpeed follows the state (upright states only) and a
-- zeroed JumpHeight goes back to its spawn value. Nothing is written while blocked.
local function applyWalkSpeed()
	local h = humanoid
	if h == nil then
		return
	end
	if isBlocked(h) then
		-- Jailed alone still walks at the normal speed, so a sprint or aim speed from before the
		-- bust (seated busts skip the reset) does not last the whole sentence.
		local stunnedUntil = player:GetAttribute("StunnedUntil")
		local stunned = type(stunnedUntil) == "number" and stunnedUntil > Workspace:GetServerTimeNow()
		if
			player:GetAttribute("Jailed") == true
			and player:GetAttribute("Downed") ~= true
			and h.Health > 0
			and h.SeatPart == nil
			and not h.PlatformStand
			and not stunned
			and math.abs(h.WalkSpeed - Config.walk) > 0.01
		then
			h.WalkSpeed = Config.walk
		end
		return
	end
	-- A crouch or a get-up cannot jump: JumpHeight is zeroed there and restored on every other state. The open
	-- inventory stands still the same way.
	local gettingUp = isGettingUp() or Modal.isOpen("Inventory")
	if machine.name == "Crouch" or jumpHold or gettingUp or legs() < 1 then
		if h.JumpHeight ~= 0 then
			h.JumpHeight = 0
		end
	elseif baseJumpHeight > 0 and h.JumpHeight == 0 then
		h.JumpHeight = baseJumpHeight
	end
	if not isUpright(machine.name) and not gettingUp then
		return
	end
	local speed = Config.walk * gearSpeed(false)
	if gettingUp then
		speed = 0
	elseif machine.name == "Sprint" then
		speed = (if movingBackward(h) then Config.sprintBack else Config.sprint) * gearSpeed(true)
	elseif machine.name == "Crouch" then
		speed = Config.crouch.speed
		if player:GetAttribute("Aiming") == true then
			speed = math.min(speed, Config.aimWalk)
		end
	elseif player:GetAttribute("Aiming") == true then
		speed = Config.aimWalk
	end
	speed *= legs()
	if math.abs(h.WalkSpeed - speed) > 0.01 then
		h.WalkSpeed = speed
	end
end

-- Rig ----------------------------------------------------------------------------------

local function destroyRig()
	local current = rig
	rig = nil
	if current == nil then
		return
	end
	if current.align then
		current.align:Destroy()
	end
	current.velocity:Destroy()
	current.attachment:Destroy()
end

-- `vector`: a full 3D velocity (it holds the height too); otherwise only X/Z and gravity still acts.
local function buildRig(withAlign: boolean, vector: boolean?, forcePerMass: number?)
	destroyRig()
	local r = root
	if r == nil then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "MovementAttachment"
	attachment.Parent = r

	local force = math.max(r.AssemblyMass, 1) * (forcePerMass or FORCE_PER_MASS)
	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "MovementVelocity"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.ForceLimitsEnabled = true
	if vector then
		velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		velocity.ForceLimitMode = Enum.ForceLimitMode.Magnitude
		velocity.MaxForce = force
		velocity.VectorVelocity = Vector3.zero
	else
		velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		velocity.PrimaryTangentAxis = Vector3.xAxis
		velocity.SecondaryTangentAxis = Vector3.zAxis
		velocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis
		velocity.MaxPlanarAxesForce = Vector2.new(force, force)
		velocity.PlaneVelocity = Vector2.zero
	end
	velocity.Parent = r

	local align: AlignOrientation? = nil
	if withAlign then
		local a = Instance.new("AlignOrientation")
		a.Name = "MovementAlign"
		a.Mode = Enum.OrientationAlignmentMode.OneAttachment
		a.Attachment0 = attachment
		a.RigidityEnabled = false
		a.Responsiveness = 40
		a.MaxTorque = 1e9
		a.MaxAngularVelocity = 60
		a.CFrame = r.CFrame.Rotation
		a.Parent = r
		align = a
	end
	rig = { attachment = attachment, velocity = velocity, align = align }
end

local function setPlanar(dir: Vector3, speed: number)
	local current = rig
	if current then
		current.velocity.PlaneVelocity = Vector2.new(dir.X * speed, dir.Z * speed)
	end
end

local function setVector(v: Vector3)
	local current = rig
	if current then
		current.velocity.VectorVelocity = v
	end
end

local function setTarget(dir: Vector3, pitch: number)
	local current = rig
	if current and current.align then
		current.align.CFrame = CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(pitch, 0, 0)
	end
end

-- Remembers every colliding part of the character except those named in `keep`; holdCollideOff
-- turns them off each frame (the Humanoid turns some back on) and restoreCollide puts them back.
local function saveCollide(keep: { [string]: boolean })
	table.clear(savedCollide)
	local c = character
	if c == nil then
		return
	end
	for _, part in c:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and not keep[part.Name] then
			savedCollide[part] = true
		end
	end
end

local function holdCollideOff()
	for part in savedCollide do
		part.CanCollide = false
	end
end

local function restoreCollide()
	for part, was in savedCollide do
		if part.Parent ~= nil then
			part.CanCollide = was
		end
	end
	table.clear(savedCollide)
end

local function setPlatformStand()
	local h = humanoid
	if h == nil or player:GetAttribute("Downed") == true then
		return
	end
	h.PlatformStand = true
	platformOwned = true
end

-- Back upright: PlatformStand off and the Humanoid gets up (or falls, `airborne`). Skipped while Downed.
local function leaveTilt(airborne: boolean?)
	if not platformOwned then
		return
	end
	platformOwned = false
	local h = humanoid
	local stunnedUntil = player:GetAttribute("StunnedUntil")
	local stunned = type(stunnedUntil) == "number" and stunnedUntil > Workspace:GetServerTimeNow()
	if h == nil or player:GetAttribute("Downed") == true or stunned then
		return
	end
	h.PlatformStand = false
	if h.Health > 0 and h.SeatPart == nil then
		h:ChangeState(if airborne then Enum.HumanoidStateType.Freefall else Enum.HumanoidStateType.GettingUp)
	end
end

local function cleanup()
	destroyRig()
	restoreCollide()
	leaveTilt()
	climbPlan = nil
	pendingPlan = nil
end

-- Sensors ------------------------------------------------------------------------------

-- Root height above the floor when standing (R6 has HipHeight 0: legs 2 + half the root 1).
local function standHeight(): number
	local h, r = humanoid, root
	if h == nil or r == nil or h.HipHeight <= 0 then
		return 3
	end
	return h.HipHeight + r.Size.Y / 2
end

local function groundRay(): boolean
	local r = root
	if r == nil then
		return false
	end
	return Workspace:Raycast(r.Position, Vector3.new(0, -TILT_RAY, 0), castParams) ~= nil
end

-- The floor's height under a lying root, or nil when there is none within TILT_RAY.
local function floorY(): number?
	local r = root
	if r == nil then
		return nil
	end
	local hit = Workspace:Raycast(r.Position, Vector3.new(0, -TILT_RAY, 0), castParams)
	return if hit then hit.Position.Y else nil
end

-- The wall run holds the body upright: ground is a little under the feet.
local function feetRay(): boolean
	local r = root
	if r == nil then
		return false
	end
	return Workspace:Raycast(r.Position, Vector3.new(0, -(standHeight() + 0.3), 0), castParams) ~= nil
end

local function somethingOverhead(): boolean
	local r = root
	if r == nil then
		return false
	end
	return Workspace:Raycast(r.Position, Vector3.new(0, Config.slide.headroom, 0), castParams) ~= nil
end

-- A wall to run on beside the root for travel along `travel`: side (-1 left, 1 right, 0 none),
-- its normal and its distance. `only` limits the check to one side (0: both, right first).
local function scanWall(travel: Vector3, only: number): (number, Vector3, number)
	local r = root
	if r == nil then
		return 0, Vector3.zero, 0
	end
	local w = Config.wallRun
	local right = travel:Cross(Vector3.yAxis)
	for _, side in SIDES do
		if only == 0 or only == side then
			local hit = Workspace:Raycast(r.Position, right * (side * w.reach), castParams)
			if hit and math.abs(hit.Normal.Y) < w.maxNormalY and math.abs(hit.Normal:Dot(travel)) <= WALL_COS then
				return side, hit.Normal, hit.Distance
			end
		end
	end
	return 0, Vector3.zero, 0
end

-- `travel` turned to run along the wall with this normal.
local function alongWall(travel: Vector3, normal: Vector3): Vector3
	return flatUnit(travel - normal * travel:Dot(normal)) or travel
end

-- Another player or NPC is never a ledge.
local function isCharacterPart(part: Instance): boolean
	local model = part:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end

-- True when a solid part fills the box. A raycast skips a part it starts inside, so the ledge scan
-- checks the climb target and the top ray's start with this.
local function solidIn(cframe: CFrame, size: Vector3): boolean
	for _, part in Workspace:GetPartBoundsInBox(cframe, size, overlapParams) do
		if part.CanCollide and not isCharacterPart(part) then
			return true
		end
	end
	return false
end

-- The ledge grab: a near-vertical wall just ahead whose top is near the head, with room on top.
local function scanLedge(): ClimbPlan?
	local r, h, c = root, humanoid, character
	if r == nil or h == nil or c == nil then
		return nil
	end
	local v = Config.vault
	local dir = flatUnit(h.MoveDirection) or cameraYawDir()
	local head = c:FindFirstChild("Head")
	local headY = if head and head:IsA("BasePart") then head.Position.Y else r.Position.Y + 1.5

	local wall = Workspace:Raycast(r.Position, dir * v.reach, castParams)
	if wall == nil or math.abs(wall.Normal.Y) > 0.3 or isCharacterPart(wall.Instance) then
		return nil
	end

	-- The top surface: a downward ray just inside the wall's face, from above the highest grab to the lowest.
	local probe = wall.Position + dir * 0.4
	local fromY = headY + v.maxAboveHead + 0.5
	local depth = v.maxAboveHead + 0.5 - v.minAboveHead
	local topFrom = Vector3.new(probe.X, fromY, probe.Z)
	if solidIn(CFrame.new(topFrom), Vector3.new(0.2, 0.2, 0.2)) then
		return nil -- the ray would start inside the wall and find a seam lower down
	end
	local top = Workspace:Raycast(topFrom, Vector3.new(0, -depth, 0), castParams)
	if top == nil or top.Normal.Y < 0.7 or top.Position.Y > headY + v.maxAboveHead or isCharacterPart(top.Instance) then
		return nil
	end
	local topY = top.Position.Y

	-- Room to stand on the top.
	if Workspace:Raycast(top.Position + Vector3.new(0, 0.1, 0), Vector3.new(0, v.headroom, 0), castParams) then
		return nil
	end

	local face = Vector3.new(wall.Position.X, 0, wall.Position.Z)
	local hangXZ = face - dir * HANG_GAP
	local onTop = face + dir * 1.2
	local hangY = topY - HANG_HEAD_DROP - (headY - r.Position.Y)
	-- The body must fit where the climb ends (feet just above the top, about 5 studs tall).
	if solidIn(CFrame.new(onTop.X, topY + 2.6, onTop.Z), Vector3.new(1.8, 4.6, 1)) then
		return nil
	end
	return {
		p0 = r.Position,
		hang = Vector3.new(hangXZ.X, hangY, hangXZ.Z),
		p1 = Vector3.new(onTop.X, topY + standHeight(), onTop.Z),
		dir = dir,
	}
end

-- State enter / per-frame ----------------------------------------------------------------

local function enterState(from: string, to: string)
	local h, r = humanoid, root
	if h == nil or r == nil then
		return
	end
	destroyRig()
	if from == "Vault" or from == "Slide" then
		restoreCollide()
	end
	local holdsPlatform = to == "Slide" or to == "Dive" or to == "Prone" or to == "Vault" or to == "WallRun"
	-- A dive landing on its feet or rolling out stands the root upright at once, in place and heading
	-- the same way: the animation carries the pitch from the plank, so there is no physical pop.
	local diveUp = from == "Dive" and not holdsPlatform and not isBlocked(h)
	if diveUp then
		r.CFrame = CFrame.lookAt(r.Position, r.Position + actionDir)
		r.AssemblyAngularVelocity = Vector3.zero
	end
	if not holdsPlatform then
		-- A dive's ground ray fires about 1.5 studs early: landing on the feet still falls the rest.
		leaveTilt(from == "WallRun" or (diveUp and to ~= "Roll"))
	end
	if diveUp and to ~= "Roll" then
		-- Keep the dive's travel; the Humanoid lands it.
		r.AssemblyLinearVelocity = actionDir * diveSpeed + Vector3.new(0, r.AssemblyLinearVelocity.Y, 0)
	end
	if from == "WallRun" then
		-- One wall run per jump: only a jump off (jumpOffWall) allows another before landing.
		airJump = false
	end
	local vel = r.AssemblyLinearVelocity
	local look = flatUnit(r.CFrame.LookVector) or -Vector3.zAxis

	if to == "Slide" then
		actionDir = flatUnit(vel) or look
		slideEntry = math.max(currentSpeed, Config.slide.minEntrySpeed) * Config.slide.boost
		setPlatformStand()
		buildRig(true)
		setTarget(actionDir, SLIDE_PITCH)
		setPlanar(actionDir, slideEntry)
		saveCollide(SLIDE_COLLIDERS)
		holdCollideOff()
	elseif to == "Dive" then
		local vertical = Config.dive.up
		if machine.diveKind == "air" then
			actionDir = flatUnit(h.MoveDirection) or flatUnit(vel) or look
			diveSpeed = math.max(currentSpeed, Config.dive.airForward)
			if vel.Y >= -Config.dive.keepFallSpeed then
				vertical = math.min(vel.Y + Config.dive.airUp, Config.dive.airMaxUp)
			else
				vertical = vel.Y
			end
		else
			if from ~= "Slide" then
				actionDir = flatUnit(vel) or look
			end
			diveSpeed = Config.dive.forward
		end
		setPlatformStand()
		buildRig(true)
		setTarget(actionDir, DIVE_PITCH)
		setPlanar(actionDir, diveSpeed)
		r.AssemblyLinearVelocity = actionDir * diveSpeed + Vector3.new(0, vertical, 0)
	elseif to == "Prone" then
		momentum = if from == "Dive" then math.min(currentSpeed, 30) else 0
		if from ~= "Dive" then
			actionDir = flatUnit(vel) or look
		end
		setPlatformStand()
		buildRig(true)
		-- Feet along the travel direction; the body does not turn with the camera.
		setTarget(actionDir, PRONE_PITCH)
	elseif to == "Roll" then
		actionDir = flatUnit(h.MoveDirection) or flatUnit(vel) or look
		rollEntry = math.max(currentSpeed, Config.roll.speed)
		buildRig(false)
		setPlanar(actionDir, rollEntry)
	elseif to == "Sidestep" then
		actionDir = stepDir
		buildRig(false, nil, STEP_FORCE_PER_MASS)
		setPlanar(actionDir, Logic.sidestepSpeed(0))
	elseif to == "WallRun" then
		actionDir = alongWall(wallTravel, wallNormal)
		local speed = Config.wallRun.speed
		setPlatformStand()
		buildRig(true, true)
		setTarget(actionDir, 0)
		setVector(actionDir * speed)
		r.AssemblyLinearVelocity = actionDir * speed
	elseif to == "Vault" then
		local plan = pendingPlan
		pendingPlan = nil
		if plan == nil then
			machine = Logic.newState()
			cleanup()
			return
		end
		climbPlan = plan
		setPlatformStand()
		saveCollide(NO_COLLIDERS)
		holdCollideOff()
		r.AssemblyLinearVelocity = Vector3.zero
	end
	applyWalkSpeed()
end

-- The jump off a wall run: up and away from the wall, keeping the run along it.
local function jumpOffWall()
	local r = root
	if r == nil then
		return
	end
	local w = Config.wallRun
	r.AssemblyLinearVelocity = actionDir * w.speed + wallNormal * w.jumpAway + Vector3.new(0, w.jumpUp, 0)
	airJump = true
end

-- Prone's get-up begins (the standUp event): the root stands upright at standing height on the spot,
-- facing the travel direction, and the Humanoid supports it at once. The get-up clip plays the
-- sit-up from the lying pose in place (WalkSpeed and JumpHeight stay 0 until Walk).
local function standUpFromProne()
	local h, r = humanoid, root
	if h == nil or r == nil or isBlocked(h) then
		return
	end
	local p = r.Position
	local floor = floorY()
	local at = Vector3.new(p.X, if floor then floor + standHeight() else p.Y, p.Z)
	destroyRig()
	r.CFrame = CFrame.lookAt(at, at + actionDir)
	r.AssemblyLinearVelocity = Vector3.zero
	r.AssemblyAngularVelocity = Vector3.zero
	leaveTilt()
	applyWalkSpeed()
end

-- Root position `t` seconds into the ledge climb: to the hang, hold, then up and over onto the top.
local function climbPosition(plan: ClimbPlan, t: number): Vector3
	local hangTime = Config.vault.hangTime
	if t < hangTime then
		return plan.p0:Lerp(plan.hang, smooth(t / HANG_SNAP))
	end
	local up = smooth((t - hangTime) / (CLIMB_RISE_END - hangTime))
	local over = smooth((t - CLIMB_OVER_START) / (CLIMB_OVER_END - CLIMB_OVER_START))
	return Vector3.new(
		plan.hang.X + (plan.p1.X - plan.hang.X) * over,
		plan.hang.Y + (plan.p1.Y - plan.hang.Y) * up,
		plan.hang.Z + (plan.p1.Z - plan.hang.Z) * over
	)
end

local function updateState(dt: number)
	local r, h = root, humanoid
	if r == nil or h == nil then
		return
	end
	local name = machine.name
	if name == "Slide" then
		setPlanar(actionDir, Logic.slideSpeed(slideEntry, machine.timer))
		holdCollideOff()
	elseif name == "Dive" then
		setPlanar(actionDir, diveSpeed)
	elseif name == "Prone" then
		-- Lying: no crawl, only the dive momentum sliding out. Standing: standUpFromProne already
		-- set the root upright and handed it to the Humanoid.
		if not machine.standing then
			setTarget(actionDir, PRONE_PITCH)
			momentum = math.max(0, momentum - PRONE_DRAG * dt)
			setPlanar(actionDir, momentum)
		end
	elseif name == "Roll" then
		local t = math.clamp(machine.timer / Config.roll.duration, 0, 1)
		setPlanar(actionDir, rollEntry * (1 - (1 - Config.roll.carry) * t))
	elseif name == "Sidestep" then
		setPlanar(actionDir, Logic.sidestepSpeed(machine.timer))
	elseif name == "WallRun" then
		-- Follow the wall as it turns and hold WALL_GAP from it; no vertical speed.
		actionDir = alongWall(actionDir, wallNormal)
		local pull = math.clamp((wallDistance - WALL_GAP) * WALL_PULL, -WALL_PULL_MAX, WALL_PULL_MAX)
		setTarget(actionDir, 0)
		setVector(actionDir * Config.wallRun.speed - wallNormal * pull)
	elseif name == "Vault" then
		local plan = climbPlan
		if plan == nil then
			return
		end
		local pos = climbPosition(plan, machine.timer)
		r.CFrame = CFrame.lookAt(pos, pos + plan.dir)
		r.AssemblyLinearVelocity = Vector3.zero
		holdCollideOff()
	end
end

local MENU_GUIS = { "ShopPanel", "Dealer" } -- the phone tells Modal

local function isMenuOpen(): boolean
	if GuiService.SelectedObject ~= nil or Modal.any("Wheel") then
		return true
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return false
	end
	for _, name in MENU_GUIS do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") then
			for _, child in gui:GetChildren() do
				if child:IsA("Frame") and child.Visible then
					return true
				end
			end
		end
	end
	return false
end

local function onPreSimulation(dt: number)
	menuOpenLastFrame = isMenuOpen()
	local h, r = humanoid, root
	if h == nil or r == nil or character == nil then
		return
	end
	local seated = h.SeatPart ~= nil
	if seated ~= lastSeated then
		lastSeated = seated
		if syncTouch then
			syncTouch()
		end
	end
	local blocked = isBlocked(h)
	local vel = r.AssemblyLinearVelocity
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	currentSpeed = speed
	local down = math.max(0, -vel.Y)
	local name = machine.name

	local grounded: boolean
	if isTilted(name) then
		grounded = groundRay()
	elseif name == "Vault" then
		grounded = true
	elseif name == "WallRun" then
		grounded = feetRay()
	else
		grounded = h.FloorMaterial ~= Enum.Material.Air or landedPending
	end
	local fall = if landedPending then landedFall else down
	if not grounded then
		prevDown = down
	end

	local move = h.MoveDirection
	local moving = move.Magnitude > 0.1
	if legs() < 1 then
		-- A broken leg: no running, jumping, diving or crouching.
		sprintToggle, crouchFlag, diveFlag, jumpFlag, stepFlag = false, name ~= "Walk" and crouchFlag, false, false, 0
	end
	local input: Logic.Input = {
		sprint = (sprintKey or sprintToggle) and legs() == 1,
		crouchPressed = crouchFlag,
		divePressed = diveFlag,
		jumpPressed = jumpFlag,
		moving = moving,
		aiming = player:GetAttribute("Aiming") == true,
		diveHeld = diveKeyHeld or diveTouchHeld,
		forward = moving and move.Unit:Dot(cameraYawDir()) > FORWARD_DOT,
		stepPressed = stepFlag,
	}
	crouchFlag = false
	diveFlag = false
	jumpFlag = false
	stepFlag = 0
	-- The press that stands the player up must not also jump: keep JumpHeight at 0 through this step.
	jumpHold = name == "Crouch" and input.jumpPressed

	-- The ledge grab: scanned only on a jump press in the air once grabAfter has passed.
	local vaultKind = "none"
	pendingPlan = nil
	local airTime = machine.airTime + dt
	if input.jumpPressed and not blocked and not grounded and airTime >= Config.vault.grabAfter then
		if name ~= "Vault" and name ~= "WallRun" then
			pendingPlan = scanLedge()
			if pendingPlan ~= nil then
				vaultKind = "mantle"
			end
		end
	end

	-- Wall run: keep checking the same side while running; look both ways after a sprint jump.
	local wallSide = 0
	if name == "WallRun" then
		local side, normal, distance = scanWall(actionDir, machine.wallSide)
		wallSide = side
		if side ~= 0 then
			wallNormal = normal
			wallDistance = distance
		end
	elseif
		(name == "Walk" or name == "Sprint")
		and airJump
		and not grounded
		and not blocked
		and input.sprint
		and input.forward == true
		and machine.wallRunCooldown <= 0
	then
		local travel = flatUnit(vel) or flatUnit(move)
		if travel then
			local side, normal, distance = scanWall(travel, 0)
			wallSide = side
			if side ~= 0 then
				wallNormal = normal
				wallDistance = distance
				wallTravel = travel
			end
		end
	end

	if blocked and sprintToggle then
		sprintToggle = false
		refreshSprintButton()
	end

	local sensors: Logic.Sensors = {
		grounded = grounded,
		speed = speed,
		fallSpeed = fall,
		vault = vaultKind,
		blocked = blocked,
		wallSide = wallSide,
		overhead = name == "Slide" and somethingOverhead(),
	}
	local _, events = Logic.step(machine, input, sensors, dt)
	landedPending = false

	local exiting = machine.name
	local wallJump = false
	for _, event in events do
		local from = string.match(event, "^exit:(%a+)$")
		local to = string.match(event, "^enter:(%a+)$")
		if event == "wallJump" then
			wallJump = true
		elseif event == "standUp" then
			standUpFromProne()
		elseif from then
			exiting = from
		elseif to then
			enterState(exiting, to)
		end
	end
	if wallJump then
		jumpOffWall()
	end
	if blocked and machine.name == "Walk" and (rig ~= nil or platformOwned) then
		cleanup()
	end
	applyWalkSpeed()

	updateState(dt)

	if machine.name ~= localMove then
		localMove = machine.name
		-- Set before LocalMove, so AnimController reads them on the same change.
		if localMove == "Vault" then
			player:SetAttribute("LocalVaultKind", machine.vaultKind)
		elseif localMove == "Sidestep" then
			player:SetAttribute("LocalStepSide", machine.stepSide)
		end
		local side = if localMove == "WallRun" then machine.wallSide else 0
		if player:GetAttribute("LocalWallSide") ~= side then
			player:SetAttribute("LocalWallSide", side)
		end
		player:SetAttribute("LocalMove", localMove)
	end
	-- Coalesced send: only the latest state, at most once per SEND_INTERVAL, never the same twice.
	local now = os.clock()
	-- A ledge climb goes out as "Mantle" so other players see the climb clip.
	local wire = if machine.name == "Vault" and machine.vaultKind == "mantle" then "Mantle" else machine.name
	if wire ~= lastSent and now - lastSendTime >= SEND_INTERVAL then
		lastSent = wire
		lastSendTime = now
		Net.fireServer("MoveState", lastSent)
	end
end

-- Character lifecycle -----------------------------------------------------------------------

local function detach()
	for _, c in charConnections do
		c:Disconnect()
	end
	table.clear(charConnections)
	cleanup()
	machine = Logic.newState()
	lastSent = "Walk"
	localMove = "Walk"
	landedPending = false
	prevDown = 0
	sprintToggle = false
	refreshSprintButton()
	crouchFlag = false
	diveFlag = false
	diveTouchHeld = false
	jumpFlag = false
	jumpHold = false
	stepFlag = 0
	airJump = false
	character = nil
	humanoid = nil
	root = nil
	player:SetAttribute("LocalWallSide", 0)
	player:SetAttribute("LocalMove", "Walk")
end

local function attach(c: Model)
	local h = c:WaitForChild("Humanoid", 10) :: Humanoid?
	local r = c:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if h == nil or r == nil or player.Character ~= c then
		return
	end
	detach()
	character = c
	humanoid = h
	root = r
	baseJumpHeight = h.JumpHeight
	castParams.FilterDescendantsInstances = { c }
	overlapParams.FilterDescendantsInstances = { c }
	local stateConn = h.StateChanged:Connect(function(old: Enum.HumanoidStateType, new: Enum.HumanoidStateType)
		if new == Enum.HumanoidStateType.Jumping then
			airJump = true
		elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			airJump = false
		end
		if old == Enum.HumanoidStateType.Freefall and new == Enum.HumanoidStateType.Landed then
			landedPending = true
			landedFall = prevDown
		end
	end)
	table.insert(charConnections, stateConn)
	local diedConn = h.Died:Connect(function()
		machine = Logic.newState()
		cleanup()
	end)
	table.insert(charConnections, diedConn)
end

-- Input and touch UI ----------------------------------------------------------------------------

local function bindAction(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	return action
end

-- One jump press from any source. The key action and JumpRequest both report the same press, a
-- frame or so apart: only the first counts.
local function jumpEdge()
	local now = os.clock()
	if now - lastJumpEdge > JUMP_REPEAT then
		jumpFlag = true
		lastJumpEdge = now
	end
end

-- A or D: the second tap of the same key within the window sidesteps that way, relative to the
-- camera's right at this moment.
local function onStepTap(side: number)
	local now = os.clock()
	local last = if side < 0 then lastTapLeft else lastTapRight
	local stamp = now
	if Logic.isDoubleTap(last, now) then
		local camera = Workspace.CurrentCamera
		local right = if camera then flatUnit(camera.CFrame.RightVector) else nil
		stepDir = (right or Vector3.xAxis) * side
		stepFlag = side
		stamp = -math.huge -- a third tap starts a new pair
	end
	if side < 0 then
		lastTapLeft = stamp
	else
		lastTapRight = stamp
	end
end

local function isPress(io: InputObject): boolean
	return io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1
end

local function makeButton(gui: ScreenGui, name: string, text: string, pos: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(64, 64)
	b.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
	b.BackgroundTransparency = 0.25
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = b
	b.Parent = gui
	return b
end

local function buildTouchGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MovementControls"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	-- Bottom-right, above the default jump button and left of the weapon buttons.
	local sprint = makeButton(gui, "Sprint", "SPRINT", UDim2.new(1, -250, 1, -210))
	local crouch = makeButton(gui, "Crouch", "CROUCH", UDim2.new(1, -250, 1, -130))
	local dive = makeButton(gui, "Dive", "DIVE", UDim2.new(1, -330, 1, -170))
	sprintButton = sprint
	sprint.Activated:Connect(function()
		sprintToggle = not sprintToggle
		refreshSprintButton()
	end)
	crouch.Activated:Connect(function()
		crouchFlag = true
	end)
	-- DIVE acts on touch-down and counts as held until the finger lifts (held through a landing: roll out).
	dive.InputBegan:Connect(function(io: InputObject)
		if isPress(io) then
			diveFlag = true
			diveTouchHeld = true
		end
	end)
	dive.InputEnded:Connect(function(io: InputObject)
		if isPress(io) then
			diveTouchHeld = false
		end
	end)
	local function sync()
		-- Hidden while seated: the car's own touch pedals sit in the same corner.
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch and not lastSeated
		sprint.Visible = touch
		crouch.Visible = touch
		dive.Visible = touch
		if not touch then
			diveTouchHeld = false
		end
	end
	syncTouch = sync
	sync()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(sync)
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function setup()
	local context = Instance.new("InputContext")
	context.Name = "Movement"
	context.Priority = 500
	-- Sink stays off: the default controls still need Space, A and D (and every other key here).
	context.Sink = false
	local sprintAction = bindAction(context, "Sprint", { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 })
	local crouchAction = bindAction(context, "Crouch", { Enum.KeyCode.C, Enum.KeyCode.LeftControl })
	local padAction = bindAction(context, "CrouchPad", { Enum.KeyCode.ButtonB })
	local diveAction = bindAction(context, "Dive", { Enum.KeyCode.Q, Enum.KeyCode.ButtonR3 })
	local jumpAction = bindAction(context, "Jump", { Enum.KeyCode.Space, Enum.KeyCode.ButtonA })
	local stepLeftAction = bindAction(context, "StepLeft", { Enum.KeyCode.A })
	local stepRightAction = bindAction(context, "StepRight", { Enum.KeyCode.D })
	context.Parent = player

	sprintAction.Pressed:Connect(function()
		sprintKey = true
	end)
	sprintAction.Released:Connect(function()
		sprintKey = false
	end)
	crouchAction.Pressed:Connect(function()
		crouchFlag = true
	end)
	diveAction.Pressed:Connect(function()
		diveFlag = true
		diveKeyHeld = true
	end)
	diveAction.Released:Connect(function()
		diveKeyHeld = false
	end)
	padAction.Pressed:Connect(function()
		-- B backs out of a menu instead: a menu that hid itself this frame still counts as open.
		if not menuOpenLastFrame and GuiService.SelectedObject == nil then
			crouchFlag = true
		end
	end)
	jumpAction.Pressed:Connect(jumpEdge)
	stepLeftAction.Pressed:Connect(function()
		onStepTap(-1)
	end)
	stepRightAction.Pressed:Connect(function()
		onStepTap(1)
	end)
	UserInputService.JumpRequest:Connect(function()
		-- JumpRequest fires repeatedly while held: only the first request of a press counts.
		local now = os.clock()
		if now - lastJumpRequest > JUMP_REPEAT then
			jumpEdge()
		end
		lastJumpRequest = now
	end)
	player:GetAttributeChangedSignal("Aiming"):Connect(applyWalkSpeed)
	RunService.PreSimulation:Connect(onPreSimulation)

	player.CharacterRemoving:Connect(detach)
	player.CharacterAdded:Connect(function(c: Model)
		task.spawn(attach, c)
	end)
	local existing = player.Character
	if existing then
		task.spawn(attach, existing)
	end
	task.spawn(function()
		local ok, err = pcall(buildTouchGui)
		if not ok then
			warn(`[MovementController] touch buttons failed: {err}`)
		end
	end)
end

function MovementController:Start()
	local ok, err = pcall(setup)
	if not ok then
		warn(`[MovementController] setup failed: {err}`)
	end
end

return MovementController
