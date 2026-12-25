--!strict
-- Economy config v1 (GAME_PROMPT 7.5, 7.8): starting state and every price, fee and
-- payout that isn't a car or weapon price (those live in Config/Vehicles and
-- Config/Weapons). Analytics transaction types per EconomyService reason are here too.
return {
	version = 1,
	startingCash = 2500,
	startingGarageSlots = 12,
	starterCarModelId = "KaitoMino",
	starterWeapon = "P9",
	debugGrant = 100,
	maxGrant = 10000000,

	hospitalFee = 250,
	bagTierPrices = { 0, 20000, 75000 }, -- by tier; tier 1 is the default bag
	carSpawnCooldown = 10, -- seconds between garage spawns

	police = {
		bountyShare = 0.5, -- of the suspect's bag; the rest is confiscated
		bountyPerHeat = 250,
		escapedMultiplier = 2, -- re-arresting a jail escapee
		dutyPayPerMinute = 100, -- only while someone in the server is wanted
		strikeFine = 500,
		recoveryShare = 0.25, -- of a dropped bag a cop picks up
	},

	-- AnalyticsEconomyTransactionType name for each EconomyService reason. Anything
	-- not listed logs as Gameplay.
	transactionTypes = {
		bank = "Gameplay",
		bounty = "Gameplay",
		duty = "Gameplay",
		recovery = "Gameplay",
		hospital = "Gameplay",
		strike = "Gameplay",
		weapon = "Shop",
		ammo = "Shop",
		armor = "Shop",
		item = "Shop",
		car = "Shop",
		bagTier = "Shop",
		mods = "Shop",
		repair = "Shop",
		tracker = "Shop",
		register = "Shop",
		ride = "Shop",
		tow = "Shop",
		property = "Shop",
		savings = "Gameplay",
		bill = "Gameplay",
		hustle = "Gameplay",
		carSale = "Gameplay",
		loot = "Gameplay",
		scan = "Gameplay",
		debug = "Gameplay",
	},
}
