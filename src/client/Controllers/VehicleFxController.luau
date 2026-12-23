--!strict
-- VehicleFxController: client-only visuals and sound for every nearby car
-- (GAME_PROMPT 7.1 wheels, 7.11 audio). Wheels are local parts placed by a raycast
-- each frame. Engine sound is two loops crossfaded and pitch-shifted by rpm; tire
-- squeal scales with slip; horn, police siren and crash sounds follow the car's
-- server attributes (Horn, Siren, Health).
-- Sounds are free Creator Store assets: engine loops 80317022777602 (Roblox Resources)
-- and 2754720042, tire squeal 109487442763183, horn 130596202107609,
-- siren 1081285613, crash 9116546593 (ProSoundEffects).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Vehicles = require(Shared:WaitForChild("Config"):WaitForChild("Vehicles") :: ModuleScript)
local VehicleMath = require(Shared:WaitForChild("Logic"):WaitForChild("VehicleMath") :: ModuleScript)
local Graybox = require(Shared:WaitForChild("Vehicles"):WaitForChild("Graybox") :: ModuleScript)
local CarMods = require(Shared:WaitForChild("Logic"):WaitForChild("CarMods") :: ModuleScript)
local Wheels = require(Shared:WaitForChild("Vehicles"):WaitForChild("Wheels") :: ModuleScript)
local Voxel = require(Shared:WaitForChild("Fx"):WaitForChild("Voxel") :: ModuleScript)
local CrumpleController = require(script.Parent:WaitForChild("CrumpleController") :: ModuleScript)
local VehicleController = require(script.Parent:WaitForChild("VehicleController") :: ModuleScript)

local NEAR = 300 -- studs: cars closer than this get wheels and sound
local FAR = 350 -- cars further than this lose them
local WHEEL_NEAR = 120 -- studs: wheels of cars beyond this refresh every WHEEL_FAR_STEP frames
local WHEEL_FAR_STEP = 3
local ATTACH_BUDGET = 0.003 -- seconds per frame spent attaching new cars
local SQUEAL_START = 12 -- degrees of slip (7.1: skid effects above 12 deg)

local SOUNDS = {
	engineLow = "rbxassetid://80317022777602",
	engineHigh = "rbxassetid://2754720042",
	tire = "rbxassetid://109487442763183",
	horn = "rbxassetid://130596202107609",
	siren = "rbxassetid://1081285613",
	crash = "rbxassetid://9116546593",
}

type CarFx = {
	model: Model,
	spec: Vehicles.VehicleSpec,
	root: BasePart,
	wheels: { BasePart },
	mods: any, -- the attribute the wheels were made from
	red: BasePart?,
	blue: BasePart?,
	offsets: { Vector3 },
	spin: number,
	wheelsPlaced: boolean, -- false until the first wheel refresh, so far cars never show unplaced wheels
	driveState: VehicleMath.DriveState,
	players: { [string]: AudioPlayer },
	connections: { RBXScriptConnection },
	params: RaycastParams,
	lastHealth: number,
	lastSpeed: number,
	flash: number,
	lost: { boolean }, -- wheels that have come off
	burn: string, -- "" | "smoke" | "black" | "fire"
	stopBurn: { () -> () },
}

local VehicleFxController = {}
local fxFolder: Folder
local tracked: { [Model]: CarFx } = {}

local function newPlayer(name: string, asset: string, looping: boolean, emitter: AudioEmitter): AudioPlayer
	local p = Instance.new("AudioPlayer")
	p.Name = name
	p.Asset = asset
	p.Looping = looping
	p.Volume = 0
	p.Parent = emitter
	local wire = Instance.new("Wire")
	wire.SourceInstance = p
	wire.TargetInstance = emitter
	wire.Parent = p
	return p
end

local function attach(model: Model): CarFx?
	local id = model:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	local root = model.PrimaryPart
	if spec == nil or root == nil then
		return nil
	end
	local modText = model:GetAttribute("ModsPreview") or model:GetAttribute("Mods")
	local mods = CarMods.decode(modText)

	local wheels: { BasePart } = {}
	local offsets = Graybox.mountOffsets(spec)
	if spec.bike then
		-- A bike rides on four contact points but shows one wheel at each end, on the centre line.
		for i, o in offsets do
			offsets[i] = Vector3.new(0, o.Y, o.Z)
		end
	end
	for i = 1, 4 do
		local wheel = Wheels.make(spec, mods)
		wheel.Name = `{model.Name}_Wheel{i}`
		wheel.Anchored = true
		wheel.CastShadow = true
		if (spec.bike and i % 2 == 0) or spec.tracks then
			wheel.Transparency = 1 -- its twin is in the same place
		end
		wheel.Parent = fxFolder
		table.insert(wheels, wheel)
	end

	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "VehicleAudio"
	emitter.Parent = root
	local players = {
		engineLow = newPlayer("EngineLow", SOUNDS.engineLow, true, emitter),
		engineHigh = newPlayer("EngineHigh", SOUNDS.engineHigh, true, emitter),
		tire = newPlayer("Tire", SOUNDS.tire, true, emitter),
		horn = newPlayer("Horn", SOUNDS.horn, true, emitter),
		siren = newPlayer("Siren", SOUNDS.siren, true, emitter),
		crash = newPlayer("Crash", SOUNDS.crash, false, emitter),
	}
	players.engineLow:Play()
	players.engineHigh:Play()
	players.tire:Play()

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, fxFolder }

	local fx: CarFx = {
		model = model,
		spec = spec,
		root = root,
		wheels = wheels,
		mods = modText,
		red = model:FindFirstChild("LightbarRed") :: BasePart?,
		blue = model:FindFirstChild("LightbarBlue") :: BasePart?,
		offsets = offsets,
		spin = 0,
		wheelsPlaced = false,
		driveState = VehicleMath.newDriveState(),
		players = players,
		connections = {},
		params = params,
		lastHealth = (model:GetAttribute("Health") :: number?) or spec.health,
		lastSpeed = 0,
		flash = 0,
		lost = { false, false, false, false },
		burn = "",
		stopBurn = {},
	}

	local function onHorn()
		if model:GetAttribute("Horn") == true then
			players.horn.Volume = 1.2
			players.horn:Play()
		else
			players.horn:Stop()
		end
	end
	local function onSiren()
		if model:GetAttribute("Siren") == true then
			players.siren.Volume = 1.5
			players.siren:Play()
		else
			players.siren:Stop()
		end
	end
	table.insert(fx.connections, model:GetAttributeChangedSignal("Horn"):Connect(onHorn))
	table.insert(fx.connections, model:GetAttributeChangedSignal("Siren"):Connect(onSiren))
	table.insert(
		fx.connections,
		model:GetAttributeChangedSignal("Health"):Connect(function()
			local health = (model:GetAttribute("Health") :: number?) or spec.health
			local lost = fx.lastHealth - health
			fx.lastHealth = health
			if lost > 0 then
				players.crash.Volume = math.clamp(0.4 + lost / 60, 0.4, 2)
				players.crash.TimePosition = 0
				players.crash:Play()
			end
		end)
	)
	onHorn()
	onSiren()
	return fx
end

-- What comes out of the engine: grey smoke, black smoke, then flames (made of cubes, Fx.Voxel).
local function burn(fx: CarFx, kind: string)
	if fx.burn == kind then
		return
	end
	fx.burn = kind
	for _, stop in fx.stopBurn do
		stop()
	end
	table.clear(fx.stopBurn)
	if kind == "" then
		return
	end
	local root = fx.root
	local engine = root:FindFirstChild("Engine")
	local function at(): CFrame?
		if root.Parent == nil then
			return nil
		end
		return if engine and engine:IsA("Attachment") then engine.WorldCFrame else root.CFrame
	end
	if kind == "fire" then
		table.insert(fx.stopBurn, Voxel.fire(at, 4.2))
		table.insert(fx.stopBurn, Voxel.smoke(at, 4.5, true))
	else
		table.insert(fx.stopBurn, Voxel.smoke(at, if kind == "black" then 3.6 else 2.2, kind == "black"))
	end
end

-- A wheel that has come off rolls and bounces away on its own for a while.
local function loseWheel(fx: CarFx, wheel: BasePart)
	local loose = wheel:Clone()
	loose.Anchored = false
	loose.CanCollide = true
	loose.Transparency = 0
	loose.Parent = fxFolder
	local out = wheel.Position - fx.root.Position
	loose.AssemblyLinearVelocity = fx.root.AssemblyLinearVelocity * 0.7 + Vector3.new(out.X, 5, out.Z) * 2.2
	loose.AssemblyAngularVelocity = fx.root.CFrame.RightVector * -18
	task.delay(14, function()
		loose:Destroy()
	end)
end

local function detach(fx: CarFx)
	burn(fx, "")
	for _, c in fx.connections do
		c:Disconnect()
	end
	for _, wheel in fx.wheels do
		wheel:Destroy()
	end
	local emitter = fx.root:FindFirstChild("VehicleAudio")
	if emitter then
		emitter:Destroy()
	end
end

local function update(fx: CarFx, dt: number, wheelsDue: boolean)
	local spec = fx.spec
	local root = fx.root
	local cf = root.CFrame
	local up = cf.UpVector
	local velocity = root.AssemblyLinearVelocity
	local forwardSpeed = velocity:Dot(cf.LookVector)
	local sideways = velocity:Dot(cf.RightVector)
	local health = (fx.model:GetAttribute("Health") :: number?) or spec.health

	-- Telemetry: exact for my own car, estimated for everyone else's.
	local activeModel, chassis = VehicleController:GetActive()
	local rpm: number, throttle: number, steerAngle: number, slip: number
	if chassis and activeModel == fx.model then
		rpm, throttle, steerAngle, slip = chassis.rpm, chassis.throttle, chassis.steerAngle, chassis.maxSlip
	else
		local state = fx.driveState
		local ratio = spec.gearRatios[state.gear]
		rpm = VehicleMath.engineRpm(forwardSpeed, spec.wheelRadius, ratio, spec.finalDrive, spec.idleRpm)
		state.gear = VehicleMath.autoShift(state.gear, rpm, #spec.gearRatios)
		rpm = VehicleMath.engineRpm(
			forwardSpeed,
			spec.wheelRadius,
			spec.gearRatios[state.gear],
			spec.finalDrive,
			spec.idleRpm
		)
		local accel = (math.abs(forwardSpeed) - fx.lastSpeed) / math.max(dt, 1e-3)
		throttle = math.clamp(accel / 10, 0, 1)
		local yawRate = root.AssemblyAngularVelocity:Dot(up)
		steerAngle = if math.abs(forwardSpeed) > 2
			then math.clamp(
				-math.deg(math.atan(spec.wheelbase * yawRate / forwardSpeed)),
				-spec.maxSteer,
				spec.maxSteer
			)
			else 0
		slip = if math.abs(forwardSpeed) + math.abs(sideways) > 4
			then VehicleMath.slipAngle(forwardSpeed, sideways)
			else 0
	end
	fx.lastSpeed = math.abs(forwardSpeed)

	-- Wheels.
	local s = spec.suspension
	local rayLength = s.restLength + spec.wheelRadius
	fx.spin = (fx.spin - forwardSpeed / spec.wheelRadius * dt) % (2 * math.pi)
	local rotation = cf.Rotation
	if wheelsDue then
		for i, wheel in fx.wheels do
			local shift, lean, gone = CrumpleController:Wheel(fx.model, fx.offsets[i])
			if gone ~= fx.lost[i] then
				fx.lost[i] = gone
				if gone and fx.wheelsPlaced and not spec.bike then
					loseWheel(fx, wheel)
				end
				wheel.Transparency = if gone then 1 else 0
			end
			local origin = cf:PointToWorldSpace(fx.offsets[i] + shift)
			local hit = Workspace:Raycast(origin, up * -rayLength, fx.params)
			local drop = if hit then hit.Distance - spec.wheelRadius else s.restLength
			local center = origin - up * drop
			local steer = if i <= 2 then CFrame.Angles(0, -math.rad(steerAngle), 0) else CFrame.identity
			local wheelCf = CFrame.new(center) * rotation * steer * lean * CFrame.Angles(fx.spin, 0, 0)
			wheel.CFrame = wheelCf
		end
		fx.wheelsPlaced = true
	end

	-- The engine: smoking, then burning. A wreck that has blown up (attribute Wreck) smoulders.
	local share = health / spec.health
	burn(
		fx,
		if fx.model:GetAttribute("Wreck") == true
			then "black"
			elseif health <= 0 then "fire"
			elseif share < 0.22 then "black"
			elseif share < 0.45 then "smoke"
			else ""
	)

	-- Engine: two loops crossfaded by rpm, louder under load; silent when dead.
	local players = fx.players
	local t = math.clamp((rpm - 2500) / 3500, 0, 1)
	local load = 0.55 + 0.45 * throttle
	local alive = health > 0
	players.engineLow.Volume = if alive then (1 - t) * 0.9 * load else 0
	players.engineHigh.Volume = if alive then t * 0.8 * load else 0
	players.engineLow.PlaybackSpeed = 0.7 + rpm / spec.redline * 0.9
	players.engineHigh.PlaybackSpeed = 0.6 + rpm / spec.redline * 0.8

	-- Tire squeal above 12 degrees of slip.
	local speedFactor = math.clamp((math.abs(forwardSpeed) + math.abs(sideways)) / 25, 0, 1)
	players.tire.Volume = math.clamp((slip - SQUEAL_START) / 15, 0, 1) * speedFactor * 1.2

	-- Police lightbar flashes while the siren is on.
	local red, blue = fx.red, fx.blue
	if red and blue then
		if fx.model:GetAttribute("Siren") == true then
			fx.flash = (fx.flash + dt * 4) % 2
			red.Transparency = if fx.flash < 1 then 0 else 0.8
			blue.Transparency = if fx.flash < 1 then 0.8 else 0
		else
			red.Transparency = 0
			blue.Transparency = 0
		end
	end
end

function VehicleFxController:Init()
	local existing = Workspace:FindFirstChild("ClientVehicleFx")
	if existing then
		existing:Destroy()
	end
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "ClientVehicleFx"
	fxFolder.Parent = Workspace
end

function VehicleFxController:Start()
	local frame = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		local eye = camera.CFrame.Position
		local vehicles = Workspace:FindFirstChild("Vehicles")
		frame += 1

		-- Drop cars that left, lost their root, or drove out of range.
		for model, fx in tracked do
			local root = model.PrimaryPart
			if
				model.Parent ~= vehicles
				or root ~= fx.root
				or (model:GetAttribute("ModsPreview") or model:GetAttribute("Mods")) ~= fx.mods
				or (root.Position - eye).Magnitude > FAR
			then
				detach(fx)
				tracked[model] = nil
			end
		end
		if vehicles == nil then
			return
		end
		local budget = os.clock() + ATTACH_BUDGET
		for _, model in vehicles:GetChildren() do
			if os.clock() > budget then
				break -- the rest attach on the next frames
			end
			if model:IsA("Model") and tracked[model] == nil then
				local root = model.PrimaryPart
				if root and (root.Position - eye).Magnitude < NEAR then
					local fx = attach(model)
					if fx then
						tracked[model] = fx
					end
				end
			end
		end
		for _, fx in tracked do
			local near = (fx.root.Position - eye).Magnitude <= WHEEL_NEAR
			update(fx, dt, near or not fx.wheelsPlaced or frame % WHEEL_FAR_STEP == 0)
		end
	end)
end

return VehicleFxController
