--!strict
-- Wanted stars and what answers them.
--   1  local patrol cars, officers try to arrest or taser    2  more cars, live rounds, roadblocks
--   3  helicopter, spike strips, dogs                         4  SWAT in vans, and down ropes from the helicopter
--   5  several helicopters, ramming                           6  the army. Players are never told this level exists.

export type CrimeRule = { min: number?, add: number?, cap: number?, carnage: number? }

local Heat = {}

Heat.shownLevel = 5 -- stars a player knows about
Heat.maxLevel = 6
Heat.defaultAddCap = 4

-- min: at least this many stars. add/cap: one more each time, up to cap. carnage: counts towards the sixth star at five.
Heat.crimes = {
	-- one star
	Carjack = { min = 1 },
	BreakIn = { min = 1 },
	AimNearPolice = { min = 1 },
	FireNearPolice = { min = 1, carnage = 0.5 },
	FirePublic = { min = 1, carnage = 0.5 },
	HitPedestrian = { min = 1, carnage = 1 },
	RamPolice = { min = 1, carnage = 1 },
	CornerStore = { min = 1 },
	-- two
	Fleeing = { min = 2 }, -- still driving or running after a while in sight at one star
	AttackPolice = { min = 2, carnage = 0.5 },
	KnockdownCivilian = { min = 2, carnage = 2 },
	Explosion = { min = 2, carnage = 2 },
	Trespass = { min = 2 },
	StealPoliceCar = { min = 2 },
	JailEscape = { min = 2 },
	-- three
	KnockdownPolice = { min = 3, carnage = 3 },
	Jewelry = { min = 3 },
	Watches = { min = 3 },
	Exotic = { min = 3 },
	ArmoredTruck = { min = 3 },
	Train = { min = 3 },
	TrespassAirfield = { min = 3 },
	-- four
	Bank = { min = 4 },
	Casino = { min = 4 },
	Airport = { min = 4 },
	TrespassMilitary = { min = 4 },
	-- five
	DestroyHelicopter = { min = 5, carnage = 6 },
	StealMilitary = { min = 5, carnage = 4 },
	LongShootout = { min = 5 },
	-- six
	StealTank = { min = 6 },
	Officers4 = { min = 4 },
	Carnage = { min = 6 },
} :: { [string]: CrimeRule }

-- Things that happen by carrying on (HeatService): seconds in sight of the police at a level, officers killed.
Heat.fleeSeconds = 40 -- at one star: "Fleeing"
Heat.shootoutSeconds = 100 -- at four: "LongShootout"
Heat.officersForFour = 3 -- killed in one pursuit
Heat.officersForFive = 9
Heat.carnageForSix = 30 -- points gathered at five stars ...
Heat.carnageSeconds = 60 -- ... after at least this long there

-- Nothing is known until somebody tells: a witness gets a phone out and calls (WitnessService). Kill or floor them
-- before they finish and the crime was never reported. Police who see it need no call.
Heat.witnessRange = 70 -- studs, with line of sight
Heat.maxCallers = 2 -- at once, about one player
Heat.reactMin, Heat.reactMax = 0.8, 2.2 -- seconds before the phone comes out
Heat.hideSeconds = 10 -- at most this long running for cover before the call
Heat.callSeconds = 7.5
Heat.faceRange = 24 -- closer than this a witness can describe the face
Heat.alarmRange = 130 -- an alarm: whoever works or stands this close calls, seen or not
Heat.alarmSeconds = 24 -- the alarm company gets through by itself after this
Heat.dispatchSeconds = 14 -- extra search time after a call, for the first car to get there
-- What the police know is a car, clothes and a face; the marks under the stars show which of them still give the player away.
-- Out of sight, each one they got rid of (another car, other clothes, a mask) makes them this much harder to find, and
-- with nothing left to go by, an officer has to look for recogniseSeconds before the chase is on again.
Heat.changedFactor = 1.6
Heat.recogniseSeconds = 6

-- Losing Heat: out of every police unit's sight for evadeBase + evadePerLevel * level s.
Heat.evadeBase = 8
Heat.evadePerLevel = 6
Heat.hideoutFactor = 2 -- the evade timer runs this much faster in a Hideout
Heat.searchBase = 150
Heat.searchPerLevel = 100
Heat.policeSight = 350 -- studs, with line of sight
Heat.heliRevealSeconds = 2
Heat.tickHz = 4

-- AI response per level. taser: they want you alive. ram: they drive into you. dogs, swat vans, helicopters, humvees and
-- tanks are counts. rappel: SWAT come down ropes.
Heat.response = {
	{
		cars = 2,
		taser = true,
		shoot = false,
		pit = false,
		ram = false,
		roadblock = false,
		spikes = false,
		dogs = 0,
		swat = 0,
		helis = 0,
		rappel = false,
		humvees = 0,
		tanks = 0,
	},
	{
		cars = 3,
		taser = false,
		shoot = true,
		pit = false,
		ram = false,
		roadblock = true,
		spikes = false,
		dogs = 0,
		swat = 0,
		helis = 0,
		rappel = false,
		humvees = 0,
		tanks = 0,
	},
	{
		cars = 4,
		taser = false,
		shoot = true,
		pit = true,
		ram = false,
		roadblock = true,
		spikes = true,
		dogs = 1,
		swat = 0,
		helis = 1,
		rappel = false,
		humvees = 0,
		tanks = 0,
	},
	{
		cars = 3,
		taser = false,
		shoot = true,
		pit = true,
		ram = false,
		roadblock = true,
		spikes = true,
		dogs = 1,
		swat = 2,
		helis = 1,
		rappel = true,
		humvees = 0,
		tanks = 0,
	},
	{
		cars = 4,
		taser = false,
		shoot = true,
		pit = true,
		ram = true,
		roadblock = true,
		spikes = true,
		dogs = 1,
		swat = 3,
		helis = 2,
		rappel = true,
		humvees = 0,
		tanks = 0,
	},
	{
		cars = 1,
		taser = false,
		shoot = true,
		pit = true,
		ram = true,
		roadblock = true,
		spikes = false,
		dogs = 0,
		swat = 1,
		helis = 2,
		rappel = true,
		humvees = 4,
		tanks = 2,
	},
}

return Heat
