--!strict
-- CarLockController: L locks and unlocks your car (and opens a car whose key you copied), and E gets a passenger out
-- again. The driver's keys are VehicleController's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Engines = require(ReplicatedStorage.Shared.Config.Sounds.Engines)
local Caption = require(ReplicatedStorage.Shared.Util.Caption)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local CarLockController = {}

local player = Players.LocalPlayer
local riding: InputContext

local function key(context: InputContext, name: string, keys: { Enum.KeyCode }, pressed: () -> ())
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, code in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
	end
	action.Pressed:Connect(pressed)
	action.Parent = context
end

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 20) :: Humanoid?
	if humanoid == nil then
		return
	end
	local function check()
		local seat = humanoid.SeatPart
		local passenger = seat ~= nil and string.sub(seat.Name, 1, 5) == "Seat_"
		if riding.Enabled ~= passenger then
			riding.Enabled = passenger
			-- A jump would put them out through the roof.
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not passenger)
			if passenger then
				Caption.say("E - Get out", 4)
			end
		end
	end
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(check)
	check()
end

function CarLockController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "CarKeys"
	local always = Instance.new("InputContext")
	always.Name = "CarKeysAlways"
	always.Priority = 900
	key(always, "Lock", { Enum.KeyCode.L }, function()
		if not Modal.any("Phone") then
			Sfx.flat(Engines.fob)
			Net.fireServer("ToggleLock")
		end
	end)
	always.Parent = folder
	riding = Instance.new("InputContext")
	riding.Name = "Riding"
	riding.Priority = 2100
	riding.Enabled = false
	riding.Sink = true
	key(riding, "GetOut", { Enum.KeyCode.E, Enum.KeyCode.ButtonY }, function()
		Net.fireServer("ExitVehicle")
	end)
	riding.Parent = folder
	folder.Parent = player:WaitForChild("PlayerScripts")
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
end

return CarLockController
