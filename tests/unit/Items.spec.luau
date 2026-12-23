--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Items = loadShared("Config/Items")
	local Weapons = loadShared("Config/Weapons")
	local Economy = loadShared("Config/Economy")
	local Bag = loadShared("Config/Bag")
	local Art = loadShared("Config/Art")
	local SLOTS = { head = true, face = true, chest = true, hands = true, feet = true, back = true }

	return {
		["every item is complete and has art"] = function()
			for id, def in Items.list do
				expect.eq(def.id, id, "id")
				assert(#def.name > 0 and #def.lines > 0, `{id} text`)
				assert(Art.items[def.icon] ~= nil, `{id} has no icon`)
				assert(Items.rarity[def.rarity] ~= nil, `{id} rarity`)
				assert(def.stack >= 1 and def.price >= 0, `{id} numbers`)
				assert(#id <= 12, `{id} is too long for BuyItem`)
				local worn = def.kind == "gear" or def.kind == "bag"
				expect.eq(def.slot ~= nil, worn, `{id} slot`)
				assert(not worn or SLOTS[def.slot], `{id} slot name`)
				assert(def.kind == "consumable" or def.stack == 1, `{id} stacks`)
				assert((def.kind ~= "consumable" and def.kind ~= "gear") or def.effect ~= nil, `{id} effect`)
			end
		end,
		["weapons and bags mirror their own configs"] = function()
			for id, def in Weapons.list do
				expect.eq(Items.list[id].price, def.price, id)
				expect.eq(Items.list[id].rank, def.rank, id)
			end
			expect.deepEq(Bag.caps, { 12000, 25000, 50000 })
			for tier in Bag.caps do
				expect.eq(Items.list[`bag{tier}`].price, Economy.bagTierPrices[tier], `bag{tier}`)
			end
			expect.deepEq(Items.list.bag1.lines, { "Carries $12,000 of heist cash" })
		end,
		["shop lists hold sellable gear and supplies at the agreed prices"] = function()
			local prices = {
				bar = 60,
				soda = 80,
				medkit = 350,
				bandage = 120,
				plate = 500,
				helmet1 = 900,
				helmet2 = 3500,
				vest1 = 1800,
				vest2 = 7500,
				gloves1 = 1200,
				gloves2 = 4000,
				shoes1 = 1500,
				shoes2 = 2500,
				mask1 = 800,
				mask2 = 5000,
			}
			local n = 0
			for kind, list in { gear = Items.gear, consumable = Items.supplies } do
				for _, id in list do
					n += 1
					expect.eq(Items.list[id].kind, kind, id)
					expect.eq(Items.list[id].price, prices[id], id)
				end
			end
			expect.eq(n, 15, "all listed")
		end,
		["the best armour set reaches the total cap"] = function()
			local best: { [string]: number } = {}
			for _, id in Items.gear do
				local def = Items.list[id]
				best[def.slot] = math.max(best[def.slot] or 0, def.effect.armor or 0)
			end
			local sum = Weapons.armorMax
			for _, armor in best do
				sum += armor
			end
			expect.eq(sum, Weapons.armorCapMax)
		end,
	}
end

return makeTests()
