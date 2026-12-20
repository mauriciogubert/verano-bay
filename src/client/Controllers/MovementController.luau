--!strict
-- MovementController (combat-movement plan, group A): sprint, slide, dive to prone, roll on
-- landing, vault and mantle for the local character. The decisions live in
-- Shared.Logic.Movement (a pure state machine); this file feeds it sensors and input every
-- PreSimulation and applies the physics of each state on enter, destroying it on exit:
--   Slide / Dive / Prone: PlatformStand + an AlignOrientation tilting the whole body (so the
--     replicated root CFrame matches what everyone sees) + a LinearVelocity in Plane mode.
--   Roll: the Humanoid stays upright; a short forward LinearVelocity (the spin is a pose).
--   Vault / Mantle: the root follows an arc with every part non-colliding.
--   Crouch: no physics at all. The Humanoid stays upright at crouch speed with jumping off;
--     the lowered body is drawn by the animation system from LocalMove.
-- Keys: Shift or L3 sprint, Q / R3 dive (a forward roll on the ground, a head-first dive in the air),
--   C / LeftCtrl / B crouch and slide, the normal jump key (JumpRequest).
-- Touch: SPRINT (toggle), DIVE and CROUCH buttons.
-- Attributes: sets LocalMove (LocalPlayer); reads Aiming, Downed, Jailed, StunnedUntil.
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

type VaultPlan = {
	p0: Vector3,
	p1: Vector3,
	dir: Vector3,
	kind: string,
	arc: number,
	height: number, -- obstacle height above the floor
}

type Rig = {
	attachment: Attachment,
	velocity: LinearVelocity,
	align: AlignOrientation?,
}

local SLIDE_PITCH = math.rad(70) -- pitched back, feet first
local DIVE_PITCH = math.rad(-80) -- pitched forward, hands first
local PRONE_PITCH = math.rad(-90) -- face down
local TILT_RAY = 4.5 -- ground check for the tilted states: the root sits low when lying down
local FORCE_PER_MASS = 800
local PRONE_DRAG = 60 -- studs/s^2 the dive momentum bleeds off in Prone
local MIN_VAULT_HEIGHT = 1.5

local MovementController = {}

local player = Players.LocalPlayer
local machine: Logic.State = Logic.newState()
local character: Model? = nil
local humanoid: Humanoid? = nil
local root: BasePart? = nil
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
local charConnections: { RBXScriptConnection } = {}

local sprintKey = false
local sprintToggle = false
local syncTouch: (() -> ())? = nil
local lastSeated = false
local crouchFlag = false
local diveFlag = false
local jumpFlag = false
local jumpHold = false -- true for the step after a jump press stood the player up from Crouch
local lastJumpRequest = -math.huge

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

local rig: Rig? = nil
local actionDir: Vector3 = -Vector3.zAxis
local slideEntry = 0
local rollEntry = 0
local diveSpeed = 0
local momentum = 0
local vaultPlan: VaultPlan? = nil
local pendingPlan: VaultPlan? = nil
local savedCollide: { [BasePart]: boolean } = {}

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

local function isTilted(name: string): boolean
	return name == "Slide" or name == "Dive" or name == "Prone"
end

local function isUpright(name: string): boolean
	return name == "Walk" or name == "Sprint" or name == "Roll" or name == "Crouch"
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
	-- A crouch cannot jump: JumpHeight is zeroed there and restored on every other state.
	if machine.name == "Crouch" or jumpHold then
		if h.JumpHeight ~= 0 then
			h.JumpHeight = 0
		end
	elseif baseJumpHeight > 0 and h.JumpHeight == 0 then
		h.JumpHeight = baseJumpHeight
	end
	if not isUpright(machine.name) then
		return
	end
	local speed = Config.walk
	if machine.name == "Sprint" then
		speed = Config.sprint
	elseif machine.name == "Crouch" then
		speed = Config.crouch.speed
		if player:GetAttribute("Aiming") == true then
			speed = math.min(speed, Config.aimWalk)
		end
	elseif player:GetAttribute("Aiming") == true then
		speed = Config.aimWalk
	end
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

local function buildRig(withAlign: boolean)
	destroyRig()
	local r = root
	if r == nil then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "MovementAttachment"
	attachment.Parent = r

	local force = math.max(r.AssemblyMass, 1) * FORCE_PER_MASS
	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "MovementVelocity"
	velocity.Attachment0 = attachment
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	velocity.PrimaryTangentAxis = Vector3.xAxis
	velocity.SecondaryTangentAxis = Vector3.zAxis
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.ForceLimitsEnabled = true
	velocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	velocity.MaxPlanarAxesForce = Vector2.new(force, force)
	velocity.PlaneVelocity = Vector2.zero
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

local function setTarget(dir: Vector3, pitch: number)
	local current = rig
	if current and current.align then
		current.align.CFrame = CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(pitch, 0, 0)
	end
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

-- Back upright: PlatformStand off and the Humanoid gets up. Skipped while Downed.
local function leaveTilt()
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
		h:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

local function cleanup()
	destroyRig()
	restoreCollide()
	leaveTilt()
	vaultPlan = nil
	pendingPlan = nil
end

-- Sensors ------------------------------------------------------------------------------

local function groundRay(): boolean
	local r = root
	if r == nil then
		return false
	end
	return Workspace:Raycast(r.Position, Vector3.new(0, -TILT_RAY, 0), castParams) ~= nil
end

-- Looks ahead for a wall to vault over or a ledge to mantle. Returns "none" or a plan.
local function scanVault(): (string, VaultPlan?)
	local r, h = root, humanoid
	if r == nil or h == nil then
		return "none", nil
	end
	local v = Config.vault
	local dir = flatUnit(h.MoveDirection) or flatUnit(r.CFrame.LookVector)
	if dir == nil then
		return "none", nil
	end
	local floor = Workspace:Raycast(r.Position, Vector3.new(0, -6, 0), castParams)
	if floor == nil then
		return "none", nil
	end
	local floorY = floor.Position.Y
	local rootToFloor = r.Position.Y - floorY

	local wall = Workspace:Raycast(Vector3.new(r.Position.X, floorY + 1, r.Position.Z), dir * v.reach, castParams)
	if wall == nil or math.abs(wall.Normal.Y) > 0.3 then
		return "none", nil
	end

	-- The top surface: a downward ray just inside the obstacle's near edge.
	local probe = wall.Position + dir * 0.4
	local topOrigin = Vector3.new(probe.X, floorY + v.mantleMaxHeight + 1, probe.Z)
	local top = Workspace:Raycast(topOrigin, Vector3.new(0, -(v.mantleMaxHeight + 1 - MIN_VAULT_HEIGHT), 0), castParams)
	if top == nil or top.Normal.Y < 0.7 then
		return "none", nil
	end
	local topY = top.Position.Y
	local height = topY - floorY

	-- Head room above the top.
	local blockedAbove = Workspace:Raycast(top.Position + Vector3.new(0, 0.1, 0), Vector3.new(0, 5.5, 0), castParams)
	if blockedAbove ~= nil then
		return "none", nil
	end

	local p0 = r.Position
	if height <= v.maxHeight then
		-- A thin obstacle can be vaulted: a ray back from beyond maxDepth must meet its far face.
		local farProbe = Vector3.new(wall.Position.X, topY - 0.3, wall.Position.Z) + dir * v.maxDepth
		local back = Workspace:Raycast(farProbe, -dir * v.maxDepth, castParams)
		if back ~= nil then
			local farFace = farProbe - dir * back.Distance
			local landXZ = farFace + dir * 1.6
			local ground = Workspace:Raycast(
				Vector3.new(landXZ.X, topY + 1, landXZ.Z),
				Vector3.new(0, -(height + 9), 0),
				castParams
			)
			if ground ~= nil then
				local p1 = Vector3.new(landXZ.X, ground.Position.Y + rootToFloor, landXZ.Z)
				local arc = math.max(1, topY + 2.5 - (p0.Y + p1.Y) / 2)
				return "vault", { p0 = p0, p1 = p1, dir = dir, kind = "vault", arc = arc, height = height }
			end
		end
	end
	local onTop = wall.Position + dir * 1.2
	local p1 = Vector3.new(onTop.X, topY + rootToFloor, onTop.Z)
	return "mantle", { p0 = p0, p1 = p1, dir = dir, kind = "mantle", arc = 0, height = height }
end

-- State enter / per-frame ----------------------------------------------------------------

local function enterState(from: string, to: string)
	local h, r = humanoid, root
	if h == nil or r == nil then
		return
	end
	destroyRig()
	if from == "Vault" then
		restoreCollide()
	end
	local holdsPlatform = to == "Slide" or to == "Dive" or to == "Prone" or to == "Vault"
	if not holdsPlatform then
		leaveTilt()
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
		setTarget(cameraYawDir(), PRONE_PITCH)
	elseif to == "Roll" then
		actionDir = flatUnit(h.MoveDirection) or flatUnit(vel) or look
		rollEntry = math.max(currentSpeed, Config.roll.speed)
		buildRig(false)
		setPlanar(actionDir, rollEntry)
	elseif to == "Vault" then
		local plan = pendingPlan
		pendingPlan = nil
		if plan == nil then
			machine = Logic.newState()
			cleanup()
			return
		end
		vaultPlan = plan
		setPlatformStand()
		table.clear(savedCollide)
		local c = character
		if c then
			for _, part in c:GetDescendants() do
				if part:IsA("BasePart") and part.CanCollide then
					savedCollide[part] = true
				end
			end
		end
	end
	applyWalkSpeed()
end

local function updateState(dt: number)
	local r, h = root, humanoid
	if r == nil or h == nil then
		return
	end
	local name = machine.name
	if name == "Slide" then
		local t = math.clamp(machine.timer / Config.slide.duration, 0, 1)
		setPlanar(actionDir, slideEntry + (Config.slide.endSpeed - slideEntry) * t)
	elseif name == "Dive" then
		setPlanar(actionDir, diveSpeed)
	elseif name == "Prone" then
		local facing = cameraYawDir()
		if machine.standing then
			setTarget(facing, 0)
			setPlanar(facing, 0)
		else
			setTarget(facing, PRONE_PITCH)
			momentum = math.max(0, momentum - PRONE_DRAG * dt)
			local move = h.MoveDirection
			local vx = move.X * Config.prone.crawl + actionDir.X * momentum
			local vz = move.Z * Config.prone.crawl + actionDir.Z * momentum
			local current = rig
			if current then
				current.velocity.PlaneVelocity = Vector2.new(vx, vz)
			end
		end
	elseif name == "Roll" then
		local t = math.clamp(machine.timer / Config.roll.duration, 0, 1)
		setPlanar(actionDir, rollEntry * (1 - (1 - Config.roll.carry) * t))
	elseif name == "Vault" then
		local plan = vaultPlan
		if plan == nil then
			return
		end
		local alpha = math.clamp(machine.timer / Logic.vaultDuration(machine), 0, 1)
		local pos: Vector3
		if plan.kind == "vault" then
			pos = plan.p0:Lerp(plan.p1, alpha) + Vector3.new(0, math.sin(math.pi * alpha) * plan.arc, 0)
		else
			local upA = math.clamp(alpha / 0.65, 0, 1)
			local fwdA = math.clamp((alpha - 0.4) / 0.6, 0, 1)
			pos = Vector3.new(
				plan.p0.X + (plan.p1.X - plan.p0.X) * fwdA,
				plan.p0.Y + (plan.p1.Y - plan.p0.Y) * upA,
				plan.p0.Z + (plan.p1.Z - plan.p0.Z) * fwdA
			)
		end
		r.CFrame = CFrame.lookAt(pos, pos + plan.dir)
		r.AssemblyLinearVelocity = Vector3.zero
		for part in savedCollide do
			part.CanCollide = false
		end
	end
end

local MENU_GUIS = { "ShopPanel", "Dealer", "Phone" }

local function isMenuOpen(): boolean
	if GuiService.SelectedObject ~= nil then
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

	local grounded: boolean
	if isTilted(machine.name) then
		grounded = groundRay()
	elseif machine.name == "Vault" then
		grounded = true
	else
		grounded = h.FloorMaterial ~= Enum.Material.Air or landedPending
	end
	local fall = if landedPending then landedFall else down
	if not grounded then
		prevDown = down
	end

	local input: Logic.Input = {
		sprint = sprintKey or sprintToggle,
		crouchPressed = crouchFlag,
		divePressed = diveFlag,
		jumpPressed = jumpFlag,
		moving = h.MoveDirection.Magnitude > 0.1,
		aiming = player:GetAttribute("Aiming") == true,
	}
	crouchFlag = false
	diveFlag = false
	jumpFlag = false
	-- The press that stands the player up must not also jump: keep JumpHeight at 0 through this step.
	jumpHold = machine.name == "Crouch" and input.jumpPressed

	local vaultKind = "none"
	local vaultHeight = 0
	pendingPlan = nil
	local canScan = input.jumpPressed and not blocked and grounded
	if canScan and (machine.name == "Walk" or machine.name == "Sprint") then
		local kind, plan = scanVault()
		vaultKind = kind
		pendingPlan = plan
		if plan then
			vaultHeight = plan.height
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
		vaultHeight = vaultHeight,
		blocked = blocked,
	}
	local _, events = Logic.step(machine, input, sensors, dt)
	landedPending = false

	local exiting = machine.name
	for _, event in events do
		local from = string.match(event, "^exit:(%a+)$")
		local to = string.match(event, "^enter:(%a+)$")
		if from then
			exiting = from
		elseif to then
			enterState(exiting, to)
		end
	end
	if blocked and machine.name == "Walk" and (rig ~= nil or platformOwned) then
		cleanup()
	end
	applyWalkSpeed()

	updateState(dt)

	if machine.name ~= localMove then
		localMove = machine.name
		-- Set before LocalMove, so AnimController picks the Mantle clip on the same change.
		if localMove == "Vault" then
			player:SetAttribute("LocalVaultKind", machine.vaultKind)
		end
		player:SetAttribute("LocalMove", localMove)
	end
	-- Coalesced send: only the latest state, at most once per SEND_INTERVAL, never the same twice.
	local now = os.clock()
	-- A mantle goes out as "Mantle" so other players see the ledge climb, not the short vault.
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
	jumpFlag = false
	jumpHold = false
	character = nil
	humanoid = nil
	root = nil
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
	local stateConn = h.StateChanged:Connect(function(old: Enum.HumanoidStateType, new: Enum.HumanoidStateType)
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
	dive.Activated:Connect(function()
		diveFlag = true
	end)
	local function sync()
		-- Hidden while seated: the car's own touch pedals sit in the same corner.
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch and not lastSeated
		sprint.Visible = touch
		crouch.Visible = touch
		dive.Visible = touch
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
	context.Sink = false
	local sprintAction = bindAction(context, "Sprint", { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 })
	local crouchAction = bindAction(context, "Crouch", { Enum.KeyCode.C, Enum.KeyCode.LeftControl })
	local padAction = bindAction(context, "CrouchPad", { Enum.KeyCode.ButtonB })
	local diveAction = bindAction(context, "Dive", { Enum.KeyCode.Q, Enum.KeyCode.ButtonR3 })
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
	end)
	padAction.Pressed:Connect(function()
		-- B backs out of a menu instead: a menu that hid itself this frame still counts as open.
		if not menuOpenLastFrame and GuiService.SelectedObject == nil then
			crouchFlag = true
		end
	end)
	UserInputService.JumpRequest:Connect(function()
		-- JumpRequest fires repeatedly while held: only the first request of a press counts.
		local now = os.clock()
		if now - lastJumpRequest > 0.2 then
			jumpFlag = true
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
