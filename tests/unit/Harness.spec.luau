--!strict
local expect = require("./expect")

return {
	["eq passes on equal values"] = function()
		expect.eq(1 + 1, 2)
	end,
	["eq fails with expected/got message"] = function()
		expect.errors(function()
			expect.eq(1, 2)
		end, "expected 2, got 1")
	end,
	["deepEq compares nested tables"] = function()
		expect.deepEq({ a = { 1, 2 }, b = "x" }, { a = { 1, 2 }, b = "x" })
	end,
	["deepEq fails on a missing key"] = function()
		expect.errors(function()
			expect.deepEq({ a = 1 }, { a = 1, b = 2 })
		end)
	end,
	["errors fails when fn does not throw"] = function()
		expect.errors(function()
			expect.errors(function() end)
		end, "expected an error")
	end,
}
