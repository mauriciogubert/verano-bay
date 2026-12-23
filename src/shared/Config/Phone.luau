--!strict
-- The phone's services: who hears you, rides, car delivery, garages for sale, landmarks for the scanner, side jobs.

local Phone = {}

-- Chat reaches people this close, and whoever is on the phone with the speaker.
Phone.chatRange = 75
Phone.ringSeconds = 22

export type Tier = { id: string, name: string, sub: string, vehicle: string, base: number, perStud: number }
Phone.tiers = {
	{ id = "cab", name = "Verano Cab", sub = "A yellow one, somehow", vehicle = "TaxiCab", base = 40, perStud = 0.05 },
	{ id = "hitch", name = "Hitch", sub = "Somebody's own car", vehicle = "KaitoSora", base = 20, perStud = 0.035 },
	{
		id = "black",
		name = "Hitch Black",
		sub = "Leather and silence",
		vehicle = "BrandtRegent",
		base = 120,
		perStud = 0.12,
	},
} :: { Tier }
Phone.ride = {
	wait = 60, -- seconds the driver waits at the kerb
	ban = 600, -- after hurting the car or its driver
	least = 250, -- studs; shorter trips are a walk
	carHit = 30, -- damage by the passenger that ends the trip
}

Phone.tow = {
	base = 250,
	share = 0.004, -- of the car's worth
	impoundLeast = 1000,
	impoundShare = 0.05,
	plan = 12000, -- once; then `free` a day
	free = 3,
}
Phone.fixMarkup = 1.6 -- the mechanic who comes to you, over a garage's price
Phone.fixLeast = 150
Phone.fixRange = 120

Phone.bank = {
	atmMost = 5000, -- of the bag, each time
	atmWait = 45, -- seconds
	savingsRate = 0.01, -- every savingsEvery seconds in the game
	savingsEvery = 600,
	savingsMost = 2500, -- interest at a time
	billShare = 0.5, -- of everything that comes in, while a bill is open
	billMost = 25000,
}

export type Property = { id: string, name: string, area: string, slots: number, price: number, at: Vector3 }
-- Storage upstairs from a Torque Bros garage: room for more cars, and yours are brought down free around there.
Phone.properties = {
	{
		id = "harbor",
		name = "Harborside Lock-up",
		area = "Harborside",
		slots = 2,
		price = 25000,
		at = Vector3.new(-1876, 4, -1237),
	},
	{
		id = "uptown",
		name = "Uptown Lock-up",
		area = "Uptown",
		slots = 2,
		price = 28000,
		at = Vector3.new(-722, 4, 2293),
	},
	{
		id = "chinatown",
		name = "Lantern Row Garage",
		area = "Chinatown",
		slots = 3,
		price = 42000,
		at = Vector3.new(2419, 3, 2030),
	},
	{
		id = "westbrook",
		name = "Westbrook Garage",
		area = "Westbrook",
		slots = 3,
		price = 45000,
		at = Vector3.new(-1648, 4, 1363),
	},
	{
		id = "eastside",
		name = "Eastside Garage",
		area = "Eastside",
		slots = 4,
		price = 64000,
		at = Vector3.new(2945, 5, -10),
	},
	{
		id = "baywood",
		name = "Baywood Carport",
		area = "Baywood",
		slots = 4,
		price = 68000,
		at = Vector3.new(1324, 3, -2012),
	},
	{
		id = "eastvale",
		name = "Eastvale Garage",
		area = "Eastvale",
		slots = 5,
		price = 90000,
		at = Vector3.new(3919, 3, -201),
	},
	{
		id = "midtown",
		name = "Midtown Stacker",
		area = "Midtown",
		slots = 6,
		price = 125000,
		at = Vector3.new(585, 4, -1237),
	},
	{
		id = "downtown",
		name = "Downtown Car Vault",
		area = "Downtown",
		slots = 8,
		price = 210000,
		at = Vector3.new(1237, 4, -920),
	},
	{
		id = "oldtown",
		name = "Old Town Collection",
		area = "Old Town",
		slots = 10,
		price = 320000,
		at = Vector3.new(3127, 4, -1317),
	},
} :: { Property }
Phone.freeRange = 130 -- studs from any garage, safehouse or dealer
Phone.ownRange = 550 -- from a property of yours

export type Landmark = { id: string, name: string, at: Vector3, range: number, note: string }
Phone.landmarks = {
	{
		id = "halcyon",
		name = "Halcyon Tower",
		at = Vector3.new(225, 160, 225),
		range = 700,
		note = "310 studs up, and the lift music never stops.",
	},
	{
		id = "bank",
		name = "First Verano Bank",
		at = Vector3.new(-198, 20, 198),
		range = 260,
		note = "Robbed so often it has a loyalty card.",
	},
	{
		id = "tern",
		name = "Golden Tern fountain",
		at = Vector3.new(1585, 8, 308),
		range = 220,
		note = "Coins thrown in here fund the buffet.",
	},
	{
		id = "oldfountain",
		name = "Old Town fountain",
		at = Vector3.new(2833, 8, -2018),
		range = 200,
		note = "Older than the parking tickets around it.",
	},
	{
		id = "lighthouse",
		name = "Gannet Point lighthouse",
		at = Vector3.new(-4060, 40, -3420),
		range = 450,
		note = "Still on. Nobody knows who pays.",
	},
	{
		id = "ferris1",
		name = "Palmera wheel",
		at = Vector3.new(5253, 40, -2105),
		range = 400,
		note = "Best view of the car you left unlocked.",
	},
	{
		id = "ferris2",
		name = "Midtown wheel",
		at = Vector3.new(-340, 40, -1720),
		range = 400,
		note = "Turns slower than city hall.",
	},
	{
		id = "coaster",
		name = "The Riptide",
		at = Vector3.new(302, 25, -1810),
		range = 350,
		note = "Height limit 4 ft. No other limits.",
	},
	{
		id = "stadium",
		name = "Verano Stadium",
		at = Vector3.new(-18, 25, -1797),
		range = 450,
		note = "Home of the Herons, and of losing.",
	},
	{
		id = "church",
		name = "Old Town church",
		at = Vector3.new(4052, 60, -1600),
		range = 350,
		note = "Confessions by appointment.",
	},
	{
		id = "temple",
		name = "Lantern temple",
		at = Vector3.new(1806, 15, 1405),
		range = 260,
		note = "Shoes off. Phones too, really.",
	},
	{
		id = "pagoda",
		name = "The pagoda",
		at = Vector3.new(1865, 40, 1291),
		range = 300,
		note = "Five roofs, one leak.",
	},
	{
		id = "lantern",
		name = "Lantern Gate",
		at = Vector3.new(1263, 20, 832),
		range = 260,
		note = "The food starts here.",
	},
	{
		id = "observatory",
		name = "Hilltop observatory",
		at = Vector3.new(1700, 260, 3240),
		range = 450,
		note = "Looks at stars. Not the kind you have.",
	},
	{
		id = "mast",
		name = "Radio mast",
		at = Vector3.new(1980, 320, 3560),
		range = 600,
		note = "The police band comes from up here.",
	},
	{
		id = "turbines",
		name = "East wind farm",
		at = Vector3.new(6390, 200, 620),
		range = 900,
		note = "Powers one casino sign.",
	},
	{
		id = "windmill",
		name = "Last farm windmill",
		at = Vector3.new(-2361, 25, 274),
		range = 300,
		note = "The miller drives a truck now.",
	},
	{
		id = "camp",
		name = "North shore camp",
		at = Vector3.new(-729, 14, 4142),
		range = 260,
		note = "Bring your own silence.",
	},
	{
		id = "prison",
		name = "Verano Bay Prison",
		at = Vector3.new(2816, 25, 1021),
		range = 350,
		note = "Five ways out, if you ask around.",
	},
	{
		id = "fort",
		name = "Fort Gannet",
		at = Vector3.new(-3613, 20, 1880),
		range = 380,
		note = "Admire it from this side of the gate.",
	},
} :: { Landmark }
Phone.landmarkPay = 500
Phone.landmarkAll = 25000

-- For addresses: the closest of these.
Phone.areas = {
	{ "Downtown", 0, 0 },
	{ "Downtown", 700, -500 },
	{ "Downtown", -700, 500 },
	{ "Uptown", 0, 1750 },
	{ "North Loop", 263, 2300 },
	{ "Uptown", -1000, 2000 },
	{ "Uptown", 900, 1500 },
	{ "Midtown", 0, -1600 },
	{ "Eastside", 2772, -12 },
	{ "Eastside", 2100, 200 },
	{ "Riverside", 1908, 251 },
	{ "Harborside", -2574, -594 },
	{ "Harborside", -1700, -500 },
	{ "Chinatown", 1800, 1370 },
	{ "Southport", -1330, -2230 },
	{ "Palmera", 5440, -1920 },
	{ "Old Town", 3600, -1850 },
	{ "Old Town", 3400, 300 },
	{ "Westbrook", -1900, 800 },
	{ "Baywood", 1600, -1950 },
	{ "Eastvale", 4600, -400 },
	{ "Sunfield", 4500, 1300 },
	{ "Fort Gannet", -3800, 1880 },
	{ "the Works", -2563, -3076 },
	{ "the south coast", -300, -3400 },
	{ "the Valley", -2200, 2000 },
	{ "the north shore", -700, 3900 },
	{ "the hills", 1800, 3300 },
	{ "the east hills", 6700, 300 },
	{ "Pelican Field", -1480, 505 },
	{ "Gannet Point", -4000, -3300 },
} :: { { any } }

Phone.hustle = {
	first = 75, -- seconds after joining
	least = 240,
	most = 420,
	answer = 150, -- to take it
	packageBase = 500,
	packagePerStud = 0.45,
	packageSpeed = 38, -- studs a second they give you
	packageSpare = 45,
	carBase = 900,
	carShare = 0.05,
	carSeconds = 720,
	most_worth = 90000,
}

return Phone
