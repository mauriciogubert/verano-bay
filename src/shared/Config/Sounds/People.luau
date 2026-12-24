--!strict
-- The sounds of people and of the player's body: moving, being hurt, voices, things in the hands, dogs and crowds.
--   PeopleSoundController plays them. There are no footsteps here: a landing is one thump, a roll is cloth and weight.

local Sounds = require(script.Parent)

local People = {}

local function layer(
	id: number,
	volume: number,
	from: number?,
	to: number?,
	pitch: number?,
	delay: number?
): Sounds.Layer
	return { id = id, volume = volume, from = from, to = to, pitch = pitch, delay = delay }
end

local function profile(seconds: number, reach: string, layers: { Sounds.Layer }): Sounds.Profile
	return { layers = layers, seconds = seconds, reach = reach }
end

-- One of the layers, picked at random.
local function one(seconds: number, reach: string, voices: number, layers: { Sounds.Layer }): Sounds.Profile
	return { layers = layers, seconds = seconds, reach = reach, voices = voices, pick = true, jitter = 0.06 }
end

local DRAPE = 9114168313 -- Drape Movement 8
local BODY_HIT = 9113486067 -- Body Hit 10
local BODY_HIT_LONG = 9113486167 -- Body Hit 12
local EXHALE = 9114555148 -- Gasp Deep Inhale And Exhale 6
local BUCKLE = 9113422436 -- Belt Buckle Handle 1
local BAG_GRAB = 9113250877 -- Bag Grab Quick 3
local KEYS = 9116170825 -- Keys Grab Set Down 14
local FLESH = 9114482791 -- Flesh Kicks 1
local TEAR = 9125724895 -- Paper Tear Fast Harsh Rip Rustling Movement

-- Moving about.
People.jump = profile(1.1, "close", { layer(DRAPE, 1.6), layer(EXHALE, 1.8, 0.04, 0.62) })
People.landSoft = profile(1.3, "near", {
	layer(BODY_HIT, 3),
	layer(9114098785, 0.9), -- Dirt Impacts 29
	layer(DRAPE, 1.2, nil, nil, 0.85),
})
People.landHard = profile(1, "near", {
	layer(9117972730, 3.8, 0.28, 0.96), -- Punch Thud 1
	layer(9114098380, 1.8, 0.1, 0.6), -- Dirt Impacts 17
	layer(EXHALE, 4, 0.04, 0.62, 0.9, 0.08),
})
People.roll = profile(1.7, "near", {
	layer(DRAPE, 2.2),
	layer(BODY_HIT_LONG, 2.4, 0, 0.4, nil, 0.12),
	layer(DRAPE, 1.8, nil, nil, 0.8, 0.34),
})
People.slide = profile(1.6, "near", {
	layer(9113469779, 2.4, 0.86, 2.14, 1.25), -- Body Fall Dirt 3
	layer(DRAPE, 1.6, nil, nil, 0.7),
})
People.dive = profile(1.1, "near", {
	layer(9119227880, 5, 0.08, 0.7), -- Slow Whoosh Beefy Airy Pass By 3
	layer(DRAPE, 1.8),
	layer(EXHALE, 2.5, 0.04, 0.62, 1.1),
})
People.crouch = profile(1.5, "close", { layer(DRAPE, 1.2, nil, nil, 0.75) })
People.vault = profile(1.3, "near", {
	layer(BODY_HIT, 2.6),
	layer(DRAPE, 1.8, nil, nil, 0.9, 0.08),
	layer(EXHALE, 2.2, 0.04, 0.62, nil, 0.1),
})
People.swish = profile(1.1, "close", {
	layer(9119690055, 1.8, 0.16, 0.6), -- Swish 6
	layer(DRAPE, 1.2),
})

-- Being hurt.
People.hurt = profile(1.3, "near", {
	layer(9113502837, 3.6, 0, 0.6), -- Body Hits 2
	layer(FLESH, 2.6),
})
-- A bullet of this player's in somebody.
People.struck = profile(1.3, "street", { layer(FLESH, 3), layer(BODY_HIT_LONG, 2.6, 0, 0.5) })
People.heart = {
	layers = { layer(BODY_HIT, 3.4, 0, 0.3, 0.62), layer(BODY_HIT, 2.4, 0, 0.3, 0.52, 0.22) },
	seconds = 0.9,
	eq = { 4, -6, -24 },
	jitter = 0,
} :: Sounds.Profile
People.bodyFall = one(1.8, "near", 4, {
	layer(9113469292, 1.1, 0.28, 1.7), -- Body Fall 1
	layer(9113469369, 1, 0.36, 1.6), -- Body Fall 2
})
People.respawn = profile(1.8, "close", { layer(9114554782, 6, 0.4, 1.9) }) -- Gasp Deep Inhale And Exhale 2

-- Voices. Which of the two somebody has is a matter of chance.
People.screamFemale = one(1.3, "street", 3, {
	layer(9114399009, 3.6), -- Female Voices 2 Women Short Screams Yells 5
	layer(9114399467, 2.5), -- Female Voices 2 Women Short Screams Yells 3
	layer(9114398795, 3.8), -- Female Voices 2 Women Short Screams Yells 2
	layer(9118844076, 3.8), -- Screams Individual Females Shrill 6
})
People.screamMale = one(2, "street", 3, {
	layer(9125650883, 0.9, 0.1, 1), -- Male Scream Short Yelling Bursts Death Cries
	layer(9125651079, 1, 0.1, 1.2), -- Male Scream Short Yelling Bursts Death Cries
	layer(9125904961, 1.5, 0.08, 1.8), -- Scream Pass Bys Individuals Running Yelling
})
People.gaspFemale = one(1.2, "near", 3, {
	layer(9114394933, 6, 0.4, 1), -- Female Exhale 12
	layer(9114395183, 6, 0.4, 1.1), -- Female Exhale 17
})
People.gaspMale = one(1.3, "near", 3, {
	layer(9114029818, 1.4), -- Death Gasp Pained Gasps Short Inhales 2
	layer(EXHALE, 3.6, 0.04, 0.7),
})
People.painFemale = one(1.3, "near", 3, {
	layer(9114399356, 3.4), -- Female Voices 2 Women Short Screams Yells 1
	layer(9114399323, 4, 0, 0.8), -- Female Voices 2 Women Short Screams Yells 9
})
People.painMale = one(1.6, "near", 3, {
	layer(9114029789, 0.9), -- Death Gasp Pained Gasps Short Inhales 1
	layer(9116454870, 2.4, 0.16, 1.54), -- Male Screams In Pain Injury Yells Agony 1
})
People.cryFemale = one(1.3, "street", 2, {
	layer(9118843973, 4.5), -- Screams Individual Females Shrill 5
	layer(9114399465, 3), -- Female Voices 2 Women Short Screams Yells 2
})
People.cryMale = one(1.4, "street", 2, {
	layer(9125652452, 2.2, 0.08, 1.1), -- Male Scream Short Yelling Bursts Death Cries
	layer(9125651070, 1.4, 0.1, 1.3), -- Male Scream Short Yelling Bursts Death Cries
})
People.groanFemale = one(2.4, "near", 2, {
	layer(9114395183, 6, 0.4, 1.8, 0.75), -- Female Exhale 17
})
People.groanMale = one(2.6, "near", 2, {
	layer(9116454942, 1.4, 0.62, 2.8, 0.85), -- Male Screams In Pain Injury Yells Agony 2
})
People.crowdScream = one(5.6, "street", 1, {
	layer(9114013719, 4.5, 0.16, 5.5), -- Crowd Scream 1
	layer(9114013718, 6, 0.06, 5.3), -- Crowd Scream 2
})
-- Somebody telling the police: the ringing at the far end.
People.call = profile(2.2, "near", {
	layer(9113751951, 2.2, 0.18, 2.22), -- Cell Phone Ring Through Receiver 1
})

-- Groups having a good time.
People.applause = one(3.8, "near", 2, {
	layer(9113137529, 1.2, 0.44, 4), -- Applause Nightclub 1
	layer(9114762271, 2.2, 0, 2.6), -- Hand Claps 1
})
People.laughter = one(3.4, "near", 2, {
	layer(9114011548, 0.8, 0.4, 3.6), -- Crowd Laugh College Students 2
	layer(9114011457, 6, 0.3, 2.1), -- Crowd Laugh College Students 1
})
People.murmurs = {
	{ id = 9119446223, volume = 3.5, reach = "near" }, -- Spanish Murmurs 1
	{ id = 9119446492, volume = 2, reach = "near" }, -- Spanish Murmurs 3
	{ id = 9114012676, volume = 5, from = 0.4, to = 3.6, reach = "near" }, -- Crowd Post Party 2
} :: { Sounds.Loop }

-- Police dogs. The library has no dog of its own: wolves and a coyote stand in.
People.bark = one(1.3, "street", 3, {
	layer(9120051623, 6, 0.36, 1.1), -- Timber Wolves Distant Bursts Of Barking 3
	layer(9113955372, 6), -- Coyotes Gruff Barking 8
})
People.growl = profile(1, "near", { layer(9120788662, 3, 0.3, 1.3) }) -- Wolf Growl 7
People.whimper = one(2.2, "street", 2, {
	layer(9113951583, 4.5, 0.08, 0.9), -- Coyote Cu Whimpering Yelping Crying 3
	layer(9113952398, 5, 0.34, 2.22), -- Coyote Cu Whimpering Yelping Crying 14
})

-- Arrest and stun.
People.cuffs = profile(2.6, "near", {
	layer(9114764005, 6, 0, 1.1), -- Handcuff Movement 11
	layer(9114764161, 5, 0, 2, nil, 0.5), -- Handcuff Movement 14
})
People.stun = profile(1.4, "near", {
	layer(9119594880, 1.4, 0.22, 1.2), -- Static Zap Impact Gun Shot Buzz Twice 1
	layer(9119651814, 5, 0, 1.3), -- Stun Gun Ricochets 3
})

-- Things in the hands.
People.bandageOut = profile(0.9, "close", { layer(DRAPE, 1.4, nil, nil, 1.2) })
People.bandage = profile(2, "close", {
	layer(TEAR, 1.4, 0.16, 1.12),
	layer(DRAPE, 1.6, nil, nil, 0.8, 0.6),
	layer(DRAPE, 1.4, nil, nil, 1.1, 1),
})
People.medkit = profile(2.2, "close", {
	layer(BAG_GRAB, 2.8, 0, 0.8),
	layer(TEAR, 1.4, 0.16, 1.12, nil, 0.5),
	layer(BUCKLE, 2.8, 0.24, 1.02, nil, 1.3),
})
People.bar = profile(1.8, "close", {
	layer(9117624703, 0.9, 0, 0.55), -- Plastic Sheet Impacts Rips Paper Tears 3
	layer(9117204119, 1.4, 0.1, 1, 1.1, 0.4), -- Paper Bag Scrunching 5
	layer(9114224859, 6, 0.88, 1.5, nil, 1.1), -- Eating Chips 1
})
People.soda = profile(2.6, "close", {
	layer(9117206848, 6, 0.16, 1.68), -- Paper Cup Drink 1
	layer(9114172109, 4, 0.56, 0.8, nil, 1.5), -- Drinking Cu Gulping 6
	layer(EXHALE, 2.4, 0.04, 0.62, 0.85, 1.8),
})
People.plate = profile(1.6, "close", {
	layer(9116753949, 0.9, 0.3, 0.78), -- Metal Plate Movement 22
	layer(BUCKLE, 2.8, 0.24, 1.02, nil, 0.45),
	layer(DRAPE, 1.8, nil, nil, 0.8, 0.2),
})
People.gearOn = profile(1.3, "close", { layer(BUCKLE, 2.4, 0.24, 1.02), layer(DRAPE, 1.6, nil, nil, 0.85) })
People.armorHit = profile(0.7, "near", {
	layer(9116759705, 1.5, 0, 0.4), -- Metal Plate Movement 16
	layer(BODY_HIT, 3),
})
People.armorBreak = profile(1.4, "near", {
	layer(9116649770, 3, 0, 0.8), -- Metal Hit Metal Sheet Hit Slapped 14
	layer(9116757338, 1.3, 0.22, 1.4, 1.15, 0.06), -- Metal Plate Movement 3
})
-- Going through a body's pockets, for as long as the button is held.
People.search = { id = BAG_GRAB, volume = 2.6, from = 0.02, to = 1.5 } :: Sounds.Loop
People.searched = profile(1.6, "close", {
	layer(KEYS, 5, 0.02, 0.8),
	layer(9113849435, 4, 1.28, 2.35, nil, 0.15), -- Coins Or Keys Jingle 4
})
People.pickUp = profile(0.9, "close", { layer(BAG_GRAB, 2.8, 0, 0.8) })
People.pickUpGun = profile(1.2, "close", {
	layer(9114704338, 5.5, 1, 2), -- Gun Handling 1
	layer(DRAPE, 1.4),
})
People.drop = profile(0.7, "near", { layer(BODY_HIT, 4), layer(9114098785, 1, 0, 0.3, 1.3) })
People.dropGun = profile(1, "near", { layer(9114700558, 0.9, 0.1, 0.9) }) -- Gun Drop 1
People.dropBag = profile(1, "near", {
	layer(BODY_HIT_LONG, 4, 0, 0.5),
	layer(9113726379, 1.2, 0, 0.6, nil, 0.08), -- Cash Drop 1
})
People.pickpocket = profile(0.9, "close", { layer(DRAPE, 1, nil, nil, 1.3), layer(KEYS, 2.5, 0.02, 0.5, nil, 0.25) })
People.keycard = profile(1, "close", { layer(KEYS, 6, 0.02, 0.8, 1.2) })
People.rope = profile(1.9, "near", { layer(BUCKLE, 2.8, 0.24, 1.02), layer(DRAPE, 1.8, nil, nil, 0.7, 0.3) })

return People
