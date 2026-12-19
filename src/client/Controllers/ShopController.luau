--!strict
-- ShopController: the gun shop panel. ShopOpen (from the counter's prompt) shows it;
-- it closes with the X button or when the player walks away. Every button sends a
-- purchase the server checks again (distance, rank, ownership, cash).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Weapons)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local CLOSE_DISTANCE = 16

local ShopController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local list: ScrollingFrame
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
	local have = owned()
	local rank = (player:GetAttribute("Rank") :: number?) or 1
	local cash = (player:GetAttribute("Cash") :: number?) or 0
	for i, id in Config.order do
		local def = Config.list[id]
		local r = row(i)
		nameLabel(r, def.name)
		if have[id] then
			for _, count in Config.ammoPacks do
				local cost = count * Config.ammoPrice
				button(r, `+{count} ammo  ${cost}`, 130, cash >= cost, function()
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

local function close()
	panel.Visible = false
	openedAt = nil
end

local function open()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	openedAt = if root then root.Position else nil
	rebuild()
	panel.Visible = true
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
