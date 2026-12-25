--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local function makeTests(): { [string]: () -> () }
	local RoadGraph = loadShared("Traffic/RoadGraph")
	local Route = loadShared("Logic/Route")

	-- A two-way street along x: lanes at z = 0 (east) and z = 10 (west), joined at both ends.
	local function street(): any
		return RoadGraph.fromRecords({
			{ id = 1, pos = Vector3.new(0, 0, 0), links = { 2 } },
			{ id = 2, pos = Vector3.new(500, 0, 0), links = { 3 } },
			{ id = 3, pos = Vector3.new(1000, 0, 0), links = { 4 } },
			{ id = 4, pos = Vector3.new(1000, 0, 10), links = { 5 } },
			{ id = 5, pos = Vector3.new(500, 0, 10), links = { 6 } },
			{ id = 6, pos = Vector3.new(0, 0, 10), links = { 1 } },
		})
	end
	local tests: { [string]: () -> () } = {}

	tests["route goes straight along one lane"] = function()
		local r = Route.find(street(), Vector3.new(100, 0, -5), Vector3.new(400, 0, -20))
		expect.truthy(r)
		expect.eq(math.abs(r.length - 300) < 1, true)
	end
	tests["on foot the shorter way wins, whichever lane is nearer"] = function()
		local r = Route.find(street(), Vector3.new(400, 0, -5), Vector3.new(100, 0, -5))
		expect.eq(math.abs(r.length - 300) < 1, true)
	end
	tests["a car facing away only turns back when it pays"] = function()
		local east = Vector3.new(1, 0, 0)
		local r = Route.find(street(), Vector3.new(980, 0, 0), Vector3.new(900, 0, 12), east)
		expect.eq(r.points[2].X, 1000)
	end
	tests["locate finds the leg and what is left"] = function()
		local r = Route.measure({ Vector3.new(0, 0, 0), Vector3.new(100, 0, 0), Vector3.new(100, 0, 100) })
		local leg, at, off, left = Route.locate(r, Vector3.new(105, 0, 40))
		expect.eq(leg, 2)
		expect.eq(at.Z, 40)
		expect.eq(math.abs(off - 5) < 0.01, true)
		expect.eq(math.abs(left - 60) < 0.01, true)
	end
	tests["simplify keeps corners and drops the rest"] = function()
		local line = {}
		for i = 0, 10 do
			table.insert(line, Vector3.new(i * 10, 0, 0))
		end
		for i = 1, 10 do
			table.insert(line, Vector3.new(100, 0, i * 10))
		end
		expect.eq(#Route.simplify(line, 2), 3)
	end
	tests["distances read as feet, then miles"] = function()
		expect.eq(Route.distance(100), "90 ft")
		expect.eq(Route.distance(6000), "1.0 mi")
	end
	return tests
end

return makeTests()
