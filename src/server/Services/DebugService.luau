--!strict
-- Studio-only debug remotes. In a live server DebugAddCash has no handler, so calls are dropped.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EconomyService = require(script.Parent.EconomyService)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local DebugService = {}

function DebugService:Init()
	if not RunService:IsStudio() then
		return
	end
	Net.onServerEvent("DebugAddCash", function(player: Player)
		EconomyService:Grant(player, Economy.debugGrant, "debug")
	end)
end

return DebugService
