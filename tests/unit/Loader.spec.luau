--!strict
local expect = require("./expect")
local Loader = require("../../src/shared/Util/Loader")

local function zeroClock(): number
	return 0
end

local function logging(name: string, log: { string })
	return {
		Init = function(_self)
			table.insert(log, `{name}.Init`)
		end,
		Start = function(_self)
			table.insert(log, `{name}.Start`)
		end,
	}
end

return {
	["calls every Init before any Start, in order"] = function()
		local log = {}
		Loader.run({
			{ name = "A", module = logging("A", log) },
			{ name = "B", module = logging("B", log) },
		}, zeroClock)
		expect.deepEq(log, { "A.Init", "B.Init", "A.Start", "B.Start" })
	end,
	["skips a missing Init or Start"] = function()
		local log = {}
		Loader.run({
			{
				name = "A",
				module = {
					Start = function(_self)
						table.insert(log, "A.Start")
					end,
				},
			},
			{
				name = "B",
				module = {
					Init = function(_self)
						table.insert(log, "B.Init")
					end,
				},
			},
		}, zeroClock)
		expect.deepEq(log, { "B.Init", "A.Start" })
	end,
	["names the module when Init throws"] = function()
		expect.errors(function()
			Loader.run({
				{ name = "A", module = {} },
				{
					name = "B",
					module = {
						Init = function(_self)
							error("nope", 0)
						end,
					},
				},
			}, zeroClock)
		end, "B.Init failed: nope")
	end,
	["names the module when Start throws"] = function()
		expect.errors(function()
			Loader.run({
				{
					name = "A",
					module = {
						Start = function(_self)
							error("bad", 0)
						end,
					},
				},
			}, zeroClock)
		end, "A.Start failed: bad")
	end,
	["returns one timing per module"] = function()
		local t = -0.5
		local function stepClock(): number
			t += 0.5
			return t
		end
		local log = {}
		local timings = Loader.run({
			{ name = "A", module = logging("A", log) },
			{ name = "B", module = logging("B", log) },
		}, stepClock)
		expect.eq(#timings, 2, "count")
		expect.deepEq(timings[1], { name = "A", initSeconds = 0.5, startSeconds = 0.5 })
		expect.deepEq(timings[2], { name = "B", initSeconds = 0.5, startSeconds = 0.5 })
	end,
}
