--!strict
-- Everything that can sit in an inventory slot: weapons (from Config/Weapons), consumables, worn gear and the bag tiers.
-- `icon` is a key of Art.items. Weapons, gear and bags are one of a kind: a player owns at most one of each.

local Bag = require("./Bag")
local Economy = require("./Economy")
local Weapons = require("./Weapons")

export type Kind = "weapon" | "consumable" | "gear" | "bag"
export type Effect = {
	heal: number?, -- percent of every limb's health, over `seconds` (at once without it)
	limb: boolean?, -- mends one broken arm or leg, picked by the player
	seconds: number?,
	boost: number?, -- sprint speed multiplier for `seconds`
	armor: number?, -- consumable: armour added; gear: armour capacity, given full once per life
	reload: number?, -- reload time multiplier
	speed: number?, -- walk and sprint multiplier
	quiet: number?, -- guards notice you from this fraction less far away
	qteWindow: number?, -- timing windows of quick-time events x this
	qteForgive: number?, -- extra mistakes forgiven in quick-time events
	cooldown: number?, -- seconds before the next consumable
}
export type ItemDef = {
	id: string,
	name: string,
	kind: Kind,
	slot: string?, -- gear and bags: head, face, chest, hands, feet or back
	icon: string,
	stack: number,
	price: number, -- 0: not sold on its own
	rank: number?, -- rank needed to buy
	rarity: string, -- a key of Items.rarity
	lines: { string }, -- tooltip
	effect: Effect?,
}

local Items = {}

Items.rarity = {
	common = Color3.fromRGB(255, 255, 255),
	uncommon = Color3.fromRGB(255, 255, 85),
	rare = Color3.fromRGB(85, 255, 255),
	epic = Color3.fromRGB(255, 85, 255),
	legendary = Color3.fromRGB(255, 170, 0),
} :: { [string]: Color3 }

Items.list = {
	medkit = {
		id = "medkit",
		name = "Medkit",
		kind = "consumable",
		icon = "medkit",
		stack = 5,
		price = 350,
		rarity = "uncommon",
		lines = { "Heals every limb, broken ones too" },
		effect = { heal = 100, seconds = 3, cooldown = 4 },
	},
	bandage = {
		id = "bandage",
		name = "Bandage",
		kind = "consumable",
		icon = "bandage",
		stack = 10,
		price = 120,
		rarity = "common",
		lines = { "Mends one broken arm or leg" },
		effect = { limb = true, cooldown = 1.5 },
	},
	bar = {
		id = "bar",
		name = "Energy Bar",
		kind = "consumable",
		icon = "bar",
		stack = 10,
		price = 60,
		rarity = "common",
		lines = { "+20% health in every limb" },
		effect = { heal = 20, cooldown = 1.5 },
	},
	soda = {
		id = "soda",
		name = "Soda",
		kind = "consumable",
		icon = "soda",
		stack = 10,
		price = 80,
		rarity = "common",
		lines = { "+20% sprint speed for 15 s" },
		effect = { boost = 1.2, seconds = 15, cooldown = 1.5 },
	},
	plate = {
		id = "plate",
		name = "Armor Plate",
		kind = "consumable",
		icon = "plate",
		stack = 5,
		price = 500,
		rarity = "uncommon",
		lines = { "+25 armor, up to your capacity" },
		effect = { armor = 25, cooldown = 1.5 },
	},
	helmet1 = {
		id = "helmet1",
		name = "Riding Helmet",
		kind = "gear",
		slot = "head",
		icon = "helmet1",
		stack = 1,
		price = 900,
		rarity = "common",
		lines = { "+10 armor capacity" },
		effect = { armor = 10 },
	},
	helmet2 = {
		id = "helmet2",
		name = "Combat Helmet",
		kind = "gear",
		slot = "head",
		icon = "helmet2",
		stack = 1,
		price = 3500,
		rarity = "rare",
		lines = { "+20 armor capacity" },
		effect = { armor = 20 },
	},
	vest1 = {
		id = "vest1",
		name = "Light Vest",
		kind = "gear",
		slot = "chest",
		icon = "vest1",
		stack = 1,
		price = 1800,
		rarity = "uncommon",
		lines = { "+30 armor capacity" },
		effect = { armor = 30 },
	},
	vest2 = {
		id = "vest2",
		name = "Heavy Vest",
		kind = "gear",
		slot = "chest",
		icon = "vest2",
		stack = 1,
		price = 7500,
		rarity = "epic",
		lines = { "+60 armor capacity" },
		effect = { armor = 60 },
	},
	gloves1 = {
		id = "gloves1",
		name = "Shooting Gloves",
		kind = "gear",
		slot = "hands",
		icon = "gloves1",
		stack = 1,
		price = 1200,
		rarity = "uncommon",
		lines = { "Reload 10% faster" },
		effect = { reload = 0.9 },
	},
	gloves2 = {
		id = "gloves2",
		name = "Grip Gloves",
		kind = "gear",
		slot = "hands",
		icon = "gloves2",
		stack = 1,
		price = 4000,
		rarity = "rare",
		lines = { "25% more time on heist jobs" },
		effect = { qteWindow = 1.25 },
	},
	shoes1 = {
		id = "shoes1",
		name = "Running Shoes",
		kind = "gear",
		slot = "feet",
		icon = "shoes1",
		stack = 1,
		price = 1500,
		rarity = "uncommon",
		lines = { "+4% walk and sprint speed" },
		effect = { speed = 1.04 },
	},
	shoes2 = {
		id = "shoes2",
		name = "Soft Boots",
		kind = "gear",
		slot = "feet",
		icon = "shoes2",
		stack = 1,
		price = 2500,
		rarity = "rare",
		-- The game has no fall damage, so these are quiet instead.
		lines = { "25% quieter: guards notice you later" },
		effect = { quiet = 0.25 },
	},
	mask1 = {
		id = "mask1",
		name = "Balaclava",
		kind = "gear",
		slot = "face",
		icon = "mask1",
		stack = 1,
		price = 800,
		rarity = "common",
		lines = { "1 extra mistake on heist jobs" },
		effect = { qteForgive = 1 },
	},
	mask2 = {
		id = "mask2",
		name = "Fox Mask",
		kind = "gear",
		slot = "face",
		icon = "mask2",
		stack = 1,
		price = 5000,
		rarity = "epic",
		lines = { "2 extra mistakes on heist jobs" },
		effect = { qteForgive = 2 },
	},
} :: { [string]: ItemDef }

-- Shop order.
Items.gear = { "helmet1", "helmet2", "vest1", "vest2", "gloves1", "gloves2", "shoes1", "shoes2", "mask1", "mask2" }
Items.supplies = { "bar", "soda", "bandage", "medkit", "plate" }

-- What a new save starts with, besides the starter weapon.
Items.starter = { medkit = 1, bandage = 2, bar = 2 } :: { [string]: number }

local WEAPON_RARITY = {
	P9 = "common",
	STUN = "common",
	RV6 = "uncommon",
	FRAG = "uncommon",
	MX = "rare",
	R12 = "rare",
	K7 = "epic",
	SR1 = "legendary",
} :: { [string]: string }

local function weaponLine(def: Weapons.WeaponDef): string
	if def.stun then
		return "Stuns for 3 s"
	end
	if def.pellets > 1 then
		return `{def.damage} x {def.pellets} damage, {def.mag} rounds`
	end
	return if def.class == "grenade" then `{def.damage} blast damage` else `{def.damage} damage, {def.mag} rounds`
end

for id, def in Weapons.list do
	Items.list[id] = {
		id = id,
		name = def.name,
		kind = "weapon",
		icon = id,
		stack = 1,
		price = def.price,
		rank = def.rank,
		rarity = WEAPON_RARITY[id] or "common",
		lines = { weaponLine(def) },
	}
end

local BAG_NAMES = { "Duffel Bag", "Large Duffel", "Gold Line Duffel" }
local BAG_RARITY = { "common", "rare", "legendary" }
for tier, cap in Bag.caps do
	local id = `bag{tier}`
	Items.list[id] = {
		id = id,
		name = BAG_NAMES[tier] or id,
		kind = "bag",
		slot = "back",
		icon = id,
		stack = 1,
		price = Economy.bagTierPrices[tier] or 0,
		rarity = BAG_RARITY[tier] or "common",
		lines = { `Carries ${cap // 1000},{string.format("%03d", cap % 1000)} of heist cash` },
	}
end

return Items
