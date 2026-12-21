--!strict
-- Movement tuning (combat-movement plan, group A; reference video 2). Speeds are studs/s, times seconds.

local Movement = {
	walk = 16,
	sprint = 25,
	aimWalk = 11,
	slide = {
		minEntrySpeed = 18,
		boost = 1.25,
		duration = 1.0,
		maxDuration = 1.5, -- under a low ceiling the slide runs on at endSpeed up to this long, then crouches
		decelPower = 3, -- speed eases as (1 - t / duration) ^ decelPower: about 80% of the slow-down in 0.4 s
		endSpeed = 10,
		cooldown = 0.5,
		cancelAfter = 0.15, -- seconds into a slide before C can end it
		headroom = 3.5, -- ray up from the root: a hit keeps the slide going
	},
	dive = {
		forward = 36,
		up = 18,
		minAirTime = 0.25,
		airForward = 30, -- least planar speed of an air dive
		airUp = 20, -- vertical speed added by an air dive
		airMaxUp = 26, -- the most an air dive may rise at
		keepFallSpeed = 25, -- falling faster than this, an air dive leaves the vertical speed alone
		landStand = 0.8, -- a dive landing without F held lies this long, then gets up by itself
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
		fallSpeedForRoll = 75, -- a plain jump on flat ground lands near 60: only real drops roll
		cooldown = 0.35, -- seconds after a roll or dive ends before F works again
		carry = 0.75, -- a roll ends at this fraction of its entry speed
	},
	vault = {
		-- The ledge grab: a second jump press in the air climbs a wall top near the head (Vault, kind "mantle").
		mantleTime = 0.9, -- the whole climb: hang, pull up and over, crouch to standing
		hangTime = 0.15, -- the body hangs against the wall this long before it rises
		grabAfter = 0.15, -- seconds in the air before a jump press can grab
		reach = 3, -- the wall must be this close ahead of the root
		minAboveHead = -1, -- the wall top may be this far above the head centre (negative: below)...
		maxAboveHead = 3.5, -- ...up to this far above it
		headroom = 5.5, -- clear space needed above the top
	},
	wallRun = {
		speed = 25,
		duration = 1.7,
		reach = 2.5, -- side ray length from the root
		maxNormalY = 0.3, -- a wall's normal must be this close to horizontal
		maxAngle = 35, -- degrees the wall normal may be off perpendicular to the travel direction
		minAirTime = 0.15, -- seconds after takeoff before a wall run can start
		jumpUp = 18, -- jump-off impulse, up
		jumpAway = 14, -- jump-off impulse, away from the wall
		cooldown = 0.4,
	},
	sidestep = {
		tapWindow = 0.3, -- A or D twice within this long
		distance = 5,
		duration = 0.3,
		endFraction = 0.4, -- the dash eases out to this fraction of its start speed
		cooldown = 0.7,
	},
}

return Movement
