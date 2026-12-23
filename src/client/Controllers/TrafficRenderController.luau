--!strict
-- Draws the logical traffic tier (GAME_PROMPT 7.2, 6.4): the server sends, 10 times a
-- second, every logical car within 400 studs as 7 bytes (id, edge, progress, speed).
-- Each becomes an anchored, non-colliding proxy model that glides along its road
-- graph edge between snapshots. The road graph is built from the same tagged nodes
-- in the same order as on the server, so edge numbers match.
--
-- Promotion and demotion: while a physical car with the same TrafficId exists, the
-- proxy is hidden, so a car is never drawn twice; a proxy that stops appearing in
-- snapshots stays up to 1 s until its physical car has streamed in.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Traffic = require(Shared.Config.Traffic)
local Vehicles = require(Shared.Config.Vehicles)
local TrafficLogic = require(Shared.Logic.TrafficLogic)
local RoadGraph = require(Shared.Traffic.RoadGraph)
local Graybox = require(Shared.Vehicles.Graybox)
local Net = require(Shared.Net.Net)

type Proxy = {
	id: number,
	model: Model,
	root: BasePart,
	rideHeight: number,
	edge: RoadGraph.Edge,
	progress: number, -- studs along edge (extrapolated)
	speed: number,
	seenAt: number,
	drawnPos: Vector3,
	drawnLook: Vector3,
	parked: boolean,
	parts: { BasePart }, -- all of it, each anchored and moved by itself in one bulk call per frame
	offsets: { CFrame },
	owed: number, -- seconds not drawn yet (far cars are drawn less often)
	still: boolean,
	people: { BasePart }, -- the driver, hidden while the car is parked
}

local TrafficRenderController = {}

local graph: RoadGraph.Graph? = nil
local proxies: { [number]: Proxy } = {}
local folder: Folder
local physicalIds: { [number]: boolean } = {}
local PARKED = 255 -- the speed that means: at the kerb, nobody in it
local PEOPLE = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local stats = { snapshots = 0, bytes = 0 }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- The edge a car goes on along when it does not turn off (nil where it has a choice).
local function onward(g: RoadGraph.Graph, node: number): RoadGraph.Edge?
	local out = g.out[node]
	for i = 2, #out do
		if g.nodes[out[i].to].kind ~= "bay" and g.nodes[out[i].to].kind ~= "bus" then
			return nil
		end
	end
	return out[1]
end

local function ensureGraph(): RoadGraph.Graph?
	if graph == nil then
		local g = RoadGraph.fromTag("RoadNode")
		if #g.edges > 0 then
			graph = g
		end
	end
	return graph
end

local function createProxy(id: number, edge: RoadGraph.Edge, progress: number): Proxy
	local specId, colorIndex = TrafficLogic.lookFor(id)
	local spec = Vehicles[specId]
	local model = Graybox.buildProxy(spec, if colorIndex == 0 then nil else Traffic.colors[colorIndex], id)
	model.Name = `TrafficProxy{id}`
	local pos = RoadGraph.pointOnEdge(edge, progress)
	local look = flat(edge.dir).Unit
	local rideHeight = Graybox.rideHeight(spec)
	local base = pos + Vector3.new(0, rideHeight, 0)
	model:PivotTo(CFrame.lookAt(base, base + look)) -- placed before it is ever drawn
	local root = model.PrimaryPart :: BasePart
	local parts: { BasePart }, offsets: { CFrame } = {}, {}
	local inverse = root.CFrame:Inverse()
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") then
			table.insert(parts, inst)
			table.insert(offsets, inverse * inst.CFrame)
		end
	end
	for _, inst in model:GetDescendants() do
		if inst:IsA("WeldConstraint") or inst:IsA("JointInstance") then
			inst:Destroy()
		end
	end
	for _, part in parts do
		part.Anchored = true
	end
	local people: { BasePart } = {}
	for _, name in PEOPLE do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(people, part)
		end
	end
	model.Parent = folder
	return {
		id = id,
		model = model,
		root = root,
		parts = parts,
		offsets = offsets,
		owed = 0,
		still = false,
		rideHeight = rideHeight,
		edge = edge,
		progress = progress,
		speed = 0,
		seenAt = 0,
		drawnPos = pos,
		drawnLook = look,
		parked = false,
		people = people,
	}
end

local function onSnapshot(data: buffer)
	local g = ensureGraph()
	if g == nil or typeof(data) ~= "buffer" then
		return
	end
	stats.snapshots += 1
	stats.bytes += buffer.len(data)
	local now = os.clock()
	for _, car in TrafficLogic.unpack(data) do
		local edge = g.edges[car.edge]
		if edge == nil then
			continue
		end
		local p = proxies[car.id]
		if p == nil then
			p = createProxy(car.id, edge, car.fraction * edge.length)
			proxies[car.id] = p
		end
		local proxy = p :: Proxy
		proxy.edge = edge
		proxy.progress = car.fraction * edge.length
		local parked = car.speed == PARKED
		proxy.speed = if parked then 0 else car.speed
		if parked ~= proxy.parked then
			proxy.parked = parked
			for _, part in proxy.people do
				part.Transparency = if parked then 1 else 0
			end
		end
		proxy.seenAt = now
	end
end

local function refreshPhysical()
	table.clear(physicalIds)
	local vehicles = Workspace:FindFirstChild("Vehicles")
	if vehicles == nil then
		return
	end
	for _, model in vehicles:GetChildren() do
		local id = model:GetAttribute("TrafficId")
		if type(id) == "number" then
			physicalIds[id] = true
		end
	end
end

local frame = 0
local moved: { BasePart } = {}
local goals: { CFrame } = {}

local function render(frameTime: number)
	local now = os.clock()
	frame += 1
	table.clear(moved)
	table.clear(goals)
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	refreshPhysical()
	for id, p in proxies do
		-- Promoted (its physical car is here), or gone from the snapshots for 1 s.
		if physicalIds[id] or now - p.seenAt > 1 then
			p.model:Destroy()
			proxies[id] = nil
			continue
		end
		p.owed += frameTime
		local far = (p.drawnPos - eye).Magnitude
		local every = if far < 130 then 1 elseif far < 240 then 2 else 3
		if (frame + id) % every ~= 0 then
			continue
		end
		local dt = p.owed
		p.owed = 0
		-- Glide along the edge; carry on into the next one only where there is no
		-- choice of way, otherwise wait at the end for the next snapshot.
		p.progress += p.speed * dt
		local g = graph :: RoadGraph.Graph
		while p.progress > p.edge.length and p.speed > 0 do
			local next_ = onward(g, p.edge.to)
			if next_ == nil then
				break
			end
			p.progress -= p.edge.length
			p.edge = next_
		end
		p.progress = math.min(p.progress, p.edge.length)
		local target = RoadGraph.pointOnEdge(p.edge, p.progress)
		local look = p.edge.dir
		if p.parked and g.out[p.edge.to][1] then
			look = (g.out[p.edge.to][1].b - p.edge.a).Unit -- along the kerb
		end
		local alpha = 1 - math.exp(-dt * 12)
		local jump = (target - p.drawnPos).Magnitude
		if p.speed == 0 and jump < 0.02 and p.drawnLook:Dot(look) > 0.9999 then
			if p.still then
				continue
			end
			p.still = true
		else
			p.still = false
		end
		p.drawnPos = if jump > 40 then target else p.drawnPos:Lerp(target, alpha)
		p.drawnLook = p.drawnLook:Lerp(look, 1 - math.exp(-dt * 6))
		if p.drawnLook.Magnitude < 1e-3 then
			p.drawnLook = look
		end
		local base = p.drawnPos + Vector3.new(0, p.rideHeight, 0)
		local cf = CFrame.lookAt(base, base + p.drawnLook.Unit)
		for i, part in p.parts do
			table.insert(moved, part)
			table.insert(goals, cf * p.offsets[i])
		end
	end
	if #moved > 0 then
		Workspace:BulkMoveTo(moved, goals, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function TrafficRenderController:GetStats(): { [string]: number }
	local n = 0
	for _ in proxies do
		n += 1
	end
	return { proxies = n, snapshots = stats.snapshots, bytes = stats.bytes }
end

function TrafficRenderController:Start()
	folder = Instance.new("Folder")
	folder.Name = "TrafficProxies"
	folder.Parent = Workspace
	Net.onClientEvent("TrafficSnapshot", onSnapshot)
	RunService.RenderStepped:Connect(render)
	-- The moment a promoted car's physical model arrives, drop its proxy (not at the
	-- next render step), so the two are never drawn in the same frame.
	task.spawn(function()
		local vehicles = Workspace:WaitForChild("Vehicles")
		vehicles.ChildAdded:Connect(function(model: Instance)
			local id = model:GetAttribute("TrafficId")
			local p = if type(id) == "number" then proxies[id] else nil
			if p then
				p.model:Destroy()
				proxies[id :: number] = nil
			end
		end)
	end)
end

return TrafficRenderController
