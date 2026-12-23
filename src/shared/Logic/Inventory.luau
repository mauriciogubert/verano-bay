--!strict
-- Pure inventory rules. A model is a map from slot address to stack:
--   "b1".."b27" the bag, "w1".."w8" the weapon wheel, and the worn slots head, face, chest, hands, feet, back.
-- The same table is saved as it is (string keys only), sent to the client, and changed by the server.
-- Weapons, gear and bags are one of a kind. The back slot always shows the player's bag tier and never moves.

local Items = require("../Config/Items")
local Weapons = require("../Config/Weapons")

export type Stack = { id: string, n: number }
export type Model = { [string]: Stack }
export type WheelEntry = { id: string, n: number, at: string? } -- at: the slot it lives in (nil for a police kit gun)

local Inventory = {}

Inventory.BAG = 27
Inventory.WHEEL = 8
Inventory.WORN = { "head", "face", "chest", "hands", "feet", "back" }

Inventory.slots = {} :: { string } -- every address, in reading order
local kinds: { [string]: string } = {}
for i = 1, Inventory.BAG do
	table.insert(Inventory.slots, `b{i}`)
	kinds[`b{i}`] = "bag"
end
for i = 1, Inventory.WHEEL do
	table.insert(Inventory.slots, `w{i}`)
	kinds[`w{i}`] = "wheel"
end
for _, slot in Inventory.WORN do
	table.insert(Inventory.slots, slot)
	kinds[slot] = "worn"
end

-- "bag", "wheel", "worn" or nil for an address that does not exist.
function Inventory.kindOf(address: string): string?
	return kinds[address]
end

-- May this item lie in this slot?
function Inventory.accepts(address: string, id: string): boolean
	local def = Items.list[id]
	local kind = kinds[address]
	if def == nil or kind == nil then
		return false
	end
	if kind == "worn" then
		return def.slot == address
	end
	if def.kind == "bag" then
		return false
	end
	return kind == "bag" or def.kind == "weapon" or def.kind == "consumable"
end

function Inventory.isConsumable(id: string): boolean
	local def = Items.list[id]
	return def ~= nil and def.kind == "consumable"
end

local function unique(def: Items.ItemDef): boolean
	return def.kind ~= "consumable"
end

function Inventory.count(model: Model, id: string): number
	local n = 0
	for _, stack in model do
		if stack.id == id then
			n += stack.n
		end
	end
	return n
end

-- The first slot holding this item, in reading order.
function Inventory.find(model: Model, id: string): string?
	for _, address in Inventory.slots do
		local stack = model[address]
		if stack ~= nil and stack.id == id then
			return address
		end
	end
	return nil
end

-- The order new stacks look for a free slot: weapons go on the wheel first, everything else in the bag first.
local function searchOrder(def: Items.ItemDef): { string }
	local order = {}
	if def.kind == "weapon" then
		for i = 1, Inventory.WHEEL do
			table.insert(order, `w{i}`)
		end
	end
	for i = 1, Inventory.BAG do
		table.insert(order, `b{i}`)
	end
	if def.kind == "consumable" then
		for i = 1, Inventory.WHEEL do
			table.insert(order, `w{i}`)
		end
	end
	return order
end

-- How many more of this item fit.
function Inventory.room(model: Model, id: string): number
	local def = Items.list[id]
	if def == nil or def.kind == "bag" then
		return 0
	end
	if unique(def) and Inventory.count(model, id) > 0 then
		return 0
	end
	local room = 0
	for _, address in searchOrder(def) do
		local stack = model[address]
		if stack == nil then
			room += def.stack
		elseif stack.id == id then
			room += math.max(0, def.stack - stack.n)
		end
	end
	return if unique(def) then math.min(1, room) else room
end

-- Adds n of an item: tops up stacks it already has, then opens new ones. Returns how many did not fit.
function Inventory.add(model: Model, id: string, n: number): number
	local def = Items.list[id]
	if def == nil or n <= 0 then
		return math.max(0, n)
	end
	local todo = math.min(math.floor(n), Inventory.room(model, id))
	local left = math.floor(n) - todo
	if not unique(def) then
		for _, address in Inventory.slots do
			local stack = model[address]
			if todo > 0 and stack ~= nil and stack.id == id and stack.n < def.stack then
				local put = math.min(todo, def.stack - stack.n)
				stack.n += put
				todo -= put
			end
		end
	end
	for _, address in searchOrder(def) do
		if todo > 0 and model[address] == nil then
			local put = math.min(todo, def.stack)
			model[address] = { id = id, n = put }
			todo -= put
		end
	end
	return left + todo
end

-- Takes up to n of an item, from the last slots first. Returns how many it took.
function Inventory.remove(model: Model, id: string, n: number): number
	local todo = math.max(0, math.floor(n))
	local taken = 0
	for i = #Inventory.slots, 1, -1 do
		local address = Inventory.slots[i]
		local stack = model[address]
		if todo > 0 and stack ~= nil and stack.id == id then
			local take = math.min(todo, stack.n)
			stack.n -= take
			todo -= take
			taken += take
			if stack.n <= 0 then
				model[address] = nil
			end
		end
	end
	return taken
end

-- Moves n (nil or 0: the whole stack) from one slot to another: into an empty slot, onto the same item, or as a swap
-- when the whole stack moves and both items may lie in the other's slot. Returns whether anything changed, and why not.
function Inventory.move(model: Model, from: string, to: string, n: number?): (boolean, string?)
	local a = model[from]
	if a == nil or from == to or kinds[to] == nil then
		return false, "nothing to move"
	end
	if from == "back" or to == "back" then
		return false, "your bag stays on your back"
	end
	if not Inventory.accepts(to, a.id) then
		return false, "it does not go there"
	end
	local amount = if n == nil or n <= 0 then a.n else math.min(math.floor(n), a.n)
	if amount < 1 then
		return false, "nothing to move"
	end
	local b = model[to]
	if b ~= nil and b.id ~= a.id then
		if amount < a.n or not Inventory.accepts(from, b.id) then
			return false, "that slot is taken"
		end
		model[from], model[to] = b, a
		return true, nil
	end
	if b == nil then
		if amount == a.n then
			model[from], model[to] = nil :: any, a
		else
			a.n -= amount
			model[to] = { id = a.id, n = amount }
		end
		return true, nil
	end
	local put = math.min(amount, Items.list[a.id].stack - b.n)
	if put <= 0 then
		return false, "that stack is full"
	end
	b.n += put
	a.n -= put
	if a.n <= 0 then
		model[from] = nil
	end
	return true, nil
end

-- Shift-click: gear is put on or taken off, weapons and consumables go between the bag and the wheel.
function Inventory.quickMove(model: Model, from: string): (boolean, string?)
	local a = model[from]
	local kind = kinds[from]
	if a == nil or from == "back" then
		return false, "nothing to move"
	end
	local def = Items.list[a.id]
	if kind == "bag" and def.kind == "gear" then
		return Inventory.move(model, from, def.slot :: string)
	end
	local prefix, last = "b", Inventory.BAG
	if kind == "bag" then
		prefix, last = "w", Inventory.WHEEL
	end
	local moved = false
	if not unique(def) then
		for i = 1, last do
			local address = `{prefix}{i}`
			local stack = model[address]
			if model[from] ~= nil and stack ~= nil and stack.id == def.id and stack.n < def.stack then
				moved = Inventory.move(model, from, address) or moved
			end
		end
	end
	if model[from] ~= nil then
		for i = 1, last do
			if model[`{prefix}{i}`] == nil then
				return Inventory.move(model, from, `{prefix}{i}`)
			end
		end
	end
	if moved then
		return true, nil
	end
	return false, if prefix == "w" then "your wheel is full" else "your bag is full"
end

-- Uses what lies in a slot: takes one consumable (returns "consumed" and its id), or puts gear on or off
-- ("worn"). Returns nil when nothing happened.
function Inventory.use(model: Model, address: string): (string?, string?)
	local stack = model[address]
	local def = if stack ~= nil then Items.list[stack.id] else nil
	if stack == nil or def == nil then
		return nil, nil
	end
	if def.kind == "consumable" then
		stack.n -= 1
		if stack.n <= 0 then
			model[address] = nil
		end
		return "consumed", def.id
	end
	if def.kind == "gear" and Inventory.quickMove(model, address) then
		return "worn", def.id
	end
	return nil, nil
end

-- Makes the model agree with what the save owns: every owned weapon is in it once, no other weapon is, and the back
-- slot shows the bag tier. A weapon with no free slot stays owned and gets one the next time there is room.
function Inventory.reconcile(model: Model, owned: { [string]: boolean }, bagTier: number): Model
	for _, address in Inventory.slots do
		local stack = model[address]
		local def = if stack ~= nil then Items.list[stack.id] else nil
		if def ~= nil and def.kind == "weapon" and owned[def.id] ~= true then
			model[address] = nil
		end
	end
	for _, id in Weapons.order do
		if owned[id] == true and Inventory.count(model, id) == 0 then
			Inventory.add(model, id, 1)
		end
	end
	local bag = `bag{math.floor(bagTier)}`
	model.back = { id = if Items.list[bag] ~= nil then bag else "bag1", n = 1 }
	return model
end

-- The wheel of a save from before the inventory: owned weapons in shop order.
function Inventory.fromWeapons(owned: { [string]: boolean }?, bagTier: number?): Model
	return Inventory.reconcile({}, owned or {}, bagTier or 1)
end

-- A new save: the starter weapon first on the wheel and the starter supplies at its end.
function Inventory.starting(owned: { [string]: boolean }): Model
	local model = Inventory.fromWeapons(owned, 1)
	local at = Inventory.WHEEL
	for _, id in Items.supplies do
		local n = Items.starter[id]
		if n ~= nil then
			model[`w{at}`] = { id = id, n = n }
			at -= 1
		end
	end
	return model
end

-- Reads saved or received data that may be damaged: unknown items and slots are dropped, counts are clamped, doubles
-- of one-of-a-kind items go, and an item in a slot that no longer takes it moves to a free one.
function Inventory.validate(raw: any): Model
	local model: Model = {}
	if type(raw) ~= "table" then
		return model
	end
	local homeless: { Stack } = {}
	local addresses: { string } = {}
	for address in raw do
		if type(address) == "string" then
			table.insert(addresses, address)
		end
	end
	table.sort(addresses)
	for _, address in addresses do
		local stack = raw[address]
		if type(stack) ~= "table" or type(stack.id) ~= "string" or type(stack.n) ~= "number" then
			continue
		end
		local def = Items.list[stack.id]
		if def == nil or stack.n ~= stack.n or stack.n < 1 then
			continue
		end
		if unique(def) and Inventory.count(model, def.id) > 0 then
			continue
		end
		local clean = { id = def.id, n = math.min(math.floor(stack.n), def.stack) }
		if Inventory.accepts(address, def.id) then
			model[address] = clean
		else
			table.insert(homeless, clean)
		end
	end
	for _, stack in homeless do
		Inventory.add(model, stack.id, stack.n)
	end
	return model
end

function Inventory.copy(model: Model): Model
	local copy: Model = {}
	for address, stack in model do
		copy[address] = { id = stack.id, n = stack.n }
	end
	return copy
end

-- What the worn gear adds up to.
function Inventory.effects(model: Model): {
	armor: number,
	reload: number,
	speed: number,
	quiet: number,
	qteWindow: number,
	qteForgive: number,
}
	local sum = { armor = 0, reload = 1, speed = 1, quiet = 0, qteWindow = 1, qteForgive = 0 }
	for _, slot in Inventory.WORN do
		local stack = model[slot]
		local def = if stack ~= nil then Items.list[stack.id] else nil
		local effect = if def ~= nil then def.effect else nil
		if effect ~= nil then
			sum.armor += effect.armor or 0
			sum.reload *= effect.reload or 1
			sum.speed *= effect.speed or 1
			sum.quiet += effect.quiet or 0
			sum.qteWindow *= effect.qteWindow or 1
			sum.qteForgive += effect.qteForgive or 0
		end
	end
	return sum
end

-- The most armour a player can hold: the plain armour from the shop plus what the worn gear adds.
function Inventory.armorCap(model: Model): number
	return math.min(Weapons.armorCapMax, Weapons.armorMax + Inventory.effects(model).armor)
end

-- The police kit guns a cop of this rank carries.
function Inventory.kit(rank: number): { string }
	local kit = {}
	for _, id in Weapons.policeKit do
		if rank >= Weapons.list[id].rank then
			table.insert(kit, id)
		end
	end
	return kit
end

-- What the wheel shows, by segment. On police duty (kit given) the kit comes first, then the player's own
-- consumables from the wheel; their own guns stay out of sight.
function Inventory.wheelView(model: Model, kit: { string }?): { [number]: WheelEntry }
	local view: { [number]: WheelEntry } = {}
	if kit == nil then
		for i = 1, Inventory.WHEEL do
			local stack = model[`w{i}`]
			if stack ~= nil then
				view[i] = { id = stack.id, n = stack.n, at = `w{i}` }
			end
		end
		return view
	end
	local at = 0
	for _, id in kit do
		at += 1
		view[at] = { id = id, n = 1 }
	end
	for i = 1, Inventory.WHEEL do
		local stack = model[`w{i}`]
		if stack ~= nil and at < Inventory.WHEEL and Items.list[stack.id].kind == "consumable" then
			at += 1
			view[at] = { id = stack.id, n = stack.n, at = `w{i}` }
		end
	end
	return view
end

-- The empty segment that stands for bare hands: the bottom one, else the last empty one, nil when all are full.
function Inventory.fistSlot(view: { [number]: WheelEntry }): number?
	if view[5] == nil then
		return 5
	end
	for i = Inventory.WHEEL, 1, -1 do
		if view[i] == nil then
			return i
		end
	end
	return nil
end

return Inventory
