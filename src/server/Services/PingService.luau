--!strict
-- Replies to Ping(text) with Pong(text). Proves the Net round trip end to end.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Net)

local PingService = {}

function PingService:Init()
	Net.onServerEvent("Ping", function(player: Player, text: string)
		Net.fireClient("Pong", player, text)
	end)
end

return PingService
