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
local Cabin = require(Shared.Vehicles.Cabin)
local CarMods = require(Shared.Logic.CarMods)
local Mods = require(Shared.Vehicles.Mods)
local Graybox = require(Shared.Vehicles.Graybox)
local Crumple = require(Shared.Vehicles.Crumple)
local Crash = require(Shared.Logic.Crash)
local Flight = require(Shared.Logic.Flight)
local Chassis = require(Shared.Vehicles.Chassis)
local Net = require(Shared.Net.Net)
local Traffic = require(Shared.Config.Traffic)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local ENTER_DISTANCE = 12
-- A change that is not a number, or faster than any car goes, is a physics glitch (an anchored root, a
-- teleport), not a crash.
local MAX_IMPACT_DV = 400
local IMPACT_COOLDOWN = 0.5
local TOUCH = 1.5 -- studs from the body at which something still counts as touched
local SPAWN_GRACE = 2
local LOT_RETURN_SECONDS = 60
local FLIPPED_SECONDS = 5
local SEA = -5 -- an aircraft whose middle is lower than this is in the water
local AIR_FALL = 25 -- seconds after which one that was shot down blows up wherever it is
local AIR_WINDOW = 0.2 -- seconds looked back for an aircraft's crash, and that one may keep growing

export type AIInput = (car: Model, chassis: Chassis.Chassis) -> Chassis.Input

-- Options for Spawn (traffic cars use all of them).
export type SpawnOptions = {
	color: Color3?,
	attributes: { [string]: any }?,
	promptEnabled: boolean?, -- keep the door prompt on even though the car has AI
	onPrompt: ((player: Player) -> ())?, -- replaces the normal "Drive" handler
	promptText: string?,
	holdDuration: number?,
	mods: CarMods.Mods?, -- what a garage did to it
	riders: boolean?, -- the passenger seats are open although it has AI (a bus)
}

type Spot = { seat: Seat, prompt: ProximityPrompt, place: Cabin.Place }

-- A jolt being looked into. touched: whether something solid was there; against: when that was a car.
type Hit = {
	at: number,
	before: Crash.Sample,
	jolt: number,
	change: number,
	delta: Vector3,
	cframe: CFrame,
	touched: boolean,
	against: any, -- CarRecord?
}
type CarRecord = {
	model: Model,
	spec: Vehicles.VehicleSpec,
	chassis: Chassis.Chassis,
	seat: Seat, -- the driver's
	prompt: ProximityPrompt,
	spots: { Spot }, -- every seat, the driver's first
	text: string, -- of the driver's prompt, when nothing else is the matter
	hold: number,
	enabled: boolean, -- as asked for (SetPromptEnabled)
	pulling: boolean?, -- somebody is being dragged out
	ai: AIInput?,
	lotPad: CFrame?,
	spawnedAt: number,
	lastVelocity: Vector3,
	history: { Crash.Sample },
	pendingHit: Hit?,
	lastHitAt: number,
	idleSince: number?,
	flippedSince: number?,
	onPrompt: ((player: Player) -> ())?,
	stolen: boolean, -- a stolen NPC car: despawns 60 s after nobody can see it
	unseenSince: number?,
	riders: boolean,
	airHit: { at: number, v: Vector3, lost: number, touched: boolean }?, -- an aircraft's jolt being looked into
	fallingSince: number?, -- an aircraft shot down: it blows up where it comes down
}

-- Places on the lot whose car somebody made their own or sold: a new one comes once nobody is near.
local vacant: { { id: string, pad: CFrame } } = {}
local VACANT_FAR = 150

local ZERO_INPUT: Chassis.Input = { throttle = 0, steer = 0, handbrake = false }

local VehicleService = {}

-- Fires (model, relativeSpeed, velocityChange, cframe) for every crash hard enough to score.
VehicleService.Impacted = Signal.new()
-- Fires (model, by, now) when a car's health reaches 0 and it catches fire (BlastService blows it up a little later, or at
-- once with `now`: an aircraft that crashed).
VehicleService.Burnt = Signal.new()
-- Fires (model, player) when somebody tries the door of a car that is locked and not theirs (LockService).
VehicleService.Locked = Signal.new()
-- Fires (victim, player, model): a player dragged another one out from behind the wheel.
VehicleService.PulledOut = Signal.new()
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
	local root = record.chassis.root
	-- A car held still has no owner: Hold gives it to its driver when it lets go.
	if root:IsDescendantOf(Workspace) and not root.Anchored then
		local ok, err = pcall(function()
			root:SetNetworkOwner(player)
		end)
		if not ok then
			warn(`[Vehicle] SetNetworkOwner failed: {err}`)
		end
	end
end

local function carOfPlayer(player: Player): (CarRecord?, Spot?)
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
		for _, spot in if record then record.spots else {} do
			if spot.seat == seatPart then
				return record, spot
			end
		end
	end
	return nil
end

-- The car a player drives (not one they only ride in).
local function drivenBy(player: Player): CarRecord?
	local record, spot = carOfPlayer(player)
	return if record and spot and spot.seat == record.seat then record else nil
end

-- May this player open the doors? "owner" locks let their owner and the owner's crew in.
local function mayOpen(record: CarRecord, player: Player): boolean
	local lock = record.model:GetAttribute("Lock")
	if lock == nil then
		return true
	elseif lock ~= "owner" then
		return false
	end
	local id = record.model:GetAttribute("LockedBy")
	if id == player.UserId then
		return true
	end
	local owner = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	local crew = owner and owner:GetAttribute("Crew")
	return type(crew) == "string" and crew ~= "" and player:GetAttribute("Crew") == crew
end

-- What every door's prompt says and whether it is there at all.
local function showDoors(record: CarRecord)
	local model = record.model
	local lock = model:GetAttribute("Lock")
	local driver = driverOf(record)
	local prompt = record.prompt
	local wreck = model:GetAttribute("Wreck") == true
	local text, hold = record.text, record.hold
	if driver then
		text, hold = "Pull them out", 0.8
	elseif lock == "hotwire" then
		text, hold = "Break in", 0.3
	elseif lock == "key" then
		text, hold = "Unlock", 0
	end
	if prompt.ActionText ~= text then
		prompt.ActionText = text
	end
	if prompt.HoldDuration ~= hold then
		prompt.HoldDuration = hold
	end
	prompt.Enabled = not wreck and record.enabled and not (driver and (lock ~= nil or record.spec.tracks))
	local open = not wreck and (record.ai == nil or record.riders) and (lock == nil or lock == "owner")
	local offered = false
	for i, spot in record.spots do
		if i > 1 then
			local shared = spot.place.shared == true
			local taken = spot.seat.Occupant ~= nil
				or spot.seat:GetAttribute("Taken") == true
				or (i == 2 and not shared and model:FindFirstChild("NpcPassenger") ~= nil)
			spot.prompt.Enabled = open and not taken and not (shared and offered)
			offered = offered or (shared and not taken)
		end
	end
end

-- Onto the car's real seat.
local function settle(record: CarRecord, spot: Spot)
	local weld = spot.seat:FindFirstChild("SeatWeld")
	if weld and weld:IsA("JointInstance") then
		local seatAt = record.chassis.root.CFrame:ToObjectSpace(spot.seat.CFrame)
		weld.C0 = seatAt:Inverse() * CFrame.new(spot.place.root) * weld.C1
	end
end

-- Beside the car at a door, upright; the other side when a wall is in the way.
local function besideDoor(record: CarRecord, spot: Spot): CFrame
	local cf = record.chassis.root.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	local along = if spot.place.shared
		then spot.place.door.Z
		elseif spot.place.root.Z > 2 then spot.place.root.Z - 1
		else 0
	if record.spec.air then
		along = spot.place.root.Z -- clear of the wing
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local first: Vector3? = nil
	for _, side in { spot.place.side, -spot.place.side } do
		local out = side * (record.spec.size.X / 2 + 2.5)
		local from = cf:PointToWorldSpace(Vector3.new(0, 0, along)) + Vector3.new(0, 3, 0)
		local at = cf:PointToWorldSpace(Vector3.new(out, 0, along)) + Vector3.new(0, 3, 0)
		first = first or at
		if Workspace:Raycast(from, (at - from) * 1.15, params) == nil then
			return CFrame.lookAt(at, at + look.Unit)
		end
	end
	local at = first :: Vector3
	return CFrame.lookAt(at, at + look.Unit)
end

-- The player's own machine lets go of the seat a moment after the server does and brings the character back to where it sat,
-- on the roof. So for a second after leaving, whoever is still inside the car's outline is stood up beside it.
local function clearOf(record: CarRecord, spot: Spot, player: Player)
	task.spawn(function()
		for _ = 1, 10 do
			task.wait(0.1)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if humanoid == nil or root == nil or humanoid.Health <= 0 or humanoid.SeatPart or not isIntact(record) then
				return
			end
			local at = record.chassis.root.CFrame:PointToObjectSpace((root :: BasePart).Position)
			local size = record.spec.size
			if math.abs(at.X) < size.X / 2 + 0.6 and math.abs(at.Z) < size.Z / 2 + 0.6 and math.abs(at.Y) < 9 then
				(character :: Model):PivotTo(besideDoor(record, spot))
			end
		end
	end)
end

-- Remembers who sits where, to see them out.
local function watchSeat(record: CarRecord, spot: Spot)
	local rider: Player? = nil
	spot.seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = spot.seat.Occupant
		if occupant then
			rider = Players:GetPlayerFromCharacter(occupant.Parent)
		elseif rider then
			clearOf(record, spot, rider)
			rider = nil
		end
	end)
end

local function onOccupantChanged(record: CarRecord)
	local player = driverOf(record)
	if player then
		record.model:SetAttribute("DriverUserId", player.UserId)
		record.model:SetAttribute("LastDriver", player.UserId)
		record.enabled = true
		showDoors(record)
		setOwner(record, player)
		settle(record, record.spots[1]) -- within reach of the wheel (DriverController does the rest)
	else
		record.model:SetAttribute("DriverUserId", nil)
		record.model:SetAttribute("Horn", false)
		record.enabled = true
		showDoors(record)
		if not isIntact(record) then
			return
		end
		setOwner(record, nil)
		-- The server steps the car from now on; start from a fresh drive state.
		record.chassis = Chassis.new(record.model, record.spec)
		record.lastVelocity = record.chassis.root.AssemblyLinearVelocity
	end
end

local function tryEnter(record: CarRecord, player: Player, spot: Spot)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or hrp == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return
	end
	if
		spot.seat.Occupant ~= nil
		or record.model:GetAttribute("Wreck") == true
		or spot.seat:GetAttribute("Taken") == true
	then
		return
	end
	if
		record.ai ~= nil
		and not (
			record.riders
			and spot.seat ~= record.seat
			and record.chassis.root.AssemblyLinearVelocity.Magnitude < 5
		)
	then
		return
	end
	if
		((hrp :: BasePart).Position - record.chassis.root.Position).Magnitude
		> ENTER_DISTANCE + record.spec.size.Z / 2 + 2
	then
		return
	end
	spot.seat:Sit(humanoid)
end

local function exitCar(player: Player)
	local record, spot = carOfPlayer(player)
	if record == nil or spot == nil then
		return
	end
	local character = player.Character :: Model
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local weld = spot.seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	humanoid.Sit = false
	character:PivotTo(besideDoor(record, spot))
end

-- A player at the wheel of an unlocked car is dragged out by another.
local function pullOut(record: CarRecord, player: Player)
	local victim = driverOf(record)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if victim == nil or hrp == nil or record.pulling or player:GetAttribute("Police") == true then
		return
	end
	if
		victim:GetAttribute("Passive") == true
		or player:GetAttribute("Passive") == true
		or mayOpen(record, player) == false
	then
		return
	end
	local root = record.chassis.root
	if
		root.AssemblyLinearVelocity.Magnitude >= Traffic.carjack.maxSpeed
		or (hrp.Position - root.Position).Magnitude > ENTER_DISTANCE + record.spec.size.Z / 2
	then
		return
	end
	record.pulling = true
	exitCar(victim)
	VehicleService.PulledOut:Fire(victim, player, record.model)
	task.delay(0.35, function()
		record.pulling = nil
		if isIntact(record) then
			tryEnter(record, player, record.spots[1])
		end
	end)
end

-- Somebody pressed the key at one of the doors.
local function onDoor(record: CarRecord, spot: Spot, player: Player)
	if not mayOpen(record, player) then
		VehicleService.Locked:Fire(record.model, player)
	elseif spot.seat == record.seat and driverOf(record) then
		pullOut(record, player)
	elseif spot.seat == record.seat and record.onPrompt then
		record.onPrompt(player)
	else
		tryEnter(record, player, spot)
	end
end

-- Is there something solid close by, on the way it was going or right under it? The wing tips count too.
local function airTouched(record: CarRecord, v: Vector3): boolean
	local cf = record.chassis.root.CFrame
	local spec = record.spec
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { record.model }
	params.RespectCanCollide = true
	local half = if spec.air and spec.air.kind == "plane" then spec.air.span / 2 - 1 else spec.size.X / 2
	local way = if v.Magnitude > 1 then v.Unit else cf.LookVector
	local reach = way * (spec.size.Z / 2 + 6 + math.min(v.Magnitude * 0.06, 24))
	for _, x in { 0, -half, half } do
		local from = cf * Vector3.new(x, 1, 0)
		if Workspace:Raycast(from, reach, params) or Workspace:Raycast(from, Vector3.new(0, -9, 0), params) then
			return true
		end
	end
	for _, z in { -spec.size.Z / 2, spec.size.Z / 2 } do
		if Workspace:Raycast(cf * Vector3.new(0, 1, z), Vector3.new(0, -9, 0), params) then
			return true
		end
	end
	return false
end

function VehicleService:Spawn(vehicleId: string, cframe: CFrame, ai: AIInput?, options: SpawnOptions?): Model
	local base = Vehicles[vehicleId]
	assert(base, `[Vehicle] unknown vehicle: {vehicleId}`)
	local opts: SpawnOptions = options or {}
	local mods = CarMods.clean(opts.mods)
	local spec = CarMods.tune(base, mods)
	local model = Graybox.build(spec, opts.color)
	for name, value in opts.attributes or {} do
		model:SetAttribute(name, value)
	end
	model:PivotTo(cframe * CFrame.new(0, Graybox.rideHeight(spec) + 0.3, 0))
	if not CarMods.isStock(mods) then
		model:SetAttribute("Mods", CarMods.encode(mods))
		Mods.apply(model, mods)
	end
	local seat = model:FindFirstChild("DriverSeat") :: Seat
	local prompt = (model.PrimaryPart :: BasePart)
			:FindFirstChild("Door")
			:FindFirstChild("EnterPrompt") :: ProximityPrompt
	model.Parent = folder
	local spots: { Spot } = {}
	for i, place in Cabin.places(spec) do
		local door = (model.PrimaryPart :: BasePart):FindFirstChild(
				if i == 1 then "Door" else "Door_" .. place.name
			) :: Attachment
		spots[i] = {
			seat = model:FindFirstChild(place.seat) :: Seat,
			prompt = door:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt,
			place = place,
		}
	end

	local record: CarRecord = {
		model = model,
		spec = spec,
		chassis = Chassis.new(model, spec),
		seat = seat,
		prompt = prompt,
		spots = spots,
		text = opts.promptText or "Drive",
		hold = opts.holdDuration or 0,
		enabled = ai == nil or opts.promptEnabled == true,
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
		riders = opts.riders == true,
	}
	cars[model] = record
	if ai then
		model:SetAttribute("AI", true)
	end
	showDoors(record)
	setOwner(record, nil)
	for _, name in { "Lock", "Wreck" } do
		model:GetAttributeChangedSignal(name):Connect(function()
			showDoors(record)
		end)
	end
	for i, spot in spots do
		watchSeat(record, spot)
		spot.prompt.Triggered:Connect(function(player: Player)
			onDoor(record, spot, player)
		end)
		if i > 1 then
			if spot.place.shared then
				spot.prompt.ActionText = "Ride the bus"
				spot.seat:GetAttributeChangedSignal("Taken"):Connect(function()
					showDoors(record)
				end)
			end
			spot.seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				if spot.seat.Occupant then
					settle(record, spot)
				end
				showDoors(record)
			end)
		end
	end

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		onOccupantChanged(record)
	end)
	model.Destroying:Connect(function()
		cars[model] = nil
	end)
	-- Every client draws the smoke and the flames from the Health attribute (VehicleFxController).
	model:GetAttributeChangedSignal("Health"):Connect(function()
		if ((model:GetAttribute("Health") :: number?) or 1) <= 0 and model:GetAttribute("Wreck") ~= true then
			if record.spec.air then
				local root = record.chassis.root
				if root.AssemblyLinearVelocity.Magnitude > 30 or not airTouched(record, Vector3.zero) then
					record.fallingSince = os.clock()
					return
				end
			end
			local id = model:GetAttribute("HitBy")
			VehicleService.Burnt:Fire(model, if type(id) == "number" then Players:GetPlayerByUserId(id) else nil)
		end
	end)
	return model
end

-- Everybody in it is put out beside it. Returns whoever drove.
function VehicleService:Eject(model: Model): Player?
	local record = cars[model]
	if record == nil then
		return nil
	end
	local driver = driverOf(record)
	for _, player in VehicleService:Riders(model) do
		exitCar(player)
	end
	return driver
end

-- The players in it, the driver first.
function VehicleService:Riders(model: Model): { Player }
	local list = {}
	local record = cars[model]
	for _, spot in if record then record.spots else {} do
		local occupant = spot.seat.Occupant
		local player = if occupant then Players:GetPlayerFromCharacter(occupant.Parent) else nil
		if player then
			table.insert(list, player)
		end
	end
	return list
end

-- The car a player is driving.
function VehicleService:DrivenBy(player: Player): Model?
	local record = drivenBy(player)
	return if record then record.model else nil
end

-- kind: nil (open) | "hotwire" | "key" | "owner" (then by whom).
function VehicleService:SetLock(model: Model, kind: string?, by: Player?)
	model:SetAttribute("LockedBy", if by then by.UserId else nil)
	model:SetAttribute("Lock", kind)
end

-- As if the player had pressed the key at the open driver's door.
function VehicleService:Use(model: Model, player: Player)
	local record = cars[model]
	if record then
		onDoor(record, record.spots[1], player)
	end
end

-- New paint, new engine: looks and spec from now on.
function VehicleService:SetMods(model: Model, mods: CarMods.Mods)
	local record = cars[model]
	if record == nil or not isIntact(record) then
		return
	end
	local share = ((model:GetAttribute("Health") :: number?) or record.spec.health) / record.spec.health
	record.spec = CarMods.tune(Vehicles[record.spec.id], mods)
	Mods.apply(model, mods)
	model:SetAttribute("MaxHealth", record.spec.health)
	model:SetAttribute("Health", record.spec.health * share)
	model:SetAttribute("Mods", CarMods.encode(mods))
	record.chassis = Chassis.new(model, record.spec)
end

-- Burnt out for good: nobody drives it, every client blackens it (attribute Wreck), and it goes once nobody looks.
function VehicleService:Wreck(model: Model)
	local record = cars[model]
	if record == nil or model:GetAttribute("Wreck") == true then
		return
	end
	record.ai = nil
	model:SetAttribute("Wreck", true)
	model:SetAttribute("Siren", nil)
	model:SetAttribute("Horn", nil)
	record.enabled = false
	showDoors(record)
	VehicleService:Crumple(model, Vector3.new(0, 0, -1), 0.9)
	VehicleService:Crumple(model, Vector3.new(0.6, 1, 0.4), 0.55)
	local lot = record.lotPad ~= nil
	task.spawn(function()
		local at = os.clock()
		while model.Parent and cars[model] == record do
			task.wait(3)
			local root = model.PrimaryPart
			local age = os.clock() - at
			if
				not lot
				and root
				and (age > 90 or (age > 25 and not PlayerPositions.canAnyoneSee(root.Position, 300)))
			then
				VehicleService:Despawn(model)
			end
		end
	end)
end

function VehicleService:Despawn(model: Model)
	local record = cars[model]
	if record then
		VehicleService:Eject(model)
	end
	cars[model] = nil
	model:Destroy()
end

-- The car was anchored and is free again: start from a fresh drive state, and don't take the change for a crash.
function VehicleService:Adopt(model: Model)
	local record = cars[model]
	if record == nil or not isIntact(record) then
		return
	end
	setOwner(record, nil)
	record.chassis = Chassis.new(model, record.spec)
	table.clear(record.history)
	record.pendingHit = nil
	record.spawnedAt = os.clock()
end

-- Swap the car's AI (nil = nobody drives it unless a player sits in it).
function VehicleService:SetAI(model: Model, ai: AIInput?)
	local record = cars[model]
	if record == nil then
		return
	end
	record.ai = ai
	model:SetAttribute("AI", if ai then true else nil)
	showDoors(record)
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
	record.text = text or "Drive"
	record.hold = holdDuration or 0
	record.enabled = true
	showDoors(record)
end

function VehicleService:SetPromptEnabled(model: Model, enabled: boolean)
	local record = cars[model]
	if record and record.enabled ~= enabled then
		record.enabled = enabled
		showDoors(record)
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

-- Held still by a garage, and let go again.
function VehicleService:Hold(model: Model, at: CFrame?)
	local record = cars[model]
	if record == nil or not isIntact(record) then
		return
	end
	if at then
		record.chassis.root.Anchored = true
		model:PivotTo(at)
		return
	end
	record.chassis.root.Anchored = false
	VehicleService:Adopt(model)
	setOwner(record, driverOf(record))
end

-- It belongs to somebody now: no longer cleared away when it is left alone, nor taken back to the lot it came from.
function VehicleService:MarkOwned(model: Model)
	local record = cars[model]
	if record then
		record.stolen = false
		if record.lotPad then
			table.insert(vacant, { id = record.spec.id, pad = record.lotPad })
			record.lotPad = nil
		end
	end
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

-- by: the player behind it; they answer for the explosion too.
function VehicleService:Damage(model: Model, amount: number, reason: string, by: Player?)
	local record = cars[model]
	if record == nil or amount <= 0 then
		return
	end
	local health = model:GetAttribute("Health") :: number
	if health <= 0 then
		return
	end
	if by then
		model:SetAttribute("HitBy", by.UserId)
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
	Graybox.fitHull(model, record.spec)
	model:SetAttribute("HitBy", nil)
end

-- Adds a dent: localDir points from the car's centre toward where it was hit, in the car's own space.
-- The state is stored as the "Crumple" attribute; every client bends the body from it.
-- at: where on the car, as shares of half its width (X) and half its length (Z). Left out: where localDir leaves the body.
function VehicleService:Crumple(model: Model, localDir: Vector3, severity: number, at: { X: number, Z: number }?)
	local spec = if cars[model] then cars[model].spec else nil
	if spec == nil or severity <= 0 or localDir.Magnitude < 0.001 or spec.tracks or spec.air then
		return
	end
	local current = Crumple.decode(model:GetAttribute("Crumple"))
	local dir = localDir.Unit
	if at == nil then
		local out = math.max(math.abs(dir.X) / spec.size.X, math.abs(dir.Z) / spec.size.Z, 1e-3)
		at = { X = dir.X / spec.size.X / out, Z = dir.Z / spec.size.Z / out }
	end
	local state = Crumple.add(current, { X = dir.X, Y = dir.Y, Z = dir.Z }, severity, at)
	local text = Crumple.encode(state)
	if text ~= model:GetAttribute("Crumple") then
		model:SetAttribute("Crumple", text)
		if not spec.bike then
			Graybox.fitHull(model, spec, state)
		end
	end
end

-- The car a part belongs to.
local function carOf(part: Instance): CarRecord?
	local at: Instance? = part
	while at and at ~= Workspace do
		local record = cars[at :: any]
		if record then
			return record
		end
		at = at.Parent
	end
	return nil
end

-- Whether something solid is right beside the car on the side a jolt came from (`way`): that is what it crashed into.
-- The ground and people don't count. The body is swept from its middle outward; at speed it looks a little farther,
-- because the car seen here is a moment behind.
local function touching(record: CarRecord, cframe: CFrame, way: Vector3, speed: number): (boolean, CarRecord?)
	local level = Vector3.new(way.X, 0, way.Z)
	local root = record.chassis.root
	local hull = record.model:FindFirstChild("Hull") :: BasePart?
	if level.Magnitude < 0.01 or hull == nil then
		return false, nil
	end
	local body, size = cframe * root.CFrame:ToObjectSpace(hull.CFrame), hull.Size
	local toward = body:VectorToObjectSpace(level.Unit)
	local reach = TOUCH + math.min(speed * 0.05, 4)
	local ignore: { Instance } = { record.model }
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.CollisionGroup = hull.CollisionGroup
	local function sweep(slab: Vector3, by: Vector3): (boolean, CarRecord?)
		for _ = 1, 8 do
			params.FilterDescendantsInstances = ignore
			local hit = Workspace:Blockcast(body * CFrame.new(0, size.Y * 0.12, 0), slab, by, params)
			if hit == nil then
				return false, nil
			end
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			if model and model:FindFirstChildOfClass("Humanoid") then
				table.insert(ignore, model)
			elseif hit.Normal.Y > 0.7 then
				table.insert(ignore, hit.Instance)
			else
				return true, carOf(hit.Instance)
			end
		end
		return false, nil
	end
	if math.abs(toward.Z) > 0.3 then
		local slab = Vector3.new(size.X - 0.6, size.Y * 0.7, 0.4)
		local hit, other = sweep(slab, body.ZVector * math.sign(toward.Z) * (size.Z / 2 + reach))
		if hit then
			return true, other
		end
	end
	if math.abs(toward.X) > 0.3 then
		local slab = Vector3.new(0.4, size.Y * 0.7, size.Z - 0.6)
		return sweep(slab, body.XVector * math.sign(toward.X) * (size.X / 2 + reach))
	end
	return false, nil
end

-- Two cars that jolt at the same moment, close together, hit each other, even if one is seen a little behind.
local function joltedWith(record: CarRecord, records: { CarRecord }, now: number): CarRecord?
	local pos = record.chassis.root.Position
	for _, other in records do
		if other ~= record and (other.pendingHit ~= nil or now - other.lastHitAt < Crash.SETTLE * 2) then
			local reach = (record.spec.size.Z + other.spec.size.Z) / 2 + 5
			if (other.chassis.root.Position - pos).Magnitude < reach then
				return other
			end
		end
	end
	return nil
end

-- Where along the car's hit side the other thing is: the middle of what they share with another car, or whatever of the
-- world is nearest in front of that side.
local function contact(
	record: CarRecord,
	cframe: CFrame,
	localDir: Vector3,
	other: CarRecord?
): { X: number, Z: number }
	local w, l = record.spec.size.X / 2, record.spec.size.Z / 2
	if other then
		local to = cframe:ToObjectSpace(other.chassis.root.CFrame)
		local ow, ol = other.spec.size.X / 2, other.spec.size.Z / 2
		local reachX = math.abs(to.RightVector.X) * ow + math.abs(to.LookVector.X) * ol
		local reachZ = math.abs(to.RightVector.Z) * ow + math.abs(to.LookVector.Z) * ol
		local function shared(at: number, reach: number, half: number): number
			return math.clamp((math.max(-half, at - reach) + math.min(half, at + reach)) / 2 / half, -1, 1)
		end
		return { X = shared(to.X, reachX, w), Z = shared(to.Z, reachZ, l) }
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { record.model }
	local ends = math.abs(localDir.Z) >= math.abs(localDir.X)
	local best, sum, count = math.huge, 0, 0
	for i = -2, 2 do
		local share = i / 2 * 0.92
		local from = if ends then Vector3.new(share * w, 0, 0) else Vector3.new(0, 0, share * l)
		local way = if ends then Vector3.zAxis * math.sign(localDir.Z) else Vector3.xAxis * math.sign(localDir.X)
		local hit =
			Workspace:Raycast(cframe * from, cframe:VectorToWorldSpace(way) * ((if ends then l else w) + 5), params)
		if hit then
			if hit.Distance < best - 1.2 then
				best, sum, count = hit.Distance, share, 1
			elseif hit.Distance < best + 1.2 then
				best, sum, count = math.min(best, hit.Distance), sum + share, count + 1
			end
		end
	end
	local at = if count > 0 then sum / count else 0
	return if ends then { X = at, Z = math.sign(localDir.Z) } else { X = math.sign(localDir.X), Z = at }
end

-- Score a crash. Against another car the masses share the change; the world does not give (infinite mass, ratio capped
-- at 2).
local function scoreHit(record: CarRecord, against: CarRecord?, dvFlat: number, peakDelta: Vector3, cframe: CFrame)
	if dvFlat ~= dvFlat or dvFlat > MAX_IMPACT_DV then
		return
	end
	local ownMass = record.chassis.root.AssemblyMass
	local otherMass = math.huge
	local relativeSpeed = dvFlat
	if against and isIntact(against) then
		otherMass = against.chassis.root.AssemblyMass
		-- Perfectly inelastic: my change = relative speed * m2 / (m1 + m2).
		relativeSpeed = dvFlat * (ownMass + otherMass) / otherMass
	end
	local driver = driverOf(record)
	local passive = driver ~= nil and driver:GetAttribute("Passive") == true
	if not passive then
		VehicleService.Impacted:Fire(record.model, relativeSpeed, peakDelta, cframe)
	end
	-- Slower than Crumple.THRESHOLD it is only a bump.
	-- The pose is the car's at the peak change, not 0.3 s later after it may have spun.
	local flat = Vector3.new(-peakDelta.X, 0, -peakDelta.Z)
	if cframe.UpVector.Y < 0.5 then
		VehicleService:Crumple(record.model, Vector3.new(0, 1, 0), Crumple.severity(relativeSpeed))
	elseif flat.Magnitude >= 0.001 then
		local localDir = cframe:VectorToObjectSpace(flat.Unit)
		local severity = Crumple.severity(relativeSpeed)
		if severity > 0 then
			VehicleService:Crumple(record.model, localDir, severity, contact(record, cframe, localDir, against))
		end
	end
	if passive then
		return -- passive mode: a dent is all your car gets (GAME_PROMPT 7.12)
	end
	local damage = VehicleMath.collisionDamage(relativeSpeed, ownMass, otherMass)
	if record.spec.bike and cframe.UpVector.Y > 0.5 then
		damage *= 0.2 -- a bike is built for stunts: touching down on the freight train is a big speed change
	end
	if damage > 0 then
		local what = if otherMass == math.huge then "hit world" else "hit car"
		VehicleService:Damage(record.model, damage, `{what} at {math.round(relativeSpeed)} studs/s`)
	end
end

-- Whose doing its end is: whoever shot it down, or else its pilot, also one who jumped out just before.
local function airCulprit(record: CarRecord, shotDown: boolean): Player?
	local function by(name: string): Player?
		local id = record.model:GetAttribute(name)
		return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	end
	return (if shotDown then by("HitBy") else nil) or driverOf(record) or by("LastDriver")
end

-- An aircraft that hit the ground or a wall (Logic/Flight): a hard landing hurts it, a real crash is the end of it. One that
-- was shot down blows up where it comes down. In the sea it is lost.
local function checkAir(record: CarRecord, now: number)
	local model, root = record.model, record.chassis.root
	local v = root.AssemblyLinearVelocity
	local history = record.history
	if model:GetAttribute("Wreck") ~= true and now - record.spawnedAt > SPAWN_GRACE and not root.Anchored then
		local health = (model:GetAttribute("Health") :: number?) or 1
		local falling = record.fallingSince
		if falling and health <= 0 then
			if root.Position.Y < SEA or now - falling > AIR_FALL or airTouched(record, Vector3.zero) then
				record.fallingSince = nil
				VehicleService.Burnt:Fire(model, airCulprit(record, true), true)
			end
			return
		elseif root.Position.Y < SEA then
			VehicleService:Damage(model, 1e6, "sank")
			return
		end
		local hit = record.airHit
		if hit == nil and now - record.lastHitAt > IMPACT_COOLDOWN then
			local most, before = Flight.SCRATCH, nil
			for _, sample in history do
				local lost = Flight.lost(sample.v, v, now - sample.t)
				if lost > most then
					most, before = lost, sample.v
				end
			end
			if before then
				hit = { at = now, v = before, lost = most, touched = false }
				record.airHit = hit
			end
		end
		if hit then
			hit.lost = math.max(hit.lost, Flight.lost(hit.v, v, now - hit.at))
			hit.touched = hit.touched or airTouched(record, hit.v)
			if now - hit.at > AIR_WINDOW then
				record.airHit = nil
				record.lastHitAt = now
				table.clear(history)
				local driver = driverOf(record)
				local share = Flight.damage(hit.lost)
				if hit.touched and share > 0 and not (driver and driver:GetAttribute("Passive") == true) then
					local cause = `crashed at {math.round(hit.lost)} studs/s`
					VehicleService:Damage(model, record.spec.health * share + 1, cause)
					if share >= 1 or health <= 0 then
						record.fallingSince = nil
						VehicleService.Burnt:Fire(model, airCulprit(record, health <= 0), true)
						return
					end
				end
			end
		end
	end
	table.insert(history, { t = now, v = v, own = v })
	while #history > 1 and now - history[1].t > AIR_WINDOW do
		table.remove(history, 1)
	end
	record.lastVelocity = v
end

-- Watches every car for crashes (Logic/Crash): a jolt that tires can't explain, with something solid on that side.
-- Braking, drifting, jumping and landing are none.
local function checkImpacts(now: number)
	local records: { CarRecord } = {}
	local samples: { [CarRecord]: Crash.Sample } = {}
	local flying: { CarRecord } = {}
	for _, record in cars do
		if record.spec.air then
			if isIntact(record) then
				table.insert(flying, record)
			end
		elseif isIntact(record) then
			local root = record.chassis.root
			local v = root.AssemblyLinearVelocity
			samples[record] = { t = now, v = v, own = root.CFrame:VectorToObjectSpace(v) }
			table.insert(records, record)
		end
	end
	for _, record in flying do
		checkAir(record, now)
	end
	for _, record in records do
		local sample = samples[record]
		local history = record.history
		local hit = record.pendingHit
		local tires = Chassis.hold(record.spec, math.min(sample.v.Magnitude, record.spec.topSpeed))
		if hit == nil and now - record.lastHitAt > IMPACT_COOLDOWN and now - record.spawnedAt > SPAWN_GRACE then
			local before = Crash.before(history, sample, tires)
			if before then
				hit = {
					at = now,
					before = before,
					jolt = 0,
					change = 0,
					delta = Vector3.zero,
					cframe = record.chassis.root.CFrame,
					touched = false,
					against = nil,
				}
				record.pendingHit = hit
			end
		end
		if hit then
			local jolt = Crash.jolt(hit.before, sample, tires)
			if jolt > hit.jolt then
				hit.jolt, hit.change = jolt, Crash.change(hit.before, sample)
				hit.delta = sample.v - hit.before.v
				hit.cframe = record.chassis.root.CFrame
			end
			if not hit.touched then
				local speed = math.max(hit.before.v.Magnitude, sample.v.Magnitude)
				hit.touched, hit.against = touching(record, record.chassis.root.CFrame, -hit.delta, speed)
			end
			if now - hit.at >= Crash.SETTLE then
				if not hit.touched then
					hit.against = joltedWith(record, records, now)
					hit.touched = hit.against ~= nil
				end
				record.pendingHit = nil
				table.clear(history)
				if hit.touched then
					record.lastHitAt = now
					scoreHit(record, hit.against, hit.change, hit.delta, hit.cframe)
				end
			end
		end
		table.insert(history, sample)
		while #history > 1 and now - history[1].t > Crash.WINDOW do
			table.remove(history, 1)
		end
		record.lastVelocity = sample.v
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
		-- Dented counts as damaged too.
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
	for i = #vacant, 1, -1 do
		local place = vacant[i]
		if PlayerPositions.nearestDistance(place.pad.Position, viewers) > VACANT_FAR then
			table.remove(vacant, i)
			spawnLotCar(place.id, place.pad)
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
		local record = drivenBy(player)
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
			if record.chassis.root.Anchored then
				continue -- being moved by script (traffic going through a garage door)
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
