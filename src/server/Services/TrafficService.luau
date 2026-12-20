--!strict
-- TrafficService (GAME_PROMPT 7.2): the road graph, traffic lights, and both traffic
-- tiers with promotion and demotion between them.
--
-- Every traffic car is an agent with a route of graph edges and a progress along the
-- first one. One driver brain serves both tiers, at 10 Hz:
--   * IDM car following. The car ahead is found from agents of either tier on the
--     same or next route edges; physical cars also blockcast ahead for players,
--     pedestrians and anything else in the lane.
--   * Stop for red, and for yellow when it can stop comfortably; left turns yield to
--     oncoming traffic; never enter the box without room on the exit lane.
--   * Slow for turns, pick a random allowed link at each node.
-- Logical cars are integrated as data. Physical cars are real chassis cars
-- (VehicleService) whose AI turns the brain's target speed into pedals and steers
-- toward the point 1.5 s ahead on the route.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Traffic = require(Shared.Config.Traffic)
local Vehicles = require(Shared.Config.Vehicles)
local TrafficLogic = require(Shared.Logic.TrafficLogic)
local VehicleMath = require(Shared.Logic.VehicleMath)
local RoadGraph = require(Shared.Traffic.RoadGraph)
local Chassis = require(Shared.Vehicles.Chassis)
local Net = require(Shared.Net.Net)
local HeatService = require(script.Parent.HeatService)
local VehicleService = require(script.Parent.VehicleService)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)
local PoliceEvents = require(script.Parent.Parent.Util.PoliceEvents)

type Edge = RoadGraph.Edge

export type Agent = {
	id: number,
	tier: string, -- "logical" | "physical"
	specId: string,
	spec: Vehicles.VehicleSpec,
	color: Color3,
	route: { Edge },
	progress: number,
	speed: number,
	accel: number,
	targetSpeed: number,
	model: Model?,
	chassis: Chassis.Chassis?,
	waiting: boolean, -- stopped for a light or a yield, or queued behind a car that is
	committed: boolean, -- decided to go through the light ahead
	blockedByRay: boolean,
	stoppedFor: number,
	blockedFor: number,
	honkedAt: number,
	panicUntil: number,
	pullOverUntil: number,
	farSince: number?,
	carjacking: boolean, -- held still (a pull-out, a gunpoint bail-out, a shot driver braking)
	driver: Model?, -- the seated NpcRig driver (physical tier only)
	threatened: boolean, -- already held up at gunpoint: one try per car
	ramTarget: Player?, -- steering at this player at full throttle until ramUntil
	ramUntil: number,
	ignorePlayer: Player?, -- after ramming: never brakes for that player again
	dead: boolean, -- the driver was shot: the car brakes, then is released as abandoned
	deadAt: number,
}

type StopInfo = { intersection: string, axis: string, heading: Vector3 }
type IntersectionState = {
	id: string,
	offset: number,
	phase: string,
	timeLeft: number,
	center: Vector3,
	model: Instance?,
	stops: { number },
}

local TURN_SPEED = 16 -- studs/s through a left or right turn
local STOP_MARGIN = 1.5 -- the nose stops this far before the line
local CAST_HEIGHT = 1.5
local SKIN = {
	Color3.fromRGB(255, 220, 185),
	Color3.fromRGB(225, 175, 130),
	Color3.fromRGB(170, 120, 80),
	Color3.fromRGB(110, 75, 50),
}
local PANTS = {
	Color3.fromRGB(40, 50, 80),
	Color3.fromRGB(35, 35, 40),
	Color3.fromRGB(80, 70, 60),
	Color3.fromRGB(60, 60, 70),
}
-- Gunpoint carjacking (a driver held up with a gun out).
local THREATEN_RANGE = 32 -- studs, player head to driver head
local THREATEN_MAX_SPEED = 30 -- studs/s: a faster car can't be held up
local RAM_CHANCE = 0.3 -- otherwise the driver bails out
local RAM_SECONDS = 2.5
local BAIL_DELAY = 0.6 -- the car brakes this long before the driver gets out
local SHOT_BRAKE_SECONDS = 5 -- a shot driver's car is released at a standstill, or after this

local TrafficService = {}

local graph: RoadGraph.Graph? = nil
local agents: { [number]: Agent } = {}
local occupancy: { [number]: { Agent } } = {}
local stopInfo: { [number]: StopInfo } = {}
local turnKind: { [number]: string } = {} -- edges inside an intersection box: "S", "L" or "R"
local stopChains: { [number]: { { edges: { Edge }, kind: string } } } = {} -- per stop node
local intersections: { [string]: IntersectionState } = {}
local spawnEdges: { Edge } = {}
local nextId = 0
local physicalCap = Traffic.physicalCap
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include
local castFilterDirty = false -- set by events; the Heartbeat rebuilds the Include list
local rng = Random.new()
local stats = { promotions = 0, demotions = 0, stuckDespawns = 0, spawned = 0, despawned = 0, carjacks = 0, fled = 0 }

-- Geometry ---------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rightOf(dir: Vector3): Vector3
	return Vector3.new(-dir.Z, 0, dir.X)
end

local function positionOf(a: Agent): Vector3
	if a.model and a.model.PrimaryPart then
		return (a.model.PrimaryPart :: BasePart).Position
	end
	return RoadGraph.pointOnEdge(a.route[1], a.progress)
end

local function isTurn(edge: Edge): boolean
	return turnKind[edge.index] ~= nil
end

-- Graph setup --------------------------------------------------------------------------

local function analyzeGraph(g: RoadGraph.Graph)
	for _, id in g.ids do
		local node = g.nodes[id]
		if node.approach then
			local heading = Vector3.new(0, 0, -1)
			for _, e in g.into[id] do
				heading = flat(e.dir).Unit
				if math.abs(heading.X) > 0.999 or math.abs(heading.Z) > 0.999 then
					break -- prefer the straight lane edge over a lane change
				end
			end
			stopInfo[id] = { intersection = node.intersection, axis = node.approach, heading = heading }
			local state = intersections[node.intersection]
			if state == nil then
				state = {
					id = node.intersection,
					offset = 0,
					phase = "AR",
					timeLeft = 0,
					center = Vector3.zero,
					model = nil,
					stops = {},
				}
				intersections[node.intersection] = state
			end
			table.insert(state.stops, id)
		end
	end
	for _, state in intersections do
		local sum = Vector3.zero
		for _, id in state.stops do
			sum += g.nodes[id].pos
		end
		state.center = sum / #state.stops
	end
	-- Each way through a box: stop node -> (right turns: two short arc edges) -> the
	-- entry node of the next lane. Arc nodes have one short way out; entries a long one.
	for stopId, info in stopInfo do
		local chains = {}
		for _, first in g.out[stopId] do
			local edges = { first }
			local node = first.to
			while #g.out[node] == 1 and g.out[node][1].length < 40 and #edges < 6 do
				table.insert(edges, g.out[node][1])
				node = g.out[node][1].to
			end
			local out = g.out[node][1]
			local outDir = if out then flat(out.dir).Unit else info.heading
			local side = outDir:Dot(rightOf(info.heading))
			local kind = if side > 0.5 then "R" elseif side < -0.5 then "L" else "S"
			for _, e in edges do
				turnKind[e.index] = kind
			end
			table.insert(chains, { edges = edges, kind = kind })
		end
		stopChains[stopId] = chains
	end
	for _, edge in g.edges do
		if turnKind[edge.index] == nil and (math.abs(edge.dir.X) > 0.999 or math.abs(edge.dir.Z) > 0.999) then
			table.insert(spawnEdges, edge) -- straight lane edges only
		end
	end
	local folder = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Intersections")
	for id, state in intersections do
		local model = folder and folder:FindFirstChild(id)
		state.model = model
		local offset = model and model:GetAttribute("Offset")
		state.offset = if type(offset) == "number" then offset else 0
	end
end

local function updateLights()
	local t = Workspace:GetServerTimeNow()
	for _, state in intersections do
		local phase, left = TrafficLogic.phaseAt(t, state.offset)
		state.timeLeft = left
		if phase ~= state.phase then
			state.phase = phase
			if state.model then
				state.model:SetAttribute("Phase", phase)
			end
		end
	end
end

-- Routes ---------------------------------------------------------------------------------

local function extendRoute(a: Agent)
	local g = graph :: RoadGraph.Graph
	while #a.route < 5 do
		local last = a.route[#a.route]
		local options = g.out[last.to]
		if #options == 0 then
			break
		end
		local pick: Edge
		if stopInfo[last.to] then
			pick = options[rng:NextInteger(1, #options)]
		else
			-- Mostly keep the lane; sometimes take the lane change.
			local straight, change = options[1], nil :: Edge?
			for _, e in options do
				if e.dir:Dot(last.dir) > straight.dir:Dot(last.dir) then
					straight = e
				end
			end
			for _, e in options do
				if e ~= straight then
					change = e
				end
			end
			pick = if change and rng:NextNumber() < Traffic.laneChangeChance then change else straight
		end
		table.insert(a.route, pick)
	end
end

local function popEdge(a: Agent)
	local passed = table.remove(a.route, 1) :: Edge
	if isTurn(passed) then
		a.committed = false
	end
	extendRoute(a)
end

-- Point `ahead` studs along the route from the agent's progress.
local function pointAhead(a: Agent, ahead: number): (Vector3, Edge)
	local p = a.progress + ahead
	for _, e in a.route do
		if p <= e.length then
			return RoadGraph.pointOnEdge(e, p), e
		end
		p -= e.length
	end
	local last = a.route[#a.route]
	return last.b, last
end

-- Agents ---------------------------------------------------------------------------------

local function allocId(): number
	for _ = 1, 65535 do
		nextId = nextId % 65535 + 1
		if agents[nextId] == nil then
			return nextId
		end
	end
	error("[Traffic] out of agent ids")
end

local function newAgent(edge: Edge, progress: number, speed: number): Agent
	local id = allocId()
	local specId, colorIndex = TrafficLogic.lookFor(id)
	local spec = Vehicles[specId]
	local a: Agent = {
		id = id,
		tier = "logical",
		specId = specId,
		spec = spec,
		color = if colorIndex == 0 then spec.color else Traffic.colors[colorIndex],
		route = { edge },
		progress = progress,
		speed = speed,
		accel = 0,
		targetSpeed = speed,
		model = nil,
		chassis = nil,
		waiting = false,
		committed = false,
		blockedByRay = false,
		stoppedFor = 0,
		blockedFor = 0,
		honkedAt = 0,
		panicUntil = 0,
		pullOverUntil = 0,
		farSince = nil,
		carjacking = false,
		driver = nil,
		threatened = false,
		ramTarget = nil,
		ramUntil = 0,
		ignorePlayer = nil,
		dead = false,
		deadAt = 0,
	}
	extendRoute(a)
	agents[id] = a
	stats.spawned += 1
	return a
end

local function removeAgent(a: Agent, despawnModel: boolean)
	agents[a.id] = nil
	if despawnModel and a.model then
		VehicleService:Despawn(a.model)
	end
	a.model = nil
	a.chassis = nil
end

local function counts(): (number, number)
	local logical, physical = 0, 0
	for _, a in agents do
		if a.tier == "physical" then
			physical += 1
		else
			logical += 1
		end
	end
	return logical, physical
end

local function rebuildOccupancy()
	table.clear(occupancy)
	for _, a in agents do
		local index = a.route[1].index
		local list = occupancy[index]
		if list == nil then
			list = {}
			occupancy[index] = list
		end
		table.insert(list, a)
	end
	for _, list in occupancy do
		table.sort(list, function(x, y)
			return x.progress < y.progress
		end)
	end
end

-- The brain ------------------------------------------------------------------------------

-- Nearest agent ahead along the route: bumper gap, its speed, and the agent.
local function leaderAhead(a: Agent): (number, number, Agent?)
	local travelled = 0
	for k = 1, math.min(#a.route, 3) do
		local e = a.route[k]
		local list = occupancy[e.index]
		if list then
			for _, b in list do
				if b ~= a and (k > 1 or b.progress > a.progress) then
					local along = if k == 1 then b.progress - a.progress else travelled + b.progress
					return along - (a.spec.size.Z + b.spec.size.Z) / 2, b.speed, b
				end
			end
		end
		travelled += if k == 1 then e.length - a.progress else e.length
		if travelled > 150 then
			break
		end
	end
	return math.huge, 0, nil
end

-- Is anything coming the other way into this intersection (for a left turn)?
local function oncoming(info: StopInfo, _a: Agent): boolean
	local g = graph :: RoadGraph.Graph
	local state = intersections[info.intersection]
	for _, stopId in state.stops do
		local other = stopInfo[stopId]
		if other.heading:Dot(info.heading) > -0.9 then
			continue
		end
		for _, e in g.into[stopId] do
			for _, b in occupancy[e.index] or {} do
				if e.length - b.progress < Traffic.leftTurnClearance and b.speed > 1 then
					return true
				end
			end
		end
		for _, chain in stopChains[stopId] do
			if chain.kind ~= "L" then
				for _, e in chain.edges do
					if occupancy[e.index] and #occupancy[e.index] > 0 then
						return true -- someone from the other side is in the box
					end
				end
			end
		end
	end
	-- Player cars coming the other way.
	for _, model in VehicleService:GetCars() do
		if model:GetAttribute("DriverUserId") == nil or model.PrimaryPart == nil then
			continue
		end
		local root = model.PrimaryPart :: BasePart
		local rel = flat(root.Position - state.center)
		if
			rel.Magnitude < Traffic.leftTurnClearance + 20
			and rel:Dot(info.heading) > 0
			and root.AssemblyLinearVelocity:Dot(-info.heading) > 5
		then
			return true
		end
	end
	return false
end

-- Gap to the stop line ahead if the car must stop there, else nil.
local function stopLineGap(a: Agent, now: number): number?
	local travelled = 0
	local half = a.spec.size.Z / 2
	for k = 1, math.min(#a.route, 3) do
		local e = a.route[k]
		travelled += if k == 1 then e.length - a.progress else e.length
		if travelled > 160 then
			return nil
		end
		local info = stopInfo[e.to]
		if info == nil then
			continue
		end
		local gap = travelled - half - STOP_MARGIN
		if a.panicUntil > now then
			return nil
		end
		if a.committed then
			return nil
		end
		local state = intersections[info.intersection]
		local signal = TrafficLogic.signalFor(state.phase, info.axis)
		if TrafficLogic.shouldStop(signal, gap, a.speed, Traffic.idm.decel) then
			return gap
		end
		local turn = a.route[k + 1]
		if turn and turnKind[turn.index] == "L" and oncoming(info, a) then
			return gap
		end
		-- Don't block the box: the exit lane needs room for this car.
		local exit: Edge? = nil
		for m = k + 1, #a.route do
			if not isTurn(a.route[m]) then
				exit = a.route[m]
				break
			end
		end
		if exit then
			for _, b in occupancy[exit.index] or {} do
				if b ~= a and b.progress < a.spec.size.Z + Traffic.idm.minGap + 4 and b.speed < 3 then
					return gap
				end
			end
		end
		if signal ~= "G" or gap < 30 then
			a.committed = true -- going through: don't change our mind on the line
		end
		return nil
	end
	return nil
end

-- Physical cars also look ahead for anything in the lane.
local function castAhead(a: Agent): (number, number)
	local model = a.model
	local root = model and model.PrimaryPart
	if root == nil then
		return math.huge, 0
	end
	local spec = a.spec
	local cf = root.CFrame
	local length = math.max(15, a.speed * 2.5)
	-- Cast from the nose toward where the car is steering, so a turning car sees the
	-- crosswalk it is turning into.
	local nose = cf * CFrame.new(0, CAST_HEIGHT - 0.8, -(spec.size.Z / 2 + 1.5))
	local target = pointAhead(a, math.max(Traffic.minLookahead, a.speed * Traffic.lookaheadSeconds) + spec.size.Z / 2)
	local toward = flat(target - nose.Position)
	local dir = if toward.Magnitude > 1 and toward.Unit:Dot(flat(cf.LookVector).Unit) > 0.3
		then toward.Unit
		else flat(cf.LookVector).Unit
	local origin = CFrame.lookAt(nose.Position, nose.Position + dir)
	local hit = Workspace:Blockcast(origin, Vector3.new(spec.size.X * 0.85, 3, 1), dir * length, castParams)
	if hit == nil or hit.Instance:IsDescendantOf(model :: Model) then
		return math.huge, 0
	end
	local ignored = a.ignorePlayer and a.ignorePlayer.Character
	if ignored and hit.Instance:IsDescendantOf(ignored) then
		return math.huge, 0
	end
	local otherSpeed = hit.Instance.AssemblyLinearVelocity:Dot(dir)
	return hit.Distance + 0.5, math.max(otherSpeed, 0)
end

local function desiredSpeed(a: Agent, now: number): number
	local g = graph :: RoadGraph.Graph
	local limit = g.nodes[a.route[1].to].speedLimit
	if a.panicUntil > now then
		return limit * Traffic.panicBoost
	end
	if a.pullOverUntil > now then
		return 4
	end
	local v0 = limit
	local travelled = 0
	for k = 1, math.min(#a.route, 4) do
		local e = a.route[k]
		local kind = turnKind[e.index]
		if kind == "L" or kind == "R" then
			v0 = math.min(v0, math.sqrt(TURN_SPEED * TURN_SPEED + 2 * Traffic.idm.decel * 0.6 * travelled))
			break
		end
		travelled += if k == 1 then e.length - a.progress else e.length
		if travelled > 120 then
			break
		end
	end
	return v0
end

local function think(a: Agent, now: number)
	local gap, dv = math.huge, 0
	local why: any = nil
	local lg, lspeed, leader = leaderAhead(a)
	if lg < gap then
		gap, dv, why = lg, a.speed - lspeed, leader
	end
	local sg = stopLineGap(a, now)
	if sg and sg < gap then
		gap, dv, why = sg, a.speed, "stop"
	end
	if a.tier == "physical" then
		local rg, rspeed = castAhead(a)
		if rg < gap then
			gap, dv, why = rg, a.speed - rspeed, "ray"
		end
	end
	local accel = TrafficLogic.idmAccel(a.speed, desiredSpeed(a, now), gap, dv, Traffic.idm)
	a.accel = math.clamp(accel, -40, Traffic.idm.accel)
	a.waiting = why == "stop" or (type(why) == "table" and (why :: Agent).waiting)
	a.blockedByRay = why == "ray"
end

-- Physical driving ------------------------------------------------------------------------

-- Keep the agent's route progress in step with where the real car is.
local function trackProgress(a: Agent, pos: Vector3, look: Vector3)
	local g = graph :: RoadGraph.Graph
	local flatPos = flat(pos)
	for _ = 1, 4 do
		local e = a.route[1]
		local t = (flatPos - flat(e.a)):Dot(flat(e.dir).Unit)
		if t < e.length then
			a.progress = math.max(t, 0)
			break
		end
		popEdge(a)
	end
	local e = a.route[1]
	local onLine = RoadGraph.pointOnEdge(e, a.progress)
	if (flat(onLine) - flatPos).Magnitude > 16 then
		-- Knocked off its route (a crash, a shove): find the lane it's on now.
		local heading = flat(look).Unit
		local edge, progress = RoadGraph.nearestEdge(g, pos, function(candidate: Edge): boolean
			return turnKind[candidate.index] == nil and flat(candidate.dir).Unit:Dot(heading) > 0.5
		end)
		if edge then
			a.route = { edge }
			a.progress = progress
			a.committed = false
			extendRoute(a)
		end
	end
end

local HOLD: Chassis.Input = { throttle = 0, steer = 0, handbrake = true }

local function aiFor(a: Agent): VehicleService.AIInput
	return function(_car: Model, chassis: Chassis.Chassis): Chassis.Input
		if a.carjacking or agents[a.id] ~= a then
			return HOLD
		end
		local root = chassis.root
		local cf = root.CFrame
		trackProgress(a, root.Position, cf.LookVector)
		local v = chassis.forwardSpeed

		-- A held-up driver who chose to run you down steers at you at full throttle for
		-- RAM_SECONDS; after that the car drives on at panic speed for panicSeconds and
		-- never brakes for that player again.
		local ramRoot: BasePart? = nil
		local rammed = a.ramTarget
		if rammed then
			if os.clock() < a.ramUntil then
				local character = rammed.Character
				ramRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			else
				a.ramTarget = nil
				a.ignorePlayer = rammed
				a.panicUntil = math.max(a.panicUntil, os.clock() + Traffic.panicSeconds)
			end
		end

		-- Steering: pure pursuit on a point 1.5 s ahead (or at the player when ramming).
		local target: Vector3
		if ramRoot then
			target = ramRoot.Position
		else
			local lookahead = math.max(Traffic.minLookahead, v * Traffic.lookaheadSeconds)
			local ahead, edge = pointAhead(a, lookahead)
			target = ahead
			if a.pullOverUntil > os.clock() then
				target += rightOf(flat(edge.dir).Unit) * 7
			end
		end
		local localTarget = cf:PointToObjectSpace(Vector3.new(target.X, root.Position.Y, target.Z))
		local distance = math.max(flat(localTarget).Magnitude, 1)
		local alpha = math.atan2(localTarget.X, -localTarget.Z)
		local wheelAngle = math.deg(math.atan(2 * a.spec.wheelbase * math.sin(alpha) / distance))
		local fullLock = VehicleMath.steerAngle(1, v, a.spec.maxSteer, a.spec.topSpeed)
		local steer = math.clamp(wheelAngle / math.max(fullLock, 1), -1, 1)

		-- Pedals: chase the brain's target speed; never hold the brake at a standstill
		-- (that would engage reverse); the idle hold keeps a stopped car still.
		local want = a.targetSpeed
		local throttle: number
		if ramRoot then
			throttle = 1
		elseif want < 0.5 and v < 2 then
			throttle = 0
		else
			throttle = math.clamp((want - v) * 0.25, -1, 1)
			if throttle < 0 and v < 1.5 then
				throttle = 0
			end
		end
		return { throttle = throttle, steer = steer, handbrake = false }
	end
end

-- Carjacking (7.3) ----------------------------------------------------------------------

local function pedestrians(): any
	local module = script.Parent:FindFirstChild("PedestrianService")
	return if module then (require :: any)(module) else nil
end

local function doorPosition(model: Model): Vector3
	local root = model.PrimaryPart :: BasePart
	local door = root:FindFirstChild("Door") :: Attachment?
	return if door then door.WorldPosition else root.Position
end

-- Hand a traffic car over to the world: no AI, a normal "Drive" prompt, no NPC
-- driver (unless keepDriver: a shot driver stays slumped at the wheel), and the
-- stolen-car despawn rule.
local function releaseCar(a: Agent, model: Model, keepDriver: boolean?)
	removeAgent(a, false)
	model:SetAttribute("TrafficId", nil)
	castFilterDirty = true -- no longer traffic: the look-ahead must see this car
	VehicleService:SetAI(model, nil)
	VehicleService:SetPrompt(model, nil)
	VehicleService:MarkStolen(model)
	if keepDriver ~= true then
		local driver = model:FindFirstChild("NpcDriver")
		if driver then
			driver:Destroy()
		end
		a.driver = nil
	end
end

local function carjackChecks(a: Agent, player: Player): (boolean, string?)
	local model = a.model
	local root = model and model.PrimaryPart
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if model == nil or root == nil or agents[a.id] ~= a then
		return false, "car gone"
	end
	if humanoid == nil or hrp == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return false, "player can't"
	end
	if root.AssemblyLinearVelocity.Magnitude >= Traffic.carjack.maxSpeed then
		return false, "car too fast"
	end
	if (hrp.Position - doorPosition(model)).Magnitude > Traffic.carjack.distance + 2 then
		return false, "too far"
	end
	return true, nil
end

local function carjack(a: Agent, player: Player)
	if a.carjacking or a.tier ~= "physical" then
		return
	end
	local ok, why = carjackChecks(a, player)
	if not ok then
		print(`[Traffic] carjack by {player.Name} refused: {why}`)
		return
	end
	local model = a.model :: Model
	a.carjacking = true
	VehicleService:SetPromptEnabled(model, false)
	-- The pull-out takes 1.2 s; then check again.
	task.delay(Traffic.carjack.pullOutSeconds, function()
		local stillOk, reason = carjackChecks(a, player)
		if not stillOk then
			print(`[Traffic] carjack by {player.Name} failed: {reason}`)
			if agents[a.id] == a then
				a.carjacking = false
			end
			return
		end
		local door = doorPosition(model)
		local hrp = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
		releaseCar(a, model)
		VehicleService:Sit(model, player)
		stats.carjacks += 1
		print(`[Traffic] {player.Name} carjacked {a.specId} #{a.id}`)
		local peds = pedestrians()
		if peds then
			peds:SpawnFleeing(door + Vector3.new(0, 2, 0), hrp.Position)
			peds:ReportCrime(player, "Carjack", (model.PrimaryPart :: BasePart).Position)
		end
	end)
end

-- Gunpoint carjacking and shot drivers -----------------------------------------------------

local function armed(character: Model): boolean
	local tool = character:FindFirstChildOfClass("Tool")
	local id = if tool then tool:GetAttribute("WeaponId") else nil
	return type(id) == "string" and id ~= "STUN"
end

local function destroyThreatenPrompt(rig: Model?)
	local head = rig and rig:FindFirstChild("Head")
	local prompt = head and head:FindFirstChild("ThreatenPrompt")
	if prompt then
		prompt:Destroy()
	end
end

-- Everything the server checks before it believes a "Threaten" press.
local function threatenChecks(a: Agent, player: Player): (boolean, string?)
	local model = a.model
	local root = model and model.PrimaryPart
	local rig = a.driver
	local rigHuman = rig and rig:FindFirstChildOfClass("Humanoid")
	local rigHead = rig and rig:FindFirstChild("Head") :: BasePart?
	if model == nil or root == nil or agents[a.id] ~= a or a.tier ~= "physical" then
		return false, "car gone"
	end
	if rig == nil or rigHuman == nil or rigHead == nil or rigHuman.Health <= 0 or rig.Parent ~= model then
		return false, "no driver"
	end
	if a.threatened or a.carjacking or a.dead then
		return false, "already held up"
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if character == nil or humanoid == nil or head == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return false, "player can't"
	end
	if
		player:GetAttribute("Downed") == true
		or player:GetAttribute("Jailed") == true
		or player:GetAttribute("Police") == true
	then
		return false, "player can't"
	end
	if not armed(character) then
		return false, "no gun"
	end
	if (head.Position - rigHead.Position).Magnitude > THREATEN_RANGE then
		return false, "too far"
	end
	if root.AssemblyLinearVelocity.Magnitude >= THREATEN_MAX_SPEED then
		return false, "car too fast"
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, model }
	if Workspace:Raycast(head.Position, rigHead.Position - head.Position, params) ~= nil then
		return false, "no line of sight"
	end
	return true, nil
end

-- A held-up driver: 30% put their foot down and aim for you, 70% brake and bail out,
-- which leaves the car open for the normal "Drive" prompt.
local function threaten(a: Agent, player: Player)
	local ok, why = threatenChecks(a, player)
	if not ok then
		print(`[Traffic] threaten by {player.Name} refused: {why}`)
		return
	end
	local model = a.model :: Model
	local root = model.PrimaryPart :: BasePart
	a.threatened = true
	destroyThreatenPrompt(a.driver)
	HeatService:Crime(player, "Carjack", root.Position)
	if rng:NextNumber() < RAM_CHANCE then
		a.ramTarget = player
		a.ramUntil = os.clock() + RAM_SECONDS
		print(`[Traffic] driver of {a.specId} #{a.id} is ramming {player.Name}`)
		return
	end
	a.carjacking = true -- the car holds still while the driver gets out
	task.delay(BAIL_DELAY, function()
		if agents[a.id] ~= a or a.dead or model.Parent == nil or model.PrimaryPart == nil then
			return
		end
		local door = doorPosition(model)
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local threat = if hrp then hrp.Position else root.Position
		releaseCar(a, model)
		stats.fled += 1
		print(`[Traffic] driver of {a.specId} #{a.id} bailed out on {player.Name}`)
		local peds = pedestrians()
		if peds then
			peds:SpawnFleeing(door + Vector3.new(0, 2, 0), threat)
			peds:ReportCrime(player, "Carjack", root.Position)
		end
	end)
end

local function addThreatenPrompt(a: Agent, rig: Model)
	local head = rig:FindFirstChild("Head")
	if head == nil then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ThreatenPrompt"
	prompt.ActionText = "Threaten"
	prompt.ObjectText = "Driver"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 30
	prompt.RequiresLineOfSight = false -- CarjackController gates it on the aim ray
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Enabled = true
	prompt.Parent = head
	CollectionService:AddTag(prompt, "ThreatenPrompt")
	prompt.Triggered:Connect(function(player: Player)
		threaten(a, player)
	end)
end

-- When a player gets into a car with a slumped driver, the driver is pulled out at the
-- door and falls.
local function watchPickup(model: Model, rig: Model)
	local seat = model:FindFirstChild("DriverSeat") :: Seat?
	if seat == nil then
		return
	end
	local conn: RBXScriptConnection? = nil
	conn = seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = seat.Occupant
		if occupant == nil or Players:GetPlayerFromCharacter(occupant.Parent) == nil then
			return
		end
		if conn then
			conn:Disconnect()
		end
		local root = model.PrimaryPart
		if root and rig.Parent == model then
			local at = CFrame.new(doorPosition(model) + Vector3.new(0, 2, 0)) * root.CFrame.Rotation
			NpcRig.unseat(rig, at)
			NpcRig.knockDown(rig)
		end
	end)
end

-- Tiers ---------------------------------------------------------------------------------

local function seatDriver(a: Agent, model: Model)
	local seat = model:FindFirstChild("DriverSeat")
	if seat == nil or not seat:IsA("BasePart") then
		return
	end
	local ok, result = pcall(function()
		local rig = NpcRig.build({
			skin = SKIN[a.id % #SKIN + 1],
			shirt = Traffic.colors[(a.id * 7) % #Traffic.colors + 1],
			pants = PANTS[a.id % #PANTS + 1],
		}, "NpcDriver")
		NpcRig.seat(rig, seat.CFrame, model)
		return rig
	end)
	if not ok then
		warn(`[Traffic] could not seat a driver in car #{a.id}: {result}`)
		return
	end
	local rig = result :: Model
	a.driver = rig
	if not a.threatened then
		addThreatenPrompt(a, rig)
	end
end

local function promote(a: Agent)
	local e = a.route[1]
	local pos = RoadGraph.pointOnEdge(e, a.progress)
	local dir = flat(e.dir).Unit
	local model = VehicleService:Spawn(a.specId, CFrame.lookAt(pos, pos + dir), aiFor(a), {
		color = a.color,
		attributes = { TrafficId = a.id },
		promptEnabled = true,
		onPrompt = function(player: Player)
			carjack(a, player)
		end,
		promptText = "Carjack",
		holdDuration = Traffic.carjack.holdSeconds,
	})
	model.Name = `Traffic{a.id}_{a.specId}`
	seatDriver(a, model)
	local root = model.PrimaryPart :: BasePart
	root.AssemblyLinearVelocity = dir * a.speed
	a.model = model
	a.tier = "physical"
	a.farSince = nil
	stats.promotions += 1
end

local function demote(a: Agent)
	local model = a.model
	if model and model.PrimaryPart then
		local root = model.PrimaryPart :: BasePart
		trackProgress(a, root.Position, root.CFrame.LookVector)
		a.speed = math.max(0, root.AssemblyLinearVelocity:Dot(flat(a.route[1].dir).Unit))
		VehicleService:Despawn(model)
	end
	a.model = nil
	a.chassis = nil
	a.driver = nil
	a.tier = "logical"
	a.farSince = nil
	stats.demotions += 1
end

local function onLane(a: Agent): boolean
	local model = a.model
	local root = model and model.PrimaryPart
	if root == nil then
		return false
	end
	local onLine = RoadGraph.pointOnEdge(a.route[1], a.progress)
	return (flat(onLine) - flat(root.Position)).Magnitude < 4 and root.CFrame.UpVector.Y > 0.9
end

local function updateTiers(now: number)
	local viewers = PlayerPositions.all()
	local candidates: { { agent: Agent, distance: number } } = {}
	local _, physical = counts()
	for _, a in agents do
		local pos = positionOf(a)
		local nearest, wanted = math.huge, false
		for _, v in viewers do
			local rel = pos - v.position
			local d = rel.Magnitude
			nearest = math.min(nearest, d)
			if d < Traffic.promoteRadius then
				wanted = true
			elseif d < Traffic.promoteAheadRadius and v.velocity.Magnitude > 10 then
				wanted = wanted or rel:Dot(v.velocity.Unit) > 0
			end
		end
		if a.tier == "logical" then
			if wanted then
				table.insert(candidates, { agent = a, distance = nearest })
			end
		elseif not a.carjacking then
			local model = a.model :: Model
			local healthy = model:GetAttribute("Health") == model:GetAttribute("MaxHealth")
			if nearest > Traffic.demoteRadius then
				a.farSince = a.farSince or now
				if now - (a.farSince :: number) > Traffic.demoteSeconds and healthy and onLane(a) then
					demote(a)
					physical -= 1
				end
			else
				a.farSince = nil
			end
		end
	end
	table.sort(candidates, function(x, y)
		return x.distance < y.distance
	end)
	if not NpcRig.isReady() then
		return -- the driver template is still being built: promoting would yield
	end
	for _, c in candidates do
		if physical >= physicalCap then
			break
		end
		promote(c.agent)
		physical += 1
	end
end

-- Spawning and despawning ---------------------------------------------------------------

local function spawnAround(_now: number)
	local viewers = PlayerPositions.all()
	local logical = counts()
	for _, v in viewers do
		local near = 0
		for _, a in agents do
			if (positionOf(a) - v.position).Magnitude < Traffic.spawnRingMax then
				near += 1
			end
		end
		local need = math.min(Traffic.targetCarsPerPlayer - near, Traffic.spawnPerSecondPerPlayer)
		-- A player who just arrived gets cars closer in (still out of sight).
		local ringMin = if near < Traffic.targetCarsPerPlayer / 2 then Traffic.promoteRadius else Traffic.spawnRingMin
		for _ = 1, need do
			if logical >= Traffic.logicalCap then
				return
			end
			-- Of up to 4 valid spots, take the one nearest the player: spots far out
			-- mostly drive away and despawn.
			local best: { edge: Edge, progress: number, d: number }? = nil
			local found = 0
			for _ = 1, 60 do
				if found >= 4 then
					break
				end
				local edge = spawnEdges[rng:NextInteger(1, #spawnEdges)]
				local progress = rng:NextNumber(10, math.max(10, edge.length - 10))
				local pos = RoadGraph.pointOnEdge(edge, progress)
				local d = (pos - v.position).Magnitude
				if d < ringMin or d > Traffic.spawnRingMax then
					continue
				end
				if PlayerPositions.nearestDistance(pos, viewers) < ringMin then
					continue
				end
				local crowded = false
				for _, b in occupancy[edge.index] or {} do
					if math.abs(b.progress - progress) < 30 then
						crowded = true
						break
					end
				end
				-- Out of sight, or beyond every client's draw distance for logical cars.
				local drawn = PlayerPositions.nearestDistance(pos, viewers) < Traffic.snapshotRadius + 20
				if crowded or (drawn and PlayerPositions.canAnyoneSee(pos, Traffic.sightDistance, viewers)) then
					continue
				end
				found += 1
				if best == nil or d < best.d then
					best = { edge = edge, progress = progress, d = d }
				end
			end
			if best then
				local a =
					newAgent(best.edge, best.progress, (graph :: RoadGraph.Graph).nodes[best.edge.to].speedLimit * 0.8)
				local list = occupancy[best.edge.index] or {}
				occupancy[best.edge.index] = list
				table.insert(list, a)
				logical += 1
			end
		end
	end
	-- Logical cars far from everyone go away.
	for _, a in agents do
		if
			a.tier == "logical"
			and PlayerPositions.nearestDistance(positionOf(a), viewers) > Traffic.logicalKeepRadius
		then
			removeAgent(a, false)
			stats.despawned += 1
		end
	end
end

-- The 10 Hz tick ---------------------------------------------------------------------------

local function honk(model: Model)
	model:SetAttribute("Horn", true)
	task.delay(0.6, function()
		if model.Parent then
			model:SetAttribute("Horn", false)
		end
	end)
end

local function abandon(a: Agent, model: Model, threat: Vector3?)
	local door = doorPosition(model)
	releaseCar(a, model)
	stats.fled += 1
	print(`[Traffic] driver of {a.specId} #{a.id} fled the car`)
	local peds = pedestrians()
	if peds then
		peds:SpawnFleeing(door + Vector3.new(0, 2, 0), threat or (model.PrimaryPart :: BasePart).Position)
	end
end

-- What the look-ahead ray sees: pedestrians, players, and cars that are not traffic.
-- Traffic cars follow each other through the lane data instead; letting their rays
-- see each other deadlocked side-by-side cars at lane changes.
local function refreshCastFilter()
	local list: { Instance } = {}
	local vehicles = Workspace:FindFirstChild("Vehicles")
	if vehicles then
		for _, model in vehicles:GetChildren() do
			if model:GetAttribute("TrafficId") == nil then
				table.insert(list, model)
			end
		end
	end
	local peds = Workspace:FindFirstChild("Pedestrians")
	if peds then
		table.insert(list, peds)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	castParams.FilterDescendantsInstances = list
end

local function tick(dt: number, now: number)
	updateLights()
	rebuildOccupancy()

	local sirens: { BasePart } = {}
	for _, model in VehicleService:GetCars() do
		if model:GetAttribute("Siren") == true and model.PrimaryPart then
			table.insert(sirens, model.PrimaryPart :: BasePart)
		end
	end

	local viewers: { PlayerPositions.Viewer }? = nil
	for _, a in agents do
		local model = a.model
		if a.tier == "physical" then
			if model == nil or model.Parent == nil or model.PrimaryPart == nil then
				removeAgent(a, false) -- destroyed or lost
				continue
			end
			local root = model.PrimaryPart :: BasePart
			a.speed = math.max(0, root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector))
			local health = model:GetAttribute("Health") :: number
			-- A dead driver can't flee: the a.dead path below handles that car.
			if not a.dead and health <= a.spec.health * Traffic.fleeHealthFraction then
				abandon(a, model, nil)
				continue
			end
			VehicleService:SetPromptEnabled(model, a.speed < Traffic.carjack.maxSpeed and not a.carjacking)
			if a.dead then
				-- A shot driver: the car brakes, then is left on the road for anyone to take.
				if a.speed < 1.5 or now - a.deadAt > SHOT_BRAKE_SECONDS then
					releaseCar(a, model, true)
				end
				continue
			end
		end

		local pos = positionOf(a)
		local heading = flat(a.route[1].dir).Unit
		for _, siren in sirens do
			local rel = flat(siren.Position - pos)
			if rel.Magnitude < Traffic.sirenRadius and rel:Dot(heading) < -5 then
				a.pullOverUntil = now + 3
			end
		end

		think(a, now)

		if a.tier == "logical" then
			a.speed = math.max(0, a.speed + a.accel * dt)
			a.progress += a.speed * dt
			while a.progress >= a.route[1].length do
				a.progress -= a.route[1].length
				popEdge(a)
			end
		else
			a.targetSpeed = math.max(0, a.speed + a.accel * 0.5)
			-- Honk after being blocked (not by a light) for 3 s.
			if a.blockedByRay and a.speed < 1 then
				a.blockedFor += dt
				if a.blockedFor > Traffic.honkAfterSeconds and now - a.honkedAt > 4 then
					a.honkedAt = now
					honk(model :: Model)
				end
			else
				a.blockedFor = 0
			end
		end

		-- Stuck rule: under 1 stud/s for 20 s while not waiting at a light.
		if a.speed < Traffic.stuckSpeed and not a.waiting then
			a.stoppedFor += dt
		else
			a.stoppedFor = 0
		end
		if a.stoppedFor > Traffic.stuckSeconds then
			viewers = viewers or PlayerPositions.all()
			-- Out of sight after 20 s; after 60 s even in sight, so a jam can't last.
			if
				a.stoppedFor > Traffic.stuckSeconds * 3
				or not PlayerPositions.canAnyoneSee(pos, Traffic.sightDistance, viewers)
			then
				stats.stuckDespawns += 1
				warn(`[Traffic] despawned stuck {a.tier} car #{a.id} at ({math.round(pos.X)}, {math.round(pos.Z)})`)
				removeAgent(a, true)
			end
		end
	end
end

-- Snapshots to clients ------------------------------------------------------------------------

local SNAPSHOT_CHUNK = 120 -- cars per message, 840 bytes: under the unreliable size limit

local function sendSnapshots()
	for _, player in Players:GetPlayers() do
		local pos = PlayerPositions.of(player)
		if pos == nil then
			continue
		end
		local cars: { TrafficLogic.SnapshotCar } = {}
		for _, a in agents do
			if a.tier == "logical" then
				local p = RoadGraph.pointOnEdge(a.route[1], a.progress)
				if (p - pos).Magnitude < Traffic.snapshotRadius then
					local e = a.route[1]
					table.insert(
						cars,
						{ id = a.id, edge = e.index, fraction = a.progress / math.max(e.length, 1e-3), speed = a.speed }
					)
				end
			end
		end
		for first = 1, math.max(#cars, 1), SNAPSHOT_CHUNK do
			local chunk = table.move(cars, first, math.min(first + SNAPSHOT_CHUNK - 1, #cars), 1, {})
			Net.fireClient("TrafficSnapshot", player, TrafficLogic.pack(chunk))
		end
	end
end

-- Adaptive physical cap (6.8) ----------------------------------------------------------------

local frameRates: { number } = {}
local windowStart = 0

local function adaptCap(dt: number, now: number)
	table.insert(frameRates, 1 / math.max(dt, 1e-4))
	if now - windowStart < Traffic.capWindowSeconds then
		return
	end
	table.sort(frameRates)
	local median = frameRates[math.max(1, #frameRates // 2)]
	table.clear(frameRates)
	windowStart = now
	local old = physicalCap
	if median < Traffic.capLowHz then
		physicalCap = math.max(Traffic.physicalFloor, physicalCap - Traffic.capStep)
	elseif median > Traffic.capHighHz then
		physicalCap = math.min(Traffic.physicalCap, physicalCap + Traffic.capStep)
	end
	if physicalCap ~= old then
		print(`[Traffic] physical cap {old} -> {physicalCap} (median {math.round(median)} Hz)`)
	end
end

-- Public API --------------------------------------------------------------------------------

function TrafficService:GetPhase(intersectionId: string): (string, number)
	local state = intersections[intersectionId]
	if state == nil then
		return "AR", 0
	end
	return state.phase, state.timeLeft
end

function TrafficService:GetGraph(): RoadGraph.Graph?
	return graph
end

-- Traffic drivers who could witness a crime at `pos` (physical cars only: logical
-- cars are far from every player by definition).
function TrafficService:GetWitnesses(pos: Vector3, radius: number): { { name: string, position: Vector3 } }
	local list = {}
	for _, a in agents do
		-- A shot driver is no witness (to their own shooting or anything after).
		if a.tier == "physical" and not a.dead and a.model and a.model.PrimaryPart then
			local p = (a.model.PrimaryPart :: BasePart).Position + Vector3.new(0, 2, 0)
			if (p - pos).Magnitude <= radius then
				table.insert(list, { name = `driver #{a.id}`, position = p })
			end
		end
	end
	return list
end

-- A bullet hit a driver or passenger rig sitting in a traffic car (WeaponService routes
-- it here). The rig's Humanoid takes the damage; at 0 the driver slumps at the wheel,
-- the car brakes to a stop and is then left on the road with a normal "Drive" prompt.
-- When a player takes it, the slumped driver is pulled out and falls. Returns false when
-- the shot did nothing (not a live traffic driver).
function TrafficService:ShootOccupant(rig: Model, shooter: Player, damage: number, _headshot: boolean): boolean
	local car = rig.Parent
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if car == nil or not car:IsA("Model") or humanoid == nil or humanoid.Health <= 0 then
		return false
	end
	local id = car:GetAttribute("TrafficId")
	local a = if type(id) == "number" then agents[id] else nil
	if a == nil or a.driver ~= rig or a.model ~= car or a.dead then
		return false
	end
	humanoid:TakeDamage(damage)
	if humanoid.Health > 0 then
		return true
	end
	NpcRig.pose(rig, "slump")
	a.dead = true
	a.deadAt = os.clock()
	a.carjacking = true -- handbrake: the car stops
	a.ramTarget = nil
	a.ramUntil = 0
	destroyThreatenPrompt(rig)
	watchPickup(car, rig)
	local head = rig:FindFirstChild("Head") :: BasePart?
	local pos = if head then head.Position else (car.PrimaryPart :: BasePart).Position
	print(`[Traffic] {shooter.Name} shot the driver of {a.specId} #{a.id}`)
	HeatService:Crime(shooter, "KnockdownCivilian", pos)
	local peds = pedestrians()
	if peds then
		peds:ReportCrime(shooter, "KnockdownCivilian", pos)
	end
	if shooter:GetAttribute("Police") == true then
		PoliceEvents.strike:Fire(shooter, "knocked down a civilian")
	end
	return true
end

-- Gunfire within 80 studs: panic-drive for 15 s (+40% speed, ignore lights).
function TrafficService:Gunshot(pos: Vector3)
	local now = os.clock()
	local n = 0
	for _, a in agents do
		if (positionOf(a) - pos).Magnitude <= Traffic.panicRadius then
			a.panicUntil = math.max(a.panicUntil, now + Traffic.panicSeconds)
			n += 1
		end
	end
	print(`[Traffic] gunshot: {n} cars panicking`)
end

function TrafficService:GetStats(): { [string]: number }
	local logical, physical = counts()
	local moving, waiting = 0, 0
	for _, a in agents do
		if a.speed > 2 then
			moving += 1
		end
		if a.waiting then
			waiting += 1
		end
	end
	return {
		logical = logical,
		physical = physical,
		cap = physicalCap,
		moving = moving,
		waiting = waiting,
		promotions = stats.promotions,
		demotions = stats.demotions,
		stuckDespawns = stats.stuckDespawns,
		spawned = stats.spawned,
		despawned = stats.despawned,
		carjacks = stats.carjacks,
		fled = stats.fled,
	}
end

-- Agent summaries for tests: { id, tier, x, z, speed, edge, waiting }.
function TrafficService:DebugAgents(): { { [string]: any } }
	local list = {}
	for _, a in agents do
		local p = positionOf(a)
		table.insert(list, {
			id = a.id,
			tier = a.tier,
			spec = a.specId,
			x = p.X,
			z = p.Z,
			speed = a.speed,
			edge = a.route[1].index,
			waiting = a.waiting,
			model = if a.model then a.model.Name else nil,
		})
	end
	return list
end

-- Lifecycle -------------------------------------------------------------------------------

function TrafficService:Init()
	local g = RoadGraph.fromTag("RoadNode")
	if #g.ids == 0 then
		warn("[Traffic] no RoadNode parts: traffic is off")
		return
	end
	local errors = RoadGraph.validate(g)
	if #errors > 0 then
		warn(
			`[Traffic] road graph has {#errors} errors (first: {errors[1]}); traffic is off. Run tools/ValidateRoadGraph.`
		)
		return
	end
	graph = g
	analyzeGraph(g)
end

function TrafficService:Start()
	if graph == nil then
		return
	end
	task.spawn(NpcRig.warm) -- the first R6 build yields; promotions wait for it
	updateLights()
	local tickEvery = 1 / Traffic.logicalHz
	local snapshotEvery = 1 / Traffic.snapshotHz
	local tickClock, snapshotClock, tierClock, spawnClock, filterClock = 0, 0, 0, 0, 0
	windowStart = os.clock()
	-- Event-driven filter refresh; the 2 s timer below stays as a fallback. Events only
	-- raise a flag, so a burst of joins or spawns costs one rebuild on the next Heartbeat,
	-- when the new character or car is parented. One CharacterAdded connection per player,
	-- disconnected when the player leaves.
	local characterConns: { [Player]: RBXScriptConnection } = {}
	local function watchPlayer(player: Player)
		if characterConns[player] then
			return
		end
		characterConns[player] = player.CharacterAdded:Connect(function()
			castFilterDirty = true
		end)
		castFilterDirty = true
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		local conn = characterConns[player]
		if conn then
			conn:Disconnect()
			characterConns[player] = nil
		end
	end)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	local vehiclesFolder = Workspace:FindFirstChild("Vehicles")
	if vehiclesFolder then
		vehiclesFolder.ChildAdded:Connect(function()
			castFilterDirty = true
		end)
	end
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		adaptCap(dt, now)
		tickClock += dt
		snapshotClock += dt
		tierClock += dt
		spawnClock += dt
		filterClock += dt
		if filterClock >= 2 or castFilterDirty then
			filterClock = 0
			castFilterDirty = false
			refreshCastFilter()
		end
		if tickClock >= tickEvery then
			local step = math.min(tickClock, 0.25)
			tickClock = 0
			tick(step, now)
		end
		if tierClock >= 0.5 then
			tierClock = 0
			updateTiers(now)
		end
		if spawnClock >= 1 then
			spawnClock = 0
			spawnAround(now)
		end
		if snapshotClock >= snapshotEvery then
			snapshotClock = 0
			sendSnapshots()
		end
	end)
	print(`[Traffic] road graph: {#graph.ids} nodes, {#graph.edges} edges, {#spawnEdges} spawn edges`)
end

return TrafficService
