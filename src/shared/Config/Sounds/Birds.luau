--!strict
-- The birds: one short chirp at a time, now and then, by day (BirdController).

local Sounds = require(script.Parent)

local Birds = {}

Birds.wait = { Min = 25, Max = 70 } -- seconds between two chirps

Birds.chirp = {
	layers = {
		{ id = 9113844972, volume = 1.2 }, -- Cockatiel Bird Interior Whistling Chirps 1
		{ id = 9117236946, volume = 2.5, from = 0.28, to = 2.2 }, -- Parakeet Chirps 6
		{ id = 9114891754, volume = 5, from = 0.4, to = 1.7 }, -- Jungle Bird 1
	},
	seconds = 3.5,
	reach = "street",
	pick = true,
	voices = 2,
	jitter = 0.08,
} :: Sounds.Profile

return Birds
