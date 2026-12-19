--!strict
-- Traffic, pedestrian and city-simulation numbers (GAME_PROMPT 7.2, 7.3, 6.8).
-- Distances in studs, speeds in studs/s, times in seconds.

return {
	-- Caps (6.8). The physical cap adapts to the server heartbeat.
	physicalCap = 30,
	physicalFloor = 10,
	capStep = 5,
	capLowHz = 50,
	capHighHz = 57,
	capWindowSeconds = 30,
	logicalCap = 150,
	pedestrianCap = 40,
	pedestriansPerPlayer = 8,

	-- Where cars live relative to players.
	spawnRingMin = 120, -- plan said 250; 120 (still out of sight, past promoteAheadRadius) fills the streets near the player
	-- Cars may also spawn in plain sight beyond snapshotRadius: clients don't draw
	-- them there, so they first appear driving in from the draw distance.
	spawnRingMax = 560,
	targetCarsPerPlayer = 140, -- agents of either tier within spawnRingMax (logicalCap still applies)
	spawnPerSecondPerPlayer = 20,
	logicalKeepRadius = 640, -- logical cars further than this from every player despawn (plan said 700)
	promoteRadius = 80,
	promoteAheadRadius = 120, -- in front of a moving player car
	demoteRadius = 150,
	demoteSeconds = 5,
	snapshotRadius = 400,
	snapshotHz = 10,
	logicalHz = 10,
	sightDistance = 600, -- line-of-sight checks only matter this close

	-- Traffic lights: green, yellow, all-red, then the cross direction.
	light = { green = 20, yellow = 3, allRed = 2 },
	walkSeconds = 14, -- pedestrians may start crossing in the first 14 s of green

	-- Intelligent Driver Model.
	idm = {
		accel = 8, -- studs/s^2, about 2.2 m/s^2
		decel = 12, -- comfortable braking, about 3.4 m/s^2
		minGap = 6,
		headway = 1.2,
		delta = 4,
	},
	lookaheadSeconds = 1.5,
	minLookahead = 10,
	laneChangeChance = 0.15,
	leftTurnClearance = 70,

	-- Behaviors.
	honkAfterSeconds = 3,
	sirenRadius = 60,
	panicRadius = 80,
	panicBoost = 1.4,
	panicSeconds = 15,
	fleeHealthFraction = 0.3,
	stuckSpeed = 1,
	stuckSeconds = 20,
	stolenDespawnSeconds = 60,

	carjack = { maxSpeed = 8, holdSeconds = 0.5, pullOutSeconds = 1.2, distance = 10 },

	-- Traffic mix (weights) and paint. Bus and box van keep their spec color.
	mix = {
		{ id = "BrandtArlo", weight = 38 },
		{ id = "KaitoMino", weight = 26 },
		{ id = "HaldenHauler", weight = 20 },
		{ id = "BoxVan", weight = 10 },
		{ id = "VeranoTransitBus", weight = 6 },
	},
	colors = {
		Color3.fromRGB(200, 200, 205),
		Color3.fromRGB(30, 30, 35),
		Color3.fromRGB(120, 125, 135),
		Color3.fromRGB(150, 30, 30),
		Color3.fromRGB(30, 60, 130),
		Color3.fromRGB(235, 235, 235),
		Color3.fromRGB(60, 90, 60),
		Color3.fromRGB(140, 110, 70),
		Color3.fromRGB(90, 150, 190),
		Color3.fromRGB(200, 160, 40),
	},
}
