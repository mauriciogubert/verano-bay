--!strict
-- TrafficService (GAME_PROMPT 7.2): the road graph, traffic lights, and both traffic
-- tiers with promotion and demotion between them.
--
-- Every traffic car is an agent with a route of graph edges and a progress along the
-- first one. One driver brain serves both tiers, at 10 Hz:
--   * IDM car following. The car ahead is found from agents of either tier on the
--     same or next route edges. People on foot and cars that are not traffic are found by
--     where they are and where they are heading (hazardAhead), so both tiers brake for them.
--   * Stop for red, and for yellow when it can stop comfortably; left turns yield to
--     oncoming traffic; right turns on red after a full stop; never enter the box without
--     room on the exit lane.
--   * Slow for turns, pick a random allowed link at each node.
-- Most cars are on a trip (Util.Trips): they drive to a kerb bay or a garage somewhere on the island. At a bay the
-- driver gets out and walks to the building; a while later somebody comes out, gets in, and the next trip starts. Cars
-- that enter a garage are gone, others come out. Buses, vans and ambulances just cruise.
-- Laws: lights; stop signs (a full stop, then first come first served); giving way where a small street meets a big
-- one; the train at level crossings; speed limits ahead.
-- Logical cars are integrated as data. Physical cars are real chassis cars
-- (VehicleService) whose AI turns the brain's target speed into pedals and steers
-- toward the point 1.5 s ahead on the route.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Garages = require(Shared.Config.Garages)
local Railway = require(Shared.Config.Railway)
local Traffic = require(Shared.Config.Traffic)
local Vehicles = require(Shared.Config.Vehicles)
local TrafficLogic = require(Shared.Logic.TrafficLogic)
local VehicleMath = require(Shared.Logic.VehicleMath)
local RoadGraph = require(Shared.Traffic.RoadGraph)
local Chassis = require(Shared.Vehicles.Chassis)
local Net = require(Shared.Net.Net)
local LockService = require(script.Parent.LockService)
local WitnessService = require(script.Parent.WitnessService)
local VehicleService = require(script.Parent.VehicleService)
local Graybox = require(Shared.Vehicles.Graybox)
local Body = require(game:GetService("ReplicatedStorage").Shared.Util.Body)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local Trips = require(script.Parent.Parent.Util.Trips)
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
	blocked: boolean, -- somebody is in the way
	why: string?, -- what it is following or stopping for (tests)
	cutOff: boolean, -- a player's car made it brake hard
	idm: TrafficLogic.IdmParams, -- how this driver drives
	pace: number,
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
	-- the trip
	place: Trips.Place?, -- where it is going, or parked
	stage: string, -- "drive" | "parked" | "boarding" (somebody is walking to the car) | "leaving" (waits for a gap) | "serving" (a bus at its stop)
	stageUntil: number,
	glide: { progress: number, height: number, leaving: boolean, curve: Curve? }?, -- moved by script: through a garage door, or a bus at the kerb
	walker: Model?, -- the next driver, on the way to the car
	wander: boolean, -- has no destinations
	haltNode: number?, -- the stop line it has come to a stop at
	haltedAt: number,
	queuedFor: number,
	crossing: IntersectionState?, -- the junction it has set out to cross
}

export type StopInfo = { intersection: string, axis: string, heading: Vector3 }
type IntersectionState = {
	id: string,
	offset: number,
	phase: string,
	timeLeft: number,
	center: Vector3,
	model: Instance?,
	stops: { number },
	halted: { [number]: number }, -- agent id -> since when it stands at a stop line here
	crossing: { [number]: { stop: number, kind: string, at: number } }, -- agent id -> its way through
}

local TURN_SPEED = 16 -- studs/s through a left or right turn
-- A bus swings to the kerb and away from it: `ahead` studs on, `aside` to the right.
type Curve = { from: Vector3, dir: Vector3, ahead: number, aside: number, done: number, speed: number }
local PLACE_SPEED = 11 -- into a bay or a driveway
local GLIDE_SPEED = 9
local WANDER = { BoxVan = true, Ambulance = true }
local BUS = "VeranoTransitBus" -- drives from stop to stop (BusService: the people)
local STOP_MARGIN = 1.5 -- the nose stops this far before the line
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
local viewSpots: { Vector3 } = {} -- where the players are, refreshed twice a second
local trainAt: { Vector3 } = {} -- where moving trains are
local trainWas: { [Instance]: Vector3 } = {}
local occupancy: { [number]: { Agent } } = {}
local stopInfo: { [number]: StopInfo } = {}
local turnKind: { [number]: string } = {} -- edges inside an intersection box: "S", "L" or "R"
local stopChains: { [number]: { { edges: { Edge }, kind: string } } } = {} -- per stop node
local intersections: { [string]: IntersectionState } = {}
local spawnEdges: { Edge } = {}
local nextId = 0
local physicalCap = Traffic.physicalCap
-- Everything a car has to brake for besides other traffic, refreshed every tick, in square cells.
type Hazard = {
	pos: Vector3,
	vel: Vector3,
	reach: number, -- half its width
	long: number, -- half its length
	player: Player?,
	car: boolean,
}
local HAZARD_CELL = 48
local HAZARD_FOLDERS = { "Pedestrians", "Police", "Guards", "Clerks", "PrisonOfficers" }
local hazards: { [number]: { Hazard } } = {}
local crowds: { [Player]: { at: number, list: { Hazard } } } = {} -- the people each client draws for itself
local drivers: { TrafficLogic.IdmParams } = {}
for _, headway in Traffic.headways do
	table.insert(drivers, {
		accel = Traffic.idm.accel,
		decel = Traffic.idm.decel,
		minGap = Traffic.idm.minGap,
		headway = headway,
		delta = Traffic.idm.delta,
	})
end
local rng = Random.new()
-- A car somebody is looking for (HustleService): now and then one of the cars that appear near them is it.
type Want = { specId: string, looks: { number }, at: number, id: number? }
local searches: { [Player]: Want } = {}
local stats = {
	promotions = 0,
	demotions = 0,
	stuckDespawns = 0,
	spawned = 0,
	despawned = 0,
	carjacks = 0,
	fled = 0,
	arrived = 0,
	departed = 0,
	garaged = 0,
}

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

-- The way a car on this edge faces: along the road, also in a bay.
local function facing(a: Agent): Vector3
	local place = a.place
	if
		place
		and place.kind ~= "garage"
		and (
			a.stage ~= "drive" or (#a.route == 1 and a.route[1].to == place.node and a.route[1].length - a.progress < 4)
		)
	then
		return place.dir
	end
	return flat(a.route[1].dir).Unit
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
				if g.out[e.from][1] == e then
					break -- a node's first way out is its own lane; the others are lane changes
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
					halted = {},
					crossing = {},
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
	-- Each way through a box: stop node -> arc nodes ("turn") -> the entry node of the next lane.
	for stopId, info in stopInfo do
		local chains = {}
		for _, first in g.out[stopId] do
			local edges = { first }
			local node = first.to
			while g.nodes[node].kind == "turn" and #edges < 10 do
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
		local from, to = g.nodes[edge.from].kind, g.nodes[edge.to].kind
		if
			turnKind[edge.index] == nil
			and edge.length > 20
			and g.out[edge.from][1] == edge
			and (from == "lane" or from == "entry")
			and (to == "lane" or to == "stop")
		then
			table.insert(spawnEdges, edge) -- along a lane, no lane changes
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
		if state.model == nil then
			continue -- no lights here
		end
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

-- Only a moving train closes the crossings (it also stands at stations).
local function updateTrains()
	table.clear(trainAt)
	for _, model in CollectionService:GetTagged("HeistTrain") do
		if model:IsA("Model") then
			local pos = model:GetPivot().Position
			local was = trainWas[model]
			trainWas[model] = pos
			if was and (pos - was).Magnitude > 1 then
				table.insert(trainAt, pos)
			end
		end
	end
end

-- Routes ---------------------------------------------------------------------------------

local function setPlace(a: Agent, place: Trips.Place?)
	local old = a.place
	if old and old.owner == a.id then
		old.owner = nil
	end
	a.place = place
	if place then
		place.owner = a.id
	end
end

local function choosePlace(a: Agent, from: Vector3): Trips.Place?
	return if a.specId == BUS then Trips.pickStop(from, viewSpots) else Trips.pick(from, viewSpots)
end

local function buses(): any
	local module = script.Parent:FindFirstChild("BusService")
	return if module then (require :: any)(module) else nil
end

local function extendRoute(a: Agent)
	local g = graph :: RoadGraph.Graph
	while #a.route < 8 do
		local last = a.route[#a.route]
		local place = a.place
		if place then
			if last.to == place.node then
				break -- there
			end
			local way = Trips.next(place, last.to)
			if way then
				table.insert(a.route, way)
				continue
			end
		end
		local options: { Edge } = {}
		for _, e in g.out[last.to] do
			if not Trips.isPrivate(e.index) then
				table.insert(options, e)
			end
		end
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

local function leaveJunction(a: Agent)
	local state = a.crossing
	if state then
		state.crossing[a.id] = nil
		a.crossing = nil
	end
	local halt = a.haltNode
	if halt then
		intersections[stopInfo[halt].intersection].halted[a.id] = nil
		a.haltNode = nil
	end
	a.committed = false
end

-- Moves on to the next edge; false at the end of the route.
local function popEdge(a: Agent): boolean
	if #a.route < 2 then
		extendRoute(a)
		if #a.route < 2 then
			return false
		end
	end
	local passed = table.remove(a.route, 1) :: Edge
	if isTurn(passed) and not isTurn(a.route[1]) then
		leaveJunction(a)
	end
	extendRoute(a)
	return true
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
	-- Beyond the end of the route: straight on, so a parking car ends up parallel to the kerb.
	local last = a.route[#a.route]
	local place = a.place
	local on = if place and place.kind ~= "garage" then place.dir else flat(last.dir).Unit
	return last.b + on * p, last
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

-- as: the id it gets, and with it its looks (free, see wantedId); nil: the next one.
local function newAgent(edge: Edge, progress: number, speed: number, place: Trips.Place?, as: number?): Agent
	local id = as or allocId()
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
		blocked = false,
		why = nil,
		cutOff = false,
		idm = drivers[id % #drivers + 1],
		pace = Traffic.paces[id % #Traffic.paces + 1],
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
		place = nil,
		stage = "drive",
		stageUntil = 0,
		glide = nil,
		walker = nil,
		wander = WANDER[specId] == true,
		haltNode = nil,
		haltedAt = 0,
		queuedFor = 0,
		crossing = nil,
	}
	if place then
		setPlace(a, place)
	elseif not a.wander then
		setPlace(a, choosePlace(a, RoadGraph.pointOnEdge(edge, progress)))
	end
	extendRoute(a)
	agents[id] = a
	stats.spawned += 1
	return a
end

local function removeAgent(a: Agent, despawnModel: boolean)
	agents[a.id] = nil
	leaveJunction(a)
	setPlace(a, nil)
	a.walker = nil -- whoever was coming finds no car and strolls on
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
	local g = graph :: RoadGraph.Graph
	local travelled = 0
	for k = 1, math.min(#a.route, 7) do
		local e = a.route[k]
		local list = occupancy[e.index]
		local found: Agent? = nil
		local along = 0
		if list then
			for _, b in list do
				if b ~= a and (k > 1 or b.progress > a.progress) then
					along = if k == 1 then b.progress - a.progress else travelled + b.progress
					found = b
					break
				end
			end
		end
		if k > 1 then
			-- The tail of a car that is just turning off into a bay or a driveway.
			for _, side in g.out[e.from] do
				if side ~= e and Trips.isPrivate(side.index) then
					for _, b in occupancy[side.index] or {} do
						if
							b ~= a
							and b.progress < 11
							and b.stage == "drive"
							and (found == nil or travelled + b.progress < along)
						then
							found, along = b, travelled + b.progress
						end
					end
				end
			end
		end
		if found then
			return along - (a.spec.size.Z + found.spec.size.Z) / 2, found.speed, found
		end
		travelled += if k == 1 then e.length - a.progress else e.length
		if travelled > 150 then
			break
		end
	end
	return math.huge, 0, nil
end

-- Does somebody reach `node` from up to `reach` studs away? Cars that stand still further off don't count.
local function trafficInto(node: number, reach: number, me: Agent): boolean
	local g = graph :: RoadGraph.Graph
	local function look(at: number, left: number, depth: number): boolean
		for _, e in g.into[at] do
			for _, b in occupancy[e.index] or {} do
				local d = e.length - b.progress
				if b ~= me and d < left and b.stage == "drive" and (b.speed > 2 or (reach - left) + d < 14) then
					return true
				end
			end
			if e.length < left and depth < 6 and look(e.from, left - e.length, depth + 1) then
				return true
			end
		end
		return false
	end
	if look(node, reach, 1) then
		return true
	end
	-- Player and police cars on their way there.
	local pos = g.nodes[node].pos
	for _, model in VehicleService:GetCars() do
		local root = model.PrimaryPart
		if root and model:GetAttribute("TrafficId") == nil and model ~= me.model then
			local rel = flat(pos - root.Position)
			local v = root.AssemblyLinearVelocity
			if rel.Magnitude < 10 or (rel.Magnitude < reach and v.Magnitude > 8 and v.Unit:Dot(rel.Unit) > 0.8) then
				return true
			end
		end
	end
	return false
end

-- Is anything coming the other way into this intersection (for a left turn)?
local function oncoming(info: StopInfo, _a: Agent): boolean
	local state = intersections[info.intersection]
	for _, stopId in state.stops do
		local other = stopInfo[stopId]
		if other.heading:Dot(info.heading) > -0.9 then
			continue
		end
		if trafficInto(stopId, Traffic.leftTurnClearance, _a) then
			return true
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

-- Would the way (stop, kind) cross the way of somebody who is already in the junction?
local function boxTaken(state: IntersectionState, me: Agent, stop: number, kind: string, now: number): boolean
	local mine = stopInfo[stop].heading
	for id, other in state.crossing do
		local them = agents[id]
		if them == nil or (them.crossing ~= state and now - other.at > 15) then
			state.crossing[id] = nil
			continue
		end
		if id == me.id or other.stop == stop then
			continue
		end
		local along = stopInfo[other.stop].heading:Dot(mine)
		if along > 0.9 or (along < -0.9 and kind ~= "L" and other.kind ~= "L") then
			continue -- side by side, or passing each other
		end
		return true
	end
	return false
end

-- A green light does not empty the junction: somebody from another street may still be in it.
local function boxClearing(state: IntersectionState, me: Agent, axis: string): boolean
	for id, other in state.crossing do
		local them = agents[id]
		if them and id ~= me.id and them.crossing == state and stopInfo[other.stop].axis ~= axis then
			return true
		end
	end
	return false
end

-- Junctions without a green light for this car. True = wait at the line.
local function mustWait(
	a: Agent,
	stop: number,
	info: StopInfo,
	gap: number,
	kind: string,
	exit: Edge?,
	now: number
): boolean
	local state = intersections[info.intersection]
	local axis = info.axis
	if axis == "RAIL" then
		for _, pos in trainAt do
			if math.abs(pos.X - state.center.X) < 330 and math.abs(pos.Z - state.center.Z) < 120 then
				return true
			end
		end
		return false
	end
	if a.haltNode ~= stop then
		if axis == "YIELD" and gap > 45 then
			return true -- slow down and look first
		elseif axis ~= "YIELD" or a.speed < 1.2 then
			if a.speed > 1.2 or gap > 11 then
				return true
			end
			a.haltNode, a.haltedAt = stop, now
			state.halted[a.id] = now
			return true
		end
	end
	local waited = if a.haltNode == stop then now - a.haltedAt else 0
	if axis ~= "YIELD" and waited < 0.5 then
		return true
	end
	if boxTaken(state, a, stop, kind, now) then
		return true
	end
	if axis == "STOP" then
		-- Whoever stopped first goes first; somebody who can't go loses the turn after 6 s.
		for id, since in state.halted do
			local other = agents[id]
			if other == nil or other.haltNode == nil then
				state.halted[id] = nil
			elseif id ~= a.id and since < a.haltedAt and now - since < waited + 6 and waited < 6 then
				return true
			end
		end
		return false
	end
	local reach = if waited > 20 then 26 else 62
	if axis == "DIAG" then
		for _, id in state.stops do
			local other = stopInfo[id]
			if
				id ~= stop
				and (other.axis == "DIAG" or TrafficLogic.signalFor(state.phase, other.axis) ~= "R")
				and trafficInto(id, reach, a)
			then
				return true
			end
		end
		return false
	end
	if exit and trafficInto(exit.from, reach, a) then
		return true
	end
	if kind ~= "R" then
		-- Crossing the near lanes: nobody may be bearing down on the junction.
		for _, b in agents do
			if b ~= a and b.stage == "drive" and b.speed > 4 then
				local rel = flat(state.center - positionOf(b))
				if
					rel.Magnitude < reach
					and flat(b.route[1].dir):Dot(rel) > rel.Magnitude * 0.7
					and math.abs(flat(b.route[1].dir):Dot(info.heading)) < 0.9
				then
					return true
				end
			end
		end
	end
	return false
end

-- Gap to the stop line ahead if the car must stop there, else nil.
local function stopLineGap(a: Agent, now: number): number?
	local travelled = 0
	local half = a.spec.size.Z / 2
	for k = 1, math.min(#a.route, 6) do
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
		local state = intersections[info.intersection]
		if a.committed then
			-- Held up on the way to the line until the light went red: it can still stop, so it does.
			local late = a.crossing == state
				and a.haltNode ~= e.to
				and (info.axis == "EW" or info.axis == "NS")
				and TrafficLogic.signalFor(state.phase, info.axis) == "R"
				and gap > a.speed * a.speed / (2 * Traffic.idm.decel) + 2
			if not late then
				return nil
			end
			leaveJunction(a)
		end
		local turn = a.route[k + 1]
		local kind = if turn then turnKind[turn.index] or "S" else "S"
		local exit: Edge? = nil
		for m = k + 1, #a.route do
			if not isTurn(a.route[m]) then
				exit = a.route[m]
				break
			end
		end
		local lights = info.axis == "EW" or info.axis == "NS"
		local signal = "R"
		if lights then
			signal = TrafficLogic.signalFor(state.phase, info.axis)
			if gap < 11 and a.speed < 1.2 then
				if signal == "R" and kind == "R" and exit then
					-- Right on red: a full stop, a look to the left, then go.
					if a.haltNode ~= e.to then
						a.haltNode, a.haltedAt = e.to, now
					end
					if
						now - a.haltedAt > Traffic.redTurnPause
						and not trafficInto(exit.from, 62, a)
						and not boxTaken(state, a, e.to, kind, now)
					then
						signal = "G"
					end
				elseif signal == "G" and k == 1 then
					-- Nobody reacts at once.
					local least, most = Traffic.greenDelay[1], Traffic.greenDelay[2]
					if Traffic.light.green - state.timeLeft < least + (a.id * 0.618 % 1) * (most - least) then
						return gap
					end
				end
			end
			if TrafficLogic.shouldStop(signal, gap, a.speed, Traffic.idm.decel) then
				return gap
			end
			if turn and kind == "L" and oncoming(info, a) then
				return gap
			end
			if signal == "G" and gap < 40 and boxClearing(state, a, info.axis) then
				return gap
			end
		elseif mustWait(a, e.to, info, gap, kind, exit, now) then
			return gap + 4 -- a full stop, right at the line
		end
		-- Don't block the box: the exit lane needs room for this car.
		if exit then
			local room = a.spec.size.Z + Traffic.idm.minGap + 4
			if a.haltNode == e.to and now - a.haltedAt > 12 then
				room = math.min(room, 20) -- a long bus would never find that much
			end
			for _, b in occupancy[exit.index] or {} do
				if b ~= a and b.progress < room and b.speed < 3 then
					return gap
				end
			end
		end
		if (lights and signal ~= "G") or gap < 30 then
			a.committed = true -- going through: don't change our mind on the line
			if info.axis ~= "RAIL" then
				a.crossing = state
				state.crossing[a.id] = { stop = e.to, kind = kind, at = now }
			end
		end
		return nil
	end
	return nil
end

local function addHazard(h: Hazard)
	local key = math.floor(h.pos.X / HAZARD_CELL) * 8192 + math.floor(h.pos.Z / HAZARD_CELL)
	local list = hazards[key]
	if list == nil then
		list = {}
		hazards[key] = list
	end
	table.insert(list, h)
end

local function person(pos: Vector3, vel: Vector3, player: Player?): Hazard
	return { pos = pos, vel = flat(vel), reach = Traffic.person.reach, long = 1, player = player, car = false }
end

local function collectHazards(now: number)
	table.clear(hazards)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.SeatPart == nil then
			addHazard(person(root.Position, root.AssemblyLinearVelocity, player))
		end
		local crowd = crowds[player]
		if crowd and now - crowd.at < 0.7 then
			for _, h in crowd.list do
				addHazard(h)
			end
		end
	end
	for _, name in HAZARD_FOLDERS do
		local folder = Workspace:FindFirstChild(name)
		for _, model in if folder then folder:GetChildren() else {} do
			local root = model:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				addHazard(person(root.Position, root.AssemblyLinearVelocity))
			end
		end
	end
	for _, model in VehicleService:GetCars() do
		local root = model.PrimaryPart
		local spec = Vehicles[tostring(model:GetAttribute("VehicleId"))]
		if root == nil or spec == nil or model:GetAttribute("TrafficId") ~= nil then
			continue
		end
		local id = model:GetAttribute("DriverUserId")
		local driver = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		local long = spec.size.Z / 6
		for i = -1, 1 do
			local at = root.CFrame * Vector3.new(0, 0, i * long * 2)
			addHazard({
				pos = at,
				vel = flat(root.AssemblyLinearVelocity),
				reach = spec.size.X / 2,
				long = long,
				player = driver,
				car = true,
			})
		end
	end
	-- Level crossings with no stop line of their own: something stands in each lane while a train is near.
	for _, c in Railway.CROSSINGS do
		for _, pos in trainAt do
			if math.abs(pos.X - c.at[1]) < Railway.CROSSING_CLEAR and math.abs(pos.Z - c.at[2]) < 120 then
				for _, stop in c.stops do
					local at = Vector3.new(stop[1], stop[2], stop[3])
					addHazard({ pos = at, vel = Vector3.zero, reach = 2, long = 1, player = nil, car = true })
				end
			end
		end
	end
end

-- The nearest person or car in the way: bumper gap, its speed along the lane, the player it belongs to. Also whether
-- somebody is on foot right beside the lane, which is a reason to slow down.
local function hazardAhead(a: Agent): (number, number, Player?, boolean)
	local best, bestSpeed, bestPlayer, careful = math.huge, 0, nil :: Player?, false
	if next(hazards) == nil then
		return best, bestSpeed, bestPlayer, careful
	end
	local half, nose = a.spec.size.X / 2, a.spec.size.Z / 2
	local reach = math.clamp(a.speed * a.speed / 18 + a.speed * 0.8 + 16, 24, 130)
	local travelled = 0 -- from this car to the start of the edge
	for k = 1, math.min(#a.route, 8) do
		local e = a.route[k]
		local from = if k == 1 then a.progress else 0
		local to = math.min(e.length, from + reach + nose - travelled)
		local start, dir = e.a, flat(e.dir)
		if dir.Magnitude < 1e-3 or to <= from then
			break
		end
		dir = dir.Unit
		local right = rightOf(dir)
		local p0, p1 = start + e.dir * from, start + e.dir * to
		local x0, x1 =
			math.floor((math.min(p0.X, p1.X) - 26) / HAZARD_CELL), math.floor((math.max(p0.X, p1.X) + 26) / HAZARD_CELL)
		local z0, z1 =
			math.floor((math.min(p0.Z, p1.Z) - 26) / HAZARD_CELL), math.floor((math.max(p0.Z, p1.Z) + 26) / HAZARD_CELL)
		for cx = x0, x1 do
			for cz = z0, z1 do
				for _, h in hazards[cx * 8192 + cz] or {} do
					local who = h.player
					if who and (who == a.ignorePlayer or who == a.ramTarget) then
						continue
					end
					local rel = h.pos - start
					local s = rel:Dot(dir)
					if s < from or s > to + 2 or math.abs(rel.Y - e.dir.Y * s) > 9 then
						continue
					end
					local along = travelled + s - from
					local side = rel:Dot(right)
					local kind = if h.car then Traffic.car else Traffic.person
					local room = half + h.reach + kind.spare
					local soonest = if h.car then Traffic.car.soonest else 6
					if TrafficLogic.conflict(along, side, h.vel:Dot(right), a.speed, room, soonest) then
						local gap = math.max(along - nose - h.long, 0.1)
						if gap < best then
							best, bestSpeed, bestPlayer = gap, math.max(h.vel:Dot(dir), -20), if h.car then who else nil
						end
					elseif not h.car and math.abs(side) < room + Traffic.person.slowWithin then
						careful = true
					end
				end
			end
		end
		travelled += e.length - from
		if travelled > reach then
			break
		end
	end
	return best, bestSpeed, bestPlayer, careful
end

-- "x z vx vz;..." from a client: the people it draws near its own player.
local function onCrowd(player: Player, text: string)
	local me = PlayerPositions.of(player)
	if me == nil then
		return
	end
	local list: { Hazard } = {}
	for x, z, vx, vz in string.gmatch(text, "(%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+)") do
		local pos = Vector3.new(tonumber(x) :: number, me.Y, tonumber(z) :: number)
		local vel = Vector3.new(tonumber(vx) :: number, 0, tonumber(vz) :: number)
		if (pos - me).Magnitude < 260 and vel.Magnitude < 30 then
			table.insert(list, person(pos, vel))
		end
		if #list >= 30 then
			break
		end
	end
	crowds[player] = { at = os.clock(), list = list }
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
	for k = 1, math.min(#a.route, 7) do
		local e = a.route[k]
		-- Slow down in time for a lower limit, a bay or a driveway.
		local here = if Trips.isPrivate(e.index) then PLACE_SPEED else g.nodes[e.to].speedLimit
		if here < v0 then
			v0 = math.min(v0, math.sqrt(here * here + 2 * Traffic.idm.decel * 0.6 * travelled))
		end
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
	local wanted = desiredSpeed(a, now) * a.pace
	local cutBy: Player? = nil
	local why: any = nil
	local lg, lspeed, leader = leaderAhead(a)
	if lg < gap then
		gap, dv, why = lg, a.speed - lspeed, leader
	end
	local sg = stopLineGap(a, now)
	if sg and sg < gap then
		gap, dv, why = sg, a.speed, "stop"
	end
	local last = a.route[#a.route]
	local place = a.place
	if place and place.kind ~= "garage" and last.to == place.node then
		local left = -a.progress
		for _, e in a.route do
			left += e.length
		end
		if left + 5 < gap then
			gap, dv, why = left + 5, a.speed, "park"
		end
	end
	local hg, hspeed, who, careful = hazardAhead(a)
	if hg < gap then
		gap, dv, why, cutBy = hg, a.speed - hspeed, "hazard", who
	end
	if careful and a.panicUntil <= now then
		wanted = math.min(wanted, Traffic.person.slowTo)
	end
	local accel = TrafficLogic.idmAccel(a.speed, wanted, gap, dv, a.idm)
	a.accel = math.clamp(accel, -40, Traffic.idm.accel)
	a.waiting = why == "stop" or why == "park" or (type(why) == "table" and (why :: Agent).waiting)
	a.blocked = why == "hazard"
	a.why = if type(why) == "table" then `behind {(why :: Agent).id}` elseif gap < math.huge then why else nil
	a.cutOff = a.blocked and cutBy ~= nil and a.speed > 8 and a.accel < -Traffic.hardBrake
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
		if not popEdge(a) then
			a.progress = e.length
			break
		end
	end
	local e = a.route[1]
	local onLine = RoadGraph.pointOnEdge(e, a.progress)
	if (flat(onLine) - flatPos).Magnitude > 16 then
		-- Knocked off its route (a crash, a shove): find the lane it's on now.
		local heading = flat(look).Unit
		local edge, progress = RoadGraph.nearestEdge(g, pos, function(candidate: Edge): boolean
			return turnKind[candidate.index] == nil
				and not Trips.isPrivate(candidate.index)
				and flat(candidate.dir).Unit:Dot(heading) > 0.5
		end)
		if edge then
			a.route = { edge }
			a.progress = progress
			leaveJunction(a)
			extendRoute(a)
		end
	end
end

local HOLD: Chassis.Input = { throttle = 0, steer = 0, handbrake = true }

local function aiFor(a: Agent): VehicleService.AIInput
	return function(_car: Model, chassis: Chassis.Chassis): Chassis.Input
		if a.carjacking or a.stage ~= "drive" or a.glide or agents[a.id] ~= a then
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
	if a.glide and model.PrimaryPart then
		model.PrimaryPart.Anchored = false
		VehicleService:Adopt(model)
	end
	model:SetAttribute("Parked", nil)
	VehicleService:SetLock(model, nil)
	removeAgent(a, false)
	model:SetAttribute("TrafficId", nil)
	VehicleService:SetAI(model, nil)
	VehicleService:SetPrompt(model, nil)
	VehicleService:MarkStolen(model)
	if a.specId == BUS then
		local service = buses()
		if service then
			service:Evacuate(model)
		end
	end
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
	task.delay(if a.driver then Traffic.carjack.pullOutSeconds else 0.05, function()
		local stillOk, reason = carjackChecks(a, player)
		if not stillOk then
			print(`[Traffic] carjack by {player.Name} failed: {reason}`)
			if agents[a.id] == a then
				a.carjacking = false
			end
			return
		end
		local door = doorPosition(model)
		local empty = a.driver == nil
		local hrp = (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
		releaseCar(a, model)
		VehicleService:Sit(model, player)
		stats.carjacks += 1
		print(`[Traffic] {player.Name} carjacked {a.specId} #{a.id}`)
		local peds = pedestrians()
		if peds then
			if not empty then
				peds:SpawnFleeing(door + Vector3.new(0, 2, 0), hrp.Position)
			end
		end
		WitnessService:Report(player, "Carjack", (model.PrimaryPart :: BasePart).Position)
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
	if rng:NextNumber() < RAM_CHANCE then
		a.ramTarget = player
		a.ramUntil = os.clock() + RAM_SECONDS
		WitnessService:Report(player, "Carjack", root.Position)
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
		end
		WitnessService:Report(player, "Carjack", root.Position)
	end)
end

local function addThreatenPrompt(a: Agent, rig: Model)
	local head = rig:FindFirstChild("Head")
	if head == nil then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.Name = "ThreatenPrompt"
	prompt.ActionText = "Threaten"
	prompt.ObjectText = "Driver"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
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

local function buildDriver(a: Agent): Model?
	local ok, result = pcall(function()
		return NpcRig.build({
			skin = SKIN[a.id % #SKIN + 1],
			shirt = Traffic.colors[(a.id * 7) % #Traffic.colors + 1],
			pants = PANTS[a.id % #PANTS + 1],
		}, "NpcDriver", if rng:NextNumber() < 0.25 then "office" else "street")
	end)
	if not ok then
		warn(`[Traffic] could not build a driver for car #{a.id}: {result}`)
		return nil
	end
	return result :: Model
end

local function seatDriver(a: Agent, model: Model, somebody: Model?)
	local seat = model:FindFirstChild("DriverSeat")
	if seat == nil or not seat:IsA("BasePart") then
		return
	end
	local rig = somebody or buildDriver(a)
	if rig == nil then
		return
	end
	rig.Name = "NpcDriver"
	NpcRig.seat(rig, seat.CFrame, model)
	a.driver = rig
	if not a.threatened then
		addThreatenPrompt(a, rig)
	end
end

-- Parking and leaving -------------------------------------------------------------------------

-- Floor points between the driver's door and where the driver goes: round the back of the car, over the pavement.
local function wayFromCar(a: Agent, model: Model, place: Trips.Place): { Vector3 }
	local root = model.PrimaryPart :: BasePart
	local cf, size = root.CFrame, a.spec.size
	local y = place.pos.Y
	local function at(x: number, z: number): Vector3
		local p = cf * Vector3.new(x, 0, z)
		return Vector3.new(p.X, y, p.Z)
	end
	local side, back = size.X / 2 + 2, size.Z / 2 + 2.6
	return { at(-side, 0.4), at(-side, back), at(side + 1.5, back), at(side + 3.5, back - 5), place.door }
end

local function standAt(rig: Model, at: Vector3, toward: Vector3)
	local spot = at + Vector3.new(0, 3.1, 0)
	local dir = flat(toward - at)
	NpcRig.unseat(rig, CFrame.lookAt(spot, spot + (if dir.Magnitude > 0.1 then dir else Vector3.zAxis)))
end

local function park(a: Agent, now: number)
	if a.specId == BUS then
		-- At the stop: doors open, people off, people on.
		a.stage = "serving"
		a.stageUntil = now + rng:NextNumber(10, 13)
		a.speed, a.accel, a.targetSpeed = 0, 0, 0
		a.waiting, a.blocked, a.stoppedFor = false, false, 0
		stats.stops = (stats.stops or 0) + 1
		local model, service = a.model, buses()
		if model and service then
			service:Serve(model, a.place)
		end
		return
	end
	a.stage = "parked"
	a.stageUntil = now + rng:NextNumber(9, 30)
	a.speed, a.accel, a.targetSpeed = 0, 0, 0
	a.waiting, a.blocked, a.stoppedFor = false, false, 0
	stats.arrived += 1
	local model, rig, place = a.model, a.driver, a.place :: Trips.Place
	if a.tier ~= "physical" or model == nil then
		return
	end
	model:SetAttribute("Parked", true)
	if rig == nil then
		return
	end
	-- A moment to switch off, then out.
	task.delay(1.2, function()
		if
			agents[a.id] ~= a
			or a.driver ~= rig
			or a.model ~= model
			or rig.Parent ~= model
			or a.carjacking
			or a.stage ~= "parked"
		then
			return
		end
		a.driver = nil
		destroyThreatenPrompt(rig)
		LockService:Fit(model, true)
		local path = wayFromCar(a, model, place)
		standAt(rig, path[1], path[2])
		rig.Name = "Driver"
		local peds = pedestrians()
		local house = place.house
		local sent = peds
			and peds:Walk(rig, { path[2], path[3], path[4], path[5] }, 26, function(arrived: boolean)
				if arrived and house then
					peds:Leave(rig)
					rig:Destroy() -- through the door
				end
			end)
		if not sent then
			rig:Destroy()
		end
	end)
end

-- Somebody comes out of the building and walks to the car.
local function board(a: Agent, now: number)
	local model, place = a.model, a.place
	local peds = pedestrians()
	local rig = if model and place and peds then buildDriver(a) else nil
	if model == nil or place == nil or rig == nil then
		a.stage = "leaving"
		return
	end
	a.stage = "boarding"
	a.stageUntil = now + 40
	a.walker = rig
	local path = wayFromCar(a, model, place)
	standAt(rig, path[5], path[4])
	rig.Name = "Driver"
	peds:Walk(rig, { path[4], path[3], path[2], path[1] }, 26, function(arrived: boolean)
		if agents[a.id] ~= a or a.walker ~= rig or a.model ~= model then
			return -- the car is gone: they stroll on
		end
		a.walker = nil
		if not arrived or a.carjacking or LockService:Wanted(model) then
			a.stage = "parked" -- scared off, lost, or somebody is copying the key: the car waits for the next one
			a.stageUntil = os.clock() + 12
			return
		end
		peds:Leave(rig)
		VehicleService:SetLock(model, nil)
		seatDriver(a, model, rig)
		model:SetAttribute("Parked", nil)
		a.stage = "leaving"
		a.stageUntil = os.clock() + 1.5
	end)
end

-- 40 studs of bus can't be steered against a kerb: it follows a smooth curve instead.
local function startCurve(a: Agent, to: Vector3, dir: Vector3, leaving: boolean)
	local root = a.model and a.model.PrimaryPart
	if root == nil then
		return
	end
	local rel = flat(to - root.Position)
	local ahead = rel:Dot(dir)
	if ahead < 8 or root.CFrame.LookVector:Dot(dir) < 0.75 then
		return
	end
	a.glide = {
		progress = a.progress,
		height = 0,
		leaving = leaving,
		curve = {
			from = root.Position,
			dir = dir,
			ahead = ahead,
			aside = rel:Dot(rightOf(dir)),
			done = 0,
			speed = math.clamp(root.AssemblyLinearVelocity:Dot(dir), 0, 26),
		},
	}
	root.Anchored = true
end

-- Off to the next place, when nobody is coming.
local function depart(a: Agent, now: number)
	local g = graph :: RoadGraph.Graph
	local place = a.place :: Trips.Place
	local out = g.out[place.leave][1]
	if now < a.stageUntil then
		return
	end
	if trafficInto(out.to, 52, a) and now - a.stageUntil < 25 then
		return
	end
	local list = occupancy[out.index]
	if list and #list > 0 then
		return
	end
	local nextPlace = choosePlace(a, place.pos)
	setPlace(a, nextPlace)
	a.route = { out }
	a.progress = 0
	a.stage = "drive"
	a.speed = 0
	extendRoute(a)
	stats.departed += 1
	if a.specId == BUS then
		startCurve(a, out.b, place.dir, true)
	end
end

-- Through a garage door the car is moved by script: behind the door there is a building, not a road.
local function startGlide(a: Agent, leaving: boolean)
	local root = a.model and a.model.PrimaryPart
	if root == nil then
		return
	end
	local at = RoadGraph.pointOnEdge(a.route[1], a.progress)
	a.glide = { progress = a.progress, height = root.Position.Y - at.Y, leaving = leaving }
	root.Anchored = true
end

local function stepCurve(a: Agent, model: Model, root: BasePart, curve: Curve, leaving: boolean, dt: number)
	local left = curve.ahead - curve.done
	local wanted = if a.blocked then 0 elseif leaving then 24 else math.min(24, math.sqrt(18 * math.max(left, 0)) + 1.5)
	curve.speed += math.clamp(wanted - curve.speed, -40 * dt, 9 * dt)
	curve.done = math.min(curve.done + curve.speed * dt, curve.ahead)
	local t = curve.done / curve.ahead
	local slope = curve.aside / curve.ahead * 6 * t * (1 - t)
	local right = rightOf(curve.dir)
	local pos = curve.from + curve.dir * curve.done + right * curve.aside * t * t * (3 - 2 * t)
	root.CFrame = root.CFrame:Lerp(CFrame.lookAt(pos, pos + curve.dir + right * slope), 1 - math.exp(-dt * 9))
	local e = a.route[1]
	a.progress = e.length - (1 - t) * math.min(e.length, curve.ahead)
	a.speed = curve.speed
	if t >= 0.999 then
		a.glide = nil
		root.Anchored = false
		root.AssemblyLinearVelocity = if leaving then curve.dir * curve.speed else Vector3.zero
		VehicleService:Adopt(model)
		if not leaving then
			a.speed = 0
		end
	end
end

local function stepGlides(dt: number)
	for _, a in agents do
		local glide = a.glide
		local model = a.model
		local root = model and model.PrimaryPart
		if glide == nil or root == nil or a.carjacking then
			continue
		end
		if glide.curve then
			stepCurve(a, model :: Model, root, glide.curve, glide.leaving, dt)
			continue
		end
		local e = a.route[1]
		local blocked = a.blocked
		if not blocked then
			glide.progress += GLIDE_SPEED * dt
		end
		a.progress = math.min(glide.progress, e.length)
		a.speed = if blocked then 0 else GLIDE_SPEED
		local dir = flat(e.dir).Unit
		local pos = RoadGraph.pointOnEdge(e, a.progress) + Vector3.new(0, glide.height, 0)
		local goal = CFrame.lookAt(pos, pos + dir)
		root.CFrame = root.CFrame:Lerp(goal, 1 - math.exp(-dt * 7))
		if glide.leaving then
			local rideHeight = Graybox.rideHeight(a.spec)
			glide.height += (rideHeight - glide.height) * math.min(1, dt * 3)
			if a.progress > e.length - 9 then
				a.glide = nil
				root.Anchored = false
				root.AssemblyLinearVelocity = dir * GLIDE_SPEED * 0.6
				VehicleService:Adopt(model :: Model)
			end
		elseif glide.progress >= e.length + 4 then
			stats.garaged += 1
			removeAgent(a, true)
		end
	end
end

local function promote(a: Agent)
	local e = a.route[1]
	local pos = RoadGraph.pointOnEdge(e, a.progress)
	local dir = facing(a)
	local model = VehicleService:Spawn(a.specId, CFrame.lookAt(pos, pos + dir), aiFor(a), {
		color = a.color,
		attributes = { TrafficId = a.id },
		promptEnabled = true,
		onPrompt = function(player: Player)
			carjack(a, player)
		end,
		promptText = "Carjack",
		holdDuration = Traffic.carjack.holdSeconds,
		riders = a.specId == BUS,
	})
	model.Name = `Traffic{a.id}_{a.specId}`
	if a.specId == BUS then
		local service = buses()
		if service then
			service:Fill(model, a.id)
		end
	end
	if a.stage == "drive" or a.stage == "leaving" or a.stage == "serving" then
		seatDriver(a, model)
	else
		a.stage = "parked"
		model:SetAttribute("Parked", true)
	end
	LockService:Fit(model, a.stage == "parked")
	local root = model.PrimaryPart :: BasePart
	root.AssemblyLinearVelocity = dir * a.speed
	a.model = model
	a.tier = "physical"
	a.farSince = nil
	local g = graph :: RoadGraph.Graph
	if g.nodes[e.to].kind == "garage" then
		startGlide(a, false)
	elseif g.nodes[e.from].kind == "garage" then
		startGlide(a, true)
	end
	stats.promotions += 1
end

local function demote(a: Agent)
	local model = a.model
	if model and model.PrimaryPart then
		local root = model.PrimaryPart :: BasePart
		if a.stage == "drive" and a.glide == nil then
			trackProgress(a, root.Position, root.CFrame.LookVector)
		end
		a.speed = math.max(0, root.AssemblyLinearVelocity:Dot(flat(a.route[1].dir).Unit))
		VehicleService:Despawn(model)
	end
	a.model = nil
	a.chassis = nil
	a.driver = nil
	a.glide = nil
	a.walker = nil
	if a.stage == "boarding" then
		a.stage = "leaving"
	end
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
	local spare: { { agent: Agent, distance: number } } = {} -- physical cars that could go back to being drawn only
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
			if nearest > 45 and a.glide == nil and a.stage == "drive" and healthy and not a.dead then
				table.insert(spare, { agent = a, distance = nearest })
			end
			if nearest > Traffic.demoteRadius and a.glide == nil and not LockService:Wanted(model) then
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
	table.sort(spare, function(x, y)
		return x.distance < y.distance
	end)
	if not NpcRig.isReady() then
		return -- the driver template is still being built: promoting would yield
	end
	for _, c in candidates do
		if physical >= physicalCap then
			-- Full: the closest cars matter most, so the furthest one makes room.
			local far = table.remove(spare)
			while
				far and (agents[far.agent.id] ~= far.agent or far.agent.tier ~= "physical" or not onLane(far.agent))
			do
				far = table.remove(spare)
			end
			if far == nil or far.distance < c.distance + 30 then
				break
			end
			demote(far.agent)
			physical -= 1
		end
		promote(c.agent)
		physical += 1
	end
end

-- Spawning and despawning ---------------------------------------------------------------

-- An empty bay near a player that nobody is looking at.
local function freeBay(pos: Vector3, viewers: { PlayerPositions.Viewer }): Trips.Place?
	local places = Trips.places()
	for _ = 1, 60 do
		local p = places[rng:NextInteger(1, #places)]
		if p.kind == "bay" and p.owner == nil then
			local d = (p.pos - pos).Magnitude
			if d > 60 and d < Traffic.spawnRingMax then
				local near = PlayerPositions.nearestDistance(p.pos, viewers)
				if
					near > Traffic.snapshotRadius + 20
					or not PlayerPositions.canAnyoneSee(p.pos, Traffic.sightDistance, viewers)
				then
					return p
				end
			end
		end
	end
	return nil
end

-- Cars come out of garages near players: out of the dark, so also in plain sight.
local garageAt: { [number]: number } = {}
local function leaveGarages(viewers: { PlayerPositions.Viewer })
	local g = graph :: RoadGraph.Graph
	local now = os.clock()
	local logical = counts()
	for _, p in Trips.places() do
		if p.kind ~= "garage" or now < (garageAt[p.node] or 0) or logical >= Traffic.logicalCap + 8 then
			continue
		end
		if PlayerPositions.nearestDistance(p.pos, viewers) > Traffic.snapshotRadius then
			continue
		end
		garageAt[p.node] = now + rng:NextNumber(9, 28)
		local out = g.out[p.leave][1]
		if #(occupancy[out.index] or {}) == 0 then
			local a = newAgent(out, 0, 5)
			if a.wander or a.specId == BUS then
				removeAgent(a, false)
			else
				logical += 1
				stats.departed += 1
			end
		end
	end
end

-- The id of a car this player is looking for, when it is time for one and none is around.
local function wantedId(player: Player?, pos: Vector3, now: number): number?
	local want = if player then searches[player] else nil
	if want == nil or now < want.at then
		return nil
	end
	for _, a in agents do
		if a.specId == want.specId and (positionOf(a) - pos).Magnitude < Traffic.spawnRingMax then
			local _, look = TrafficLogic.lookFor(a.id)
			if table.find(want.looks, look) then
				return nil
			end
		end
	end
	if want.id == nil or agents[want.id] then
		want.id = nil
		for _, id in TrafficLogic.idsFor(want.specId, want.looks, rng:NextInteger(0, 65534), 4) do
			if agents[id] == nil then
				want.id = id
				break
			end
		end
	end
	return want.id
end

local function spawnAround(now: number)
	local viewers = PlayerPositions.all()
	-- Logical cars far from everyone go away. First, so a player who has just moved far gets their places in the cap.
	for _, a in agents do
		if
			a.tier == "logical"
			and PlayerPositions.nearestDistance(positionOf(a), viewers) > Traffic.logicalKeepRadius
		then
			removeAgent(a, false)
			stats.despawned += 1
		end
	end
	local logical = counts()
	leaveGarages(viewers)
	for _, v in viewers do
		local near = 0
		for _, a in agents do
			if (positionOf(a) - v.position).Magnitude < Traffic.spawnRingMax then
				near += 1
			end
		end
		-- As many cars as the streets around can take.
		local lanes = 0
		for _, edge in spawnEdges do
			if (edge.a - v.position).Magnitude < Traffic.spawnRingMax then
				lanes += edge.length
			end
		end
		local target = math.min(Traffic.targetCarsPerPlayer, math.round(lanes / Traffic.laneStudsPerCar))
		local need = math.min(target - near, Traffic.spawnPerSecondPerPlayer)
		local special = wantedId(v.player, v.position, now)
		if special then
			need = math.max(need, 1)
		end
		-- The map is large: draw only from streets near this player.
		local nearby: { Edge } = {}
		if need > 0 then
			for _, edge in spawnEdges do
				local d = (RoadGraph.pointOnEdge(edge, edge.length / 2) - v.position).Magnitude
				if d < Traffic.spawnRingMax + edge.length / 2 then
					table.insert(nearby, edge)
				end
			end
			if #nearby == 0 then
				continue
			end
		end
		-- A player who just arrived gets cars closer in (still out of sight).
		local ringMin = if near < target / 2 then Traffic.promoteRadius else Traffic.spawnRingMin
		for _ = 1, need do
			if logical >= Traffic.logicalCap then
				return
			end
			-- Of up to 4 valid spots, take the one nearest the player: spots far out
			-- mostly drive away and despawn.
			local best: { edge: Edge, progress: number, d: number }? = nil
			local found = 0
			for _ = 1, 24 do
				if found >= 4 then
					break
				end
				local edge = nearby[rng:NextInteger(1, #nearby)]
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
			-- A good part of the cars are already at the kerb, their drivers indoors.
			local bay = if rng:NextNumber() < 0.38 then freeBay(v.position, viewers) else nil
			if bay then
				local into = (graph :: RoadGraph.Graph).into[bay.node][1]
				local a = newAgent(into, into.length, 0, bay, special)
				if a.wander or a.specId == BUS then
					removeAgent(a, false)
				else
					a.stage = "parked"
					a.stageUntil = os.clock() + rng:NextNumber(1, 35)
					logical += 1
				end
			elseif best then
				local speed = (graph :: RoadGraph.Graph).nodes[best.edge.to].speedLimit * 0.8
				if stopInfo[best.edge.to] then
					-- No faster than it can still stop at the line ahead.
					local room = math.max(best.edge.length - best.progress - 18, 0)
					speed = math.min(speed, math.sqrt(Traffic.idm.decel * room))
				end
				local a = newAgent(best.edge, best.progress, speed, nil, special)
				local list = occupancy[best.edge.index] or {}
				occupancy[best.edge.index] = list
				table.insert(list, a)
				logical += 1
			end
			if special and agents[special] then
				local want = searches[v.player :: Player]
				want.at, want.id = now + Garages.matchEvery, nil
				special = nil
			end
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

-- A parked car: its driver is indoors, then somebody comes, then it waits for a gap. True while it is not under way.
local function waitsAtKerb(a: Agent, now: number): boolean
	if a.stage == "drive" then
		return false
	end
	a.speed, a.accel, a.targetSpeed = 0, 0, 0
	if a.carjacking then
		return true
	end
	if a.stage == "serving" and now > a.stageUntil then
		a.stage = "leaving"
		a.stageUntil = now
	elseif a.stage == "parked" and now > a.stageUntil then
		if a.model and LockService:Wanted(a.model) then
			a.stageUntil = now + 10 -- somebody is copying its key: it does not drive off meanwhile
		elseif a.tier == "physical" then
			board(a, now)
		else
			a.stage = "leaving"
			a.stageUntil = now
		end
	elseif a.stage == "boarding" and now > a.stageUntil then
		a.stage = "parked"
		a.walker = nil
		a.stageUntil = now + 10
	elseif a.stage == "leaving" then
		if a.tier == "physical" and a.driver == nil then
			a.stage = "parked"
		else
			depart(a, now)
		end
	end
	return a.stage ~= "drive"
end

local function tick(dt: number, now: number)
	updateLights()
	updateTrains()
	rebuildOccupancy()
	collectHazards(now)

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
			if model:GetAttribute("Wreck") == true then
				removeAgent(a, false) -- blown up: VehicleService clears it away
				model:SetAttribute("TrafficId", nil)
				continue
			end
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

		if waitsAtKerb(a, now) then
			continue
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
				local length = a.route[1].length
				if not popEdge(a) then
					a.progress = length
					break
				end
				a.progress -= length
			end
		else
			a.targetSpeed = math.max(0, a.speed + a.accel * 0.5)
			-- Honk after being blocked (not by a light) for 3 s.
			if a.cutOff and now - a.honkedAt > 5 then
				a.honkedAt = now
				honk(model :: Model)
			end
			if a.blocked and a.speed < 1 then
				a.blockedFor += dt
				if a.blockedFor > Traffic.honkAfterSeconds and now - a.honkedAt > 4 then
					a.honkedAt = now
					honk(model :: Model)
				end
			else
				a.blockedFor = 0
			end
		end

		-- At its destination?
		local place = a.place
		if place and #a.route == 1 and a.route[1].to == place.node and a.glide == nil then
			local left = a.route[1].length - a.progress
			if a.specId == BUS and a.tier == "physical" and left > 6 then
				startCurve(a, place.pos, place.dir, false)
			elseif place.kind == "garage" then
				if a.tier == "physical" then
					startGlide(a, false)
				elseif left < 1.5 then
					stats.garaged += 1
					removeAgent(a, false)
					continue
				end
			elseif (left < 1.6 and a.speed < 2) or (left < 5 and a.speed < 0.4) then
				park(a, now)
				continue
			end
		elseif place == nil and not a.wander and rng:NextNumber() < 0.02 then
			setPlace(a, choosePlace(a, pos)) -- none was ready when it set out
		end

		-- Stuck rule: under 1 stud/s for 20 s while not waiting at a light.
		if a.speed < Traffic.stuckSpeed and not a.waiting then
			a.stoppedFor += dt
		else
			a.stoppedFor = 0
		end
		-- A queue that does not dissolve loses its unseen cars.
		a.queuedFor = if a.speed < Traffic.stuckSpeed then a.queuedFor + dt else math.max(0, a.queuedFor - dt * 4)
		if a.queuedFor > 70 and a.tier == "logical" then
			viewers = viewers or PlayerPositions.all()
			if not PlayerPositions.canAnyoneSee(pos, Traffic.sightDistance, viewers) then
				stats.stuckDespawns += 1
				removeAgent(a, false)
				continue
			end
		end
		-- Cars that block each other in the middle of a junction would hold up the whole district.
		local entry = if a.crossing then a.crossing.crossing[a.id] else nil
		local inside = if entry and a.speed < Traffic.stuckSpeed then now - entry.at else 0 -- not the wait at the light
		if inside > 22 then
			viewers = viewers or PlayerPositions.all()
			if inside > 45 or not PlayerPositions.canAnyoneSee(pos, 120, viewers) then
				stats.stuckDespawns += 1
				removeAgent(a, false)
				continue
			end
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
					table.insert(cars, {
						id = a.id,
						edge = e.index,
						fraction = a.progress / math.max(e.length, 1e-3),
						speed = if a.stage == "drive" then math.min(a.speed, 250) else 255,
					})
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

-- Let cars like this one turn up near the player from now on (specId nil: no more). looks: see TrafficLogic.looksOf.
function TrafficService:Want(player: Player, specId: string?, looks: { number }?)
	searches[player] = if specId and looks
		then { specId = specId, looks = looks, at = os.clock() + 8, id = nil }
		else nil
end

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

-- For WitnessService: drivers of physical cars (logical ones are far from every player by definition).
local function witnesses(pos: Vector3, radius: number)
	local list = {}
	for _, a in agents do
		local rig, model = a.driver, a.model
		if a.tier ~= "physical" or a.dead or rig == nil or model == nil or model.PrimaryPart == nil then
			continue
		end
		local eye = model.PrimaryPart.Position + Vector3.new(0, 2, 0)
		if (eye - pos).Magnitude <= radius then
			table.insert(list, {
				model = rig,
				pos = eye,
				ok = function()
					return agents[a.id] == a and a.driver == rig and not a.dead and rig.Parent == model
				end,
			})
		end
	end
	return list
end

-- A bullet hit a driver or passenger rig sitting in a traffic car (WeaponService routes
-- it here). The rig's Humanoid takes the damage; at 0 the driver slumps at the wheel,
-- the car brakes to a stop and is then left on the road with a normal "Drive" prompt.
-- When a player takes it, the slumped driver is pulled out and falls. Returns false when
-- the shot did nothing (not a live traffic driver).
function TrafficService:ShootOccupant(rig: Model, shooter: Player, damage: number, hit: Body.Hit?): boolean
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
	if not Body.take(rig, damage, hit) then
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
	WitnessService:Report(shooter, "KnockdownCivilian", pos)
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
	local moving, waiting, parked, bound = 0, 0, 0, 0
	for _, a in agents do
		if a.speed > 2 then
			moving += 1
		end
		if a.waiting then
			waiting += 1
		end
		if a.stage ~= "drive" then
			parked += 1
		end
		if a.place then
			bound += 1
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
		parked = parked,
		bound = bound,
		arrived = stats.arrived,
		departed = stats.departed,
		garaged = stats.garaged,
		stops = stats.stops or 0,
		places = Trips.readyCount(),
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
			why = a.why,
			committed = a.committed,
			crossing = if a.crossing then a.crossing.id else nil,
			crossingFor = if a.crossing and a.crossing.crossing[a.id]
				then os.clock() - a.crossing.crossing[a.id].at
				else nil,
			turn = if a.route[2] then turnKind[a.route[2].index] else nil,
			halted = a.haltNode,
			gun = a.panicUntil > os.clock(),
			stage = a.stage,
			queued = a.queuedFor,
			glide = a.glide ~= nil,
			stopped = a.stoppedFor,
			kind = (graph :: RoadGraph.Graph).nodes[a.route[1].to].kind,
			axis = if stopInfo[a.route[1].to] then stopInfo[a.route[1].to].axis else nil,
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
	local roads = Shared.Traffic:FindFirstChild("LocalRoads")
	Trips.init(g, if roads then (require :: any)(roads) else nil)
	analyzeGraph(g)
end

function TrafficService:Start()
	WitnessService:AddSource(witnesses)
	if graph == nil then
		return
	end
	task.spawn(NpcRig.warm) -- the first R6 build yields; promotions wait for it
	updateLights()
	local tickEvery = 1 / Traffic.logicalHz
	local snapshotEvery = 1 / Traffic.snapshotHz
	local tickClock, snapshotClock, tierClock, spawnClock = 0, 0, 0, 0
	windowStart = os.clock()
	Net.onServerEvent("CrowdOnFoot", onCrowd)
	Players.PlayerRemoving:Connect(function(player: Player)
		crowds[player] = nil
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		adaptCap(dt, now)
		tickClock += dt
		snapshotClock += dt
		tierClock += dt
		spawnClock += dt
		stepGlides(dt)
		Trips.step(viewSpots)
		if tickClock >= tickEvery then
			local step = math.min(tickClock, 0.25)
			tickClock = 0
			tick(step, now)
		end
		if tierClock >= 0.5 then
			tierClock = 0
			table.clear(viewSpots)
			for _, v in PlayerPositions.all() do
				table.insert(viewSpots, v.position)
			end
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
