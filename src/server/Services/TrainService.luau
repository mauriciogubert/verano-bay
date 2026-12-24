--!strict
-- The South Shore freight job (Config/Robberies Train): the moving train, the ramp motorcycles and the helicopter
-- extraction.
--   Train: the model tagged HeistTrain runs round the island for ever, stopping at the stations of Config/Railway.
--     Each of its five cars is one welded, unanchored, server-owned body with a velocity drive that follows the
--     curve (Logic/TrackPath), so riders and vehicles are carried by physics and can walk from car to car.
--   Bikes: every BikePad keeps one Kaito Rush ready; a replacement comes once the last one has been ridden off.
--   Extraction: the "flare" step calls a helicopter. It holds station over the train with a ladder down. Robbers grab
--     the ladder; soon after the first one it leaves for the ExtractionPad, sets them down, and their Heat drops to 1.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Railway = require(ReplicatedStorage.Shared.Config.Railway)
local TrackPath = require(ReplicatedStorage.Shared.Logic.TrackPath)

local HeatService = require(script.Parent.HeatService)
local RobberyService = require(script.Parent.RobberyService)
local VehicleService = require(script.Parent.VehicleService)
local Notify = require(script.Parent.Parent.Util.Notify)

local GROUP = "Train"
local LOOK = 1 / 30 -- seconds ahead the drive looks for its heading
local PULL = 4 -- how fast (per second) a car is drawn back to its place
local LOST, LOST_TURN = 14, 0.6 -- studs and radians: a car this far out is put straight back

local HELI_SPEED = 135
local HOVER = 30 -- studs from the deck up to the skids
local HOLD_SECONDS = 50
local BOARD_SECONDS = 8 -- after the first one is on, for the rest of the crew
local LADDER_REACH = 16

local BIKE_RETURN = 12

local TrainService = {}

-- Train ------------------------------------------------------------------------------------------

type Car = {
	root: BasePart,
	at: number, -- studs along the track from the middle of the train
	seat: CFrame, -- the root in the car's own frame
	push: LinearVelocity,
	turn: AngularVelocity,
}

local train: Model? = nil
local cars: { Car } = {}
local trainS, trainV = 0, 0

-- The car's own frame has the front along +X; the track looks along -Z.
local FRONT = CFrame.Angles(0, math.pi / 2, 0)

local function placeOf(path: TrackPath.TrackPath, car: Car, s: number): CFrame
	return path:at(s + car.at) * FRONT * car.seat
end

-- The turn that takes one rotation to another, as an axis times an angle in radians.
local function turnBetween(from: CFrame, to: CFrame): Vector3
	local axis, angle = (to.Rotation * from.Rotation:Inverse()):ToAxisAngle()
	return axis * angle
end

local function driveOf(root: BasePart): (LinearVelocity, AngularVelocity)
	local at = Instance.new("Attachment")
	at.Name = "Drive"
	at.Parent = root
	-- Driven by velocity, not by position: tires and riders react to the deck's velocity, so it has to be the true one.
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = at
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	push.ForceLimitsEnabled = false
	push.VectorVelocity = Vector3.zero
	push.Parent = root
	local turn = Instance.new("AngularVelocity")
	turn.Attachment0 = at
	turn.RelativeTo = Enum.ActuatorRelativeTo.World
	turn.MaxTorque = math.huge
	turn.AngularVelocity = Vector3.zero
	turn.Parent = root
	return push, turn
end

-- One step of the whole train: every car gets the speed and turn that bring it to its place on the track.
local function moveCars(path: TrackPath.TrackPath, dt: number)
	for _, car in cars do
		local root = car.root
		local here, ahead = placeOf(path, car, trainS), placeOf(path, car, trainS + trainV * LOOK)
		local off = here.Position - root.Position
		local tilt = turnBetween(root.CFrame, here)
		if not (off.Magnitude < LOST and tilt.Magnitude < LOST_TURN) then -- also true when a number is not one
			root.CFrame = here
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			off, tilt = Vector3.zero, Vector3.zero
		end
		-- The travel itself plus a gentle pull back on to the track, so error never builds up.
		local pull = math.min(PULL, 0.5 / dt)
		car.push.VectorVelocity = (ahead.Position - here.Position) / LOOK + off * pull
		car.turn.AngularVelocity = turnBetween(here, ahead) / LOOK + tilt * pull
	end
end

local function startTrain()
	local model = CollectionService:GetTagged("HeistTrain")[1] :: Model?
	if model == nil then
		warn("[Train] no HeistTrain in the map")
		return
	end
	local path = TrackPath.main()
	-- Neighbouring cars overlap at the couplings; they must not push each other about.
	PhysicsService:RegisterCollisionGroup(GROUP)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	for _, def in Railway.CARS do
		local root = model:FindFirstChild("Root" .. def.name, true) :: BasePart?
		if root == nil then
			warn(`[Train] {def.name} has no root: run tools/studio/BuildRailway`)
			cars = {}
			return
		end
		local push, turn = driveOf(root)
		local seat = root:GetAttribute("Seat") :: CFrame
		table.insert(cars, { root = root, at = def.at, seat = seat, push = push, turn = turn })
	end
	train = model

	local stations: { number } = {}
	for _, at in Railway.STATIONS do
		table.insert(stations, (path:nearest(Vector3.new(at[1], 0, at[2]))))
	end
	trainS = stations[1] -- the builder leaves it standing there
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = GROUP
			d.Anchored = false
		end
	end
	for _, car in cars do
		car.root:SetNetworkOwner(nil)
	end

	local stop = if #stations > 1 then 2 else 1 -- the next station
	local waitUntil = os.clock() + 4
	RunService.PreSimulation:Connect(function(dt: number)
		dt = math.clamp(dt, 1 / 240, 0.05)
		local left = (stations[stop] - trainS) % path.length
		local travel = 0
		if os.clock() < waitUntil then
			trainV = 0
		elseif left < 0.5 then
			trainS = stations[stop]
			trainV = 0
			stop = stop % #stations + 1
			waitUntil = os.clock() + Railway.STOP_SECONDS
		else
			-- Accelerate away, and brake so that it stops right at the station.
			local limit = math.min(Railway.SPEED, math.sqrt(2 * Railway.ACCEL * left) + 0.6)
			trainV = math.min(limit, trainV + Railway.ACCEL * dt)
			travel = math.min(left, trainV * dt)
		end
		moveCars(path, dt)
		trainS = (trainS + travel) % path.length
	end)
end

-- Bikes ------------------------------------------------------------------------------------------

local function keepBike(pad: BasePart)
	local bike: Model? = nil
	local function put()
		bike = VehicleService:Spawn("KaitoRush", pad.CFrame * CFrame.new(0, pad.Size.Y / 2, 0))
	end
	put()
	task.spawn(function()
		while true do
			task.wait(BIKE_RETURN)
			local root = bike and bike.PrimaryPart
			if root == nil then
				put()
			elseif (root.Position - pad.Position).Magnitude > 40 then
				VehicleService:MarkStolen(bike :: Model) -- cleaned up once nobody rides or sees it
				put()
			elseif root.CFrame.UpVector.Y < 0.4 and (bike :: Model):GetAttribute("DriverUserId") == nil then
				VehicleService:Despawn(bike :: Model)
				put()
			end
		end
	end)
end

-- Extraction -------------------------------------------------------------------------------------

type Rider = { player: Player, character: Model, root: BasePart }
type Lift = {
	model: Model,
	body: BasePart,
	rung: BasePart,
	prompt: ProximityPrompt,
	pos: Vector3,
	look: Vector3,
	phase: string, -- "inbound" | "hold" | "leave" | "land" | "away"
	since: number,
	boardedAt: number?,
	riders: { Rider },
}

local lift: Lift? = nil

local function buildHelicopter(at: Vector3): (Model, BasePart, BasePart)
	local model = Instance.new("Model")
	model.Name = "ExtractionHelicopter"
	local function part(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(at) * offset
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Parent = model
		return p
	end
	local NAVY, DARK, GLASS = Color3.fromRGB(46, 58, 54), Color3.fromRGB(28, 30, 32), Color3.fromRGB(110, 150, 160)
	local body = part("Body", Vector3.new(8, 7, 16), CFrame.identity, NAVY)
	part("Nose", Vector3.new(7, 5, 6), CFrame.new(0, -0.6, -10), NAVY)
	part("Canopy", Vector3.new(7.2, 3.4, 6), CFrame.new(0, 1.6, -9), GLASS, Enum.Material.Glass).Transparency = 0.3
	part("EngineDeck", Vector3.new(5, 2.4, 10), CFrame.new(0, 4.4, 1), DARK)
	part("Boom", Vector3.new(2.2, 2.4, 20), CFrame.new(0, 1.6, 17), NAVY)
	part("Fin", Vector3.new(0.7, 7, 4), CFrame.new(0, 4.6, 26), NAVY)
	part("Stabiliser", Vector3.new(9, 0.4, 2.4), CFrame.new(0, 2, 22), DARK)
	part("DoorOpening", Vector3.new(8.2, 4.6, 5), CFrame.new(0, 0, 1), DARK)
	for _, side in { -1, 1 } do
		part("Skid", Vector3.new(0.5, 0.5, 17), CFrame.new(side * 4, -5.6, -1), DARK, Enum.Material.Metal)
		part("SkidLeg", Vector3.new(0.4, 2.6, 0.4), CFrame.new(side * 4, -4.4, -6), DARK, Enum.Material.Metal)
		part("SkidLeg", Vector3.new(0.4, 2.6, 0.4), CFrame.new(side * 4, -4.4, 4), DARK, Enum.Material.Metal)
		part(
			"LadderRail",
			Vector3.new(0.2, HOVER, 0.2),
			CFrame.new(5.4, -5 - HOVER / 2, 1 + side * 1),
			Color3.fromRGB(214, 160, 44)
		)
	end
	for k = 0, 9 do
		part("LadderRung", Vector3.new(0.2, 0.25, 2), CFrame.new(5.4, -7 - k * 3, 1), Color3.fromRGB(214, 160, 44))
	end
	local rung =
		part("GrabRung", Vector3.new(0.6, 0.6, 2.4), CFrame.new(5.4, -4 - HOVER + 3, 1), Color3.fromRGB(214, 160, 44))
	for k = 0, 1 do
		local blade =
			part("Rotor", Vector3.new(40, 0.3, 1.8), CFrame.new(0, 6.6, 0) * CFrame.Angles(0, k * math.pi / 2, 0), DARK)
		blade:SetAttribute("Spin", k)
	end
	part("RotorMast", Vector3.new(0.8, 1.6, 0.8), CFrame.new(0, 6, 0), DARK)
	part("TailRotor", Vector3.new(0.3, 7, 0.7), CFrame.new(1, 5, 26.5), DARK):SetAttribute("TailSpin", true)
	local lamp = Instance.new("SpotLight")
	lamp.Face, lamp.Angle, lamp.Range, lamp.Brightness = Enum.NormalId.Bottom, 46, 60, 5
	lamp.Parent = body
	model.PrimaryPart = body
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p:SetAttribute("Offset", body.CFrame:ToObjectSpace(p.CFrame))
		end
	end
	model.Parent = Workspace
	return model, body, rung
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Where rider `i` hangs: spaced up the ladder, facing it.
local function ladderSpot(l: Lift, i: number): CFrame
	return l.body.CFrame * CFrame.new(5.4 + 1.3, -4 - HOVER + 4 + (i - 1) * 5.5, 1) * CFrame.Angles(0, math.pi / 2, 0)
end

local function dropRider(r: Rider, to: CFrame?)
	if r.root.Parent then
		r.root.Anchored = false
		if to then
			r.character:PivotTo(to)
		end
		r.root.AssemblyLinearVelocity = Vector3.zero
	end
	if r.player.Parent == Players then
		r.player:SetAttribute("Extracting", false)
	end
end

local function board(l: Lift, player: Player)
	local root = rootOf(player)
	if root == nil or l.phase ~= "hold" or (root.Position - l.rung.Position).Magnitude > LADDER_REACH + 4 then
		return
	end
	if player:GetAttribute("Police") == true or player:GetAttribute("Downed") == true or #l.riders >= 5 then
		return
	end
	for _, r in l.riders do
		if r.player == player then
			return
		end
	end
	root.Anchored = true
	player:SetAttribute("Extracting", true)
	table.insert(l.riders, { player = player, character = player.Character :: Model, root = root })
	l.boardedAt = l.boardedAt or os.clock()
	Notify.send(player, "You're on. Hold tight!", "good")
end

local function callHelicopter()
	if lift or train == nil then
		return
	end
	local start = train:GetPivot().Position + Vector3.new(-120, 150, 520)
	local model, body, rung = buildHelicopter(start)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.ActionText = "Grab ladder"
	prompt.ObjectText = "Helicopter"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = LADDER_REACH
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = rung
	local l: Lift = {
		model = model,
		body = body,
		rung = rung,
		prompt = prompt,
		pos = start,
		look = Vector3.new(1, 0, 0),
		phase = "inbound",
		since = os.clock(),
		boardedAt = nil,
		riders = {},
	}
	lift = l
	prompt.Triggered:Connect(function(player: Player)
		board(l, player)
	end)
end

local function moveTowards(l: Lift, goal: Vector3, speed: number, dt: number): number
	local delta = goal - l.pos
	local dist = delta.Magnitude
	if dist > 0.01 then
		l.pos += delta.Unit * math.min(dist, speed * dt)
		local flat = Vector3.new(delta.X, 0, delta.Z)
		if flat.Magnitude > 6 then
			l.look = l.look:Lerp(flat.Unit, math.min(1, dt * 1.8))
		end
	end
	return math.max(0, dist - speed * dt)
end

local function setPhase(l: Lift, phase: string)
	l.phase = phase
	l.since = os.clock()
	l.prompt.Enabled = phase == "hold"
end

local function stepHelicopter(dt: number)
	local l = lift
	if l == nil then
		return
	end
	local now = os.clock()
	local pad = CollectionService:GetTagged("ExtractionPad")[1] :: BasePart?
	if l.phase == "inbound" or l.phase == "hold" then
		local deck = train and train:FindFirstChild("PickupDeck", true) :: BasePart?
		if deck == nil then
			setPhase(l, "away")
			return
		end
		-- The ladder hangs on the helicopter's right, so it flies to the left of the deck.
		local goal = deck.Position + Vector3.new(0, HOVER + 6, 0)
		if l.phase == "inbound" then
			if moveTowards(l, goal, HELI_SPEED + Railway.SPEED, dt) < 2 then
				setPhase(l, "hold")
			end
		else
			l.pos = goal
			local way = deck.CFrame.RightVector * Vector3.new(1, 0, 1) -- the car's front, on a bend as well
			l.look = l.look:Lerp(way.Unit, math.min(1, dt * 1.5))
			local full = l.boardedAt ~= nil and now - l.boardedAt > BOARD_SECONDS
			if full or now - l.since > HOLD_SECONDS then
				setPhase(l, if #l.riders > 0 and pad then "leave" else "away")
			end
		end
	elseif l.phase == "leave" and pad then
		-- Climb over the towers, cross, then come down.
		local high = pad.Position.Y + 470
		local flat = Vector3.new(pad.Position.X - l.pos.X, 0, pad.Position.Z - l.pos.Z).Magnitude
		local goal = if flat > 500 and l.pos.Y < high - 5
			then Vector3.new(l.pos.X + (pad.Position.X - l.pos.X) * 0.02, high, l.pos.Z - 30)
			else Vector3.new(
				pad.Position.X,
				if flat > 260 then high else pad.Position.Y + HOVER + 6,
				pad.Position.Z
			)
		if moveTowards(l, goal, HELI_SPEED, dt) < 1 and flat < 5 then
			setPhase(l, "land")
		end
	elseif l.phase == "land" and pad then
		for i, r in l.riders do
			if r.player.Parent == Players then
				dropRider(r, pad.CFrame * CFrame.new((i - 1) * 4 - 6, 3.5, 6))
				if HeatService:GetHeat(r.player) > 1 then
					HeatService:SetHeat(r.player, 1)
				end
				Notify.send(r.player, "Clean getaway. Bank it at a safehouse.", "good")
				print(`[Train] {r.player.Name} extracted`)
			end
		end
		l.riders = {}
		setPhase(l, "away")
	else
		moveTowards(l, l.pos + Vector3.new(-60, 40, 60), HELI_SPEED, dt)
		if now - l.since > 8 then
			l.model:Destroy()
			lift = nil
			return
		end
	end

	local cf = CFrame.lookAt(l.pos, l.pos + l.look)
	for _, p in l.model:GetChildren() do
		if p:IsA("BasePart") then
			local offset = p:GetAttribute("Offset") :: CFrame
			if p:GetAttribute("Spin") ~= nil then
				offset *= CFrame.Angles(0, now * 24, 0)
			elseif p:GetAttribute("TailSpin") then
				offset *= CFrame.Angles(now * 30, 0, 0)
			end
			p.CFrame = cf * offset
		end
	end
	for i = #l.riders, 1, -1 do
		local r = l.riders[i]
		local humanoid = r.character:FindFirstChildOfClass("Humanoid")
		if r.player.Parent ~= Players or r.root.Parent == nil or humanoid == nil or humanoid.Health <= 0 then
			dropRider(r, nil)
			table.remove(l.riders, i)
		else
			r.root.CFrame = ladderSpot(l, i)
		end
	end
end

-- Debug and tests.
function TrainService:GetStatus(): { [string]: any }
	local path = TrackPath.main()
	local worst = 0
	for _, car in cars do
		worst = math.max(worst, (placeOf(path, car, trainS).Position - car.root.Position).Magnitude)
	end
	local first = cars[1]
	return {
		s = trainS,
		length = path.length,
		speed = trainV,
		cars = #cars,
		worstError = worst, -- studs the car furthest from its place is off
		position = if train then train:GetPivot().Position else nil,
		velocity = if first then first.root.AssemblyLinearVelocity else nil,
		helicopter = if lift then lift.phase else "none",
	}
end

-- Debug: a player grabs the ladder, with every check a real press gets.
function TrainService:DebugBoard(player: Player): boolean
	if lift then
		board(lift, player)
	end
	return player:GetAttribute("Extracting") == true
end

function TrainService:Start()
	startTrain()
	for _, pad in CollectionService:GetTagged("BikePad") do
		keepBike(pad :: BasePart)
	end
	RobberyService:OnStep(function(_model: Model, kind: string)
		if kind == "flare" then
			callHelicopter()
		end
	end)
	RunService.Heartbeat:Connect(stepHelicopter)
end

return TrainService
