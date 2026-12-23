--!strict
-- The server's ShopOpen, handed to whichever window is for that counter. (Net takes one handler per remote.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net.Net)

local Counters = {}
local windows: { [string]: () -> () } = {}

function Counters.on(kind: string, open: () -> ())
	windows[kind] = open
end

Net.onClientEvent("ShopOpen", function(kind: any)
	local open = windows[kind]
	if open then
		open()
	end
end)

return Counters
