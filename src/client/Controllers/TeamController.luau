--!strict
-- TeamController (GAME_PROMPT 7.5), the client side of player police:
--   * Arrest prompts (tag CuffPrompt) show only for players on the Police team.
--   * On duty: J (or ButtonY, or the touch SPIKES button) drops a spike strip; the
--     touch CRUISER button and K spawn a cruiser. The siren is the horn key.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local TeamController = {}

local player = Players.LocalPlayer
local context: InputContext
local touchFrame: Frame

local function isPolice(): boolean
	return player:GetAttribute("Police") == true
end

local function syncPrompt(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		-- Never offer to arrest yourself; only cops see the rest.
		local mine = player.Character ~= nil and prompt:IsDescendantOf(player.Character)
		prompt.Enabled = isPolice() and not mine
	end
end

-- Abandoned AI cruisers carry "NonPolicePrompt": police never see the Drive prompt. The range is
-- zeroed instead of Enabled, because the server rewrites Enabled and would undo a local value.
local nonPoliceRange: { [ProximityPrompt]: number } = {}

local function syncNonPolice(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	if isPolice() then
		if nonPoliceRange[prompt] == nil then
			nonPoliceRange[prompt] = prompt.MaxActivationDistance
			prompt.MaxActivationDistance = 0
		end
	else
		local range = nonPoliceRange[prompt]
		if range ~= nil then
			prompt.MaxActivationDistance = range
			nonPoliceRange[prompt] = nil
		end
	end
end

local function restoreNonPolice(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local range = nonPoliceRange[prompt]
	if range ~= nil then
		prompt.MaxActivationDistance = range
		nonPoliceRange[prompt] = nil
	end
end

local function syncAll()
	for _, prompt in CollectionService:GetTagged("CuffPrompt") do
		syncPrompt(prompt)
	end
	for _, prompt in CollectionService:GetTagged("NonPolicePrompt") do
		syncNonPolice(prompt)
	end
	context.Enabled = isPolice()
	touchFrame.Visible = isPolice() and UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function action(name: string, keys: { Enum.KeyCode }): InputAction
	local a = Instance.new("InputAction")
	a.Name = name
	a.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = a
	end
	a.Parent = context
	return a
end

local function touchButton(text: string, position: UDim2, onTap: () -> ())
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(84, 40)
	b.Position = position
	b.BackgroundColor3 = Color3.fromRGB(30, 60, 140)
	b.BackgroundTransparency = 0.15
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = b
	b.Activated:Connect(onTap)
	b.Activated:Connect(function()
		Sfx.flat(Interface.tap)
	end)
	b.Parent = touchFrame
end

function TeamController:Start()
	context = Instance.new("InputContext")
	context.Name = "Police"
	context.Priority = 900
	context.Enabled = false
	context.Parent = player
	action("Spikes", { Enum.KeyCode.J, Enum.KeyCode.ButtonY }).Pressed:Connect(function()
		Net.fireServer("DeploySpikes")
	end)
	action("Cruiser", { Enum.KeyCode.K }).Pressed:Connect(function()
		Net.fireServer("SpawnCruiser")
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "PoliceButtons"
	gui.ResetOnSpawn = false
	touchFrame = Instance.new("Frame")
	touchFrame.BackgroundTransparency = 1
	touchFrame.Size = UDim2.fromScale(1, 1)
	touchFrame.Visible = false
	touchFrame.Parent = gui
	touchButton("SPIKES", UDim2.new(1, -100, 0.3, 0), function()
		Net.fireServer("DeploySpikes")
	end)
	touchButton("CRUISER", UDim2.new(1, -100, 0.3, 48), function()
		Net.fireServer("SpawnCruiser")
	end)
	gui.Parent = player:WaitForChild("PlayerGui")

	CollectionService:GetInstanceAddedSignal("CuffPrompt"):Connect(syncPrompt)
	CollectionService:GetInstanceAddedSignal("NonPolicePrompt"):Connect(syncNonPolice)
	CollectionService:GetInstanceRemovedSignal("NonPolicePrompt"):Connect(restoreNonPolice)
	player:GetAttributeChangedSignal("Police"):Connect(syncAll)
	local onDuty = isPolice()
	player:GetAttributeChangedSignal("Police"):Connect(function()
		if isPolice() ~= onDuty then
			onDuty = isPolice()
			Sfx.flat(if onDuty then Interface.dutyOn else Interface.dutyOff)
		end
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(syncAll)
	syncAll()
end

return TeamController
