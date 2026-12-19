--!strict
-- AI police numbers (GAME_PROMPT 7.4). Heat levels and responses are in Config.Heat.
return {
	globalCap = 12, -- AI police cars on the server
	carId = "HaldenSentinel",
	swatId = "SWATVan",
	spawnMin = 300, -- studs from the suspect, out of their sight
	spawnMax = 500,
	despawnRadius = 800, -- from every suspect
	leaveSeconds = 20, -- a unit with no suspect drives off and despawns after this
	-- Chase driving.
	directRadius = 150, -- closer than this: steer straight at the suspect
	predictSeconds = 1,
	repathSeconds = 2,
	maxSpeed = 150, -- studs/s when far away (the Sentinel can do 224)
	playerCopRadius = 500, -- each player cop this close to a suspect replaces one AI car
	limitFactor = 1.7, -- x the road's speed limit while following a route
	turnSpeed = 24, -- studs/s through a turn on the route
	brakePlan = 18, -- studs/s^2 used to plan braking for the next turn (well under the real limit)
	closeSpeedBonus = 12, -- over the suspect's speed when close
	pitRadius = 25, -- Heat 3+: aim at the suspect's rear corner inside this
	stuckSeconds = 2.5,
	reverseSeconds = 1.5,
	-- Shooting (Heat 3+).
	shootRange = 80,
	shootInterval = 1,
	hitChance = 0.3,
	footDamage = 10,
	tireHit = 0.08, -- TireGrip lost per tire hit
	tireFloor = 0.4,
	-- Roadblocks (Heat 3+), the helicopter (Heat 4+), spikes (Heat 5).
	roadblockEvery = 60,
	roadblockAhead = 250,
	roadblockSeconds = 45,
	heliHeight = 120,
	heliSpeed = 60, -- studs/s: a fast car can outrun it
	heliSightRadius = 150,
	spikeEvery = 45,
	spikeAhead = 200,
	spikeSeconds = 30,
	spikeGrip = 0.3,
	-- Officers on foot.
	officerDropRadius = 40, -- a stopped unit this close to an on-foot suspect drops an officer
	officerRunSpeed = 17,
	officerRecallRadius = 120,
	-- AI busts.
	bustFootRadius = 6,
	bustFootSeconds = 2.5,
	bustCarSpeed = 3,
	bustCarSeconds = 3,
	bustCarGap = 12, -- studs between the two cars' bodies
}
