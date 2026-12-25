--!strict
-- Traffic, pedestrian and city-simulation numbers (GAME_PROMPT 7.2, 7.3, 6.8).
-- Distances in studs, speeds in studs/s, times in seconds.

return {
	-- Caps (6.8). The physical cap adapts to the server heartbeat.
	physicalCap = 22,
	physicalFloor = 12,
	capStep = 5,
	capLowHz = 50,
	capHighHz = 57,
	capWindowSeconds = 30,
	logicalCap = 110,
	pedestrianCap = 80,
	pedestriansPerPlayer = 28,

	-- Where cars live relative to players.
	spawnRingMin = 120, -- plan said 250; 120 (still out of sight, past promoteAheadRadius) fills the streets near the player
	-- Cars may also spawn in plain sight beyond snapshotRadius: clients don't draw
	-- them there, so they first appear driving in from the draw distance.
	spawnRingMax = 560,
	targetCarsPerPlayer = 44, -- agents of either tier within spawnRingMax (logicalCap still applies)
	laneStudsPerCar = 330, -- fewer cars where there are fewer lanes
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
	-- Drivers differ: how much gap they leave and how fast they like to go.
	headways = { 1.0, 1.2, 1.35, 1.5, 1.7 },
	paces = { 0.9, 1.05, 0.96, 1.12, 1, 0.93, 1.08 },
	greenDelay = { 0.3, 1.3 }, -- seconds before the first in the queue moves
	redTurnPause = 1.3, -- a full stop before a right turn on red

	-- People and other cars in the way (Logic.TrafficLogic.conflict).
	person = { reach = 1, spare = 1.3, slowWithin = 3.6, slowTo = 17 },
	car = { spare = 0.4, soonest = 2.4 },
	hardBrake = 15, -- braking harder than this for somebody who cut in earns them the horn

	lookaheadSeconds = 1.5,
	minLookahead = 10,
	laneChangeChance = 0.3, -- into the turning pocket at the lights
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

	-- Traffic mix (weights add up to 100). paint: "spec" keeps the car's own colour, "bright" picks from the last
	-- seven colours below; everything else takes one of the first commonColors.
	mix = {
		{ id = "KaitoSora", weight = 14 },
		{ id = "BrandtArlo", weight = 10 },
		{ id = "TaxiCab", weight = 9, paint = "spec" },
		{ id = "HaldenHauler", weight = 9 },
		{ id = "KaitoMino", weight = 8, paint = "bright" },
		{ id = "VoltraArc", weight = 5 },
		{ id = "HaldenBaron", weight = 5 },
		{ id = "HaldenRidge", weight = 5, paint = "bright" },
		{ id = "BrandtKestrel", weight = 4 },
		{ id = "BrandtFalke", weight = 4 },
		{ id = "BrandtRegent", weight = 4 },
		{ id = "HaldenBrawler", weight = 4, paint = "bright" },
		{ id = "KaitoHachi", weight = 3, paint = "spec" },
		{ id = "HaldenStallion", weight = 2 },
		{ id = "KaitoTora", weight = 2, paint = "bright" },
		{ id = "VoltraSlab", weight = 1, paint = "spec" },
		{ id = "HaldenManta", weight = 0.6, paint = "bright" },
		{ id = "KaitoRyujin", weight = 0.6 },
		{ id = "ReinhardtNeun", weight = 0.5 },
		{ id = "AshcombeMonarch", weight = 0.4, paint = "spec" },
		{ id = "VarroStrada", weight = 0.3, paint = "bright" },
		{ id = "CorsoVento", weight = 0.3, paint = "bright" },
		{ id = "AldaneVelo", weight = 0.3, paint = "bright" },
		{ id = "BoxVan", weight = 4, paint = "spec" },
		{ id = "VeranoTransitBus", weight = 6, paint = "spec" },
		{ id = "Ambulance", weight = 1, paint = "spec" },
	} :: { { id: string, weight: number, paint: string? } },
	commonColors = 10,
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
		-- bright
		Color3.fromRGB(200, 22, 28),
		Color3.fromRGB(236, 104, 24),
		Color3.fromRGB(242, 192, 20),
		Color3.fromRGB(112, 190, 44),
		Color3.fromRGB(36, 98, 206),
		Color3.fromRGB(122, 47, 160),
		Color3.fromRGB(235, 235, 232),
	},
}
