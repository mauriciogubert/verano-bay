--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local function makeTests(): { [string]: () -> () }
	local RoadGraph = loadShared("Traffic/RoadGraph")

	-- A one-way square loop, 100 studs a side, with intersections at the corners.
	local function square(): { any }
		return {
			{ id = 1, pos = Vector3.new(0, 0, 0), links = { 2 }, intersection = "A" },
			{ id = 2, pos = Vector3.new(100, 0, 0), links = { 3 }, intersection = "B" },
			{ id = 3, pos = Vector3.new(100, 0, 100), links = { 4 }, intersection = "C" },
			{ id = 4, pos = Vector3.new(0, 0, 100), links = { 1 }, intersection = "D" },
		}
	end

	local function hasError(errors: { string }, fragment: string): boolean
		for _, e in errors do
			if string.find(e, fragment, 1, true) then
				return true
			end
		end
		return false
	end

	local tests: { [string]: () -> () } = {}

	tests["path finds the shortest route"] = function()
		-- 1 -> 2 -> 3 (40 long) or 1 -> 4 -> 3 (the long way round)
		local g = RoadGraph.fromRecords({
			{ id = 1, pos = Vector3.new(0, 0, 0), links = { 2, 4 } },
			{ id = 2, pos = Vector3.new(20, 0, 0), links = { 3 } },
			{ id = 3, pos = Vector3.new(40, 0, 0), links = { 1 } },
			{ id = 4, pos = Vector3.new(0, 0, 30), links = { 3 } },
		})
		local route = RoadGraph.path(g, 1, 3) :: { any }
		expect.eq(#route, 2)
		expect.eq(route[1].to, 2)
		expect.eq(route[2].to, 3)
		expect.eq(#(RoadGraph.path(g, 3, 3) :: { any }), 0)
	end

	tests["path returns nil when unreachable"] = function()
		local g = RoadGraph.fromRecords({
			{ id = 1, pos = Vector3.new(0, 0, 0), links = { 2 } },
			{ id = 2, pos = Vector3.new(20, 0, 0), links = {} },
			{ id = 3, pos = Vector3.new(40, 0, 0), links = { 1 } },
		})
		expect.eq(RoadGraph.path(g, 1, 3), nil)
		expect.eq(RoadGraph.path(g, 1, 99), nil)
	end

	tests["a valid loop has 0 errors and ordered edges"] = function()
		local graph = RoadGraph.fromRecords(square())
		expect.eq(#RoadGraph.validate(graph), 0, "errors")
		expect.eq(#graph.edges, 4, "edges")
		for i, edge in graph.edges do
			expect.eq(edge.index, i, "index")
			expect.eq(edge.from, i, "ordered by from-node id")
		end
		expect.eq(graph.edges[1].length, 100, "length")
	end

	tests["edge order does not depend on input order"] = function()
		local records = square()
		local reversed = { records[4], records[3], records[2], records[1] }
		local a, b = RoadGraph.fromRecords(records), RoadGraph.fromRecords(reversed)
		for i = 1, 4 do
			expect.eq(a.edges[i].from, b.edges[i].from, "from")
			expect.eq(a.edges[i].to, b.edges[i].to, "to")
		end
	end

	tests["catches a dangling link and a duplicate id"] = function()
		local records = square()
		table.insert(records[1].links, 99)
		table.insert(records, { id = 2, pos = Vector3.new(5, 0, 5), links = {} })
		local errors = RoadGraph.validate(RoadGraph.fromRecords(records))
		expect.truthy(hasError(errors, "links to missing node 99"), "dangling")
		expect.truthy(hasError(errors, "duplicate node id 2"), "duplicate")
	end

	tests["catches a dead end and an unreachable node"] = function()
		local records = square()
		table.insert(records, { id = 5, pos = Vector3.new(50, 0, -50), links = {} }) -- nothing links here
		table.insert(records[2].links, 6)
		table.insert(records, { id = 6, pos = Vector3.new(150, 0, 0), links = {}, intersection = "E" }) -- reachable, no way out
		local errors = RoadGraph.validate(RoadGraph.fromRecords(records))
		expect.truthy(hasError(errors, "node 5 is a dead end"), "dead end 5")
		expect.truthy(hasError(errors, "node 5 is unreachable"), "unreachable 5")
		expect.truthy(hasError(errors, "node 6 cannot get back"), "one-way trap 6")
	end

	tests["catches a sharp turn away from an intersection, allows it at one"] = function()
		local records = square()
		records[2].intersection = "" -- a 90 deg corner is fine
		expect.eq(#RoadGraph.validate(RoadGraph.fromRecords(records)), 0, "90 deg is allowed")
		-- Make node 2 a hairpin: 1 -> 2 -> 3 where 3 sits back near 1 (about 170 deg).
		records[3].pos = Vector3.new(0, 0, 18)
		records[4].pos = Vector3.new(-50, 0, 50)
		local errors = RoadGraph.validate(RoadGraph.fromRecords(records))
		expect.truthy(hasError(errors, "sharp turn"), "hairpin flagged")
		records[2].intersection = "B"
		expect.falsy(
			hasError(RoadGraph.validate(RoadGraph.fromRecords(records)), "sharp turn"),
			"allowed at an intersection"
		)
	end

	tests["catches nodes linked too close together"] = function()
		local records = square()
		records[2].pos = Vector3.new(3, 0, 0)
		local errors = RoadGraph.validate(RoadGraph.fromRecords(records))
		expect.truthy(hasError(errors, "too short"), "short link")
	end

	tests["two-way walk links are not U-turns"] = function()
		local records = {
			{ id = 1, pos = Vector3.new(0, 0, 0), links = { 2 } },
			{ id = 2, pos = Vector3.new(50, 0, 0), links = { 1, 3 } },
			{ id = 3, pos = Vector3.new(100, 0, 0), links = { 2 } },
		}
		local graph = RoadGraph.fromRecords(records)
		expect.truthy(hasError(RoadGraph.validate(graph), "sharp turn"), "one-way reading flags it")
		expect.eq(#RoadGraph.validate(graph, { twoWay = true }), 0, "two-way reading is clean")
	end

	tests["points along an edge and the nearest edge"] = function()
		local graph = RoadGraph.fromRecords(square())
		local edge = graph.edgeBetween[1][2]
		expect.eq(RoadGraph.pointOnEdge(edge, 25), Vector3.new(25, 0, 0), "point")
		expect.eq(RoadGraph.pointOnEdge(edge, 500), Vector3.new(100, 0, 0), "clamped")
		local nearest, progress, dist = RoadGraph.nearestEdge(graph, Vector3.new(40, 5, 3))
		expect.eq(nearest, edge, "nearest edge")
		expect.eq(progress, 40, "progress")
		expect.eq(dist, 3, "horizontal distance")
	end

	tests["parses link lists"] = function()
		expect.deepEq(RoadGraph.parseLinks("3,7, 12"), { 3, 7, 12 })
		expect.deepEq(RoadGraph.parseLinks(""), {})
		expect.deepEq(RoadGraph.parseLinks(nil), {})
	end

	return tests
end

return makeTests()
