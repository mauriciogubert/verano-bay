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
	armor: number?, -- consumable: armour given back to every piece worn
	guards: { [string]: number }?, -- gear: what it soaks up, by region (Logic/Armor), full at the start of a life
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
	slot: string?, -- gear and bags: one of Logic/Inventory.WORN
	icon: string,
	stack: number,
	price: number, -- 0: not sold on its own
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
		lines = { "+25 armor on everything you wear" },
		effect = { armor = 25, cooldown = 1.5 },
	},
} :: { [string]: ItemDef }

-- Worn gear. Models: ServerStorage.Tools.Kit_Gear -> Assets.Gear.<id>.
Items.gear = {} :: { string } -- shop order
local function wear(
	id: string,
	slot: string,
	name: string,
	price: number,
	rarity: string,
	effect: Effect,
	line: string?
)
	local lines = {}
	for _, region in { "Head", "Chest", "Arms", "Legs" } do
		local n = effect.guards and effect.guards[region]
		if n then
			table.insert(lines, `{region} armor {n}`)
		end
	end
	if line then
		table.insert(lines, line)
	end
	Items.list[id] = {
		id = id,
		name = name,
		kind = "gear",
		slot = slot,
		icon = id,
		stack = 1,
		price = price,
		rarity = rarity,
		lines = lines,
		effect = effect,
	}
	table.insert(Items.gear, id)
end
wear("helmet4", "head", "Hard Hat", 300, "common", { guards = { Head = 10 } })
wear("helmet1", "head", "Skate Helmet", 900, "common", { guards = { Head = 15 } })
wear("helmet3", "head", "Riding Helmet", 1500, "uncommon", { guards = { Head = 25 } }, "Hides your face")
wear("helmet8", "head", "Race Helmet", 2200, "uncommon", { guards = { Head = 28 } }, "Hides your face")
wear("helmet5", "head", "Riot Helmet", 4500, "rare", { guards = { Head = 40 } })
wear("helmet2", "head", "Combat Helmet", 6500, "rare", { guards = { Head = 45 } })
wear("helmet6", "head", "Night Ops Helmet", 12000, "epic", { guards = { Head = 50 }, quiet = 0.1 }, "10% quieter")
wear(
	"helmet7",
	"head",
	"Juggernaut Helmet",
	40000,
	"legendary",
	{ guards = { Head = 80 }, speed = 0.97 },
	"3% slower. Hides your face"
)
wear("vest3", "chest", "Stab Vest", 900, "common", { guards = { Chest = 25 } })
wear("vest1", "chest", "Light Vest", 1800, "common", { guards = { Chest = 35 } })
wear("vest5", "chest", "Tactical Rig", 4500, "uncommon", { guards = { Chest = 50 }, reload = 0.95 }, "Reload 5% faster")
wear("vest4", "chest", "Plate Carrier", 7500, "rare", { guards = { Chest = 60 } })
wear("vest9", "chest", "Woodland Carrier", 8000, "rare", { guards = { Chest = 60 }, quiet = 0.1 }, "10% quieter")
wear("vest2", "chest", "Heavy Vest", 12000, "epic", { guards = { Chest = 80 }, speed = 0.98 }, "2% slower")
wear("vest6", "chest", "Riot Suit", 16000, "epic", { guards = { Chest = 90, Arms = 20 }, speed = 0.96 }, "4% slower")
wear("vest8", "chest", "Gold Carrier", 50000, "legendary", { guards = { Chest = 80 } })
wear(
	"vest7",
	"chest",
	"Bomb Suit",
	60000,
	"legendary",
	{ guards = { Chest = 140, Arms = 60 }, speed = 0.85 },
	"15% slower"
)
wear("arms1", "arms", "Elbow Pads", 500, "common", { guards = { Arms = 15 } })
wear("arms2", "arms", "Arm Guards", 2000, "uncommon", { guards = { Arms = 30 } })
wear("arms3", "arms", "Plated Sleeves", 6500, "rare", { guards = { Arms = 50 } })
wear("legs1", "legs", "Knee Pads", 500, "common", { guards = { Legs = 15 } })
wear("legs2", "legs", "Leg Guards", 2000, "uncommon", { guards = { Legs = 30 } })
wear("legs3", "legs", "Plated Greaves", 6500, "rare", { guards = { Legs = 50 } })
wear("gloves1", "hands", "Shooting Gloves", 1200, "uncommon", { reload = 0.9 }, "Reload 10% faster")
wear("gloves2", "hands", "Grip Gloves", 4000, "rare", { qteWindow = 1.25 }, "25% more time on heist jobs")
wear("gloves3", "hands", "Knuckle Gloves", 6000, "rare", { reload = 0.84 }, "Reload 16% faster")
wear("shoes1", "feet", "Running Shoes", 1500, "uncommon", { speed = 1.04 }, "4% faster")
wear("shoes2", "feet", "Soft Boots", 2500, "rare", { quiet = 0.25 }, "25% quieter: guards notice you later")
wear("shoes3", "feet", "Combat Boots", 3000, "rare", { speed = 1.02, quiet = 0.1 }, "2% faster, 10% quieter")
wear(
	"mask6",
	"face",
	"Red Bandana",
	300,
	"common",
	{ qteForgive = 1 },
	"Hides your face. 1 extra mistake on heist jobs"
)
wear(
	"mask7",
	"face",
	"Black Bandana",
	300,
	"common",
	{ qteForgive = 1 },
	"Hides your face. 1 extra mistake on heist jobs"
)
wear(
	"mask10",
	"face",
	"Ski Goggles",
	700,
	"common",
	{ qteForgive = 1 },
	"Hides your face. 1 extra mistake on heist jobs"
)
wear("mask1", "face", "Balaclava", 800, "common", { qteForgive = 1 }, "Hides your face. 1 extra mistake on heist jobs")
wear(
	"mask8",
	"face",
	"Pig Mask",
	2000,
	"uncommon",
	{ qteForgive = 1 },
	"Hides your face. 1 extra mistake on heist jobs"
)
wear(
	"mask3",
	"face",
	"Skull Mask",
	2500,
	"uncommon",
	{ qteForgive = 1 },
	"Hides your face. 1 extra mistake on heist jobs"
)
wear(
	"mask4",
	"face",
	"Hockey Mask",
	3500,
	"rare",
	{ qteForgive = 2 },
	"Hides your face. 2 extra mistakes on heist jobs"
)
wear("mask5", "face", "Gas Mask", 4000, "rare", { qteForgive = 2 }, "Hides your face. 2 extra mistakes on heist jobs")
wear("mask2", "face", "Fox Mask", 5000, "epic", { qteForgive = 2 }, "Hides your face. 2 extra mistakes on heist jobs")
wear("mask9", "face", "Robot Mask", 6000, "epic", { qteForgive = 2 }, "Hides your face. 2 extra mistakes on heist jobs")

Items.supplies = { "bar", "soda", "bandage", "medkit", "plate" }

-- What a new save starts with, besides the starter weapon.
Items.starter = { medkit = 1, bandage = 2, bar = 2 } :: { [string]: number }

local function weaponRarity(def: Weapons.WeaponDef): string
	local price = def.price
	return if price >= 125000
		then "legendary"
		elseif price >= 60000 then "epic"
		elseif price >= 20000 then "rare"
		elseif price >= 5000 then "uncommon"
		else "common"
end

local function weaponLine(def: Weapons.WeaponDef): string
	if def.stun then
		return "Stuns for 3 s"
	end
	if def.pellets > 1 then
		return `{def.damage} x {def.pellets} damage, {def.mag} rounds`
	end
	if def.rocket then
		return `{def.damage} blast damage, {def.mag} rocket`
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
		rarity = weaponRarity(def),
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
