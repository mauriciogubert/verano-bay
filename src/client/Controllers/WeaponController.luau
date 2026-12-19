--!strict
-- WeaponController (GAME_PROMPT 7.6): fires the equipped weapon through the Input
-- Action System. The client casts for instant feedback (muzzle flash, tracer, hit
-- marker) and sends FireWeapon; the server re-casts and applies the damage.
--   Fire: left mouse, R2, or the touch FIRE button. Reload: R, X, or the touch button.
--   Aim: right mouse or L2, an over-the-shoulder camera aimed at the screen centre.
--   Touch: shots go to the screen centre with a 6 degree aim assist. Mouse: no assist.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Weapons)
local Logic = require(ReplicatedStorage.Shared.Logic.Weapons)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local AIM_OFFSET = Vector3.new(1.75, 0.4, 0)
local AIM_FOV = 55
local ASSIST_DEGREES = 6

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
local normalFov = 70

local gui: ScreenGui -- crosshair and hit marker; ignores insets so it lines up with the camera ray
local controlsGui: ScreenGui -- ammo label and touch buttons; default safe insets
local ammoLabel: TextLabel
local crosshair: Frame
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

local function centerAim(): boolean
	return aiming or UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse
end

local function refreshHud()
	local tool = equipped
	local d = def
	local show = tool ~= nil and d ~= nil
	ammoLabel.Visible = show
	crosshair.Visible = show and centerAim()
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

-- Where the shot should go, as a world point.
local function aimPoint(params: RaycastParams): Vector3
	local camera = Workspace.CurrentCamera
	local screen = if centerAim() then camera.ViewportSize / 2 else UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	if isTouch() and def then
		local best: BasePart? = nil
		local bestAngle = math.rad(ASSIST_DEGREES)
		for _, root in assistTargets() do
			local to = root.Position - ray.Origin
			if to.Magnitude <= (def :: Config.WeaponDef).range then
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

local function tracer(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local part = Instance.new("Part")
	part.Name = "Tracer"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 220, 140)
	part.Size = Vector3.new(0.08, 0.08, length)
	part.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	part.Parent = Workspace
	Debris:AddItem(part, 0.06)
end

local function muzzleFlash(tool: Tool)
	local handle = tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	if muzzle == nil then
		return
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 120)
	light.Range = 10
	light.Brightness = 4
	light.Parent = muzzle
	Debris:AddItem(light, 0.05)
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
	if humanoid == nil or head == nil or humanoid.SeatPart ~= nil or humanoid.Health <= 0 then
		return
	end
	if player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true then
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

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local origin = head.Position
	local target = aimPoint(params)
	local dir = (target - origin).Unit
	Net.fireServer("FireWeapon", d.id, origin, dir)

	muzzleFlash(tool)
	local handle = tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle") :: Attachment?
	local from = if muzzle then muzzle.WorldPosition else origin
	local dirs = if d.pellets > 1 then Logic.spread(dir, d.pellets, d.spreadDeg, Random.new()) else { dir }
	for _, pellet in dirs do
		local result = Workspace:Raycast(origin, pellet * d.range, params)
		tracer(from, if result then result.Position else origin + pellet * d.range)
	end
	refreshHud()
end

local function setAiming(on: boolean)
	aiming = on and equipped ~= nil
	local humanoid = character() and (character() :: Model):FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.CameraOffset = if aiming then AIM_OFFSET else Vector3.zero
	end
	Workspace.CurrentCamera.FieldOfView = if aiming then AIM_FOV else normalFov
	if not aiming then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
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

	crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(6, 6)
	crosshair.BackgroundColor3 = Color3.new(1, 1, 1)
	crosshair.BorderSizePixel = 0
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = crosshair
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = crosshair
	crosshair.Visible = false
	crosshair.Parent = gui

	hitMarker = label("HitMarker", gui)
	hitMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	hitMarker.Size = UDim2.fromOffset(30, 30)
	hitMarker.TextSize = 26
	hitMarker.Text = "x"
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
	local pos = if centerAim() then Workspace.CurrentCamera.ViewportSize / 2 else UserInputService:GetMouseLocation()
	hitMarker.Position = UDim2.fromOffset(pos.X, pos.Y)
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
		normalFov = if aiming then normalFov else Workspace.CurrentCamera.FieldOfView
		setAiming(true)
	end)
	aim.Released:Connect(function()
		setAiming(false)
	end)

	Net.onClientEvent("HitConfirm", showHit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshHud)

	RunService.RenderStepped:Connect(function()
		if firing and def and (def :: Config.WeaponDef).auto then
			shoot()
		end
		if aiming then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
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
