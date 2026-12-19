--!strict
-- Studio tool (GAME_PROMPT 7.2): validates the road graph (and the walk graph) built
-- from the tagged node parts. The road graph must report 0 errors before traffic code
-- ships, and again after every art pass. From the Edit command bar:
--   require(game.ServerStorage.Tools.ValidateRoadGraph).run()
-- The checks themselves live in Shared.Traffic.RoadGraph.validate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)

local ValidateRoadGraph = {}

local MAX_PRINTED = 20

local function report(label: string, graph: RoadGraph.Graph, errors: { string })
	print(`[ValidateRoadGraph] {label}: {#graph.ids} nodes, {#graph.edges} links, {#errors} errors`)
	for i = 1, math.min(#errors, MAX_PRINTED) do
		warn(`[ValidateRoadGraph] {label}: {errors[i]}`)
	end
	if #errors > MAX_PRINTED then
		warn(`[ValidateRoadGraph] {label}: ... and {#errors - MAX_PRINTED} more`)
	end
end

function ValidateRoadGraph.run(): { road: number, walk: number }
	local road = RoadGraph.fromTag("RoadNode")
	local roadErrors = RoadGraph.validate(road)
	report("RoadNode", road, roadErrors)

	local walk = RoadGraph.fromTag("WalkNode")
	local walkErrors = RoadGraph.validate(walk, { twoWay = true })
	report("WalkNode", walk, walkErrors)
	return { road = #roadErrors, walk = #walkErrors }
end

return ValidateRoadGraph
