--!strict
-- DealerController (GAME_PROMPT 7.1): the Bayview Motors panel. The server opens it
-- (DealerOpen) from the dealer counter's prompt; Buy sends BuyCar(id) and the server
-- checks cash, garage slots and distance. Closes on the X or 40 studs away.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

local Wheels = require(ReplicatedStorage.Shared.Vehicles.Wheels)
local Kit = require(script.Parent.Parent.Phone.Kit)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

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
local ordered: string? = nil -- the car just asked for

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

-- A picture of the car: its real meshes in a ViewportFrame, seen from the front corner.
local function picture(spec: Vehicles.VehicleSpec, parent: Instance)
	local view = Instance.new("ViewportFrame")
	view.Name = "Picture"
	view.Position = UDim2.fromOffset(4, 4)
	view.Size = UDim2.fromOffset(132, 72)
	view.BackgroundColor3 = Color3.fromRGB(52, 57, 66)
	view.Ambient = Color3.fromRGB(170, 172, 180)
	view.LightColor = Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(0.6, -1, 0.7)
	corner(view, 6)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local skins = assets and assets:FindFirstChild("Vehicles")
	local skin = skins and skins:FindFirstChild(spec.asset)
	if skin then
		local model = Instance.new("Model")
		for _, p in skin:GetDescendants() do
			if p:IsA("BasePart") then
				local copy = p:Clone()
				if copy:GetAttribute("Paint") == true then
					copy.Color = spec.color
				end
				copy.Parent = model
			end
		end
		local x = spec.size.X / 2 - spec.wheelInset
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local wheel = Wheels.make(spec)
				wheel.Anchored = true
				wheel.CFrame = CFrame.new(sx * x, spec.wheelRadius, sz * spec.wheelbase / 2)
				wheel.Parent = model
			end
		end
		model.Parent = view
		local camera = Instance.new("Camera")
		camera.FieldOfView = 19
		local far = spec.size.Z * 1.72
		camera.CFrame =
			CFrame.lookAt(Vector3.new(far * 0.66, far * 0.36, -far * 0.75), Vector3.new(0, spec.size.Y * 0.42, 0))
		camera.Parent = view
		view.CurrentCamera = camera
	end
	view.Parent = parent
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
		row.Size = UDim2.new(1, -8, 0, 80)
		row.BackgroundColor3 = ROW
		corner(row, 6)
		picture(spec, row)
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Position = UDim2.fromOffset(148, 16)
		name.Size = UDim2.new(1, -258, 0, 24)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.Font = Enum.Font.GothamBold
		name.TextSize = 15
		name.TextColor3 = Color3.new(1, 1, 1)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Text = spec.displayName
		name.Parent = row
		local info = Instance.new("TextLabel")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(148, 40)
		info.Size = UDim2.new(1, -258, 0, 20)
		info.TextTruncate = Enum.TextTruncate.AtEnd
		info.Font = Enum.Font.Gotham
		info.TextSize = 12
		info.TextColor3 = Color3.fromRGB(170, 175, 185)
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.Text = string.format("%s  ·  %d mph", spec.class, math.round(spec.topSpeed * 0.626))
		info.Parent = row
		local buy = Instance.new("TextButton")
		buy.AnchorPoint = Vector2.new(1, 0.5)
		buy.Position = UDim2.new(1, -10, 0.5, 0)
		buy.Size = UDim2.fromOffset(92, 34)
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
			buy.Text = "$" .. tostring(spec.price):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
			buy.BackgroundColor3 = ACCENT
			buy.TextColor3 = PANEL
			local id = spec.id
			local price = spec.price
			Kit.tapped(buy)
			buy.Activated:Connect(function()
				local short = ((player:GetAttribute("Cash") :: number?) or 0) < price
				if short then
					Sfx.flat(Interface.denied)
				end
				ordered = if short then nil else id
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
	if panel.Visible then
		Sfx.flat(Interface.shopClose)
	end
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
	Kit.tapped(x)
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
	limit.MaxSize = Vector2.new(560, 540)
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
		Sfx.flat(Interface.shopOpen)
	end)
	player:GetAttributeChangedSignal("Garage"):Connect(function()
		if ordered and owned()[ordered] then
			ordered = nil
			Sfx.flat(Interface.keys) -- HudController sounds the money
		end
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
