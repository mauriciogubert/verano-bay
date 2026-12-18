--!strict
-- Sends Ping("hello") on start and prints the server's reply.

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
