--!strict
-- PedestrianService (GAME_PROMPT 7.3): people on the sidewalks. A pool of humanoid
-- NPCs walks the walk graph, waits at crosswalks for the walk signal, and reacts:
-- gunfire within 80 studs makes them flee or cower; a fast car heading at them makes
-- them dive aside. A slow car floors them for a while; a fast one, bullets and blasts kill
-- them, and the body goes flying (Util.Ragdoll). They are WitnessService's first source of
-- callers: state "hide" runs for cover (Util.Cover), "call" is standing there with the phone at the ear.
--
-- Looks come from Shared.Util.Outfit (clothes, faces, hair). Rigs are R6, like the players. The people who sit, talk,
-- queue and dance are not here: every client draws those itself (AmbientCrowdController).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local HeatConfig = require(Shared.Config.Heat)
local Traffic = require(Shared.Config.Traffic)
local TrafficLogic = require(Shared.Logic.TrafficLogic)
local RoadGraph = require(Shared.Traffic.RoadGraph)
local Outfit = require(Shared.Util.Outfit)
local Impact = require(Shared.Logic.Impact)
local Cover = require(Shared.Util.Cover)
local Body = require(ReplicatedStorage.Shared.Util.Body)
local Ragdoll = require(Shared.Util.Ragdoll)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)
local WitnessService = require(script.Parent.WitnessService)
local VehicleService = require(script.Parent.VehicleService)

local WALK_SPEED = 7
local RUN_SPEED = 20
local SPAWN_MIN, SPAWN_MAX = 60, 220
local DESPAWN_RADIUS = 320
local FLEE_SECONDS = 10
local COWER_SECONDS = 8
local KNOCKDOWN_SECONDS = 12
local BODY_SECONDS = 45 -- a body stays this long: time to search it (LootService)
local REFILL_SECONDS = 25 -- and the pool gets somebody new after this

type Ped = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	state: string, -- "walk" | "wait" | "cross" | "flee" | "cower" | "down" | "trip" | "hide" | "call"
	node: number, -- the node it is walking to
	prev: number,
	until_: number,
	threat: Vector3?,
	lastOrder: number,
	orderedTo: Vector3,
	persistent: boolean, -- a fled driver: never counted against the cap
	resume: string?, -- the state a cower interrupted
	path: { Vector3 }?, -- "hide", "trip": the points still to walk (a driver between a car and a door)
	done: ((arrived: boolean) -> ())?,
	guest: boolean?, -- not from the pool: destroyed when it leaves
}

local PedestrianService = {}

local graph: RoadGraph.Graph? = nil
local crosswalk: { [number]: boolean } = {}
local pool: { Model } = {}
local peds: { [Model]: Ped } = {}
local folder: Folder
local poolFolder: Folder
local rng = Random.new()
local coverParams = RaycastParams.new()
coverParams.RespectCanCollide = true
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
	Outfit.dress(model, rng:NextInteger(1, 1e6), if rng:NextNumber() < 0.16 then "office" else "street")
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
	humanoid.Health = 100
	Body.setup(model, "civilian")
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
	p.model:SetAttribute("KeyFor", nil)
	CollectionService:RemoveTag(p.model, "KeyOwner")
	if p.guest then
		p.model:Destroy()
		return
	end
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
		for _ = 1, 60 do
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
		if (unseenFar and p.model:GetAttribute("KeyFor") == nil) or pos.Y < -50 then
			release(p)
		end
	end
end

-- Reactions ----------------------------------------------------------------------------------

-- Something came between a driver and their car or door: whoever sent them is told, and they live on as a passer-by.
local function interrupt(p: Ped)
	local done = p.done
	p.done, p.path = nil, nil
	if done then
		task.spawn(done, false)
	end
end

local function nearestNode(pos: Vector3): number
	local g = graph :: RoadGraph.Graph
	local best, bestD = g.ids[1], math.huge
	for _, id in g.ids do
		local d = (g.nodes[id].pos - pos).Magnitude
		if d < bestD then
			best, bestD = id, d
		end
	end
	return best
end

local function flee(p: Ped, threat: Vector3, now: number)
	if p.state == "down" then
		return
	end
	interrupt(p)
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
	interrupt(p)
	p.state = "cower"
	setAnim(p.model, "cower")
	p.until_ = now + COWER_SECONDS
	p.humanoid.WalkSpeed = 0
	p.humanoid:MoveTo(p.root.Position)
	p.humanoid.Jump = false
end

local function knockDown(p: Ped, velocity: Vector3, spin: number, now: number)
	interrupt(p)
	p.state = "down"
	setAnim(p.model, "")
	p.until_ = now + KNOCKDOWN_SECONDS
	Ragdoll.fling(p.model, velocity, spin)
end

-- Dead for good: the body is out of the crowd, limp, can be searched (tag Lootable) and is gone after BODY_SECONDS. The
-- pool gets a new person.
local function die(p: Ped)
	interrupt(p)
	peds[p.model] = nil
	p.state = "dead"
	setAnim(p.model, "")
	CollectionService:RemoveTag(p.model, "AnimNpc")
	Ragdoll.limp(p.model)
	p.humanoid.Health = 0
	CollectionService:AddTag(p.model, "Lootable")
	task.delay(BODY_SECONDS, p.model.Destroy, p.model)
	if not p.guest then
		task.delay(REFILL_SECONDS, function()
			local fresh = buildPed(rng:NextInteger(100, 9999))
			if fresh then
				fresh.Parent = poolFolder
				table.insert(pool, fresh)
			end
		end)
	end
end

local function getUp(p: Ped, now: number)
	Ragdoll.restore(p.model)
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
			local launch = Impact.carLaunch(speed)
			local velocity = car.vel.Unit * launch.along + Vector3.new(0, launch.up, 0)
			if speed >= Impact.CAR_DEADLY then
				die(p)
				Ragdoll.fling(p.model, velocity, launch.spin)
			else
				if Body.take(p.model, Impact.car(speed) * 0.6, { source = "car" }) then
					die(p)
					Ragdoll.fling(p.model, velocity, launch.spin)
				else
					knockDown(p, velocity, launch.spin, now)
				end
			end
			if car.driver then
				WitnessService:Report(
					car.driver,
					if speed >= Impact.CAR_DEADLY then "KnockdownCivilian" else "HitPedestrian",
					pos
				)
			end
			return
		end
		if
			p.state ~= "call"
			and p.state ~= "hide"
			and dist < 30
			and math.abs(localPos.Y) < car.size.Y + 12 -- not for what flies over
			and rel.Unit:Dot(car.vel.Unit) > 0.85
			and p.state ~= "flee"
		then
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
			interrupt(p)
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
		elseif state == "stand" then
			continue -- waiting for a bus (BusService)
		elseif state == "call" then
			continue -- WitnessService ends it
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
		elseif state == "trip" or state == "hide" then
			local path = p.path
			local target = path and path[1]
			if path == nil or target == nil then
				p.state = "walk"
				continue
			end
			local rel = target - p.root.Position
			local late = now > p.until_
			if late or Vector3.new(rel.X, 0, rel.Z).Magnitude < (if #path == 1 then 1.6 else 2.2) then
				if late then
					table.clear(path)
				else
					table.remove(path, 1)
				end
				if #path > 0 then
					moveTo(p, path[1], now)
				else
					local done = p.done
					p.done, p.path, p.state = nil, nil, "walk"
					p.lastOrder = 0
					if done then
						task.spawn(done, not late)
					end
				end
			elseif now - p.lastOrder > 2 then
				moveTo(p, target, now)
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
		if p.state ~= "call" and p.state ~= "hide" and (p.root.Position - pos).Magnitude <= Traffic.panicRadius then
			if rng:NextNumber() < 0.7 then
				flee(p, pos, now)
				fled += 1
			else
				cower(p, now)
				cowered += 1
			end
		end
	end
	-- The clients' own crowd reacts to this.
	Workspace:SetAttribute("PanicAt", pos + Vector3.new(0, rng:NextNumber(0, 0.01), 0))
	print(`[Peds] gunshot: {fled} fled, {cowered} cowered`)
end

-- Shot or blown up by a player. WeaponService throws the body. Returns false when the model is not one of ours.
function PedestrianService:Shoot(model: Model, shooter: Player, damage: number, hit: Body.Hit?): boolean
	local p = peds[model]
	if p == nil then
		return false
	end
	local at = p.root.Position
	if not Body.take(model, damage, hit) then
		if p.state ~= "down" then
			flee(p, PlayerPositions.of(shooter) or at, os.clock())
		end
	else
		die(p)
	end
	WitnessService:Report(shooter, "KnockdownCivilian", at)
	return true
end

-- The stun gun: twitching on the ground for a while.
function PedestrianService:Stun(model: Model): boolean
	local p = peds[model]
	if p == nil or p.state == "down" then
		return p ~= nil
	end
	knockDown(p, Vector3.new(0, 14, 0), 6, os.clock())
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

-- Sends a rig that is already standing somewhere along a path of floor points; done(true) when it gets there. It counts
-- as a pedestrian on the way (it runs from gunfire, sees crimes, can be hit) and after it, unless Leave takes it away.
function PedestrianService:Walk(
	model: Model,
	path: { Vector3 },
	seconds: number,
	done: (arrived: boolean) -> ()
): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if graph == nil or humanoid == nil or root == nil or #path == 0 then
		return false
	end
	humanoid.PlatformStand = false
	humanoid.WalkSpeed = WALK_SPEED + 1
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local node = nearestNode(path[#path])
	local now = os.clock()
	local p: Ped = {
		model = model,
		humanoid = humanoid,
		root = root,
		state = "trip",
		node = node,
		prev = node,
		until_ = now + seconds,
		threat = nil,
		lastOrder = now,
		orderedTo = path[1],
		persistent = true,
		path = table.clone(path),
		done = done,
		guest = true,
	}
	setAnim(model, "")
	peds[model] = p
	moveTo(p, path[1], now)
	return true
end

-- A rig that waits where it stands, until somebody sends it off (Walk) or frightens it.
function PedestrianService:Stand(model: Model): boolean
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or not PedestrianService:Walk(model, { root.Position }, 1e9, function() end) then
		return false
	end
	local p = peds[model]
	p.state, p.path, p.done = "stand", nil, nil
	return true
end

function PedestrianService:IsStanding(model: Model): boolean
	local p = peds[model]
	return p ~= nil and p.state == "stand"
end

-- Somebody strolling past within `radius` who can be sent elsewhere (Walk).
function PedestrianService:Passerby(pos: Vector3, radius: number): Model?
	for _, p in peds do
		if
			p.state == "walk"
			and not p.guest
			and p.model:GetAttribute("KeyFor") == nil
			and (p.root.Position - pos).Magnitude < radius
		then
			peds[p.model] = nil
			local index = rng:NextInteger(2000, 9999)
			task.spawn(function() -- the pool gets somebody new
				local model = buildPed(index)
				if model then
					model.Parent = poolFolder
					table.insert(pool, model)
				end
			end)
			return p.model
		end
	end
	return nil
end

-- Takes a rig sent by Walk out of the crowd: it stays in the world, for its next owner (a car seat) or to be destroyed.
function PedestrianService:Leave(model: Model)
	peds[model] = nil
end

-- Somebody nearby turns out to own a parked car: attribute KeyFor = its lock id, tag "KeyOwner". They go on strolling and
-- are not cleared away. nil when nobody can be found.
function PedestrianService:Owner(pos: Vector3, lockId: number): Model?
	local best, score = nil :: Ped?, math.huge
	for _, p in peds do
		local d = (p.root.Position - pos).Magnitude
		if
			(p.state == "walk" or p.state == "wait")
			and not p.guest
			and p.model:GetAttribute("KeyFor") == nil
			and d > 25
			and d < 240
		then
			local s = math.abs(d - 70)
			if s < score then
				best, score = p, s
			end
		end
	end
	local g = graph
	if best == nil and g ~= nil then
		local model = table.remove(pool)
		for _ = 1, 400 do
			local id = g.ids[rng:NextInteger(1, #g.ids)]
			local at = g.nodes[id].pos
			local d = (at - pos).Magnitude
			if model and d > 40 and d < 200 then
				local links = g.out[id]
				best = activate(model, at + Vector3.new(0, 3, 0), if #links > 0 then links[1].to else id, id, true)
				break
			end
		end
		if best == nil and model then
			table.insert(pool, model)
		end
	end
	if best == nil then
		return nil
	end
	best.model:SetAttribute("KeyFor", lockId)
	CollectionService:AddTag(best.model, "KeyOwner")
	return best.model
end

function PedestrianService:Disown(model: Model)
	model:SetAttribute("KeyFor", nil)
	CollectionService:RemoveTag(model, "KeyOwner")
end

-- For WitnessService: everybody on their feet within `radius`.
local function witnesses(pos: Vector3, radius: number)
	local list = {}
	for _, p in peds do
		local eye = p.root.Position + Vector3.new(0, 1.5, 0)
		if (eye - pos).Magnitude > radius or p.state == "down" or p.state == "trip" then
			continue
		end
		table.insert(list, {
			model = p.model,
			pos = eye,
			ok = function()
				return peds[p.model] == p and p.state ~= "down" and p.humanoid.Health > 0
			end,
			hide = function(threat: Vector3)
				interrupt(p)
				coverParams.FilterDescendantsInstances = { folder, Workspace:FindFirstChild("Vehicles") or folder }
				local now = os.clock()
				local path = Cover.find(p.root.Position, threat, coverParams)
				if path == nil then
					flee(p, threat, now)
					return
				end
				p.state = "hide"
				p.path = path
				p.until_ = now + HeatConfig.hideSeconds
				p.humanoid.WalkSpeed = RUN_SPEED
				setAnim(p.model, "flee")
				moveTo(p, path[1], now)
			end,
			hidden = function()
				return p.state ~= "hide" and (p.state ~= "flee" or p.humanoid.MoveDirection.Magnitude < 0.1)
			end,
			start = function()
				interrupt(p)
				p.state = "call"
				p.humanoid.WalkSpeed = 0
				p.humanoid:MoveTo(p.root.Position)
				setAnim(p.model, "call")
			end,
			stop = function()
				p.state = "walk"
				flee(p, pos, os.clock())
			end,
		})
	end
	return list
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
	WitnessService:AddSource(witnesses)
	task.spawn(fillPool)
	local tickClock, spawnClock = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		tickClock += dt
		spawnClock += dt
		if tickClock >= 0.2 then
			tickClock = 0
			tick(os.clock())
		end
		if spawnClock >= 0.5 then
			spawnClock = 0
			spawnAround()
		end
	end)
end

return PedestrianService
