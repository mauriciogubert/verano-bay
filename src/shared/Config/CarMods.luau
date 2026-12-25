--!strict
-- What a garage sells for a car: paint, wheels, glass, neon, spoilers and four kinds of tuning; and which cars are how
-- well locked. Logic/CarMods reads and prices it, Vehicles/Mods puts it on the car.

export type Swatch = { id: string, name: string, color: Color3 }

local hex = Color3.fromHex

local CarMods = {}

CarMods.paints = {
	{ id = "Stock", name = "Factory", color = hex("#ffffff") },
	{ id = "Snow", name = "Snow", color = hex("#f2f3f5") },
	{ id = "Silver", name = "Silver", color = hex("#b9bec6") },
	{ id = "Slate", name = "Slate", color = hex("#59616e") },
	{ id = "Graphite", name = "Graphite", color = hex("#2d3036") },
	{ id = "Black", name = "Pitch black", color = hex("#0e0f12") },
	{ id = "Red", name = "Race red", color = hex("#c8141c") },
	{ id = "Wine", name = "Wine", color = hex("#5e1022") },
	{ id = "Orange", name = "Papaya", color = hex("#f2741a") },
	{ id = "Amber", name = "Amber", color = hex("#f5a714") },
	{ id = "Yellow", name = "Giallo", color = hex("#f7d417") },
	{ id = "Lime", name = "Lime", color = hex("#8fd416") },
	{ id = "Green", name = "Racing green", color = hex("#11503a") },
	{ id = "Mint", name = "Mint", color = hex("#7fd9b9") },
	{ id = "Teal", name = "Teal", color = hex("#0f8f96") },
	{ id = "Sky", name = "Sky", color = hex("#69b8ee") },
	{ id = "Blue", name = "Estoril", color = hex("#1c55c4") },
	{ id = "Navy", name = "Midnight", color = hex("#141f46") },
	{ id = "Purple", name = "Purple", color = hex("#6227a8") },
	{ id = "Lilac", name = "Lilac", color = hex("#b79be6") },
	{ id = "Pink", name = "Hot pink", color = hex("#f04a9b") },
	{ id = "Sand", name = "Sand", color = hex("#cdb68c") },
	{ id = "Bronze", name = "Bronze", color = hex("#80593a") },
	{ id = "Gold", name = "Gold", color = hex("#d3a63c") },
} :: { Swatch }
CarMods.paintPrice = 800

CarMods.finishes = {
	{ id = "Stock", name = "Factory", material = Enum.Material.SmoothPlastic, shine = 0, price = 200 },
	{ id = "Gloss", name = "Gloss", material = Enum.Material.SmoothPlastic, shine = 0.1, price = 1200 },
	{ id = "Pearl", name = "Pearl", material = Enum.Material.SmoothPlastic, shine = 0.24, price = 2600 },
	{ id = "Metallic", name = "Metallic", material = Enum.Material.Metal, shine = 0.06, price = 2000 },
	{ id = "Matte", name = "Matte", material = Enum.Material.Rubber, shine = 0, price = 3200 },
	{ id = "Chrome", name = "Chrome", material = Enum.Material.SmoothPlastic, shine = 0.72, price = 9000 },
}

CarMods.wheels = {
	{ id = "Stock", name = "Factory", price = 300 },
	{ id = "WheelStar", name = "Five star", price = 1800 },
	{ id = "WheelTen", name = "Tenfold", price = 2400 },
	{ id = "WheelY", name = "Split Y", price = 3200 },
	{ id = "WheelDisc", name = "Monolith", price = 2800 },
	{ id = "WheelSport", name = "Turbine", price = 2200 },
	{ id = "WheelSteel", name = "Steelies", price = 600 },
	{ id = "WheelTruck", name = "Mudders", price = 1900 },
}
CarMods.rims = {
	{ id = "Stock", name = "Factory", color = hex("#ffffff") },
	{ id = "Graphite", name = "Graphite", color = hex("#6c7078") },
	{ id = "Black", name = "Black", color = hex("#34363b") },
	{ id = "Gold", name = "Gold", color = hex("#e7b44a") },
	{ id = "Bronze", name = "Bronze", color = hex("#a9713f") },
	{ id = "Red", name = "Red", color = hex("#e2333a") },
	{ id = "Blue", name = "Blue", color = hex("#3f7be8") },
	{ id = "Green", name = "Green", color = hex("#56c05a") },
	{ id = "Pink", name = "Pink", color = hex("#f473b4") },
} :: { Swatch }
CarMods.rimPrice = 600

-- see: how much shows through
CarMods.tints = {
	{ id = "Stock", name = "Factory", color = hex("#ffffff"), see = -1, price = 100 },
	{ id = "Smoke", name = "Light smoke", color = hex("#3a3f47"), see = 0.5, price = 500 },
	{ id = "Dark", name = "Dark smoke", color = hex("#1c1f24"), see = 0.28, price = 900 },
	{ id = "Limo", name = "Limo", color = hex("#08090b"), see = 0.08, price = 1500 },
	{ id = "Ice", name = "Ice blue", color = hex("#58b8ff"), see = 0.45, price = 2500 },
	{ id = "Rose", name = "Rose", color = hex("#ff6fa8"), see = 0.45, price = 2500 },
	{ id = "Amber", name = "Amber", color = hex("#ffb23c"), see = 0.45, price = 2500 },
}

CarMods.neons = {
	{ id = "Stock", name = "None", color = hex("#30343c") },
	{ id = "White", name = "White", color = hex("#ffffff") },
	{ id = "Blue", name = "Blue", color = hex("#2f7bff") },
	{ id = "Cyan", name = "Cyan", color = hex("#26e6ff") },
	{ id = "Green", name = "Green", color = hex("#35ff6e") },
	{ id = "Yellow", name = "Yellow", color = hex("#ffe22e") },
	{ id = "Orange", name = "Orange", color = hex("#ff8a1f") },
	{ id = "Red", name = "Red", color = hex("#ff2a35") },
	{ id = "Pink", name = "Pink", color = hex("#ff3dbb") },
	{ id = "Purple", name = "Purple", color = hex("#a13dff") },
} :: { Swatch }
CarMods.neonPrice = 3500

CarMods.spoilers = {
	{ id = "Stock", name = "Factory", price = 200 },
	{ id = "Lip", name = "Lip", price = 1200 },
	{ id = "Duck", name = "Ducktail", price = 2200 },
	{ id = "Street", name = "Street wing", price = 3500 },
	{ id = "GT", name = "GT wing", price = 6500 },
}

-- Tuning: levels 1..3. price is for a car worth 40,000; dearer cars cost more to work on.
CarMods.tuning = {
	{ id = "engine", name = "Engine", what = "Pulls harder, goes faster", price = { 4000, 9000, 18000 } },
	{ id = "brakes", name = "Brakes", what = "Stops shorter", price = { 2000, 4500, 9000 } },
	{ id = "tires", name = "Tires", what = "Holds the road", price = { 2500, 5500, 11000 } },
	{ id = "armor", name = "Armor", what = "Takes more damage", price = { 5000, 12000, 24000 } },
}
CarMods.levelNames = { [0] = "Factory", [1] = "Street", [2] = "Sport", [3] = "Race" }
CarMods.gain = { power = 0.09, top = 0.035, brakes = 0.1, grip = 0.045, health = 0.25 } -- per level

CarMods.repairPrice = 1200 -- for a car with nothing left, worth 40,000
CarMods.trackerShare, CarMods.trackerLeast = 0.04, 2500 -- of the car's price, to take the tracker out
CarMods.registerShare, CarMods.registerLeast = 0.12, 1500 -- to make a stolen car yours

-- Locks. A parked car worth less than keyPrice can be broken into and hotwired; a dearer one starts only with its own
-- key, which the Key Cloner app copies from the owner. From trackerPrice up there is a tracker as well.
CarMods.keyPrice = 40000
CarMods.trackerPrice = 75000
CarMods.keyRange = 14 -- studs from the owner
CarMods.keySeconds = 5
CarMods.unlockRange = 80 -- studs a copied key reaches

return CarMods
