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
		cancelAfter = 0.15, -- seconds into a slide before C can end it
	},
	dive = {
		forward = 36,
		up = 18,
		minAirTime = 0.25,
		airForward = 30, -- least planar speed of an air dive
		airUp = 20, -- vertical speed added by an air dive
		airMaxUp = 26, -- the most an air dive may rise at
		keepFallSpeed = 25, -- falling faster than this, an air dive leaves the vertical speed alone
	},
	crouch = {
		speed = 8,
		maxAirTime = 0.25, -- seconds without ground before a crouch ends
	},
	prone = {
		crawl = 4.5,
		standUp = 0.45,
	},
	roll = {
		duration = 0.5,
		speed = 22,
		fallSpeedForRoll = 55,
		cooldown = 0.35, -- seconds after a roll or dive ends before Q works again
		carry = 0.75, -- a roll ends at this fraction of its entry speed
	},
	vault = {
		maxHeight = 4.5,
		mantleMaxHeight = 9,
		reach = 3.2,
		maxDepth = 3,
		vaultTime = 0.35,
		mantleTime = 0.5, -- for a ledge up to mantleBaseHeight
		mantleBaseHeight = 7,
		mantleTimePerStud = 0.1, -- extra seconds for each stud above mantleBaseHeight
	},
}

return Movement
