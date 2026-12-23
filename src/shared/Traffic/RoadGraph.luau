--!strict
-- Road and walk graphs (GAME_PROMPT 7.2). Built from tagged node Parts
-- (RoadNode / WalkNode) with the attributes Id, Links ("3,7": nodes you can go to
-- next), SpeedLimit, Lanes and Intersection (+ Approach on stop-line road nodes,
-- Crosswalk on walk corners). The server, the client and the validator all build it
-- the same way, so edge numbers match everywhere: edges are ordered by the from-node's
-- Id, then by the order of its Links.

local RoadGraph = {}

export type NodeRecord = {
	id: number,
	pos: Vector3,
	links: { number },
	speedLimit: number?,
	lanes: number?,
	intersection: string?,
	approach: string?,
	kind: string?,
}

export type Node = {
	id: number,
	pos: Vector3,
	links: { number },
	speedLimit: number,
	lanes: number,
	intersection: string, -- "" when not at an intersection
	approach: string?, -- "EW" | "NS" at the lights; "STOP", "YIELD", "RAIL" or "DIAG" on other stop lines
	kind: string, -- "lane" | "entry" | "stop" | "turn" | "bay" | "garage"
}

export type Edge = {
	index: number,
	from: number,
	to: number,
	a: Vector3,
	b: Vector3,
	length: number,
	dir: Vector3, -- unit, a -> b
}

export type Graph = {
	nodes: { [number]: Node },
	ids: { number }, -- sorted
	edges: { Edge },
	out: { [number]: { Edge } },
	into: { [number]: { Edge } },
	edgeBetween: { [number]: { [number]: Edge } },
	problems: { string }, -- found while building: duplicate ids, dangling links
}

function RoadGraph.parseLinks(text: string?): { number }
	local list = {}
	if text == nil then
		return list
	end
	for token in string.gmatch(text, "[^,%s]+") do
		local n = tonumber(token)
		if n then
			table.insert(list, n)
		end
	end
	return list
end

function RoadGraph.fromRecords(records: { NodeRecord }): Graph
	local graph: Graph = { nodes = {}, ids = {}, edges = {}, out = {}, into = {}, edgeBetween = {}, problems = {} }
	for _, r in records do
		if graph.nodes[r.id] then
			table.insert(graph.problems, `duplicate node id {r.id}`)
			continue
		end
		graph.nodes[r.id] = {
			id = r.id,
			pos = r.pos,
			links = r.links,
			speedLimit = r.speedLimit or 48,
			lanes = r.lanes or 1,
			intersection = r.intersection or "",
			approach = r.approach,
			kind = r.kind or "lane",
		}
		table.insert(graph.ids, r.id)
	end
	table.sort(graph.ids)
	for _, id in graph.ids do
		graph.out[id] = {}
		graph.into[id] = graph.into[id] or {}
		graph.edgeBetween[id] = {}
	end
	for _, id in graph.ids do
		local node = graph.nodes[id]
		for _, to in node.links do
			local target = graph.nodes[to]
			if target == nil then
				table.insert(graph.problems, `node {id} links to missing node {to}`)
				continue
			end
			if graph.edgeBetween[id][to] then
				continue -- repeated link
			end
			local delta = target.pos - node.pos
			local length = delta.Magnitude
			local edge: Edge = {
				index = #graph.edges + 1,
				from = id,
				to = to,
				a = node.pos,
				b = target.pos,
				length = length,
				dir = if length > 1e-6 then delta / length else Vector3.new(0, 0, -1),
			}
			table.insert(graph.edges, edge)
			table.insert(graph.out[id], edge)
			table.insert(graph.into[to], edge)
			graph.edgeBetween[id][to] = edge
		end
	end
	return graph
end

local function recordsOf(parts: { Instance }): { NodeRecord }
	local records: { NodeRecord } = {}
	for _, inst in parts do
		if not inst:IsA("BasePart") then
			continue
		end
		local id = inst:GetAttribute("Id")
		if type(id) ~= "number" then
			continue
		end
		local approach = inst:GetAttribute("Approach")
		table.insert(records, {
			id = id,
			pos = inst.Position,
			links = RoadGraph.parseLinks(inst:GetAttribute("Links") :: string?),
			speedLimit = inst:GetAttribute("SpeedLimit") :: number?,
			lanes = inst:GetAttribute("Lanes") :: number?,
			intersection = inst:GetAttribute("Intersection") :: string?,
			approach = if type(approach) == "string" then approach else nil,
			kind = inst:GetAttribute("Kind") :: string?,
		})
	end
	return records
end

function RoadGraph.fromInstances(parts: { Instance }): Graph
	return RoadGraph.fromRecords(recordsOf(parts))
end

-- Adds the packed data of Shared.Traffic.LocalRoads (small streets, highways, garages, kerb bays) to the records of the
-- four-lane streets: its own nodes, and new link lists for the nodes it joins.
--   nodes: "id x y z speed kind approach junction links" per line; relink: "id links" per line.
function RoadGraph.merge(records: { NodeRecord }, data: { nodes: { string }, relink: string }): { NodeRecord }
	local links: { [number]: { number } } = {}
	for id, list in string.gmatch(data.relink, "(%d+) ([%d,]+)") do
		links[tonumber(id) :: number] = RoadGraph.parseLinks(list)
	end
	for _, r in records do
		r.links = links[r.id] or r.links
	end
	for _, text in data.nodes do
		for line in string.gmatch(text, "[^\n]+") do
			local w = string.split(line, " ")
			table.insert(records, {
				id = tonumber(w[1]) :: number,
				pos = Vector3.new(tonumber(w[2]) :: number, tonumber(w[3]) :: number, tonumber(w[4]) :: number),
				speedLimit = tonumber(w[5]),
				kind = w[6],
				approach = if w[7] ~= "-" then w[7] else nil,
				intersection = if w[8] ~= "-" then w[8] else "",
				links = RoadGraph.parseLinks(w[9]),
			})
		end
	end
	return records
end

-- Every part with the tag, from CollectionService. The road graph also gets the roads kept as data.
function RoadGraph.fromTag(tag: string): Graph
	local records = recordsOf(game:GetService("CollectionService"):GetTagged(tag))
	local module = script.Parent:FindFirstChild("LocalRoads")
	if tag == "RoadNode" and module and #records > 0 then
		RoadGraph.merge(records, (require :: any)(module))
	end
	return RoadGraph.fromRecords(records)
end

function RoadGraph.pointOnEdge(edge: Edge, progress: number): Vector3
	return edge.a + edge.dir * math.clamp(progress, 0, edge.length)
end

-- Closest point on any edge (brute force; fine for occasional lookups).
-- Returns edge, progress along it, horizontal distance. filter may skip edges.
function RoadGraph.nearestEdge(graph: Graph, pos: Vector3, filter: ((Edge) -> boolean)?): (Edge?, number, number)
	local best: Edge? = nil
	local bestProgress, bestDist = 0, math.huge
	local flat = Vector3.new(pos.X, 0, pos.Z)
	for _, edge in graph.edges do
		if filter and not filter(edge) then
			continue
		end
		local a = Vector3.new(edge.a.X, 0, edge.a.Z)
		local dir = Vector3.new(edge.dir.X, 0, edge.dir.Z)
		local t = math.clamp((flat - a):Dot(dir), 0, edge.length)
		local d = (a + dir * t - flat).Magnitude
		if d < bestDist then
			best, bestProgress, bestDist = edge, t, d
		end
	end
	return best, bestProgress, bestDist
end

-- Validation (tools/ValidateRoadGraph and the unit tests) -----------------------

export type ValidateOptions = {
	sharpTurnDegrees: number?, -- default 100
	minLinkLength: number?, -- default 6
	twoWay: boolean?, -- walk graphs: going straight back is not a turn
}

local function angleBetween(a: Vector3, b: Vector3): number
	local fa = Vector3.new(a.X, 0, a.Z)
	local fb = Vector3.new(b.X, 0, b.Z)
	if fa.Magnitude < 1e-6 or fb.Magnitude < 1e-6 then
		return 0
	end
	return math.deg(math.acos(math.clamp(fa.Unit:Dot(fb.Unit), -1, 1)))
end

-- Errors: duplicate ids, dangling links, dead ends, nodes that can't be reached from
-- the rest (or can't get back), sharp turns over the limit away from an
-- intersection, and links shorter than the minimum.
function RoadGraph.validate(graph: Graph, options: ValidateOptions?): { string }
	local opts = options or {}
	local sharp = opts.sharpTurnDegrees or 100
	local minLength = opts.minLinkLength or 6
	local errors: { string } = table.clone(graph.problems)
	if #graph.ids == 0 then
		table.insert(errors, "graph is empty")
		return errors
	end

	for _, id in graph.ids do
		if #graph.out[id] == 0 then
			table.insert(errors, `node {id} is a dead end (no links out)`)
		end
	end

	-- Strong connectivity: everything reachable from the first node, and back.
	local function reach(forward: boolean): { [number]: boolean }
		local seen: { [number]: boolean } = { [graph.ids[1]] = true }
		local stack = { graph.ids[1] }
		while #stack > 0 do
			local id = table.remove(stack) :: number
			for _, edge in (if forward then graph.out[id] else graph.into[id]) do
				local nextId = if forward then edge.to else edge.from
				if not seen[nextId] then
					seen[nextId] = true
					table.insert(stack, nextId)
				end
			end
		end
		return seen
	end
	local there, back = reach(true), reach(false)
	for _, id in graph.ids do
		if not there[id] then
			table.insert(errors, `node {id} is unreachable from node {graph.ids[1]}`)
		elseif not back[id] then
			table.insert(errors, `node {id} cannot get back to node {graph.ids[1]}`)
		end
	end

	for _, id in graph.ids do
		local node = graph.nodes[id]
		for _, outEdge in graph.out[id] do
			if outEdge.length < minLength then
				table.insert(
					errors,
					`link {id} -> {outEdge.to} is too short ({math.round(outEdge.length * 10) / 10} studs)`
				)
			end
		end
		if node.intersection ~= "" then
			continue
		end
		for _, inEdge in graph.into[id] do
			for _, outEdge in graph.out[id] do
				if opts.twoWay and outEdge.to == inEdge.from then
					continue
				end
				local angle = angleBetween(inEdge.dir, outEdge.dir)
				if angle > sharp then
					table.insert(
						errors,
						`sharp turn of {math.round(angle)} deg at node {id} ({inEdge.from} -> {id} -> {outEdge.to}) with no intersection`
					)
				end
			end
		end
	end
	return errors
end

-- Shortest route (by length) from node `from` to node `to`: A* with a binary heap and
-- straight-line distance as the estimate. Returns the edges in order, or nil when `to`
-- can't be reached. maxNodes caps the search (default: every node).
function RoadGraph.path(g: Graph, from: number, to: number, maxNodes: number?): { Edge }?
	if g.nodes[from] == nil or g.nodes[to] == nil then
		return nil
	end
	if from == to then
		return {}
	end
	local goal = g.nodes[to].pos
	local best: { [number]: number } = { [from] = 0 }
	local via: { [number]: Edge } = {}
	local closed: { [number]: boolean } = {}
	-- heap of { f, node }
	local heap: { { number } } = { { (g.nodes[from].pos - goal).Magnitude, from } }
	local function push(item: { number })
		table.insert(heap, item)
		local i = #heap
		while i > 1 do
			local parent = i // 2
			if heap[parent][1] <= heap[i][1] then
				break
			end
			heap[parent], heap[i] = heap[i], heap[parent]
			i = parent
		end
	end
	local function pop(): { number }
		local top = heap[1]
		local last = table.remove(heap) :: { number }
		if #heap > 0 then
			heap[1] = last
			local i = 1
			while true do
				local l, r = i * 2, i * 2 + 1
				local smallest = i
				if l <= #heap and heap[l][1] < heap[smallest][1] then
					smallest = l
				end
				if r <= #heap and heap[r][1] < heap[smallest][1] then
					smallest = r
				end
				if smallest == i then
					break
				end
				heap[smallest], heap[i] = heap[i], heap[smallest]
				i = smallest
			end
		end
		return top
	end
	local expanded = 0
	local limit = maxNodes or #g.ids
	while #heap > 0 do
		local item = pop()
		local node = item[2]
		if closed[node] then
			continue
		end
		if node == to then
			local route: { Edge } = {}
			local at = to
			while at ~= from do
				local e = via[at]
				table.insert(route, 1, e)
				at = e.from
			end
			return route
		end
		closed[node] = true
		expanded += 1
		if expanded > limit then
			return nil
		end
		for _, e in g.out[node] or {} do
			if closed[e.to] then
				continue
			end
			local cost = best[node] + e.length
			if best[e.to] == nil or cost < best[e.to] then
				best[e.to] = cost
				via[e.to] = e
				push({ cost + (g.nodes[e.to].pos - goal).Magnitude, e.to })
			end
		end
	end
	return nil
end

return RoadGraph
