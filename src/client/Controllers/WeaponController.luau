--!strict
-- WeaponController (GAME_PROMPT 7.6, combat-movement plan Group B, docs/plans/reference-video-2.md section 4):
-- fires the equipped weapon through the Input Action System. The client casts for instant feedback (muzzle
-- flash, tracer, blood, hit marker) and sends FireWeapon; the server re-casts and applies the damage.
--   Fire: left mouse, R2, or the touch FIRE button. Reload: R, X, or the touch button. Aim: right mouse or L2
--   (CameraFeelController pushes the camera in and narrows the FOV). With a class "grenade" weapon these do
--   nothing here: the grenade controller owns the throw.
--   Crosshair: a thin ring of 4 arcs, always at the screen centre, sized from def.cross (reference pixels of a
--   Config.aim.crosshairRefWidth-wide frame, scaled by the viewport width). A shot leaves the muzzle (kept within
--   2 studs of the head, never through a wall) toward the point the screen-centre ray hits, turned by a random
--   offset inside the ring; pellet guns add their pellet cone on top.
--   Scope (class "sniper"): aiming shows a full-screen scope; the mouse wheel steps through def.scope.
--   Shoulder: Q pressed twice (or DPadRight) swaps the camera shoulder, in the always-on InputContext "Camera".
--   On foot, armed or not, the camera sits over the shoulder (in camera space, see writeOffset) with the mouse
--   locked, and the body turns on a spring to face the camera (aiming, firing, a grenade in hand, a sidestep,
--   standing still) or its travel (see Aim.facingYaw). The barrel still springs toward the centre ray's hit point,
--   with sway and recoil, for the arm pose only.
--   Touch: the target gets a 6 degree aim assist. Mouse and gamepad: no assist.
-- Player attributes written here (client only): LocalAimPitch (barrel pitch, radians), LocalAimYaw (barrel yaw
-- minus camera yaw, radians), Aiming and Scoped (booleans), ScopeStep (1-based index into def.scope while scoped),
-- ShoulderSide (1 right shoulder, -1 left), LocalShotAt (os.clock of the last shot), LocalPumpAt (os.clock
-- when a shotgun pump starts) and LocalFaceYaw (the yaw the body is turning to, radians, Roblox yaw; nil while the
-- body is not turned here), read by AnimController and CameraFeelController.
-- CameraFeelController owns the camera FieldOfView and the zoom distance. The shoulder offset is kept in camera
-- space and written as Humanoid.CameraOffset just before the camera module runs, so it does not turn with the body.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Weapons)
local Logic = require(ReplicatedStorage.Shared.Logic.Weapons)
local Aim = require(ReplicatedStorage.Shared.Logic.Aim)
local CameraConfig = require(ReplicatedStorage.Shared.Config.Camera)
local CameraFeel = require(ReplicatedStorage.Shared.Logic.CameraFeel)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Tracer = require(ReplicatedStorage.Shared.Fx.Tracer)
local Muzzle = require(ReplicatedStorage.Shared.Fx.Muzzle)
local Blood = require(ReplicatedStorage.Shared.Fx.Blood)

local ASSIST_DEGREES = 6
local AIM_SEND_INTERVAL = 0.1 -- seconds; at most 10 AimPitch messages a second
local AIM_SEND_DELTA = 0.02 -- radians
local SWAY_SPEED = 6
local AIM_IN_SECONDS = 0.3 -- the ring eases to its aim size over this
local FIRE_FACE_SECONDS = 0.4 -- the body faces the camera this long after a shot
local PUMP_DELAY = 0.15 -- seconds from a shotgun shot to its pump (LocalPumpAt)
local RING_STROKE = 1.5 -- px
local RING_TRANSPARENCY = 0.15 -- white at 0.85 opacity
local RING_PAD = 3 -- px around the ring kept for the stroke
local RING_GAP_SIN = math.sin(math.rad(9)) -- each of the 4 gaps is 18 degrees wide
local RING_COLOR = Color3.new(1, 1, 1)
local RING_TARGET = Color3.fromRGB(170, 30, 30) -- ring colour over a body
-- The ring's four arcs: one clipped copy of the circle per screen quadrant, (x, y) signs; the gaps sit at the top,
-- bottom, left and right.
local QUADRANTS = { Vector2.new(1, -1), Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(-1, -1) }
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
local AMMO_FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Light)
-- MovementController's AlignOrientation owns the body in these states.
local BODY_OWNED: { [string]: boolean } = { Slide = true, Dive = true, Prone = true, Vault = true, WallRun = true }
-- Leaving these lying states the camera height snaps back (offsetLeaveLowSeconds): the reference takes 0.1 s.
local FAST_LEAVE: { [string]: boolean } = { Slide = true, Prone = true }
local HEAD_HEIGHT = 1.5 -- studs: the camera module's focus height over an R6 root, added in the root's frame
local OFFSET_STEP = "VeranoCameraOffset"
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

-- Camera and aim state (the gun part is alive only while a gun is out).
local camActive = false
local gunActive = false -- the barrel, crosshair and aim attributes are live (a gun is out)
local camHumanoid: Humanoid? = nil
local prevAutoRotate = true
local prevMouseIcon = true
local spring: Aim.Spring? = nil
local recoil = Aim.newRecoil()
local swayAmp = 0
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
local lastYawAttr = 0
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
local lastShoulderTap = -math.huge

-- Crosshair, bloom and scope.
local aimT = 0 -- the ring's aim-in blend, 0 hip to 1 aimed
local bloomPeak = 0 -- ring bloom right after the last shot, reference pixels
local moveSpeed = 0 -- horizontal speed last frame, studs/s
local coneDeg = 0 -- radius of the next shot's random offset, degrees
local ringDiameter = -1 -- px, as last laid out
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
local ammoFrame: Frame
local magLabel: TextLabel
local nameLabel: TextLabel
local reserveLabel: TextLabel
local crosshair: Frame
local ringClips: { Frame } = {}
local ringFrames: { Frame } = {}
local ringStrokes: { UIStroke } = {}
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

local function isMouse(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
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
		if scopedNow then
			blurStart = os.clock()
		end
	end
	ammoFrame.Visible = show and not scopedNow
	touchFire.Visible = show and isTouch()
	touchReload.Visible = show and isTouch() and not isGrenade(d)
	if tool and d then
		local total = (tool:GetAttribute("Total") :: number?) or 0
		nameLabel.Text = d.name
		if isGrenade(d) then
			magLabel.Text = tostring(total)
			reserveLabel.Visible = false
		else
			magLabel.Text = tostring(localMag)
			reserveLabel.Visible = true
			if os.clock() < reloadingUntil then
				reserveLabel.Text = "RELOADING"
			else
				reserveLabel.Text = tostring(math.max(0, total - localMag)) -- Total includes the magazine
			end
		end
	end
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

-- Lays the 4 arcs out for a ring this many pixels across (skipped when it barely changed).
local function layoutRing(diameter: number)
	if math.abs(diameter - ringDiameter) < 0.25 then
		return
	end
	ringDiameter = diameter
	local half = diameter / 2 + RING_PAD
	local gap = diameter / 2 * RING_GAP_SIN
	local side = math.max(0, half - gap)
	crosshair.Size = UDim2.fromOffset(half * 2, half * 2)
	for i, q in QUADRANTS do
		local x0 = if q.X > 0 then half + gap else 0
		local y0 = if q.Y > 0 then half + gap else 0
		ringClips[i].Position = UDim2.fromOffset(x0, y0)
		ringClips[i].Size = UDim2.fromOffset(side, side)
		ringFrames[i].Position = UDim2.fromOffset(half - x0, half - y0)
		ringFrames[i].Size = UDim2.fromOffset(diameter, diameter)
	end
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
	local magSize = math.clamp(math.floor(viewport.Y / 30 + 0.5), 24, 100)
	magLabel.TextSize = magSize
	magLabel.Size = UDim2.fromOffset(0, magSize)
	ringDiameter = -1 -- lay the ring out again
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

local function sendAimPitch(pitch: number)
	lastAimSent = pitch
	lastAimSentAt = os.clock()
	Net.fireServer("AimPitch", math.clamp(pitch, -1.6, 1.6))
end

-- Puts the gun state back: barrel spring, aim attributes, crosshair, scope and its blur.
local function releaseGun()
	if not gunActive then
		return
	end
	gunActive = false
	spring = nil
	swayAmp = 0
	recoil = Aim.newRecoil()
	aimT = 0
	coneDeg = 0
	scopeAlpha = 0
	setBlur(nil)
	player:SetAttribute("LocalAimPitch", nil)
	player:SetAttribute("LocalAimYaw", nil)
	lastYawAttr = 0
	player:SetAttribute("Scoped", nil)
	player:SetAttribute("ScopeStep", nil)
	lastScoped = false
	player:SetAttribute("Aiming", false)
	lastPitchAttr = 0
	if lastAimSent ~= 0 then
		sendAimPitch(0)
	end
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
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	UserInputService.MouseIconEnabled = prevMouseIcon
end

-- True while a click-driven panel (shop, dealer, phone) is showing: the mouse must stay free for it.
local PANEL_GUIS = { "ShopPanel", "Dealer", "Phone" }

local function panelOpen(): boolean
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return false
	end
	for _, name in PANEL_GUIS do
		local screen = playerGui:FindFirstChild(name)
		if screen then
			for _, child in screen:GetChildren() do
				if child:IsA("Frame") and child.Visible then
					return true
				end
			end
		end
	end
	return false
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
		prevMouseIcon = UserInputService.MouseIconEnabled
	end
	local armed = tool ~= nil and d ~= nil
	if armed and not gunActive then
		gunActive = true
		lastYawAttr = math.huge -- force the first LocalAimYaw write
		refreshHud()
	end
	local now = os.clock()
	local moveAttr = player:GetAttribute("LocalMove")
	local move = if type(moveAttr) == "string" then moveAttr else "Walk"
	local velocity = root.AssemblyLinearVelocity
	local speed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	moveSpeed = speed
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
	if shoulderSide ~= camSide then
		camSide = shoulderSide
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
	local slide = move == "Slide" and not useAim
	local xTarget = if slide then cfg.slideOffset.x else offset.x
	local zTarget = if slide then cfg.slideOffset.z else offset.z
	camX = CameraFeel.damp(camX, xTarget * shoulderSide, dt, camXTau)
	camY = CameraFeel.damp(camY, lowY or offset.y, dt, camYTau)
	camZ = CameraFeel.damp(camZ, zTarget, dt, camYTau)
	if isMouse() and UserInputService:GetFocusedTextBox() == nil and not GuiService.MenuIsOpen and not panelOpen() then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	else
		if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		UserInputService.MouseIconEnabled = prevMouseIcon
	end

	-- Body facing: the camera yaw while aiming, firing, holding a grenade or sidestepping, and standing still;
	-- otherwise the travel direction (back-pedalling faces the camera). The body's lag behind that target rides a
	-- critically damped spring (bodyYawSettle, bodyYawAimSettle facing the camera), so a 90 degree turn takes
	-- 0.2-0.3 s with no jump on its first frame. LocalFaceYaw tells AnimController the target, so a body still
	-- turning does not flip the walk to a strafe. MovementController's AlignOrientation owns the body in BODY_OWNED
	-- states.
	humanoid.AutoRotate = false
	if not BODY_OWNED[move] and not humanoid.PlatformStand then
		local look = camera.CFrame.LookVector
		local camYaw = math.atan2(-look.X, -look.Z)
		local travelYaw: number? = if speed >= 1 then math.atan2(-velocity.X, -velocity.Z) else nil
		local busy = aiming or now - lastShot < FIRE_FACE_SECONDS or isGrenade(d)
		local faceCamera = move == "Sidestep" or (armed and busy)
		local targetYaw = Aim.facingYaw(camYaw, travelYaw, faceCamera)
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

	if not armed or tool == nil or d == nil then
		releaseGun()
		return
	end

	-- Barrel (arm pose only): spring toward the centre ray's hit point, plus sway and recoil.
	local params = paramsFor(char)
	local muzzle = muzzleOf(tool)
	local origin = if muzzle then muzzle.WorldPosition else root.Position + Vector3.new(0, 1.5, 0)
	local camLook = camera.CFrame.LookVector
	local target, centreHit = aimPoint(camera, d, params)
	local toTarget = target - origin
	if toTarget.Magnitude < 1 or toTarget:Dot(camLook) < 0 then
		toTarget = camLook -- the hit point is at or behind the muzzle: just point where the camera does
	end
	local targetYaw, targetPitch = Aim.dirToAngles(toTarget.X, toTarget.Y, toTarget.Z)
	local barrel = spring
	if barrel == nil then
		barrel = Aim.newSpring(targetYaw, targetPitch)
		spring = barrel
	end
	Aim.step(barrel, targetYaw, targetPitch, dt)
	local ampTarget = Aim.swayAmplitude(move, speed)
	swayAmp += (ampTarget - swayAmp) * math.min(1, dt * SWAY_SPEED)
	local swayYaw, swayPitch = Aim.sway(now, swayAmp)
	Aim.decay(recoil, dt)
	local yaw, pitch = Aim.compose(barrel, swayYaw, swayPitch, recoil)

	-- Replicate the pose inputs.
	if math.abs(pitch - lastPitchAttr) > 0.005 then
		lastPitchAttr = pitch
		player:SetAttribute("LocalAimPitch", math.round(pitch * 100) / 100)
	end
	-- Barrel yaw minus camera yaw. Yaw is atan2(-x, -z), so a larger yaw points further left: positive = barrel
	-- left of the camera (Aim.angleDiff(from, to) is to - from).
	local aimYaw = Aim.angleDiff(math.atan2(-camLook.X, -camLook.Z), yaw)
	if math.abs(aimYaw - lastYawAttr) > 0.005 then
		lastYawAttr = aimYaw
		player:SetAttribute("LocalAimYaw", math.round(aimYaw * 100) / 100)
	end
	player:SetAttribute("Aiming", aiming)
	if now - lastAimSentAt >= AIM_SEND_INTERVAL and math.abs(pitch - lastAimSent) > AIM_SEND_DELTA then
		sendAimPitch(pitch)
	end

	-- Crosshair ring at the screen centre. Its size is also the next shot's cone (none while scoped).
	local cross = d.cross
	local scoped = isScoped()
	aimT = Aim.aimEase(aimT, aiming, dt, AIM_IN_SECONDS)
	local bloom = Aim.bloomAt(bloomPeak, now - lastShot, cross.recover)
	local diameter = Aim.crosshairSize(cross, speed, aimT, bloom, move == "Sidestep") * Aim.refScale(viewport.X)
	coneDeg = if scoped then 0 else Aim.coneDegrees(diameter, viewport.Y, camera.FieldOfView)
	local showRing = hudShown and not scoped and scopeAlpha <= 0 and not isGrenade(d)
	showRing = showRing and Aim.crosshairShown(cross, speed, bloom)
	if showRing then
		layoutRing(diameter)
		local color = if centreHit and isFlesh(centreHit) then RING_TARGET else RING_COLOR
		for _, stroke in ringStrokes do
			stroke.Color = color
		end
	end
	crosshair.Visible = showRing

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
	if tool == nil or d == nil or isGrenade(d) or os.clock() < reloadingUntil then
		return
	end
	local total = (tool:GetAttribute("Total") :: number?) or 0
	if localMag >= d.mag or total <= localMag then
		return
	end
	reloadPending = true
	reloadingUntil = os.clock() + d.reloadSeconds
	Net.fireServer("Reload", d.id)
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
	if tool == nil or d == nil or char == nil or isGrenade(d) then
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
	-- The server ignores shots in passive mode, so do not draw one or spend a round.
	if player:GetAttribute("Passive") == true then
		return
	end
	local now = os.clock()
	if now < reloadingUntil or now - lastShot < Logic.interval(d) then
		return
	end
	if localMag <= 0 then
		reload()
		return
	end
	-- This shot leaves inside the ring as it is now, then blooms it for the next one.
	local cross = d.cross
	local bloomNow = Aim.bloomAt(bloomPeak, now - lastShot, cross.recover)
	bloomPeak = Aim.bloomKick(cross, bloomNow, Aim.crosshairBase(cross, moveSpeed, aimT))
	local spreadDeg = coneDeg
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
	-- The server accepts origins within Config.originTolerance of the head: keep the sent origin
	-- close to the head (the head-to-netFrom line lies on the wall-checked head-to-muzzle line).
	local netFrom = from
	local off = from - head.Position
	if off.Magnitude > 2 then
		netFrom = head.Position + off.Unit * 2
	end
	-- From the sent origin toward the point the screen-centre ray hits, turned by a random offset inside the ring.
	local camLook = camera.CFrame.LookVector
	local target = aimPoint(camera, d, params)
	local toTarget = target - netFrom
	local base = if toTarget.Magnitude >= 1 and toTarget:Dot(camLook) > 0 then toTarget.Unit else camLook
	local offYaw, offPitch = Aim.randomInDisc(spreadDeg, rand)
	local dx, dy, dz = Aim.offsetDir(base.X, base.Y, base.Z, offYaw, offPitch)
	local dir = Vector3.new(dx, dy, dz).Unit
	Net.fireServer("FireWeapon", d.id, netFrom, dir)
	player:SetAttribute("LocalShotAt", now)
	if d.class == "shotgun" then
		task.delay(PUMP_DELAY, function()
			player:SetAttribute("LocalPumpAt", os.clock())
		end)
	end

	Muzzle.flash(muzzle, from, d.class)
	local dirs = if d.pellets > 1 then Logic.spread(dir, d.pellets, d.spreadDeg, rng) else { dir }
	for _, pellet in dirs do
		local result = Workspace:Raycast(netFrom, pellet * d.range, params)
		Tracer.draw(from, if result then result.Position else netFrom + pellet * d.range)
		if result and isFlesh(result.Instance) then
			noteTarget(result.Instance, now)
			if d.stun ~= true then
				Blood.burst(result.Position, result.Normal)
			end
		end
	end
	Aim.kick(recoil, d.recoilDeg, rand)
	refreshHud()
end

local function setAiming(on: boolean)
	aiming = on and equipped ~= nil and not isGrenade(def)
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
	end
end

local function swapShoulder()
	if UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	shoulderSide = -shoulderSide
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
	equipped = nil
	def = nil
	bloomPeak = 0
	scopeStep = 1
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

local function label(name: string, parent: Instance): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.4
	l.Parent = parent
	return l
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

-- The ring: 4 clip frames (one per quadrant, set apart by the gaps), each showing its quarter of a full circle.
local function buildCrosshair()
	crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.BackgroundTransparency = 1
	crosshair.BorderSizePixel = 0
	crosshair.ZIndex = 2
	crosshair.Visible = false
	for _ in QUADRANTS do
		local clip = Instance.new("Frame")
		clip.Name = "Arc"
		clip.BackgroundTransparency = 1
		clip.BorderSizePixel = 0
		clip.ClipsDescendants = true
		clip.ZIndex = 2
		local ring = Instance.new("Frame")
		ring.Name = "Ring"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.BackgroundTransparency = 1
		ring.BorderSizePixel = 0
		ring.ZIndex = 2
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ring
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = RING_STROKE
		stroke.Color = RING_COLOR
		stroke.Transparency = RING_TRANSPARENCY
		stroke.Parent = ring
		ring.Parent = clip
		clip.Parent = crosshair
		table.insert(ringClips, clip)
		table.insert(ringFrames, ring)
		table.insert(ringStrokes, stroke)
	end
	crosshair.Parent = gui
end

-- A small X at the screen centre, two crossed bars; sized by layoutHud.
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

-- Bottom right: the magazine as a big thin number, with the weapon name and the reserve in small text to its right.
local function buildAmmo()
	ammoFrame = Instance.new("Frame")
	ammoFrame.Name = "Ammo"
	ammoFrame.AnchorPoint = Vector2.new(1, 1)
	ammoFrame.Position = UDim2.new(1, -24, 1, -90)
	ammoFrame.Size = UDim2.fromOffset(0, 0)
	ammoFrame.AutomaticSize = Enum.AutomaticSize.XY
	ammoFrame.BackgroundTransparency = 1
	ammoFrame.Visible = false
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Right
	row.VerticalAlignment = Enum.VerticalAlignment.Bottom
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 8)
	row.Parent = ammoFrame
	ammoFrame.Parent = controlsGui

	magLabel = label("Mag", ammoFrame)
	magLabel.FontFace = AMMO_FONT
	magLabel.TextStrokeTransparency = 0.7
	magLabel.TextSize = 36
	magLabel.Size = UDim2.fromOffset(0, 36)
	magLabel.AutomaticSize = Enum.AutomaticSize.X
	magLabel.LayoutOrder = 1

	local info = Instance.new("Frame")
	info.Name = "Info"
	info.BackgroundTransparency = 1
	info.Size = UDim2.fromOffset(0, 0)
	info.AutomaticSize = Enum.AutomaticSize.XY
	info.LayoutOrder = 2
	local column = Instance.new("UIListLayout")
	column.FillDirection = Enum.FillDirection.Vertical
	column.HorizontalAlignment = Enum.HorizontalAlignment.Left
	column.SortOrder = Enum.SortOrder.LayoutOrder
	column.Parent = info
	info.Parent = ammoFrame

	nameLabel = label("Name", info)
	nameLabel.TextSize = 14
	nameLabel.Size = UDim2.fromOffset(0, 16)
	nameLabel.AutomaticSize = Enum.AutomaticSize.X
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.LayoutOrder = 1
	reserveLabel = label("Reserve", info)
	reserveLabel.Font = Enum.Font.Gotham
	reserveLabel.TextSize = 14
	reserveLabel.TextTransparency = 0.2
	reserveLabel.Size = UDim2.fromOffset(0, 16)
	reserveLabel.AutomaticSize = Enum.AutomaticSize.X
	reserveLabel.TextXAlignment = Enum.TextXAlignment.Left
	reserveLabel.LayoutOrder = 2
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "WeaponHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	controlsGui = Instance.new("ScreenGui")
	controlsGui.Name = "WeaponControls"
	controlsGui.ResetOnSpawn = false

	buildAmmo()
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
	local aim = action(context, "Aim", { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2 })
	context.Parent = gui

	-- Always on, armed or not: the camera shoulder swap (Q twice within shoulderSwapTap, or DPadRight once).
	local cameraContext = Instance.new("InputContext")
	cameraContext.Name = "Camera"
	cameraContext.Priority = 1000
	cameraContext.Sink = false
	cameraContext.Enabled = true
	local swapKey = action(cameraContext, "ShoulderSwap", { Enum.KeyCode.Q })
	local swapPad = action(cameraContext, "ShoulderSwapPad", { Enum.KeyCode.DPadRight })
	cameraContext.Parent = gui
	local savedSide = player:GetAttribute("ShoulderSide")
	shoulderSide = if type(savedSide) == "number" and savedSide < 0 then -1 else 1
	player:SetAttribute("ShoulderSide", shoulderSide)

	fire.Pressed:Connect(function()
		firing = true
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
		local now = os.clock()
		if now - lastShoulderTap <= Config.aim.shoulderSwapTap then
			lastShoulderTap = -math.huge
			swapShoulder()
		else
			lastShoulderTap = now
		end
	end)
	swapPad.Pressed:Connect(swapShoulder)

	Net.onClientEvent("HitConfirm", showHit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshHud)
	UserInputService.InputChanged:Connect(onWheel)

	RunService:BindToRenderStep(OFFSET_STEP, Enum.RenderPriority.Camera.Value - 1, writeOffset)
	RunService.RenderStepped:Connect(function(dt: number)
		update(dt)
		watchTargets(os.clock())
		if firing and def and (def :: Config.WeaponDef).auto then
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
