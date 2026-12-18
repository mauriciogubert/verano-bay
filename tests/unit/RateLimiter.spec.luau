--!strict
local expect = require("./expect")
local RateLimiter = require("../../src/shared/Net/RateLimiter")

local function spent(key: string, now: number)
	local limiter = RateLimiter.new(2, 4)
	for _ = 1, 4 do
		limiter:allow(key, now)
	end
	return limiter
end

return {
	["allows up to burst at once"] = function()
		local limiter = RateLimiter.new(2, 4)
		for i = 1, 4 do
			expect.eq(limiter:allow("a", 0), true, `allow #{i}`)
		end
		expect.eq(limiter:allow("a", 0), false, "allow #5")
	end,
	["refills at the rate"] = function()
		local limiter = spent("a", 0)
		expect.eq(limiter:allow("a", 0.5), true, "first after 0.5s")
		expect.eq(limiter:allow("a", 0.5), false, "second after 0.5s")
	end,
	["never holds more than burst"] = function()
		local limiter = spent("a", 0)
		for i = 1, 4 do
			expect.eq(limiter:allow("a", 100), true, `allow #{i} at t=100`)
		end
		expect.eq(limiter:allow("a", 100), false, "allow #5 at t=100")
	end,
	["keys are independent"] = function()
		local limiter = spent("a", 0)
		expect.eq(limiter:allow("b", 0), true)
	end,
	["forget resets a key"] = function()
		local limiter = spent("a", 0)
		expect.eq(limiter:allow("a", 0), false, "spent before forget")
		limiter:forget("a")
		expect.eq(limiter:allow("a", 0), true, "after forget")
	end,
}
