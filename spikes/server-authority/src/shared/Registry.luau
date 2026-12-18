--!strict
-- Keeps Lua-side lists of cars and drive inputs, updated by events OUTSIDE the simulation,
-- so simulation code never has to query the instance tree.

local Players = game:GetService("Players")

export type Car = {
	model: Model,
	chassis: BasePart,
	npc: boolean,
	driverUserId: number,
	params: RaycastParams,
}

local Registry = {}
Registry.cars = {} :: { Car }
Registry.actions = {} :: { [number]: InputAction } -- UserId -> Drive action

local started = false

local function addCar(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local chassis = model:WaitForChild("Chassis", 10)
	if chassis == nil or not chassis:IsA("BasePart") then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	table.insert(Registry.cars, {
		model = model,
		chassis = chassis,
		npc = model:GetAttribute("Npc") == true,
		driverUserId = (model:GetAttribute("DriverUserId") or 0) :: number,
		params = params,
	})
end

local function removeCar(model: Instance)
	for i, car in Registry.cars do
		if car.model == model then
			table.remove(Registry.cars, i)
			return
		end
	end
end

local function watchPlayer(player: Player)
	task.spawn(function()
		local context = player:WaitForChild("SpikeInput", 30)
		local action = context and context:WaitForChild("Drive", 10)
		if action and action:IsA("InputAction") then
			Registry.actions[player.UserId] = action
		end
	end)
end

function Registry.start()
	if started then
		return
	end
	started = true
	local folder = workspace:WaitForChild("SpikeCars")
	folder.ChildAdded:Connect(function(child)
		task.spawn(addCar, child)
	end)
	folder.ChildRemoved:Connect(removeCar)
	for _, child in folder:GetChildren() do
		task.spawn(addCar, child)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		Registry.actions[player.UserId] = nil
	end)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

return Registry
