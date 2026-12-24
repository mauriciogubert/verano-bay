--!strict
-- Sounds of the heists, the police pressure, the quick-time events, the contract board and the prison.
-- The music is from production libraries, the effects from Pro Sound Effects. Played by HeistMusicController,
-- RobberyController, QteController (QteSounds), ContractController and PrisonController.

local Sounds = require(script.Parent)

local function one(layer: Sounds.Layer, seconds: number, reach: string?, voices: number?): Sounds.Profile
	return { layers = { layer }, seconds = seconds, reach = reach, voices = voices }
end

local function mix(seconds: number, reach: string?, ...: Sounds.Layer): Sounds.Profile
	return { layers = { ... }, seconds = seconds, reach = reach }
end

-- A sting is music: it is never played higher or lower.
local function sting(layer: Sounds.Layer, seconds: number): Sounds.Profile
	return { layers = { layer }, seconds = seconds, jitter = 0, voices = 1 }
end

local function track(id: number, volume: number, from: number, to: number): Sounds.Loop
	return { id = id, volume = volume, from = from, to = to }
end

local Heists = {}

-- Before the alarm, by robbery kind.
Heists.sneak = {
	CornerStore = track(9044702250, 0.37, 0.26, 96.8), -- Sneaky One
	Jewelry = track(1842168111, 0.41, 0.38, 83.7), -- Silent Spy (B)
	Watches = track(9039359514, 0.9, 0.22, 164.6), -- Spyhopping
	Bank = track(1848096924, 0.34, 0.1, 139), -- Stealth Mission A
	Casino = track(1848164891, 0.5, 3.42, 173.6), -- The Electric Spy C
	Airport = track(1848096967, 0.39, 0.1, 132), -- Stealth Mission C
	Train = track(1848097015, 0.34, 0.1, 108.6), -- Stealth Mission D
	Exotic = track(1839654846, 0.21, 0.02, 77.5), -- Spy Mission
} :: { [string]: Sounds.Loop }

-- The alarm is on or the police are after the crew.
Heists.loud = {
	CornerStore = track(1846877879, 0.4, 0.04, 60.8), -- The Heist
	Jewelry = track(1846877998, 0.37, 0.06, 61.7), -- Ransom
	Watches = track(9042159897, 0.9, 0.16, 140.2), -- Cyber Heist (a)
	Bank = track(1841825685, 0.66, 0.14, 126.8), -- Armed Raid (c)
	Casino = track(1841826772, 0.39, 0, 59.8), -- Casino Hustle (a 60)
	Airport = track(1846877467, 0.68, 0.04, 118.4), -- Showdown At The Docks 1
	Train = track(1846877825, 0.41, 0.14, 62), -- Big Showdown
	Exotic = track(1846877907, 0.78, 0.04, 61.8), -- Deadly Assault
} :: { [string]: Sounds.Loop }

Heists.getaway = track(1846875833, 0.74, 0.68, 179.4) -- The Shootout (a)
Heists.chase = track(1842305147, 0.94, 0.18, 138) -- Police Car Chase

Heists.escaped = sting({ id = 1842163552, volume = 0.9, to = 7.5 }, 7.6) -- Imaginary Alloy (sting)
Heists.banked = sting({ id = 1836352587, volume = 1.9, from = 0.5, to = 5.6 }, 5.2) -- Mexican Fanfare 3
Heists.caught = sting({ id = 1842188443, volume = 1.3, from = 0.18, to = 6.6 }, 6.5) -- Western Suspense OL Sting 1

-- Places -------------------------------------------------------------------------------------------

Heists.burglarAlarm = {
	id = 9113089380, -- Alarm Master 26
	volume = 2.4,
	from = 0.5,
	to = 6,
	reach = "loud",
} :: Sounds.Loop
Heists.prisonAlarm = {
	id = 9118805558, -- Sci Fi Alarm Buzzy Whining Klaxon 1
	volume = 2.5,
	pitch = 0.8,
	from = 0.05,
	to = 6.3,
	reach = "loud",
} :: Sounds.Loop
Heists.bankDrill = {
	id = 9117687107, -- Pneumatic Drill On Off 1
	volume = 3,
	pitch = 0.8,
	from = 1.5,
	to = 5,
	reach = "street",
} :: Sounds.Loop
Heists.laserHum = {
	id = 9125784769, -- Power Throb Tonal Hum Slow Pulse Electrical
	volume = 0.7,
	pitch = 1.5,
	from = 0.5,
	to = 2.6,
	reach = "room",
} :: Sounds.Loop

Heists.laserTrip = one({ id = 9119594880, volume = 1.4, from = 0.22, to = 1.2 }, 1.2, "room") -- Static Zap Impact 1
Heists.drillJam = mix(
	2,
	"street",
	{ id = 9116944511, volume = 2, pitch = 0.7, from = 0.68, to = 1.2 }, -- Mole Drill Gears 1
	{ id = 9116663116, volume = 1.2, from = 2.54, to = 3 } -- Metal Hit Stove 4
)
Heists.vaultOpen = mix(
	3.6,
	"loud",
	{ id = 9117902003, volume = 1.5, pitch = 0.55, from = 0.96, to = 2.2 }, -- Prison Bar Door 12
	{ id = 9116554062, volume = 4, pitch = 0.6, to = 1.82, delay = 0.4 } -- Metal Creak Cracking Breaks 4
)
Heists.doorSlide = one(
	{ id = 9117907278, volume = 6, from = 1.7, to = 3.64 }, -- Prison Door 1
	2,
	"street",
	2
)
Heists.wallFalls = mix(
	2.2,
	"loud",
	{ id = 9118625845, volume = 5, pitch = 0.6 }, -- Rock Impacts 1
	{ id = 9118629108, volume = 4, pitch = 0.8, delay = 0.15 }, -- Rock Impacts 14
	{ id = 9125930310, volume = 6, pitch = 0.7, from = 0.54, to = 1.5, delay = 0.25 } -- Shale Burst Rock Shards
)
Heists.climb = mix(
	1.1,
	"near",
	{ id = 9113422436, volume = 2.4, from = 0.56, to = 1.02 }, -- Belt Buckle Handle 1
	{ id = 9114168313, volume = 1.6 } -- Drape Movement 8
)

-- Hands --------------------------------------------------------------------------------------------

Heists.begin = one({ id = 9119227880, volume = 3, from = 0.08, to = 0.6 }, 0.6) -- Slow Whoosh Beefy 3
Heists.tick = one({ id = 9113816524, volume = 1.8, to = 0.36 }, 0.4) -- Clock Mechanism 4
Heists.success = one({ id = 9114301997, volume = 1.1, from = 0.14, to = 1.2 }, 1.1) -- Elevator Bell Synth Chimes 1
Heists.fail = one({ id = 9113087393, volume = 2.5, pitch = 0.6, from = 0.4, to = 1 }, 1) -- Alarm Buzzer 4
Heists.fumble = one({ id = 9116320625, volume = 2, pitch = 0.6, to = 0.2 }, 0.4) -- Locking Wrench 1

-- Lock pick.
Heists.pinProbe = one({ id = 9116320859, volume = 2.5, pitch = 1.8, from = 0.1, to = 0.3 }, 0.2) -- Locking Wrench 2
Heists.pinSet = one({ id = 9116723007, volume = 1.8, pitch = 1.6, to = 0.24 }, 0.2) -- Metal Latches 5
Heists.pinSlip = one({ id = 9114084736, volume = 1.8, pitch = 1.3, from = 0.18, to = 0.7 }, 0.5) -- Dirt Dig Picking 4
Heists.pickBreak = one({ id = 9116460113, volume = 1, pitch = 1.5, to = 0.24 }, 0.3) -- Manacles Metal Clangs 3

-- Safe.
Heists.dialTick = one({ id = 9116320625, volume = 1.4, pitch = 1.7, to = 0.12 }, 0.1, nil, 4) -- Locking Wrench 1
Heists.dialClunk = one({ id = 9116723292, volume = 1.8, pitch = 0.75, to = 0.56 }, 0.8) -- Metal Latches 8
Heists.safeOpen = mix(
	1.8,
	nil,
	{ id = 9117902003, volume = 1, pitch = 0.8, from = 0.96, to = 2 }, -- Prison Bar Door 12
	{ id = 9116723193, volume = 2.5, pitch = 0.6, to = 0.64, delay = 0.2 } -- Metal Latches 7
)

-- Hacking and wires.
Heists.key = one({ id = 9113880400, volume = 3, to = 0.14 }, 0.2, nil, 4) -- Computer Keyboard Beep 1
Heists.keyWrong = one({ id = 9113085801, volume = 1.5, pitch = 0.7, to = 0.4 }, 0.6) -- Alarm Buzzer 6
Heists.granted = one({ id = 9113867044, volume = 2, to = 0.32 }, 0.5) -- Computer Beeps Synth Hits Bright 2
Heists.wireFlash = one({ id = 9113867044, volume = 1, pitch = 1.3, to = 0.2 }, 0.2, nil, 4) -- the same, short
Heists.wireCut = mix(
	0.3,
	nil,
	{ id = 9125399390, volume = 6, to = 0.12 }, -- Blueprint Shears Short Snaps
	{ id = 9116723135, volume = 0.7, pitch = 2, to = 0.38 } -- Metal Latches 6
)
Heists.wireZap = one({ id = 9116280517, volume = 1.2, pitch = 1.3, from = 0.28, to = 1 }, 0.6) -- Lightning Zaps 2

-- Drill, torch, cutter and grinder.
Heists.handDrill = { id = 9116946309, volume = 1.6, from = 0.3, to = 1.8 } :: Sounds.Loop -- Mole Drill Gears 8
Heists.torch = {
	id = 9113908824, -- Control Tower Dead Air Hiss 7
	volume = 2.5,
	pitch = 1.8,
	from = 2,
	to = 6,
} :: Sounds.Loop
Heists.glassCutter = { id = 9116635756, volume = 4, pitch = 2.4, from = 0.5, to = 7 } :: Sounds.Loop -- Metal Grind 2
Heists.grinder = { id = 9113074900, volume = 0.9, from = 0.5, to = 6.8 } :: Sounds.Loop -- Air Saw Short Bursts 4
Heists.tooHot = one({ id = 9113085801, volume = 1.2, pitch = 1.5, to = 0.2 }, 0.2) -- Alarm Buzzer 6
Heists.through = one({ id = 9116663116, volume = 0.9, pitch = 1.2, from = 2.54, to = 3 }, 0.6) -- Metal Hit Stove 4

-- Glass.
Heists.glassCrack = mix(
	0.6,
	nil,
	{ id = 9114596112, volume = 3, pitch = 0.8, from = 0.16, to = 0.4 }, -- Glass Clinks 11
	{ id = 9118629108, volume = 1.2, pitch = 1.8 } -- Rock Impacts 14
)
Heists.glassShatter = mix(
	2.4,
	"street",
	{ id = 9114591718, volume = 2.4 }, -- Glass Breaks 5
	{ id = 9114591736, volume = 2, from = 2.58, to = 4 }, -- Glass Breaks 6
	{ id = 9114619235, volume = 3, pitch = 1.3, from = 0.12, to = 2.5 } -- Glass Tinks 4
)
Heists.kickIn = mix(
	0.8,
	"street",
	{ id = 9118626273, volume = 3.5, pitch = 0.6 }, -- Rock Impacts 8
	{ id = 9114596112, volume = 3, pitch = 0.7, from = 0.16, to = 0.4 } -- Glass Clinks 11
)

-- Loot, by the picture that goes in the bag.
local cash = one({ id = 9113726379, volume = 1.2, to = 0.4 }, 0.4) -- Cash Drop 1
local jewels = mix(
	0.8,
	nil,
	{ id = 9126076030, volume = 1.8, to = 0.5 }, -- Synth Sparkle Tone Pin
	{ id = 9114596112, volume = 1.4, pitch = 1.6, from = 0.16, to = 0.3 } -- Glass Clinks 11
)
local watch = mix(
	0.5,
	nil,
	{ id = 9113849492, volume = 4, pitch = 1.3, to = 0.16 }, -- Coins Or Keys Jingle 6
	{ id = 9113816524, volume = 1.5, pitch = 1.8, to = 0.36 } -- Clock Mechanism 4
)
local chips = one({ id = 9113703887, volume = 2.5, pitch = 1.3, from = 0.32, to = 1.2 }, 0.8) -- Candy Machine Coins 1
local gold = mix(
	0.9,
	nil,
	{ id = 9116554603, volume = 0.5, pitch = 0.6, to = 0.4 }, -- Metal Crown Hit Clang 1
	{ id = 9118626273, volume = 1.5, pitch = 0.8 } -- Rock Impacts 8
)
local keys = one({ id = 9113849435, volume = 6, from = 1.28, to = 2.35 }, 1.1) -- Coins Or Keys Jingle 4
local card = one({ id = 9126046995, volume = 3, pitch = 1.2, from = 0.04, to = 0.7 }, 0.6) -- Synth Air Swish
local paper = one({ id = 9113916748, volume = 6, from = 0.38, to = 1 }, 0.7) -- Copier Paper 7
local metal = one({ id = 9116722865, volume = 2.5, pitch = 0.8, to = 0.48 }, 0.7) -- Metal Latches 4
local brick = one({ id = 9118625845, volume = 2.5, pitch = 1.1 }, 0.4) -- Rock Impacts 1
Heists.loot = {
	cash = cash,
	ring = jewels,
	necklace = jewels,
	watchA = watch,
	watchB = watch,
	watchC = watch,
	chips = chips,
	goldbar = gold,
	carkey = keys,
	keycard = card,
	drill = metal,
	brick = brick,
} :: { [string]: Sounds.Profile }

Heists.register = mix(
	1.2,
	nil,
	{ id = 9113728756, volume = 1.2, to = 0.64 }, -- Cash Register 5
	{ id = 9114009444, volume = 0.5, pitch = 1.3, to = 0.6 } -- Crowbar Impact 12
)

-- One press of a hand at work, by what the mash is on.
Heists.mash = {
	register = one({ id = 9113728625, volume = 1.3, to = 0.3 }, 0.3), -- Cash Register 1
	crate = one({ id = 9114009444, volume = 0.6, pitch = 0.8, to = 0.4 }, 0.5), -- Crowbar Impact 12
	crowbar = one({ id = 9116554062, volume = 2.5, pitch = 1.3, from = 0.08, to = 0.6 }, 0.5), -- Metal Creak 4
	starter = one({ id = 9118045851, volume = 2.2, pitch = 1.2, from = 0.18, to = 0.6 }, 0.4), -- Ratchet Winding 10
	fuse = one({ id = 9116283546, volume = 2.5, from = 0.14, to = 0.3 }, 0.2), -- Light Switch 1
	brick = one({ id = 9118626273, volume = 2.5, pitch = 1.1 }, 0.4), -- Rock Impacts 8
} :: { [string]: Sounds.Profile }

-- The bar's hit, by step.
Heists.bar = {
	keypad = one({ id = 9114279327, volume = 2.5, from = 0.06, to = 0.76 }, 0.8), -- Electronic Beep 3
	keycard = mix(
		0.9,
		nil,
		{ id = 9126046995, volume = 3, pitch = 1.4, from = 0.04, to = 0.7 }, -- Synth Air Swish
		{ id = 9113880400, volume = 3, pitch = 1.4, to = 0.14, delay = 0.3 } -- Computer Keyboard Beep 1
	),
	flare = one({ id = 9113908824, volume = 2, pitch = 2, from = 1, to = 3 }, 1.1), -- Dead Air Hiss 7
	fuse = one({ id = 9119594880, volume = 1, from = 0.22, to = 1.2 }, 1.1), -- Static Zap Impact 1
	keys = keys,
} :: { [string]: Sounds.Profile }

-- What a finished step leaves behind (RobberyController, on HeistTake).
Heists.take = {
	register = cash,
	grab = cash,
	cart = cash,
	case = Heists.glassShatter,
	watch = Heists.glassShatter,
	safe = cash,
	cage = chips,
	bullion = gold,
	crate = gold,
	keycard = card,
	manifest = paper,
	keys = keys,
	drill = metal,
	lockpick = metal,
	cut = metal,
	fence = metal,
	barrier = metal,
	hatchA = Heists.vaultOpen,
	hatchB = Heists.vaultOpen,
} :: { [string]: Sounds.Profile }

Heists.pocketDone = mix(
	1,
	nil,
	{ id = 9114168313, volume = 1.4 }, -- Drape Movement 8
	{ id = 9113849492, volume = 3, pitch = 1.2, to = 0.16, delay = 0.3 } -- Coins Or Keys Jingle 6
)
Heists.pocketCaught = mix(
	1.1,
	nil,
	{ id = 9114168313, volume = 1.4, pitch = 1.3 }, -- Drape Movement 8
	{ id = 9113087393, volume = 2.5, pitch = 0.5, from = 0.4, to = 0.9, delay = 0.05 } -- Alarm Buzzer 4
)

-- Contract board ------------------------------------------------------------------------------------

Heists.folderOpen = one({ id = 9113550272, volume = 6, from = 1.6, to = 2.42 }, 0.9) -- Book Turning Pages 6
Heists.folderClose = one({ id = 9113550272, volume = 6, pitch = 0.75, from = 1.6, to = 2.42 }, 1.2)
Heists.pageTurn = one({ id = 9113916748, volume = 6, pitch = 1.2, from = 0.38, to = 1 }, 0.6) -- Copier Paper 7
Heists.stamp = mix(
	0.5,
	nil,
	{ id = 9118626273, volume = 1.4, pitch = 0.7 }, -- Rock Impacts 8
	{ id = 9113916748, volume = 4, from = 0.38, to = 0.7, delay = 0.08 } -- Copier Paper 7
)

-- Prison --------------------------------------------------------------------------------------------

Heists.found = one({ id = 9116724437, volume = 1.5, pitch = 1.2, to = 0.34 }, 0.4) -- Metal Latches 11
Heists.sheets = one({ id = 9114168313, volume = 2 }, 1.1) -- Drape Movement 8
Heists.jobDone = one({ id = 9114301997, volume = 0.8, pitch = 1.25, from = 0.14, to = 1.2 }, 0.9) -- Synth Chimes 1

return Heists
