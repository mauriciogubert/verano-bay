--!strict
-- Pure inventory rules. A model is a map from slot address to stack:
--   "w1".."w8" the hotbar (the weapon wheel): all a player carries,
--   the worn slots head, face, chest, arms, hands, legs, feet and back, and
--   "s:<item id>" the stash: everything else they own. It is only reached at an armory (hotbar) or a closet (worn).
-- The same table is saved as it is (string keys only), sent to the client, and changed by the server.
-- Weapons, gear and bags are one of a kind. The back slot always shows the player's bag tier and never moves.
-- A stack with loose = true is a gun that is carried but not owned (taken off a body, or picked up). It lives on the
-- hotbar only: never in the stash, and it is gone with the life or the visit (Inventory.dropLoose).

local Items = require("../Config/Items")
local Weapons = require("../Config/Weapons")

export type Stack = { id: string, n: number, loose: boolean? }
export type Model = { [string]: Stack }
-- at: the slot it lives in (nil for a police kit gun). loose: carried, not owned.
export type WheelEntry = { id: string, n: number, at: string?, loose: boolean? }

local Inventory = {}

Inventory.WHEEL = 8
Inventory.WORN = { "head", "face", "chest", "arms", "hands", "legs", "feet", "back" }
Inventory.STASH_STACK = 99 -- of one consumable

Inventory.slots = {} :: { string } -- the fixed addresses, in reading order
local kinds: { [string]: string } = {}
for i = 1, Inventory.WHEEL do
	table.insert(Inventory.slots, `w{i}`)
	kinds[`w{i}`] = "wheel"
end
for _, slot in Inventory.WORN do
	table.insert(Inventory.slots, slot)
	kinds[slot] = "worn"
end

-- Where an item lies in the stash.
function Inventory.stashOf(id: string): string
	return "s:" .. id
end

-- "stash", "wheel", "worn" or nil for an address that does not exist.
function Inventory.kindOf(address: string): string?
	if string.sub(address, 1, 2) == "s:" then
		return if Items.list[string.sub(address, 3)] ~= nil then "stash" else nil
	end
	return kinds[address]
end

-- May this item lie in this slot?
function Inventory.accepts(address: string, id: string): boolean
	local def = Items.list[id]
	local kind = Inventory.kindOf(address)
	if def == nil or kind == nil then
		return false
	end
	if kind == "worn" then
		return def.slot == address
	end
	if def.kind == "bag" then
		return false
	end
	return if kind == "stash" then address == Inventory.stashOf(id) else def.kind ~= "gear"
end

-- The most of an item one slot holds.
function Inventory.stackAt(address: string, id: string): number
	local def = Items.list[id]
	return if def.stack > 1 and Inventory.kindOf(address) == "stash" then Inventory.STASH_STACK else def.stack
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

-- The first slot holding this item: carried, worn, stashed.
function Inventory.find(model: Model, id: string): string?
	for _, address in Inventory.slots do
		local stack = model[address]
		if stack ~= nil and stack.id == id then
			return address
		end
	end
	return if model[Inventory.stashOf(id)] ~= nil then Inventory.stashOf(id) else nil
end

-- Is it on the hotbar?
function Inventory.carries(model: Model, id: string): boolean
	local at = Inventory.find(model, id)
	return at ~= nil and Inventory.kindOf(at) == "wheel"
end

-- Is this gun carried without being owned?
function Inventory.isLoose(model: Model, id: string): boolean
	local at = Inventory.find(model, id)
	local stack = if at ~= nil then model[at] else nil
	return stack ~= nil and stack.loose == true
end

-- Puts a gun that is not owned on a free hotbar slot. Returns the slot, or nil when there is none or they have one.
function Inventory.addLoose(model: Model, id: string): string?
	local def = Items.list[id]
	if def == nil or def.kind ~= "weapon" or Inventory.count(model, id) > 0 then
		return nil
	end
	for i = 1, Inventory.WHEEL do
		local address = `w{i}`
		if model[address] == nil then
			model[address] = { id = id, n = 1, loose = true }
			return address
		end
	end
	return nil
end

-- Takes every loose gun away. Returns which.
function Inventory.dropLoose(model: Model): { string }
	local gone: { string } = {}
	for address, stack in Inventory.copy(model) do
		if stack.loose then
			model[address] = nil
			table.insert(gone, stack.id)
		end
	end
	table.sort(gone)
	return gone
end

-- Where new things go: gear to the stash, the rest onto the hotbar first.
local function searchOrder(def: Items.ItemDef): { string }
	local order = {}
	if def.kind ~= "gear" then
		for i = 1, Inventory.WHEEL do
			table.insert(order, `w{i}`)
		end
	end
	table.insert(order, Inventory.stashOf(def.id))
	return order
end

-- How many more of this item fit.
function Inventory.room(model: Model, id: string): number
	local def = Items.list[id]
	if def == nil or def.kind == "bag" then
		return 0
	end
	if unique(def) then
		return if Inventory.count(model, id) > 0 then 0 else 1
	end
	local room = 0
	for _, address in searchOrder(def) do
		local stack = model[address]
		if stack == nil then
			room += Inventory.stackAt(address, id)
		elseif stack.id == id then
			room += math.max(0, Inventory.stackAt(address, id) - stack.n)
		end
	end
	return room
end

-- Adds n of an item: tops up stacks it already has, then opens new ones. Returns how many did not fit.
function Inventory.add(model: Model, id: string, n: number): number
	local def = Items.list[id]
	if def == nil or n <= 0 then
		return math.max(0, n)
	end
	local todo = math.min(math.floor(n), Inventory.room(model, id))
	local left = math.floor(n) - todo
	for pass = 1, 2 do
		for _, address in searchOrder(def) do
			local stack = model[address]
			if todo > 0 and pass == 1 and Inventory.kindOf(address) == "wheel" and stack ~= nil and stack.id == id then
				local put = math.min(todo, math.max(0, Inventory.stackAt(address, id) - stack.n))
				stack.n += put
				todo -= put
			elseif todo > 0 and pass == 2 and (stack == nil or stack.id == id) then
				local have = if stack ~= nil then stack.n else 0
				local put = math.min(todo, math.max(0, Inventory.stackAt(address, id) - have))
				if put > 0 then
					model[address] = { id = id, n = have + put }
					todo -= put
				end
			end
		end
	end
	return left + todo
end

-- Takes up to n of an item: from the hotbar's last slots first, then what is worn, then the stash. Returns how many.
function Inventory.remove(model: Model, id: string, n: number): number
	local todo = math.max(0, math.floor(n))
	local taken = 0
	local function take(address: string)
		local stack = model[address]
		if todo > 0 and stack ~= nil and stack.id == id then
			local some = math.min(todo, stack.n)
			stack.n -= some
			todo -= some
			taken += some
			if stack.n <= 0 then
				model[address] = nil
			end
		end
	end
	for i = Inventory.WHEEL, 1, -1 do
		take(`w{i}`)
	end
	for _, slot in Inventory.WORN do
		take(slot)
	end
	take(Inventory.stashOf(id))
	return taken
end

-- Moves n (nil or 0: the whole stack) from one slot to another: into an empty slot, onto the same item, or as a swap when
-- the whole stack moves. Something in the way goes back where the other came from, or to the stash.
-- Returns whether anything changed, and why not.
function Inventory.move(model: Model, from: string, to: string, n: number?): (boolean, string?)
	local a = model[from]
	if a == nil or from == to or Inventory.kindOf(to) == nil then
		return false, "nothing to move"
	end
	if from == "back" or to == "back" then
		return false, "your bag stays on your back"
	end
	if not Inventory.accepts(to, a.id) then
		return false, "it does not go there"
	end
	if a.loose and Inventory.kindOf(to) ~= "wheel" then
		return false, "that gun isn't yours to keep"
	end
	local amount = if n == nil or n <= 0 then a.n else math.min(math.floor(n), a.n)
	amount = math.min(amount, Inventory.stackAt(to, a.id))
	if amount < 1 then
		return false, "nothing to move"
	end
	local function lift(count: number)
		a.n -= count
		if a.n <= 0 then
			model[from] = nil
		end
	end
	local b = model[to]
	if b ~= nil and b.id ~= a.id then
		if Inventory.accepts(from, b.id) then
			if amount < a.n then
				return false, "that slot is taken"
			end
			model[from], model[to] = b, a
			return true, nil
		end
		if b.loose then
			return false, "the gun in that slot isn't yours to keep"
		end
		local home = Inventory.stashOf(b.id)
		local there = model[home]
		local have = if there ~= nil then there.n else 0
		if have + b.n > Inventory.stackAt(home, b.id) then
			return false, "your stash is full of those"
		end
		model[home] = { id = b.id, n = have + b.n }
		model[to] = { id = a.id, n = amount }
		lift(amount)
		return true, nil
	end
	if b == nil then
		model[to] = { id = a.id, n = amount, loose = a.loose }
		lift(amount)
		return true, nil
	end
	local put = math.min(amount, Inventory.stackAt(to, a.id) - b.n)
	if put <= 0 then
		return false, "that stack is full"
	end
	b.n += put
	lift(put)
	return true, nil
end

-- One click: from the stash gear is put on and the rest goes into a free hotbar slot; anything else goes to the stash.
function Inventory.quickMove(model: Model, from: string): (boolean, string?)
	local a = model[from]
	if a == nil or from == "back" then
		return false, "nothing to move"
	end
	if Inventory.kindOf(from) ~= "stash" then
		return Inventory.move(model, from, Inventory.stashOf(a.id))
	end
	local def = Items.list[a.id]
	if def.kind == "gear" then
		return Inventory.move(model, from, def.slot :: string)
	end
	local moved = false
	for i = 1, Inventory.WHEEL do
		local stack = model[`w{i}`]
		if model[from] ~= nil and stack ~= nil and stack.id == def.id and stack.n < def.stack then
			moved = Inventory.move(model, from, `w{i}`) or moved
		end
	end
	if moved then
		return true, nil
	end
	for i = 1, Inventory.WHEEL do
		if model[`w{i}`] == nil then
			return Inventory.move(model, from, `w{i}`)
		end
	end
	return false, "your eight slots are full"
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

-- Makes the model agree with what the save owns: every owned weapon is in it once, no other weapon is but the loose
-- ones (bought, a loose gun becomes an owned one where it lies), and the back slot shows the bag tier. A new weapon
-- takes a free hotbar slot, or goes to the stash.
function Inventory.reconcile(model: Model, owned: { [string]: boolean }, bagTier: number): Model
	for address, stack in Inventory.copy(model) do
		local def = Items.list[stack.id]
		if def ~= nil and def.kind == "weapon" then
			if owned[def.id] == true then
				model[address].loose = nil
			elseif not stack.loose then
				model[address] = nil
			end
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
		local clean: Stack = { id = def.id, n = math.floor(stack.n) }
		if stack.loose == true then
			if def.kind ~= "weapon" or Inventory.kindOf(address) ~= "wheel" then
				continue
			end
			clean.loose = true
		end
		if Inventory.accepts(address, def.id) then
			clean.n = math.min(clean.n, Inventory.stackAt(address, def.id))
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
		copy[address] = { id = stack.id, n = stack.n, loose = stack.loose }
	end
	return copy
end

-- What the worn gear adds up to. guards: armour by region (Logic/Armor).
function Inventory.effects(model: Model): {
	guards: { [string]: number },
	reload: number,
	speed: number,
	quiet: number,
	qteWindow: number,
	qteForgive: number,
}
	local sum = {
		guards = { Head = 0, Chest = 0, Arms = 0, Legs = 0 } :: { [string]: number },
		reload = 1,
		speed = 1,
		quiet = 0,
		qteWindow = 1,
		qteForgive = 0,
	}
	for _, slot in Inventory.WORN do
		local stack = model[slot]
		local def = if stack ~= nil then Items.list[stack.id] else nil
		local effect = if def ~= nil then def.effect else nil
		if effect ~= nil then
			for region, n in effect.guards or {} :: { [string]: number } do
				sum.guards[region] += n
			end
			sum.reload *= effect.reload or 1
			sum.speed *= effect.speed or 1
			sum.quiet += effect.quiet or 0
			sum.qteWindow *= effect.qteWindow or 1
			sum.qteForgive += effect.qteForgive or 0
		end
	end
	return sum
end

-- The police kit guns, in wheel order.
function Inventory.kit(): { string }
	return table.clone(Weapons.policeKit)
end

-- What the wheel shows, by segment. On police duty (kit given) the kit comes first, then the player's own
-- consumables from the wheel; their own guns stay out of sight.
function Inventory.wheelView(model: Model, kit: { string }?): { [number]: WheelEntry }
	local view: { [number]: WheelEntry } = {}
	if kit == nil then
		for i = 1, Inventory.WHEEL do
			local stack = model[`w{i}`]
			if stack ~= nil then
				view[i] = { id = stack.id, n = stack.n, at = `w{i}`, loose = stack.loose }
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
