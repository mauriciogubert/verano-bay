--!strict
-- RideService: cars that come to you. A cab or a Hitch pulls up, waits for its passenger and takes them (and whoever else
-- gets in) anywhere on the island: it drives off, the screen goes dark, it pulls in at the other end. Tow Bros bring the
-- player's own car the same way, out of the police impound too. The mechanic repairs a car where it stands.
-- All of them follow the lanes of the road graph from a few hundred studs out of sight.
-- Attributes: RideFade (the screen is dark). PhoneSync "ride": { state, tier, away?, why? }; the car carries RideFor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Phone)
local CarMods = require(ReplicatedStorage.Shared.Logic.CarMods)
local Logic = require(ReplicatedStorage.Shared.Logic.Phone)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)
local VehicleMath = require(ReplicatedStorage.Shared.Logic.VehicleMath)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Graybox = require(ReplicatedStorage.Shared.Vehicles.Graybox)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local GarageService = require(script.Parent.GarageService)
local HeatService = require(script.Parent.HeatService)
local PedestrianService = require(script.Parent.PedestrianService)
local VehicleService = require(script.Parent.VehicleService)
local Notify = require(script.Parent.Parent.Util.Notify)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local ROAD_RANGE = 260 -- from the player to a lane
local LEAST, MOST = 170, 420 -- studs the car comes along the road
local LATE = 40 -- seconds; then it simply stands there
local CRUISE = 62 -- studs a second
local LANES = { lane = true, entry = true, stop = true, turn = true }
local REST = { throttle = 0, steer = 0, handbrake = true }

type Trip = { model: Model, path: { Vector3 }, at: number, blocked: number, look: number, gap: number, push: number }
type Job = {
	player: Player,
	kind: string, -- "ride" | "tow"
	model: Model,
	trip: Trip,
	state: string, -- "coming" | "waiting" | "driving" | "there" | "leaving"
	since: number,
	tier: Config.Tier?,
	to: Vector3?,
	price: number,
}

local RideService = {}
local jobs: { [Player]: Job } = {}
local leaving: { [Model]: { trip: Trip, since: number } } = {}
local banned: { [Player]: number } = {}
local graph: RoadGraph.Graph? = nil
local rng = Random.new()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function roads(): RoadGraph.Graph
	local g = graph or RoadGraph.fromTag("RoadNode")
	graph = g
	return g
end

local function onLane(e: RoadGraph.Edge): boolean
	local n = roads().nodes
	return LANES[n[e.from].kind] == true
		and n[e.to].kind ~= "turn"
		and LANES[n[e.to].kind] == true
		and n[e.from].kind ~= "turn"
end

-- The straightest way on from an edge, forwards or back.
local function follow(edge: RoadGraph.Edge, back: boolean): RoadGraph.Edge?
	local g = roads()
	local best: RoadGraph.Edge?, score = nil, -2
	for _, e in if back then g.into[edge.from] else g.out[edge.to] do
		if LANES[g.nodes[e.from].kind] and LANES[g.nodes[e.to].kind] then
			local dot = e.dir:Dot(edge.dir)
			if dot > score then
				best, score = e, dot
			end
		end
	end
	return best
end

-- The way to the lane nearest `pos`, begun out of sight (or `least` studs away).
local function wayTo(pos: Vector3, least: number, most: number): { Vector3 }?
	local edge, progress, away = RoadGraph.nearestEdge(roads(), pos, onLane)
	if edge == nil or away > ROAD_RANGE then
		return nil
	end
	local stop = RoadGraph.pointOnEdge(edge, progress)
	local path = { stop }
	local cursor: RoadGraph.Edge, left = edge, progress
	local total = 0
	while total < most do
		if left > 1 then
			-- Somewhere along this edge will do.
			for step = 40, left, 40 do
				local p = RoadGraph.pointOnEdge(cursor, left - step)
				if total + step >= least and not PlayerPositions.canAnyoneSee(p, 420) then
					table.insert(path, 1, p)
					return path
				end
			end
			total += left
			table.insert(path, 1, cursor.a)
		end
		if total >= least and not PlayerPositions.canAnyoneSee(cursor.a, 420) then
			break
		end
		local before = follow(cursor, true)
		if before == nil then
			break
		end
		cursor, left = before, before.length
	end
	return if #path >= 2 and total >= 30 then path else nil
end

-- On from where a car stands.
local function wayOn(pos: Vector3, look: Vector3, length: number): { Vector3 }
	local best = RoadGraph.nearestEdge(roads(), pos, function(e)
		return onLane(e) and e.dir:Dot(look) > 0.4
	end)
	local path = { pos }
	local total = 0
	local cursor = best
	while cursor and total < length do
		if (cursor.b - pos).Magnitude > 12 then
			table.insert(path, cursor.b)
		end
		total += cursor.length
		cursor = follow(cursor, false)
	end
	if #path < 2 then
		table.insert(path, pos + look * 60)
	end
	return path
end

local function newTrip(model: Model, path: { Vector3 }): Trip
	return { model = model, path = path, at = 1, blocked = 0, look = 0, gap = math.huge, push = 0 }
end

-- Whatever stands in the way, 0..reach studs ahead.
local function gapAhead(trip: Trip, root: BasePart, reach: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { trip.model }
	local size = root.Size
	local hit = Workspace:Blockcast(
		root.CFrame * CFrame.new(0, 0.6, 0),
		Vector3.new(math.max(size.X, 5), 1.5, 1),
		root.CFrame.LookVector * (reach + size.Z / 2),
		params
	)
	if hit == nil then
		return math.huge
	end
	local other = hit.Instance:FindFirstAncestorWhichIsA("Model")
	while other and other:FindFirstChildOfClass("Humanoid") == nil and other:GetAttribute("VehicleId") == nil do
		other = other:FindFirstAncestorWhichIsA("Model")
	end
	return if other then math.max(hit.Distance - size.Z / 2, 0) else math.huge
end

-- Drives a car along its path and stops at the end of it.
local function driver(trip: Trip, toStop: boolean): VehicleService.AIInput
	return function(_car: Model, chassis): any
		local root: BasePart = chassis.root
		local pos, v = root.Position, chassis.forwardSpeed
		local path = trip.path
		while trip.at < #path - 1 do
			local a, b = flat(path[trip.at]), flat(path[trip.at + 1])
			if (flat(pos) - a):Dot((b - a).Unit) > (b - a).Magnitude then
				trip.at += 1
			else
				break
			end
		end
		-- A point ahead along the path, and what is left of it.
		local a, b = flat(path[trip.at]), flat(path[trip.at + 1])
		local along = math.clamp((flat(pos) - a):Dot((b - a).Unit), 0, (b - a).Magnitude)
		local need = math.max(16, v * 0.75)
		local left = (b - a).Magnitude - along
		local target: Vector3? = nil
		if left >= need then
			target = a + (b - a).Unit * (along + need)
		end
		for i = trip.at + 1, #path - 1 do
			local c, d = flat(path[i]), flat(path[i + 1])
			local length = (d - c).Magnitude
			if target == nil and left + length >= need then
				target = c + (d - c).Unit * (need - left)
			end
			left += length
		end
		local aim = target or flat(path[#path]) + (b - a).Unit * 12
		local at = root.CFrame:PointToObjectSpace(Vector3.new(aim.X, pos.Y, aim.Z))
		local alpha = math.atan2(at.X, -at.Z)
		local reach = math.max(flat(at).Magnitude, 1)
		local spec = chassis.spec
		local wheel = math.deg(math.atan(2 * spec.wheelbase * math.sin(alpha) / reach))
		local steer = math.clamp(wheel / math.max(VehicleMath.steerAngle(1, v, spec.maxSteer, spec.topSpeed), 1), -1, 1)
		local want = CRUISE * math.clamp(1.15 - math.abs(alpha) * 1.6, 0.25, 1)
		if toStop then
			want = math.min(want, math.sqrt(2 * 16 * math.max(left - 2, 0)))
		end
		local now = os.clock()
		if now >= trip.look then
			trip.look = now + 0.12
			trip.gap = gapAhead(trip, root, 14 + v * 0.9)
		end
		if trip.gap < math.huge and now > trip.push then
			want = math.min(want, math.max(trip.gap - 7, 0) * 1.4)
			if v < 2 then
				trip.blocked = if trip.blocked == 0 then now else trip.blocked
				if now - trip.blocked > 7 then
					trip.push, trip.blocked = now + 2, 0
				end
			end
		else
			trip.blocked = 0
		end
		if toStop and left < 3 and v < 3 then
			return REST
		end
		local throttle = math.clamp((want - v) * 0.25, -1, 1)
		if throttle < 0 and v < 1.5 then
			throttle = 0
		end
		return { throttle = throttle, steer = steer, handbrake = false }
	end
end

local function seatDriver(model: Model)
	local seat = model:FindFirstChild("DriverSeat")
	if seat == nil or not seat:IsA("BasePart") then
		return
	end
	local ok, rig = pcall(function()
		return NpcRig.build({
			skin = Color3.fromRGB(205, 155, 115),
			shirt = Color3.fromRGB(70, 78, 96),
			pants = Color3.fromRGB(38, 40, 50),
		}, "NpcDriver", if rng:NextNumber() < 0.5 then "office" else "street")
	end)
	if ok then
		rig.Name = "NpcDriver"
		NpcRig.seat(rig, seat.CFrame, model)
	end
end

local function stand(): any
	return REST
end

local function startAt(path: { Vector3 }): CFrame
	return CFrame.lookAt(path[1], Vector3.new(path[2].X, path[1].Y, path[2].Z))
end

local function tell(job: Job, state: string, why: string?)
	Net.fireClient("PhoneSync", job.player, "ride", {
		state = state,
		tier = if job.tier then job.tier.id else nil,
		kind = job.kind,
		why = why,
		model = job.model,
	})
end

local function set(job: Job, state: string)
	job.state, job.since = state, os.clock()
	tell(job, state)
end

-- The driver goes on their way; the car is taken away once nobody sees it.
local function sendOff(model: Model)
	local root = model.PrimaryPart
	if root == nil or model.Parent == nil then
		return
	end
	model:SetAttribute("RideFor", nil)
	local trip = newTrip(model, wayOn(root.Position, root.CFrame.LookVector, 900))
	leaving[model] = { trip = trip, since = os.clock() }
	VehicleService:SetAI(model, driver(trip, false))
end

local function finish(job: Job, why: string?)
	if jobs[job.player] == job then
		jobs[job.player] = nil
	end
	tell(job, "over", why)
	if job.kind == "ride" then
		if job.model.Parent then
			for _, player in VehicleService:Riders(job.model) do
				player:SetAttribute("RideFade", nil)
			end
			VehicleService:Eject(job.model)
			sendOff(job.model)
		end
	end
end

local function able(player: Player): string?
	if player:GetAttribute("Jailed") == true or player:GetAttribute("Downed") == true then
		return "Not now"
	elseif HeatService:GetHeat(player) > 0 then
		return "Nobody drives a wanted person. Lose the police first"
	elseif jobs[player] then
		return "One is on its way already"
	end
	return nil
end

function RideService:Book(player: Player, tierId: string, to: Vector3): (boolean, string?)
	local tier = Logic.tier(tierId)
	local pos = PlayerPositions.of(player)
	local why = able(player)
	if tier == nil or pos == nil then
		return false, "Not now"
	elseif why then
		return false, why
	end
	local ban = (banned[player] or 0) - os.clock()
	if ban > 0 then
		return false, `You're banned for another {math.ceil(ban / 60)} min. Be nicer to the drivers`
	end
	local distance = flat(to - pos).Magnitude
	if distance < Config.ride.least then
		return false, "That's a walk"
	end
	local price = Logic.fare(tier, distance)
	local data = DataService:GetData(player)
	if data == nil or data.cash < price then
		return false, `Needs ${price}`
	end
	local path = wayTo(pos, LEAST, MOST)
	if path == nil then
		return false, "No street near you"
	end
	local model = VehicleService:Spawn(tier.vehicle, startAt(path), stand, { riders = true })
	model:SetAttribute("RideFor", player.UserId)
	seatDriver(model)
	local trip = newTrip(model, path)
	VehicleService:SetAI(model, driver(trip, true))
	local job: Job = {
		player = player,
		kind = "ride",
		model = model,
		trip = trip,
		state = "coming",
		since = os.clock(),
		tier = tier,
		to = to,
		price = price,
	}
	jobs[player] = job
	tell(job, "coming")
	return true, nil
end

function RideService:Deliver(player: Player, guid: string): (boolean, string?)
	local data = DataService:GetData(player)
	local car = if data then data.ownedCars[guid] else nil
	local why = able(player)
	if data == nil or car == nil then
		return false, "You don't own that car"
	elseif why then
		return false, why
	elseif player:GetAttribute("Police") == true then
		return false, "On duty: spawn a cruiser instead"
	end
	local pos = PlayerPositions.of(player)
	local path = if pos then wayTo(pos, LEAST, MOST) else nil
	if path == nil then
		return false, "No street near you"
	end
	local day = os.time() // 86400
	local free = Logic.freeLeft(data.tow, day) > 0
	local price = Logic.towPrice(CarMods.worth(Vehicles[car.modelId]), car.impound == true, data.tow, day)
	if price > 0 and not EconomyService:Spend(player, price, "tow") then
		return false, `Needs ${price}`
	end
	if free then
		Logic.useFree(data.tow, day)
	end
	car.impound = nil
	local model = GarageService:Place(player, guid, startAt(path), stand)
	if model == nil then
		return false, "Unknown car"
	end
	GarageService:Publish(player)
	RideService:PublishTow(player)
	seatDriver(model)
	local trip = newTrip(model, path)
	VehicleService:SetAI(model, driver(trip, true))
	model:SetAttribute("RideFor", player.UserId)
	jobs[player] = {
		player = player,
		kind = "tow",
		model = model,
		trip = trip,
		state = "coming",
		since = os.clock(),
		price = price,
	}
	tell(jobs[player], "coming")
	return true, nil
end

function RideService:PublishTow(player: Player)
	local data = DataService:GetData(player)
	if data then
		player:SetAttribute("TowPlan", data.tow.plan == true)
		player:SetAttribute("TowFree", Logic.freeLeft(data.tow, os.time() // 86400))
	end
end

local function buyPlan(player: Player)
	local data = DataService:GetData(player)
	if data == nil or data.tow.plan then
		return
	end
	if EconomyService:Spend(player, Config.tow.plan, "tow") then
		data.tow.plan = true
		RideService:PublishTow(player)
		Notify.send(player, `Tow Bros Unlimited*. *{Config.tow.free} free a day`, "good")
	else
		Notify.send(player, `Needs ${Config.tow.plan}`, "bad")
	end
end

-- The player's own car, or the one they drove last, close by.
local function brokenCar(player: Player): Model?
	local pos = PlayerPositions.of(player)
	local best: Model?, range = nil, Config.fixRange
	for _, model in if pos then VehicleService:GetCars() else {} do
		local root = model.PrimaryPart
		local mine = model:GetAttribute("OwnerUserId") == player.UserId
			or model:GetAttribute("LastDriver") == player.UserId
		if root and mine and model:GetAttribute("Wreck") ~= true then
			local d = (root.Position - pos :: Vector3).Magnitude
			if d < range then
				best, range = model, d
			end
		end
	end
	return best
end

function RideService:Fix(player: Player): (boolean, string?)
	local model = brokenCar(player)
	if model == nil then
		return false, "Get next to the car first"
	elseif HeatService:GetHeat(player) > 0 then
		return false, "Not with the police after you"
	end
	local spec = CarMods.specOf(model)
	local health = (model:GetAttribute("Health") :: number?) or 0
	local most = (model:GetAttribute("MaxHealth") :: number?) or 1
	if spec == nil or (health >= most and model:GetAttribute("Crumple") == nil) then
		return false, "Nothing wrong with it"
	end
	local price = math.max(
		Config.fixLeast,
		math.round(CarMods.repairPrice(spec, math.clamp(1 - health / most, 0, 1)) * Config.fixMarkup)
	)
	if not EconomyService:Spend(player, price, "repair") then
		return false, `Needs ${price}`
	end
	Notify.send(player, `Gil is on it. ${price}`, "info")
	task.delay(5, function()
		if model.Parent and model:GetAttribute("Wreck") ~= true then
			VehicleService:Repair(model)
			Notify.send(player, "Good as new. Don't ask where the parts came from.", "good")
		end
	end)
	return true, nil
end

-- The dark part of a ride: everybody in the car wakes up at the other end.
local function jump(job: Job)
	local model = job.model
	local to = job.to :: Vector3
	local path = wayTo(to, 60, 90)
	local riders = VehicleService:Riders(model)
	for _, player in riders do
		player:SetAttribute("RideFade", true)
	end
	task.wait(0.8)
	if path then
		for _, player in riders do
			task.spawn(function()
				pcall(function()
					player:RequestStreamAroundAsync(path[#path], 6)
				end)
			end)
		end
	end
	task.wait(1)
	if model.Parent == nil or model.PrimaryPart == nil or jobs[job.player] ~= job then
		return
	end
	if path then
		local spec = Vehicles[(job.tier :: Config.Tier).vehicle]
		model:PivotTo(startAt(path) * CFrame.new(0, Graybox.rideHeight(spec) + 0.3, 0))
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
			end
		end
		VehicleService:Adopt(model)
		job.trip = newTrip(model, path)
		VehicleService:SetAI(model, driver(job.trip, true))
	end
	task.wait(0.6)
	for _, player in riders do
		player:SetAttribute("RideFade", nil)
	end
	set(job, "there")
end

local function left(job: Job): number
	local root = job.model.PrimaryPart
	return if root then flat(root.Position - job.trip.path[#job.trip.path]).Magnitude else math.huge
end

local function stepOut(job: Job)
	-- The Tow Bros driver hands it over and walks away.
	local model = job.model
	local rig = model:FindFirstChild("NpcDriver")
	local root = model.PrimaryPart
	VehicleService:SetAI(model, nil)
	VehicleService:SetPromptEnabled(model, true)
	model:SetAttribute("RideFor", nil)
	if rig and root and rig:IsA("Model") then
		local spec = Vehicles[model:GetAttribute("VehicleId") :: string]
		local at = root.CFrame * Vector3.new(-spec.size.X / 2 - 2.6, 0, 0)
		local floor = Workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0))
		local y = if floor then floor.Position.Y else at.Y - 2
		NpcRig.unseat(
			rig,
			CFrame.lookAt(Vector3.new(at.X, y + 3, at.Z), Vector3.new(at.X, y + 3, at.Z) - root.CFrame.LookVector)
		)
		rig.Name = "Passerby"
		local on = Vector3.new(at.X, y, at.Z) - root.CFrame.LookVector * 45
		PedestrianService:Walk(rig, { on }, 20, function()
			PedestrianService:Leave(rig)
			rig:Destroy()
		end)
	end
end

local function step(job: Job, now: number)
	local model, player = job.model, job.player
	if model.Parent == nil or model.PrimaryPart == nil or model:GetAttribute("Wreck") == true then
		if jobs[player] == job then
			jobs[player] = nil
		end
		player:SetAttribute("RideFade", nil)
		tell(job, "over", "The car didn't make it")
		return
	end
	if job.kind == "ride" and model:GetAttribute("HitBy") == player.UserId then
		banned[player] = now + Config.ride.ban
		finish(job, `The driver banned you for {Config.ride.ban // 60} min`)
		return
	end
	if job.state == "coming" then
		if left(job) < 6 or now - job.since > LATE then
			if left(job) >= 6 then
				local path = job.trip.path
				local spec = Vehicles[model:GetAttribute("VehicleId") :: string]
				local stop, before = path[#path], path[#path - 1]
				model:PivotTo(
					CFrame.lookAt(stop, stop + flat(stop - before)) * CFrame.new(0, Graybox.rideHeight(spec) + 0.3, 0)
				)
				VehicleService:Adopt(model)
			end
			if job.kind == "tow" then
				stepOut(job)
				finish(job, "Your car is here")
			else
				VehicleService:SetAI(model, stand)
				set(job, "waiting")
			end
		end
	elseif job.state == "waiting" then
		if table.find(VehicleService:Riders(model), player) then
			if not EconomyService:Spend(player, job.price, "ride") then
				finish(job, `Needs ${job.price}`)
				return
			end
			set(job, "driving")
			local root = model.PrimaryPart
			job.trip = newTrip(model, wayOn(root.Position, root.CFrame.LookVector, 500))
			VehicleService:SetAI(model, driver(job.trip, false))
			task.delay(4.5, function()
				if jobs[player] == job and job.state == "driving" then
					if table.find(VehicleService:Riders(model), player) then
						jump(job)
					else
						finish(job, "You got out early")
					end
				end
			end)
		elseif now - job.since > Config.ride.wait then
			finish(job, "The driver got tired of waiting")
		end
	elseif job.state == "there" then
		if left(job) < 6 or now - job.since > 12 then
			finish(job, `You're here. ${job.price}`)
		end
	end
end

function RideService:Job(player: Player): Job?
	return jobs[player]
end

function RideService:Init()
	local function answer(player: Player, ok: boolean, why: string?)
		if not ok then
			Notify.send(player, why or "Not now", "bad")
		end
	end
	Net.onServerEvent("RideBook", function(player: Player, tier: string, to: Vector3)
		answer(player, RideService:Book(player, tier, to))
	end)
	Net.onServerEvent("Deliver", function(player: Player, guid: string)
		answer(player, RideService:Deliver(player, guid))
	end)
	Net.onServerEvent("FixCar", function(player: Player)
		answer(player, RideService:Fix(player))
	end)
	Net.onServerEvent("TowPlan", buyPlan)
	Net.onServerEvent("RideCancel", function(player: Player)
		local job = jobs[player]
		if job and job.kind == "ride" and (job.state == "coming" or job.state == "waiting") then
			finish(job, "Cancelled")
		end
	end)
	DataService.Loaded:Connect(function(player: Player)
		RideService:PublishTow(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		local job = jobs[player]
		jobs[player], banned[player] = nil, nil
		if job and job.kind == "ride" and job.model.Parent then
			VehicleService:Despawn(job.model)
		end
	end)
end

function RideService:Start()
	task.spawn(function()
		while task.wait(0.2) do
			local now = os.clock()
			for _, job in table.clone(jobs) do
				step(job, now)
			end
			for model, l in leaving do
				local root = model.PrimaryPart
				if model.Parent == nil or root == nil then
					leaving[model] = nil
				elseif
					model:GetAttribute("Wreck") ~= true
					and (
						now - l.since > 45
						or (now - l.since > 5 and not PlayerPositions.canAnyoneSee(root.Position, 260))
					)
				then
					leaving[model] = nil
					VehicleService:Despawn(model)
				end
			end
		end
	end)
end

return RideService
