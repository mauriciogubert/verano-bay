--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Receipts = loadShared("Logic/Receipts")

	return {
		["empty list has nothing"] = function()
			expect.eq(Receipts.has({}, "x"), false)
		end,
		["add then has"] = function()
			local l = {}
			Receipts.add(l, "p1", 50)
			expect.eq(Receipts.has(l, "p1"), true)
		end,
		["no duplicates"] = function()
			local l = {}
			Receipts.add(l, "p1", 50)
			Receipts.add(l, "p1", 50)
			expect.eq(#l, 1)
		end,
		["drops the oldest past max"] = function()
			local l = {}
			for i = 1, 51 do
				Receipts.add(l, tostring(i), 50)
			end
			expect.eq(#l, 50, "length")
			expect.eq(Receipts.has(l, "1"), false, "has 1")
			expect.eq(Receipts.has(l, "51"), true, "has 51")
		end,
	}
end

return makeTests()
