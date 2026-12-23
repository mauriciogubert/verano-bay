--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Items = loadShared("Config/Items")
	local Weapons = loadShared("Config/Weapons")
	local Economy = loadShared("Config/Economy")
	local Bag = loadShared("Config/Bag")
	local Art = loadShared("Config/Art")
	local Assets = (game:GetService("ReplicatedStorage") :: any).Assets
	local SLOTS = { head = true, face = true, chest = true, arms = true, legs = true, hands = true, feet = true, back = true }

	return {
		["every item is complete and has art"] = function()
			for id, def in Items.list do
				expect.eq(def.id, id, "id")
				assert(#def.name > 0 and #def.lines > 0, `{id} text`)
				assert(
					Art.items[def.icon] ~= nil or Assets.Weapons:FindFirstChild(id) ~= nil or Assets.Gear:FindFirstChild(id) ~= nil,
					`{id} has no picture`
				)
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
		["shop lists hold sellable gear and supplies"] = function()
			local seen: { [string]: boolean } = {}
			for kind, list in { gear = Items.gear, consumable = Items.supplies } do
				for _, id in list do
					assert(not seen[id], `{id} listed twice`)
					seen[id] = true
					expect.eq(Items.list[id].kind, kind, id)
					assert(Items.list[id].price > 0, `{id} is free`)
				end
			end
			for id, def in Items.list do
				assert(seen[id] or (def.kind ~= "gear" and def.kind ~= "consumable"), `{id} is not on sale`)
			end
		end,
		["better armor costs more within a slot"] = function()
			for _, region in { "Head", "Chest", "Arms", "Legs" } do
				for _, a in Items.gear do
					for _, b in Items.gear do
						local ga, gb = Items.list[a].effect.guards, Items.list[b].effect.guards
						if a ~= "vest8" and b ~= "vest8" and ga and gb and Items.list[a].slot == Items.list[b].slot then
							if (ga[region] or 0) > (gb[region] or 0) then
								assert(Items.list[a].price > Items.list[b].price, `{a} against {b}`)
							end
						end
					end
				end
			end
		end,
	}
end

return makeTests()
