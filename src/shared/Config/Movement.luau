--!strict
-- Movement tuning (combat-movement plan, group A). Speeds are studs/s, times seconds.

local Movement = {
	walk = 16,
	sprint = 25,
	aimWalk = 11,
	slide = {
		minEntrySpeed = 18,
		boost = 1.25,
		duration = 0.85,
		endSpeed = 10,
		cooldown = 0.5,
	},
	dive = {
		forward = 36,
		up = 18,
		minAirTime = 0.25,
	},
	prone = {
		crawl = 4.5,
		standUp = 0.45,
	},
	roll = {
		duration = 0.5,
		speed = 22,
		fallSpeedForRoll = 55,
	},
	vault = {
		maxHeight = 4.5,
		mantleMaxHeight = 7,
		reach = 3.2,
		maxDepth = 3,
		vaultTime = 0.35,
		mantleTime = 0.5,
	},
}

return Movement
