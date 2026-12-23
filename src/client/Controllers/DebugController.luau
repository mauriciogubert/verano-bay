--!strict
-- Studio-only debug panel: shows the server's Cash attribute and a button that
-- fires DebugAddCash, plus a fake gunshot (G key or button) for testing traffic and
-- pedestrian reactions, and Heat buttons 0-5 (DebugSetHeat) for testing the police.
-- Hidden until the ` key (it covers the map).
-- Built in task.spawn because it waits for PlayerGui.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local DebugController = {}

local function buildPanel()
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "DebugPanel"
	gui.ResetOnSpawn = false

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 12, 0.5, 0)
	frame.Size = UDim2.fromOffset(180, 142)
	frame.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	frame.BackgroundTransparency = 0.2
	frame.Visible = false
	frame.Parent = gui

	local label = Instance.new("TextLabel")
	label.Name = "Cash"
	label.Position = UDim2.fromOffset(8, 6)
	label.Size = UDim2.new(1, -16, 0, 28)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = frame

	local button = Instance.new("TextButton")
	button.Name = "AddCash"
	button.Position = UDim2.fromOffset(8, 40)
	button.Size = UDim2.new(1, -16, 0, 28)
	button.BackgroundColor3 = Color3.fromRGB(46, 160, 67)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = `+${Economy.debugGrant}`
	button.Parent = frame

	local function refresh()
		local cash = player:GetAttribute("Cash")
		label.Text = if cash ~= nil then `Cash: ${cash}` else "Cash: $..."
	end
	player:GetAttributeChangedSignal("Cash"):Connect(refresh)
	refresh()

	button.Activated:Connect(function()
		Net.fireServer("DebugAddCash")
	end)

	local shot = Instance.new("TextButton")
	shot.Name = "Gunshot"
	shot.Position = UDim2.fromOffset(8, 74)
	shot.Size = UDim2.new(1, -16, 0, 28)
	shot.BackgroundColor3 = Color3.fromRGB(170, 60, 50)
	shot.Font = Enum.Font.GothamBold
	shot.TextSize = 16
	shot.TextColor3 = Color3.new(1, 1, 1)
	shot.Text = "Gunshot (G)"
	shot.Parent = frame
	shot.Activated:Connect(function()
		Net.fireServer("DebugGunshot")
	end)

	-- Heat 0-5: one small button each.
	for level = 0, 5 do
		local heat = Instance.new("TextButton")
		heat.Name = `Heat{level}`
		heat.Position = UDim2.fromOffset(8 + level * 28, 108)
		heat.Size = UDim2.fromOffset(24, 26)
		heat.BackgroundColor3 = Color3.fromRGB(40 + level * 35, 60, 140 - level * 20)
		heat.Font = Enum.Font.GothamBold
		heat.TextSize = 14
		heat.TextColor3 = Color3.new(1, 1, 1)
		heat.Text = tostring(level)
		heat.Parent = frame
		heat.Activated:Connect(function()
			Net.fireServer("DebugSetHeat", level)
		end)
	end

	-- G through the Input Action System, in its own low-priority context.
	local context = Instance.new("InputContext")
	context.Name = "Debug"
	context.Priority = 500
	context.Sink = false
	local action = Instance.new("InputAction")
	action.Name = "Gunshot"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.KeyCode = Enum.KeyCode.G
	binding.Parent = action
	action.Pressed:Connect(function()
		Net.fireServer("DebugGunshot")
	end)
	local toggle = Instance.new("InputAction")
	toggle.Name = "ShowPanel"
	toggle.Type = Enum.InputActionType.Bool
	toggle.Parent = context
	local toggleKey = Instance.new("InputBinding")
	toggleKey.KeyCode = Enum.KeyCode.Backquote
	toggleKey.Parent = toggle
	toggle.Pressed:Connect(function()
		frame.Visible = not frame.Visible
	end)
	context.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")
end

function DebugController:Start()
	if not RunService:IsStudio() then
		return
	end
	task.spawn(buildPanel)
end

return DebugController
