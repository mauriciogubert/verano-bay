--!strict
-- Heat and AI police numbers (GAME_PROMPT 7.4).

export type CrimeRule = { min: number?, add: number?, cap: number? }

local Heat = {}

Heat.maxLevel = 5
-- Every "+1" source is capped here unless its own cap says otherwise; only knocking
-- down a police officer or stealing a police car reaches 5.
Heat.defaultAddCap = 4

Heat.crimes = {
	Carjack = { min = 1 },
	BreakIn = { min = 1 },
	AimNearPolice = { min = 1 },
	FireNearPolice = { min = 1 },
	FirePublic = { add = 1, cap = 3 },
	HitPedestrian = { min = 1 },
	KnockdownCivilian = { add = 1 },
	CornerStore = { min = 2 },
	Jewelry = { min = 3 },
	ArmoredTruck = { min = 3 },
	Bank = { min = 4 },
	AttackPolice = { add = 1, cap = 4 },
	KnockdownPolice = { add = 1, cap = 5 },
	StealPoliceCar = { add = 1, cap = 5 },
	JailEscape = { min = 1 },
} :: { [string]: CrimeRule }

-- A witness has to still see the criminal this long after the crime.
Heat.witnessDelay = 4
Heat.witnessRange = 60

-- Losing Heat: out of every police unit's sight for evadeBase + evadePerLevel * level s.
Heat.evadeBase = 8
Heat.evadePerLevel = 6
Heat.hideoutFactor = 2 -- the evade timer runs this much faster in a Hideout
Heat.searchBase = 150
Heat.searchPerLevel = 100
Heat.policeSight = 350 -- studs, with line of sight
Heat.heliRevealSeconds = 2
Heat.tickHz = 4

-- AI response per Heat level (index = level).
Heat.response = {
	{
		cars = 1,
		aggressive = false,
		shoot = false,
		pit = false,
		roadblock = false,
		heli = false,
		swat = false,
		spikes = false,
	},
	{
		cars = 2,
		aggressive = true,
		shoot = false,
		pit = false,
		roadblock = false,
		heli = false,
		swat = false,
		spikes = false,
	},
	{
		cars = 3,
		aggressive = true,
		shoot = true,
		pit = true,
		roadblock = true,
		heli = false,
		swat = false,
		spikes = false,
	},
	{
		cars = 4,
		aggressive = true,
		shoot = true,
		pit = true,
		roadblock = true,
		heli = true,
		swat = false,
		spikes = false,
	},
	{
		cars = 4,
		aggressive = true,
		shoot = true,
		pit = true,
		roadblock = true,
		heli = true,
		swat = true,
		spikes = true,
	},
}

return Heat
