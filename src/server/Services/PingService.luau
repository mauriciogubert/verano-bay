--!strict
-- Replies to Ping(text) with Pong(text) to the same player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Net)

local PingService = {}

function PingService:Init()
	Net.onServerEvent("Ping", function(player: Player, text: string)
		Net.fireClient("Pong", player, text)
	end)
end

return PingService
