--!strict
-- What lies in the pockets of the dead (Logic/Loot rolls it, LootService hands it over), and what dropped things do.
-- Cash stays small next to every job in the city: a corner store pays 600 to 1,100.

-- An item of Config/Items: how likely, and how many.
export type Chance = { id: string, chance: number, min: number, max: number }
-- mags: rounds for the gun they held, in magazines of it.
export type Pockets = {
	name: string, -- what the prompt calls them
	cashChance: number,
	cash: { number }, -- least and most
	items: { Chance },
	mags: { number }?,
}

local Loot = {}

-- By the kit they wear (server Util/Loadout.KITS), "clerk", or "civilian" for everybody else.
Loot.pockets = {
	civilian = {
		name = "Body",
		cashChance = 0.85,
		cash = { 5, 45 },
		items = {
			{ id = "bar", chance = 0.3, min = 1, max = 2 },
			{ id = "soda", chance = 0.25, min = 1, max = 1 },
			{ id = "bandage", chance = 0.06, min = 1, max = 1 },
		},
	},
	clerk = {
		name = "Body",
		cashChance = 1,
		cash = { 15, 60 },
		items = {
			{ id = "bar", chance = 0.45, min = 1, max = 2 },
			{ id = "soda", chance = 0.45, min = 1, max = 2 },
		},
	},
	officer = {
		name = "Officer",
		cashChance = 0.9,
		cash = { 15, 70 },
		mags = { 1, 3 },
		items = {
			{ id = "bandage", chance = 0.35, min = 1, max = 2 },
			{ id = "bar", chance = 0.25, min = 1, max = 1 },
			{ id = "plate", chance = 0.12, min = 1, max = 1 },
		},
	},
	patrol = {
		name = "Officer",
		cashChance = 0.9,
		cash = { 15, 70 },
		mags = { 1, 2 },
		items = {
			{ id = "bandage", chance = 0.4, min = 1, max = 2 },
			{ id = "soda", chance = 0.2, min = 1, max = 1 },
			{ id = "plate", chance = 0.18, min = 1, max = 1 },
		},
	},
	swat = {
		name = "SWAT officer",
		cashChance = 0.7,
		cash = { 10, 60 },
		mags = { 1, 3 },
		items = {
			{ id = "plate", chance = 0.45, min = 1, max = 1 },
			{ id = "bandage", chance = 0.45, min = 1, max = 2 },
			{ id = "medkit", chance = 0.15, min = 1, max = 1 },
		},
	},
	soldier = {
		name = "Soldier",
		cashChance = 0.6,
		cash = { 10, 50 },
		mags = { 1, 2 },
		items = {
			{ id = "plate", chance = 0.45, min = 1, max = 1 },
			{ id = "medkit", chance = 0.25, min = 1, max = 1 },
			{ id = "bandage", chance = 0.4, min = 1, max = 3 },
			{ id = "bar", chance = 0.35, min = 1, max = 2 },
		},
	},
} :: { [string]: Pockets }

-- Searching a body.
Loot.holdSeconds = 1.1
Loot.reach = 7 -- studs the prompt shows from
Loot.maxBodies = 30 -- lying about at once; the oldest goes first

-- The ambient crowd lives on the clients, so the server only has their word for where a body lies. These keep that word
-- from being worth anything: a few at once, then one every so often, and only after a hurt citizen was reported.
Loot.citizen = {
	burst = 4,
	every = 15, -- seconds
	atOnce = 4, -- waiting to be searched, per player
	seconds = 42, -- until the marker goes, just before the body does
	range = 250, -- studs from the player
	hurtWithin = 8, -- seconds since their last CitizenHurt
}

-- Things on the ground.
Loot.pickup = {
	seconds = 180,
	perPlayer = 6, -- one player's oldest goes first
	total = 60,
	reach = 7,
	throw = 3.2, -- studs in front of whoever drops it
}

return Loot
