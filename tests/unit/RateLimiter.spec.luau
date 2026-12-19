--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local RateLimiter = loadShared("Net/RateLimiter")

	local function spent(): any
		local l = RateLimiter.new(2, 4)
		for _ = 1, 4 do
			l:allow("a", 0)
		end
		return l
	end

	return {
		["allows up to burst at once"] = function()
			local l = RateLimiter.new(2, 4)
			for i = 1, 4 do
				expect.eq(l:allow("a", 0), true, `allow {i}`)
			end
			expect.eq(l:allow("a", 0), false, "allow 5")
		end,
		["refills at the rate"] = function()
			local l = spent()
			expect.eq(l:allow("a", 0.5), true, "first at 0.5")
			expect.eq(l:allow("a", 0.5), false, "second at 0.5")
		end,
		["never holds more than burst"] = function()
			local l = spent()
			for i = 1, 4 do
				expect.eq(l:allow("a", 100), true, `allow {i}`)
			end
			expect.eq(l:allow("a", 100), false, "allow 5")
		end,
		["keys are independent"] = function()
			local l = spent()
			expect.eq(l:allow("b", 0), true)
		end,
		["forget resets a key"] = function()
			local l = spent()
			l:forget("a")
			expect.eq(l:allow("a", 0), true)
		end,
	}
end

return makeTests()
