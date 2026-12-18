--!strict
-- Spike client: runs the chosen mode for the local car, counts snaps, shows speed.
-- Snap = a frame where the car moves more than speed x dt + 4 studs.
-- maxJump = the largest movement beyond speed x dt seen in the window (the part speed can't explain).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CarPhysics = require(ReplicatedStorage.Spike.CarPhysics)
local Config = require(ReplicatedStorage.Spike.Config)
local Registry = require(ReplicatedStorage.Spike.Registry)
local Simulation = require(ReplicatedStorage.Spike.Simulation)

local player = Players.LocalPlayer
local serverAuthority = workspace.AuthorityMode == Enum.AuthorityMode.Server

local function myCar(): Registry.Car?
	for _, car in Registry.cars do
		if car.driverUserId == player.UserId then
			return car
		end
	end
	return nil
end

if serverAuthority then
	Simulation.init()
else
	Registry.start()
	-- Classic: the driver's client steps its own (client-owned) car.
	RunService.PreSimulation:Connect(function(dt: number)
		local car = myCar()
		local action = Registry.actions[player.UserId]
		if car and action then
			local state = action:GetState() :: Vector2
			CarPhysics.step(car.chassis, state.Y, state.X, dt, car.params)
		end
	end)
end

-- Speed readout so the head-on test can be driven at ~60 studs/s.
local gui = Instance.new("ScreenGui")
gui.Name = "SpikeHud"
gui.ResetOnSpawn = false
local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(260, 36)
label.Position = UDim2.new(0.5, -130, 0, 8)
label.TextScaled = true
label.BackgroundTransparency = 0.4
label.Text = "speed 0"
label.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local snaps, maxJump = 0, 0
local lastPos: Vector3? = nil
local windowStart = os.clock()

local function report()
	print(`[Spike] snaps={snaps} maxJump={math.round(maxJump * 100) / 100}`)
	snaps, maxJump = 0, 0
	windowStart = os.clock()
end

RunService.RenderStepped:Connect(function(dt: number)
	local car = myCar()
	if car == nil then
		lastPos = nil
		return
	end
	local pos = car.chassis.Position
	local speed = car.chassis.AssemblyLinearVelocity.Magnitude
	label.Text = `speed {math.round(speed)}  snaps {snaps}  maxJump {math.round(maxJump * 10) / 10}`
	if lastPos then
		local moved = (pos - lastPos).Magnitude
		local unexplained = moved - speed * dt
		if unexplained > maxJump then
			maxJump = unexplained
		end
		if moved > speed * dt + Config.snapSlackStuds then
			snaps += 1
		end
	end
	lastPos = pos
	if os.clock() - windowStart >= Config.logIntervalSeconds then
		report()
	end
end)

-- P prints the current window early (handy right after the head-on hit).
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.P then
		report()
	end
end)
