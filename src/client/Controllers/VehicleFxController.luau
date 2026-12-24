--!strict
-- VehicleFxController: client-only visuals and sound for every nearby car
-- (GAME_PROMPT 7.1 wheels, 7.11 audio). Wheels are local parts placed by a raycast
-- each frame. Engine sound is two loops crossfaded and pitch-shifted by rpm, each car
-- with its own (Config/Sounds/Engines); tire squeal scales with slip; horn, police siren
-- and crash sounds follow the car's server attributes (Horn, Siren, Health). Traffic
-- drawn only on this client gets a single engine loop when it is near. Cars make no
-- other sounds: the owner's wish (docs/DECISIONS.md).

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
local TrafficLogic = require(Shared:WaitForChild("Logic"):WaitForChild("TrafficLogic") :: ModuleScript)
local Sfx = require(Shared:WaitForChild("Util"):WaitForChild("Sfx") :: ModuleScript)
local SoundConfig = Shared:WaitForChild("Config"):WaitForChild("Sounds")
local Engines = require(SoundConfig:WaitForChild("Engines") :: ModuleScript)
local CrumpleController = require(script.Parent:WaitForChild("CrumpleController") :: ModuleScript)
local VehicleController = require(script.Parent:WaitForChild("VehicleController") :: ModuleScript)

local NEAR = 300 -- studs: cars closer than this get wheels and sound
local FAR = 350 -- cars further than this lose them
local WHEEL_NEAR = 120 -- studs: wheels of cars beyond this refresh every WHEEL_FAR_STEP frames
local WHEEL_FAR_STEP = 3
local ATTACH_BUDGET = 0.003 -- seconds per frame spent attaching new cars
local SQUEAL_START = 12 -- degrees of slip (7.1: skid effects above 12 deg)
local ENGINE_NEAR = 160 -- studs: engines further off than this cannot be heard
local TRAFFIC_NEAR = 110 -- studs: traffic drawn on this client is given an engine within this
local TRAFFIC_MOST = 6 -- engines of such traffic at once
local TRAFFIC_STEP = 0.25 -- seconds between looks at it

local SOUNDS = {
	tire = "rbxassetid://109487442763183",
	horn = "rbxassetid://130596202107609",
	siren = "rbxassetid://1081285613",
	crash = "rbxassetid://9116546593", -- ProSoundEffects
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
	connections: { RBXScriptConnection },
	params: RaycastParams,
	lastHealth: number,
	lastSpeed: number,
	flash: number,
	lost: { boolean }, -- wheels that have come off
	burn: string, -- "" | "smoke" | "black" | "fire"
	stopBurn: { () -> () },
	engine: Engines.Engine,
	exhaust: number, -- engine tuning: 0 to 3, each a little higher and louder
	loops: { [string]: Sfx.Handle }, -- the engine loops sounding now
	players: { [string]: AudioPlayer }, -- tire, horn, siren and crash
	born: number, -- when it was first drawn: what it was already doing then makes no sound
	running: boolean,
	warmth: number, -- 0..1, the engine coming up after it starts
	throttle: number,
	popAt: number,
}

local VehicleFxController = {}
local fxFolder: Folder
local tracked: { [Model]: CarFx } = {}
local rng = Random.new()

local function quiet(fx: CarFx, name: string, fade: number?)
	local handle = fx.loops[name]
	if handle then
		handle:stop(fade or 0.2)
		fx.loops[name] = nil
	end
end

local function sounding(fx: CarFx, name: string, loop: any): Sfx.Handle
	local handle = fx.loops[name]
	if handle == nil then
		handle = Sfx.loop(loop, fx.root, 0)
		handle:volume(1, 0.05)
		fx.loops[name] = handle
	end
	return handle :: Sfx.Handle
end

-- Is somebody at the wheel?
local function driven(model: Model): boolean
	local seat = model:FindFirstChild("DriverSeat")
	if seat and seat:IsA("Seat") and seat.Occupant ~= nil then
		return true
	end
	return model:FindFirstChild("NpcDriver") ~= nil
end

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
		tire = newPlayer("Tire", SOUNDS.tire, true, emitter),
		horn = newPlayer("Horn", SOUNDS.horn, true, emitter),
		siren = newPlayer("Siren", SOUNDS.siren, true, emitter),
		crash = newPlayer("Crash", SOUNDS.crash, false, emitter),
	}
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
		connections = {},
		params = params,
		lastHealth = (model:GetAttribute("Health") :: number?) or spec.health,
		lastSpeed = 0,
		flash = 0,
		lost = { false, false, false, false },
		burn = "",
		stopBurn = {},
		engine = Engines.of(spec.id),
		exhaust = mods.engine,
		loops = {},
		players = players,
		born = os.clock(),
		running = driven(model),
		warmth = 1,
		throttle = 0,
		popAt = 0,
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
	for name in fx.loops do
		quiet(fx, name)
	end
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

-- The engine: two loops crossfaded by rpm, louder under load. Silent with nobody at the wheel.
local function engineSound(fx: CarFx, dt: number, rpm: number, throttle: number, speed: number)
	local engine, spec, root = fx.engine, fx.spec, fx.root
	local now = os.clock()
	local alive = ((fx.model:GetAttribute("Health") :: number?) or spec.health) > 0
	local running = alive and fx.model:GetAttribute("Wreck") ~= true and driven(fx.model)
	local camera = Workspace.CurrentCamera
	local near = camera ~= nil and (camera.CFrame.Position - root.Position).Magnitude < ENGINE_NEAR
	if running ~= fx.running then
		fx.running = running
		if now - fx.born > 1 then
			Sfx.play(if running then engine.start else engine.stop, root.Position)
			fx.warmth = 0
		end
	end

	if running and near then
		fx.warmth = math.min(1, fx.warmth + dt * 1.2)
		local t = math.clamp((rpm - 2500) / 3500, 0, 1)
		local load = (0.55 + 0.45 * throttle) * fx.warmth * (1 + 0.06 * fx.exhaust)
		local turn = rpm / spec.redline
		local bend = 1 + 0.02 * fx.exhaust
		if t < 0.98 then
			local low = sounding(fx, "low", engine.low)
			low:volume((1 - t) * load)
			low:pitch((engine.lowPitch[1] + turn * engine.lowPitch[2]) * bend)
		else
			quiet(fx, "low", 0.1)
		end
		if t > 0.02 then
			local high = sounding(fx, "high", engine.high)
			high:volume(t * load)
			high:pitch((engine.highPitch[1] + turn * engine.highPitch[2]) * bend)
		else
			quiet(fx, "high", 0.1)
		end
	else
		quiet(fx, "low", 0.4)
		quiet(fx, "high", 0.4)
	end

	-- Lifting off hard at high revs: the exhaust pops, a turbo lets its pressure go. My own car only: another's pedals
	-- are guessed from its speed, too roughly for this.
	local mine = VehicleController:GetActive() == fx.model
	local lifted = mine and fx.throttle > 0.7 and throttle < 0.15
	fx.throttle = throttle
	if running and lifted and rpm > spec.redline * 0.6 and speed > 45 and now - fx.popAt > 2 then
		fx.popAt = now
		local tail = root.CFrame:PointToWorldSpace(Vector3.new(0, 0, spec.size.Z / 2))
		if engine.turbo then
			Sfx.play(Engines.blowOff, tail)
		end
		if engine.backfire and rng:NextNumber() < 0.6 then
			Sfx.play(Engines.backfire, tail, 1 + 0.1 * fx.exhaust)
		end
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
	local groundSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	engineSound(fx, dt, rpm, throttle, groundSpeed)

	-- Tire squeal above 12 degrees of slip.
	local speedFactor = math.clamp((math.abs(forwardSpeed) + math.abs(sideways)) / 25, 0, 1)
	fx.players.tire.Volume = math.clamp((slip - SQUEAL_START) / 15, 0, 1) * speedFactor * 1.2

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

-- Traffic drawn only on this client (TrafficRenderController): the nearest few get one engine loop each.
type Drawn = { handle: Sfx.Handle, engine: Engines.Engine, at: Vector3 }
local drawn: { [Model]: Drawn } = {}

local function trafficSounds(elapsed: number)
	local camera = Workspace.CurrentCamera
	local folder = Workspace:FindFirstChild("TrafficProxies")
	local found: { { model: Model, root: BasePart, far: number } } = {}
	if camera and folder then
		for _, model in folder:GetChildren() do
			local root = if model:IsA("Model") then model.PrimaryPart else nil
			local head = model:FindFirstChild("Head")
			-- A parked one has nobody to be seen in it.
			if root and head and head:IsA("BasePart") and head.Transparency < 1 then
				local far = (root.Position - camera.CFrame.Position).Magnitude
				if far < TRAFFIC_NEAR then
					table.insert(found, { model = model :: Model, root = root, far = far })
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.far < b.far
	end)
	local wanted: { [Model]: BasePart } = {}
	for i = 1, math.min(#found, TRAFFIC_MOST) do
		wanted[found[i].model] = found[i].root
	end
	for model, d in drawn do
		if wanted[model] == nil then
			d.handle:stop(0.3)
			drawn[model] = nil
		end
	end
	for model, root in wanted do
		local d = drawn[model]
		if d == nil then
			local id = tonumber(string.match(model.Name, "%d+")) or 0
			local specId = TrafficLogic.lookFor(id)
			local engine = Engines.of(specId)
			d = { handle = Sfx.loop(engine.low, root, 0), engine = engine, at = root.Position }
			drawn[model] = d
		end
		local now = d :: Drawn
		local speed = (root.Position - now.at).Magnitude / math.max(elapsed, 1e-3)
		now.at = root.Position
		local turn = 0.15 + 0.45 * math.clamp(speed / 60, 0, 1)
		now.handle:volume(0.55 + 0.25 * math.clamp(speed / 60, 0, 1), TRAFFIC_STEP)
		now.handle:pitch(now.engine.lowPitch[1] + turn * now.engine.lowPitch[2])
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
	task.spawn(function()
		while true do
			trafficSounds(task.wait(TRAFFIC_STEP))
		end
	end)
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
