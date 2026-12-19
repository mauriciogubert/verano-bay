--!strict
-- Where to put a player's car: the nearest point on a road lane, facing along it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)

local RoadSpot = {}

local graph: RoadGraph.Graph? = nil

-- A CFrame on the lane (at road height) within maxDistance studs of pos, or nil.
function RoadSpot.near(pos: Vector3, maxDistance: number): CFrame?
	if graph == nil then
		graph = RoadGraph.fromTag("RoadNode")
	end
	local edge, progress, distance = RoadGraph.nearestEdge(graph :: RoadGraph.Graph, pos)
	if edge == nil or distance > maxDistance then
		return nil
	end
	local at = RoadGraph.pointOnEdge(edge, progress)
	local dir = Vector3.new(edge.dir.X, 0, edge.dir.Z)
	return CFrame.lookAt(at, at + dir)
end

return RoadSpot
