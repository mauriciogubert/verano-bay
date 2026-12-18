--!strict
-- Studio-only debug panel: shows banked cash (from the "Cash" attribute) and a button that asks for more.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local DebugController = {}

local function buildPanel(player: Player)
	local gui = Instance.new("ScreenGui")
	gui.Name = "DebugPanel"
	gui.ResetOnSpawn = false

	local label = Instance.new("TextLabel")
	label.Name = "Cash"
	label.Size = UDim2.fromOffset(180, 32)
	label.Position = UDim2.fromOffset(12, 12)
	label.TextScaled = true
	label.Parent = gui

	local button = Instance.new("TextButton")
	button.Name = "AddCash"
	button.Size = UDim2.fromOffset(180, 32)
	button.Position = UDim2.fromOffset(12, 48)
	button.TextScaled = true
	button.Text = `+${Economy.debugGrant}`
	button.Parent = gui

	local function refresh()
		local cash = player:GetAttribute("Cash")
		label.Text = if cash ~= nil then `Cash: ${cash}` else "Cash: ..."
	end
	refresh()
	player:GetAttributeChangedSignal("Cash"):Connect(refresh)

	button.Activated:Connect(function()
		Net.fireServer("DebugAddCash")
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

function DebugController:Start()
	if not RunService:IsStudio() then
		return
	end
	-- Start must not yield; building the panel waits for PlayerGui.
	task.spawn(buildPanel, Players.LocalPlayer)
end

return DebugController
