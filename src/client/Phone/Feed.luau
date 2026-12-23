--!strict
-- What the server tells the phone (remote PhoneSync), handed to whoever asked for that kind.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net.Net)

local Feed = {}
local ears: { [string]: { (any) -> () } } = {}

function Feed.on(kind: string, fn: (any) -> ())
	ears[kind] = ears[kind] or {}
	table.insert(ears[kind], fn)
end

Net.onClientEvent("PhoneSync", function(kind: any, payload: any)
	for _, fn in ears[kind] or {} do
		task.spawn(fn, payload)
	end
end)

return Feed
