--!strict
-- AmbientCrowdController: the people who fill the city but take no part in it. Every client draws its own, near its own
-- camera: on benches and cafe chairs, talking in groups, queuing at food trucks, behind stalls, at work, dancing outside
-- the clubs, and strolling along the sidewalks. The server's pedestrians (PedestrianService) walk among them.
-- Where they are comes from Config.CrowdSpots (written by ServerStorage.Tools.BuildCrowd); looks from Util.Outfit; motion
-- from NpcAnimController through the "NpcAnim" and "NpcSpeed" attributes. The rigs are anchored and never collide.
--   Strollers wait for the walk signal and for cars that are about to pass; the server is told where they are
--   (CrowdOnFoot), so its traffic brakes for them.
--   Gunfire (Workspace attribute "PanicAt", set by PedestrianService) and fast cars make them run or duck.
--   They can be shot (Shot), blown up (Blast) and run over by this player: the body goes limp and flies, all on this
--   client, and the server hears of it as a crime (CitizenHurt). When WitnessService needs a caller (WitnessNeeded) and
--   one of them had a clear view, that one gets the phone out.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local HeatConfig = require(ReplicatedStorage.Shared.Config.Heat)
local Impact = require(ReplicatedStorage.Shared.Logic.Impact)
local TrafficLogic = require(ReplicatedStorage.Shared.Logic.TrafficLogic)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Body = require(ReplicatedStorage.Shared.Util.Body)
local Limbs = require(ReplicatedStorage.Shared.Logic.Limbs)
local Cover = require(ReplicatedStorage.Shared.Util.Cover)
local Outfit = require(ReplicatedStorage.Shared.Util.Outfit)
local Ragdoll = require(ReplicatedStorage.Shared.Util.Ragdoll)

local CELL = 80
local NEAR = 150 -- people appear within this distance of the camera
local FAR = 185 -- and go beyond this one
local POP = 60 -- closer than this they only appear behind the camera
local CAP, WALKERS = 72, 44
local TOUCH_CAP, TOUCH_WALKERS = 30, 14
local WALK, RUN = 6.4, 19
local CROSS = 10 -- over a street they step out
local CAR_AHEAD = 13 -- a moving car this close in front makes them wait
local TELL_EVERY, TELL_REACH, TELL_MOST = 0.25, 200, 26
local PANIC_RADIUS = 90
local CAR_SPEED, CAR_RADIUS = 28, 16
local BODY_SECONDS = 45 -- time to search it (LootService)
local REST_SECONDS = 1.6 -- a flung body has come to rest: the server is told where, so that it can be searched
local MAX_BODIES = 14
local DAY_ONLY: { [string]: boolean } = { worker = true, farmer = true, beach = true }

type Member = { anim: string, at: CFrame }
type Group = { role: string, members: { Member }, center: Vector3, rank: number, spent: number }
type Person = {
	rig: Model,
	root: BasePart,
	seed: number,
	group: Group?,
	home: CFrame,
	anim: string,
	state: string, -- "stay" | "walk" | "flee" | "cower" | "hide" | "call" | "dead"
	until_: number,
	dir: Vector3,
	from: number,
	to: number,
	along: number,
	side: number,
	halted: boolean, -- standing at a kerb or in front of a car
	pace: number, -- 1, less with broken legs
	callId: number?, -- the server's number for the call they are making
	hideId: number?, -- the same while they run for cover, before the call
	path: { Vector3 }?, -- the way to that cover
}
-- crossings: for the links that cross a signalled street, that junction's offset and the axis they walk across.
type Node = { pos: Vector3, links: { number }, crossings: { [number]: { offset: number, axis: string } }? }

local blameless = false -- a blast somebody else set off: nobody tells the server it was this player

local function blame(remote: string, how: string, pos: Vector3)
	if not blameless then
		Net.fireServer(remote, how, pos)
	end
end

local AmbientCrowdController = {}

local cells: { [number]: { Group } } = {}
local nodes: { Node } = {}
local nodeCells: { [number]: { number } } = {}
local shown: { [Group]: { Person } } = {}
local walkers: { Person } = {}
local loose: { Person } = {} -- running away
local bodies: { Person } = {}
local pool: { [string]: { Person } } = {}
local folder: Folder
local rng = Random.new()
local people = 0

local function keyOf(x: number, z: number): number
	return math.floor(x / CELL) * 4096 + math.floor(z / CELL)
end

local function load()
	local spots = require(ReplicatedStorage.Shared.Config:WaitForChild("CrowdSpots") :: ModuleScript) :: any
	for i, line in spots.groups do
		local parts = string.split(line, "|")
		local members: { Member } = {}
		local sum = Vector3.zero
		for k = 2, #parts do
			local w = string.split(parts[k], " ")
			local pos = Vector3.new(tonumber(w[2]) or 0, tonumber(w[3]) or 0, tonumber(w[4]) or 0)
			sum += pos
			table.insert(
				members,
				{ anim = w[1], at = CFrame.new(pos) * CFrame.Angles(0, math.rad(tonumber(w[5]) or 0), 0) }
			)
		end
		local center = sum / math.max(1, #members)
		local group: Group =
			{ role = parts[1], members = members, center = center, rank = (i * 0.6180339) % 1, spent = 0 }
		local key = keyOf(center.X, center.Z)
		cells[key] = cells[key] or {}
		table.insert(cells[key], group)
		if i % 1500 == 0 then
			task.wait()
		end
	end
	for i, line in spots.walk do
		local w = string.split(line, " ")
		local links: { number } = {}
		for id in string.gmatch(w[4] or "", "%d+") do
			table.insert(links, tonumber(id) :: number)
		end
		local pos = Vector3.new(tonumber(w[1]) or 0, tonumber(w[2]) or 0, tonumber(w[3]) or 0)
		nodes[i] = { pos = pos, links = links }
		if #links > 0 then
			local key = keyOf(pos.X, pos.Z)
			nodeCells[key] = nodeCells[key] or {}
			table.insert(nodeCells[key], i)
		end
	end
	-- The walk list keeps to the blocks; at the lights the corners of a junction are joined across the streets.
	local corners: { [string]: { number } } = {}
	local junctions = City.network()
	for id, junction in junctions do
		local list: { number } = {}
		for i = -1, 1 do
			for j = -1, 1 do
				for _, n in nodeCells[keyOf(junction.x + i * CELL, junction.z + j * CELL)] or {} do
					local p = nodes[n].pos
					if (Vector3.new(p.X - junction.x, 0, p.Z - junction.z)).Magnitude < 52 then
						table.insert(list, n)
					end
				end
			end
		end
		corners[id] = list
	end
	for id, list in corners do
		local junction = junctions[id]
		local offset = ((math.round(junction.x / 396) + math.round(junction.z / 396)) * 4) % 50 -- as Tools.BuildStreets
		for _, n in list do
			for _, to in list do
				local along = nodes[to].pos - nodes[n].pos
				if
					along.Magnitude > 45
					and along.Magnitude < 74
					and #nodes[to].links > 0
					and not table.find(nodes[n].links, to)
				then
					table.insert(nodes[n].links, to)
					local crossings = nodes[n].crossings or {}
					nodes[n].crossings = crossings
					crossings[to] =
						{ offset = offset, axis = if math.abs(along.X) > math.abs(along.Z) then "NS" else "EW" }
				end
			end
		end
	end
end

-- Bodies ---------------------------------------------------------------------------------------------------------------

local SEATED = {
	["Right Hip"] = CFrame.Angles(0, 0, math.rad(90)),
	["Left Hip"] = CFrame.Angles(0, 0, math.rad(-90)),
	["Right Shoulder"] = CFrame.Angles(0, 0, math.rad(60)),
	["Left Shoulder"] = CFrame.Angles(0, 0, math.rad(-60)),
}
local stock: { [string]: CFrame } = {}

local function make(role: string): Person?
	local parts = ReplicatedStorage:FindFirstChild("PedParts")
	local source = parts and parts:FindFirstChild("Rig")
	if source == nil then
		return nil
	end
	local rig = source:Clone() :: Model
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	for _, part in rig:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		elseif part:IsA("Motor6D") and stock[part.Name] == nil then
			stock[part.Name] = part.C0
		end
	end
	root.Anchored = true
	rig.Name = "Citizen"
	Body.setup(rig, "civilian")
	local seed = rng:NextInteger(1, 1000000)
	Outfit.dress(rig, seed, role)
	rig:SetAttribute("NpcSeed", seed)
	return {
		rig = rig,
		root = root,
		seed = seed,
		group = nil,
		home = CFrame.identity,
		anim = "",
		state = "stay",
		until_ = 0,
		dir = Vector3.zero,
		from = 0,
		to = 0,
		along = 0,
		side = 0,
		halted = false,
		pace = 1,
		callId = nil,
		hideId = nil,
		path = nil,
	}
end

local function sitDown(p: Person, seated: boolean)
	for name, turn in SEATED do
		local joint = p.rig:FindFirstChild(name, true)
		if joint and joint:IsA("Motor6D") then
			joint.C0 = if seated then stock[name] * turn else stock[name]
		end
	end
end

local function play(p: Person, anim: string, speed: number)
	p.rig:SetAttribute("NpcAnim", if anim == "idle" then "" else anim)
	p.rig:SetAttribute("NpcSpeed", speed * p.pace)
end

local function take(role: string): Person?
	local list = pool[role]
	local p = if list and #list > 0 then table.remove(list) else make(role)
	if p then
		p.rig:SetAttribute("Role", role)
		people += 1
	end
	return p
end

local function endCall(p: Person, through: boolean)
	if p.hideId then
		p.hideId, p.path = nil, nil
		CollectionService:RemoveTag(p.rig, "Witness")
	end
	local id = p.callId
	if id then
		p.callId = nil
		CollectionService:RemoveTag(p.rig, "Witness")
		p.rig:SetAttribute("CallStart", nil)
		p.rig:SetAttribute("CallEnds", nil)
		Net.fireServer("CitizenCall", id, if through then "done" else "stop")
	end
end

local function give(p: Person)
	endCall(p, false)
	if p.pace < 1 or Body.brokenOf(p.rig) ~= "" or p.rig:GetAttribute("HitAt") then
		Body.setup(p.rig, "civilian")
		p.rig:SetAttribute("HitAt", nil)
	end
	p.pace = 1
	CollectionService:RemoveTag(p.rig, "AnimNpc")
	p.rig.Parent = nil
	p.group = nil
	people -= 1
	local role = tostring(p.rig:GetAttribute("Role"))
	pool[role] = pool[role] or {}
	if #pool[role] < 14 then
		table.insert(pool[role], p)
	else
		p.rig:Destroy()
	end
end

local function place(p: Person, at: CFrame, anim: string, speed: number)
	p.home, p.anim = at, anim
	p.state = "stay"
	sitDown(p, string.sub(anim, 1, 3) == "sit")
	Outfit.hold(
		p.rig,
		if anim == "text" or anim == "sitText"
			then "Phone"
			elseif anim == "drink" then "Cup"
			elseif anim == "" and p.seed % 5 == 0 then "Bag"
			else nil
	)
	play(p, anim, speed)
	p.root.CFrame = at
	p.rig.Parent = folder
	CollectionService:AddTag(p.rig, "AnimNpc")
end

-- Choosing who is there --------------------------------------------------------------------------------------------------

local function hidden(pos: Vector3, cam: CFrame): boolean
	local rel = pos - cam.Position
	return rel.Magnitude > POP or rel.Unit:Dot(cam.LookVector) < 0.2
end

local function release(group: Group)
	local list = shown[group]
	if list then
		shown[group] = nil
		for _, p in list do
			give(p)
		end
	end
end

local first = true
local function choose()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local cam = camera.CFrame
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local clock = Lighting.ClockTime
	local night = clock > 23 or clock < 5.5
	local cap = if touch then TOUCH_CAP else CAP
	if night then
		cap = math.floor(cap * 0.7)
	end
	local now = os.clock()
	for group in shown do
		if (group.center - cam.Position).Magnitude > FAR then
			release(group)
		end
	end
	local wanted: { { group: Group, score: number } } = {}
	local reach = math.ceil(NEAR / CELL)
	local ci, cj = math.floor(cam.Position.X / CELL), math.floor(cam.Position.Z / CELL)
	for i = ci - reach, ci + reach do
		for j = cj - reach, cj + reach do
			for _, group in cells[i * 4096 + j] or {} do
				if shown[group] or group.spent > now or (night and DAY_ONLY[group.role]) then
					continue
				end
				local d = (group.center - cam.Position).Magnitude
				if d < NEAR then
					table.insert(wanted, { group = group, score = d * (0.55 + group.rank * 0.9) })
				end
			end
		end
	end
	table.sort(wanted, function(a, b)
		return a.score < b.score
	end)
	local seated = 0
	for _, list in shown do
		seated += #list
	end
	local budget = if first then 24 else 5
	for _, w in wanted do
		if seated >= cap or budget <= 0 then
			break
		end
		if first or hidden(w.group.center, cam) then
			local list: { Person } = {}
			for _, member in w.group.members do
				local p = take(w.group.role)
				if p then
					p.group = w.group
					place(p, member.at, member.anim, 0)
					table.insert(list, p)
				end
			end
			shown[w.group] = list
			seated += #list
			budget -= #list
		end
	end
	-- Strollers
	local most = if touch then TOUCH_WALKERS else WALKERS
	for i = #walkers, 1, -1 do
		if (walkers[i].root.Position - cam.Position).Magnitude > FAR then
			give(table.remove(walkers, i) :: Person)
		end
	end
	if #walkers < most then
		local near: { number } = {}
		for i = ci - reach, ci + reach do
			for j = cj - reach, cj + reach do
				for _, id in nodeCells[i * 4096 + j] or {} do
					table.insert(near, id)
				end
			end
		end
		for _ = 1, if first then most else 2 do
			local id = if #near > 0 then near[rng:NextInteger(1, #near)] else nil
			if id == nil then
				break
			end
			local links = nodes[id].links
			local to = links[rng:NextInteger(1, #links)]
			local along = rng:NextNumber()
			local pos = nodes[id].pos:Lerp(nodes[to].pos, along)
			if (pos - cam.Position).Magnitude < NEAR and (first or hidden(pos, cam)) then
				local p = take(if rng:NextNumber() < 0.15 then "office" else "street")
				if p then
					place(p, CFrame.new(pos), "", WALK)
					p.state, p.from, p.to, p.halted = "walk", id, to, false
					p.along = along * (nodes[to].pos - nodes[id].pos).Magnitude
					p.side = rng:NextNumber(0.5, 2.4)
					table.insert(walkers, p)
				end
			end
		end
	end
	first = false
end

-- Moving -------------------------------------------------------------------------------------------------------------------

-- A moving car right in front of somebody walking along `dir`.
local moving: { { pos: Vector3, vel: Vector3 } } = {} -- cars near the camera, refreshed 5 times a second
local carWas: { [Instance]: Vector3 } = {}
local carsAt = 0
local function refreshCars(cam: Vector3)
	local now = os.clock()
	local dt = math.max(now - carsAt, 0.05)
	carsAt = now
	table.clear(moving)
	local seen: { [Instance]: Vector3 } = {}
	for _, name in { "Vehicles", "TrafficProxies" } do
		local cars = Workspace:FindFirstChild(name)
		for _, model in if cars then cars:GetChildren() else {} do
			local root = model:IsA("Model") and model.PrimaryPart
			if root and (root.Position - cam).Magnitude < NEAR then
				local was = carWas[model]
				seen[model] = root.Position
				local vel = if was then (root.Position - was) / dt else Vector3.zero
				if vel.Magnitude > 3 and vel.Magnitude < 400 then
					table.insert(moving, { pos = root.Position, vel = vel })
				end
			end
		end
	end
	carWas = seen
end
local function carInFront(pos: Vector3, dir: Vector3): boolean
	for _, car in moving do
		for _, t in { 0, 0.5, 1 } do
			local rel = car.pos + car.vel * t - pos
			local ahead = rel:Dot(dir)
			if
				ahead > 1
				and ahead < CAR_AHEAD
				and Vector3.new(rel.X - dir.X * ahead, 0, rel.Z - dir.Z * ahead).Magnitude < 9
				and math.abs(rel.Y) < 8
			then
				return true
			end
		end
	end
	return false
end

local function halt(p: Person, still: boolean)
	if p.halted ~= still then
		p.halted = still
		play(p, "", if still then 0 else WALK)
	end
end

local function stroll(p: Person, dt: number)
	local crossings = nodes[p.from].crossings
	local crossing = crossings and crossings[p.to]
	if p.halted or (p.seed + math.floor(os.clock() * 5)) % 2 == 0 then
		local way = nodes[p.to].pos - nodes[p.from].pos
		local wait = false
		if crossing and p.along < 2 then
			local phase, left = TrafficLogic.phaseAt(Workspace:GetServerTimeNow(), crossing.offset)
			wait = not TrafficLogic.walkAllowed(phase, crossing.axis, left)
		end
		halt(p, wait or (way.Magnitude > 0.5 and carInFront(p.root.Position, Vector3.new(way.X, 0, way.Z).Unit)))
	end
	if p.halted then
		if crossing and p.along < 2 then
			-- Everybody finds a place of their own at the kerb.
			local at, to = nodes[p.from].pos, nodes[p.to].pos
			local over = Vector3.new(to.X - at.X, 0, to.Z - at.Z).Unit
			local spot = at
				- over * (0.4 + p.seed % 7 * 0.8)
				+ Vector3.new(-over.Z, 0, over.X) * (p.seed // 7 % 9 - 4) * 1.1
			local pos = p.root.Position:Lerp(spot, 1 - math.exp(-dt * 1.6))
			p.root.CFrame = CFrame.lookAt(pos, pos + p.root.CFrame.LookVector:Lerp(over, 1 - math.exp(-dt * 5)))
		end
		return
	end
	local a, b = nodes[p.from].pos, nodes[p.to].pos
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local len = flat.Magnitude
	p.along += (if crossing then CROSS else WALK) * p.pace * dt
	if p.along >= len or len < 0.5 then
		local links = nodes[p.to].links
		local options: { number } = {}
		for _, id in links do
			if id ~= p.from then
				table.insert(options, id)
			end
		end
		local next_ = if #options > 0 then options[rng:NextInteger(1, #options)] else p.from
		p.from, p.to = p.to, next_
		p.along = 0
		return
	end
	local dir = flat.Unit
	local target = a:Lerp(b, p.along / len) + Vector3.new(-dir.Z, 0, dir.X) * p.side
	-- Eased, so that corners are rounded.
	local pos = p.root.Position:Lerp(target, 1 - math.exp(-dt * 4))
	local look = p.root.CFrame.LookVector:Lerp(dir, 1 - math.exp(-dt * 6))
	p.root.CFrame = CFrame.lookAt(pos, pos + Vector3.new(look.X, 0, look.Z) + dir * 0.001)
end

-- Out of its group or off the sidewalk; a group's place stays empty for a while.
local function detach(p: Person)
	local group = p.group
	if group then
		group.spent = os.clock() + 60
		local list = shown[group]
		local i = list and table.find(list, p)
		if list and i then
			table.remove(list, i)
			if #list == 0 then
				shown[group] = nil
			end
		end
		p.group = nil
		return
	end
	for _, list in { walkers, loose } do
		local i = table.find(list, p)
		if i then
			table.remove(list, i)
		end
	end
end

local function scare(p: Person, from: Vector3, always: boolean)
	if p.state == "flee" or p.state == "cower" or p.state == "hide" or p.state == "call" or p.state == "dead" then
		return
	end
	Outfit.hold(p.rig, nil)
	sitDown(p, false)
	if not always and p.seed % 10 < 4 then
		p.state = "cower"
		p.until_ = os.clock() + 9
		play(p, "cower", 0)
		if string.sub(p.anim, 1, 3) == "sit" then
			p.root.CFrame += Vector3.new(0, 1.0, 0)
		end
		return
	end
	local away = p.root.Position - from
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude < 0.5 then p.root.CFrame.LookVector else away.Unit
	local turn = CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0) * away
	p.dir = turn
	p.state = "flee"
	p.until_ = os.clock() + rng:NextNumber(5, 8)
	play(p, "flee", RUN)
	detach(p)
	table.insert(loose, p)
end

local function everyone(): { Person }
	local list: { Person } = {}
	for _, members in shown do
		for _, p in members do
			table.insert(list, p)
		end
	end
	for _, p in walkers do
		table.insert(list, p)
	end
	for _, p in loose do
		table.insert(list, p)
	end
	return list
end

local function scareAll(from: Vector3, radius: number, always: boolean)
	for _, p in everyone() do
		if (p.root.Position - from).Magnitude < radius then
			scare(p, from, always)
		end
	end
end

local rayParams = RaycastParams.new()

-- Hurting them -----------------------------------------------------------------------------------------------------------

local function kill(p: Person, velocity: Vector3, spin: number, how: string)
	endCall(p, false)
	detach(p)
	p.state = "dead"
	people -= 1
	Outfit.hold(p.rig, nil)
	sitDown(p, false)
	CollectionService:RemoveTag(p.rig, "AnimNpc")
	for _, part in p.rig:GetChildren() do
		if part:IsA("BasePart") and part ~= p.root then
			part.CanCollide = true
		end
	end
	Ragdoll.fling(p.rig, velocity, spin)
	table.insert(bodies, p)
	if #bodies > MAX_BODIES then
		(table.remove(bodies, 1) :: Person).rig:Destroy()
	end
	p.until_ = os.clock() + BODY_SECONDS
	blame("CitizenHurt", how, p.root.Position)
	if not blameless then
		task.delay(REST_SECONDS, function()
			if p.rig.Parent ~= nil then
				Net.fireServer("CitizenBody", p.root.Position)
			end
		end)
	end
end

local function wound(
	p: Person,
	damage: number,
	from: Vector3,
	launch: Impact.Launch,
	dir: Vector3,
	how: string,
	hit: Body.Hit
)
	local dead = Body.take(p.rig, damage, hit)
	p.pace = Limbs.pace(Body.brokenOf(p.rig))
	p.rig:SetAttribute("HitAt", Workspace:GetServerTimeNow())
	if dead then
		local flat = Vector3.new(dir.X, 0, dir.Z)
		flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.zero
		kill(p, flat * launch.along + Vector3.new(0, launch.up, 0), launch.spin, how)
		return true
	end
	if p.state == "cower" then
		p.state = "stay"
	end
	if p.callId or p.hideId then
		endCall(p, false)
		p.state = "stay"
	end
	if p.state == "flee" then
		play(p, "flee", RUN)
	end
	scare(p, from, true)
	blame("CitizenHurt", how, p.root.Position)
	return false
end

-- The first citizen in the way of a line, how far along, and which limb. No raycast sees them, so this is worked out from
-- their boxes.
local function inWay(origin: Vector3, dir: Vector3, range: number): (Person?, number, string)
	local best: Person?, bestAt, bestLimb = nil, range, "Chest"
	for _, p in everyone() do
		local rel = p.root.Position - origin
		local along = rel:Dot(dir)
		if along < 0 or along > bestAt + 2 or (rel - dir * along).Magnitude > 3.2 then
			continue
		end
		for _, name in { "Head", "Torso", "Left Leg", "Right Leg", "Left Arm", "Right Arm" } do
			local part = p.rig:FindFirstChild(name)
			if part == nil or not part:IsA("BasePart") then
				continue
			end
			-- Slab test in the part's own space.
			local o, d = part.CFrame:PointToObjectSpace(origin), part.CFrame:VectorToObjectSpace(dir)
			local half = part.Size / 2
			local near, far = -math.huge, math.huge
			for _, axis in { "X", "Y", "Z" } do
				local oo, dd, h = (o :: any)[axis], (d :: any)[axis], (half :: any)[axis]
				if math.abs(dd) < 1e-6 then
					if math.abs(oo) > h then
						near = math.huge
					end
				else
					local a, b = (-h - oo) / dd, (h - oo) / dd
					near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
				end
			end
			if near <= far and near >= 0 and near < bestAt then
				best, bestAt, bestLimb = p, near, Limbs.PARTS[name]
			end
		end
	end
	return best, bestAt, bestLimb
end

-- How far away a citizen stands in the way of this line, nil for none.
function AmbientCrowdController:InWay(origin: Vector3, dir: Vector3, range: number): number?
	local person, at = inWay(origin, dir, range)
	return if person then at else nil
end

-- A bullet of this player's, along `dir` for `range` studs: hurts the first citizen in its way and returns where it hit
-- them and whether it killed.
function AmbientCrowdController:Shot(
	origin: Vector3,
	dir: Vector3,
	range: number,
	damage: number,
	class: string
): (Vector3?, boolean, boolean)
	local best, bestAt, bestLimb = inWay(origin, dir, range)
	if best == nil then
		return nil, false, false
	end
	local bestHead = bestLimb == "Head"
	local launch = Impact.launch(class, if bestHead then 1 else 0.8)
	local dead = wound(best, damage, origin, launch, dir, "shot", { limb = bestLimb, bullet = true })
	return origin + dir * bestAt, dead, bestHead
end

-- innocent: this player did not set it off.
function AmbientCrowdController:Blast(pos: Vector3, radius: number, innocent: boolean?)
	blameless = innocent == true
	for _, p in everyone() do
		local rel = p.root.Position - pos
		if rel.Magnitude < radius then
			local near = 1 - rel.Magnitude / radius
			wound(p, 20 + 90 * near, pos, Impact.launch("grenade", near + 0.3), rel, "blast", { source = "blast" })
		end
	end
	blameless = false
end

-- This player's car, every frame.
local function runOver()
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local car = seat and seat.Name == "DriverSeat" and seat:FindFirstAncestorWhichIsA("Model")
	local root = car and (car :: Model).PrimaryPart
	if not root then
		return
	end
	local v = root.AssemblyLinearVelocity
	if v.Magnitude < Impact.CAR_MIN + 4 then
		return
	end
	local hull = (car :: Model):FindFirstChild("Hull") :: BasePart?
	local size = if hull then hull.Size else (car :: Model):GetExtentsSize()
	for _, p in everyone() do
		local rel = p.root.Position - root.Position
		if rel.Magnitude > size.Z then
			continue
		end
		local at = root.CFrame:PointToObjectSpace(p.root.Position)
		if
			math.abs(at.X) < size.X / 2 + 1
			and math.abs(at.Z) < size.Z / 2 + 1.2
			and math.abs(at.Y) < 7
			and v:Dot(rel) > 0
		then
			local l = Impact.carLaunch(v.Magnitude)
			kill(p, v.Unit * l.along + Vector3.new(0, l.up, 0), l.spin, "car")
		end
	end
end

-- In cover: the call itself.
local function phone(p: Person)
	local id = p.hideId
	if id == nil then
		return
	end
	p.hideId, p.path = nil, nil
	p.callId = id
	p.state = "call"
	p.until_ = os.clock() + HeatConfig.callSeconds
	play(p, "call", 0)
	local server = Workspace:GetServerTimeNow()
	p.rig:SetAttribute("CallStart", server)
	p.rig:SetAttribute("CallEnds", server + HeatConfig.callSeconds)
	Net.fireServer("CitizenCall", id, "start")
end

-- One step of the run for cover. The way was checked when it was found.
local function runToCover(p: Person, dt: number)
	local path = p.path
	local target = path and path[1]
	if path == nil or target == nil or os.clock() > p.until_ then
		phone(p)
		return
	end
	local pos = p.root.Position
	local rel = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	if rel.Magnitude < 1.2 then
		table.remove(path, 1)
		return
	end
	local step = rel.Unit * math.min(RUN * p.pace * dt, rel.Magnitude)
	local down = Workspace:Raycast(pos + step, Vector3.new(0, -7, 0), rayParams)
	local y = if down then down.Position.Y + 3 else pos.Y
	local at = Vector3.new(pos.X + step.X, pos.Y + (y - pos.Y) * math.min(1, dt * 12), pos.Z + step.Z)
	p.root.CFrame = CFrame.lookAt(at, at + rel)
end

-- The server wants somebody here to call the police about something at `pos`.
local function onNeeded(id: number, pos: Vector3)
	local best: Person?, bestDist = nil, HeatConfig.witnessRange
	for _, p in everyone() do
		local eye = p.root.Position + Vector3.new(0, 1.5, 0)
		local d = (eye - pos).Magnitude
		if
			d < bestDist
			and p.callId == nil
			and p.rig:GetAttribute("Role") ~= "inmate" -- no phones in prison
			and p.hideId == nil
			and p.state ~= "dead"
			and Limbs.armsLeft(Body.brokenOf(p.rig)) > 0
		then
			local blocked = Workspace:Raycast(eye, pos - eye, rayParams)
			if blocked == nil or (blocked.Position - pos).Magnitude < 4 then
				best, bestDist = p, d
			end
		end
	end
	local p = best
	if p == nil then
		return
	end
	task.wait(rng:NextNumber(HeatConfig.reactMin, HeatConfig.reactMax))
	if p.state == "dead" or p.rig.Parent == nil or p.callId ~= nil or p.hideId ~= nil then
		return
	end
	-- On their own from now on: out of sight first, then the phone.
	detach(p)
	sitDown(p, false)
	table.insert(loose, p)
	local down = Workspace:Raycast(p.root.Position, Vector3.new(0, -8, 0), rayParams)
	if down then
		p.root.CFrame += Vector3.new(0, down.Position.Y + 3 - p.root.Position.Y, 0)
	end
	p.hideId = id
	CollectionService:AddTag(p.rig, "Witness")
	local me = Players.LocalPlayer.Character
	local threat = if me then me:GetPivot().Position else pos
	p.path = Cover.find(p.root.Position, threat, rayParams)
	if p.path then
		p.state = "hide"
		p.until_ = os.clock() + HeatConfig.hideSeconds
		play(p, "flee", RUN)
	else
		phone(p)
	end
end

local function frame(dt: number)
	dt = math.min(dt, 0.1)
	for _, p in walkers do
		if p.state == "walk" then
			stroll(p, dt)
		elseif p.state == "cower" and os.clock() > p.until_ then
			p.state, p.halted = "walk", false
			play(p, "", WALK)
		end
	end
	for _, members in shown do
		for _, p in members do
			if p.state == "cower" and os.clock() > p.until_ then
				place(p, p.home, p.anim, 0)
			end
		end
	end
	local camera = Workspace.CurrentCamera
	for i = #loose, 1, -1 do
		local p = loose[i]
		if p == nil then
			continue
		elseif p.state == "hide" then
			runToCover(p, dt)
			continue
		elseif p.state == "call" then
			if os.clock() > p.until_ then
				endCall(p, true)
				table.remove(loose, i)
				p.state = "stay"
				scare(p, if camera then camera.CFrame.Position else p.root.Position, true)
			end
			continue
		end
		local step = p.dir * RUN * p.pace * dt
		local pos = p.root.Position
		-- Turn away from walls, keep the feet on the ground.
		if Workspace:Raycast(pos, p.dir * 4, rayParams) then
			p.dir = CFrame.Angles(0, math.rad(50 + p.seed % 60), 0) * p.dir
			step = Vector3.zero
		end
		local down = Workspace:Raycast(pos + step, Vector3.new(0, -7, 0), rayParams)
		local y = if down then down.Position.Y + 3 else pos.Y
		local at = Vector3.new(pos.X + step.X, pos.Y + (y - pos.Y) * math.min(1, dt * 12), pos.Z + step.Z)
		p.root.CFrame = CFrame.lookAt(at, at + p.dir)
		local gone = camera == nil or (at - camera.CFrame.Position).Magnitude > NEAR or hidden(at, camera.CFrame)
		if os.clock() > p.until_ and (gone or os.clock() > p.until_ + 6) then
			table.remove(loose, i)
			give(p)
		end
	end
end

-- Tells the server who is on foot around here.
local function tell(camera: Vector3)
	local near: { { p: Person, d: number } } = {}
	for _, list in { walkers, loose } do
		for _, p in list do
			local d = (p.root.Position - camera).Magnitude
			if d < TELL_REACH then
				table.insert(near, { p = p, d = d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local words: { string } = {}
	for i = 1, math.min(#near, TELL_MOST) do
		local p = near[i].p
		local pos = p.root.Position
		local vel = if p.state == "walk" and not p.halted
			then p.root.CFrame.LookVector * WALK
			elseif p.state == "flee" or p.state == "hide" then p.root.CFrame.LookVector * RUN * p.pace
			else Vector3.zero
		table.insert(
			words,
			string.format("%d %d %d %d", math.round(pos.X), math.round(pos.Z), math.round(vel.X), math.round(vel.Z))
		)
	end
	if #words > 0 then
		Net.fireServer("CrowdOnFoot", table.concat(words, ";"))
	end
end

local function clearBodies()
	for i = #bodies, 1, -1 do
		local p = bodies[i]
		if os.clock() > p.until_ or p.rig.Parent == nil or p.root.Position.Y < -200 then
			table.remove(bodies, i)
			p.rig:Destroy()
		end
	end
end

local function carNearby()
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if seat == nil or seat.AssemblyLinearVelocity.Magnitude < CAR_SPEED then
		return
	end
	local ahead = seat.Position + seat.AssemblyLinearVelocity * 0.35
	scareAll(ahead, CAR_RADIUS, true)
end

-- The groups that are standing together now, for their noise: where, how many, and whether they dance or cheer.
function AmbientCrowdController:Gatherings(): { { at: Vector3, size: number, lively: boolean } }
	local list = {}
	for group, members in shown do
		local size, lively = 0, false
		for _, p in members do
			if p.state == "stay" then
				size += 1
				lively = lively or p.anim == "cheer" or p.anim == "dance" or p.anim == "danceB"
			end
		end
		if size >= 2 then
			table.insert(list, { at = group.center, size = size, lively = lively })
		end
	end
	return list
end

function AmbientCrowdController:Count(): (number, number, number)
	return people, #walkers, #loose
end

function AmbientCrowdController:Start()
	folder = Instance.new("Folder")
	folder.Name = "AmbientCrowd"
	folder.Parent = Workspace
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { folder }
	task.spawn(function()
		load()
		RunService.Heartbeat:Connect(frame)
		RunService.Heartbeat:Connect(runOver)
		Net.onClientEvent("WitnessNeeded", function(id: any, pos: any)
			if type(id) == "number" and typeof(pos) == "Vector3" then
				onNeeded(id, pos)
			end
		end)
		Workspace:GetAttributeChangedSignal("PanicAt"):Connect(function()
			local at: any = Workspace:GetAttribute("PanicAt")
			if typeof(at) == "Vector3" then
				scareAll(at, PANIC_RADIUS, false)
			end
		end)
		local toldAt = 0
		while true do
			local camera = Workspace.CurrentCamera
			if camera then
				refreshCars(camera.CFrame.Position)
				if os.clock() - toldAt >= TELL_EVERY then
					toldAt = os.clock()
					tell(camera.CFrame.Position)
				end
			end
			choose()
			carNearby()
			clearBodies()
			folder:SetAttribute("People", people)
			task.wait(0.2)
		end
	end)
end

return AmbientCrowdController
