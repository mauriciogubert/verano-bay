--!strict
-- WeaponController (GAME_PROMPT 7.6, combat-movement plan Group B): fires the equipped weapon
-- through the Input Action System with a physical aim. The client casts for instant feedback
-- (muzzle flash, tracer, blood, hit marker) and sends FireWeapon; the server re-casts and applies
-- the damage.
--   Fire: left mouse, R2, or the touch FIRE button. Reload: R, X, or the touch button.
--   Aim: right mouse or L2 tightens the shot (CameraFeelController narrows the FOV); the K7 rifle gets a scope.
--   Camera: with a gun out (and not seated) the camera sits over the shoulder, the mouse is
--   locked, the character faces the camera yaw, and the crosshair is drawn where the barrel
--   really points. The barrel springs toward the camera ray's hit point and carries sway and recoil.
--   Touch: the target gets a 6 degree aim assist. Mouse and gamepad: no assist.
-- Player attributes written here (client only): LocalAimPitch (barrel pitch, radians), LocalAimYaw (barrel yaw
-- minus camera yaw, radians), Aiming and Scoped (booleans) and LocalShotAt (os.clock of the last shot, read by
-- AnimController).
-- CameraFeelController owns the camera FieldOfView and the zoom distance.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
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
local SCOPE_WEAPON = "K7"
local AIM_SEND_INTERVAL = 0.1 -- seconds; at most 10 AimPitch messages a second
local AIM_SEND_DELTA = 0.02 -- radians
local OFFSET_SPEED = 12
local SWAY_SPEED = 6
local RETICLE_MAX = 96 -- pixels, the widest the ring grows
local RETICLE_MOVE = 42 -- pixels added at RETICLE_FULL_SPEED
local RETICLE_FULL_SPEED = 25 -- studs/s
local RETICLE_TARGET = Color3.fromRGB(170, 30, 30) -- ring colour over a body
-- MovementController's AlignOrientation owns the body in these states.
local BODY_OWNED: { [string]: boolean } = { Slide = true, Dive = true, Prone = true, Vault = true }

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

-- Aim state (alive only while a gun is out).
local camActive = false
local gunActive = false -- the barrel, crosshair and aim attributes are live (a gun is out)
local camHumanoid: Humanoid? = nil
local prevAutoRotate = true
local prevMouseIcon = true
local spring: Aim.Spring? = nil
local recoil = Aim.newRecoil()
local swayAmp = 0
local barrelDir: Vector3? = nil
local bodyYaw: number? = nil -- the eased facing of the body, radians; nil while the body is not ours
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

local gui: ScreenGui -- crosshair, scope and hit marker; ignores insets so it lines up with the camera ray
local controlsGui: ScreenGui -- ammo label and touch buttons; default safe insets
local ammoLabel: TextLabel
local crosshair: Frame
local crosshairRing: UIStroke
local scope: Frame
local scopeTop: Frame
local scopeBottom: Frame
local scopeLeft: Frame
local scopeRight: Frame
local scopeRing: Frame
local scopeLineH: Frame
local scopeLineV: Frame
local hitMarker: TextLabel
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

local function isScoped(): boolean
	return aiming and def ~= nil and (def :: Config.WeaponDef).id == SCOPE_WEAPON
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
	end
	ammoLabel.Visible = show
	crosshair.Visible = show and gunActive and not isScoped()
	scope.Visible = show and gunActive and isScoped()
	touchFire.Visible = show and isTouch()
	touchReload.Visible = show and isTouch()
	if tool and d then
		local total = (tool:GetAttribute("Total") :: number?) or 0
		local reloading = os.clock() < reloadingUntil
		ammoLabel.Text = if reloading then `{d.name}   Reloading...` else `{d.name}   {localMag} / {total}`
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

-- Where the camera ray through the screen centre lands, as a world point (touch: with assist).
local function aimPoint(camera: Camera, d: Config.WeaponDef, params: RaycastParams): Vector3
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
			return best.Position
		end
	end
	local result = Workspace:Raycast(ray.Origin, ray.Direction.Unit * 1000, params)
	return if result then result.Position else ray.Origin + ray.Direction.Unit * 1000
end

local function isFlesh(inst: Instance): boolean
	local model = inst:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end

local function layoutScope(viewport: Vector2)
	local side = math.floor(math.min(viewport.X, viewport.Y) * 0.9)
	local x0 = math.floor((viewport.X - side) / 2)
	local y0 = math.floor((viewport.Y - side) / 2)
	scopeTop.Position = UDim2.fromOffset(0, 0)
	scopeTop.Size = UDim2.fromOffset(viewport.X, y0)
	scopeBottom.Position = UDim2.fromOffset(0, y0 + side)
	scopeBottom.Size = UDim2.fromOffset(viewport.X, viewport.Y - y0 - side + 1)
	scopeLeft.Position = UDim2.fromOffset(0, y0)
	scopeLeft.Size = UDim2.fromOffset(x0, side)
	scopeRight.Position = UDim2.fromOffset(x0 + side, y0)
	scopeRight.Size = UDim2.fromOffset(viewport.X - x0 - side + 1, side)
	scopeRing.Position = UDim2.fromOffset(viewport.X / 2, viewport.Y / 2)
	scopeRing.Size = UDim2.fromOffset(side, side)
	local stroke = scopeRing:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Thickness = math.ceil(side * 0.25) -- the ring has to cover the square's corners
	end
	scopeLineH.Position = UDim2.fromOffset(viewport.X / 2, viewport.Y / 2)
	scopeLineH.Size = UDim2.fromOffset(side, 2)
	scopeLineV.Position = UDim2.fromOffset(viewport.X / 2, viewport.Y / 2)
	scopeLineV.Size = UDim2.fromOffset(2, side)
end

local function sendAimPitch(pitch: number)
	lastAimSent = pitch
	lastAimSentAt = os.clock()
	Net.fireServer("AimPitch", math.clamp(pitch, -1.6, 1.6))
end

-- Puts the gun state back: barrel spring, aim attributes, crosshair and scope.
local function releaseGun()
	if not gunActive then
		return
	end
	gunActive = false
	spring = nil
	barrelDir = nil
	swayAmp = 0
	recoil = Aim.newRecoil()
	player:SetAttribute("LocalAimPitch", nil)
	player:SetAttribute("LocalAimYaw", nil)
	lastYawAttr = 0
	player:SetAttribute("Scoped", nil)
	lastScoped = false
	player:SetAttribute("Aiming", false)
	lastPitchAttr = 0
	if lastAimSent ~= 0 then
		sendAimPitch(0)
	end
	crosshair.Visible = false
	scope.Visible = false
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
	bodyYaw = nil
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

-- Once a frame on foot: the locked shoulder camera and body yaw (always on), then, with a gun out, the
-- spring-driven barrel and the crosshair.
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

	-- Camera.
	local offset = if aiming and armed then cfg.aimOffset else cfg.offset
	local localMove = player:GetAttribute("LocalMove")
	local lowY: number? = if type(localMove) == "string" then (cfg.lowOffsetY :: any)[localMove] else nil
	local current = humanoid.CameraOffset
	-- X and Z follow the aim offset; Y eases to the low-body height with a time constant (a Prone camera sits low).
	local easeY = 1 - math.exp(-dt / cfg.offsetEaseSeconds)
	local nextY = current.Y + ((lowY or offset.y) - current.Y) * easeY
	local nextXZ = current:Lerp(Vector3.new(offset.x, current.Y, offset.z), math.min(1, dt * OFFSET_SPEED))
	humanoid.CameraOffset = Vector3.new(nextXZ.X, nextY, nextXZ.Z)
	if isMouse() and UserInputService:GetFocusedTextBox() == nil and not GuiService.MenuIsOpen and not panelOpen() then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	else
		if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		UserInputService.MouseIconEnabled = prevMouseIcon
	end

	-- The body eases toward the camera yaw (never more than bodyYawMaxLag behind), unless MovementController's
	-- AlignOrientation owns it.
	local move = player:GetAttribute("LocalMove")
	humanoid.AutoRotate = false
	if not (type(move) == "string" and BODY_OWNED[move]) and not humanoid.PlatformStand then
		local look = camera.CFrame.LookVector
		local camYaw = math.atan2(-look.X, -look.Z)
		local forward = root.CFrame.LookVector
		local rootYaw = math.atan2(-forward.X, -forward.Z)
		local lag = Aim.angleDiff(bodyYaw or rootYaw, camYaw) -- positive: the body is right of the camera
		local maxLag = math.rad(CameraConfig.bodyYawMaxLag)
		lag = math.clamp(CameraFeel.damp(lag, 0, dt, CameraConfig.bodyYawTau), -maxLag, maxLag)
		local nextYaw = camYaw - lag
		bodyYaw = nextYaw
		if math.abs(Aim.angleDiff(rootYaw, nextYaw)) > 0.005 then
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, nextYaw, 0)
		end
	else
		bodyYaw = nil
	end

	if not armed or tool == nil or d == nil then
		releaseGun()
		return
	end

	-- Barrel: spring toward the camera ray's hit point, plus sway and recoil.
	local params = paramsFor(char)
	local muzzle = muzzleOf(tool)
	local origin = if muzzle then muzzle.WorldPosition else root.Position + Vector3.new(0, 1.5, 0)
	local camLook = camera.CFrame.LookVector
	local target = aimPoint(camera, d, params)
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
	local velocity = root.AssemblyLinearVelocity
	local speed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local ampTarget = Aim.swayAmplitude(if type(move) == "string" then move else "Walk", speed)
	swayAmp += (ampTarget - swayAmp) * math.min(1, dt * SWAY_SPEED)
	local swayYaw, swayPitch = Aim.sway(os.clock(), swayAmp)
	Aim.decay(recoil, dt)
	local yaw, pitch = Aim.compose(barrel, swayYaw, swayPitch, recoil)
	local dx, dy, dz = Aim.anglesToDir(yaw, pitch)
	local dir = Vector3.new(dx, dy, dz)
	barrelDir = dir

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
	if os.clock() - lastAimSentAt >= AIM_SEND_INTERVAL and math.abs(pitch - lastAimSent) > AIM_SEND_DELTA then
		sendAimPitch(pitch)
	end

	-- Crosshair at the screen position of where the barrel really points.
	local viewport = camera.ViewportSize
	if viewport ~= lastViewport then
		lastViewport = viewport
		layoutScope(viewport)
	end
	local hit = Workspace:Raycast(origin, dir * 1000, params)
	local point = if hit then hit.Position else origin + dir * 500
	local screen = camera:WorldToViewportPoint(point)
	local scoped = isScoped()
	if screen.Z > 0 and hudShown and not scoped then
		local pixelsPerDegree = viewport.Y / camera.FieldOfView
		local spread = Aim.crosshairSize(cfg.crosshairBase, pixelsPerDegree, swayAmp, recoil.pitch)
		local size = math.min(RETICLE_MAX, spread + RETICLE_MOVE * math.clamp(speed / RETICLE_FULL_SPEED, 0, 1))
		crosshairRing.Color = if hit and isFlesh(hit.Instance) then RETICLE_TARGET else Color3.new(1, 1, 1)
		crosshair.Position = UDim2.fromOffset(screen.X, screen.Y)
		crosshair.Size = UDim2.fromOffset(size, size)
		crosshair.Visible = true
	else
		crosshair.Visible = false
	end
	scope.Visible = hudShown and scoped
end

local function reload()
	local tool, d = equipped, def
	if tool == nil or d == nil or os.clock() < reloadingUntil then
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

local function shoot()
	local tool, d, char = equipped, def, character()
	if tool == nil or d == nil or char == nil then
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
	local dir = barrelDir or camera.CFrame.LookVector
	Net.fireServer("FireWeapon", d.id, netFrom, dir)
	player:SetAttribute("LocalShotAt", now)

	Muzzle.flash(muzzle, from)
	local dirs = if d.pellets > 1 then Logic.spread(dir, d.pellets, d.spreadDeg, rng) else { dir }
	for _, pellet in dirs do
		local result = Workspace:Raycast(netFrom, pellet * d.range, params)
		Tracer.draw(from, if result then result.Position else netFrom + pellet * d.range)
		if result and d.stun ~= true and isFlesh(result.Instance) then
			Blood.burst(result.Position, result.Normal)
		end
	end
	Aim.kick(recoil, d.recoilDeg, rand)
	refreshHud()
end

local function setAiming(on: boolean)
	aiming = on and equipped ~= nil
	player:SetAttribute("Aiming", aiming)
	refreshHud()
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
	if equipped == nil then
		setAiming(false)
		releaseCamera()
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

local function blackFrame(name: string, parent: Instance): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function buildScope()
	scope = Instance.new("Frame")
	scope.Name = "Scope"
	scope.BackgroundTransparency = 1
	scope.Size = UDim2.fromScale(1, 1)
	scope.ZIndex = 1
	scope.Visible = false
	scope.Parent = gui
	scopeTop = blackFrame("Top", scope)
	scopeBottom = blackFrame("Bottom", scope)
	scopeLeft = blackFrame("Left", scope)
	scopeRight = blackFrame("Right", scope)
	-- A transparent circle with a very thick black stroke blacks out the square's corners.
	scopeRing = Instance.new("Frame")
	scopeRing.Name = "Ring"
	scopeRing.AnchorPoint = Vector2.new(0.5, 0.5)
	scopeRing.BackgroundTransparency = 1
	scopeRing.BorderSizePixel = 0
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.5, 0)
	ringCorner.Parent = scopeRing
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = Color3.new(0, 0, 0)
	ringStroke.Thickness = 100
	ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ringStroke.Parent = scopeRing
	scopeRing.Parent = scope
	scopeLineH = blackFrame("LineH", scope)
	scopeLineH.AnchorPoint = Vector2.new(0.5, 0.5)
	scopeLineV = blackFrame("LineV", scope)
	scopeLineV.AnchorPoint = Vector2.new(0.5, 0.5)
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "WeaponHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	controlsGui = Instance.new("ScreenGui")
	controlsGui.Name = "WeaponControls"
	controlsGui.ResetOnSpawn = false

	ammoLabel = label("Ammo", controlsGui)
	ammoLabel.AnchorPoint = Vector2.new(1, 1)
	ammoLabel.Position = UDim2.new(1, -24, 1, -90)
	ammoLabel.Size = UDim2.fromOffset(300, 28)
	ammoLabel.TextSize = 20
	ammoLabel.TextXAlignment = Enum.TextXAlignment.Right
	ammoLabel.Visible = false

	buildScope()

	-- A thin hollow ring; PlayerGui-space position and size are set every frame.
	crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(Config.aim.crosshairBase, Config.aim.crosshairBase)
	crosshair.BackgroundTransparency = 1
	crosshair.BorderSizePixel = 0
	crosshair.ZIndex = 2
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = crosshair
	crosshairRing = Instance.new("UIStroke")
	crosshairRing.Thickness = 1.5
	crosshairRing.Color = Color3.new(1, 1, 1)
	crosshairRing.Parent = crosshair
	crosshair.Visible = false
	crosshair.Parent = gui

	hitMarker = label("HitMarker", gui)
	hitMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	hitMarker.Size = UDim2.fromOffset(30, 30)
	hitMarker.TextSize = 26
	hitMarker.Text = "x"
	hitMarker.ZIndex = 3
	hitMarker.Visible = false

	touchFire = touchButton("TouchFire", "FIRE", UDim2.new(1, -90, 1, -220), 86)
	touchReload = touchButton("TouchReload", "R", UDim2.new(1, -170, 1, -170), 54)
	touchReload.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
	touchReload.Activated:Connect(reload)
end

local function action(name: string, keys: { Enum.KeyCode }, button: GuiButton?): InputAction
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
	a.Parent = context
	return a
end

local function showHit(_kind: string, headshot: boolean)
	-- On the crosshair (where the barrel points), or the screen centre when it is hidden.
	hitMarker.Position = if crosshair.Visible then crosshair.Position else UDim2.fromScale(0.5, 0.5)
	hitMarker.TextColor3 = if headshot then Color3.fromRGB(255, 80, 70) else Color3.new(1, 1, 1)
	hitMarker.Visible = true
	task.delay(0.15, function()
		hitMarker.Visible = false
	end)
end

function WeaponController:Start()
	buildGui()
	context = Instance.new("InputContext")
	context.Name = "Weapon"
	context.Priority = 1000
	context.Sink = false
	context.Enabled = false
	local fire = action("Fire", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 }, touchFire)
	local reloadAction = action("Reload", { Enum.KeyCode.R, Enum.KeyCode.ButtonX })
	local aim = action("Aim", { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2 })
	context.Parent = gui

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

	Net.onClientEvent("HitConfirm", showHit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshHud)

	RunService.RenderStepped:Connect(function(dt: number)
		update(dt)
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
