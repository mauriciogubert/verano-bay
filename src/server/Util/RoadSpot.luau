--!strict
-- Where to put a player's car: the nearest point on a road lane, facing along it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)

local RoadSpot = {}

local graph: RoadGraph.Graph? = nil

local LANE = { lane = true, entry = true, stop = true }

-- Not in a bay, a garage or the middle of a junction.
local function onLane(e: RoadGraph.Edge): boolean
	local g = graph :: RoadGraph.Graph
	return LANE[g.nodes[e.from].kind] == true and LANE[g.nodes[e.to].kind] == true
end

-- A CFrame on the lane (at road height) within maxDistance studs of pos, or nil.
function RoadSpot.near(pos: Vector3, maxDistance: number): CFrame?
	if graph == nil then
		graph = RoadGraph.fromTag("RoadNode")
	end
	local edge, progress, distance = RoadGraph.nearestEdge(graph :: RoadGraph.Graph, pos, onLane)
	if edge == nil or distance > maxDistance then
		return nil
	end
	local at = RoadGraph.pointOnEdge(edge, progress)
	local dir = Vector3.new(edge.dir.X, 0, edge.dir.Z)
	return CFrame.lookAt(at, at + dir)
end

return RoadSpot
