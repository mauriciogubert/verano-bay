--!strict
-- Explosions the server tells of (cars, helicopters, tank shells): the picture, the sound, and this client's own crowd.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Explosion = require(ReplicatedStorage.Shared.Fx.Explosion)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local AmbientCrowd = require(script.Parent.AmbientCrowdController)

local BlastController = {}

function BlastController:Start()
	Net.onClientEvent("BlastFx", function(pos: any, radius: any, mine: any)
		if typeof(pos) ~= "Vector3" or type(radius) ~= "number" then
			return
		end
		Explosion.play(pos, radius)
		AmbientCrowd:Blast(pos, radius, mine ~= true)
	end)
end

return BlastController
