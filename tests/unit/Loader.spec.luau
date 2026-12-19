--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Loader = loadShared("Util/Loader")

	local function zero(): number
		return 0
	end

	local function logging(name: string, log: { string }, hasInit: boolean, hasStart: boolean): any
		local m: any = {}
		if hasInit then
			function m:Init()
				table.insert(log, name .. ".Init")
			end
		end
		if hasStart then
			function m:Start()
				table.insert(log, name .. ".Start")
			end
		end
		return m
	end

	return {
		["calls every Init before any Start, in order"] = function()
			local log = {}
			Loader.run({
				{ name = "A", module = logging("A", log, true, true) },
				{ name = "B", module = logging("B", log, true, true) },
			}, zero)
			expect.deepEq(log, { "A.Init", "B.Init", "A.Start", "B.Start" })
		end,
		["skips a missing Init or Start"] = function()
			local log = {}
			Loader.run({
				{ name = "A", module = logging("A", log, false, true) },
				{ name = "B", module = logging("B", log, true, false) },
			}, zero)
			expect.deepEq(log, { "B.Init", "A.Start" })
		end,
		["names the module when Init throws"] = function()
			expect.errors(function()
				Loader.run({
					{ name = "A", module = {} },
					{
						name = "B",
						module = {
							Init = function()
								error("nope", 0)
							end,
						},
					},
				}, zero)
			end, "B.Init failed: nope")
		end,
		["names the module when Start throws"] = function()
			expect.errors(function()
				Loader.run({
					{
						name = "A",
						module = {
							Start = function()
								error("bad", 0)
							end,
						},
					},
				}, zero)
			end, "A.Start failed: bad")
		end,
		["returns one timing per module"] = function()
			local t = -0.5
			local function clock(): number
				t += 0.5
				return t
			end
			local log = {}
			local timings = Loader.run({
				{ name = "A", module = logging("A", log, true, true) },
				{ name = "B", module = logging("B", log, true, true) },
			}, clock)
			expect.eq(#timings, 2)
			expect.deepEq(timings[1], { name = "A", initSeconds = 0.5, startSeconds = 0.5 })
		end,
	}
end

return makeTests()
