--!strict
-- Studio-only debug tools. On a live server DebugAddCash and DebugGunshot have no
-- handler, so Net rate-limits and schema-checks them, then drops them.
--
-- ServerStorage.DebugCall (Studio only) is a BindableFunction for tests run through
-- Studio's MCP: execute_luau loads its own copies of modules, so it can't reach the
-- running services directly. Invoke(serviceName, methodName, ...) calls
-- service:method(...) on the live service and returns its results.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local EconomyService = require(script.Parent.EconomyService)

local DebugService = {}

function DebugService:Init()
	if not RunService:IsStudio() then
		return
	end
	Net.onServerEvent("DebugAddCash", function(player: Player)
		EconomyService:Grant(player, Economy.debugGrant, "debug")
	end)

	local services = script.Parent :: Instance
	local function service(name: string): any?
		local module = services:FindFirstChild(name)
		return if module and module:IsA("ModuleScript") then (require :: any)(module) else nil
	end

	Net.onServerEvent("DebugGunshot", function(player: Player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil then
			return
		end
		print(`[Debug] gunshot at {player.Name}`)
		for _, name in { "TrafficService", "PedestrianService" } do
			local svc = service(name)
			if svc and svc.Gunshot then
				svc:Gunshot(root.Position, player)
			end
		end
	end)

	Net.onServerEvent("DebugSetHeat", function(player: Player, level: number)
		local heat = service("HeatService")
		if heat then
			heat:SetHeat(player, level)
			print(`[Debug] {player.Name} Heat set to {level}`)
		end
	end)

	local old = ServerStorage:FindFirstChild("DebugCall")
	if old then
		old:Destroy()
	end
	local call = Instance.new("BindableFunction")
	call.Name = "DebugCall"
	call.OnInvoke = function(serviceName: string, methodName: string, ...: any): ...any
		local svc = service(serviceName)
		assert(svc, `[Debug] no service {serviceName}`)
		local method = svc[methodName]
		assert(type(method) == "function", `[Debug] no method {serviceName}:{methodName}`)
		return method(svc, ...)
	end
	call.Parent = ServerStorage
end

return DebugService
