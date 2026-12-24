--!strict
-- ArmoryController: the armory (ShopOpen "Armory" from its prompt). Everything the player owns to fight with, and the eight
-- slots they carry. Pick a slot, pick a weapon, and it is in there; the server checks each move (InventoryService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Art = require(Shared.Config.Art)
local Items = require(Shared.Config.Items)
local Interface = require(Shared.Config.Sounds.Interface)
local Weapons = require(Shared.Config.Weapons)
local Inventory = require(Shared.Logic.Inventory)
local InventoryStore = require(Shared.Util.InventoryStore)
local ItemPicture = require(Shared.Util.ItemPicture)
local Sfx = require(Shared.Util.Sfx)
local Kit = require(script.Parent.Parent.Phone.Kit)
local Counters = require(script.Parent.Parent.Store.Counters)
local ItemInfo = require(script.Parent.Parent.Store.ItemInfo)
local Panel = require(script.Parent.Parent.Store.Panel)

local ACCENT = Color3.fromRGB(94, 200, 255)
local TITLE = "ARMORY"

local ArmoryController = {}

local slot: number? = nil -- the hotbar slot being filled
local chosen: string? = nil
local refusal: string? = nil
local slots: { { button: TextButton, picture: ImageLabel, count: TextLabel, rim: UIStroke } } = {}

local function freeSlot(): number?
	for i = 1, Inventory.WHEEL do
		if InventoryStore.model[`w{i}`] == nil then
			return i
		end
	end
	return nil
end

local function move(from: string, to: string)
	local ok, why = InventoryStore.move(from, to, 0)
	Sfx.flat(if ok then Interface.equip else Interface.denied)
	refusal = if ok then nil else why
	slot = nil
	Panel.refresh()
end

local function detail(id: string)
	local def = Items.list[id]
	local at = Inventory.find(InventoryStore.model, id)
	Panel.clearDetail()
	Panel.picture(id)
	Panel.text(def.name, 24, nil, true)
	if def.kind == "weapon" then
		ItemInfo.weapon(Weapons.list[id])
	else
		ItemInfo.item(def)
	end
	if refusal then
		Panel.text(refusal, 15, Kit.RED)
	end
	if at == nil then
		return
	end
	local stash = Inventory.stashOf(id)
	local carried = Inventory.kindOf(at) == "wheel"
	if carried then
		Panel.action("Put it in the stash", true, function()
			move(at, stash)
		end, true)
	end
	local target = slot or freeSlot()
	if carried and slot and at ~= `w{slot}` then
		Panel.action(`Move to slot {slot}`, true, function()
			move(at, `w{slot}`)
		end)
	elseif InventoryStore.model[stash] ~= nil then
		Panel.action(if target then `Carry in slot {target}` else "Pick a slot below", target ~= nil, function()
			move(stash, `w{target}`)
		end)
	end
end

local function drawSlots()
	if #Panel.footer:GetChildren() == 0 then
		table.clear(slots)
		Kit.text(
			Panel.footer,
			"What you carry (hold Tab)",
			15,
			{ font = Kit.BOLD, color = Kit.SOFT, at = UDim2.fromOffset(4, 6) }
		)
		for i = 1, Inventory.WHEEL do
			local b = Instance.new("TextButton")
			b.Name = `Slot{i}`
			b.Text = ""
			b.BackgroundColor3 = Kit.CARD
			b.Position, b.Size = UDim2.fromOffset(3 + (i - 1) * 74, 32), UDim2.fromOffset(68, 68)
			Kit.round(b, 10)
			local rim = Panel.stroke(b, Kit.LINE, 1.5)
			local picture = Kit.icon(b, nil, UDim2.fromOffset(6, 6), 56)
			Kit.text(b, tostring(i), 13, { font = Kit.HEAVY, color = Kit.SOFT, at = UDim2.fromOffset(6, 2) })
			local count = Kit.text(b, "", 13, {
				font = Kit.HEAVY,
				align = Enum.TextXAlignment.Right,
				at = UDim2.new(0, 0, 1, -20),
				size = UDim2.new(1, -6, 0, 18),
				z = 3,
			})
			b.Activated:Connect(function()
				slot = if slot == i then nil else i
				refusal = nil
				local stack = InventoryStore.model[`w{i}`]
				if slot and stack then
					chosen = stack.id
				end
				Panel.refresh()
			end)
			b.Parent = Panel.footer
			Kit.tapped(b)
			slots[i] = { button = b, picture = picture, count = count, rim = rim }
		end
	end
	for i, s in slots do
		local stack = InventoryStore.model[`w{i}`]
		ItemPicture.set(s.picture, if stack then stack.id else nil)
		s.count.Text = if stack and stack.n > 1 then `x{stack.n}` else ""
		s.rim.Color = if slot == i then ACCENT else Kit.LINE
		s.rim.Thickness = if slot == i then 3 else 1.5
	end
end

local function kindOf(id: string): string
	return if Items.list[id].kind == "consumable" then "supplies" else Weapons.list[id].kind
end

local function fill(tab: string)
	drawSlots()
	local cards: { Panel.Card } = {}
	local ids = table.clone(Weapons.order)
	for _, id in Items.supplies do
		table.insert(ids, id)
	end
	for _, id in ids do
		local n = Inventory.count(InventoryStore.model, id)
		if n > 0 and (tab == "all" or kindOf(id) == tab) then
			local at = Inventory.find(InventoryStore.model, id) :: string
			local carried = Inventory.kindOf(at) == "wheel"
			table.insert(
				cards,
				{
					id = id,
					name = Items.list[id].name,
					note = if n > 1 then `{n} of them` elseif carried then "Carried" else "In the stash",
					noteColor = if carried then ACCENT else Kit.SOFT,
					item = id,
					on = carried,
					tag = if carried then string.sub(at, 2) else nil,
					tap = function()
						chosen = id
						refusal = nil
						Panel.refresh()
					end,
				} :: Panel.Card
			)
		end
	end
	Panel.cards(cards)
	if chosen == nil or Inventory.count(InventoryStore.model, chosen) == 0 then
		chosen = if cards[1] then cards[1].id else nil
	end
	if chosen then
		detail(chosen)
	else
		Panel.clearDetail()
		Panel.text("Nothing here yet. The counter sells it.", 16, Kit.SOFT)
	end
end

function ArmoryController:Start()
	Counters.on("Armory", function()
		slot, chosen, refusal = nil, nil, nil
		local tabs: { Panel.Tab } = { { id = "all", name = "Everything", icon = Art.icons.shield } }
		local face: { [string]: string } = {}
		for _, id in Weapons.order do
			face[Weapons.list[id].kind] = face[Weapons.list[id].kind] or id
		end
		for _, k in Weapons.kinds do
			table.insert(tabs, { id = k.id, name = k.name, item = face[k.id] })
		end
		table.insert(tabs, { id = "supplies", name = "Supplies", item = "medkit" })
		Panel.open({
			title = TITLE,
			icon = Art.icons.shield,
			accent = ACCENT,
			tabs = tabs,
			fill = fill,
			footer = 108,
			sound = Interface.lockerOpen,
		})
	end)
end

return ArmoryController
