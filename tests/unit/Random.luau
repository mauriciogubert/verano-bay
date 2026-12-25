--!nonstrict
-- Lune has no Random datatype: a seeded Park-Miller generator with the methods the shared modules and specs use.
-- The numbers differ from Roblox's for the same seed, so specs must not pin exact rolls.

local Random = {}

function Random.new(seed: number)
	local state = math.floor(math.abs(seed)) % 2147483646 + 1
	for _ = 1, 4 do
		state = (state * 16807) % 2147483647 -- small seeds start out close together
	end
	local self = {}
	function self.NextNumber(_self, low: number?, high: number?): number
		state = (state * 16807) % 2147483647
		local a, b = low or 0, high or 1
		return a + (b - a) * (state / 2147483647)
	end
	function self.NextInteger(_self, low: number, high: number): number
		return math.min(high, low + math.floor(self:NextNumber() * (high - low + 1)))
	end
	function self.Shuffle(_self, list)
		for i = #list, 2, -1 do
			local j = self:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
	end
	return self
end

return Random
