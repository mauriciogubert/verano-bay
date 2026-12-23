--!strict
-- The way along the roads to a place, for the maps app, the minimap and the line on the ground. Pure.

local RoadGraph = require(script.Parent.Parent.Traffic.RoadGraph)

export type Route = { points: { Vector3 }, along: { number }, length: number }

local Route = {}

local TURN_BACK = 160 -- studs a route that starts against your nose has to be shorter by
local WRONG_SIDE = 30 -- studs for arriving on the far side of the road

type Spot = { edge: RoadGraph.Edge, progress: number, away: number }

-- The nearest lane, and the nearest one that runs the other way (or neither, far from any road).
local function lanes(graph: RoadGraph.Graph, at: Vector3): { Spot }
	local function drivable(edge: RoadGraph.Edge): boolean
		local a, b = graph.nodes[edge.from].kind, graph.nodes[edge.to].kind
		return a ~= "bay" and b ~= "bay" and a ~= "bus" and b ~= "bus" and a ~= "garage" and b ~= "garage"
	end
	local first, progress, away = RoadGraph.nearestEdge(graph, at, drivable)
	if first == nil then
		return {}
	end
	local out: { Spot } = { { edge = first, progress = progress, away = away } }
	local other, otherProgress, otherAway = RoadGraph.nearestEdge(graph, at, function(edge)
		return edge.dir:Dot(first.dir) < -0.5 and drivable(edge)
	end)
	if other and otherAway < away + 70 then
		table.insert(out, { edge = other, progress = otherProgress, away = otherAway })
	end
	return out
end

function Route.measure(points: { Vector3 }): Route
	local along, length = { 0 }, 0
	for i = 2, #points do
		length += (points[i] - points[i - 1]).Magnitude
		along[i] = length
	end
	return { points = points, along = along, length = length }
end

-- heading: where the car points (nil on foot: either way is fine).
function Route.find(graph: RoadGraph.Graph, from: Vector3, to: Vector3, heading: Vector3?): Route?
	local starts, goals = lanes(graph, from), lanes(graph, to)
	local best: { Vector3 }?, bestCost = nil, math.huge
	for _, s in starts do
		local back = if heading and s.edge.dir:Dot(heading) < -0.2 then TURN_BACK else 0
		for j, g in goals do
			local cost = back + (if j > 1 then WRONG_SIDE else 0)
			local points = { RoadGraph.pointOnEdge(s.edge, s.progress) }
			if s.edge == g.edge and g.progress >= s.progress then
				cost += g.progress - s.progress
			else
				local edges = RoadGraph.path(graph, s.edge.to, g.edge.from, 20000)
				if edges == nil then
					continue
				end
				cost += s.edge.length - s.progress + g.progress
				table.insert(points, s.edge.b)
				for _, edge in edges do
					cost += edge.length
					table.insert(points, edge.b)
				end
			end
			table.insert(points, RoadGraph.pointOnEdge(g.edge, g.progress))
			if cost < bestCost then
				best, bestCost = points, cost
			end
		end
	end
	if best == nil then
		return nil
	end
	-- Points on top of each other would leave gaps in the ribbon.
	local clean = { best[1] }
	for i = 2, #best do
		if (best[i] - clean[#clean]).Magnitude > 2 then
			table.insert(clean, best[i])
		end
	end
	return Route.measure(clean)
end

-- Where `pos` is on the route: the leg, the point on it, studs away from it (flat), studs still to go.
-- Looks `reach` legs either side of the last leg, so a route that crosses itself does not jump.
function Route.locate(route: Route, pos: Vector3, last: number?, reach: number?): (number, Vector3, number, number)
	local points = route.points
	local from, to = 1, #points - 1
	if last then
		from = math.clamp(last - 2, 1, math.max(1, #points - 1))
		to = math.min(to, last + (reach or 6))
	end
	local leg, at, best = from, points[math.min(from, #points)], math.huge
	for i = from, to do
		local a, b = points[i], points[i + 1]
		local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local t = if d.Magnitude > 0.01
			then math.clamp((pos.X - a.X) * d.X + (pos.Z - a.Z) * d.Z, 0, d.Magnitude ^ 2) / d.Magnitude ^ 2
			else 0
		local p = a:Lerp(b, t)
		local away = Vector3.new(pos.X - p.X, 0, pos.Z - p.Z).Magnitude
		if away < best - 0.01 then
			leg, at, best = i, p, away
		end
	end
	local left = route.length - route.along[leg] - (at - points[leg]).Magnitude
	return leg, at, best, math.max(0, left)
end

-- Fewer points for a map: drops the ones that hardly bend the line (Douglas-Peucker, flat).
function Route.simplify(points: { Vector3 }, slack: number): { Vector3 }
	if #points < 3 then
		return points
	end
	local keep: { [number]: boolean } = { [1] = true, [#points] = true }
	local stack = { { 1, #points } }
	while #stack > 0 do
		local span = table.remove(stack) :: { number }
		local a, b = points[span[1]], points[span[2]]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local len = math.sqrt(dx * dx + dz * dz)
		local worst, index = slack, 0
		for i = span[1] + 1, span[2] - 1 do
			local p = points[i]
			local off = if len > 0.01
				then math.abs((p.X - a.X) * dz - (p.Z - a.Z) * dx) / len
				else math.sqrt((p.X - a.X) ^ 2 + (p.Z - a.Z) ^ 2)
			if off > worst then
				worst, index = off, i
			end
		end
		if index > 0 then
			keep[index] = true
			table.insert(stack, { span[1], index })
			table.insert(stack, { index, span[2] })
		end
	end
	local out = {}
	for i, p in points do
		if keep[i] then
			table.insert(out, p)
		end
	end
	return out
end

-- "450 ft", "1.3 mi" (a stud is 0.28 m).
function Route.distance(studs: number): string
	local feet = studs * 0.9186
	if feet < 950 then
		return `{math.max(10, math.round(feet / 10) * 10)} ft`
	end
	return string.format("%.1f mi", feet / 5280)
end

return Route
