--!strict
-- Money checks shared by every grant and charge.

local Money = {}

-- A finite integer, greater than 0, at most max.
function Money.isValidAmount(amount: any, max: number): boolean
	if type(amount) ~= "number" then
		return false
	end
	if amount ~= amount or amount == math.huge or amount == -math.huge then
		return false
	end
	return math.floor(amount) == amount and amount > 0 and amount <= max
end

return Money
