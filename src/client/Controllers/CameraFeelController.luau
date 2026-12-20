--!strict
-- CameraFeelController (docs/plans/video-look.md): the on-foot camera feel. Owns the field of view and the zoom
-- distance on foot, and bends the default camera's CFrame once a frame: dutch roll that follows turns, strafes
-- and slides, a camera that trails the body, a push-in and a small kick while firing. Speed lines show in a hard
-- sprint; a soft depth of field and a turn blur sit under the other post effects.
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
local LINE_COUNT = 16
local LINE_REFRESH = 0.08
local LINES_IN = 0.25 -- seconds to fade the speed lines in
local LINES_OUT = 0.2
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
local linesAlpha = 0
local linesShowing = false
local lineClock = 0

local speedGui: ScreenGui
local lines: { Frame } = {}
local lineTransparency: { number } = {}
local dof: DepthOfFieldEffect
local blur: BlurEffect

local function buildSpeedLines()
	speedGui = Instance.new("ScreenGui")
	speedGui.Name = "SpeedLines"
	speedGui.IgnoreGuiInset = true
	speedGui.ResetOnSpawn = false
	speedGui.DisplayOrder = -1
	speedGui.Enabled = false
	for i = 1, LINE_COUNT do
		local line = Instance.new("Frame")
		line.Name = `Line{i}`
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Size = UDim2.fromOffset(2, 150)
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BackgroundTransparency = 1
		line.BorderSizePixel = 0
		line.Parent = speedGui
		lines[i] = line
		lineTransparency[i] = 0.7
	end
end

-- New random placement for every line: on a ring around the screen centre, long axis pointing at the centre.
local function scatterLines(viewport: Vector2)
	local centre = viewport / 2
	local span = math.min(viewport.X, viewport.Y)
	for i, line in lines do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local radius = span * rng:NextNumber(0.42, 0.52)
		local length = rng:NextNumber(90, 220)
		line.Position = UDim2.fromOffset(centre.X + math.cos(angle) * radius, centre.Y + math.sin(angle) * radius)
		line.Size = UDim2.fromOffset(2, length)
		line.Rotation = math.deg(angle) - 90
		lineTransparency[i] = rng:NextNumber(0.55, 0.85)
	end
end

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
	linesAlpha = 0
	linesShowing = false
	player.CameraMaxZoomDistance = savedZoomMax
	player.CameraMinZoomDistance = savedZoomMin
	blur.Size = 0
	speedGui.Enabled = false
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

	-- Speed lines.
	if state == "Sprint" and speed >= Config.speedLineSpeed then
		sprintTime += dt
	else
		sprintTime = 0
	end
	linesShowing = sprintTime >= Config.speedLineDelay
	if linesShowing then
		linesAlpha = math.min(1, linesAlpha + dt / LINES_IN)
	else
		linesAlpha = math.max(0, linesAlpha - dt / LINES_OUT)
	end
	speedGui.Enabled = linesAlpha > 0.01
	if speedGui.Enabled then
		lineClock += dt
		if lineClock >= LINE_REFRESH then
			lineClock = 0
			scatterLines(camera.ViewportSize)
		end
		for i, line in lines do
			line.BackgroundTransparency = 1 - (1 - lineTransparency[i]) * linesAlpha
		end
	end

	-- Turn blur.
	local blurTarget = math.min(Config.blurMax, math.abs(yawRate) * Config.blurPerYawRate)
	if linesShowing then
		blurTarget += Config.blurSprint
	end
	blur.Size = CameraFeel.damp(blur.Size, blurTarget, dt, BLUR_TAU)
end

function CameraFeelController:Start()
	buildEffects()
	buildSpeedLines()
	lineClock = LINE_REFRESH
	local camera = Workspace.CurrentCamera
	scatterLines(if camera then camera.ViewportSize else Vector2.new(1280, 720))
	speedGui.Parent = player:WaitForChild("PlayerGui")
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 2, step)
end

return CameraFeelController
