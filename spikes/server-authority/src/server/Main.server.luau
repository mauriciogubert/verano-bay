--!strict
-- Spike server: builds cars, seats each player in their own car, runs the chosen mode, logs server Hz.
-- Mode is read at runtime from Workspace.AuthorityMode (Server = Server Authority; Automatic = classic).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarPhysics = require(ReplicatedStorage.Spike.CarPhysics)
local Config = require(ReplicatedStorage.Spike.Config)
local Registry = require(ReplicatedStorage.Spike.Registry)
local Simulation = require(ReplicatedStorage.Spike.Simulation)

local serverAuthority = workspace.AuthorityMode == Enum.AuthorityMode.Server
print(`[Spike] mode={if serverAuthority then "ServerAuthority" else "Classic"}`)

local folder = Instance.new("Folder")
folder.Name = "SpikeCars"
folder.Parent = workspace

local function visual(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance, chassis: BasePart)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = parent
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = part
	weld.Parent = part
	return part
end

local function buildCar(name: string, cframe: CFrame, npc: boolean, driver: Player?): (Model, Seat?)
	local half = Config.chassisSize / 2
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("Npc", npc)
	model:SetAttribute("DriverUserId", if driver then driver.UserId else 0)

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = Config.chassisSize
	chassis.CFrame = cframe
	chassis.Transparency = 1
	-- Default plastic density; low friction so a bottomed-out chassis slides instead of sticking.
	chassis.CustomPhysicalProperties = PhysicalProperties.new(Config.density, 0.1, 0, 1, 1)
	chassis.Parent = model
	model.PrimaryPart = chassis

	local color = if npc then Color3.fromRGB(90, 140, 220) else Color3.fromRGB(230, 70, 60)
	visual("Body", Vector3.new(half.X * 2, half.Y * 1.2, half.Z * 2), cframe, color, model, chassis)
	for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		local offset = Vector3.new(
			corner.X * (half.X - Config.wheelInset.X),
			-half.Y - (Config.restLength - 1.03), -- wheel centre at static sag (1.03 studs)
			corner.Z * (half.Z - Config.wheelInset.Z)
		)
		visual(
			"Wheel",
			Vector3.new(1.2, Config.wheelRadius * 2, Config.wheelRadius * 2),
			cframe * CFrame.new(offset),
			Color3.fromRGB(25, 25, 25),
			model,
			chassis
		)
	end

	local seat: Seat? = nil
	if not npc then
		local s = Instance.new("Seat")
		s.Name = "DriverSeat"
		s.Size = Vector3.new(2, 1, 2)
		s.CFrame = cframe * CFrame.new(-1.5, half.Y * 0.6 + 0.5, -1)
		s.Massless = true
		s.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = chassis
		weld.Part1 = s
		weld.Parent = s
		seat = s
	end

	model.Parent = folder
	if not serverAuthority then
		chassis:SetNetworkOwner(nil) -- server-owned until a driver sits down
	end
	return model, seat
end

-- Drive input: one Direction2D action bound to WASD (W/S = Y throttle, A/D = X steer).
local function giveInput(player: Player)
	local context = Instance.new("InputContext")
	context.Name = "SpikeInput"
	local action = Instance.new("InputAction")
	action.Name = "Drive"
	action.Type = Enum.InputActionType.Direction2D
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.Up = Enum.KeyCode.W
	binding.Down = Enum.KeyCode.S
	binding.Left = Enum.KeyCode.A
	binding.Right = Enum.KeyCode.D
	binding.Parent = action
	context.Parent = player
end

local playerCars: { [Player]: Model } = {}
local nextSlot = 0

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	character:WaitForChild("HumanoidRootPart")
	if playerCars[player] then
		playerCars[player]:Destroy()
	end
	nextSlot += 1
	local spawnAt = CFrame.new((nextSlot % 6) * 25 - 62, 8, 450)
	local model, seat = buildCar(`Car_{player.Name}`, spawnAt, false, player)
	playerCars[player] = model
	local chassis = model.PrimaryPart :: BasePart
	if seat then
		if not serverAuthority then
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				local occupant = seat.Occupant
				local owner = if occupant then Players:GetPlayerFromCharacter(occupant.Parent :: Model) else nil
				chassis:SetNetworkOwner(owner)
			end)
		end
		task.wait(0.5)
		seat:Sit(humanoid)
	end
end

local function onPlayer(player: Player)
	giveInput(player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	if playerCars[player] then
		playerCars[player]:Destroy()
		playerCars[player] = nil
	end
end)

-- 20 server-driven cars in a grid, driving circles at constant throttle and steer.
for i = 0, Config.npcCount - 1 do
	local col = i % Config.npcColumns
	local row = i // Config.npcColumns
	local x = (col - (Config.npcColumns - 1) / 2) * Config.npcSpacing
	local z = (row - 1.5) * Config.npcSpacing
	buildCar(`Npc_{i + 1}`, CFrame.new(x, 8, z), true, nil)
end

if serverAuthority then
	Simulation.init()
else
	Registry.start()
	RunService.PreSimulation:Connect(function(dt: number)
		for _, car in Registry.cars do
			if car.npc then
				CarPhysics.step(car.chassis, Config.npcThrottle, Config.npcSteer, dt, car.params)
			end
		end
	end)
end

-- Server frame rate: median Heartbeat Hz over each 60 s window.
local samples: { number } = {}
local windowStart = os.clock()
RunService.Heartbeat:Connect(function(dt: number)
	table.insert(samples, dt)
	if os.clock() - windowStart >= Config.serverHzWindowSeconds then
		table.sort(samples)
		local median = samples[math.max(1, #samples // 2)]
		print(`[Spike] server median Hz={math.round(10 / median) / 10}`)
		table.clear(samples)
		windowStart = os.clock()
	end
end)
