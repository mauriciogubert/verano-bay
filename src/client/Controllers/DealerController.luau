--!strict
-- DealerController (GAME_PROMPT 7.1): the Bayview Motors panel. The server opens it
-- (DealerOpen) from the dealer counter's prompt; Buy sends BuyCar(id) and the server
-- checks rank, cash, garage slots and distance. Closes on the X or 40 studs away.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

local ACCENT = Color3.fromRGB(255, 140, 0)
local PANEL = Color3.fromRGB(20, 22, 26)
local ROW = Color3.fromRGB(34, 37, 43)
local CLOSE_RANGE = 40

local DealerController = {}

local player = Players.LocalPlayer
local panel: Frame
local list: ScrollingFrame
local closeButton: TextButton
local closeContext: InputContext
local firstBuy: TextButton? = nil
local openedAt: Vector3? = nil

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function owned(): { [string]: boolean }
	local set = {}
	local ok, cars = pcall(function()
		return HttpService:JSONDecode((player:GetAttribute("Garage") :: string?) or "[]")
	end)
	if ok and type(cars) == "table" then
		for _, car in cars do
			set[tostring(car.modelId)] = true
		end
	end
	return set
end

local function fill()
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local specs = {}
	for _, spec in Vehicles do
		if spec.price > 0 and spec.class ~= "Police" and spec.class ~= "Traffic" then
			table.insert(specs, spec)
		end
	end
	table.sort(specs, function(a, b)
		return a.price < b.price
	end)
	local have = owned()
	firstBuy = nil
	for i, spec in specs do
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, 52)
		row.BackgroundColor3 = ROW
		corner(row, 6)
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Position = UDim2.fromOffset(12, 4)
		name.Size = UDim2.new(1, -120, 0, 24)
		name.Font = Enum.Font.GothamBold
		name.TextSize = 15
		name.TextColor3 = Color3.new(1, 1, 1)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Text = spec.displayName
		name.Parent = row
		local info = Instance.new("TextLabel")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(12, 26)
		info.Size = UDim2.new(1, -120, 0, 20)
		info.Font = Enum.Font.Gotham
		info.TextSize = 12
		info.TextColor3 = Color3.fromRGB(170, 175, 185)
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.Text =
			string.format("%s  ·  %d mph  ·  rank %d", spec.class, math.round(spec.topSpeed * 0.626), spec.rank)
		info.Parent = row
		local buy = Instance.new("TextButton")
		buy.AnchorPoint = Vector2.new(1, 0.5)
		buy.Position = UDim2.new(1, -10, 0.5, 0)
		buy.Size = UDim2.fromOffset(100, 34)
		buy.Font = Enum.Font.GothamBold
		buy.TextSize = 14
		corner(buy, 6)
		if have[spec.id] then
			buy.Text = "Owned"
			buy.BackgroundColor3 = Color3.fromRGB(60, 64, 72)
			buy.TextColor3 = Color3.fromRGB(170, 175, 185)
			buy.AutoButtonColor = false
		else
			if firstBuy == nil then
				firstBuy = buy
			end
			buy.Text = "$" .. tostring(spec.price)
			buy.BackgroundColor3 = ACCENT
			buy.TextColor3 = PANEL
			local id = spec.id
			buy.Activated:Connect(function()
				Net.fireServer("BuyCar", id)
			end)
		end
		buy.Parent = row
		row.Parent = list
	end
end

-- With a gamepad, put the selection on the first car you can buy (or the X button).
local function focusPanel()
	local preferred = UserInputService.PreferredInput
	if preferred ~= Enum.PreferredInput.Gamepad and preferred ~= Enum.PreferredInput.MicroGamepad then
		return
	end
	task.spawn(function()
		RunService.PreRender:Wait()
		local selected = GuiService.SelectedObject
		if panel.Visible and (selected == nil or not selected:IsDescendantOf(panel)) then
			GuiService.SelectedObject = firstBuy or closeButton
		end
	end)
end

local function close()
	panel.Visible = false
	closeContext.Enabled = false
	openedAt = nil
	local selected = GuiService.SelectedObject
	if selected ~= nil and selected:IsDescendantOf(panel) then
		GuiService.SelectedObject = nil
	end
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Dealer"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(420, 380)
	panel.BackgroundColor3 = PANEL
	panel.Visible = false
	panel.SelectionGroup = true
	panel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	corner(panel, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = ACCENT
	stroke.Thickness = 2
	stroke.Parent = panel
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(16, 10)
	title.Size = UDim2.new(1, -70, 0, 30)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 20
	title.TextColor3 = ACCENT
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "BAYVIEW MOTORS"
	title.Parent = panel
	local x = Instance.new("TextButton")
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -10, 0, 10)
	x.Size = UDim2.fromOffset(34, 30)
	x.BackgroundColor3 = ROW
	x.TextColor3 = Color3.new(1, 1, 1)
	x.Font = Enum.Font.GothamBold
	x.TextSize = 16
	x.Text = "X"
	corner(x, 6)
	x.Activated:Connect(close)
	x.Parent = panel
	closeButton = x
	list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(16, 50)
	list.Size = UDim2.new(1, -32, 1, -66)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 4
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = panel
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(420, 380)
	limit.Parent = panel
	panel.Size = UDim2.fromScale(0.9, 0.8)
	panel.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	-- ButtonB closes the panel; the context is only enabled while it is open.
	closeContext = Instance.new("InputContext")
	closeContext.Name = "DealerPanel"
	closeContext.Priority = 900
	closeContext.Sink = false
	closeContext.Enabled = false
	closeContext.Parent = player
	local action = Instance.new("InputAction")
	action.Name = "Close"
	action.Type = Enum.InputActionType.Bool
	local binding = Instance.new("InputBinding")
	binding.KeyCode = Enum.KeyCode.ButtonB
	binding.Parent = action
	action.Parent = closeContext
	action.Pressed:Connect(close)
end

function DealerController:Start()
	build()
	Net.onClientEvent("DealerOpen", function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		openedAt = if root then root.Position else nil
		fill()
		panel.Visible = true
		closeContext.Enabled = true
		focusPanel()
	end)
	player:GetAttributeChangedSignal("Garage"):Connect(function()
		if panel.Visible then
			fill()
			focusPanel()
		end
	end)
	RunService.Heartbeat:Connect(function()
		if openedAt == nil then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil or (root.Position - (openedAt :: Vector3)).Magnitude > CLOSE_RANGE then
			close()
		end
	end)
end

return DealerController
