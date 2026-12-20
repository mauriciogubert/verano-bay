--!strict
-- VehicleService (GAME_PROMPT 7.1): spawns cars, seats and unseats drivers, hands
-- network ownership to the driver (classic networking), steps every car nobody is
-- driving, and owns car health: collision damage, smoke at 30%, dead engine at 0.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local VehicleMath = require(Shared.Logic.VehicleMath)
local Graybox = require(Shared.Vehicles.Graybox)
local Crumple = require(Shared.Vehicles.Crumple)
local Chassis = require(Shared.Vehicles.Chassis)
local Net = require(Shared.Net.Net)
local Traffic = require(Shared.Config.Traffic)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local ENTER_DISTANCE = 12
-- A hit is a horizontal velocity change of at least IMPACT_DV within IMPACT_WINDOW.
-- A window (not one frame) because the server sees client-driven cars smoothed over
-- several frames. Full braking changes speed by about 15 studs/s in 0.4 s.
local IMPACT_DV = 20
-- A change that is not a number, or faster than any car goes, is a physics glitch (an anchored root, a
-- teleport), not a crash.
local MAX_IMPACT_DV = 400
local IMPACT_WINDOW = 0.4
-- Once a hit starts, keep measuring the full change against the pre-hit velocity for
-- this long before scoring it: the crash is still happening when the threshold trips.
local IMPACT_SETTLE = 0.3
local IMPACT_COOLDOWN = 0.5
local SPAWN_GRACE = 2
local SMOKE_FRACTION = 0.3
local FIRE_SECONDS = 20
local LOT_RETURN_SECONDS = 60
local FLIPPED_SECONDS = 5

export type AIInput = (car: Model, chassis: Chassis.Chassis) -> Chassis.Input

-- Options for Spawn (traffic cars use all of them).
export type SpawnOptions = {
	color: Color3?,
	attributes: { [string]: any }?,
	promptEnabled: boolean?, -- keep the door prompt on even though the car has AI
	onPrompt: ((player: Player) -> ())?, -- replaces the normal "Drive" handler
	promptText: string?,
	holdDuration: number?,
}

type CarRecord = {
	model: Model,
	spec: Vehicles.VehicleSpec,
	chassis: Chassis.Chassis,
	seat: Seat,
	prompt: ProximityPrompt,
	ai: AIInput?,
	lotPad: CFrame?,
	spawnedAt: number,
	lastVelocity: Vector3,
	history: { { t: number, v: Vector3 } },
	pendingHit: { at: number, before: Vector3, peak: number, peakDelta: Vector3, cframe: CFrame }?,
	lastHitAt: number,
	idleSince: number?,
	flippedSince: number?,
	onPrompt: ((player: Player) -> ())?,
	stolen: boolean, -- a stolen NPC car: despawns 60 s after nobody can see it
	unseenSince: number?,
}

local ZERO_INPUT: Chassis.Input = { throttle = 0, steer = 0, handbrake = false }

local VehicleService = {}
local cars: { [Model]: CarRecord } = {}
local folder: Folder

-- False once the car's root is gone (destroyed, or fell out of the world).
local function isIntact(record: CarRecord): boolean
	local root = record.model.PrimaryPart
	return root ~= nil and root == record.chassis.root and root:IsDescendantOf(Workspace)
end

local function driverOf(record: CarRecord): Player?
	local occupant = record.seat.Occupant
	if occupant == nil then
		return nil
	end
	return Players:GetPlayerFromCharacter(occupant.Parent)
end

local function setOwner(record: CarRecord, player: Player?)
	if record.chassis.root:IsDescendantOf(Workspace) then
		local ok, err = pcall(function()
			record.chassis.root:SetNetworkOwner(player)
		end)
		if not ok then
			warn(`[Vehicle] SetNetworkOwner failed: {err}`)
		end
	end
end

local function carOfPlayer(player: Player): CarRecord?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return nil
	end
	local seatPart = humanoid.SeatPart
	if seatPart == nil then
		return nil
	end
	local model = seatPart.Parent
	if model and model:IsA("Model") then
		local record = cars[model]
		if record and record.seat == seatPart then
			return record
		end
	end
	return nil
end

local function onOccupantChanged(record: CarRecord)
	local player = driverOf(record)
	if player then
		record.model:SetAttribute("DriverUserId", player.UserId)
		record.prompt.Enabled = false
		setOwner(record, player)
	else
		record.model:SetAttribute("DriverUserId", nil)
		record.model:SetAttribute("Horn", false)
		record.prompt.Enabled = true
		if not isIntact(record) then
			return
		end
		setOwner(record, nil)
		-- The server steps the car from now on; start from a fresh drive state.
		record.chassis = Chassis.new(record.model, record.spec)
		record.lastVelocity = record.chassis.root.AssemblyLinearVelocity
	end
end

local function tryEnter(record: CarRecord, player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or hrp == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return
	end
	if record.seat.Occupant ~= nil or record.ai ~= nil then
		return
	end
	if
		((hrp :: BasePart).Position - record.chassis.root.Position).Magnitude
		> ENTER_DISTANCE + record.spec.size.Z / 2
	then
		return
	end
	record.seat:Sit(humanoid)
end

local function exitCar(player: Player)
	local record = carOfPlayer(player)
	if record == nil then
		return
	end
	local character = player.Character :: Model
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local weld = record.seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	humanoid.Sit = false
	-- Stand the character up beside the driver's door, upright.
	local cf = record.chassis.root.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	local spot = cf:PointToWorldSpace(Vector3.new(-(record.spec.size.X / 2 + 2.5), 0, 0)) + Vector3.new(0, 3, 0)
	character:PivotTo(CFrame.lookAt(spot, spot + look.Unit))
end

function VehicleService:Spawn(vehicleId: string, cframe: CFrame, ai: AIInput?, options: SpawnOptions?): Model
	local spec = Vehicles[vehicleId]
	assert(spec, `[Vehicle] unknown vehicle: {vehicleId}`)
	local opts: SpawnOptions = options or {}
	local model = Graybox.build(spec, opts.color)
	for name, value in opts.attributes or {} do
		model:SetAttribute(name, value)
	end
	model:PivotTo(cframe * CFrame.new(0, Graybox.rideHeight(spec) + 0.3, 0))
	local seat = model:FindFirstChild("DriverSeat") :: Seat
	local prompt = (model.PrimaryPart :: BasePart)
			:FindFirstChild("Door")
			:FindFirstChild("EnterPrompt") :: ProximityPrompt
	model.Parent = folder

	local record: CarRecord = {
		model = model,
		spec = spec,
		chassis = Chassis.new(model, spec),
		seat = seat,
		prompt = prompt,
		ai = ai,
		lotPad = nil,
		spawnedAt = os.clock(),
		lastVelocity = Vector3.zero,
		history = {},
		pendingHit = nil,
		lastHitAt = 0,
		idleSince = nil,
		flippedSince = nil,
		onPrompt = opts.onPrompt,
		stolen = false,
		unseenSince = nil,
	}
	cars[model] = record
	if opts.promptText then
		prompt.ActionText = opts.promptText
	end
	if opts.holdDuration then
		prompt.HoldDuration = opts.holdDuration
	end
	if ai then
		prompt.Enabled = opts.promptEnabled == true
		model:SetAttribute("AI", true)
	end
	setOwner(record, nil)

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		onOccupantChanged(record)
	end)
	prompt.Triggered:Connect(function(player: Player)
		if record.onPrompt then
			record.onPrompt(player)
		else
			tryEnter(record, player)
		end
	end)
	model.Destroying:Connect(function()
		cars[model] = nil
	end)
	-- Engine effects follow the Health attribute, whoever sets it.
	local engine = (model.PrimaryPart :: BasePart):FindFirstChild("Engine") :: Attachment
	local smoke = engine:FindFirstChild("EngineSmoke") :: ParticleEmitter
	local fire = engine:FindFirstChild("EngineFire") :: Fire
	local fireToken = 0
	model:GetAttributeChangedSignal("Health"):Connect(function()
		local health = (model:GetAttribute("Health") :: number?) or spec.health
		smoke.Enabled = health <= spec.health * SMOKE_FRACTION
		if health <= 0 and not fire.Enabled then
			fire.Enabled = true
			fireToken += 1
			local token = fireToken
			task.delay(FIRE_SECONDS, function()
				if token == fireToken and fire.Parent then
					fire.Enabled = false
				end
			end)
		elseif health > 0 then
			fireToken += 1
			fire.Enabled = false
		end
	end)
	return model
end

function VehicleService:Despawn(model: Model)
	local record = cars[model]
	if record then
		local occupant = record.seat.Occupant
		if occupant then
			local player = Players:GetPlayerFromCharacter(occupant.Parent)
			if player then
				exitCar(player)
			end
		end
	end
	cars[model] = nil
	model:Destroy()
end

-- Swap the car's AI (nil = nobody drives it unless a player sits in it).
function VehicleService:SetAI(model: Model, ai: AIInput?)
	local record = cars[model]
	if record == nil then
		return
	end
	record.ai = ai
	model:SetAttribute("AI", if ai then true else nil)
end

-- Replace the door prompt's handler and text; with no handler it goes back to the
-- normal instant "Drive" prompt.
function VehicleService:SetPrompt(
	model: Model,
	handler: ((player: Player) -> ())?,
	text: string?,
	holdDuration: number?
)
	local record = cars[model]
	if record == nil then
		return
	end
	record.onPrompt = handler
	record.prompt.ActionText = text or "Drive"
	record.prompt.HoldDuration = holdDuration or 0
	record.prompt.Enabled = record.seat.Occupant == nil
end

function VehicleService:SetPromptEnabled(model: Model, enabled: boolean)
	local record = cars[model]
	if record and record.prompt.Enabled ~= enabled then
		record.prompt.Enabled = enabled
	end
end

-- Seat a player as the driver (the caller has already checked they may).
function VehicleService:Sit(model: Model, player: Player): boolean
	local record = cars[model]
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if record == nil or humanoid == nil or record.seat.Occupant ~= nil then
		return false
	end
	record.seat:Sit(humanoid)
	return true
end

function VehicleService:MarkStolen(model: Model)
	local record = cars[model]
	if record then
		record.stolen = true
		record.unseenSince = nil
	end
end

function VehicleService:GetCars(): { Model }
	local list = {}
	for model in cars do
		table.insert(list, model)
	end
	return list
end

-- Damage ---------------------------------------------------------------------

function VehicleService:Damage(model: Model, amount: number, reason: string)
	local record = cars[model]
	if record == nil or amount <= 0 then
		return
	end
	local health = model:GetAttribute("Health") :: number
	if health <= 0 then
		return
	end
	local newHealth = math.max(0, health - amount)
	model:SetAttribute("Health", newHealth) -- smoke and fire follow (see Spawn)
	print(`[Vehicle] {model.Name} -{math.round(amount)} ({reason}) health {math.round(newHealth)}`)
end

function VehicleService:Repair(model: Model)
	local record = cars[model]
	if record == nil then
		return
	end
	model:SetAttribute("Health", record.spec.health)
	model:SetAttribute("Crumple", nil)
end

-- Adds a dent: localDir points from the car's centre toward where it was hit, in the car's own space.
-- The state is stored as the "Crumple" attribute; every client bends the body from it.
function VehicleService:Crumple(model: Model, localDir: Vector3, severity: number)
	if cars[model] == nil or severity <= 0 or localDir.Magnitude < 0.001 then
		return
	end
	local current = Crumple.decode(model:GetAttribute("Crumple"))
	local dir = localDir.Unit
	local text = Crumple.encode(Crumple.add(current, { X = dir.X, Y = dir.Y, Z = dir.Z }, severity))
	if text ~= model:GetAttribute("Crumple") then
		model:SetAttribute("Crumple", text)
	end
end

local function flatDelta(a: Vector3, b: Vector3): number
	local d = a - b
	return Vector3.new(d.X, 0, d.Z).Magnitude
end

-- Score a finished hit. If another car is within touching distance it was a car-to-car
-- crash; otherwise the car hit the world (infinite mass, ratio capped at 2).
local function scoreHit(record: CarRecord, records: { CarRecord }, dvFlat: number, peakDelta: Vector3, cframe: CFrame)
	if dvFlat ~= dvFlat or dvFlat > MAX_IMPACT_DV then
		return
	end
	local ownMass = record.chassis.root.AssemblyMass
	local otherMass = math.huge
	local relativeSpeed = dvFlat
	local pos = record.chassis.root.Position
	for _, other in records do
		if other ~= record then
			local reach = (record.spec.size.Z + other.spec.size.Z) / 2 + 3
			if (other.chassis.root.Position - pos).Magnitude < reach then
				otherMass = other.chassis.root.AssemblyMass
				-- Perfectly inelastic: my change = relative speed * m2 / (m1 + m2).
				relativeSpeed = dvFlat * (ownMass + otherMass) / otherMass
				break
			end
		end
	end
	local driver = driverOf(record)
	if driver and driver:GetAttribute("Passive") == true then
		return -- passive mode: crashes don't damage or dent your car (GAME_PROMPT 7.12)
	end
	-- Dents come sooner than damage: crumple even when collisionDamage is 0.
	-- The pose is the car's at the peak change, not 0.3 s later after it may have spun.
	local flat = Vector3.new(-peakDelta.X, 0, -peakDelta.Z)
	if cframe.UpVector.Y < 0.5 then
		VehicleService:Crumple(record.model, Vector3.new(0, 1, 0), Crumple.severity(relativeSpeed))
	elseif flat.Magnitude >= 0.001 then
		local localDir = cframe:VectorToObjectSpace(flat.Unit)
		VehicleService:Crumple(record.model, localDir, Crumple.severity(relativeSpeed))
	end
	local damage = VehicleMath.collisionDamage(relativeSpeed, ownMass, otherMass)
	if damage > 0 then
		local what = if otherMass == math.huge then "hit world" else "hit car"
		VehicleService:Damage(record.model, damage, `{what} at {math.round(relativeSpeed)} studs/s`)
	end
end

-- A hit is a sudden horizontal velocity change: IMPACT_DV within IMPACT_WINDOW starts
-- it, then the change keeps growing for IMPACT_SETTLE before it is scored.
local function checkImpacts(now: number)
	local records: { CarRecord } = {}
	for _, record in cars do
		if isIntact(record) then
			table.insert(records, record)
		end
	end
	local velocities: { [CarRecord]: Vector3 } = {}
	for _, record in records do
		velocities[record] = record.chassis.root.AssemblyLinearVelocity
	end
	for _, record in records do
		local v = velocities[record]
		local history = record.history
		table.insert(history, { t = now, v = v })
		while #history > 1 and now - history[1].t > IMPACT_WINDOW do
			table.remove(history, 1)
		end
		local pending = record.pendingHit
		if pending then
			local delta = flatDelta(v, pending.before)
			if delta > pending.peak then
				pending.peak = delta
				pending.peakDelta = v - pending.before
				pending.cframe = record.chassis.root.CFrame
			end
			if now - pending.at >= IMPACT_SETTLE then
				record.pendingHit = nil
				record.lastHitAt = now
				table.clear(history)
				table.insert(history, { t = now, v = v })
				scoreHit(record, records, pending.peak, pending.peakDelta, pending.cframe)
			end
		elseif now - record.lastHitAt > IMPACT_COOLDOWN and now - record.spawnedAt > SPAWN_GRACE then
			-- Largest horizontal change against any sample in the window; the sample it
			-- was measured against is the pre-hit velocity.
			local dvFlat, before = 0, v
			for _, sample in history do
				local d = flatDelta(v, sample.v)
				if d > dvFlat then
					dvFlat, before = d, sample.v
				end
			end
			if dvFlat > IMPACT_DV then
				record.pendingHit = {
					at = now,
					before = before,
					peak = dvFlat,
					peakDelta = v - before,
					cframe = record.chassis.root.CFrame,
				}
			end
		end
		record.lastVelocity = v
	end
end

-- Test lot ---------------------------------------------------------------------

local LOT_ORDER = { "KaitoMino", "HaldenBrawler", "HaldenSentinel" }

local function lotPads(): { [string]: CFrame }
	local pads: { [string]: CFrame } = {}
	local lot = Workspace:FindFirstChild("TestTrack") and Workspace.TestTrack:FindFirstChild("Lot")
	for i, id in LOT_ORDER do
		local pad = lot and lot:FindFirstChild("Pad_" .. id)
		if pad and pad:IsA("BasePart") then
			pads[id] = pad.CFrame * CFrame.new(0, pad.Size.Y / 2, 0)
		else
			pads[id] = CFrame.new((i - 2) * 16, 0, 40)
		end
	end
	return pads
end

local function spawnLotCar(id: string, pad: CFrame)
	local model = VehicleService:Spawn(id, pad)
	cars[model].lotPad = pad
end

local function checkLot(now: number)
	local viewers = PlayerPositions.all()
	-- A snapshot: the loop despawns cars and spawns their replacements.
	for _, model in VehicleService:GetCars() do
		local record = cars[model]
		if record == nil then
			continue
		end
		-- Stolen NPC cars left alone vanish 60 s after the last player saw them.
		if record.stolen and isIntact(record) then
			if
				record.seat.Occupant ~= nil
				or PlayerPositions.canAnyoneSee(record.chassis.root.Position, Traffic.sightDistance, viewers)
			then
				record.unseenSince = nil
			else
				record.unseenSince = record.unseenSince or now
				if now - record.unseenSince > Traffic.stolenDespawnSeconds then
					print(`[Vehicle] despawned abandoned stolen {record.spec.id}`)
					VehicleService:Despawn(model)
					continue
				end
			end
		end
		if not isIntact(record) then
			local id, pad = record.spec.id, record.lotPad
			VehicleService:Despawn(model)
			if pad then
				spawnLotCar(id, pad)
				print(`[Vehicle] {id} was lost; respawned it on the lot`)
			end
			continue
		end
		local pad = record.lotPad
		if pad == nil or record.seat.Occupant ~= nil then
			record.idleSince = nil
			record.flippedSince = nil
			continue
		end
		local root = record.chassis.root
		local away = (root.Position - pad.Position).Magnitude > 30
		local flipped = root.CFrame.UpVector.Y < 0.3
		-- Dented counts as damaged too: a crumple starts below the speed that costs health.
		local damaged = (model:GetAttribute("Health") :: number) < record.spec.health
			or model:GetAttribute("Crumple") ~= nil
		if away or damaged then
			record.idleSince = record.idleSince or now
		else
			record.idleSince = nil
		end
		record.flippedSince = if flipped then (record.flippedSince or now) else nil
		local idleTooLong = record.idleSince ~= nil and now - record.idleSince > LOT_RETURN_SECONDS
		local flippedTooLong = record.flippedSince ~= nil and now - record.flippedSince > FLIPPED_SECONDS
		if idleTooLong or flippedTooLong then
			local id = record.spec.id
			VehicleService:Despawn(model)
			spawnLotCar(id, pad)
			print(`[Vehicle] returned {id} to the lot`)
		end
	end
end

-- Lifecycle ----------------------------------------------------------------------

function VehicleService:Init()
	local existing = Workspace:FindFirstChild("Vehicles")
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = Workspace

	Net.onServerEvent("ExitVehicle", function(player: Player)
		exitCar(player)
	end)
	Net.onServerEvent("Horn", function(player: Player, on: boolean)
		local record = carOfPlayer(player)
		if record == nil then
			return
		end
		if record.spec.class == "Police" then
			-- Police: each press toggles the siren.
			if on then
				record.model:SetAttribute("Siren", not record.model:GetAttribute("Siren"))
			end
		else
			record.model:SetAttribute("Horn", on)
		end
	end)
end

function VehicleService:Start()
	for id, pad in lotPads() do
		spawnLotCar(id, pad)
	end

	RunService.PreSimulation:Connect(function(dt: number)
		for _, record in cars do
			if record.seat.Occupant ~= nil or not isIntact(record) then
				continue -- the driver's client steps it, or it's gone (checkLot cleans up)
			end
			local input = if record.ai then record.ai(record.model, record.chassis) else ZERO_INPUT
			Chassis.step(record.chassis, input, dt)
		end
	end)

	RunService.Heartbeat:Connect(function()
		checkImpacts(os.clock())
	end)

	task.spawn(function()
		while true do
			task.wait(2)
			checkLot(os.clock())
		end
	end)
end

return VehicleService
