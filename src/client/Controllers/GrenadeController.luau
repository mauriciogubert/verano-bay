--!strict
-- GrenadeController (docs/plans/reference-video-2.md section 5): the thrown weapon (class "grenade", FRAG).
--   While a grenade Tool is equipped: the aim arc, 11 white dots from the right hand along the throw's ballistic
--   path (grenade.speed along the camera look raised Grenade.RAISE_DEG, Workspace.Gravity) until it hits, and a
--   flat yellow glowing disc where it lands. Hidden during a throw.
--   Left click (R2, or the touch THROW button) throws when the Tool's Mag is above 0 and reloadSeconds have passed
--   since the last release: LocalThrowAt = os.clock() for the throw animation, Grenade.RELEASE later (the release
--   in that animation) ThrowGrenade(origin, velocity) goes to the server and a local copy flies and explodes.
--   GrenadeFx(userId, origin, velocity, blastPos, blastDelay): another player's grenade, drawn the same way.
-- The "Grenade" InputContext sits above WeaponController's and is enabled only while a grenade is equipped.
-- Player attribute written here (client only): LocalThrowAt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Weapons)
local Explosion = require(Shared.Fx.Explosion)
local Guns = require(Shared.Config.Sounds.Guns)
local Sfx = require(Shared.Util.Sfx)
local Grenade = require(Shared.Logic.Grenade)
local Net = require(Shared.Net.Net)
local Modal = require(Shared.Util.Modal)
local AmbientCrowd = require(script.Parent.AmbientCrowdController)

local DOTS = 11
local DOT_NEAR = 5 -- ref px (a Config.aim.crosshairRefWidth wide frame): the dot at the hand
local DOT_FAR = 2 -- ref px: the dot at the landing
local DOT_TRANSPARENCY = 0.4 -- 0.6 opacity
local DISC_WIDTH = 2 -- studs
local DISC_COLOR = Color3.fromRGB(255, 220, 60)
local DISC_TRANSPARENCY = 0.2
local AIM_STEP = 1 / 30 -- seconds per arc ray (the server flies in 1/60 s steps)
local MAX_HEAD_OFFSET = 2 -- studs: the sent origin stays this close to the head (the server allows more)
local RESYNC_SECONDS = 1.5 -- a release the server never spent gives the grenade back after this
local MAX_FLYING = 16
local MAX_BLAST_DELAY = 10 -- seconds: a GrenadeFx delay beyond this is ignored
local PROJECTILE_SIZE = 0.6
local TUMBLE = Vector3.new(12, 7, 0) -- radians a second
local FX_FOLDER = "Fx"
local PIN_DELAY = 0.15 -- seconds from the click to the pin coming out
local PRIORITY = 1100 -- above WeaponController's Weapon context (1000)

type Flying = {
	part: Part,
	origin: Vector3,
	velocity: Vector3,
	gravity: number,
	landAt: number, -- seconds after the release
	blastAt: number,
	blastPos: Vector3,
	age: number,
	hurts: number?, -- this player's own: the blast radius for the ambient crowd
	landed: boolean, -- its knock on landing has been heard
}

local GrenadeController = {}

local player = Players.LocalPlayer
local equipped: Tool? = nil
local def: Config.WeaponDef? = nil
local localMag = 0
local lastRelease = -math.huge
local throwEndsAt = 0 -- os.clock() when the current throw animation ends
local throwToken = 0 -- bumped by every throw and every equip change, so a stale release is dropped
local context: InputContext
local touchThrow: TextButton
local aimFolder: Folder
local dots: { Part } = {}
local dotGuis: { BillboardGui } = {}
local disc: Part
local aimShown = false
local flying: { Flying } = {}
local flyConnection: RBXScriptConnection? = nil
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
local castChar: Model? = nil

local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function paramsFor(char: Model): RaycastParams
	if castChar ~= char then
		castChar = char
		castParams.FilterDescendantsInstances = { char }
	end
	return castParams
end

local function castFor(char: Model): Grenade.Cast
	local params = paramsFor(char)
	return function(from: Vector3, delta: Vector3): (Vector3?, Vector3?)
		local result = Workspace:Raycast(from, delta, params)
		if result then
			return result.Position, result.Normal
		end
		return nil, nil
	end
end

-- Alive, on foot and allowed to fight (the server checks the same).
local function ready(char: Model?): boolean
	local humanoid = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return false
	end
	local held = player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true
	local stunnedUntil = player:GetAttribute("StunnedUntil")
	if type(stunnedUntil) == "number" and stunnedUntil > Workspace:GetServerTimeNow() then
		return false
	end
	return not held and player:GetAttribute("Passive") ~= true
end

-- The grenade in the right hand: the Tool's Handle, else the end of the Right Arm.
local function handPoint(char: Model, tool: Tool): Vector3?
	local handle = tool:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		return handle.Position
	end
	local arm = char:FindFirstChild("Right Arm")
	if arm and arm:IsA("BasePart") then
		return (arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, 0)).Position
	end
	return nil
end

-- A point the server accepts as the throw origin: within MAX_HEAD_OFFSET of the head and not through a wall.
local function throwOrigin(char: Model, point: Vector3): Vector3?
	local head = char:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") then
		return nil
	end
	local offset = point - head.Position
	if offset.Magnitude > MAX_HEAD_OFFSET then
		offset = offset.Unit * MAX_HEAD_OFFSET
	end
	if offset.Magnitude > 0.05 and Workspace:Raycast(head.Position, offset, paramsFor(char)) then
		return head.Position
	end
	return head.Position + offset
end

local function launchVelocity(g: Config.Grenade): Vector3?
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	return Grenade.launchVelocity(camera.CFrame.LookVector, g.speed, Grenade.RAISE_DEG)
end

local function fxFolder(): Folder
	local existing = Workspace:FindFirstChild(FX_FOLDER)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = FX_FOLDER
	folder.Parent = Workspace
	return folder
end

local function visualPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Flying grenades ----------------------------------------------------------------------------------------------

local function removeFlying(index: number)
	flying[index].part:Destroy()
	table.remove(flying, index)
end

local function stepFlying(dt: number)
	for i = #flying, 1, -1 do
		local f = flying[i]
		f.age += dt
		if f.age >= f.blastAt then
			Explosion.play(f.blastPos)
			if f.hurts then
				AmbientCrowd:Blast(f.blastPos, f.hurts)
			end
			removeFlying(i)
		elseif f.age < f.landAt then
			local pos = Grenade.position(f.origin, f.velocity, f.gravity, f.age)
			f.part.CFrame = CFrame.new(pos) * CFrame.Angles(TUMBLE.X * f.age, TUMBLE.Y * f.age, 0)
		else
			f.part.Position = f.blastPos
			if not f.landed then
				f.landed = true
				Sfx.play(Guns.bounce, f.blastPos)
			end
		end
	end
	if #flying == 0 and flyConnection then
		flyConnection:Disconnect()
		flyConnection = nil
	end
end

-- Draws a grenade from its release to its blast: the ballistic path for landAt seconds, then still at blastPos
-- until blastAt, then the explosion.
local function launch(
	origin: Vector3,
	velocity: Vector3,
	landAt: number,
	blastPos: Vector3,
	blastAt: number,
	hurts: number?
)
	while #flying >= MAX_FLYING do
		removeFlying(1)
	end
	local part = visualPart("Grenade")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(PROJECTILE_SIZE, PROJECTILE_SIZE, PROJECTILE_SIZE)
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Config.list.FRAG.color
	part.Position = origin
	part.Parent = fxFolder()
	table.insert(flying, {
		part = part,
		origin = origin,
		velocity = velocity,
		gravity = Workspace.Gravity,
		landAt = math.min(landAt, blastAt),
		blastAt = blastAt,
		blastPos = blastPos,
		age = 0,
		hurts = hurts,
		landed = false,
	})
	if flyConnection == nil then
		flyConnection = RunService.RenderStepped:Connect(stepFlying)
	end
end

-- The fuse of the grenade a player is holding (FRAG's when it can't be told).
local function fuseOf(userId: number): number
	local thrower = Players:GetPlayerByUserId(userId)
	local tool = thrower and thrower.Character and thrower.Character:FindFirstChildOfClass("Tool")
	local id = if tool then tool:GetAttribute("WeaponId") else nil
	local d = if type(id) == "string" then Config.list[id] else nil
	local g = if d then d.grenade else nil
	if g then
		return g.fuse
	end
	local frag = Config.list.FRAG.grenade
	return if frag then frag.fuse else 0
end

local function onGrenadeFx(userId: any, origin: any, velocity: any, blastPos: any, blastDelay: any)
	if typeof(userId) ~= "number" or typeof(origin) ~= "Vector3" or typeof(velocity) ~= "Vector3" then
		return
	end
	if typeof(blastPos) ~= "Vector3" or type(blastDelay) ~= "number" or blastDelay < 0 then
		return
	end
	if userId == player.UserId or blastDelay > MAX_BLAST_DELAY then
		return
	end
	local landAt = Grenade.flightTime(origin, velocity, Workspace.Gravity, blastPos, blastDelay, fuseOf(userId))
	Sfx.play(Guns.throw, origin)
	launch(origin, velocity, landAt, blastPos, blastDelay)
end

-- Aim arc --------------------------------------------------------------------------------------------------------

local function hideAim()
	if aimShown then
		aimShown = false
		aimFolder.Parent = nil
	end
end

-- The disc lies flat on the surface: a thin cylinder (axis X) turned onto the normal.
local function discCFrame(pos: Vector3, normal: Vector3): CFrame
	local up = if math.abs(normal.Y) > 0.9 then Vector3.new(0, 0, 1) else Vector3.new(0, 1, 0)
	local at = pos + normal * 0.05
	return CFrame.lookAt(at, at + normal, up) * CFrame.Angles(0, math.pi / 2, 0)
end

local function updateAim()
	local tool, d, char = equipped, def, player.Character
	local g = if d then d.grenade else nil
	local camera = Workspace.CurrentCamera
	if Modal.any() then
		hideAim()
		return
	end
	if tool == nil or g == nil or char == nil or camera == nil or os.clock() < throwEndsAt or not ready(char) then
		hideAim()
		return
	end
	local hand = handPoint(char, tool)
	local origin = if hand then throwOrigin(char, hand) else nil
	local velocity = launchVelocity(g)
	if origin == nil or velocity == nil then
		hideAim()
		return
	end
	local gravity = Workspace.Gravity
	local flight = Grenade.simulate(origin, velocity, gravity, AIM_STEP, g.maxFlight, castFor(char))
	local points = Grenade.sample(origin, velocity, gravity, DOTS, flight.time)
	local scale = camera.ViewportSize.X / Config.aim.crosshairRefWidth
	for i, point in points do
		local px = (DOT_NEAR + (DOT_FAR - DOT_NEAR) * (i - 1) / (DOTS - 1)) * scale
		dots[i].Position = point
		dotGuis[i].Size = UDim2.fromOffset(px, px)
	end
	if flight.hit then
		disc.CFrame = discCFrame(flight.pos, flight.normal or Vector3.new(0, 1, 0))
		disc.Transparency = DISC_TRANSPARENCY
	else
		disc.Transparency = 1
	end
	if not aimShown then
		aimShown = true
		aimFolder.Parent = Workspace
	end
end

local function buildAim()
	aimFolder = Instance.new("Folder")
	aimFolder.Name = "GrenadeAim"
	for i = 1, DOTS do
		local anchor = visualPart("Dot")
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Transparency = 1
		anchor.Parent = aimFolder
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "Dot"
		billboard.AlwaysOnTop = true
		billboard.LightInfluence = 0
		billboard.Size = UDim2.fromOffset(DOT_NEAR, DOT_NEAR)
		billboard.Parent = anchor
		local circle = Instance.new("Frame")
		circle.Size = UDim2.fromScale(1, 1)
		circle.BackgroundColor3 = Color3.new(1, 1, 1)
		circle.BackgroundTransparency = DOT_TRANSPARENCY
		circle.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = circle
		circle.Parent = billboard
		dots[i] = anchor
		dotGuis[i] = billboard
	end
	disc = visualPart("LandingDisc")
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.06, DISC_WIDTH, DISC_WIDTH)
	disc.Material = Enum.Material.Neon
	disc.Color = DISC_COLOR
	disc.Transparency = 1
	disc.Parent = aimFolder
end

-- Throwing ---------------------------------------------------------------------------------------------------------

local function release(token: number, offset: Vector3)
	local tool, d, char = equipped, def, player.Character
	local g = if d then d.grenade else nil
	if token ~= throwToken or tool == nil or g == nil or char == nil or not ready(char) then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local origin = throwOrigin(char, root.CFrame:PointToWorldSpace(offset))
	local velocity = launchVelocity(g)
	if origin == nil or velocity == nil then
		return
	end
	lastRelease = os.clock()
	localMag = math.max(0, localMag - 1)
	Net.fireServer("ThrowGrenade", origin, velocity)
	Sfx.flat(Guns.throw)
	local flight = Grenade.simulate(origin, velocity, Workspace.Gravity, Grenade.STEP, g.maxFlight, castFor(char))
	local blastPos, blastDelay = Grenade.blast(flight, g.fuse)
	launch(origin, velocity, flight.time, blastPos, blastDelay, g.radius)
end

local function throw()
	local tool, d, char = equipped, def, player.Character
	if tool == nil or d == nil or d.grenade == nil or char == nil or not ready(char) or Modal.any() then
		return
	end
	local now = os.clock()
	if now < throwEndsAt or now - lastRelease < d.reloadSeconds or localMag <= 0 then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hand = handPoint(char, tool)
	if root == nil or not root:IsA("BasePart") or hand == nil then
		return
	end
	-- The release leaves from where the arc was drawn, carried along with the body through the wind-up.
	local offset = root.CFrame:PointToObjectSpace(hand)
	throwToken += 1
	throwEndsAt = now + Grenade.THROW_SECONDS -- the arc comes back once the arm is back in the hold
	player:SetAttribute("LocalThrowAt", now)
	hideAim()
	local token = throwToken
	task.delay(PIN_DELAY, function()
		if token == throwToken then
			Sfx.flat(Guns.pin)
		end
	end)
	task.delay(Grenade.RELEASE, release, throwToken, offset)
end

-- Equipping ------------------------------------------------------------------------------------------------------

local toolConnections: { RBXScriptConnection } = {}

local function onMag()
	local tool = equipped
	if tool then
		localMag = (tool:GetAttribute("Mag") :: number?) or 0
	end
end

local function equip(tool: Tool?)
	for _, c in toolConnections do
		c:Disconnect()
	end
	table.clear(toolConnections)
	equipped = nil
	def = nil
	throwToken += 1
	throwEndsAt = 0
	if tool then
		local id = tool:GetAttribute("WeaponId")
		local d = if type(id) == "string" then Config.list[id] else nil
		if d and d.class == "grenade" and d.grenade then
			equipped = tool
			def = d
			onMag()
			table.insert(toolConnections, tool:GetAttributeChangedSignal("Mag"):Connect(onMag))
		end
	end
	context.Enabled = equipped ~= nil
	touchThrow.Visible = equipped ~= nil and isTouch()
	if equipped == nil then
		hideAim()
	end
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

local function buildTouch(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "GrenadeControls"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1 -- over the weapon FIRE button in the same spot
	touchThrow = Instance.new("TextButton")
	touchThrow.Name = "TouchThrow"
	touchThrow.AnchorPoint = Vector2.new(0.5, 0.5)
	touchThrow.Position = UDim2.new(1, -90, 1, -220)
	touchThrow.Size = UDim2.fromOffset(86, 86)
	touchThrow.BackgroundColor3 = Color3.fromRGB(200, 110, 40)
	touchThrow.BackgroundTransparency = 0.25
	touchThrow.Font = Enum.Font.GothamBold
	touchThrow.TextSize = 16
	touchThrow.TextColor3 = Color3.new(1, 1, 1)
	touchThrow.Text = "THROW"
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = touchThrow
	touchThrow.Visible = false
	touchThrow.Parent = gui
	return gui
end

function GrenadeController:Start()
	local gui = buildTouch()
	buildAim()

	context = Instance.new("InputContext")
	context.Name = "Grenade"
	context.Priority = PRIORITY
	context.Sink = true -- the left click is the grenade's while one is equipped
	context.Enabled = false
	local action = Instance.new("InputAction")
	action.Name = "Throw"
	action.Type = Enum.InputActionType.Bool
	for _, key in { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	local touchBinding = Instance.new("InputBinding")
	touchBinding.Name = "Touch"
	touchBinding.UIButton = touchThrow
	touchBinding.Parent = action
	action.Parent = context
	context.Parent = player
	action.Pressed:Connect(throw)

	local ok, err = pcall(Net.onClientEvent, "GrenadeFx", onGrenadeFx)
	if not ok then
		warn(`[Grenade] GrenadeFx unavailable: {err}`)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		touchThrow.Visible = equipped ~= nil and isTouch()
	end)

	RunService.RenderStepped:Connect(function()
		updateAim()
		-- A release the server never spent (refused) would leave the grenade locked: take the Tool's word again.
		if equipped ~= nil and localMag <= 0 and os.clock() - lastRelease > RESYNC_SECONDS then
			onMag()
		end
	end)

	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
	-- Start must not yield: parent the gui once PlayerGui exists.
	task.spawn(function()
		gui.Parent = player:WaitForChild("PlayerGui")
	end)
end

return GrenadeController
