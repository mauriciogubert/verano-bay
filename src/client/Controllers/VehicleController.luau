--!strict
-- VehicleController (GAME_PROMPT 7.1, classic networking): when the local player sits
-- in a car's DriverSeat it enables the Driving input context, steps the car every
-- physics frame, runs the chase camera, and shows the driving HUD (a round speedometer
-- with a needle, gear, damage)
-- and, on touch devices, the on-screen controls.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local Caption = require(ReplicatedStorage.Shared.Util.Caption)
local HudText = require(ReplicatedStorage.Shared.Util.HudText)
local MouseLock = require(ReplicatedStorage.Shared.Util.MouseLock)
local Pilot = require(ReplicatedStorage.Shared.Util.Pilot)
local Vehicles = require(Shared:WaitForChild("Config"):WaitForChild("Vehicles") :: ModuleScript)
local CarMods = require(Shared:WaitForChild("Logic"):WaitForChild("CarMods") :: ModuleScript)
local VehicleMath = require(Shared:WaitForChild("Logic"):WaitForChild("VehicleMath") :: ModuleScript)
local Chassis = require(Shared:WaitForChild("Vehicles"):WaitForChild("Chassis") :: ModuleScript)
local Net = require(Shared:WaitForChild("Net"):WaitForChild("Net") :: ModuleScript)

local FOV_MIN, FOV_MAX, FOV_SPEED = 70, 85, 160 -- studs/s for full FOV
local ORBIT_RATE = 2.5 -- rad/s at full thumbstick
local ORBIT_RECENTER_DELAY = 2.5 -- seconds with the mouse still before the view swings back behind the car
local ORBIT_RECENTER_SPEED = 12 -- studs/s: slower than this the view stays where it was put
local ORBIT_LOW, ORBIT_HIGH = -0.35, 1.1 -- radians from the resting pitch: a look up at the sky, a look from above
local BASE_PITCH = math.rad(12)
local SHAKE_PER_DAMAGE = 1 / 40
local CAMERA_RENDER = "VeranoVehicleCamera"
local MOUSE_TURN = 0.005 -- radians per pixel the mouse moves
local AIR_FOV_SPEED = 420 -- the same for aircraft
local MOUSE_MOST = 250 -- pixels in one frame: more is the mouse being caught, or a hitch

-- What the mouse moved since the last frame. (The CameraDrag action keeps the last movement as its state while the mouse
-- is locked, which turned the view again every frame: it is only read for touch.)
local mouseMoved = Vector2.zero

local player = Players.LocalPlayer
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local driving = inputs:WaitForChild("Driving") :: InputContext
local onFoot = inputs:WaitForChild("OnFoot") :: InputContext

local function action(name: string): InputAction
	return driving:WaitForChild(name) :: InputAction
end

local actions = {
	throttle = action("Throttle"),
	brake = action("Brake"),
	steer = action("Steer"),
	handbrake = action("Handbrake"),
	exit = action("Exit"),
	lookBack = action("LookBack"),
	horn = action("Horn"),
	orbit = action("CameraOrbit"),
	drag = action("CameraDrag"),
}

type Active = {
	model: Model,
	spec: Vehicles.VehicleSpec,
	chassis: Chassis.Chassis,
	hud: ScreenGui,
	connections: { RBXScriptConnection },
	yaw: number, -- smoothed camera heading
	orbitYaw: number,
	orbitPitch: number,
	lastOrbitAt: number,
	shake: number,
	lastHealth: number,
	dial: number, -- 0..1, where the needle is
	pilot: Pilot.Pilot?, -- in an aircraft
	pitch: number, -- smoothed camera pitch in a plane, + up
}

local VehicleController = {}
local active: Active? = nil

function VehicleController:GetActive(): (Model?, Chassis.Chassis?)
	if active then
		return active.model, active.chassis
	end
	return nil, nil
end

-- HUD ------------------------------------------------------------------------

local function touchButton(parent: Instance, name: string, text: string, size: UDim2, pos: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = text
	b.Size = size
	b.Position = pos
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	b.BackgroundTransparency = 0.35
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.AutoButtonColor = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = b
	b.Parent = parent
	return b
end

local function scriptableBinding(a: InputAction): InputBinding
	return a:FindFirstChild("Touch") :: InputBinding
end

-- Holding a touch button fires value; releasing fires zero.
local function holdFires(button: GuiButton, binding: InputBinding, value: any, zero: any)
	button.InputBegan:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			binding:Fire(value)
		end
	end)
	button.InputEnded:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			binding:Fire(zero)
		end
	end)
end

local function buildTouchControls(hud: ScreenGui, conns: { RBXScriptConnection }, flies: boolean): Frame
	local touch = Instance.new("Frame")
	touch.Name = "Touch"
	touch.Size = UDim2.fromScale(1, 1)
	touch.BackgroundTransparency = 1
	touch.Parent = hud

	-- Camera drag area: the right half above the pedals.
	local dragArea = Instance.new("TextButton")
	dragArea.Name = "CameraDragArea"
	dragArea.Text = ""
	dragArea.BackgroundTransparency = 1
	dragArea.Size = UDim2.fromScale(0.5, 0.55)
	dragArea.Position = UDim2.fromScale(0.5, 0)
	dragArea.Parent = touch
	local dragBinding = actions.drag:FindFirstChild("Touch") :: InputBinding
	dragBinding.UIModifier = dragArea

	-- Steering slider (left thumb): drag left/right from where the thumb lands.
	local slider = Instance.new("Frame")
	slider.Name = "SteerSlider"
	slider.Size = UDim2.new(0.34, 0, 0, 110)
	slider.Position = UDim2.new(0.03, 0, 1, -140)
	slider.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	slider.BackgroundTransparency = 0.5
	slider.Active = true
	slider.Parent = touch
	local sliderCorner = Instance.new("UICorner")
	sliderCorner.CornerRadius = UDim.new(0.5, 0)
	sliderCorner.Parent = slider
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Size = UDim2.fromOffset(80, 80)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.BackgroundColor3 = Color3.fromRGB(240, 240, 240)
	knob.BackgroundTransparency = 0.2
	knob.Parent = slider
	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(0.5, 0)
	knobCorner.Parent = knob

	local steerBinding = scriptableBinding(actions.steer)
	local steerTouch: InputObject? = nil
	local function setSteer(x: number)
		local halfWidth = slider.AbsoluteSize.X / 2
		local value = math.clamp((x - (slider.AbsolutePosition.X + halfWidth)) / (halfWidth * 0.8), -1, 1)
		knob.Position = UDim2.fromScale(0.5 + value * 0.4, 0.5)
		steerBinding:Fire(Vector2.new(value, 0))
	end
	slider.InputBegan:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch and steerTouch == nil then
			steerTouch = io
			setSteer(io.Position.X)
		end
	end)
	table.insert(
		conns,
		UserInputService.TouchMoved:Connect(function(io: InputObject)
			if io == steerTouch then
				setSteer(io.Position.X)
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.TouchEnded:Connect(function(io: InputObject)
			if io == steerTouch then
				steerTouch = nil
				knob.Position = UDim2.fromScale(0.5, 0.5)
				steerBinding:Fire(Vector2.zero)
			end
		end)
	)

	-- Pedals (right thumb) and buttons.
	local gas = touchButton(touch, "Gas", "GAS", UDim2.fromOffset(110, 150), UDim2.new(1, -80, 1, -110))
	local brake = touchButton(touch, "Brake", "BRAKE", UDim2.fromOffset(100, 110), UDim2.new(1, -205, 1, -90))
	holdFires(gas, scriptableBinding(actions.throttle), 1, 0)
	holdFires(brake, scriptableBinding(actions.brake), 1, 0)
	local buttons: { [InputAction]: TextButton } = {
		[actions.handbrake] = touchButton(
			touch,
			"Handbrake",
			"HAND",
			UDim2.fromOffset(90, 60),
			UDim2.new(1, -150, 1, -230)
		),
		[actions.exit] = touchButton(touch, "Exit", "EXIT", UDim2.fromOffset(80, 50), UDim2.new(1, -60, 0.45, 0)),
		[actions.lookBack] = touchButton(
			touch,
			"LookBack",
			"BACK",
			UDim2.fromOffset(80, 50),
			UDim2.new(1, -150, 0.45, 0)
		),
		[actions.horn] = touchButton(touch, "Horn", "HORN", UDim2.fromOffset(80, 50), UDim2.new(1, -240, 0.45, 0)),
	}
	if flies then
		-- No handbrake and no horn up there. UP and DOWN stand beside the pedals, clear of the buttons above.
		for _, a in { actions.handbrake, actions.horn } do
			buttons[a]:Destroy()
			buttons[a] = nil :: any
		end
		local size = UDim2.fromOffset(90, 66)
		Pilot.touch(
			touchButton(touch, "Up", "UP", size, UDim2.new(1, -315, 1, -146)),
			touchButton(touch, "Down", "DOWN", size, UDim2.new(1, -315, 1, -72))
		)
	end
	for a, button in buttons do
		local binding = a:FindFirstChild("Touch") :: InputBinding
		binding.UIButton = button
	end
	return touch
end

-- The last figure on the dial: a little over what the car can do.
local function dialTop(spec: Vehicles.VehicleSpec): number
	return math.ceil((VehicleMath.toMph(spec.topSpeed) + 5) / 20) * 20
end

local function buildHud(spec: Vehicles.VehicleSpec, conns: { RBXScriptConnection }): ScreenGui
	local hud = Instance.new("ScreenGui")
	hud.Name = "DrivingHud"
	hud.ResetOnSpawn = false

	hud.IgnoreGuiInset = true
	-- A round dial, bottom right: the needle sweeps up to the car's top speed; the figure, the gear and the car's
	-- condition sit in its lower half.
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	panel.BackgroundTransparency = 0.38
	panel.BorderSizePixel = 0
	local circle = Instance.new("UICorner")
	circle.CornerRadius = UDim.new(0.5, 0)
	circle.Parent = panel
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(232, 236, 244)
	rim.Thickness = 2
	rim.Transparency = 0.25
	rim.Parent = panel
	panel.Parent = hud
	-- A frame as big as the dial, turned about its middle: whatever sits at its top edge goes around.
	local function spoke(name: string, angle: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(1, 1)
		f.Rotation = angle
		f.Parent = panel
		return f
	end
	local function bit(parent: Instance, y: number, w: number, h: number, color: Color3)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.fromScale(0.5, y)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.Parent = parent
		return f
	end
	local white, red = Color3.fromRGB(236, 238, 244), Color3.fromRGB(240, 58, 48)
	local top = dialTop(spec)
	for mph = 0, top, 10 do
		local fraction = mph / top
		local major = mph % 40 == 0
		local tick = spoke("Tick", HudLayout.needle(fraction))
		bit(
			tick,
			0.03,
			if major then 0.016 else 0.008,
			if major then 0.075 else 0.045,
			if fraction > 0.85 then red else white
		)
		if major then
			local a = math.rad(HudLayout.needle(fraction))
			local number = HudText.new("Mark", panel, 14, HudText.NUMBERS, 8)
			number.AnchorPoint = Vector2.new(0.5, 0.5)
			number.Position = UDim2.fromScale(0.5 + 0.335 * math.sin(a), 0.5 - 0.335 * math.cos(a))
			number.Size = UDim2.fromScale(0.2, 0.1)
			number.Text = tostring(mph)
		end
	end
	local needle = spoke("Needle", HudLayout.needle(0))
	needle.ZIndex = 4
	local hand = bit(needle, 0.07, 0.022, 0.5, red)
	hand.ZIndex = 4
	local taper = Instance.new("UICorner")
	taper.CornerRadius = UDim.new(0.5, 0)
	taper.Parent = hand
	local hub = Instance.new("Frame")
	hub.Name = "Hub"
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromScale(0.1, 0.1)
	hub.BackgroundColor3 = Color3.fromRGB(30, 33, 42)
	hub.ZIndex = 5
	local hubRound = Instance.new("UICorner")
	hubRound.CornerRadius = UDim.new(0.5, 0)
	hubRound.Parent = hub
	hub.Parent = panel
	local speed = HudText.new("Speed", panel, 40, HudText.NUMBERS, 20)
	speed.Text = "0"
	speed.Size = UDim2.fromScale(0.6, 0.2)
	speed.AnchorPoint = Vector2.new(0.5, 0)
	speed.Position = UDim2.fromScale(0.5, 0.62)
	local unit = HudText.new("Unit", panel, 13, HudText.BOLD, 9)
	unit.Text = "MPH"
	unit.Size = UDim2.fromScale(0.3, 0.08)
	unit.AnchorPoint = Vector2.new(0.5, 0)
	unit.Position = UDim2.fromScale(0.5, 0.81)
	local gear = HudText.new("Gear", panel, 20, HudText.NUMBERS, 12)
	gear.Size = UDim2.fromScale(if spec.air then 0.5 else 0.16, 0.12) -- the height of an aircraft
	gear.AnchorPoint = Vector2.new(0.5, 0)
	gear.Position = UDim2.fromScale(0.5, 0.29)
	gear.TextColor3 = Color3.fromRGB(255, 206, 92)
	local bar = Instance.new("Frame")
	bar.Name = "DamageBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.fromScale(0.5, 0.905)
	bar.Size = UDim2.fromScale(0.34, 0.026)
	bar.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
	bar.BackgroundTransparency = 0.35
	bar.BorderSizePixel = 0
	bar.Parent = panel
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(80, 210, 90)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local function place()
		local camera = Workspace.CurrentCamera
		local rect = HudLayout.speed(
			if camera then camera.ViewportSize else Vector2.new(1600, 900),
			UserInputService.PreferredInput == Enum.PreferredInput.Touch
		)
		panel.Position = UDim2.fromOffset(rect.x, rect.y)
		panel.Size = UDim2.fromOffset(rect.w, rect.h)
	end
	place()
	table.insert(conns, hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
	Caption.say(spec.displayName, 2)
	if spec.air then
		Caption.say(Pilot.help(spec.air), 6)
	end

	local touch = buildTouchControls(hud, conns, spec.air ~= nil)
	local function refreshTouch()
		touch.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	refreshTouch()
	table.insert(conns, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshTouch))

	hud.Parent = player:WaitForChild("PlayerGui")
	return hud
end

local function updateHud(a: Active, dt: number)
	local panel = a.hud:FindFirstChild("Panel") :: Frame
	local root = a.chassis.root
	-- True speed over the ground, the same number a timed straight measures.
	local v = root.AssemblyLinearVelocity
	local speed = if a.pilot then v.Magnitude else Vector3.new(v.X, 0, v.Z).Magnitude
	local speedLabel = panel:FindFirstChild("Speed") :: TextLabel
	local mph = VehicleMath.toMph(speed)
	speedLabel.Text = tostring(math.round(mph))
	a.dial += (mph / dialTop(a.spec) - a.dial) * (1 - math.exp(-dt * 12))
	local needle = panel:FindFirstChild("Needle") :: Frame
	needle.Rotation = HudLayout.needle(a.dial)
	local state = a.chassis.driveState
	local gearLabel = panel:FindFirstChild("Gear") :: TextLabel
	if a.pilot then
		-- A stud is about 0.28 m.
		gearLabel.Text = `{math.max(0, math.round((root.Position.Y - 6) * 0.92 / 5) * 5)} FT`
	else
		gearLabel.Text = if state.reverse then "R" else tostring(state.gear)
	end
	local health = (a.model:GetAttribute("Health") :: number?) or a.spec.health
	local fraction = math.clamp(health / a.spec.health, 0, 1)
	local fill = (panel:FindFirstChild("DamageBar") :: Frame):FindFirstChild("Fill") :: Frame
	fill.Size = UDim2.fromScale(fraction, 1)
	fill.BackgroundColor3 = Color3.fromRGB(230, 60, 50):Lerp(Color3.fromRGB(80, 210, 90), fraction)
end

-- Camera ---------------------------------------------------------------------

local function headingOf(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function wrapAngle(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function updateCamera(a: Active, dt: number)
	local camera = Workspace.CurrentCamera
	local root = a.chassis.root
	local now = os.clock()

	-- Smoothly follow the car's heading.
	local target = headingOf(root.CFrame)

	-- Player orbit: thumbstick rate, mouse moves, touch drags; swings back behind the car after a while.
	local stick = actions.orbit:GetState() :: Vector2
	-- With a panel open the mouse is for the panel, not for the view.
	local drag = if MouseLock.panelOpen()
		then Vector2.zero
		elseif UserInputService.PreferredInput == Enum.PreferredInput.Touch then actions.drag:GetState() :: Vector2
		else mouseMoved * MOUSE_TURN
	mouseMoved = Vector2.zero
	local pilot = a.pilot
	local flown = pilot ~= nil and Pilot.look(pilot, root.CFrame, root.AssemblyLinearVelocity.Magnitude, drag)
	local rise = 0
	if pilot and flown then
		target, rise, drag = pilot.yaw, pilot.pitch, Vector2.zero
		a.orbitYaw -= a.orbitYaw * (1 - math.exp(-6 * dt))
		a.orbitPitch -= a.orbitPitch * (1 - math.exp(-6 * dt))
	elseif pilot and pilot.air.kind == "plane" then
		rise = math.asin(math.clamp(root.CFrame.LookVector.Y, -1, 1))
	end
	a.yaw += wrapAngle(target - a.yaw) * (1 - math.exp((if flown then -14 else -5) * dt))
	a.pitch += (rise - a.pitch) * (1 - math.exp((if flown then -14 else -5) * dt))
	local dYaw = -stick.X * ORBIT_RATE * dt - drag.X
	local dPitch = stick.Y * ORBIT_RATE * dt * 0.5 + drag.Y
	if math.abs(dYaw) + math.abs(dPitch) > 1e-4 then
		a.orbitYaw = wrapAngle(a.orbitYaw + dYaw)
		a.orbitPitch = math.clamp(a.orbitPitch + dPitch, ORBIT_LOW, ORBIT_HIGH)
		a.lastOrbitAt = now
	elseif
		now - a.lastOrbitAt > ORBIT_RECENTER_DELAY and root.AssemblyLinearVelocity.Magnitude > ORBIT_RECENTER_SPEED
	then
		local k = 1 - math.exp(-3 * dt)
		a.orbitYaw -= a.orbitYaw * k
		a.orbitPitch -= a.orbitPitch * k
	end

	local yaw = a.yaw + a.orbitYaw + (if actions.lookBack:GetState() then math.pi else 0)
	local pitch = math.clamp(BASE_PITCH + a.orbitPitch - a.pitch, -1.4, 1.4)
	local distance = a.spec.size.Z * 0.6 + (if pilot then 16 else 10)
	local focus = root.Position + Vector3.new(0, a.spec.size.Y * 0.6, 0)
	local offset = CFrame.fromEulerAnglesYXZ(-pitch, yaw, 0):VectorToWorldSpace(Vector3.new(0, 0, distance))

	-- Keep the camera out of walls.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { a.model }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	local fx = Workspace:FindFirstChild("ClientVehicleFx")
	if fx then
		table.insert(ignore, fx)
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(focus, offset, params)
	local position = if hit then hit.Position - offset.Unit * 0.6 else focus + offset

	-- Impact shake, decaying.
	if a.shake > 0.01 then
		position += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * a.shake
		a.shake *= math.exp(-6 * dt)
	end

	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(position, focus)
	local speed = root.AssemblyLinearVelocity.Magnitude
	local fast = speed / (if pilot then AIR_FOV_SPEED else FOV_SPEED)
	local targetFov = FOV_MIN + (FOV_MAX - FOV_MIN) * math.clamp(fast, 0, 1)
	camera.FieldOfView += (targetFov - camera.FieldOfView) * (1 - math.exp(-3 * dt))
end

-- Enter / leave ------------------------------------------------------------------

local function leave()
	local a = active
	if a == nil then
		return
	end
	active = nil
	for _, c in a.connections do
		c:Disconnect()
	end
	RunService:UnbindFromRenderStep(CAMERA_RENDER)
	MouseLock.release()
	a.hud:Destroy()
	Pilot.stop()
	driving.Enabled = false
	onFoot.Enabled = true
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = FOV_MIN
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

local enter: (Model) -> ()
enter = function(model: Model)
	leave()
	local spec = CarMods.specOf(model) -- tuning included
	if spec == nil or model.PrimaryPart == nil then
		return
	end
	local chassis = Chassis.new(model, spec)
	if player.Character then
		Chassis.setIgnore(chassis, { player.Character })
	end
	local connections: { RBXScriptConnection } = {}
	local pilot = Pilot.new(spec, chassis.root.CFrame) -- before the HUD, whose buttons need it
	local a: Active = {
		model = model,
		spec = spec,
		chassis = chassis,
		hud = buildHud(spec, connections),
		connections = connections,
		yaw = headingOf(chassis.root.CFrame),
		orbitYaw = 0,
		orbitPitch = 0,
		lastOrbitAt = 0,
		shake = 0,
		lastHealth = (model:GetAttribute("Health") :: number?) or spec.health,
		dial = 0,
		pilot = pilot,
		pitch = 0,
	}
	active = a
	mouseMoved = Vector2.zero
	onFoot.Enabled = false
	driving.Enabled = true

	table.insert(
		a.connections,
		RunService.PreSimulation:Connect(function(dt: number)
			if chassis.root.Anchored then
				return -- in a garage
			end
			local pedals = (actions.throttle:GetState() :: number) - (actions.brake:GetState() :: number)
			local steer = actions.steer:GetState() :: Vector2
			Chassis.step(chassis, {
				throttle = pedals,
				steer = steer.X,
				handbrake = actions.handbrake:GetState() :: boolean,
				fly = if pilot then Pilot.read(pilot, chassis.root.CFrame, pedals, steer) else nil,
			}, dt)
		end)
	)
	table.insert(
		a.connections,
		model:GetAttributeChangedSignal("Health"):Connect(function()
			local health = (model:GetAttribute("Health") :: number?) or spec.health
			if health < a.lastHealth then
				a.shake = math.min(a.shake + (a.lastHealth - health) * SHAKE_PER_DAMAGE, 1.5)
			end
			a.lastHealth = health
		end)
	)
	table.insert(
		a.connections,
		model:GetAttributeChangedSignal("InShop"):Connect(function()
			-- Out of the garage: a different engine, maybe.
			if model:GetAttribute("InShop") == nil and active == a then
				enter(model)
			end
		end)
	)
	RunService:BindToRenderStep(CAMERA_RENDER, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		if active == a then
			if model:GetAttribute("InShop") ~= nil then
				MouseLock.release()
				return -- ModShopController has the camera
			end
			MouseLock.hold()
			updateCamera(a, dt)
			updateHud(a, dt)
		end
	end)
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local function check()
		local seatPart = humanoid.SeatPart
		local model = seatPart and seatPart.Parent
		if
			seatPart
			and seatPart.Name == "DriverSeat"
			and model
			and model:IsA("Model")
			and model:GetAttribute("VehicleId")
		then
			if active == nil or active.model ~= model then
				enter(model)
			end
		else
			leave()
		end
	end
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(check)
	humanoid.Died:Connect(leave)
	check()
end

-- The mouse moved this many pixels: the view turns by it once, on the next frame.
function VehicleController:TurnView(pixels: Vector2)
	local moved = mouseMoved + pixels
	mouseMoved = if moved.Magnitude > MOUSE_MOST then moved.Unit * MOUSE_MOST else moved
end

function VehicleController:Init()
	-- The mouse turns the view on its own, with no button held.
	for _, binding in actions.drag:GetChildren() do
		if binding:IsA("InputBinding") and binding.KeyCode == Enum.KeyCode.MouseDelta then
			binding.PrimaryModifier = Enum.KeyCode.None
		end
	end
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if
			active
			and input.UserInputType == Enum.UserInputType.MouseMovement
			and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
		then
			VehicleController:TurnView(Vector2.new(input.Delta.X, input.Delta.Y))
		end
	end)
	driving.Enabled = false
	onFoot.Enabled = true
	actions.exit.Pressed:Connect(function()
		if active then
			Net.fireServer("ExitVehicle")
		end
	end)
	actions.horn.Pressed:Connect(function()
		if active then
			Net.fireServer("Horn", true)
		end
	end)
	actions.horn.Released:Connect(function()
		if active then
			Net.fireServer("Horn", false)
		end
	end)
end

function VehicleController:Start()
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		leave()
		watchCharacter(character)
	end)
end

return VehicleController
