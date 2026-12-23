--!strict
-- ShopController: the gun store's counter (ShopOpen from its prompt). Guns by kind, armor by body part, supplies. Every
-- button sends a purchase that the server checks again (distance, rank, ownership, cash).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Art = require(Shared.Config.Art)
local Config = require(Shared.Config.Weapons)
local Economy = require(Shared.Config.Economy)
local Items = require(Shared.Config.Items)
local Inventory = require(Shared.Logic.Inventory)
local InventoryStore = require(Shared.Util.InventoryStore)
local Net = require(Shared.Net.Net)
local Kit = require(script.Parent.Parent.Phone.Kit)
local Panel = require(script.Parent.Parent.Store.Panel)
local Counters = require(script.Parent.Parent.Store.Counters)
local ItemInfo = require(script.Parent.Parent.Store.ItemInfo)

local ACCENT = Color3.fromRGB(255, 158, 56)

local ShopController = {}

local player = Players.LocalPlayer
local chosen: { [string]: string } = {} -- tab -> card

-- Armor tabs: which slots each shows.
local GEAR = {
	{ id = "head", name = "Helmets", item = "helmet2", slots = { "head" } },
	{ id = "chest", name = "Vests", item = "vest4", slots = { "chest" } },
	{ id = "limbs", name = "Arms and legs", item = "legs3", slots = { "arms", "legs" } },
	{ id = "wear", name = "Gloves, shoes", item = "shoes3", slots = { "hands", "feet" } },
	{ id = "face", name = "Masks", item = "mask3", slots = { "face" } },
}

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

local function cash(): number
	return (player:GetAttribute("Cash") :: number?) or 0
end

local function rank(): number
	return (player:GetAttribute("Rank") :: number?) or 1
end

local function whereIs(id: string): string
	local at = Inventory.find(InventoryStore.model, id)
	local kind = at and Inventory.kindOf(at)
	return if kind == "wheel" then "Carried" elseif kind == "worn" then "Worn" else "In the stash"
end

local function gunDetail(id: string)
	local def = Config.list[id]
	local have = owned()[id] == true
	Panel.clearDetail()
	Panel.picture(id)
	Panel.text(def.name, 24, nil, true)
	ItemInfo.weapon(def)
	if not have then
		if rank() < def.rank then
			Panel.action(`Reach rank {def.rank}`, false, function() end)
		else
			Panel.action(
				if def.price == 0 then "Take it" else `Buy for {Kit.cash(def.price)}`,
				cash() >= def.price,
				function()
					Net.fireServer("BuyWeapon", id)
				end
			)
		end
		return
	end
	local restock = def.restock
	local packs = if restock then restock.packs else Config.ammoPacks
	for i = #packs, 1, -1 do
		local count = packs[i]
		local cost = count * (if restock then restock.price else Config.ammoPrice)
		Panel.action(
			`+{count} {if restock then "more" else "rounds"}   {Kit.cash(cost)}`,
			cash() >= cost,
			function()
				Net.fireServer("BuyAmmo", id, count)
			end,
			true
		)
	end
	local tool = InventoryStore.tool(id)
	local total = tool and tool:GetAttribute("Total")
	Panel.text(
		if type(total) == "number" then `You carry {total} rounds for it` else "Yours. It waits at the armory",
		15,
		ACCENT
	)
end

local function itemDetail(id: string)
	local def = Items.list[id]
	Panel.clearDetail()
	Panel.picture(id)
	Panel.text(def.name, 24, nil, true)
	ItemInfo.item(def)
	if def.kind == "gear" and InventoryStore.has(id) then
		Panel.action(whereIs(id), false, function() end)
	else
		Panel.action(`Buy for {Kit.cash(def.price)}`, cash() >= def.price, function()
			Net.fireServer("BuyItem", id)
		end)
		if def.kind == "consumable" then
			Panel.text(`You have {Inventory.count(InventoryStore.model, id)}`, 15, ACCENT)
		end
	end
end

local function bagTier(): number
	return if InventoryStore.has("bag3") then 3 elseif InventoryStore.has("bag2") then 2 else 1
end

local function serviceDetail(id: string)
	Panel.clearDetail()
	if id == "repair" then
		Panel.picture("plate")
		Panel.text("Armor repair", 24, nil, true)
		Panel.text("Everything you wear is made whole again: helmet, vest, arms and legs.", 16, Kit.SOFT)
		Panel.action(`Repair for {Kit.cash(Config.armorPrice)}`, cash() >= Config.armorPrice, function()
			Net.fireServer("BuyArmor")
		end)
	else
		local tier = bagTier()
		local price = Economy.bagTierPrices[tier + 1]
		Panel.picture(`bag{math.min(3, tier + 1)}`)
		Panel.text("Bigger heist bag", 24, nil, true)
		Panel.text("Carry more loot out of every robbery.", 16, Kit.SOFT)
		Panel.action(
			if price then `Buy for {Kit.cash(price)}` else "You have the biggest",
			price ~= nil and cash() >= price,
			function()
				Net.fireServer("BuyBagTier")
			end
		)
	end
end

local function show(tab: string, id: string)
	chosen[tab] = id
	if id == "repair" or id == "bag" then
		serviceDetail(id)
	elseif Config.list[id] then
		gunDetail(id)
	else
		itemDetail(id)
	end
end

local function itemCard(tab: string, id: string): Panel.Card
	local def = Items.list[id]
	local have = def.kind == "gear" and InventoryStore.has(id)
	return {
		id = id,
		name = def.name,
		note = if have then whereIs(id) else Kit.cash(def.price),
		noteColor = if have then ACCENT elseif cash() >= def.price then Kit.GREEN else Kit.SOFT,
		item = id,
		on = have,
		tap = function()
			show(tab, id)
		end,
	}
end

local function fill(tab: string)
	local cards: { Panel.Card } = {}
	if tab == "supplies" then
		for _, id in Items.supplies do
			table.insert(cards, itemCard(tab, id))
		end
		table.insert(cards, {
			id = "repair",
			name = "Armor repair",
			note = Kit.cash(Config.armorPrice),
			icon = Art.icons.hammer,
			tap = function()
				show(tab, "repair")
			end,
		})
		local price = Economy.bagTierPrices[bagTier() + 1]
		table.insert(cards, {
			id = "bag",
			name = "Heist bag",
			note = if price then Kit.cash(price) else "Biggest one",
			icon = Art.items[`bag{math.min(3, bagTier() + 1)}`],
			tap = function()
				show(tab, "bag")
			end,
		})
	else
		local slots
		for _, g in GEAR do
			if g.id == tab then
				slots = g.slots
			end
		end
		if slots then
			for _, id in Items.gear do
				if table.find(slots, Items.list[id].slot :: string) then
					table.insert(cards, itemCard(tab, id))
				end
			end
		else
			local have = owned()
			for _, id in Config.order do
				local def = Config.list[id]
				if def.kind == tab then
					local locked = rank() < def.rank and not have[id]
					table.insert(cards, {
						id = id,
						name = def.name,
						note = if have[id]
							then whereIs(id)
							elseif locked then `Rank {def.rank}`
							elseif def.price == 0 then "Free"
							else Kit.cash(def.price),
						noteColor = if have[id]
							then ACCENT
							elseif not locked and cash() >= def.price then Kit.GREEN
							else Kit.SOFT,
						item = id,
						on = have[id],
						dim = locked,
						tap = function()
							show(tab, id)
						end,
					} :: Panel.Card)
				end
			end
		end
	end
	Panel.cards(cards)
	show(tab, chosen[tab] or cards[1].id)
end

function ShopController:Start()
	Counters.on("GunShop", function()
		local tabs: { Panel.Tab } = {}
		local face: { [string]: string } = {}
		for _, id in Config.order do
			face[Config.list[id].kind] = face[Config.list[id].kind] or id
		end
		for _, k in Config.kinds do
			table.insert(tabs, { id = k.id, name = k.name, item = face[k.id] })
		end
		for _, g in GEAR do
			table.insert(tabs, { id = g.id, name = g.name, item = g.item })
		end
		table.insert(tabs, { id = "supplies", name = "Supplies", item = "medkit" })
		Panel.open({ title = "BULLET BARN", icon = Art.icons.gun, accent = ACCENT, tabs = tabs, fill = fill })
	end)
	for _, attribute in { "OwnedWeapons", "Rank" } do
		player:GetAttributeChangedSignal(attribute):Connect(Panel.refresh)
	end
	InventoryStore.changed:Connect(Panel.refresh)
end

return ShopController
