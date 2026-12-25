--!strict
-- CameraFeelController (docs/plans/reference-video-2.md section 3): the on-foot camera feel. Owns the field of
-- view (aim, sniper scope steps) and the zoom distance on foot (sprint pull-back, aim and crouch push-in, wall run,
-- fast fall, each with its own in and out time; the player can zoom out from there), and bends the default camera's CFrame once a frame: a camera that
-- trails the body and a kick per shot that settles back. Horizon roll and blur are tuned to 0 but keep their code
-- paths; a soft depth of field sits under the other post effects.
-- Reads Player attributes: LocalMove, Aiming, Scoped, ScopeStep, ShoulderSide, LocalShotAt, Downed. Idle while
-- seated, downed, dead or when another controller owns the camera (CameraType not Custom).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Camera)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local Aim = require(ReplicatedStorage.Shared.Logic.Aim)
local CameraFeel = require(ReplicatedStorage.Shared.Logic.CameraFeel)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)

local STEP_NAME = "VeranoCameraFeel"
local YAW_RATE_TAU = 0.05
local BLUR_TAU = 0.08
local MIN_DT = 1 / 240
local MIN_ZOOM_SETTLE = 0.05 -- seconds; a change with no enter or leave time still eases over a few frames
local BACKWARD_FRACTION = 0.3 -- a sprint is backward when its speed along the camera's look is below -this x speed

local CameraFeelController = {}

local player = Players.LocalPlayer
local rng = Random.new()

local active = false
local savedZoomMin = 0.5
local savedZoomMax = 128
local zoom = CameraFeel.zoomDistance("Normal")
local zoomVel = 0 -- studs/s of the zoom spring
local zoomKey = "Normal" -- the distance being eased to
local zoomOut = 0 -- studs further out than the normal distance: the player's own choice (mouse wheel, pinch)
local zoomSettle = 0 -- seconds the change takes, fixed when the change of distance starts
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
		blur.Enabled = false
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
	zoomKey = "Normal"
	zoomSettle = 0
	zoomVel = 0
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
	blur.Enabled = false
end

-- The equipped weapon's recoil (1 unarmed), its scope steps (nil without a scope) and whether it is a handgun.
local function equippedWeapon(char: Model): (number, { number }?, boolean)
	local tool = char:FindFirstChildOfClass("Tool")
	local id = if tool then tool:GetAttribute("WeaponId") else nil
	if type(id) == "string" then
		local def = Weapons.list[id]
		if def then
			return def.recoilDeg, def.scope, def.class == "pistol" or def.class == "revolver"
		end
	end
	return 1, nil, false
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
		savedZoomMin = math.max(player.CameraMinZoomDistance, CameraFeel.zoomDistance("Normal"))
		savedZoomMax = player.CameraMaxZoomDistance
		zoom = CameraFeel.zoomDistance("Normal", zoomOut)
		zoomVel = 0
		zoomKey = "Normal"
		zoomSettle = 0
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
	local sideAttr = player:GetAttribute("ShoulderSide")
	local side = if type(sideAttr) == "number" and sideAttr < 0 then -1 else 1
	local shotAttr = player:GetAttribute("LocalShotAt")
	local recoilDeg, scopeSteps, handgun = equippedWeapon(char)

	-- (c) Field of view. Scoped, it is the weapon's current scope step (ScopeStep, 1-based, default 1).
	local scopeFov: number? = nil
	if scoped then
		local stepAttr = player:GetAttribute("ScopeStep")
		scopeFov = CameraFeel.scopeFov(scopeSteps, if type(stepAttr) == "number" then stepAttr else 1)
	end
	local fov = CameraFeel.fovTarget(state, speed, aiming, scopeFov)
	camera.FieldOfView += (fov - camera.FieldOfView) * math.min(1, dt * Config.fovSpeed)

	-- (d) Zoom distance. A change of distance settles in the enter time of the new one (or the leave time of the
	-- old one, going back to normal), fixed when the change starts. It moves on a critically damped spring: a
	-- first-order ease would jump 28% of a sprint pull-back in the first frame. Hip fire does not push in. A sprint
	-- whose travel points against the camera's look keeps the normal distance.
	local lookFlat = Vector3.new(look.X, 0, look.Z)
	local backward = lookFlat.Magnitude > 1e-3 and velocity:Dot(lookFlat.Unit) < -BACKWARD_FRACTION * speed
	local key = CameraFeel.zoomKey(state, velocity.Y, aiming, zoomKey, backward, handgun)
	if key ~= zoomKey then
		zoomSettle = CameraFeel.zoomSettle(zoomKey, key)
		zoomKey = key
	end
	local settle = math.max(zoomSettle, MIN_ZOOM_SETTLE)
	zoom, zoomVel = CameraFeel.spring(zoom, zoomVel, CameraFeel.zoomDistance(key, zoomOut), dt, settle)
	writeZoom(zoom)

	-- (e) Roll. Every roll number is 0 today; the state leans would mirror with the camera shoulder.
	roll = CameraFeel.damp(roll, CameraFeel.rollTarget(yawRate, strafe, state, velocity.Y, side), dt, Config.rollTau)

	-- (f) Lag: the camera trails a smoothed copy of the body along the view only (lagSideways), less in height.
	local rootPos = root.Position
	smoothed = Vector3.new(
		CameraFeel.damp(smoothed.X, rootPos.X, dt, Config.lagTau),
		CameraFeel.damp(smoothed.Y, rootPos.Y, dt, Config.lagTauY),
		CameraFeel.damp(smoothed.Z, rootPos.Z, dt, Config.lagTau)
	)
	local gap = smoothed - rootPos
	if gap.Magnitude > Config.lagResetDistance then
		smoothed = rootPos
		gap = Vector3.zero
	end
	if lookFlat.Magnitude > 1e-3 then
		local ahead = lookFlat.Unit
		local gx, gz = CameraFeel.lagAlongView(gap.X, gap.Z, ahead.X, ahead.Z, Config.lagSideways)
		gap = Vector3.new(gx, gap.Y, gz)
	end
	local lagX, lagY, lagZ = CameraFeel.clampMagnitude(gap.X, gap.Y, gap.Z, Config.lagMax)

	-- (g) Shot kick.
	if type(shotAttr) == "number" and shotAttr ~= lastShotAt then
		lastShotAt = shotAttr
		local kick = CameraFeel.kick(recoilDeg)
		kickPitch += kick
		kickYaw += kick * Config.kickYawFraction * (if rng:NextInteger(0, 1) == 0 then -1 else 1)
	end
	local decay = math.exp(-Config.kickDecay * dt)
	kickPitch *= decay
	kickYaw *= decay

	-- (h) Apply once. The default camera rebuilds position and roll every frame but keeps the look direction, so
	-- the kick goes in as its change since last frame: it climbs with the shot and settles back as it decays.
	-- A scope gets the kick (a sniper shot throws the scope up) but no lag or roll. Every frame writes its
	-- delta, so a kick always nets to zero even when the scope opens or closes while it decays.
	local kickDp, kickDy = kickPitch - appliedPitch, kickYaw - appliedYaw
	appliedPitch, appliedYaw = kickPitch, kickYaw
	if scoped then
		camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(kickDp), math.rad(kickDy), 0)
	else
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
	blur.Enabled = blur.Size > 0.01
end

local function zoomBy(factor: number)
	if not active or zoomKey == "Aim" or player:GetAttribute("Scoped") == true or Modal.any() then
		return
	end
	zoomOut = CameraFeel.zoomOut(zoomOut, factor)
	zoomSettle = Config.zoomNotchSettle
end

function CameraFeelController:Start()
	buildEffects()
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.UserInputType == Enum.UserInputType.MouseWheel and input.Position.Z ~= 0 then
			zoomBy(Config.zoomNotch ^ -math.sign(input.Position.Z))
		end
	end)
	local pinched = 1
	UserInputService.TouchPinch:Connect(
		function(_at: { any }, scale: number, _velocity: number, state: Enum.UserInputState, processed: boolean)
			if state == Enum.UserInputState.Begin then
				pinched = scale
			elseif state == Enum.UserInputState.Change and not processed and scale > 0 then
				zoomBy(pinched / scale)
				pinched = scale
			end
		end
	)
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 2, step)
end

return CameraFeelController
