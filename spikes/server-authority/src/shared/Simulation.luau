--!strict
-- Server Authority mode only. Initialized on BOTH server and client (as the docs require).
-- The bound function forwards driver inputs into chassis attributes, then steps every car
-- the local side is responsible for: all cars on the server, predicted cars on a client.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CarPhysics = require(script.Parent.CarPhysics)
local Config = require(script.Parent.Config)
local Registry = require(script.Parent.Registry)

local Simulation = {}

-- Client only: prediction status cached outside the simulation each frame.
local predicted: { [BasePart]: boolean } = {}

function Simulation.init()
	Registry.start()
	local isServer = RunService:IsServer()
	local localUserId = if isServer then 0 else Players.LocalPlayer.UserId

	RunService:BindToSimulation(function(dt: number)
		-- 1. Inputs -> attributes (server: every driver; client: only the local driver).
		for _, car in Registry.cars do
			if not car.npc and (isServer or car.driverUserId == localUserId) then
				local action = Registry.actions[car.driverUserId]
				if action then
					local state = action:GetState() :: Vector2
					car.chassis:SetAttribute("Throttle", state.Y)
					car.chassis:SetAttribute("Steer", state.X)
				end
			end
		end
		-- 2. Step the cars this side simulates.
		for _, car in Registry.cars do
			if isServer or predicted[car.chassis] then
				local throttle, steer
				if car.npc then
					throttle, steer = Config.npcThrottle, Config.npcSteer
				else
					throttle = (car.chassis:GetAttribute("Throttle") or 0) :: number
					steer = (car.chassis:GetAttribute("Steer") or 0) :: number
				end
				CarPhysics.step(car.chassis, throttle, steer, dt, car.params)
			end
		end
	end)

	if not isServer then
		local forced: { [BasePart]: boolean } = {}
		RunService.PostSimulation:Connect(function()
			table.clear(predicted)
			for _, car in Registry.cars do
				if car.driverUserId == localUserId and not forced[car.chassis] then
					forced[car.chassis] = true
					RunService:SetPredictionMode(car.chassis, Enum.PredictionMode.On)
				end
				predicted[car.chassis] = RunService:GetPredictionStatus(car.chassis) == Enum.PredictionStatus.Predicted
			end
		end)
	end
end

return Simulation
