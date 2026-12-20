--!strict
-- CameraFeelController (docs/plans/video-look.md): the on-foot camera feel. Owns the field of view and the zoom
-- distance on foot, and bends the default camera's CFrame once a frame: dutch roll that follows turns, strafes
-- and slides, a camera that trails the body, a push-in and a small kick while firing. A soft depth of field and a
-- blur in turns and hard sprints sit under the other post effects.
-- Reads Player attributes: LocalMove, Aiming, Scoped, LocalShotAt, Downed. Idle while seated, downed, dead or
-- when another controller owns the camera (CameraType not Custom).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Camera)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local Aim = require(ReplicatedStorage.Shared.Logic.Aim)
local CameraFeel = require(ReplicatedStorage.Shared.Logic.CameraFeel)

local STEP_NAME = "VeranoCameraFeel"
local YAW_RATE_TAU = 0.05
local BLUR_TAU = 0.08
local MIN_DT = 1 / 240

local CameraFeelController = {}

local player = Players.LocalPlayer
local rng = Random.new()

local active = false
local savedZoomMin = 0.5
local savedZoomMax = 128
local zoom = Config.zoomNormal
local roll = 0
local yawRate = 0
local lastYaw = 0
local haveYaw = false
local smoothed = Vector3.zero
local kickPitch = 0
local kickYaw = 0
-- The kick already turned into the camera. The default camera takes its next look direction from the camera
-- CFrame, so a kick written whole every frame would pile up; only the change since last frame is written.
local appliedPitch = 0
local appliedYaw = 0
local lastShotAt: number? = nil
local sprintTime = 0

local dof: DepthOfFieldEffect
local blur: BlurEffect

local function buildEffects()
	local existingDof = Lighting:FindFirstChild("FeelDof")
	if existingDof and existingDof:IsA("DepthOfFieldEffect") then
		dof = existingDof
	else
		dof = Instance.new("DepthOfFieldEffect")
		dof.Name = "FeelDof"
		dof.Parent = Lighting
	end
	dof.FarIntensity = Config.dof.farIntensity
	dof.FocusDistance = Config.dof.focusDistance
	dof.InFocusRadius = Config.dof.inFocusRadius
	dof.NearIntensity = Config.dof.nearIntensity
	local existingBlur = Lighting:FindFirstChild("FeelBlur")
	if existingBlur and existingBlur:IsA("BlurEffect") then
		blur = existingBlur
	else
		blur = Instance.new("BlurEffect")
		blur.Name = "FeelBlur"
		blur.Size = 0
		blur.Parent = Lighting
	end
end

local function writeZoom(value: number)
	if
		math.abs(value - player.CameraMaxZoomDistance) < 1e-3
		and math.abs(value - player.CameraMinZoomDistance) < 1e-3
	then
		return
	end
	if value > player.CameraMaxZoomDistance then
		player.CameraMaxZoomDistance = value
		player.CameraMinZoomDistance = value
	else
		player.CameraMinZoomDistance = value
		player.CameraMaxZoomDistance = value
	end
end

-- Leaves the camera's zoom limits as they were and clears the screen effects.
local function deactivate()
	if not active then
		return
	end
	active = false
	haveYaw = false
	lastShotAt = nil
	roll = 0
	yawRate = 0
	kickPitch = 0
	kickYaw = 0
	appliedPitch = 0
	appliedYaw = 0
	sprintTime = 0
	player.CameraMaxZoomDistance = savedZoomMax
	player.CameraMinZoomDistance = savedZoomMin
	blur.Size = 0
end

local function equippedRecoil(char: Model): number
	local tool = char:FindFirstChildOfClass("Tool")
	local id = if tool then tool:GetAttribute("WeaponId") else nil
	if type(id) == "string" then
		local def = Weapons.list[id]
		if def then
			return def.recoilDeg
		end
	end
	return 1
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local char = player.Character
	local humanoid = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if
		camera == nil
		or char == nil
		or humanoid == nil
		or root == nil
		or not root:IsA("BasePart")
		or humanoid.Health <= 0
		or humanoid.SeatPart ~= nil
		or camera.CameraType ~= Enum.CameraType.Custom
		or player:GetAttribute("Downed") == true
	then
		-- Downed, dead or seated: ease the field of view home. A scripted camera (driving) owns it itself.
		if camera ~= nil and camera.CameraType == Enum.CameraType.Custom then
			local ease = math.min(1, math.max(dt, MIN_DT) * Config.fovSpeed)
			camera.FieldOfView += (Config.baseFov - camera.FieldOfView) * ease
		end
		deactivate()
		return
	end
	dt = math.max(dt, MIN_DT)

	if not active then
		active = true
		savedZoomMin = player.CameraMinZoomDistance
		savedZoomMax = player.CameraMaxZoomDistance
		zoom = Config.zoomNormal
		smoothed = root.Position
		local shot = player:GetAttribute("LocalShotAt")
		lastShotAt = if type(shot) == "number" then shot else nil
	end

	-- (a) Camera yaw rate, degrees per second, positive when the camera turns left.
	local look = camera.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	if haveYaw then
		local rate = math.deg(Aim.angleDiff(lastYaw, yaw)) / dt
		yawRate = CameraFeel.damp(yawRate, rate, dt, YAW_RATE_TAU)
	else
		yawRate = 0
	end
	lastYaw = yaw
	haveYaw = true

	-- (b) Movement state and velocity.
	local moveAttr = player:GetAttribute("LocalMove")
	local state = if type(moveAttr) == "string" then moveAttr else "Walk"
	local velocity = root.AssemblyLinearVelocity
	local speed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local right = camera.CFrame.RightVector
	local rightFlat = Vector3.new(right.X, 0, right.Z)
	local strafe = 0
	if rightFlat.Magnitude > 1e-3 then
		strafe = velocity:Dot(rightFlat.Unit) / Config.strafeSpeed
	end
	local aiming = player:GetAttribute("Aiming") == true
	local scoped = player:GetAttribute("Scoped") == true
	local shotAttr = player:GetAttribute("LocalShotAt")
	local shotAt = if type(shotAttr) == "number" then shotAttr else -math.huge
	local firing = os.clock() - shotAt < Config.fireHold

	-- (c) Field of view.
	local fov = CameraFeel.fovTarget(state, speed, aiming, scoped, Weapons.aim.scopeFov)
	camera.FieldOfView += (fov - camera.FieldOfView) * math.min(1, dt * Config.fovSpeed)

	-- (d) Zoom distance.
	zoom = CameraFeel.damp(zoom, CameraFeel.zoomTarget(state, velocity.Y, firing, aiming), dt, Config.zoomTau)
	writeZoom(zoom)

	-- (e) Roll.
	roll = CameraFeel.damp(roll, CameraFeel.rollTarget(yawRate, strafe, state, velocity.Y), dt, Config.rollTau)

	-- (f) Lag: the camera trails a smoothed copy of the body position.
	local rootPos = root.Position
	smoothed = Vector3.new(
		CameraFeel.damp(smoothed.X, rootPos.X, dt, Config.lagTau),
		CameraFeel.damp(smoothed.Y, rootPos.Y, dt, Config.lagTau),
		CameraFeel.damp(smoothed.Z, rootPos.Z, dt, Config.lagTau)
	)
	local gap = smoothed - rootPos
	if gap.Magnitude > Config.lagResetDistance then
		smoothed = rootPos
		gap = Vector3.zero
	end
	local lagX, lagY, lagZ = CameraFeel.clampMagnitude(gap.X, gap.Y, gap.Z, Config.lagMax)

	-- (g) Shot kick.
	if type(shotAttr) == "number" and shotAttr ~= lastShotAt then
		lastShotAt = shotAttr
		local kick = CameraFeel.kick(equippedRecoil(char))
		kickPitch += kick
		kickYaw += kick * Config.kickYawFraction * (if rng:NextInteger(0, 1) == 0 then -1 else 1)
	end
	local decay = math.exp(-Config.kickDecay * dt)
	kickPitch *= decay
	kickYaw *= decay

	-- (h) Apply once. The default camera rebuilds position and roll every frame but keeps the look direction, so
	-- the kick goes in as its change since last frame: it climbs with the shot and settles back as it decays.
	-- A scope only gets the field of view.
	local kickDp, kickDy = kickPitch - appliedPitch, kickYaw - appliedYaw
	appliedPitch, appliedYaw = kickPitch, kickYaw
	if not scoped then
		camera.CFrame = (camera.CFrame + Vector3.new(lagX, lagY, lagZ))
			* CFrame.Angles(math.rad(kickDp), math.rad(kickDy), 0)
			* CFrame.Angles(0, 0, -math.rad(roll))
	end

	-- Blur: in turns, and a little more once a hard sprint has held for a moment.
	if state == "Sprint" and speed >= Config.sprintBlurSpeed then
		sprintTime += dt
	else
		sprintTime = 0
	end
	local blurTarget = math.min(Config.blurMax, math.abs(yawRate) * Config.blurPerYawRate)
	if sprintTime >= Config.sprintBlurDelay then
		blurTarget += Config.blurSprint
	end
	blur.Size = CameraFeel.damp(blur.Size, blurTarget, dt, BLUR_TAU)
end

function CameraFeelController:Start()
	buildEffects()
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 2, step)
end

return CameraFeelController
