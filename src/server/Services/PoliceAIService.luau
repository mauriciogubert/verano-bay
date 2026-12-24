--!strict
-- PoliceAIService (GAME_PROMPT 7.4): AI police cars chase players with Heat.
--   * Cars per suspect come from Config.Heat.response; the global cap is 12, and the
--     highest Heat is served first.
--   * Cruisers and vans drive out of the nearest police station (PoliceExit), army vehicles out of Fort Gannet
--     (ArmyExit). From a station further than LOCAL studs away they join the chase part of the way along that same
--     route, out of everybody's sight. VehicleService AI input drives them.
--   * Far away they follow an A* route on the road graph; inside 150 studs they steer
--     straight at where the suspect will be in 1 s. Heat 3+: PIT at the rear corner,
--     shooting (on foot: 10 damage at 30%; driving: tire hits), a roadblock ahead
--     every 60 s. What comes at each level is Config.Heat.response. Helicopters: HeliService. Dogs: DogService.
--     Tank guns: TankService. One star: officers use a taser and arrest; from two on they shoot.
--   * Every car and van carries a crew of two visible officers (NpcRig rigs). A stopped unit
--     near an on-foot suspect puts the whole crew out; they run at the suspect. A downed
--     officer is never replaced. When the suspect leaves on wheels or gets far away the
--     living officers walk back to their doors and the unit drives again.
--   * A cruiser with nobody in it parks with its siren on and shows a "Drive" prompt (not to
--     police players). Taking it frees the unit, gives Heat and leaves the officers on foot.
--     A unit with no crew, or a stolen one, only frees its slot after Police.replaceDelay.
--   * Police sight feeds HeatService through its sight provider.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local HeatConfig = require(Shared.Config.Heat)
local HeatLogic = require(Shared.Logic.Heat)
local Police = require(Shared.Config.Police)
local Vehicles = require(Shared.Config.Vehicles)
local VehicleMath = require(Shared.Logic.VehicleMath)
local RoadGraph = require(Shared.Traffic.RoadGraph)
local Chassis = require(Shared.Vehicles.Chassis)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)
local Notify = require(script.Parent.Parent.Util.Notify)
local Body = require(game:GetService("ReplicatedStorage").Shared.Util.Body)
local Limbs = require(game:GetService("ReplicatedStorage").Shared.Logic.Limbs)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local Loadout = require(script.Parent.Parent.Util.Loadout)
local NpcShot = require(script.Parent.Parent.Util.NpcShot)
local HeatService = require(script.Parent.HeatService)
local TrafficService = require(script.Parent.TrafficService)
local VehicleService = require(script.Parent.VehicleService)

type Edge = RoadGraph.Edge

-- One officer of a crew. state: "seated" | "out" (chasing) | "returning" (walking back to
-- the door) | "orphan" (on foot, no cruiser) | "down" | "gone".
type Member = {
	rig: Model,
	humanoid: Humanoid,
	unit: Unit?,
	target: Player?, -- orphans only: who they still chase
	state: string,
	seatIndex: number, -- 1 = driver, 2 = passenger: the seat it sits in or last sat in
	returnAt: number,
	unseenSince: number?,
	checkAt: number,
	wander: Vector3, -- the way an orphan walks off
	nextShot: number,
	nextTaser: number,
	kit: string, -- Loadout.KITS
}

type Crew = { alive: number, out: { Member }, members: { Member } }

type Unit = {
	id: number,
	model: Model,
	spec: Vehicles.VehicleSpec,
	kind: string, -- "car" | "swat" | "humvee" | "tank" | "roadblock"
	target: Player?,
	path: { Edge }?,
	pathIndex: number,
	nextPath: number,
	stuckSince: number?,
	reverseUntil: number,
	lastShot: number,
	crew: Crew,
	crewState: string, -- "building" (the rigs load slowly) | "ready" | "none" (no rig could be built)
	parked: boolean, -- holds still: crew on foot, nobody aboard, or still loading
	abandoned: boolean, -- nobody is seated: the "Drive" prompt is up
	lostAt: number?, -- when the last living officer went down
	leaving: boolean,
	leaveAt: number,
	expires: number, -- roadblocks only
	lastSpeed: number,
	goalPos: Vector3?, -- where the suspect was when the route was planned
	pathAt: number,
	markPos: Vector3, -- where it was when it last got anywhere
	markAt: number,
	slowSince: number?, -- crawling or standing, with somebody to catch
}

type Prop = { part: BasePart, kind: string, expires: number, units: { Unit } }
-- What answers a call: the car, who is in it, how many, and where it comes from.
type Kind = { spec: string, seats: number, kit: string, from: string }
local KINDS: { [string]: Kind } = {
	car = { spec = Police.carId, seats = 2, kit = "patrol", from = "PoliceExit" },
	swat = { spec = Police.swatId, seats = 4, kit = "swat", from = "PoliceExit" },
	humvee = { spec = "HaldenBulwark", seats = 2, kit = "soldier", from = "ArmyExit" },
	tank = { spec = "Juggernaut", seats = 0, kit = "soldier", from = "ArmyExit" },
}
local ORDER = { "car", "swat", "humvee", "tank" }
local LOCAL = 900 -- studs: a station this close sends its cars all the way itself
local JOIN_MIN, JOIN_MAX = 380, 700 -- studs before the suspect where a unit from further away joins
local TANK_RANGE = 330

local PoliceAIService = {}

local HOLD: Chassis.Input = { throttle = 0, steer = 0, handbrake = true }
local OFFICER_SKIN = Color3.fromRGB(234, 192, 150)
local OFFICER_UNIFORM = Color3.fromRGB(30, 40, 75)

local units: { [number]: Unit } = {}
local roster: { Member } = {} -- every officer that is not downed or gone, seated or not
-- A stolen cruiser's slot stays taken until it expires (Police.replaceDelay).
local slotHolds: { { player: Player, kind: string, expires: number } } = {}
local nextId = 0
local graph: RoadGraph.Graph? = nil
local sights: { (player: Player, pos: Vector3) -> boolean } = {} -- helicopters
local blockedSince: { [Player]: number } = {}
local lazy: { [string]: any } = {}
local props: { Prop } = {}
local lastRoadblock: { [Player]: number } = {}
local lastSpikes: { [Player]: number } = {}
local folder: Folder
local rng = Random.new()
local HealthServiceModule: any = nil

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Services that need this one themselves are fetched when first used.
local function service(name: string): any
	lazy[name] = lazy[name] or (require :: any)(script.Parent:FindFirstChild(name))
	return lazy[name]
end

-- Damage goes through HealthService once it exists (Phase 3d), so downs work.
local function damagePlayer(player: Player, amount: number, source: string)
	if HealthServiceModule == nil then
		local module = script.Parent:FindFirstChild("HealthService")
		HealthServiceModule = if module then (require :: any)(module) else false
	end
	if HealthServiceModule then
		HealthServiceModule:Damage(player, amount, source, nil)
		return
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:TakeDamage(amount)
	end
end

type Suspect = { pos: Vector3, vel: Vector3, car: Model?, carRoot: BasePart?, heat: number }

local function suspectOf(player: Player?): Suspect?
	if
		player == nil
		or player.Parent ~= Players
		or player:GetAttribute("Jailed") == true
		or player:GetAttribute("Downed") == true
	then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil or humanoid.Health <= 0 then
		return nil
	end
	local seat = humanoid.SeatPart
	local car = if seat and seat.Parent and seat.Parent:IsA("Model") then seat.Parent :: Model else nil
	local body = if car and car.PrimaryPart then car.PrimaryPart else root
	return {
		pos = body.Position,
		vel = body.AssemblyLinearVelocity,
		car = car,
		carRoot = if car then car.PrimaryPart else nil,
		heat = HeatService:GetHeat(player),
	}
end

local function rootOf(unit: Unit): BasePart?
	local root = unit.model.PrimaryPart
	if root == nil or not root:IsDescendantOf(Workspace) then
		return nil
	end
	return root
end

-- Lanes only: no kerb bays, no garages.
local function isStreet(e: Edge): boolean
	local g = graph :: RoadGraph.Graph
	local a, b = g.nodes[e.from].kind, g.nodes[e.to].kind
	return a ~= "bay" and b ~= "bay" and a ~= "bus" and b ~= "bus" and a ~= "garage" and b ~= "garage"
end

-- Node at the end of the lane nearest to pos, heading roughly along `heading`.
local function nodeNear(pos: Vector3, heading: Vector3?): number?
	local g = graph
	if g == nil then
		return nil
	end
	local h = if heading and flat(heading).Magnitude > 1 then flat(heading).Unit else nil
	local edge = RoadGraph.nearestEdge(g, pos, function(e: Edge): boolean
		return isStreet(e) and (h == nil or flat(e.dir).Unit:Dot(h) > 0.3)
	end)
	if edge == nil and h then
		edge = RoadGraph.nearestEdge(g, pos, isStreet)
	end
	return if edge then edge.to else nil
end

-- Walks the road graph forward from the suspect for `distance` studs, always taking
-- the straightest exit. Returns the point and the lane direction there.
local function pointAhead(s: Suspect, distance: number): (Vector3?, Vector3?)
	local g = graph
	if g == nil or flat(s.vel).Magnitude < 10 then
		return nil, nil
	end
	local h = flat(s.vel).Unit
	local edge, progress = RoadGraph.nearestEdge(g, s.pos, function(e: Edge): boolean
		return isStreet(e) and flat(e.dir).Unit:Dot(h) > 0.7
	end)
	if edge == nil then
		return nil, nil
	end
	local left = distance + (progress or 0)
	local e: Edge = edge
	for _ = 1, 40 do
		if left <= e.length then
			return RoadGraph.pointOnEdge(e, left), e.dir
		end
		left -= e.length
		local best: Edge? = nil
		local bestDot = -2
		for _, nxt in g.out[e.to] or {} do
			local d = nxt.dir:Dot(e.dir)
			if d > bestDot then
				best, bestDot = nxt, d
			end
		end
		if best == nil then
			return e.b, e.dir
		end
		e = best
	end
	return nil, nil
end

-- AI driving -------------------------------------------------------------------------

local function steerToward(unit: Unit, chassis: Chassis.Chassis, target: Vector3): (number, number)
	local root = chassis.root
	local cf = root.CFrame
	local v = chassis.forwardSpeed
	local localTarget = cf:PointToObjectSpace(Vector3.new(target.X, root.Position.Y, target.Z))
	local distance = math.max(flat(localTarget).Magnitude, 1)
	local alpha = math.atan2(localTarget.X, -localTarget.Z)
	local wheelAngle = math.deg(math.atan(2 * unit.spec.wheelbase * math.sin(alpha) / distance))
	local fullLock = VehicleMath.steerAngle(1, math.abs(v), unit.spec.maxSteer, unit.spec.topSpeed)
	return math.clamp(wheelAngle / math.max(fullLock, 1), -1, 1), alpha
end

-- The point `lookahead` studs along the unit's route from where the car is now.
local function routePoint(unit: Unit, pos: Vector3, lookahead: number): Vector3?
	local path = unit.path
	if path == nil or #path == 0 then
		return nil
	end
	local i = unit.pathIndex
	local t = 0
	while i <= #path do
		local e = path[i]
		t = (flat(pos) - flat(e.a)):Dot(flat(e.dir).Unit)
		if t < e.length then
			break
		end
		i += 1
	end
	if i > #path then
		return nil
	end
	unit.pathIndex = i
	local left = math.max(t, 0) + lookahead
	-- A point behind the car (just after a re-plan) is no use: look further along.
	local root = unit.model.PrimaryPart
	if root then
		local look = flat(root.CFrame.LookVector).Unit
		local probe = RoadGraph.pointOnEdge(path[i], math.min(left, path[i].length))
		if flat(probe - pos).Magnitude > 1 and flat(probe - pos).Unit:Dot(look) < 0 and i < #path then
			i += 1
			unit.pathIndex = i
			left = lookahead
		end
	end
	while i <= #path do
		local e = path[i]
		if left <= e.length then
			return RoadGraph.pointOnEdge(e, left)
		end
		left -= e.length
		i += 1
	end
	return path[#path].b
end

-- Fastest safe speed for the route ahead: the road's limit x limitFactor, and slow
-- enough to brake down to turnSpeed for every turn within 250 studs.
local function routeSpeed(unit: Unit, pos: Vector3): number
	local g = graph
	local path = unit.path
	if g == nil or path == nil or path[unit.pathIndex] == nil then
		return Police.maxSpeed
	end
	local e0 = path[unit.pathIndex]
	local t = math.clamp((flat(pos) - flat(e0.a)):Dot(flat(e0.dir).Unit), 0, e0.length)
	local dist = e0.length - t
	local cap = math.min(Police.maxSpeed, g.nodes[e0.to].speedLimit * Police.limitFactor)
	local prev = flat(e0.dir).Unit
	for k = unit.pathIndex + 1, math.min(#path, unit.pathIndex + 14) do
		local e = path[k]
		local d = flat(e.dir).Unit
		if prev:Dot(d) < math.cos(math.rad(25)) then
			cap = math.min(cap, math.sqrt(Police.turnSpeed ^ 2 + 2 * Police.brakePlan * dist))
		end
		prev = d
		dist += e.length
		if dist > 250 then
			break
		end
	end
	return cap
end

local function aiFor(unit: Unit): VehicleService.AIInput
	return function(_car: Model, chassis: Chassis.Chassis): Chassis.Input
		if unit.kind == "roadblock" or unit.parked then
			return HOLD
		end
		local now = os.clock()
		local root = chassis.root
		local pos = root.Position
		local v = chassis.forwardSpeed
		local s = if unit.leaving then nil else suspectOf(unit.target)

		local aim: Vector3
		local want: number
		if s == nil then
			-- Leaving: follow the route away, or just roll forward.
			aim = routePoint(unit, pos, math.max(12, v * 0.8)) or (pos + root.CFrame.LookVector * 30)
			want = 45
		else
			local predicted = s.pos + flat(s.vel) * Police.predictSeconds
			local d = flat(s.pos - pos).Magnitude
			local suspectSpeed = flat(s.vel).Magnitude
			local response = HeatLogic.response(s.heat)
			local direct = d <= Police.directRadius and PlayerPositions.hasSight(pos, s.pos, true)
			local onRoute = if direct then nil else routePoint(unit, pos, math.max(12, v * 0.45))
			if onRoute then
				aim = onRoute
				want = routeSpeed(unit, pos)
			elseif not direct then
				aim = predicted
				want = 30
			else
				aim = predicted
				local ram = response ~= nil and response.ram and unit.id % 3 ~= 0
				if response and response.pit and not ram and d < Police.pitRadius and s.carRoot then
					local scf = (s.carRoot :: BasePart).CFrame
					local side = if scf:PointToObjectSpace(pos).X >= 0 then 1 else -1
					local size = (s.car :: Model):GetAttribute("Length")
					local length = if type(size) == "number" then size else 16
					aim = scf:PointToWorldSpace(Vector3.new(side * 3, 0, length / 2))
				end
				if unit.kind == "tank" then
					want = math.clamp(d - 70, 0, 60) -- it has a gun: no need to come close
				elseif s.car and ram then
					aim = s.pos + flat(s.vel) * math.clamp(d / 90, 0.1, 0.8)
					want = suspectSpeed + 34 -- straight into you
				elseif s.car then
					want = suspectSpeed + Police.closeSpeedBonus
				else
					want = math.clamp(d - 14, 0, 45) -- pull up next to someone on foot
				end
			end
		end
		local steer, alpha = steerToward(unit, chassis, aim)
		-- Slow for sharp turns.
		local corner = 25 + (Police.maxSpeed - 25) * math.clamp(1 - math.abs(alpha) / (math.pi / 2), 0, 1)
		want = math.min(want, corner, unit.spec.topSpeed)

		-- Unstick: reverse with the wheels turned the other way.
		if now < unit.reverseUntil then
			return { throttle = -1, steer = -steer, handbrake = false }
		end
		if want > 5 and math.abs(v) < 2 then
			unit.stuckSince = unit.stuckSince or now
			if now - (unit.stuckSince :: number) > Police.stuckSeconds then
				unit.reverseUntil = now + Police.reverseSeconds
				unit.stuckSince = nil
			end
		else
			unit.stuckSince = nil
		end

		local throttle = math.clamp((want - v) * 0.3, -1, 1)
		if throttle < 0 and v < 1.5 then
			throttle = 0
		end
		return { throttle = throttle, steer = steer, handbrake = false }
	end
end

-- Units -----------------------------------------------------------------------------

local function newUnit(kind: string, specId: string, cf: CFrame, target: Player?): Unit
	nextId += 1
	local spec = Vehicles[specId]
	local unit: Unit = {
		id = nextId,
		model = nil :: any,
		spec = spec,
		kind = kind,
		target = target,
		path = nil,
		pathIndex = 1,
		nextPath = 0,
		stuckSince = nil,
		reverseUntil = 0,
		lastShot = 0,
		crew = { alive = 0, out = {}, members = {} },
		crewState = if kind == "roadblock" then "none" else "building",
		parked = kind ~= "roadblock",
		abandoned = false,
		lostAt = nil,
		leaving = false,
		leaveAt = 0,
		expires = 0,
		lastSpeed = 0,
		goalPos = nil,
		pathAt = 0,
		markPos = cf.Position,
		markAt = os.clock(),
		slowSince = nil,
	}
	local model =
		VehicleService:Spawn(specId, cf, aiFor(unit), { attributes = { PoliceUnit = true, PoliceUnitId = nextId } })
	model:SetAttribute("Siren", kind ~= "humvee" and kind ~= "tank")
	CollectionService:AddTag(model, "PoliceUnit")
	unit.model = model
	units[unit.id] = unit
	return unit
end

-- Officers ----------------------------------------------------------------------------

local refreshCrew: (unit: Unit, now: number) -> ()
local onStealPrompt: (unit: Unit, player: Player) -> ()

local function dropFromRoster(member: Member)
	local i = table.find(roster, member)
	if i then
		table.remove(roster, i)
	end
end

local function destroyMember(member: Member)
	if member.state ~= "gone" then
		member.state = "gone"
		dropFromRoster(member)
		member.rig:Destroy()
	end
end

-- The point beside a seat's door (driver on the left, passenger on the right).
local function doorPoint(unit: Unit, root: BasePart, seatIndex: number): Vector3
	local side = if seatIndex % 2 == 1 then -1 else 1
	local row = math.floor((seatIndex - 1) / 2)
	return root.CFrame:PointToWorldSpace(Vector3.new(side * (unit.spec.size.X / 2 + 2.5), 0, row * 4))
end

-- World CFrame of a seat: the driver's is the car's DriverSeat, the passenger's is its mirror.
local function seatCFrame(unit: Unit, seatIndex: number): CFrame?
	local root = rootOf(unit)
	local seat = unit.model:FindFirstChild("DriverSeat") :: BasePart?
	if root == nil or seat == nil then
		return nil
	end
	if seatIndex == 1 then
		return seat.CFrame
	end
	local rel = root.CFrame:ToObjectSpace(seat.CFrame)
	local row = math.floor((seatIndex - 1) / 2)
	return root.CFrame
		* CFrame.new(if seatIndex % 2 == 0 then -rel.X else rel.X, rel.Y, rel.Z + row * 3.6)
		* rel.Rotation
end

local function enterPrompt(model: Model): ProximityPrompt?
	local root = model.PrimaryPart
	local door = if root then root:FindFirstChild("Door") else nil
	local prompt = if door then door:FindFirstChild("EnterPrompt") else nil
	return if prompt and prompt:IsA("ProximityPrompt") then prompt else nil
end

-- The "Drive" prompt is up exactly while nobody is seated in the cruiser.
local function setAbandoned(unit: Unit, abandoned: boolean)
	if unit.abandoned == abandoned then
		return
	end
	unit.abandoned = abandoned
	if abandoned then
		VehicleService:SetPrompt(unit.model, function(player: Player)
			onStealPrompt(unit, player)
		end, "Drive", 0)
		-- Clients on the police team hide it (the CuffPrompt pattern, inverted: TeamController).
		local prompt = enterPrompt(unit.model)
		if prompt then
			CollectionService:AddTag(prompt, "NonPolicePrompt")
		end
	else
		VehicleService:SetPromptEnabled(unit.model, false)
	end
end

-- Recounts the crew and decides whether the car may drive and whether it shows its prompt.
refreshCrew = function(unit: Unit, now: number)
	if units[unit.id] ~= unit or unit.crewState ~= "ready" then
		return
	end
	local crew = unit.crew
	local alive, seated = 0, 0
	table.clear(crew.out)
	for _, member in crew.members do
		if member.state == "down" or member.state == "gone" then
			continue
		end
		alive += 1
		if member.state == "seated" then
			seated += 1
		else
			table.insert(crew.out, member)
		end
	end
	crew.alive = alive
	unit.parked = alive == 0 or seated < alive
	if alive == 0 and unit.lostAt == nil then
		unit.lostAt = now
	end
	setAbandoned(unit, seated == 0)
end

local function markDown(member: Member)
	if member.state == "down" or member.state == "gone" then
		return
	end
	local unit = member.unit
	local wasSeated = member.state == "seated"
	member.state = "down"
	dropFromRoster(member)
	CollectionService:RemoveTag(member.rig, "PoliceOfficer")
	local root = if unit then rootOf(unit) else nil
	if wasSeated and unit and root then
		-- Out of the car at the door first, so the ragdoll falls on the road.
		local p = doorPoint(unit, root, member.seatIndex) + Vector3.new(0, 3, 0)
		NpcRig.unseat(member.rig, CFrame.new(p))
		member.rig.Name = "Officer"
		member.rig.Parent = folder
	end
	NpcRig.knockDown(member.rig)
	if unit then
		refreshCrew(unit, os.clock())
	end
end

local function markGone(member: Member)
	if member.state == "down" or member.state == "gone" then
		return
	end
	member.state = "gone"
	dropFromRoster(member)
	if member.unit then
		refreshCrew(member.unit, os.clock())
	end
end

local function buildOfficer(kit: string): Model?
	local ok, model = pcall(function()
		return NpcRig.build(
			{ skin = OFFICER_SKIN, shirt = OFFICER_UNIFORM, pants = OFFICER_UNIFORM },
			"Officer",
			if kit == "swat" or kit == "soldier" then "swat" else "police"
		)
	end)
	if not ok or model == nil then
		warn(`[Police] officer build failed: {model}`)
		return nil
	end
	local rig = model :: Model
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		rig:Destroy()
		return nil
	end
	humanoid.WalkSpeed = Police.officerRunSpeed
	CollectionService:AddTag(rig, "PoliceOfficer")
	Loadout.kit(rig, kit)
	return rig
end

local function newMember(rig: Model, unit: Unit?, seatIndex: number, kit: string): Member
	local angle = rng:NextNumber() * math.pi * 2
	local member: Member = {
		rig = rig,
		humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid,
		unit = unit,
		target = nil,
		state = "seated",
		seatIndex = seatIndex,
		returnAt = 0,
		unseenSince = nil,
		checkAt = 0,
		wander = Vector3.new(math.cos(angle), 0, math.sin(angle)),
		nextShot = os.clock() + rng:NextNumber(0.5, 1.2),
		nextTaser = 0,
		kit = kit,
	}
	member.humanoid.Died:Connect(function()
		markDown(member)
	end)
	rig.Destroying:Connect(function()
		markGone(member)
	end)
	return member
end

-- Builds the crew (the rigs load slowly, so this runs in its own thread) and sits them in.
local function buildCrew(unit: Unit)
	local kind = KINDS[unit.kind]
	for seatIndex = 1, kind.seats do
		local rig = buildOfficer(kind.kit)
		if rig == nil then
			continue
		end
		-- The unit may have despawned while the rig loaded.
		local cf = if units[unit.id] == unit then seatCFrame(unit, seatIndex) else nil
		if cf == nil then
			rig:Destroy()
			break
		end
		local seated = pcall(NpcRig.seat, rig, cf, unit.model)
		if not seated then
			warn("[Police] could not seat an officer")
			rig:Destroy()
			continue
		end
		rig.Name = if seatIndex == 1 then "NpcDriver" else "NpcPassenger"
		rig:SetAttribute("PoliceUnitId", unit.id)
		local member = newMember(rig, unit, seatIndex, kind.kit)
		table.insert(unit.crew.members, member)
		table.insert(roster, member)
	end
	if units[unit.id] ~= unit then
		return
	end
	if #unit.crew.members == 0 then
		-- No rig could be built: the unit drives driverless, as it always did.
		unit.crewState = "none"
		unit.parked = false
		return
	end
	unit.crewState = "ready"
	refreshCrew(unit, os.clock())
end

local function despawn(unit: Unit)
	units[unit.id] = nil
	for _, member in unit.crew.members do
		if member.state ~= "down" then -- a downed officer's ragdoll cleans itself up
			destroyMember(member)
		end
	end
	if unit.model.Parent then
		VehicleService:Despawn(unit.model)
	end
end

-- Whether a car stands within `gap` of a point.
local function taken(at: Vector3, gap: number): boolean
	for _, model in VehicleService:GetCars() do
		local root = model.PrimaryPart
		if root and (root.Position - at).Magnitude < gap then
			return true
		end
	end
	return false
end

-- Where the next unit for this suspect appears: in the drive of the nearest station, or, when that is far off, part of
-- the way along the road from there. The second result: wait, the drive is blocked.
local function fromStation(s: Suspect, tag: string): (CFrame?, boolean)
	local g = graph
	local exit: BasePart?, near = nil, math.huge
	for _, part in CollectionService:GetTagged(tag) do
		local d = flat((part :: BasePart).Position - s.pos).Magnitude
		if d < near then
			exit, near = part :: BasePart, d
		end
	end
	if g == nil or exit == nil then
		return nil, false
	end
	if near < LOCAL then
		if taken(exit.Position, 20) then
			return nil, true
		end
		return exit.CFrame, false
	end
	local start, goal = nodeNear(exit.Position, exit.CFrame.LookVector), nodeNear(s.pos, nil)
	local route = if start and goal then RoadGraph.path(g, start, goal, 7000) else nil
	if route == nil then
		return nil, false
	end
	local left = 0
	for i = #route, 1, -1 do
		local e = route[i]
		left += e.length
		if left > JOIN_MAX then
			break
		end
		if
			left > JOIN_MIN
			and flat(e.a - s.pos).Magnitude > Police.spawnMin * 0.8
			and not taken(e.a, 24)
			and not PlayerPositions.canAnyoneSee(e.a, JOIN_MAX)
		then
			return CFrame.lookAt(e.a, e.a + flat(e.dir)), false
		end
	end
	return nil, false
end

-- A road node 300-500 studs from the suspect that no player can see.
local function spawnPoint(s: Suspect): CFrame?
	local g = graph
	if g == nil then
		return nil
	end
	local viewers = PlayerPositions.all()
	local best: CFrame? = nil
	local bestScore = -math.huge
	local heading = if flat(s.vel).Magnitude > 5 then flat(s.vel).Unit else nil
	for _ = 1, 120 do
		local id = g.ids[rng:NextInteger(1, #g.ids)]
		local node = g.nodes[id]
		local outs = g.out[id]
		if outs == nil or #outs == 0 or node.intersection ~= "" or node.kind ~= "lane" then
			continue
		end
		local rel = flat(node.pos - s.pos)
		local d = rel.Magnitude
		if d < Police.spawnMin or d > Police.spawnMax then
			continue
		end
		if PlayerPositions.canAnyoneSee(node.pos, Police.spawnMax + 150, viewers) then
			continue
		end
		local score = rng:NextNumber()
		if heading then
			score += rel.Unit:Dot(heading) -- prefer ahead of a moving suspect
		end
		if score > bestScore then
			bestScore = score
			best = CFrame.lookAt(node.pos, node.pos + flat(outs[1].dir))
		end
	end
	return best
end

local function repath(unit: Unit, s: Suspect?)
	local g = graph
	local root = rootOf(unit)
	if g == nil or root == nil then
		return
	end
	local start = nodeNear(root.Position + root.CFrame.LookVector * 10, root.CFrame.LookVector)
	local goal: number? = nil
	if s then
		goal = nodeNear(s.pos, if flat(s.vel).Magnitude > 5 then s.vel else nil)
	else
		-- Leaving: any node 600+ studs from every player.
		for _ = 1, 40 do
			local id = g.ids[rng:NextInteger(1, #g.ids)]
			if PlayerPositions.nearestDistance(g.nodes[id].pos) > 600 then
				goal = id
				break
			end
		end
	end
	if start == nil or goal == nil then
		return
	end
	local route = RoadGraph.path(g, start, goal, 7000)
	if route then
		unit.path = route
		unit.pathIndex = 1
		unit.goalPos = if s then s.pos else nil
		unit.pathAt = os.clock()
	end
end

-- Officers on foot walk back to their doors; after recallSeconds they are put back anyway.
local function recallOut(unit: Unit, now: number)
	for _, member in unit.crew.members do
		if member.state == "out" then
			member.state = "returning"
			member.returnAt = now + Police.recallSeconds
		end
	end
	refreshCrew(unit, now)
end

local function leave(unit: Unit, now: number)
	if unit.leaving then
		return
	end
	unit.leaving = true
	unit.leaveAt = now + Police.leaveSeconds
	unit.target = nil
	-- An empty cruiser keeps its lights on until someone takes it or it is cleaned up.
	unit.model:SetAttribute("Siren", unit.crewState == "ready" and unit.crew.alive == 0)
	recallOut(unit, now)
	repath(unit, nil)
end

-- Officers on foot ----------------------------------------------------------------------

-- A new chase unit: the car spawns at once, its crew loads in the background.
local function dispatch(kind: string, specId: string, cf: CFrame, target: Player?): Unit
	local unit = newUnit(kind, specId, cf, target)
	task.spawn(buildCrew, unit)
	return unit
end

-- Every seated officer gets out at the doors and runs at the suspect.
local function dropCrew(unit: Unit)
	local root = rootOf(unit)
	if root == nil or unit.crewState ~= "ready" then
		return
	end
	local look = flat(root.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local dropped = false
	for _, member in unit.crew.members do
		if member.state ~= "seated" then
			continue
		end
		local p = doorPoint(unit, root, member.seatIndex) + Vector3.new(0, 3, 0)
		NpcRig.unseat(member.rig, CFrame.lookAt(p, p + look))
		member.rig.Name = "Officer" -- no longer a car occupant
		member.rig.Parent = folder
		member.state = "out"
		member.nextShot = os.clock() + rng:NextNumber(0.6, 1.6)
		-- Server-own the officer so a suspect's client cannot freeze or fling it (ArrestService reads its position).
		local oroot = member.rig:FindFirstChild("HumanoidRootPart") :: BasePart?
		if oroot then
			pcall(function()
				oroot:SetNetworkOwner(nil)
			end)
		end
		dropped = true
	end
	if dropped then
		refreshCrew(unit, os.clock())
		local target = unit.target
		local response = if target then HeatLogic.response(HeatService:GetHeat(target)) else nil
		if target and response and response.dogs > 0 and unit.kind == "car" then
			service("DogService"):Release(target, doorPoint(unit, root, 4), response.dogs)
		end
	end
end

-- The first officer back takes the driver's seat.
local function freeSeatIndex(unit: Unit, member: Member): number
	local used: { [number]: boolean } = {}
	for _, other in unit.crew.members do
		if other ~= member and other.state == "seated" then
			used[other.seatIndex] = true
		end
	end
	for i = 1, 4 do
		if not used[i] then
			return i
		end
	end
	return 1
end

local function reseat(unit: Unit, member: Member, seatIndex: number)
	local cf = seatCFrame(unit, seatIndex)
	if cf == nil then
		return
	end
	local ok = pcall(NpcRig.seat, member.rig, cf, unit.model)
	if not ok then
		return
	end
	member.rig.Name = if seatIndex == 1 then "NpcDriver" else "NpcPassenger"
	member.seatIndex = seatIndex
	member.state = "seated"
	refreshCrew(unit, os.clock())
end

-- A player takes an empty cruiser: the unit is released (no AI, no police tags), the player
-- drives off, and the officers still on foot carry on without a car.
local function stealCruiser(unit: Unit, player: Player)
	local root = rootOf(unit)
	local at = if root then root.Position else nil
	units[unit.id] = nil
	local chased = unit.target
	if chased and not unit.leaving then
		-- Never extend a slot that already freed or is freeing (the crew was lost earlier).
		local now = os.clock()
		local expires = now + Police.replaceDelay
		if unit.lostAt then
			expires = math.max(unit.lostAt + Police.replaceDelay, now)
		end
		table.insert(slotHolds, { player = chased, kind = unit.kind, expires = expires })
	end
	local model = unit.model
	CollectionService:RemoveTag(model, "PoliceUnit")
	model:SetAttribute("PoliceUnit", nil)
	model:SetAttribute("PoliceUnitId", nil)
	VehicleService:SetAI(model, nil)
	VehicleService:SetPrompt(model, nil)
	local prompt = enterPrompt(model)
	if prompt then
		CollectionService:RemoveTag(prompt, "NonPolicePrompt")
	end
	VehicleService:Sit(model, player)
	VehicleService:MarkStolen(model)
	HeatService:Crime(player, "StealPoliceCar", at)
	for _, member in unit.crew.members do
		if member.state == "out" or member.state == "returning" then
			member.state = "orphan"
			member.unit = nil
			member.target = player
		end
	end
	Notify.send(player, "Police cruiser stolen!", "heat")
	print(`[Police] {player.Name} stole police unit #{unit.id}`)
end

onStealPrompt = function(unit: Unit, player: Player)
	if units[unit.id] ~= unit or unit.crewState ~= "ready" then
		return
	end
	for _, member in unit.crew.members do
		if member.state == "seated" then
			return -- somebody is still aboard
		end
	end
	local root = rootOf(unit)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or humanoid == nil or hrp == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return
	end
	if
		player:GetAttribute("Police") == true
		or player:GetAttribute("Downed") == true
		or player:GetAttribute("Jailed") == true
	then
		return
	end
	local seat = unit.model:FindFirstChild("DriverSeat") :: Seat?
	if seat == nil or seat.Occupant ~= nil then
		return
	end
	if (hrp.Position - root.Position).Magnitude > unit.spec.size.Z / 2 + 12 then
		return
	end
	stealCruiser(unit, player)
end

-- Straight there, or by way of a safehouse's door or broken window when its walls are in between (SafeDoorService).
local function walk(member: Member, oroot: BasePart, goal: Vector3)
	local chased = if member.unit then member.unit.target else member.target
	local way = service("SafeDoorService"):Guide(member.rig, oroot.Position, goal, chased)
	member.humanoid:MoveTo(way or goal)
end

-- Officers on foot: run in while it is an arrest, keep off and shoot while it is a fight. True when standing still.
local function closeIn(member: Member, s: Suspect, oroot: BasePart)
	local response = HeatLogic.response(s.heat)
	local rel = flat(s.pos - oroot.Position)
	if response and response.shoot and rel.Magnitude < 34 and rel.Magnitude > 1 and flat(s.vel).Magnitude < 24 then
		local player = member.target or (if member.unit then member.unit.target else nil)
		local character = player and player.Character
		local tool = character and character:FindFirstChildOfClass("Tool")
		local fighting = s.car ~= nil or (tool ~= nil and tool:GetAttribute("WeaponId") ~= nil)
		if fighting and PlayerPositions.hasSight(oroot.Position, s.pos) then
			member.humanoid:MoveTo(if rel.Magnitude < 12 then oroot.Position - rel.Unit * 6 else oroot.Position)
			oroot.CFrame = CFrame.lookAt(oroot.Position, oroot.Position + rel)
			return
		end
	end
	walk(member, oroot, s.pos)
end

local function updateOfficers()
	local now = os.clock()
	for _, unit in units do
		refreshCrew(unit, now)
	end
	for i = #roster, 1, -1 do
		local member = roster[i]
		if member.state == "seated" then
			continue
		end
		local humanoid = member.humanoid
		local oroot = member.rig:FindFirstChild("HumanoidRootPart") :: BasePart?
		if oroot == nil or humanoid.Health <= 0 or member.rig:GetAttribute("Climbing") == true then
			continue -- on the way through a window: SafeDoorService moves them
		end
		local unit = member.unit
		if member.state == "out" and unit then
			local s = suspectOf(unit.target)
			local root = rootOf(unit)
			if root == nil then
				continue
			end
			local away = if s then flat(s.pos - oroot.Position).Magnitude else math.huge
			if s == nil or unit.leaving or away > Police.officerRecallRadius or (s.car and away > 30) then
				member.state = "returning" -- back to the car
				member.returnAt = now + Police.recallSeconds
				refreshCrew(unit, now)
			else
				closeIn(member, s, oroot)
			end
		elseif member.state == "returning" and unit then
			local root = rootOf(unit)
			if root == nil then
				continue
			end
			local seatIndex = freeSeatIndex(unit, member)
			local door = doorPoint(unit, root, seatIndex)
			walk(member, oroot, door)
			if flat(door - oroot.Position).Magnitude <= Police.recallDoorRadius or now >= member.returnAt then
				reseat(unit, member, seatIndex)
			end
		elseif member.state == "orphan" then
			local s = suspectOf(member.target)
			local wanted = member.target ~= nil and HeatService:GetHeat(member.target :: Player) > 0
			local away = if s then flat(s.pos - oroot.Position).Magnitude else math.huge
			if s and wanted and away <= Police.officerRecallRadius then
				member.unseenSince = nil
				closeIn(member, s, oroot)
			else
				-- The suspect is gone: walk off, and vanish once nobody has seen them for a while.
				humanoid:MoveTo(oroot.Position + member.wander * 40)
				if now >= member.checkAt then
					member.checkAt = now + 1
					if PlayerPositions.nearestDistance(oroot.Position) > Police.despawnRadius then
						destroyMember(member)
					elseif PlayerPositions.canAnyoneSee(oroot.Position, 400) then
						member.unseenSince = nil
					else
						member.unseenSince = member.unseenSince or now
						if now - (member.unseenSince :: number) >= Police.orphanUnseenSeconds then
							destroyMember(member)
						end
					end
				end
			end
		end
	end
end

-- Roadblocks and spikes ---------------------------------------------------------------

local function placeRoadblock(player: Player, s: Suspect, now: number)
	local point, dir = pointAhead(s, Police.roadblockAhead)
	if point == nil or dir == nil then
		return
	end
	if PlayerPositions.canAnyoneSee(point, 120) then
		return -- never conjured in front of someone
	end
	local d = flat(dir).Unit
	local right = Vector3.new(-d.Z, 0, d.X)
	local barrier = Instance.new("Part")
	barrier.Name = "Roadblock"
	barrier.Size = Vector3.new(22, 3, 1.5)
	barrier.Anchored = true
	barrier.Color = Color3.fromRGB(230, 120, 30)
	barrier.Material = Enum.Material.SmoothPlastic
	barrier.CFrame = CFrame.lookAt(point + Vector3.new(0, 1.5, 0), point + Vector3.new(0, 1.5, 0) + d)
	barrier.Parent = folder
	local prop: Prop = { part = barrier, kind = "roadblock", expires = now + Police.roadblockSeconds, units = {} }
	for _, side in { -1, 1 } do
		local at = point + right * (side * 14) + d * 6
		local look = (d * -0.5 + right * -side).Unit
		local unit = newUnit("roadblock", Police.carId, CFrame.lookAt(at, at + look), player)
		unit.expires = prop.expires
		table.insert(prop.units, unit)
	end
	table.insert(props, prop)
	print(`[Police] roadblock for {player.Name} at ({math.round(point.X)}, {math.round(point.Z)})`)
end

local function placeSpikes(player: Player, s: Suspect, now: number)
	local point, dir = pointAhead(s, Police.spikeAhead)
	if point == nil or dir == nil then
		return
	end
	local d = flat(dir).Unit
	local strip = Instance.new("Part")
	strip.Name = "SpikeStrip"
	strip.Size = Vector3.new(24, 0.3, 3)
	strip.Anchored = true
	strip.CanCollide = false
	strip.CanQuery = false
	strip.Color = Color3.fromRGB(30, 30, 30)
	strip.Material = Enum.Material.DiamondPlate
	strip.CFrame = CFrame.lookAt(point + Vector3.new(0, 0.2, 0), point + Vector3.new(0, 0.2, 0) + d)
	CollectionService:AddTag(strip, "SpikeStrip")
	strip.Parent = folder
	table.insert(props, { part = strip, kind = "spikes", expires = now + Police.spikeSeconds, units = {} })
	print(`[Police] spike strip for {player.Name} at ({math.round(point.X)}, {math.round(point.Z)})`)
end

local function checkSpikes()
	for _, prop in props do
		if prop.kind ~= "spikes" then
			continue
		end
		local strip = prop.part
		for _, model in VehicleService:GetCars() do
			local root = model.PrimaryPart
			if root == nil or model:GetAttribute("PoliceUnit") then
				continue
			end
			local p = strip.CFrame:PointToObjectSpace(root.Position)
			if math.abs(p.X) < strip.Size.X / 2 + 2 and math.abs(p.Z) < 6 and math.abs(p.Y) < 8 then
				local grip = model:GetAttribute("TireGrip")
				if grip == nil or (type(grip) == "number" and grip > Police.spikeGrip) then
					model:SetAttribute("TireGrip", Police.spikeGrip)
					local driverId = model:GetAttribute("DriverUserId")
					local driver = if type(driverId) == "number" then Players:GetPlayerByUserId(driverId) else nil
					if driver then
						Notify.send(driver, "Your tires are shredded!", "bad")
					end
					print(`[Police] {model.Name} hit a spike strip`)
				end
			end
		end
	end
end

-- Sight -------------------------------------------------------------------------------

local function canSee(player: Player, pos: Vector3): boolean
	for _, sees in sights do
		if sees(player, pos) then
			return true
		end
	end
	for _, unit in units do
		local root = rootOf(unit)
		if
			root
			and (root.Position - pos).Magnitude <= HeatConfig.policeSight
			and PlayerPositions.hasSight(root.Position, pos)
		then
			return true
		end
	end
	-- Officers on foot see too (the seated ones are covered by their car).
	for _, member in roster do
		if member.state == "seated" then
			continue
		end
		local oroot = member.rig:FindFirstChild("HumanoidRootPart") :: BasePart?
		if
			oroot
			and (oroot.Position - pos).Magnitude <= HeatConfig.policeSight
			and PlayerPositions.hasSight(oroot.Position, pos)
		then
			return true
		end
	end
	return false
end

-- The 1 Hz brain ---------------------------------------------------------------------

-- One officer on foot, twice a second or so: the taser at one star, live rounds from two on.
local function engage(member: Member, s: Suspect, player: Player, now: number)
	local response = HeatLogic.response(s.heat)
	local oroot = member.rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if response == nil or oroot == nil or member.humanoid.Health <= 0 then
		return
	end
	local d = (s.pos - oroot.Position).Magnitude
	local arms = Limbs.armsLeft(Body.brokenOf(member.rig))
	if arms == 0 or d > Police.shootRange or not PlayerPositions.hasSight(oroot.Position, s.pos) then
		return
	end
	local from = Loadout.muzzle(member.rig) or oroot.Position
	if response.taser then
		local free = (player:GetAttribute("StunnedUntil") :: number? or 0) < Workspace:GetServerTimeNow()
		if s.car == nil and d < Police.taserRange and free and now >= member.nextTaser then
			member.nextTaser = now + Police.taserEvery
			NpcRig.markShot(member.rig)
			local hit = rng:NextNumber() < Police.taserChance
			NpcShot.show(from, s.pos, hit, "taser")
			if hit then
				service("WeaponService"):Stun(player)
			end
		end
		return
	end
	if not response.shoot or now < member.nextShot then
		return
	end
	member.nextShot = now + Police.shootInterval * rng:NextNumber(0.75, 1.35)
	NpcRig.markShot(member.rig)
	local pro = member.kit ~= "patrol"
	local chance = (if pro then Police.swatChance else Police.hitChance) * (if arms == 1 then 0.55 else 1)
	chance *= math.clamp(1.25 - d / Police.shootRange * 0.6, 0.6, 1.2) * (if flat(s.vel).Magnitude > 18 then 0.6 else 1)
	local hit = rng:NextNumber() < chance
	NpcShot.show(from, s.pos, hit)
	if not hit then
		return
	end
	if s.car then
		local grip = s.car:GetAttribute("TireGrip")
		local current = if type(grip) == "number" then grip else 1
		s.car:SetAttribute("TireGrip", math.max(Police.tireFloor, current - Police.tireHit))
		VehicleService:Damage(s.car, if pro then 26 else 16, "police fire")
	else
		damagePlayer(player, if pro then Police.footDamage + 4 else Police.footDamage, "police")
	end
end

-- From a moving car: the passenger leans out.
local function driveBy(unit: Unit, s: Suspect, player: Player, now: number)
	if now - unit.lastShot < Police.shootInterval * 1.6 or unit.crewState ~= "ready" or unit.parked then
		return
	end
	local root = rootOf(unit)
	if root == nil or (s.pos - root.Position).Magnitude > Police.shootRange * 0.8 then
		return
	end
	local from = root.CFrame:PointToWorldSpace(Vector3.new(unit.spec.size.X / 2 + 0.6, 1.5, -1))
	if not PlayerPositions.hasSight(from, s.pos) then
		return
	end
	unit.lastShot = now
	local hit = rng:NextNumber() < Police.hitChance * 0.6
	NpcShot.show(from, s.pos, hit)
	if hit and s.car then
		local grip = s.car:GetAttribute("TireGrip")
		s.car:SetAttribute(
			"TireGrip",
			math.max(Police.tireFloor, (if type(grip) == "number" then grip else 1) - Police.tireHit)
		)
		VehicleService:Damage(s.car, 14, "police fire")
	elseif hit then
		damagePlayer(player, Police.footDamage, "police")
	end
end

-- Player cops within 500 studs of a suspect each replace one AI car (GAME_PROMPT 7.4).
local function copsNear(suspect: Player): number
	local root = suspect.Character and suspect.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return 0
	end
	local n = 0
	for _, p in Players:GetPlayers() do
		local r = if p:GetAttribute("Police") == true and p.Character
			then p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			else nil
		if r and (r.Position - root.Position).Magnitude <= Police.playerCopRadius then
			n += 1
		end
	end
	return n
end

-- Load tests only (PoliceAIService:DebugResponseScale): multiplies every suspect's car
-- response, still under the global cap.
local debugScale = 1

local function brain(now: number)
	local wanted = HeatService:GetWanted()
	local isWanted: { [Player]: boolean } = {}
	local budget = Police.globalCap
	local desired: { [Player]: { [string]: number } } = {}
	for _, w in wanted do
		isWanted[w.player] = true
		local response = HeatLogic.response(w.level)
		if response then
			local floor = if w.level >= 2 then 1 else 0
			local want: { [string]: number } = {
				car = math.max(floor, response.cars * debugScale - copsNear(w.player)),
				swat = response.swat,
				humvee = response.humvees,
				tank = response.tanks,
			}
			for _, kind in ORDER do
				want[kind] = math.min(want[kind], budget)
				budget -= want[kind]
			end
			desired[w.player] = want
		end
	end

	-- Count, retire and clean up.
	local have: { [Player]: { [string]: number } } = {}
	for _, unit in units do
		local root = rootOf(unit)
		if unit.model:GetAttribute("Wreck") == true then
			-- Blown up: whoever got out carries on, the shell is VehicleService's to clear away.
			units[unit.id] = nil
			CollectionService:RemoveTag(unit.model, "PoliceUnit")
			for _, member in unit.crew.members do
				if member.state == "out" or member.state == "returning" then
					member.state, member.unit, member.target = "orphan", nil, unit.target
				end
			end
			continue
		end
		if root == nil then
			despawn(unit)
			continue
		end
		if (unit.model:GetAttribute("Health") :: number? or 1) <= 0 then
			dropCrew(unit) -- it is on fire: everybody out
			continue
		end
		if unit.kind == "roadblock" then
			continue
		end
		local target = unit.target
		if not unit.leaving and (target == nil or not isWanted[target]) then
			leave(unit, now)
		end
		if unit.leaving then
			local gone = now > unit.leaveAt and not PlayerPositions.canAnyoneSee(root.Position, 400)
			if gone or PlayerPositions.nearestDistance(root.Position) > Police.despawnRadius then
				despawn(unit)
			end
			continue
		end
		if unit.lostAt and now - unit.lostAt >= Police.replaceDelay then
			-- Its crew is gone and its slot has been handed on: the empty cruiser waits to be
			-- stolen, and is cleaned up once nobody is looking.
			local forgotten = now - unit.lostAt >= Police.replaceDelay + Police.emptyCruiserSeconds
			if
				PlayerPositions.nearestDistance(root.Position) > Police.despawnRadius
				or (forgotten and not PlayerPositions.canAnyoneSee(root.Position, 400))
			then
				despawn(unit)
			end
			continue
		end
		local t = target :: Player
		have[t] = have[t] or {}
		local counts = have[t]
		local want = desired[t] or {}
		if (counts[unit.kind] or 0) >= (want[unit.kind] or 0) then
			leave(unit, now)
			continue
		end
		counts[unit.kind] = (counts[unit.kind] or 0) + 1
		-- Going nowhere, far from the suspect and with nobody watching: put it back on the road closer by.
		if (root.Position - unit.markPos).Magnitude > 18 or unit.parked then
			unit.markPos, unit.markAt = root.Position, now
		elseif now - unit.markAt > 16 then
			unit.markAt = now
			local s = suspectOf(t)
			if
				s
				and flat(s.pos - root.Position).Magnitude > Police.directRadius
				and not PlayerPositions.canAnyoneSee(root.Position, 400)
			then
				local cf = spawnPoint(s)
				if cf then
					unit.model:PivotTo(cf + Vector3.new(0, 3, 0))
					root.AssemblyLinearVelocity = Vector3.zero
					unit.path, unit.nextPath, unit.stuckSince = nil, 0, nil
				end
			end
		end
	end
	-- A stolen cruiser's slot stays taken until the replacement delay is over.
	for i = #slotHolds, 1, -1 do
		local hold = slotHolds[i]
		if now >= hold.expires then
			table.remove(slotHolds, i)
		else
			local counts = have[hold.player] or {}
			have[hold.player] = counts
			counts[hold.kind] = (counts[hold.kind] or 0) + 1
		end
	end

	-- Spawn, shoot, drop officers, roadblocks, spikes, helicopters.
	for player, want in desired do
		local s = suspectOf(player)
		if s == nil then
			continue
		end
		local counts = have[player] or {}
		for _, kind in ORDER do
			if (counts[kind] or 0) >= (want[kind] or 0) then
				continue
			end
			local def = KINDS[kind]
			local cf, wait = fromStation(s, def.from)
			if cf == nil then
				-- The drive stays blocked, or there is no road from there: they come from somewhere near instead.
				blockedSince[player] = blockedSince[player] or now
				if not wait or now - blockedSince[player] > 6 then
					cf = spawnPoint(s)
				end
			end
			if cf then
				blockedSince[player] = nil
				dispatch(kind, def.spec, cf, player)
				print(`[Police] {kind} dispatched for {player.Name} (Heat {s.heat})`)
				break -- one a second
			end
		end
		local response = HeatLogic.response(s.heat)
		if response == nil then
			continue
		end
		for _, unit in units do
			if unit.target ~= player or unit.leaving then
				continue
			end
			local root = rootOf(unit)
			if root == nil then
				continue
			end
			if unit.kind == "tank" then
				if
					now - unit.lastShot > Police.tankEvery
					and (s.pos - root.Position).Magnitude < TANK_RANGE
					and PlayerPositions.hasSight(root.Position + Vector3.new(0, 4, 0), s.pos)
				then
					unit.lastShot = now
					service("TankService"):AimAt(unit.model, s.pos, s.vel)
				end
			elseif response.shoot and unit.kind ~= "roadblock" and #unit.crew.out == 0 then
				driveBy(unit, s, player, now)
			end
			-- Everyone aboard gets out at once; nobody is ever sent to replace a downed officer.
			if
				s.car == nil
				and unit.kind ~= "roadblock"
				and unit.crewState == "ready"
				and #unit.crew.out == 0
				and unit.kind ~= "tank"
			then
				local speed = root.AssemblyLinearVelocity.Magnitude
				unit.slowSince = if speed < 7 then unit.slowSince or now else nil
				local away = flat(root.Position - s.pos).Magnitude
				-- As close as the road gets: the rest of the way on foot.
				local waited = unit.slowSince ~= nil and now - unit.slowSince > 2
				if (speed < 5 and away < Police.officerDropRadius) or (waited and away < Police.officerWalkRadius) then
					dropCrew(unit)
				end
			end
		end
		if response.roadblock and s.car and now - (lastRoadblock[player] or 0) > Police.roadblockEvery then
			lastRoadblock[player] = now
			placeRoadblock(player, s, now)
		end
		if response.spikes and s.car and now - (lastSpikes[player] or 0) > Police.spikeEvery then
			lastSpikes[player] = now
			placeSpikes(player, s, now)
		end
	end

	-- Expire roadblocks and spikes.
	for i = #props, 1, -1 do
		local prop = props[i]
		local target = if #prop.units > 0 then prop.units[1].target else nil
		local stillNeeded = target ~= nil
			and (HeatLogic.response(HeatService:GetHeat(target :: Player)) or {} :: any).roadblock == true
		if now > prop.expires or (prop.kind == "roadblock" and not stillNeeded) then
			prop.part:Destroy()
			for _, unit in prop.units do
				despawn(unit)
			end
			table.remove(props, i)
		end
	end
end

local function repathAll(now: number)
	for _, unit in units do
		if unit.kind == "roadblock" or now < unit.nextPath then
			continue
		end
		unit.nextPath = now + Police.repathSeconds + rng:NextNumber() * 0.5
		if unit.leaving then
			continue
		end
		local s = suspectOf(unit.target)
		local root = rootOf(unit)
		if s == nil or root == nil then
			continue
		end
		local far = flat(s.pos - root.Position).Magnitude > Police.directRadius * 0.8
			or not PlayerPositions.hasSight(root.Position, s.pos, true)
		if not far then
			continue
		end
		local path = unit.path
		local need = path == nil or unit.pathIndex >= #path or unit.goalPos == nil
		if not need then
			local p = path :: { Edge }
			local e = p[unit.pathIndex]
			local along = math.clamp((flat(root.Position) - flat(e.a)):Dot(flat(e.dir).Unit), 0, e.length)
			local offRoute = flat(RoadGraph.pointOnEdge(e, along) - root.Position).Magnitude > 25
			local moved = flat(s.pos - (unit.goalPos :: Vector3)).Magnitude > 80
			need = offRoute or moved or now - unit.pathAt > 10
		end
		if need then
			repath(unit, s)
		end
	end
end

-- Public API -------------------------------------------------------------------------

function PoliceAIService:GetUnits(): { { model: Model, kind: string, target: Player?, leaving: boolean } }
	local list = {}
	for _, unit in units do
		if unit.crewState == "ready" and unit.crew.alive == 0 then
			continue -- an empty cruiser boxes nobody in
		end
		table.insert(list, { model = unit.model, kind = unit.kind, target = unit.target, leaving = unit.leaving })
	end
	return list
end

-- Every living officer on foot: out of a cruiser, walking back to it, or left without one.
local function onFootOfficers(): { Model }
	local list = {}
	for _, member in roster do
		if member.state ~= "seated" and member.rig.Parent and member.humanoid.Health > 0 then
			table.insert(list, member.rig)
		end
	end
	return list
end

function PoliceAIService:GetOfficers(): { Model }
	return onFootOfficers()
end

-- Debug and tests: unit counts by kind, props and helicopters.
function PoliceAIService:GetStats(): { [string]: number }
	local stats: { [string]: number } = {
		car = 0,
		swat = 0,
		humvee = 0,
		tank = 0,
		roadblock = 0,
		leaving = 0,
		officers = 0,
		props = #props,
		helis = 0,
		spikes = 0,
	}
	for _, unit in units do
		if unit.leaving then
			stats.leaving += 1
		else
			stats[unit.kind] += 1
		end
	end
	stats.officers = #onFootOfficers()
	for _, prop in props do
		if prop.kind == "spikes" then
			stats.spikes += 1
		end
	end
	stats.helis = service("HeliService"):Count()
	return stats
end

function PoliceAIService:DebugUnits(): { { [string]: any } }
	local list = {}
	for _, unit in units do
		local root = rootOf(unit)
		table.insert(list, {
			id = unit.id,
			kind = unit.kind,
			pos = if root then root.Position else nil,
			speed = if root then root.AssemblyLinearVelocity.Magnitude else 0,
			pathLen = if unit.path then #unit.path else 0,
			pathIndex = unit.pathIndex,
			leaving = unit.leaving,
			crewAlive = unit.crew.alive,
			parked = unit.parked,
			look = if root then root.CFrame.LookVector else nil,
			pathA = if unit.path and #unit.path > 0 then unit.path[1].a else nil,
			pathB = if unit.path and #unit.path > 0 then unit.path[#unit.path].b else nil,
			aim = if root then routePoint(unit, root.Position, 20) else nil,
		})
	end
	return list
end

-- Debug and tests: place a roadblock or spike strip ahead of a pretend suspect
-- at pos moving with vel. Returns how many props exist afterwards.
function PoliceAIService:DebugProp(player: Player, kind: string, pos: Vector3, vel: Vector3): number
	local s: Suspect = { pos = pos, vel = vel, car = nil, carRoot = nil, heat = 5 }
	if kind == "roadblock" then
		placeRoadblock(player, s, os.clock())
	else
		placeSpikes(player, s, os.clock())
	end
	return #props
end

-- A player cop's spike strip (TeamService): centered on point, lying across `across`.
function PoliceAIService:PlaceSpikes(point: Vector3, across: Vector3)
	local a = flat(across)
	a = if a.Magnitude > 0.01 then a.Unit else Vector3.new(1, 0, 0)
	local strip = Instance.new("Part")
	strip.Name = "SpikeStrip"
	strip.Size = Vector3.new(24, 0.3, 3)
	strip.Anchored = true
	strip.CanCollide = false
	strip.CanQuery = false
	strip.Color = Color3.fromRGB(30, 30, 30)
	strip.Material = Enum.Material.DiamondPlate
	local forward = Vector3.new(-a.Z, 0, a.X) -- the strip's long side runs along `across`
	strip.CFrame = CFrame.lookAt(point, point + forward)
	CollectionService:AddTag(strip, "SpikeStrip")
	strip.Parent = folder
	table.insert(props, { part = strip, kind = "spikes", expires = os.clock() + Police.spikeSeconds, units = {} })
end

-- Remove every unit and prop for this player (busted, left the server).
function PoliceAIService:Release(player: Player)
	local now = os.clock()
	for _, unit in units do
		if unit.target == player and unit.kind ~= "roadblock" then
			leave(unit, now)
		end
	end
	-- Officers left without a cruiser stop chasing and walk off.
	for _, member in roster do
		if member.state == "orphan" and member.target == player then
			member.target = nil
		end
	end
end

-- Something else that can see suspects (helicopters).
function PoliceAIService:AddSight(sees: (player: Player, pos: Vector3) -> boolean)
	table.insert(sights, sees)
end

function PoliceAIService:SuspectOf(player: Player): Suspect?
	return suspectOf(player)
end

-- An officer without a car who comes some other way (down a rope). Yields while the rig loads; the caller places it and
-- then calls AddOfficer.
function PoliceAIService:BuildOfficer(kit: string): Model?
	return buildOfficer(kit)
end

function PoliceAIService:AddOfficer(rig: Model, target: Player, kit: string)
	local member = newMember(rig, nil, 1, kit)
	member.state = "orphan"
	member.target = target
	rig.Parent = folder
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = false
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	table.insert(roster, member)
end

function PoliceAIService:Init()
	local old = Workspace:FindFirstChild("Police")
	if old then
		old:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Police"
	folder.Parent = Workspace
	HeatService:SetSightProvider(canSee)
	Players.PlayerRemoving:Connect(function(player)
		PoliceAIService:Release(player)
		lastRoadblock[player] = nil
		lastSpikes[player] = nil
		blockedSince[player] = nil
	end)
end

function PoliceAIService:Start()
	graph = TrafficService:GetGraph()
	if graph == nil then
		warn("[Police] no road graph: AI police are off")
		return
	end
	local fast, slow, pathClock, fight = 0, 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		fast += dt
		slow += dt
		pathClock += dt
		local now = os.clock()
		if fast >= 0.1 then
			fast = 0
			checkSpikes()
			updateOfficers()
		end
		fight += dt
		if fight >= 0.2 then
			fight = 0
			for _, member in roster do
				local player = if member.state == "orphan"
					then member.target
					elseif member.state == "out" and member.unit then member.unit.target
					else nil
				local s = suspectOf(player)
				if s and s.heat > 0 then
					engage(member, s, player :: Player, now)
				end
			end
		end
		if pathClock >= 0.5 then
			pathClock = 0
			repathAll(now)
		end
		if slow >= 1 then
			slow = 0
			brain(now)
		end
	end)
end

-- Debug (load test): scale every suspect's car response (1 = normal).
function PoliceAIService:DebugResponseScale(scale: number)
	debugScale = math.clamp(math.floor(scale), 1, 6)
end

return PoliceAIService
