--!strict
-- Idempotent purchase receipts: the PurchaseIds already granted, oldest first.

local Receipts = {}

function Receipts.has(list: { string }, id: string): boolean
	return table.find(list, id) ~= nil
end

-- Adds id once; drops the oldest entries past max.
function Receipts.add(list: { string }, id: string, max: number)
	if Receipts.has(list, id) then
		return
	end
	table.insert(list, id)
	while #list > max do
		table.remove(list, 1)
	end
end

return Receipts
