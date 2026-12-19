--!strict
-- Money checks.

local Money = {}

-- A finite integer, > 0, <= max.
function Money.isValidAmount(amount: any, max: number): boolean
	if type(amount) ~= "number" then
		return false
	end
	if amount ~= amount or amount == math.huge or amount == -math.huge then
		return false
	end
	return amount % 1 == 0 and amount > 0 and amount <= max
end

return Money
