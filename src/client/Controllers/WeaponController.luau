--!strict
-- WeaponController (GAME_PROMPT 7.6, combat-movement plan Group B, docs/plans/reference-video-2.md section 4):
-- fires the equipped weapon through the Input Action System. The client casts for instant feedback (muzzle
-- flash, tracer, blood, hit marker) and sends FireWeapon; the server re-casts and applies the damage.
--   Fire: left mouse, R2, or the touch FIRE button. Reload: R, X, or the touch button. Aim: right mouse, F or L2
--   (CameraFeelController pushes the camera in and narrows the FOV). With a class "grenade" weapon these do
--   nothing here: the grenade controller owns the throw.
--   Aim is physical. The barrel hangs on a spring that swings after the camera (Weapons.heft: how heavy the class is),
--   with sway and recoil on top; the arms and the gun follow it (Util/AimState, AnimController). A bullet leaves the
--   muzzle along the barrel, straying at most as far as the ring is wide: it opens with every shot. The thin closed ring
--   is not a crosshair: it is drawn where the barrel of the gun in the hand points right now, wherever that is, so it
--   swings with the arm on the move and is only steady while aiming.
--   Scope (class "sniper"): aiming shows a full-screen scope; the mouse wheel steps through def.scope.
--   Shoulder: ` (or DPadRight) swaps the camera shoulder, in the always-on InputContext "Camera".
--   On foot, armed or not, the camera sits over the shoulder (in camera space, see writeOffset) with the mouse
--   locked, and the body turns on a spring to face the camera (aiming, firing, a grenade in hand, a sidestep,
--   standing still) or its travel (see Aim.facingYaw). A gun that is out but not aimed or fired rests in its carry
--   pose, and the ring lies wherever that points. Firing brings the gun up first (LocalReady); the shot follows.
--   Touch: the target gets a 6 degree aim assist. Mouse and gamepad: no assist.
-- Player attributes written here (client only): LocalAimPitch (barrel pitch, radians), Aiming and Scoped (booleans), ScopeStep (1-based index into def.scope while scoped),
-- ShoulderSide (1 right shoulder, -1 left), LocalShotAt (os.clock of the last shot), LocalPumpAt (os.clock
-- when a shotgun pump starts) and LocalFaceYaw (the yaw the body is turning to, radians, Roblox yaw; nil while the
-- body is not turned here), read by AnimController and CameraFeelController.
-- CameraFeelController owns the camera FieldOfView and the zoom distance. The shoulder offset is kept in camera
-- space and written as Humanoid.CameraOffset just before the camera module runs, so it does not turn with the body.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Weapons)
local Guns = require(ReplicatedStorage.Shared.Config.Sounds.Guns)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Logic = require(ReplicatedStorage.Shared.Logic.Weapons)
local Aim = require(ReplicatedStorage.Shared.Logic.Aim)
local CameraConfig = require(ReplicatedStorage.Shared.Config.Camera)
local CameraFeel = require(ReplicatedStorage.Shared.Logic.CameraFeel)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local Tracer = require(ReplicatedStorage.Shared.Fx.Tracer)
local Muzzle = require(ReplicatedStorage.Shared.Fx.Muzzle)
local Blood = require(ReplicatedStorage.Shared.Fx.Blood)
local AimState = require(ReplicatedStorage.Shared.Util.AimState)
local Limbs = require(ReplicatedStorage.Shared.Logic.Limbs)
local AmbientCrowd = require(script.Parent.AmbientCrowdController)
local MouseLock = require(ReplicatedStorage.Shared.Util.MouseLock)
local Feedback = require(script.Parent.FeedbackController)

local ASSIST_DEGREES = 6
local AIM_SEND_INTERVAL = 0.1 -- seconds; at most 10 AimPitch messages a second
local AIM_SEND_DELTA = 0.03 -- radians
local SWAY_SPEED = 6
local FIRE_FACE_SECONDS = 0.4 -- the body faces the camera this long after a shot
local CLOSE = 5 -- studs from the muzzle: anything nearer than this is aimed at as if it were further off
local REACH_TAU = 0.04 -- seconds: how fast the ring's depth follows what the barrel points at
local DROP_TAU = 0.09 -- the muzzle going down for a reload and back
local PUMP_DELAY = 0.15 -- seconds from a shotgun shot to its pump (LocalPumpAt)
local BOLT_DELAY = 0.35 -- seconds from a bolt-action shot to its bolt
local CASING_DELAY = 0.45 -- seconds from the case leaving the gun to it landing
local CASING_GAP = 0.09 -- at most one case is heard this often
local BOLT_ACTION: { [string]: boolean } = { MOS = true, AWP = true }
local HIP_TAU = 0.07 -- seconds: the ring closes this fast when the gun comes up to the eye
local BLOOM_TAU = 0.045 -- seconds: how fast the drawn ring follows the bloom
local GUN_UP = 0.9 -- a shot waits until the arms have the gun up this far ...
local GUN_UP_WAIT = 0.25 -- ... or this many seconds (diving, rolling: it goes where the gun points)
local READY_SECONDS = 0.3 -- the gun stays up this long after a shot
local RING_COLOR = Color3.new(1, 1, 1)
local RING_TARGET = Color3.fromRGB(235, 40, 36) -- ring colour over a body
local HIT_REF = 12 -- hit marker size, reference pixels
local HIT_SECONDS = 0.15
local HIT_KILL_WINDOW = 0.3 -- seconds: a shot target going down this close to a confirm turns the marker red
local TARGET_MEMORY = 1 -- seconds a shot target is watched for going down
local HIT_WHITE = Color3.new(1, 1, 1) -- a vehicle hit
local HIT_YELLOW = Color3.fromRGB(255, 215, 60) -- a body hit
local HIT_RED = Color3.fromRGB(255, 55, 45) -- a headshot or a kill
local SCOPE_CIRCLE = 0.93 -- clear circle diameter, fraction of the viewport height
local SCOPE_IN_SECONDS = 0.2
local SCOPE_OUT_SECONDS = 0.3
local SCOPE_BLUR = 12 -- BlurEffect size at the start of a pulse
local SCOPE_BLUR_SECONDS = 0.35
local SCOPE_RIM = 3 -- px
local SCOPE_POST = 3 -- px thick
local SCOPE_POST_END = 0.35 -- posts run from the rim in to this fraction of the radius
local SCOPE_TICKS = { 0.1, 0.2, 0.3 } -- tick marks along each hairline, fractions of the radius
local SCOPE_ARMS = { Vector2.new(1, 0), Vector2.new(-1, 0), Vector2.new(0, 1), Vector2.new(0, -1) }
local SCOPE_TICK = 7 -- px long
local SCOPE_DOT = 2 -- px
local SCOPE_RIM_COLOR = Color3.fromRGB(35, 35, 35)
local SCOPE_DOT_COLOR = Color3.fromRGB(230, 30, 30)
-- MovementController's AlignOrientation owns the body in these states.
local BODY_OWNED: { [string]: boolean } = { Slide = true, Dive = true, Prone = true, Vault = true, WallRun = true }
-- Leaving these lying states the camera height snaps back (offsetLeaveLowSeconds): the reference takes 0.1 s.
local FAST_LEAVE: { [string]: boolean } = { Slide = true, Prone = true }
local HEAD_HEIGHT = 1.5 -- studs: the camera module's focus height over an R6 root, added in the root's frame
local OFFSET_STEP = "VeranoCameraOffset"
local GUN_STEP = "VeranoGun" -- after the camera has settled for the frame, so the ring lies on the barrel as it is drawn
local BODY_YAW_MAX_RATE = 720 -- degrees/s the body-yaw spring may turn at
local FACE_YAW_DELTA = 0.01 -- radians LocalFaceYaw has to move before it is written again

type Target = { humanoid: Humanoid, before: number, isPlayer: boolean, at: number }

local WeaponController = {}

local player = Players.LocalPlayer
local equipped: Tool? = nil
local def: Config.WeaponDef? = nil
local localMag = 0
local reloadPending = false
local reloadingUntil = 0
local lastShot = -math.huge
local firing = false
local aiming = false
local reloadToken = 0 -- a new reload or a change of gun silences the steps still to come
local dryClicked = false -- one click for each pull on an empty gun
local lastCasing = -math.huge

-- Camera and aim state (the gun part is alive only while a gun is out).
local camActive = false
local gunActive = false -- the barrel, crosshair and aim attributes are live (a gun is out)
local camHumanoid: Humanoid? = nil
local prevAutoRotate = true
local spring: Aim.Spring? = nil
local recoil = Aim.newRecoil()
local bloom = 0 -- degrees shots stray from the barrel; the ring is drawn this wide
local bloomShown = 0
local hip, hipShown = 0, 0 -- degrees more from the hip (Config.aim.hip), gone while aiming
local swayAmp = 0
local stride, stepAmp = 0, 0 -- the stride's phase (radians) and how far its steps throw the barrel (degrees)
local barrelDir = Vector3.new(0, 0, -1) -- where the gun in the hand points, as it is drawn
local waitingShot: number? = nil -- os.clock of a trigger pull that waits for the gun to come up
local ready = false -- LocalReady as last written
local bodyYaw: number? = nil -- the eased facing of the body, radians; nil while the body is not ours
local bodyYawVel = 0 -- rad/s of the body-yaw spring (the rate of the body's lag behind its target)
local lastFaceYaw: number? = nil -- LocalFaceYaw as last written
-- The shoulder camera offset in camera space, eased in update() and written by writeOffset().
local camX = 0 -- studs right of the view (the shoulder)
local camY = 0 -- studs up (world up) from the camera module's head height
local camZ = 0 -- studs back along the view
local camXTau = Config.aim.shoulderSwapTau -- fixed when the X target changes: an aim change or a shoulder swap
local camYTau = Config.aim.offsetEaseSeconds -- fixed when the move state changes
local camAimed = false
local camSide = 1
local camMove = "Walk"
local lastYawSent = 0
local reach = 100 -- studs from the muzzle to what the barrel points at, eased
local drop = 0 -- degrees the muzzle is down for a reload
local ringAt = Vector2.zero -- where the barrel points, viewport pixels
local ringPoint: Vector3? = nil -- and in the world: what the ring lies on
local lastRaised = 0 -- AimState.raised as the barrel spring last saw it
local lastScoped = false
local lastAimSent = 0
local lastAimSentAt = -math.huge
local lastPitchAttr = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local rayChar: Model? = nil
local rng = Random.new()
local hudShown = false
local lastViewport = Vector2.zero
local shoulderSide = 1 -- 1 right shoulder, -1 left

-- Scope.
local scopeStep = 1
local scopeAlpha = 0 -- 0 hidden to 1 fully shown
local blurStart = -math.huge
local scopeBlur: BlurEffect? = nil

-- Hit marker.
local shotTargets: { Target } = {}
local hitKind = ""
local hitHead = false
local hitUntil = 0
local killAt = -math.huge

local gui: ScreenGui -- crosshair, scope and hit marker; ignores insets so it lines up with the camera ray
local controlsGui: ScreenGui -- ammo and touch buttons; default safe insets
local crosshair: Frame
local ringStroke: UIStroke
local scope: CanvasGroup
local scopeTop: Frame
local scopeBottom: Frame
local scopeLeft: Frame
local scopeRight: Frame
local scopeMask: Frame
local scopeMaskStroke: UIStroke
local scopeRim: Frame
local scopeLineH: Frame
local scopeLineV: Frame
local scopePostL: Frame
local scopePostR: Frame
local scopePostB: Frame
local scopeTicks: { Frame } = {}
local scopeDot: Frame
local hitMarker: Frame
local hitBars: { Frame } = {}
local touchFire: TextButton
local touchReload: TextButton
local context: InputContext

local function character(): Model?
	return player.Character
end

local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function isGrenade(d: Config.WeaponDef?): boolean
	return d ~= nil and d.class == "grenade"
end

local function hasScope(d: Config.WeaponDef?): boolean
	if d == nil or d.class ~= "sniper" then
		return false
	end
	local steps = d.scope
	return steps ~= nil and #steps > 0
end

local function isScoped(): boolean
	return aiming and hasScope(def)
end

local function rand(): number
	return rng:NextNumber()
end

-- An empty case landing, a moment after it left the gun.
local function dropCase(d: Config.WeaponDef)
	local now = os.clock()
	if d.class == "revolver" or d.class == "grenade" or now - lastCasing < CASING_GAP then
		return
	end
	lastCasing = now
	local case = if d.kind == "shotgun"
		then Guns.casingShell
		elseif d.class == "pistol" or d.kind == "smg" then Guns.casing
		else Guns.casingRifle
	task.delay(CASING_DELAY, Sfx.flat, case)
end

-- What follows a shot in the hands: the pump, the bolt, the cylinder, and the case landing.
local function afterShot(tool: Tool, d: Config.WeaponDef)
	if d.class == "shotgun" then
		return -- with its pump, in shoot
	elseif BOLT_ACTION[d.id] then
		task.delay(BOLT_DELAY, function()
			if equipped == tool and localMag > 0 then
				Sfx.flat(Guns.bolt)
				dropCase(d)
			end
		end)
	elseif d.class == "revolver" then
		task.delay(0.12, Sfx.flat, Guns.cylinderTurn)
	elseif not d.stun and not d.rocket and d.id ~= "SR1" and d.id ~= "DB" then
		dropCase(d)
	end
end

local function playReload(d: Config.WeaponDef, seconds: number)
	reloadToken += 1
	local token = reloadToken
	for _, step in Guns.reload(d.id, d.kind) do
		task.delay(step.at * seconds, function()
			if token == reloadToken then
				Sfx.flat(step.sound)
			end
		end)
	end
end

local function refreshHud()
	local tool = equipped
	local d = def
	local show = tool ~= nil and d ~= nil
	hudShown = show
	local scopedNow = isScoped()
	if scopedNow ~= lastScoped then
		lastScoped = scopedNow
		player:SetAttribute("Scoped", scopedNow)
		player:SetAttribute("ScopeStep", if scopedNow then scopeStep else nil)
		Sfx.flat(if scopedNow then Guns.zoomIn else Guns.zoomOut)
		if scopedNow then
			blurStart = os.clock()
		end
	end
	touchFire.Visible = show and isTouch()
	touchReload.Visible = show and isTouch() and not isGrenade(d)
	if tool and d then
		-- HudController draws these at the top right.
		local total = (tool:GetAttribute("Total") :: number?) or 0
		player:SetAttribute("HudMag", if isGrenade(d) then total else localMag)
		player:SetAttribute("HudReserve", if isGrenade(d) then nil else math.max(0, total - localMag)) -- Total includes the magazine
		player:SetAttribute("HudReloading", os.clock() < reloadingUntil)
	end
	player:SetAttribute("HudWeapon", if show and d then d.id else nil)
end

-- Other characters, officers and pedestrians: aim assist targets.
local function assistTargets(): { BasePart }
	local list = {}
	for _, other in Players:GetPlayers() do
		local root = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(list, root :: BasePart)
		end
	end
	for _, officer in CollectionService:GetTagged("PoliceOfficer") do
		local root = officer:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(list, root :: BasePart)
		end
	end
	local peds = Workspace:FindFirstChild("Pedestrians")
	if peds then
		for _, ped in peds:GetChildren() do
			local root = ped:FindFirstChild("HumanoidRootPart")
			if root then
				table.insert(list, root :: BasePart)
			end
		end
	end
	return list
end

local function paramsFor(char: Model): RaycastParams
	if rayChar ~= char then
		rayChar = char
		rayParams.FilterDescendantsInstances = { char }
	end
	return rayParams
end

local function muzzleOf(tool: Tool): Attachment?
	local handle = tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	if muzzle and muzzle:IsA("Attachment") then
		return muzzle
	end
	return nil
end

-- Where the barrel is aimed from: the muzzle once the arms are up. In a carry pose the muzzle swings with the stride
-- (or stands beside the head), which would shake the ring, so then it is a point at the chest.
local function barrelOrigin(root: BasePart, muzzle: Attachment?): Vector3
	local chest = root.Position + Vector3.new(0, 1.5, 0)
	return if muzzle then chest:Lerp(muzzle.WorldPosition, AimState.raised) else chest
end

-- Where the camera ray through the screen centre lands, as a world point, and what it hit (touch: with assist).
local function aimPoint(camera: Camera, d: Config.WeaponDef, params: RaycastParams): (Vector3, Instance?)
	local size = camera.ViewportSize
	local ray = camera:ViewportPointToRay(size.X / 2, size.Y / 2)
	if isTouch() then
		local best: BasePart? = nil
		local bestAngle = math.rad(ASSIST_DEGREES)
		for _, root in assistTargets() do
			local to = root.Position - ray.Origin
			if to.Magnitude <= d.range then
				local angle = math.acos(math.clamp(to.Unit:Dot(ray.Direction.Unit), -1, 1))
				if angle < bestAngle then
					best, bestAngle = root, angle
				end
			end
		end
		if best then
			return best.Position, best
		end
	end
	local result = Workspace:Raycast(ray.Origin, ray.Direction.Unit * 1000, params)
	if result then
		return result.Position, result.Instance
	end
	return ray.Origin + ray.Direction.Unit * 1000, nil
end

local function isFlesh(inst: Instance): boolean
	local model = inst:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end

local function layoutScope(viewport: Vector2)
	local side = math.floor(viewport.Y * SCOPE_CIRCLE)
	local radius = side / 2
	local cx, cy = viewport.X / 2, viewport.Y / 2
	local x0 = math.floor(cx - radius)
	local y0 = math.floor(cy - radius)
	scopeTop.Position = UDim2.fromOffset(0, 0)
	scopeTop.Size = UDim2.fromOffset(viewport.X, y0)
	scopeBottom.Position = UDim2.fromOffset(0, y0 + side)
	scopeBottom.Size = UDim2.fromOffset(viewport.X, viewport.Y - y0 - side + 1)
	scopeLeft.Position = UDim2.fromOffset(0, y0)
	scopeLeft.Size = UDim2.fromOffset(x0, side)
	scopeRight.Position = UDim2.fromOffset(x0 + side, y0)
	scopeRight.Size = UDim2.fromOffset(viewport.X - x0 - side + 1, side)
	local centre = UDim2.fromOffset(cx, cy)
	scopeMask.Position = centre
	scopeMask.Size = UDim2.fromOffset(side, side)
	scopeMaskStroke.Thickness = math.ceil(side * 0.25) -- the ring has to cover the square's corners
	scopeRim.Position = centre
	scopeRim.Size = UDim2.fromOffset(side - 2 * SCOPE_RIM, side - 2 * SCOPE_RIM)
	scopeLineH.Position = centre
	scopeLineH.Size = UDim2.fromOffset(side, 1)
	scopeLineV.Position = centre
	scopeLineV.Size = UDim2.fromOffset(1, side)
	local postLength = radius * (1 - SCOPE_POST_END)
	scopePostL.Position = UDim2.fromOffset(cx - radius, cy)
	scopePostL.Size = UDim2.fromOffset(postLength, SCOPE_POST)
	scopePostR.Position = UDim2.fromOffset(cx + radius, cy)
	scopePostR.Size = UDim2.fromOffset(postLength, SCOPE_POST)
	scopePostB.Position = UDim2.fromOffset(cx, cy + radius)
	scopePostB.Size = UDim2.fromOffset(SCOPE_POST, postLength)
	local n = 0
	for _, arm in SCOPE_ARMS do
		for _, f in SCOPE_TICKS do
			n += 1
			local mark = scopeTicks[n]
			mark.Position = UDim2.fromOffset(cx + arm.X * f * radius, cy + arm.Y * f * radius)
			mark.Size = if arm.X ~= 0 then UDim2.fromOffset(1, SCOPE_TICK) else UDim2.fromOffset(SCOPE_TICK, 1)
		end
	end
	scopeDot.Position = centre
	scopeDot.Size = UDim2.fromOffset(SCOPE_DOT, SCOPE_DOT)
end

-- Everything sized from the viewport: the scope, the hit marker, the ammo number (about 36 px at 1080p).
local function layoutHud(viewport: Vector2)
	layoutScope(viewport)
	local hitSize = math.floor(HIT_REF * Aim.refScale(viewport.X) + 0.5)
	hitMarker.Size = UDim2.fromOffset(hitSize, hitSize)
	ringStroke.Thickness = math.max(2, math.floor(viewport.Y / 480 + 0.5))
end

-- The scope's BlurEffect in Lighting: made on first use, sized, or removed with nil.
local function setBlur(size: number?)
	if size == nil then
		if scopeBlur then
			scopeBlur:Destroy()
			scopeBlur = nil
		end
		return
	end
	local blur: BlurEffect
	if scopeBlur then
		blur = scopeBlur
	else
		blur = Instance.new("BlurEffect")
		blur.Name = "ScopeBlur"
		blur.Parent = Lighting
		scopeBlur = blur
	end
	blur.Size = size
end

local function sendAimPitch(pitch: number, lookYaw: number)
	lastAimSent = pitch
	lastYawSent = lookYaw
	lastAimSentAt = os.clock()
	Net.fireServer("AimPitch", math.clamp(pitch, -1.6, 1.6), lookYaw)
end

-- LocalReady: AnimController holds the gun up along the barrel, without the aiming camera.
local function setReady(on: boolean)
	if on ~= ready then
		ready = on
		player:SetAttribute("LocalReady", if on then true else nil)
	end
end

-- Puts the gun state back: barrel spring, aim attributes, crosshair, scope and its blur.
local function releaseGun()
	if not gunActive then
		return
	end
	gunActive = false
	spring = nil
	swayAmp, stepAmp = 0, 0
	waitingShot = nil
	setReady(false)
	recoil = Aim.newRecoil()
	bloom, bloomShown = 0, 0
	drop = 0
	AimState.on = false
	AimState.raised = 0
	lastRaised = 0
	ringPoint = nil
	scopeAlpha = 0
	setBlur(nil)
	player:SetAttribute("LocalAimPitch", nil)
	player:SetAttribute("Scoped", nil)
	player:SetAttribute("ScopeStep", nil)
	lastScoped = false
	player:SetAttribute("Aiming", false)
	lastPitchAttr = 0
	crosshair.Visible = false
	scope.Visible = false
end

-- LocalFaceYaw: the yaw the body is turning to, written when it moves by more than FACE_YAW_DELTA (nil clears it).
local function setFaceYaw(yaw: number?)
	if yaw == nil then
		if lastFaceYaw ~= nil then
			lastFaceYaw = nil
			player:SetAttribute("LocalFaceYaw", nil)
		end
		return
	end
	local last = lastFaceYaw
	if last == nil or math.abs(Aim.angleDiff(last, yaw)) > FACE_YAW_DELTA then
		lastFaceYaw = yaw
		player:SetAttribute("LocalFaceYaw", yaw)
	end
end

-- Puts the camera, mouse, rotation and aim attributes back the way they were (seated, downed, dead).
local function releaseCamera()
	releaseGun()
	if not camActive then
		return
	end
	camActive = false
	local humanoid = camHumanoid
	camHumanoid = nil
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
		humanoid.AutoRotate = prevAutoRotate
	end
	camX, camY, camZ = 0, 0, 0
	bodyYaw = nil
	bodyYawVel = 0
	setFaceYaw(nil)
	MouseLock.release()
end

-- Once a frame on foot: the locked shoulder camera and body facing (always on), then, with a gun out, the
-- spring-driven barrel (arm pose), the crosshair ring and the scope.
local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local char = character()
	local tool, d = equipped, def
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
		or player:GetAttribute("Downed") == true
	then
		releaseCamera()
		return
	end

	local cfg = Config.aim
	if not camActive then
		camActive = true
		camHumanoid = humanoid
		prevAutoRotate = humanoid.AutoRotate
	end
	local armed = tool ~= nil and d ~= nil
	if armed and not gunActive then
		gunActive = true
		refreshHud()
	end
	local now = os.clock()
	local moveAttr = player:GetAttribute("LocalMove")
	local move = if type(moveAttr) == "string" then moveAttr else "Walk"
	local velocity = root.AssemblyLinearVelocity
	local speed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local viewport = camera.ViewportSize
	if viewport ~= lastViewport then
		lastViewport = viewport
		layoutHud(viewport)
	end

	-- Camera offset, eased in camera space (writeOffset turns it into Humanoid.CameraOffset). X follows the (aim)
	-- offset mirrored to the ShoulderSide: an aim change eases with aimOffsetTau so X lands with the zoom, a swap
	-- with shoulderSwapTau. Y eases to the low-body height in world studs (offsetLeaveLowSeconds coming up out of
	-- a slide or prone).
	local useAim = aiming and armed
	local offset = if useAim then cfg.aimOffset else cfg.offset
	if useAim ~= camAimed then
		camAimed = useAim
		camXTau = cfg.aimOffsetTau
	end
	-- With the right arm broken the gun is in the other hand: so is the view.
	local rightHurt = string.find(tostring(char:GetAttribute("Broken") or ""), "RightArm", 1, true) ~= nil
	local side = if armed and rightHurt then -shoulderSide else shoulderSide
	if side ~= camSide then
		camSide = side
		camXTau = cfg.shoulderSwapTau
	end
	if move ~= camMove then
		camYTau = if FAST_LEAVE[camMove] then cfg.offsetLeaveLowSeconds else cfg.offsetEaseSeconds
		if move == "Slide" or camMove == "Slide" then
			camXTau = camYTau -- X moves in and out with Y (0.07 in, 0.035 out)
		end
		camMove = move
	end
	local lowY: number? = (cfg.lowOffsetY :: any)[move]
	if Limbs.crawls(tostring(char:GetAttribute("Broken") or "")) then
		lowY = cfg.crawlOffsetY
	end
	local slide = move == "Slide" and not useAim
	local xTarget = if slide then cfg.slideOffset.x else offset.x
	local zTarget = if slide then cfg.slideOffset.z else offset.z
	camX = CameraFeel.damp(camX, xTarget * side, dt, camXTau)
	camY = CameraFeel.damp(camY, lowY or offset.y, dt, camYTau)
	camZ = CameraFeel.damp(camZ, zTarget, dt, camYTau)
	MouseLock.hold()

	-- Body facing: the camera yaw while aiming, firing, holding a grenade or sidestepping, with a gun that has
	-- no carry pose (right arm broken, crawling), and standing still; otherwise the travel direction (back-pedalling
	-- faces the camera; an unarmed walking back-pedal turns a flank to it instead). The body's lag behind that target rides a critically damped spring (bodyYawSettle,
	-- bodyYawAimSettle facing the camera), so a 90 degree turn takes 0.2-0.3 s with no jump on its first frame.
	-- LocalFaceYaw tells AnimController the target, so a body still turning does not flip the walk to a strafe.
	-- MovementController's AlignOrientation owns the body in BODY_OWNED states.
	humanoid.AutoRotate = false
	if not BODY_OWNED[move] and not humanoid.PlatformStand then
		local look = camera.CFrame.LookVector
		local camYaw = math.atan2(-look.X, -look.Z)
		local travelYaw: number? = if speed >= 1 then math.atan2(-velocity.X, -velocity.Z) else nil
		local noCarry = rightHurt or Limbs.crawls(tostring(char:GetAttribute("Broken") or ""))
		local busy = aiming or ready or now - lastShot < FIRE_FACE_SECONDS or isGrenade(d) or noCarry
		local faceCamera = move == "Sidestep" or (armed and busy)
		local targetYaw = Aim.facingYaw(camYaw, travelYaw, faceCamera)
		if not armed and move == "Walk" and not faceCamera and travelYaw ~= nil then
			local off = math.deg(Aim.angleDiff(camYaw, travelYaw)) -- positive to the left
			if math.abs(off) > 110 then -- Aim's BACKPEDAL_DEG
				-- walking back-pedal: right flank to the camera (r5a_056 67.32-68.42), the left one going back-left
				targetYaw = camYaw + math.rad(if off > 0 and off < 155 then 75 else -75)
			end
		end
		local forward = root.CFrame.LookVector
		local rootYaw = math.atan2(-forward.X, -forward.Z)
		local lag = Aim.angleDiff(targetYaw, bodyYaw or rootYaw) -- body minus target, wrapped
		local settle = if faceCamera then CameraConfig.bodyYawAimSettle else CameraConfig.bodyYawSettle
		local nextLag, lagVel = CameraFeel.spring(lag, bodyYawVel, 0, dt, settle)
		local maxRate = math.rad(BODY_YAW_MAX_RATE)
		bodyYawVel = math.clamp(lagVel, -maxRate, maxRate)
		local maxLag = math.rad(CameraConfig.bodyYawMaxLag)
		local nextYaw = targetYaw + math.clamp(nextLag, -maxLag, maxLag) -- the clamp is a safety net only
		bodyYaw = nextYaw
		if math.abs(Aim.angleDiff(rootYaw, nextYaw)) > 0.005 then
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, nextYaw, 0)
		end
		setFaceYaw(targetYaw)
	else
		bodyYaw = nil
		bodyYawVel = 0
		setFaceYaw(nil)
	end

	-- Everybody else sees the head and the gun turn with this.
	local camLook = camera.CFrame.LookVector
	local lookYaw = math.atan2(-camLook.X, -camLook.Z)
	local function tell(pitch: number)
		if
			now - lastAimSentAt >= AIM_SEND_INTERVAL
			and (
				math.abs(pitch - lastAimSent) > AIM_SEND_DELTA
				or math.abs(Aim.angleDiff(lastYawSent, lookYaw)) > AIM_SEND_DELTA * 2
			)
		then
			sendAimPitch(pitch, lookYaw)
		end
	end

	if not armed or tool == nil or d == nil or isGrenade(d) then
		releaseGun()
		tell(math.asin(math.clamp(camLook.Y, -1, 1)))
		return
	end

	setReady(waitingShot ~= nil or (firing and d.auto and localMag > 0) or now - lastShot < READY_SECONDS)

	-- The barrel: a spring toward what the camera looks at, plus sway, steps, recoil and the dip of a reload.
	local params = paramsFor(char)
	local muzzle = muzzleOf(tool)
	local origin = barrelOrigin(root, muzzle)
	local scoped = isScoped()
	local target = aimPoint(camera, d, params)
	local toTarget = target - origin
	if toTarget.Magnitude < CLOSE or toTarget:Dot(camLook) < 0 then
		toTarget = camera.CFrame.Position + camLook * 40 - origin -- at or behind the muzzle: point where the camera does
	end
	local targetYaw, targetPitch = Aim.dirToAngles(toTarget.X, toTarget.Y, toTarget.Z)
	local barrel = spring
	if barrel == nil then
		barrel = Aim.newSpring(targetYaw, targetPitch)
		spring = barrel
	elseif muzzle ~= nil and AimState.raised ~= lastRaised then
		-- The origin slid between the chest and the muzzle: turn the barrel by what that did to the target's
		-- angles, or the spring's lag would drag the ring off what it lies on.
		local chest = root.Position + Vector3.new(0, 1.5, 0)
		local old = origin + toTarget - chest:Lerp(muzzle.WorldPosition, lastRaised)
		local oldYaw, oldPitch = Aim.dirToAngles(old.X, old.Y, old.Z)
		barrel.yaw += Aim.angleDiff(oldYaw, targetYaw)
		barrel.pitch += targetPitch - oldPitch
	end
	lastRaised = AimState.raised
	local oneArm = Limbs.armsLeft(tostring(char:GetAttribute("Broken") or "")) < 2
	local heft = (Config.heft[d.kind] or Config.heft.rifle) * (if aiming then cfg.heftAiming else 1)
	Aim.step(barrel, targetYaw, targetPitch, dt, heft * (if oneArm then cfg.heftHurt else 1))
	if scoped then
		barrel = Aim.newSpring(targetYaw, targetPitch) -- through the glass the eye is on the barrel
		spring = barrel
	end
	local ampTarget = Aim.swayAmplitude(move, speed)
		* (if scoped then 0 elseif aiming then cfg.swayAiming else cfg.swayHip)
		* (if oneArm then cfg.swayHurt else 1)
	swayAmp += (ampTarget - swayAmp) * math.min(1, dt * SWAY_SPEED)
	local swayYaw, swayPitch = Aim.sway(now, swayAmp)
	local stepTarget, turned = Aim.stride(move, speed, dt)
	stride = (stride + turned) % (2 * math.pi)
	stepTarget *= if scoped then 0 elseif aiming then cfg.stepAiming else 1
	stepAmp += (stepTarget - stepAmp) * math.min(1, dt * SWAY_SPEED)
	local bobYaw, bobPitch = Aim.bob(stride, stepAmp)
	swayYaw += bobYaw
	swayPitch += bobPitch
	Aim.decay(recoil, dt)
	bloom = Aim.bloomClose(bloom, dt, now - lastShot)
	bloomShown = CameraFeel.damp(bloomShown, bloom, dt, BLOOM_TAU)
	hip = if aiming then 0 else cfg.hip[d.class] or 0
	hipShown = CameraFeel.damp(hipShown, hip, dt, HIP_TAU)
	local reloading = now < reloadingUntil
	drop = CameraFeel.damp(drop, if reloading then cfg.reloadDrop else 0, dt, DROP_TAU)
	local yaw, pitch = Aim.compose(barrel, swayYaw, swayPitch - drop, recoil)
	local dx, dy, dz = Aim.anglesToDir(yaw, pitch)
	local dir = Vector3.new(dx, dy, dz)
	AimState.on, AimState.dir, AimState.yaw, AimState.pitch = true, dir, yaw, pitch

	if math.abs(pitch - lastPitchAttr) > 0.005 then
		lastPitchAttr = pitch
		player:SetAttribute("LocalAimPitch", math.round(pitch * 100) / 100)
	end
	player:SetAttribute("Aiming", aiming)
	tell(pitch)

	-- The ring: where the gun in the hand points, projected. The arms hold it along `dir` once they are up; before that
	-- the muzzle itself says where. Its depth is eased while the gun is up, so that it does not jump at an edge.
	barrelDir = dir
	if muzzle then
		local mixed = muzzle.WorldCFrame.LookVector:Lerp(dir, AimState.raised)
		if mixed.Magnitude > 0.05 then
			barrelDir = mixed.Unit
		end
	end
	local tip = if muzzle then muzzle.WorldPosition else origin
	local result = Workspace:Raycast(tip, barrelDir * d.range, params)
	local away = if result then (result.Position - tip).Magnitude else d.range
	local flesh = result ~= nil and isFlesh(result.Instance)
	local citizen = AmbientCrowd:InWay(tip, barrelDir, away)
	if citizen then
		away, flesh = citizen, true
	end
	ringPoint = tip + barrelDir * away
	reach = if AimState.raised > 0.95 then CameraFeel.damp(reach, away, dt, REACH_TAU) else away
	local screen, onScreen = camera:WorldToViewportPoint(tip + barrelDir * math.max(reach, 2))
	ringAt = if scoped or not onScreen then viewport / 2 else Vector2.new(screen.X, screen.Y)
	local showRing = hudShown and not scoped and scopeAlpha <= 0 and not reloading and onScreen and not Modal.any()
	if showRing then
		crosshair.Position = UDim2.fromOffset(ringAt.X, ringAt.Y)
		-- As wide as the bloom covers on this screen, at this zoom, and then some (ringBloom).
		local perDegree = viewport.Y / 2 * math.tan(math.rad(1)) / math.tan(math.rad(camera.FieldOfView) / 2)
		local across = cfg.ring * Aim.refScale(viewport.X) + 2 * (bloomShown * cfg.ringBloom + hipShown) * perDegree
		crosshair.Size = UDim2.fromOffset(across, across)
		ringStroke.Color = if flesh then RING_TARGET else RING_COLOR
	end
	crosshair.Visible = showRing
	hitMarker.Position = UDim2.fromOffset(ringAt.X, ringAt.Y)

	-- Scope: fades in and out; a blur pulse on scope-in and on each zoom step (blurStart).
	if scoped then
		scopeAlpha = math.min(1, scopeAlpha + dt / SCOPE_IN_SECONDS)
		setBlur(SCOPE_BLUR * math.max(0, 1 - (now - blurStart) / SCOPE_BLUR_SECONDS))
	else
		scopeAlpha = math.max(0, scopeAlpha - dt / SCOPE_OUT_SECONDS)
		setBlur(nil)
	end
	scope.GroupTransparency = 1 - scopeAlpha
	scope.Visible = hudShown and scopeAlpha > 0
end

-- Bound just before the camera module (RenderPriority.Camera - 1). The camera module puts its focus at
-- root.Position + root.CFrame:VectorToWorldSpace((0, HEAD_HEIGHT, 0) + CameraOffset), so an offset written in the
-- root's frame turns with the body: a body turned 90 degrees would put the shoulder offset along the view line and
-- the character in mid-screen, and a slide's tilted root would drop the camera to the floor. This writes the eased
-- camera-space offset so the focus is root.Position + (flat camera right * camX + up * (HEAD_HEIGHT + camY) +
-- flat camera back * camZ) for any body yaw or pitch. Last frame's camera yaw costs at most a few degrees in the
-- fastest pans.
local function writeOffset(_dt: number)
	local humanoid = camHumanoid
	local camera = Workspace.CurrentCamera
	if not camActive or humanoid == nil or camera == nil then
		return
	end
	local root = humanoid.RootPart
	local right = camera.CFrame.RightVector
	local flat = Vector3.new(right.X, 0, right.Z)
	if root == nil or flat.Magnitude < 1e-3 then
		return
	end
	flat = flat.Unit
	local back = Vector3.new(-flat.Z, 0, flat.X) -- right x up
	local world = flat * camX + Vector3.yAxis * (HEAD_HEIGHT + camY) + back * camZ
	humanoid.CameraOffset = root.CFrame:VectorToObjectSpace(world) - Vector3.new(0, HEAD_HEIGHT, 0)
end

local function reload()
	local tool, d = equipped, def
	if tool == nil or d == nil or isGrenade(d) or os.clock() < reloadingUntil or Modal.any() then
		return
	end
	local total = (tool:GetAttribute("Total") :: number?) or 0
	if localMag >= d.mag or total <= localMag then
		return
	end
	reloadPending = true
	local faster = player:GetAttribute("ReloadMul") -- worn gloves
	reloadingUntil = os.clock() + d.reloadSeconds * (if type(faster) == "number" then faster else 1)
	Net.fireServer("Reload", d.id)
	playReload(d, reloadingUntil - os.clock())
	refreshHud()
end

-- Remembers a body a shot hit, to turn the hit marker red if it goes down (HitConfirm does not say).
local function noteTarget(inst: Instance, now: number)
	local model = inst:FindFirstAncestorOfClass("Model")
	local humanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil
	if model == nil or humanoid == nil then
		return
	end
	for _, t in shotTargets do
		if t.humanoid == humanoid then
			t.at = now
			return
		end
	end
	local isPlayer = Players:GetPlayerFromCharacter(model) ~= nil
	table.insert(shotTargets, { humanoid = humanoid, before = humanoid.Health, isPlayer = isPlayer, at = now })
end

local function shoot()
	local tool, d, char = equipped, def, character()
	if tool == nil or d == nil or char == nil or isGrenade(d) or Modal.any() then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local head = char:FindFirstChild("Head") :: BasePart?
	local camera = Workspace.CurrentCamera
	if humanoid == nil or head == nil or camera == nil or humanoid.SeatPart ~= nil or humanoid.Health <= 0 then
		return
	end
	if player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true then
		return
	end
	if Limbs.armsLeft(tostring(char:GetAttribute("Broken") or "")) == 0 then
		return
	end
	-- The server ignores shots in passive mode, so do not draw one or spend a round.
	if player:GetAttribute("Passive") == true then
		return
	end
	local now = os.clock()
	if now < reloadingUntil or now - lastShot < Logic.interval(d) then
		return
	end
	if localMag <= 0 then
		if not dryClicked then
			dryClicked = true
			Sfx.flat(Guns.dry)
		end
		reload()
		return
	end
	-- A gun that is down comes up first: a bullet only ever goes where the barrel points.
	if AimState.raised < GUN_UP then
		local since = waitingShot or now
		waitingShot = since
		if now - since < GUN_UP_WAIT then
			return
		end
	end
	waitingShot = nil
	lastShot = now
	localMag -= 1

	local params = paramsFor(char)
	local muzzle = muzzleOf(tool)
	local from = head.Position
	if muzzle then
		from = muzzle.WorldPosition
		-- A muzzle poking through a wall would fail the server's origin check: shoot from the head.
		if Workspace:Raycast(head.Position, from - head.Position, params) then
			from = head.Position
		end
	end
	-- Out of the barrel, wherever that points; from the head, to what the ring lies on.
	local dir = barrelDir
	if from == head.Position then
		local to = if ringPoint then ringPoint - from else Vector3.zero
		dir = if to.Magnitude > 0.05 then to.Unit else camera.CFrame.LookVector
	end
	local stray = bloom + hipShown
	if stray > 0.01 and not isScoped() then
		dir = (CFrame.lookAlong(Vector3.zero, dir) * CFrame.Angles(0, 0, rand() * math.pi * 2) * CFrame.Angles(
			math.rad(stray * math.sqrt(rand())),
			0,
			0
		)).LookVector
	end
	Net.fireServer("FireWeapon", d.id, from, dir)
	player:SetAttribute("LocalShotAt", now)
	if d.class == "shotgun" then
		task.delay(PUMP_DELAY, function()
			player:SetAttribute("LocalPumpAt", os.clock())
			if equipped == tool then
				Sfx.flat(Guns.pump)
				dropCase(d)
			end
		end)
	end
	Sfx.flat(Guns.shot[d.id])
	afterShot(tool, d)

	Muzzle.flash(muzzle, from, d.class)
	local dirs = if d.pellets > 1 then Logic.spread(dir, d.pellets, d.spreadDeg, rng) else { dir }
	local landed = 0 -- impacts heard of this shot: two are enough for a whole load of pellets
	for _, pellet in dirs do
		local result = Workspace:Raycast(from, pellet * d.range, params)
		local flight = if result then (result.Position - from).Magnitude else d.range
		local citizen, killed, inHead = nil :: Vector3?, false, false
		if not d.stun then
			citizen, killed, inHead = AmbientCrowd:Shot(from, pellet, flight, d.damage, d.class)
		end
		Tracer.draw(from, citizen or if result then result.Position else from + pellet * d.range)
		-- A body is heard through FeedbackController (PeopleSoundController); this is the bullet meeting anything else.
		if citizen == nil and result and landed < 2 and not d.rocket and not isFlesh(result.Instance) then
			landed += 1
			local surface = Guns.surface(result.Instance, result.Material)
			Sfx.play(surface, result.Position)
			if (surface == Guns.metal or surface == Guns.concrete) and rand() < 0.15 then
				Sfx.play(Guns.ricochet, result.Position)
			end
		end
		if citizen then
			Sfx.flat(if killed then Guns.kill elseif inHead then Guns.hitHead else Guns.hit)
			Blood.burst(citizen, -pellet)
			Feedback:Hit(citizen, if inHead then d.damage * 2 else d.damage, inHead, killed)
		elseif result and isFlesh(result.Instance) then
			noteTarget(result.Instance, now)
			if d.stun ~= true then
				Blood.burst(result.Position, result.Normal)
			end
		end
	end
	Aim.kick(recoil, d.recoilDeg * (if aiming then Config.aim.recoilAiming else Config.aim.recoilHip), rand)
	bloom = Aim.bloomKick(bloom, d.recoilDeg, aiming)
	refreshHud()
end

local function setAiming(on: boolean)
	local was = aiming
	aiming = on and equipped ~= nil and not isGrenade(def) and not Modal.any()
	if aiming ~= was and not hasScope(def) then
		Sfx.flat(if aiming then Guns.aimUp else Guns.aimDown)
	end
	player:SetAttribute("Aiming", aiming)
	refreshHud()
end

-- Mouse wheel while scoped: up zooms in one def.scope step, down zooms out, each with a blur pulse.
local function onWheel(input: InputObject)
	if input.UserInputType ~= Enum.UserInputType.MouseWheel or not isScoped() then
		return
	end
	local d = def
	local steps = if d then d.scope else nil
	if steps == nil or input.Position.Z == 0 then
		return
	end
	local nextStep = math.clamp(scopeStep + (if input.Position.Z > 0 then 1 else -1), 1, #steps)
	if nextStep ~= scopeStep then
		scopeStep = nextStep
		player:SetAttribute("ScopeStep", scopeStep)
		blurStart = os.clock()
		Sfx.flat(Guns.zoomStep, 1, 0.8 + nextStep * 0.2)
	end
end

local function swapShoulder()
	if UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	shoulderSide = -shoulderSide
	Sfx.flat(Guns.aimUp, 0.8, 1.2)
	player:SetAttribute("ShoulderSide", shoulderSide)
end

local function onToolAttr()
	local tool = equipped
	if tool == nil then
		return
	end
	local mag = (tool:GetAttribute("Mag") :: number?) or 0
	if reloadPending and mag > localMag then
		reloadPending = false
		reloadingUntil = 0
		localMag = mag
	elseif not reloadPending then
		-- The server only ever lowers the magazine between reloads; never let a late
		-- update hand back rounds this client already fired.
		localMag = math.min(localMag, mag)
	end
	refreshHud()
end

local toolConnections: { RBXScriptConnection } = {}

local function equip(tool: Tool?)
	for _, c in toolConnections do
		c:Disconnect()
	end
	table.clear(toolConnections)
	firing = false
	local put = def -- the gun being put away, if any
	equipped = nil
	def = nil
	scopeStep = 1
	reloadToken += 1
	dryClicked = false
	if tool then
		local id = tool:GetAttribute("WeaponId")
		local d = if type(id) == "string" then Config.list[id] else nil
		if d then
			equipped = tool
			def = d
			localMag = (tool:GetAttribute("Mag") :: number?) or 0
			reloadPending = false
			reloadingUntil = 0
			table.insert(toolConnections, tool:GetAttributeChangedSignal("Mag"):Connect(onToolAttr))
			table.insert(toolConnections, tool:GetAttributeChangedSignal("Total"):Connect(refreshHud))
		end
	end
	local taken = def
	if taken then
		Sfx.warm(Guns.shot[taken.id], true)
		Sfx.flat(if Config.longClasses[taken.class] then Guns.drawLong else Guns.draw)
	elseif put then
		Sfx.flat(if Config.longClasses[put.class] then Guns.holsterLong else Guns.holster)
	end
	context.Enabled = equipped ~= nil
	if equipped == nil or isGrenade(def) then
		setAiming(false)
	end
	-- The shoulder camera stays on with empty hands (update() releases it when dead, seated or downed):
	-- only the gun state goes, so a weapon switch does not snap the view to centre and back.
	if equipped == nil then
		releaseGun()
	end
	refreshHud()
end

local function watchCharacter(char: Model)
	equip(char:FindFirstChildOfClass("Tool"))
	char.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			equip(child)
		end
	end)
	char.ChildRemoved:Connect(function(child)
		if child == equipped then
			equip(nil)
		end
	end)
end

-- Hit marker colour: red on a headshot or a body going down, yellow on a body, white on anything else.
local function paintHit(now: number)
	local color = HIT_WHITE
	if hitHead or now - killAt <= HIT_KILL_WINDOW then
		color = HIT_RED
	elseif hitKind == "player" or hitKind == "npc" then
		color = HIT_YELLOW
	end
	for _, bar in hitBars do
		bar.BackgroundColor3 = color
	end
end

-- HitConfirm(kind, headshot): kind is "player" | "npc" | "vehicle".
local function showHit(kind: string, headshot: boolean)
	local now = os.clock()
	hitKind = if type(kind) == "string" then kind else ""
	hitHead = headshot == true
	hitUntil = now + HIT_SECONDS
	Sfx.flat(if hitHead then Guns.hitHead else Guns.hit, 1, if hitKind == "vehicle" then 0.7 else 1)
	paintHit(now)
	hitMarker.Visible = true
end

-- Once a frame: watches shot bodies for going down (a player at 1 health or less, an NPC at 0) and runs the marker.
local function watchTargets(now: number)
	for i = #shotTargets, 1, -1 do
		local t = shotTargets[i]
		local floor = if t.isPlayer then 1 else 0
		if t.before > floor and t.humanoid.Health <= floor then
			killAt = now
			Sfx.flat(Guns.kill)
			table.remove(shotTargets, i)
		elseif now - t.at > TARGET_MEMORY or t.humanoid.Parent == nil then
			table.remove(shotTargets, i)
		end
	end
	if hitMarker.Visible then
		if now >= hitUntil then
			hitMarker.Visible = false
		else
			paintHit(now)
		end
	end
end

local function touchButton(name: string, text: string, pos: UDim2, size: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = Color3.fromRGB(170, 50, 45)
	b.BackgroundTransparency = 0.25
	b.Font = Enum.Font.GothamBold
	b.TextSize = 16
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.AutoButtonColor = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = b
	b.Visible = false
	b.Parent = controlsGui
	return b
end

local function scopeFrame(name: string, color: Color3, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = scope
	return f
end

-- A transparent circle drawn only by its stroke.
local function scopeCircle(name: string, color: Color3, z: number): (Frame, UIStroke)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = f
	f.Parent = scope
	return f, stroke
end

-- The sniper scope: a black mask with a clear circle, a dark rim, hairlines with ticks, three thick posts (left,
-- right, bottom) and a red centre dot. One CanvasGroup so it fades as a whole. Laid out by layoutScope.
local function buildScope()
	scope = Instance.new("CanvasGroup")
	scope.Name = "Scope"
	scope.BackgroundTransparency = 1
	scope.Size = UDim2.fromScale(1, 1)
	scope.GroupTransparency = 1
	scope.ZIndex = 1
	scope.Visible = false
	scope.Parent = gui
	local black = Color3.new(0, 0, 0)
	scopeTop = scopeFrame("Top", black, 1)
	scopeBottom = scopeFrame("Bottom", black, 1)
	scopeLeft = scopeFrame("Left", black, 1)
	scopeRight = scopeFrame("Right", black, 1)
	-- A transparent circle with a very thick black stroke blacks out the square's corners.
	scopeMask, scopeMaskStroke = scopeCircle("Mask", black, 1)
	local rimStroke: UIStroke
	scopeRim, rimStroke = scopeCircle("Rim", SCOPE_RIM_COLOR, 2)
	rimStroke.Thickness = SCOPE_RIM
	scopeLineH = scopeFrame("LineH", black, 3)
	scopeLineH.AnchorPoint = Vector2.new(0.5, 0.5)
	scopeLineV = scopeFrame("LineV", black, 3)
	scopeLineV.AnchorPoint = Vector2.new(0.5, 0.5)
	scopePostL = scopeFrame("PostLeft", black, 3)
	scopePostL.AnchorPoint = Vector2.new(0, 0.5)
	scopePostR = scopeFrame("PostRight", black, 3)
	scopePostR.AnchorPoint = Vector2.new(1, 0.5)
	scopePostB = scopeFrame("PostBottom", black, 3)
	scopePostB.AnchorPoint = Vector2.new(0.5, 1)
	for _ = 1, #SCOPE_ARMS * #SCOPE_TICKS do
		local mark = scopeFrame("Tick", black, 3)
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		table.insert(scopeTicks, mark)
	end
	scopeDot = scopeFrame("Dot", SCOPE_DOT_COLOR, 4)
	scopeDot.AnchorPoint = Vector2.new(0.5, 0.5)
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(0.5, 0)
	dotCorner.Parent = scopeDot
end

-- One thin closed circle, sized every frame by the bloom.
local function buildCrosshair()
	crosshair = Instance.new("Frame")
	crosshair.Name = "Ring"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.BackgroundTransparency = 1
	crosshair.BorderSizePixel = 0
	crosshair.ZIndex = 2
	crosshair.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = crosshair
	ringStroke = Instance.new("UIStroke")
	ringStroke.Color = RING_COLOR
	ringStroke.Parent = crosshair
	crosshair.Parent = gui
end

-- A small X at the ring, two crossed bars; sized by layoutHud.
local function buildHitMarker()
	hitMarker = Instance.new("Frame")
	hitMarker.Name = "HitMarker"
	hitMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	hitMarker.Position = UDim2.fromScale(0.5, 0.5)
	hitMarker.BackgroundTransparency = 1
	hitMarker.BorderSizePixel = 0
	hitMarker.ZIndex = 3
	hitMarker.Visible = false
	for _, angle in { 45, -45 } do
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.new(1.41, 0, 0, 2) -- the diagonal of the marker's square
		bar.Rotation = angle
		bar.BackgroundColor3 = HIT_WHITE
		bar.BorderSizePixel = 0
		bar.ZIndex = 3
		bar.Parent = hitMarker
		table.insert(hitBars, bar)
	end
	hitMarker.Parent = gui
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "WeaponHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	controlsGui = Instance.new("ScreenGui")
	controlsGui.Name = "WeaponControls"
	controlsGui.ResetOnSpawn = false

	buildScope()
	buildCrosshair()
	buildHitMarker()

	touchFire = touchButton("TouchFire", "FIRE", UDim2.new(1, -90, 1, -220), 86)
	touchReload = touchButton("TouchReload", "R", UDim2.new(1, -170, 1, -170), 54)
	touchReload.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
	touchReload.Activated:Connect(reload)
end

local function action(parent: InputContext, name: string, keys: { Enum.KeyCode }, button: GuiButton?): InputAction
	local a = Instance.new("InputAction")
	a.Name = name
	a.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local b = Instance.new("InputBinding")
		b.KeyCode = key
		b.Parent = a
	end
	if button then
		local b = Instance.new("InputBinding")
		b.Name = "Touch"
		b.UIButton = button
		b.Parent = a
	end
	a.Parent = parent
	return a
end

function WeaponController:Start()
	buildGui()
	context = Instance.new("InputContext")
	context.Name = "Weapon"
	context.Priority = 1000
	context.Sink = false
	context.Enabled = false
	local fire = action(context, "Fire", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 }, touchFire)
	local reloadAction = action(context, "Reload", { Enum.KeyCode.R, Enum.KeyCode.ButtonX })
	local aim = action(context, "Aim", { Enum.KeyCode.F, Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2 })
	context.Parent = gui

	-- Always on, armed or not: the camera shoulder swap.
	local cameraContext = Instance.new("InputContext")
	cameraContext.Name = "Camera"
	cameraContext.Priority = 1000
	cameraContext.Sink = false
	cameraContext.Enabled = true
	local swapKey = action(cameraContext, "ShoulderSwap", { Enum.KeyCode.Backquote, Enum.KeyCode.DPadRight })
	cameraContext.Parent = gui
	local savedSide = player:GetAttribute("ShoulderSide")
	shoulderSide = if type(savedSide) == "number" and savedSide < 0 then -1 else 1
	player:SetAttribute("ShoulderSide", shoulderSide)

	-- A panel (wheel, inventory, quick-time event) takes the hands off the gun.
	Modal.changed:Connect(function()
		if Modal.any() then
			firing = false
			if aiming then
				setAiming(false)
			end
		end
		controlsGui.Enabled = not Modal.any()
	end)
	fire.Pressed:Connect(function()
		if Modal.any() then
			return
		end
		firing = true
		dryClicked = false
		shoot()
	end)
	fire.Released:Connect(function()
		firing = false
	end)
	reloadAction.Pressed:Connect(reload)
	aim.Pressed:Connect(function()
		setAiming(true)
	end)
	aim.Released:Connect(function()
		setAiming(false)
	end)
	swapKey.Pressed:Connect(function()
		if not Modal.any() then
			swapShoulder()
		end
	end)

	Net.onClientEvent("HitConfirm", showHit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshHud)
	UserInputService.InputChanged:Connect(onWheel)

	RunService:BindToRenderStep(OFFSET_STEP, Enum.RenderPriority.Camera.Value - 1, writeOffset)
	RunService:BindToRenderStep(GUN_STEP, Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		update(dt)
		watchTargets(os.clock())
		local waited = waitingShot
		if waited ~= nil and os.clock() - waited > GUN_UP_WAIT * 2 then
			waitingShot = nil -- something else came first (a reload, a panel)
		elseif waited ~= nil or (firing and def and (def :: Config.WeaponDef).auto) then
			shoot()
		end
		if reloadingUntil > 0 and os.clock() > reloadingUntil + 1 and reloadPending then
			reloadPending = false -- the server refused; stop waiting
			reloadingUntil = 0
			refreshHud()
		end
	end)

	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	controlsGui.Parent = playerGui
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

return WeaponController
