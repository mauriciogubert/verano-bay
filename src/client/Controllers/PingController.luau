--!strict
-- Prints the server's Pong replies and sends one Ping on start.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Net)

local PingController = {}

function PingController:Start()
	Net.onClientEvent("Pong", function(text: string)
		print(`[Ping] server replied: {text}`)
	end)
	Net.fireServer("Ping", "hello")
end

return PingController
