--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Money = loadShared("Logic/Money")

	return {
		["valid amounts"] = function()
			expect.eq(Money.isValidAmount(100, 1e7), true)
		end,
		["invalid amounts"] = function()
			local bad: { any } = { 0, -5, 1.5, 0 / 0, math.huge, "100", 10000001 }
			for _, v in bad do
				expect.eq(Money.isValidAmount(v, 10000000), false, tostring(v))
			end
		end,
	}
end

return makeTests()
