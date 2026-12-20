--!strict
-- PedestrianService (GAME_PROMPT 7.3): people on the sidewalks. A pool of humanoid
-- NPCs walks the walk graph, waits at crosswalks for the walk signal, and reacts:
-- gunfire within 80 studs makes them flee or cower; a fast car heading at them makes
-- them dive aside; a car that hits them knocks them down for 12 s. They also witness
-- crimes (ReportCrime): a witness who still sees the criminal 4 s later reports it to
-- HeatService.
--
-- ASSUMPTION: looks are body colors only, from Players:CreateHumanoidModelFromDescription
-- with default body parts; no catalog clothing ids. Rigs are R6, like the players.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Traffic = require(Shared.Config.Traffic)
local TrafficLogic = require(Shared.Logic.TrafficLogic)
local RoadGraph = require(Shared.Traffic.RoadGraph)
local HeatConfig = require(Shared.Config.Heat)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)
local HeatService = require(script.Parent.HeatService)
local VehicleService = require(script.Parent.VehicleService)

local WALK_SPEED = 7
local RUN_SPEED = 20
local SPAWN_MIN, SPAWN_MAX = 60, 220
local DESPAWN_RADIUS = 320
local FLEE_SECONDS = 10
local COWER_SECONDS = 8
local KNOCKDOWN_SECONDS = 12
local WITNESS_RADIUS = 60
local SKIN = {
	Color3.fromRGB(255, 220, 185),
	Color3.fromRGB(234, 192, 150),
	Color3.fromRGB(198, 140, 95),
	Color3.fromRGB(141, 96, 63),
	Color3.fromRGB(92, 60, 40),
}
local CLOTHES = {
	Color3.fromRGB(40, 60, 110),
	Color3.fromRGB(150, 40, 40),
	Color3.fromRGB(35, 35, 40),
	Color3.fromRGB(220, 220, 220),
	Color3.fromRGB(60, 110, 70),
	Color3.fromRGB(200, 150, 50),
	Color3.fromRGB(120, 80, 140),
	Color3.fromRGB(90, 140, 170),
	Color3.fromRGB(160, 110, 80),
}

type Ped = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	state: string, -- "walk" | "wait" | "cross" | "flee" | "cower" | "down"
	node: number, -- the node it is walking to
	prev: number,
	until_: number,
	threat: Vector3?,
	lastOrder: number,
	orderedTo: Vector3,
	persistent: boolean, -- a fled driver: never counted against the cap
	resume: string?, -- the state a cower interrupted
}

local PedestrianService = {}

local graph: RoadGraph.Graph? = nil
local crosswalk: { [number]: boolean } = {}
local pool: { Model } = {}
local peds: { [Model]: Ped } = {}
local folder: Folder
local poolFolder: Folder
local rng = Random.new()
local TrafficServiceModule: any = nil

local function traffic(): any
	if TrafficServiceModule == nil then
		local module = script.Parent:FindFirstChild("TrafficService")
		TrafficServiceModule = if module then (require :: any)(module) else false
	end
	return TrafficServiceModule or nil
end

-- Client animation state (NpcAnimController); only writes on change.
local function setAnim(model: Model, value: string)
	if model:GetAttribute("NpcAnim") ~= value then
		model:SetAttribute("NpcAnim", value)
	end
end

-- Pool --------------------------------------------------------------------------------

local function buildPed(index: number): Model?
	local desc = Instance.new("HumanoidDescription")
	local skin = SKIN[rng:NextInteger(1, #SKIN)]
	local shirt = CLOTHES[rng:NextInteger(1, #CLOTHES)]
	local pants = CLOTHES[rng:NextInteger(1, #CLOTHES)]
	desc.HeadColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.TorsoColor = shirt
	desc.LeftLegColor = pants
	desc.RightLegColor = pants
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6) -- the game is R6
	end)
	if not ok or model == nil then
		warn(`[Peds] could not build a pedestrian: {model}`)
		return nil
	end
	model.Name = `Pedestrian{index}`
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.WalkSpeed = WALK_SPEED
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanTouch = false
		end
	end
	for _, inst in model:GetDescendants() do
		if inst:IsA("LuaSourceContainer") then
			inst:Destroy() -- the stock Animate script never runs on an NPC
		end
	end
	CollectionService:AddTag(model, "AnimNpc")
	model:SetAttribute("NpcAnim", "")
	model:SetAttribute("NpcSeed", math.random(0, 9999))
	model:SetAttribute("Pedestrian", true)
	return model
end

local function fillPool()
	for i = 1, Traffic.pedestrianCap + 4 do
		local model = buildPed(i)
		if model then
			model.Parent = poolFolder
			table.insert(pool, model)
		end
		task.wait()
	end
	print(`[Peds] pool ready: {#pool} pedestrians`)
end

-- Walking --------------------------------------------------------------------------------

local function nodePos(id: number): Vector3
	return (graph :: RoadGraph.Graph).nodes[id].pos + Vector3.new(0, 3, 0)
end

local function moveTo(p: Ped, target: Vector3, now: number)
	p.orderedTo = target
	p.lastOrder = now
	p.humanoid:MoveTo(target)
end

local function isCrossing(a: number, b: number): boolean
	return crosswalk[a] == true and crosswalk[b] == true
end

-- Which traffic axis the crossing from a to b walks across: walking along X crosses
-- a street whose traffic runs north-south.
local function crossedAxis(a: number, b: number): string
	local g = graph :: RoadGraph.Graph
	local d = g.nodes[b].pos - g.nodes[a].pos
	return if math.abs(d.X) > math.abs(d.Z) then "NS" else "EW"
end

local function pickNext(p: Ped): number
	local g = graph :: RoadGraph.Graph
	local options = {}
	for _, e in g.out[p.node] do
		if e.to ~= p.prev then
			table.insert(options, e.to)
		end
	end
	if #options == 0 then
		return p.prev
	end
	return options[rng:NextInteger(1, #options)]
end

local function walkAllowed(a: number, b: number): boolean
	local svc = traffic()
	if svc == nil then
		return true
	end
	local intersection = (graph :: RoadGraph.Graph).nodes[a].intersection
	local phase, left = svc:GetPhase(intersection)
	return TrafficLogic.walkAllowed(phase, crossedAxis(a, b), left)
end

-- Arrived at p.node: choose where next, waiting at the curb if that is a crossing.
local function arrive(p: Ped, now: number)
	local nextNode = pickNext(p)
	p.prev, p.node = p.node, nextNode
	if isCrossing(p.prev, p.node) then
		if walkAllowed(p.prev, p.node) then
			p.state = "cross"
			setAnim(p.model, "")
		else
			p.state = "wait"
			setAnim(p.model, "")
			p.humanoid:MoveTo(p.root.Position)
			return
		end
	else
		p.state = "walk"
		setAnim(p.model, "")
	end
	moveTo(p, nodePos(p.node), now)
end

-- Spawning -----------------------------------------------------------------------------------

local function activate(model: Model, at: Vector3, node: number, prev: number, persistent: boolean): Ped
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	model:PivotTo(CFrame.lookAt(at, Vector3.new(nodePos(node).X, at.Y, nodePos(node).Z) + Vector3.new(0.01, 0, 0)))
	humanoid.PlatformStand = false
	humanoid.WalkSpeed = WALK_SPEED
	humanoid.Health = humanoid.MaxHealth
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local p: Ped = {
		model = model,
		humanoid = humanoid,
		root = root,
		state = "walk",
		node = node,
		prev = prev,
		until_ = 0,
		threat = nil,
		lastOrder = 0,
		orderedTo = at,
		persistent = persistent,
	}
	setAnim(model, "")
	peds[model] = p
	moveTo(p, nodePos(node), os.clock())
	return p
end

local function release(p: Ped)
	peds[p.model] = nil
	setAnim(p.model, "")
	p.humanoid:MoveTo(p.root.Position)
	p.model.Parent = poolFolder
	table.insert(pool, p.model)
end

local function activeCount(): number
	local n = 0
	for _, p in peds do
		if not p.persistent then
			n += 1
		end
	end
	return n
end

local function spawnAround()
	local g = graph :: RoadGraph.Graph
	local viewers = PlayerPositions.all()
	local cap = math.min(Traffic.pedestrianCap, Traffic.pedestriansPerPlayer * #viewers)
	local active = activeCount()
	for _, v in viewers do
		if active >= cap or #pool == 0 then
			break
		end
		local near = 0
		for _, p in peds do
			if (p.root.Position - v.position).Magnitude < SPAWN_MAX then
				near += 1
			end
		end
		if near >= Traffic.pedestriansPerPlayer then
			continue
		end
		for _ = 1, 30 do
			local id = g.ids[rng:NextInteger(1, #g.ids)]
			local pos = g.nodes[id].pos
			local d = (pos - v.position).Magnitude
			if d < SPAWN_MIN or d > SPAWN_MAX then
				continue
			end
			if d < 150 and PlayerPositions.canAnyoneSee(pos, 150, viewers) then
				continue
			end
			local model = table.remove(pool) :: Model
			local links = g.out[id]
			local nextNode = if #links > 0 then links[rng:NextInteger(1, #links)].to else id
			activate(model, pos + Vector3.new(0, 3, 0), nextNode, id, false)
			active += 1
			break
		end
	end
	-- Far from everyone and unseen: back to the pool.
	for _, p in peds do
		local pos = p.root.Position
		local unseenFar = PlayerPositions.nearestDistance(pos, viewers) > DESPAWN_RADIUS
			and not PlayerPositions.canAnyoneSee(pos, Traffic.sightDistance, viewers)
		if unseenFar or pos.Y < -50 then
			release(p)
		end
	end
end

-- Reactions ----------------------------------------------------------------------------------

local function flee(p: Ped, threat: Vector3, now: number)
	if p.state == "down" then
		return
	end
	p.state = "flee"
	setAnim(p.model, "flee")
	p.threat = threat
	p.until_ = now + FLEE_SECONDS
	p.humanoid.WalkSpeed = RUN_SPEED
	local away = p.root.Position - threat
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.1 then
		away = Vector3.new(1, 0, 0)
	end
	-- Run to the walk node that leads most directly away from the threat.
	local g = graph :: RoadGraph.Graph
	local best, bestScore = p.node, -math.huge
	for _, id in g.ids do
		local rel = g.nodes[id].pos - p.root.Position
		local dist = rel.Magnitude
		if dist > 20 and dist < 90 then
			local score = Vector3.new(rel.X, 0, rel.Z).Unit:Dot(away.Unit) * 100 - math.abs(dist - 60)
			if score > bestScore then
				best, bestScore = id, score
			end
		end
	end
	p.prev, p.node = p.node, best
	moveTo(p, nodePos(best), now)
end

local function cower(p: Ped, now: number)
	if p.state == "down" then
		return
	end
	if p.state ~= "cower" then
		p.resume = p.state
	end
	p.state = "cower"
	setAnim(p.model, "cower")
	p.until_ = now + COWER_SECONDS
	p.humanoid.WalkSpeed = 0
	p.humanoid:MoveTo(p.root.Position)
	p.humanoid.Jump = false
end

local function knockDown(p: Ped, carVelocity: Vector3, now: number)
	p.state = "down"
	setAnim(p.model, "")
	p.until_ = now + KNOCKDOWN_SECONDS
	p.humanoid.PlatformStand = true
	p.root.AssemblyLinearVelocity = carVelocity * 0.8 + Vector3.new(0, 25, 0)
	p.root.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6))
	print(`[Peds] {p.model.Name} knocked down at {math.round(carVelocity.Magnitude)} studs/s`)
end

local function getUp(p: Ped, now: number)
	p.humanoid.PlatformStand = false
	local pos = p.root.Position
	p.model:PivotTo(CFrame.new(pos.X, math.max(pos.Y, 3.6), pos.Z))
	p.humanoid.WalkSpeed = WALK_SPEED
	-- Rejoin the walk graph at the nearest node.
	local g = graph :: RoadGraph.Graph
	local best, bestD = p.node, math.huge
	for _, id in g.ids do
		local d = (g.nodes[id].pos - pos).Magnitude
		if d < bestD then
			best, bestD = id, d
		end
	end
	p.prev, p.node = best, best
	p.state = "walk"
	setAnim(p.model, "")
	arrive(p, now)
end

-- Cars: dive out of the way, or get hit.
type CarInfo = { pos: Vector3, vel: Vector3, cf: CFrame, size: Vector3, driver: Player? }

local function checkCars(p: Ped, cars: { CarInfo }, now: number)
	if p.state == "down" then
		return
	end
	local pos = p.root.Position
	for _, car in cars do
		local rel = pos - car.pos
		rel = Vector3.new(rel.X, 0, rel.Z)
		local speed = car.vel.Magnitude
		if speed < 15 then
			continue
		end
		local dist = rel.Magnitude
		-- Hit: inside the car's footprint (plus a stud), and the car is moving toward us.
		local localPos = car.cf:PointToObjectSpace(pos)
		if
			math.abs(localPos.X) < car.size.X / 2 + 1
			and math.abs(localPos.Z) < car.size.Z / 2 + 1
			and math.abs(localPos.Y) < car.size.Y
			and car.vel:Dot(rel) > 0
		then
			knockDown(p, car.vel, now)
			if car.driver then
				PedestrianService:ReportCrime(car.driver, "HitPedestrian", pos)
			end
			return
		end
		if dist < 30 and rel.Unit:Dot(car.vel.Unit) > 0.85 and p.state ~= "flee" then
			-- Dive to whichever side is away from the car's path.
			local side = Vector3.new(-car.vel.Z, 0, car.vel.X).Unit
			if rel:Dot(side) < 0 then
				side = -side
			end
			p.root.AssemblyLinearVelocity = side * 35 + Vector3.new(0, 18, 0)
			p.humanoid.Jump = true
			flee(p, car.pos, now)
			return
		end
	end
end

local function tick(now: number)
	local cars: { CarInfo } = {}
	for _, model in VehicleService:GetCars() do
		local root = model.PrimaryPart
		local hull = model:FindFirstChild("Hull") :: BasePart?
		if root then
			local size = if hull then Vector3.new(hull.Size.X, hull.Size.Y + 4, hull.Size.Z) else model:GetExtentsSize()
			local seat = model:FindFirstChild("DriverSeat", true) :: VehicleSeat?
			local occupant = seat and seat.Occupant
			local driver = if occupant then Players:GetPlayerFromCharacter(occupant.Parent) else nil
			table.insert(cars, {
				pos = root.Position,
				vel = root.AssemblyLinearVelocity,
				cf = root.CFrame,
				size = size,
				driver = driver,
			})
		end
	end
	for _, p in peds do
		if p.model.Parent ~= folder then
			peds[p.model] = nil
			continue
		end
		if p.humanoid.Health <= 0 then
			continue
		end
		checkCars(p, cars, now)
		local state = p.state
		if state == "down" then
			if now > p.until_ then
				getUp(p, now)
			end
		elseif state == "cower" then
			if now > p.until_ then
				p.humanoid.WalkSpeed = WALK_SPEED
				setAnim(p.model, "")
				if p.resume == "wait" then
					-- It was waiting at the kerb: wait again, and cross when the signal allows.
					p.state = "wait"
				else
					p.state = "walk"
					moveTo(p, nodePos(p.node), now)
				end
				p.resume = nil
			end
		elseif state == "wait" then
			if walkAllowed(p.prev, p.node) then
				p.state = "cross"
				setAnim(p.model, "")
				moveTo(p, nodePos(p.node), now)
			end
		else
			local target = nodePos(p.node)
			local flatDist = Vector3.new(target.X - p.root.Position.X, 0, target.Z - p.root.Position.Z).Magnitude
			if state == "flee" and now > p.until_ then
				p.humanoid.WalkSpeed = WALK_SPEED
				p.state = "walk"
				setAnim(p.model, "")
				p.threat = nil
			end
			if flatDist < 2.5 then
				if p.state == "flee" and p.threat then
					flee(p, p.threat, now)
				else
					arrive(p, now)
				end
			elseif now - p.lastOrder > 4 then
				moveTo(p, target, now) -- MoveTo gives up after 8 s; keep it fresh
			end
		end
	end
end

-- Public API --------------------------------------------------------------------------

-- Gunfire at pos: people within 80 studs flee (70%) or cower (30%).
function PedestrianService:Gunshot(pos: Vector3)
	local now = os.clock()
	local fled, cowered = 0, 0
	for _, p in peds do
		if (p.root.Position - pos).Magnitude <= Traffic.panicRadius then
			if rng:NextNumber() < 0.7 then
				flee(p, pos, now)
				fled += 1
			else
				cower(p, now)
				cowered += 1
			end
		end
	end
	print(`[Peds] gunshot: {fled} fled, {cowered} cowered`)
end

-- Shot by a player: the pedestrian is knocked down (they never die) and anyone who
-- sees it can report it. Returns false when the model is not one of our pedestrians.
function PedestrianService:Shoot(model: Model, shooter: Player, dir: Vector3): boolean
	local p = peds[model]
	if p == nil then
		return false
	end
	if p.state ~= "down" then
		local now = os.clock()
		knockDown(p, dir.Unit * 20, now)
		PedestrianService:ReportCrime(shooter, "KnockdownCivilian", p.root.Position)
	end
	return true
end

-- A pulled-out or bailing driver: a pedestrian at pos running from threat. Not counted
-- against the cap, so it always appears.
function PedestrianService:SpawnFleeing(pos: Vector3, threat: Vector3)
	local g = graph
	if g == nil then
		return
	end
	local model = table.remove(pool)
	if model == nil then
		model = buildPed(1000 + rng:NextInteger(1, 9999))
	end
	if model == nil then
		return
	end
	local near, nearD = g.ids[1], math.huge
	for _, id in g.ids do
		local d = (g.nodes[id].pos - pos).Magnitude
		if d < nearD then
			near, nearD = id, d
		end
	end
	local p = activate(model, pos, near, near, true)
	flee(p, threat, os.clock())
end

local function trafficWitnessSees(at: Vector3): number
	local n = 0
	local svc = traffic()
	if svc then
		for _, w in svc:GetWitnesses(at, WITNESS_RADIUS) do
			if PlayerPositions.hasSight(w.position, at) then
				n += 1
			end
		end
	end
	return n
end

-- Who saw a crime at pos: pedestrians and traffic drivers within 60 studs with a line
-- of sight. If one of them still sees the criminal Heat.witnessDelay (4 s) later, the
-- crime goes to HeatService; breaking line of sight first means it never does.
-- Returns the number of witnesses at the time of the crime.
function PedestrianService:ReportCrime(player: Player, kind: string, pos: Vector3): number
	local seen: { Ped } = {}
	for _, p in peds do
		local eye = p.root.Position + Vector3.new(0, 1.5, 0)
		if (eye - pos).Magnitude <= WITNESS_RADIUS and PlayerPositions.hasSight(eye, pos) and p.state ~= "down" then
			table.insert(seen, p)
		end
	end
	local drivers = trafficWitnessSees(pos)
	local witnesses = #seen + drivers
	print(`[Crime] {kind} by {player.Name} at ({math.round(pos.X)}, {math.round(pos.Z)}): {witnesses} witnesses`)
	if witnesses == 0 then
		return 0
	end
	task.delay(HeatConfig.witnessDelay, function()
		if player.Parent ~= Players then
			return
		end
		local now = PlayerPositions.of(player)
		if now == nil then
			return
		end
		local still = false
		for _, p in seen do
			if p.model.Parent == folder and p.state ~= "down" and p.humanoid.Health > 0 then
				local eye = p.root.Position + Vector3.new(0, 1.5, 0)
				if (eye - now).Magnitude <= WITNESS_RADIUS + 30 and PlayerPositions.hasSight(eye, now) then
					still = true
					break
				end
			end
		end
		if not still and drivers > 0 then
			still = trafficWitnessSees(now) > 0
		end
		if still then
			HeatService:Crime(player, kind, now)
		else
			print(`[Crime] {kind} by {player.Name}: no witness still saw them`)
		end
	end)
	return witnesses
end

function PedestrianService:GetStats(): { [string]: number }
	local states: { [string]: number } = { active = 0, pool = #pool }
	for _, p in peds do
		states.active += 1
		states[p.state] = (states[p.state] or 0) + 1
	end
	return states
end

-- Lifecycle --------------------------------------------------------------------------

function PedestrianService:Init()
	local parts = CollectionService:GetTagged("WalkNode")
	if #parts == 0 then
		warn("[Peds] no WalkNode parts: pedestrians are off")
		return
	end
	local g = RoadGraph.fromInstances(parts)
	local errors = RoadGraph.validate(g, { twoWay = true })
	if #errors > 0 then
		warn(`[Peds] walk graph has {#errors} errors (first: {errors[1]}); pedestrians are off`)
		return
	end
	for _, part in parts do
		local id = part:GetAttribute("Id")
		if type(id) == "number" and part:GetAttribute("Crosswalk") == true then
			crosswalk[id] = true
		end
	end
	graph = g
	local old = Workspace:FindFirstChild("Pedestrians")
	if old then
		old:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Pedestrians"
	folder.Parent = Workspace
	poolFolder = Instance.new("Folder")
	poolFolder.Name = "PedestrianPool"
	poolFolder.Parent = ServerStorage
end

function PedestrianService:Start()
	if graph == nil then
		return
	end
	task.spawn(fillPool)
	local tickClock, spawnClock = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		tickClock += dt
		spawnClock += dt
		if tickClock >= 0.2 then
			tickClock = 0
			tick(os.clock())
		end
		if spawnClock >= 1 then
			spawnClock = 0
			spawnAround()
		end
	end)
end

return PedestrianService
