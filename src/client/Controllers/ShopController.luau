--!strict
-- ShopController: the gun shop panel. ShopOpen (from the counter's prompt) shows it;
-- it closes with the X button or when the player walks away. Every button sends a
-- purchase the server checks again (distance, rank, ownership, cash).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.Weapons)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local CLOSE_DISTANCE = 16

local ShopController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local list: ScrollingFrame
local closeButton: TextButton
local closeContext: InputContext
local firstBuy: TextButton? = nil
local openedAt: Vector3? = nil

local function owned(): { [string]: boolean }
	local set = {}
	local text = player:GetAttribute("OwnedWeapons")
	if type(text) == "string" then
		for _, id in string.split(text, ",") do
			set[id] = true
		end
	end
	return set
end

local function button(parent: Instance, text: string, width: number, enabled: boolean, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(width, 30)
	b.BackgroundColor3 = if enabled then Color3.fromRGB(46, 140, 67) else Color3.fromRGB(70, 70, 75)
	b.AutoButtonColor = enabled
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = b
	b.Parent = parent
	if enabled then
		b.Activated:Connect(onClick)
		if firstBuy == nil then
			firstBuy = b
		end
	end
	return b
end

local function row(order: number): Frame
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.Size = UDim2.new(1, -8, 0, 40)
	f.BackgroundTransparency = 1
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = f
	f.Parent = list
	return f
end

local function nameLabel(parent: Instance, text: string)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromOffset(150, 30)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = 16
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Parent = parent
end

local function rebuild()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	firstBuy = nil
	local have = owned()
	local rank = (player:GetAttribute("Rank") :: number?) or 1
	local cash = (player:GetAttribute("Cash") :: number?) or 0
	for i, id in Config.order do
		local def = Config.list[id]
		local r = row(i)
		nameLabel(r, def.name)
		if have[id] then
			local restock = def.restock
			local word = if restock then "more" else "ammo"
			for _, count in if restock then restock.packs else Config.ammoPacks do
				local cost = count * (if restock then restock.price else Config.ammoPrice)
				button(r, `+{count} {word}  ${cost}`, 130, cash >= cost, function()
					Net.fireServer("BuyAmmo", id, count)
				end)
			end
		elseif rank < def.rank then
			button(r, `Rank {def.rank}`, 130, false, function() end)
		else
			button(r, `Buy  ${def.price}`, 130, cash >= def.price, function()
				Net.fireServer("BuyWeapon", id)
			end)
		end
	end
	local r = row(#Config.order + 1)
	nameLabel(r, "Armor vest")
	local armor = (player:GetAttribute("Armor") :: number?) or 0
	button(
		r,
		if armor >= Config.armorMax then "Full" else `Buy  ${Config.armorPrice}`,
		130,
		armor < Config.armorMax and cash >= Config.armorPrice,
		function()
			Net.fireServer("BuyArmor")
		end
	)
end

-- With a gamepad, put the selection on the first thing you can buy (or the X button).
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

local function open()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	openedAt = if root then root.Position else nil
	rebuild()
	panel.Visible = true
	closeContext.Enabled = true
	focusPanel()
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "ShopPanel"
	gui.ResetOnSpawn = false

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(470, 300)
	panel.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
	panel.BackgroundTransparency = 0.1
	panel.Visible = false
	panel.SelectionGroup = true
	panel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel
	panel.Parent = gui

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(16, 8)
	title.Size = UDim2.new(1, -60, 0, 32)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 22
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "GUN SHOP"
	title.Parent = panel

	local x = Instance.new("TextButton")
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -8, 0, 8)
	x.Size = UDim2.fromOffset(32, 32)
	x.BackgroundColor3 = Color3.fromRGB(150, 50, 45)
	x.Font = Enum.Font.GothamBold
	x.TextSize = 18
	x.TextColor3 = Color3.new(1, 1, 1)
	x.Text = "X"
	local xc = Instance.new("UICorner")
	xc.CornerRadius = UDim.new(0, 6)
	xc.Parent = x
	x.Parent = panel
	closeButton = x
	x.Activated:Connect(close)

	list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(12, 48)
	list.Size = UDim2.new(1, -24, 1, -60)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = panel

	gui.Parent = player:WaitForChild("PlayerGui")

	-- ButtonB closes the panel; the context is only enabled while it is open.
	closeContext = Instance.new("InputContext")
	closeContext.Name = "ShopPanel"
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

function ShopController:Start()
	build()
	Net.onClientEvent("ShopOpen", function(_kind: string)
		open()
	end)
	for _, attr in { "OwnedWeapons", "Cash", "Rank", "Armor" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			if panel.Visible then
				rebuild()
				focusPanel()
			end
		end)
	end
	RunService.Heartbeat:Connect(function()
		local at = openedAt
		if at == nil then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil or (root.Position - at).Magnitude > CLOSE_DISTANCE then
			close()
		end
	end)
end

return ShopController
