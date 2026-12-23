--!strict
-- InventoryController: the inventory, a grey panel of slots in the middle of the screen: what you wear in a column beside
-- your own character (who looks at the pointer), three rows of bag, and the row of eight that is the weapon wheel.
--   Open and close: a tap on Tab (WheelController), I, gamepad Select, the touch button. B or being hurt closes it too.
--   Mouse: click or drag moves, right click takes half (or puts down one), shift-click moves between the bag and the
--   wheel or puts gear on, double click uses or equips, a number key puts the hovered item on that wheel slot.
--   Touch: tap to pick, tap to place, double tap to use. Gamepad: stick or D-pad, A pick / place, X half, Y use, R2
--   quick move.
--   Dropping an item outside the panel puts it back. Every move is decided by the server (InventoryStore.move).
-- The panel is drawn in whole art pixels (Util/BlockPanel, sizes from Logic/PanelMath) and built anew when they change.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Art = require(Shared.Config.Art)
local Items = require(Shared.Config.Items)
local Inventory = require(Shared.Logic.Inventory)
local PanelMath = require(Shared.Logic.PanelMath)
local Net = require(Shared.Net.Net)
local BlockPanel = require(Shared.Util.BlockPanel)
local Caption = require(Shared.Util.Caption)
local InventoryStore = require(Shared.Util.InventoryStore)
local Mannequin = require(Shared.Util.Mannequin)
local Modal = require(Shared.Util.Modal)

local L = PanelMath.inventory()
local MODAL = "Inventory"
local DOUBLE_CLICK = 0.3
local KEY_GUARD = 0.15 -- the key press that opened the panel must not close it
local PROMPT_DELAY = 0.25 -- prompts stay off this long after closing, so E does not work one at once
local STICK_REPEAT = 0.18
local DOLL_DELAY = 0.06 -- seconds after a change of clothes before the character is copied again
local PANEL_GUIS = { "ShopPanel", "Dealer", "Phone" }
local BLUE = Color3.fromRGB(66, 156, 255)
local GOLD = Color3.fromRGB(255, 214, 90)
local FACE_AT = Vector2.new(25.5, 17) -- the figure's face in the black box

local GHOSTS = {
	head = "helmet1",
	face = "mask1",
	chest = "vest1",
	hands = "gloves1",
	feet = "shoes1",
	back = "bag1",
} :: { [string]: string }

type Slot = {
	icon: ImageLabel,
	ghost: ImageLabel?,
	count: TextLabel,
	dim: Frame,
	glow: Frame,
	edge: UIStroke,
}
type Held = { from: string, id: string, n: number }

local InventoryController = {}

local player = Players.LocalPlayer
local isOpen = false
local since = 0
local held: Held? = nil
local downSlot: string? = nil -- the slot the button went down on, while it is down
local lastClick: { slot: string, at: number } = { slot = "", at = 0 }
local pointer = Vector2.zero -- viewport pixels
local cursor = "b1" -- gamepad selection
local nextStick = 0
local hoverKey: string? = nil
local dollDue: number? = nil
local tipped: { [string]: boolean } = {}

local k = 0 -- screen pixels per art pixel; 0 = not built yet
local gui: ScreenGui
local shade: TextButton
local root: Frame
local slots: { [string]: Slot } = {}
local doll: Mannequin.Doll
local closeMark: TextLabel
local tooltip: Frame
local tipName: TextLabel
local tipLines: TextLabel
local tipPrice: TextLabel
local heldIcon: ImageLabel
local heldCount: TextLabel
local touchGui: ScreenGui
local openContext: InputContext
local stick: InputAction
local characterConnections: { RBXScriptConnection } = {}

-- Building ---------------------------------------------------------------------------------------------------------

local function picture(parent: Instance, name: string, x: number, y: number, size: number, icon: any): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.Position = UDim2.fromOffset(x * k, y * k)
	i.Size = UDim2.fromOffset(size * k, size * k)
	i.BackgroundTransparency = 1
	i.ResampleMode = Enum.ResamplerMode.Pixelated
	Art.set(i, icon)
	i.Parent = parent
	return i
end

local function buildSlot(parent: Instance, address: string, rect: PanelMath.Rect): Slot
	local f = BlockPanel.well(parent, `Slot_{address}`, k, rect.x, rect.y, rect.w, rect.h)
	local ghost: ImageLabel? = nil
	if GHOSTS[address] ~= nil then
		local g = picture(f, "Ghost", 1, 1, 16, Art.items[GHOSTS[address]])
		g.ImageColor3 = Color3.fromRGB(70, 70, 70)
		g.ImageTransparency = 0.55
		ghost = g
	end
	local icon = picture(f, "Icon", 1, 1, 16, nil)
	icon.ZIndex = 2
	local dim = BlockPanel.box(f, "Dim", k, 1, 1, 16, 16, BlockPanel.SUNK)
	dim.BackgroundTransparency = 0.3
	dim.ZIndex = 3
	dim.Visible = false
	local glow = BlockPanel.box(f, "Glow", k, 1, 1, 16, 16, Color3.new(1, 1, 1))
	glow.BackgroundTransparency = 0.5
	glow.ZIndex = 4
	glow.Visible = false
	local count = BlockPanel.count(f, k, 18)
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = BLUE
	edge.Thickness = k
	edge.Enabled = false
	edge.Parent = f
	return { icon = icon, ghost = ghost, count = count, dim = dim, glow = glow, edge = edge }
end

local function build(scale: number)
	if k == scale then
		return
	end
	if k ~= 0 then
		root:Destroy()
		heldIcon:Destroy()
		tooltip:Destroy()
	end
	k = scale
	hoverKey = nil
	root = BlockPanel.panel(gui, "Panel", k, L.width, L.height)
	local a = L.avatar
	local black = BlockPanel.well(root, "Character", k, a.x, a.y, a.w, a.h, Color3.new(0, 0, 0))
	doll = Mannequin.new(black)
	for address, rect in L.slots do
		slots[address] = buildSlot(root, address, rect)
	end
	closeMark = Instance.new("TextLabel")
	closeMark.Name = "Close"
	closeMark.Position = UDim2.fromOffset(L.close.x * k, L.close.y * k)
	closeMark.Size = UDim2.fromOffset(L.close.w * k, L.close.h * k)
	closeMark.BackgroundTransparency = 1
	closeMark.Font = BlockPanel.FONT
	closeMark.TextSize = 11 * k
	closeMark.TextColor3 = BlockPanel.INK
	closeMark.Text = "X"
	closeMark.Parent = root

	heldIcon = picture(gui, "Held", 0, 0, 16, nil)
	heldIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	heldIcon.ZIndex = 5
	heldIcon.Visible = false
	heldCount = BlockPanel.count(heldIcon, k, 18)

	-- Dark purple tooltip with a purple border.
	tooltip = Instance.new("Frame")
	tooltip.Name = "Tooltip"
	tooltip.AutomaticSize = Enum.AutomaticSize.XY
	tooltip.BackgroundColor3 = Color3.fromRGB(20, 6, 30)
	tooltip.BackgroundTransparency = 0.05
	tooltip.BorderSizePixel = 0
	tooltip.ZIndex = 10
	tooltip.Visible = false
	local border = Instance.new("UIStroke")
	border.Color = Color3.fromRGB(64, 18, 140)
	border.Thickness = k
	border.Parent = tooltip
	local padding = Instance.new("UIPadding")
	for _, side in { "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" } do
		(padding :: any)[side] = UDim.new(0, 3 * k)
	end
	padding.Parent = tooltip
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, k)
	list.Parent = tooltip
	local function tipLabel(name: string, order: number, color: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.AutomaticSize = Enum.AutomaticSize.XY
		l.BackgroundTransparency = 1
		l.Font = BlockPanel.FONT
		l.TextSize = 7 * k
		l.TextColor3 = color
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.LayoutOrder = order
		l.Parent = tooltip
		return l
	end
	tipName = tipLabel("ItemName", 1, Color3.new(1, 1, 1))
	tipLines = tipLabel("Lines", 2, Color3.fromRGB(170, 170, 190))
	tipPrice = tipLabel("Price", 3, GOLD)
	tooltip.Parent = gui
end

-- Contents ---------------------------------------------------------------------------------------------------------

local function commas(n: number): string
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return if s:sub(1, 1) == "," then s:sub(2) else s
end

local function setSlot(address: string, slot: Slot)
	local stack = InventoryStore.model[address]
	local n = if stack ~= nil then stack.n else 0
	local h = held
	if h ~= nil and h.from == address then
		n -= h.n
	end
	if stack ~= nil and n > 0 then
		local def = Items.list[stack.id]
		Art.set(slot.icon, Art.items[def.icon])
		slot.icon.Visible = true
		slot.count.Text = if n > 1 then tostring(n) else ""
		slot.dim.Visible = def.kind == "weapon" and player:GetAttribute("Police") == true
	else
		slot.icon.Visible = false
		slot.count.Text = ""
		slot.dim.Visible = false
	end
	if slot.ghost ~= nil then
		slot.ghost.Visible = not slot.icon.Visible
	end
end

local function refresh()
	-- What is held must still be there.
	local h = held
	if h ~= nil then
		local stack = InventoryStore.model[h.from]
		if stack == nil or stack.id ~= h.id then
			held = nil
		else
			h.n = math.min(h.n, stack.n)
		end
	end
	local _, inHand = InventoryStore.held()
	for address, slot in slots do
		setSlot(address, slot)
		local stack = InventoryStore.model[address]
		slot.edge.Enabled = stack ~= nil and stack.id == inHand and Inventory.kindOf(address) == "wheel"
	end
end

-- The first time with each kind of input: how to use it.
local function usageTip()
	local input = UserInputService.PreferredInput
	if tipped[input.Name] then
		return
	end
	tipped[input.Name] = true
	if input == Enum.PreferredInput.Touch then
		Caption.say("Tap an item, then where it should go. Double tap uses it.", 6)
	elseif input == Enum.PreferredInput.Gamepad then
		Caption.say("A picks up and places, Y uses, R2 sends to the wheel and back.", 6)
	else
		Caption.say("The bottom row is your weapon wheel. Double click uses an item.", 7)
	end
end

-- Picking and placing ----------------------------------------------------------------------------------------------

local function drop()
	held = nil
	downSlot = nil
end

local function use(address: string)
	local stack = InventoryStore.model[address]
	local def = if stack ~= nil then Items.list[stack.id] else nil
	if def == nil then
		return
	end
	if def.effect ~= nil and def.effect.limb then
		InventoryController:Close()
		InventoryStore.use(address)
	elseif def.kind == "consumable" or def.kind == "gear" then
		InventoryStore.use(address)
	elseif def.kind == "weapon" and player:GetAttribute("Police") == true then
		Caption.say("Your own weapons stay put on duty")
	elseif def.kind == "weapon" and Inventory.kindOf(address) == "wheel" then
		Net.fireServer("InvEquip", tonumber(address:sub(2)) or 0)
	elseif def.kind == "weapon" then
		InventoryStore.move(address, "q", 0)
	end
end

local function move(from: string, to: string, n: number): boolean
	local ok, why = InventoryStore.move(from, to, n)
	if not ok and why ~= nil then
		Caption.say(why:sub(1, 1):upper() .. why:sub(2))
	end
	return ok
end

-- Puts n of what is held into a slot; what is left stays in hand.
local function place(address: string, n: number)
	local h = held
	if h == nil then
		return
	end
	if address == h.from then
		drop()
		return
	end
	local left = h.n - n
	if not move(h.from, address, n) or left <= 0 or InventoryStore.model[h.from] == nil then
		drop()
	elseif held ~= nil then
		h.n = left
	end
end

local function pick(address: string, half: boolean)
	local stack = InventoryStore.model[address]
	if stack == nil then
		return
	end
	if address == "back" then
		Caption.say("Your bag stays on your back")
		return
	end
	held = { from = address, id = stack.id, n = if half then math.ceil(stack.n / 2) else stack.n }
end

local function pressSlot(address: string, right: boolean, shift: boolean)
	local now = os.clock()
	local double = not right and lastClick.slot == address and now - lastClick.at < DOUBLE_CLICK
	if not right then
		lastClick = { slot = address, at = if double then 0 else now }
	end
	if held ~= nil then
		local h = held :: Held
		if double and h.from == address then
			drop()
			use(address)
		else
			place(address, if right then 1 else h.n)
		end
		downSlot = nil
	elseif shift then
		if InventoryStore.model[address] ~= nil then
			move(address, "q", 0)
		end
	else
		pick(address, right)
		downSlot = if held ~= nil then address else nil
	end
end

-- Where the panel is in the viewport (AbsolutePosition counts from under Roblox's top bar, so does the shade's).
local function corner(): Vector2
	return root.AbsolutePosition - shade.AbsolutePosition
end

-- A viewport position in art pixels on the panel.
local function toPanel(at: Vector2): Vector2
	return (at - corner()) / k
end

-- Viewport position of a panel position.
function InventoryController:ViewportOf(x: number, y: number): Vector2
	return corner() + Vector2.new(x, y) * k
end

-- A mouse button or finger going down at a viewport position.
function InventoryController:Press(at: Vector2, right: boolean, shift: boolean)
	if not isOpen then
		return
	end
	pointer = at
	local p = toPanel(at)
	local address = PanelMath.at(L.slots, p.X, p.Y)
	if address ~= nil then
		pressSlot(address, right, shift)
	elseif closeMark.Visible and PanelMath.inside(L.close, p.X, p.Y) then
		InventoryController:Close()
	else
		drop() -- beside every slot: the item goes back where it was
	end
	refresh()
end

-- And going up: ends a drag on another slot, or puts the item back when it is let go anywhere else.
function InventoryController:Release(at: Vector2)
	local from = downSlot
	downSlot = nil
	if not isOpen or from == nil or held == nil then
		return
	end
	local p = toPanel(at)
	local address = PanelMath.at(L.slots, p.X, p.Y)
	if address == nil then
		drop()
	elseif address ~= from then
		place(address, (held :: Held).n)
	end
	refresh()
end

-- Opening and closing ----------------------------------------------------------------------------------------------

local function allowed(): boolean
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil or humanoid.Health <= 0 then
		return false
	end
	if player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true then
		return false
	end
	if Modal.any(MODAL) or InventoryStore.typing() then
		return false
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for _, name in PANEL_GUIS do
		local screen = if playerGui then playerGui:FindFirstChild(name) else nil
		for _, child in if screen then screen:GetChildren() else {} do
			if child:IsA("Frame") and child.Visible then
				return false
			end
		end
	end
	return true
end

function InventoryController:IsOpen(): boolean
	return isOpen
end

function InventoryController:Busy(): boolean
	return isOpen
end

function InventoryController:Open(): boolean
	local camera = Workspace.CurrentCamera
	local character = player.Character
	if isOpen or camera == nil or character == nil or not allowed() then
		return false
	end
	isOpen = true
	since = os.clock()
	build(PanelMath.pixel(camera.ViewportSize))
	closeMark.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	ProximityPromptService.Enabled = false
	pcall(function()
		GuiService.TouchControlsEnabled = false
	end)
	drop()
	cursor = "b1"
	pointer = camera.ViewportSize / 2
	refresh()
	Mannequin.show(doll, character)
	dollDue = nil
	gui.Enabled = true
	openContext.Enabled = true
	Modal.set(MODAL, true, true)
	usageTip()
	InventoryController:Step()
	return true
end

function InventoryController:Close()
	if not isOpen then
		return
	end
	drop()
	isOpen = false
	openContext.Enabled = false
	gui.Enabled = false
	Mannequin.clear(doll)
	pcall(function()
		GuiService.TouchControlsEnabled = true
	end)
	task.delay(PROMPT_DELAY, function()
		if not isOpen then
			ProximityPromptService.Enabled = true
		end
	end)
	Modal.set(MODAL, false)
end

function InventoryController:Toggle()
	if not isOpen then
		InventoryController:Open()
	elseif os.clock() - since > KEY_GUARD then
		InventoryController:Close()
	end
end

local function padMove(now: number)
	local push = stick:GetState()
	if typeof(push) ~= "Vector2" or push.Magnitude < 0.5 then
		nextStick = 0
		return
	end
	if now < nextStick then
		return
	end
	nextStick = now + STICK_REPEAT
	if math.abs(push.X) > math.abs(push.Y) then
		cursor = PanelMath.neighbor(L.slots, cursor, math.sign(push.X), 0)
	else
		cursor = PanelMath.neighbor(L.slots, cursor, 0, -math.sign(push.Y))
	end
end

local function showTooltip(address: string?)
	local stack = if address ~= nil then InventoryStore.model[address] else nil
	if held ~= nil or stack == nil then
		tooltip.Visible = false
		return
	end
	local def = Items.list[stack.id]
	tipName.Text = def.name
	tipName.TextColor3 = Items.rarity[def.rarity]
	tipLines.Text = table.concat(def.lines, "\n")
	tipLines.Visible = tipLines.Text ~= ""
	tipPrice.Text = if def.price > 0 then `${commas(def.price)}` else ""
	tipPrice.Visible = tipPrice.Text ~= ""
	tooltip.Visible = true
	local size, screen = tooltip.AbsoluteSize, gui.AbsoluteSize
	local x, y = PanelMath.tooltip(pointer.X, pointer.Y, size.X + 2 * k, size.Y + 2 * k, screen.X, screen.Y)
	tooltip.Position = UDim2.fromOffset(x + k, y + k)
end

-- One frame: hover, held item, and the character's eyes on the pointer.
function InventoryController:Step()
	if not isOpen then
		return
	end
	local camera = Workspace.CurrentCamera
	local character = player.Character
	if camera == nil or character == nil or not allowed() then
		InventoryController:Close()
		return
	end
	local scale = PanelMath.pixel(camera.ViewportSize)
	if scale ~= k then
		build(scale)
		refresh()
		dollDue = 0
	end
	local now = os.clock()
	if dollDue ~= nil and now >= dollDue then
		dollDue = nil
		Mannequin.show(doll, character)
	end

	local address: string?
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		padMove(now)
		address = cursor
		local rect = L.slots[cursor]
		pointer = InventoryController:ViewportOf(rect.x + rect.w / 2, rect.y + rect.h / 2)
	else
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			pointer = UserInputService:GetMouseLocation()
		end
		local p = toPanel(pointer)
		address = PanelMath.at(L.slots, p.X, p.Y)
	end
	if address ~= hoverKey then
		if hoverKey ~= nil then
			slots[hoverKey].glow.Visible = false
		end
		if address ~= nil then
			slots[address].glow.Visible = true
		end
		hoverKey = address
	end
	showTooltip(address)
	local p = toPanel(pointer)
	Mannequin.look(doll, p.X - L.avatar.x - FACE_AT.X, p.Y - L.avatar.y - FACE_AT.Y)

	local h = held
	heldIcon.Visible = h ~= nil
	if h ~= nil then
		Art.set(heldIcon, Art.items[Items.list[h.id].icon])
		heldIcon.Position = UDim2.fromOffset(pointer.X, pointer.Y)
		heldCount.Text = if h.n > 1 then tostring(h.n) else ""
	end
end

-- Puts the item under the pointer on wheel slot i.
function InventoryController:ToWheel(i: number)
	local address = hoverKey
	if address ~= nil and address ~= `w{i}` and InventoryStore.model[address] ~= nil then
		drop()
		move(address, `w{i}`, 0)
	end
end

-- Input ------------------------------------------------------------------------------------------------------------

local function newAction(
	context: InputContext,
	name: string,
	kind: Enum.InputActionType,
	keys: { Enum.KeyCode }
): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = kind
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	return action
end

local function newContext(name: string, priority: number, sink: boolean, enabled: boolean): InputContext
	local context = Instance.new("InputContext")
	context.Name = name
	context.Priority = priority
	context.Sink = sink
	context.Enabled = enabled
	context.Parent = player
	return context
end

local function buildInput()
	local keys = newContext("InventoryOpen", 400, false, true)
	newAction(keys, "Open", Enum.InputActionType.Bool, { Enum.KeyCode.I, Enum.KeyCode.ButtonSelect }).Pressed:Connect(
		function()
			if not isOpen then
				InventoryController:Open()
			end
		end
	)

	openContext = newContext("Inventory", 2100, true, false)
	local function on(name: string, keyCodes: { Enum.KeyCode }, run: () -> ())
		newAction(openContext, name, Enum.InputActionType.Bool, keyCodes).Pressed:Connect(function()
			if isOpen then
				run()
				if isOpen then
					refresh()
				end
			end
		end)
	end
	on("Close", { Enum.KeyCode.Tab, Enum.KeyCode.I, Enum.KeyCode.ButtonSelect }, function()
		InventoryController:Toggle()
	end)
	on("Back", { Enum.KeyCode.ButtonB }, function()
		if held ~= nil then
			drop()
		else
			InventoryController:Close()
		end
	end)
	on("PadPick", { Enum.KeyCode.ButtonA }, function()
		pressSlot(cursor, false, false)
		downSlot = nil
	end)
	on("PadHalf", { Enum.KeyCode.ButtonX }, function()
		pressSlot(cursor, true, false)
		downSlot = nil
	end)
	on("PadUse", { Enum.KeyCode.ButtonY }, function()
		drop()
		use(cursor)
	end)
	on("PadQuick", { Enum.KeyCode.ButtonR2 }, function()
		drop()
		pressSlot(cursor, false, true)
	end)
	for name, dir in { DPadLeft = { -1, 0 }, DPadRight = { 1, 0 }, DPadUp = { 0, -1 }, DPadDown = { 0, 1 } } do
		on(name, { (Enum.KeyCode :: any)[name] }, function()
			cursor = PanelMath.neighbor(L.slots, cursor, dir[1], dir[2])
		end)
	end
	stick = newAction(openContext, "PadMove", Enum.InputActionType.Direction2D, { Enum.KeyCode.Thumbstick1 })
	for i, name in { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight" } do
		on(`Wheel{i}`, { (Enum.KeyCode :: any)[name] }, function()
			InventoryController:ToWheel(i)
		end)
	end
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "Inventory"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	-- Darkens the game and takes every click and touch while open.
	shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.fromRGB(16, 16, 16)
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.Parent = gui
	local function at(input: InputObject): Vector2
		return Vector2.new(input.Position.X, input.Position.Y) - shade.AbsolutePosition
	end
	local function isPress(input: InputObject): boolean
		local kind = input.UserInputType
		return kind == Enum.UserInputType.MouseButton1
			or kind == Enum.UserInputType.MouseButton2
			or kind == Enum.UserInputType.Touch
	end
	shade.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			InventoryController:Press(at(input), input.UserInputType == Enum.UserInputType.MouseButton2, shift)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if isOpen and input.UserInputType == Enum.UserInputType.Touch then
			pointer = at(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isOpen and isPress(input) then
			InventoryController:Release(at(input))
		end
	end)

	touchGui = Instance.new("ScreenGui")
	touchGui.Name = "InventoryTouch"
	touchGui.ResetOnSpawn = false
	touchGui.DisplayOrder = 3
	local button = Instance.new("ImageButton")
	button.Name = "OpenInventory"
	button.Position = UDim2.fromOffset(76, 150)
	button.Size = UDim2.fromOffset(52, 52)
	button.BackgroundColor3 = Color3.fromRGB(60, 64, 74)
	button.BackgroundTransparency = 0.25
	button.ResampleMode = Enum.ResamplerMode.Pixelated
	Art.set(button, Art.items.bag1)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = button
	button.Parent = touchGui
	button.Activated:Connect(function()
		InventoryController:Toggle()
	end)
	local function show()
		touchGui.Enabled = UserInputService.PreferredInput == Enum.PreferredInput.Touch and not Modal.any()
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(show)
	Modal.changed:Connect(show)
	show()

	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	touchGui.Parent = playerGui
end

-- A gun drawn or clothes changed while the panel is open: the figure follows.
local function watchCharacter(character: Model)
	for _, connection in characterConnections do
		connection:Disconnect()
	end
	table.clear(characterConnections)
	local function changed(child: Instance)
		if isOpen then
			dollDue = os.clock() + DOLL_DELAY
			if child:IsA("Tool") then
				refresh()
			end
		end
	end
	table.insert(characterConnections, character.ChildAdded:Connect(changed))
	table.insert(characterConnections, character.ChildRemoved:Connect(changed))
end

function InventoryController:Start()
	Net.onClientEvent("InvSync", InventoryStore.set)
	buildGui()
	buildInput()
	GuiService.AutoSelectGuiEnabled = false -- gamepad Select opens the inventory, not the menu cursor

	InventoryStore.changed:Connect(function()
		if isOpen then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("Police"):Connect(function()
		if isOpen then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("HurtAt"):Connect(function()
		InventoryController:Close()
	end)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character ~= nil then
		watchCharacter(player.Character)
	end
	RunService.PreRender:Connect(function()
		InventoryController:Step()
	end)
end

return InventoryController
