--!strict
-- Purchase receipt history: no duplicates, oldest dropped past max.

local Receipts = {}

function Receipts.has(list: { string }, id: string): boolean
	return table.find(list, id) ~= nil
end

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
