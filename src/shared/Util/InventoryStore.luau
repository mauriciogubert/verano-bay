--!strict
-- Client: the local player's inventory as last sent by the server (InvSync, received by WheelController), shared by
-- the wheel, the shop, the armory and the closet. Moves are shown at once and put right by the next InvSync.

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = script.Parent.Parent
local Inventory = require(Shared.Logic.Inventory)
local Net = require(Shared.Net.Net)
local Signal = require(script.Parent.Signal)

local InventoryStore = {}

InventoryStore.model = {} :: Inventory.Model
InventoryStore.changed = Signal.new()

function InventoryStore.set(raw: any)
	InventoryStore.model = Inventory.validate(raw)
	InventoryStore.changed:Fire()
end

function InventoryStore.has(id: string): boolean
	return Inventory.count(InventoryStore.model, id) > 0
end

local function onDuty(): boolean
	return Players.LocalPlayer:GetAttribute("Police") == true
end

-- Typing in a text box or the chat bar: letter and number keys mean text then.
function InventoryStore.typing(): boolean
	if UserInputService:GetFocusedTextBox() ~= nil then
		return true
	end
	local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	return bar ~= nil and bar.IsFocused
end

-- What the wheel shows now (the kit on police duty).
function InventoryStore.view(): { [number]: Inventory.WheelEntry }
	local kit = if onDuty() then Inventory.kit() else nil
	return Inventory.wheelView(InventoryStore.model, kit)
end

-- The Tool in the hands (a weapon, or a bandage), and its id.
function InventoryStore.held(): (Tool?, string?)
	local character = Players.LocalPlayer.Character
	local tool = if character then character:FindFirstChildOfClass("Tool") else nil
	local id = if tool then tool:GetAttribute("WeaponId") or tool:GetAttribute("ItemId") else nil
	return tool, if type(id) == "string" then id else nil
end

-- An owned weapon's Tool, in the hands or in the Backpack.
function InventoryStore.tool(id: string): Tool?
	local player = Players.LocalPlayer
	for _, holder in { player.Character, player:FindFirstChildOfClass("Backpack") } :: { Instance? } do
		for _, child in if holder then holder:GetChildren() else {} do
			if child:IsA("Tool") and child:GetAttribute("WeaponId") == id then
				return child
			end
		end
	end
	return nil
end

-- Uses a consumable (a bandage is taken in the hand), or puts gear on or off.
function InventoryStore.use(address: string)
	Net.fireServer("InvUse", address)
end

-- Drops what lies in a slot on the ground. Nothing changes here until the server answers with an InvSync.
function InventoryStore.drop(address: string)
	Net.fireServer("InvDrop", address)
end

-- Asks for a move (to "q": quick move) and shows it right away if the rules allow it.
function InventoryStore.move(from: string, to: string, n: number): (boolean, string?)
	local model = Inventory.copy(InventoryStore.model)
	if onDuty() then
		for _, address in { from, to } do
			local stack = model[address]
			if stack ~= nil and Inventory.accepts("w1", stack.id) and not Inventory.isConsumable(stack.id) then
				return false, "your own weapons stay put on duty"
			end
		end
	end
	local ok, why
	if to == "q" then
		ok, why = Inventory.quickMove(model, from)
	else
		ok, why = Inventory.move(model, from, to, n)
	end
	if not ok then
		return false, why
	end
	Net.fireServer("InvMove", from, to, n)
	InventoryStore.model = model
	InventoryStore.changed:Fire()
	return true, nil
end

return InventoryStore
